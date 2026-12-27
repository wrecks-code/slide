/* Kill windows of a match that is over: how likely a burst was to end in a kill at any second, on whom, and why.
   Loaded after rules.js. What each fact weighs was learned from real bursts by tools/targets.mjs and stands in targets.json, with
   what each spec usually has: `walls` are the big defensives, `externals` those for a mate, `burst` the cooldowns to go with.
   Only for matches that are over: nothing in here may ever run on a log that is still being written. */
let engine = {kit: {walls: {}, externals: {}, burst: {}}, base: 0, weights: {}, usual: 0, open: 1};

/* How long a big cooldown is worth something, how long control on their healer has to last, and how far apart two windows are. */
const BURST_LASTS = 8, HOLD = 6, HELD = 3, SAME = 4;

/* What is asked for every second is put in order once. */
const boards = new WeakMap();
function board(m) {
  let b = boards.get(m); if (b) return b;
  const length = Math.ceil(m.duration) + 1, of = f => m.players.map(p => m.events.filter(e => f(e, p.index)));
  const until = Math.min(m.duration, ...m.events.filter(e => e.type === "death").map(e => e.t));
  b = {until, hp: m.players.map(p => { const line = []; let now = 100; for (let s = 0; s < length; s++) line.push(now = p.hp?.[s] ?? now); return line; }),
    cc: of((e, i) => e.type === "cc" && e.on === i && SOLID(e)), trinkets: of((e, i) => e.type === "trinket" && e.by === i),
    walls: of((e, i) => e.type === "def" && (e.on ?? e.by) === i && (SOFTENS.has(e.name) || IMMUNE.has(e.name))), off: of((e, i) => e.type === "off" && e.by === i),
    kit: m.players.map(p => Object.fromEntries(Object.entries(engine.kit).map(([kind, specs]) => [kind, (specs[p.spec] || []).map(([name, id]) => ({name, id, uses: usesOf(m, p, name), back: comes(p, id)}))])))};
  boards.set(m, b); return b;
}
const stillUp = ({uses, back}, t) => !downs(uses.filter(x => x < t), back).some(([, until]) => until > t);
const trinketUp = (m, p, t) => { const used = board(m).trinkets[p.index].filter(e => e.t < t).at(-1); return !used || t - used.t >= trinketWait(p.spec); };
/* Seconds of the next few in which somebody is controlled. */
const heldFor = (m, p, t, next = HOLD) => covers(board(m).cc[p.index].map(e => [Math.max(t, e.t), Math.min(t + next, e.end)]).filter(([a, b]) => b > a));
function covers(spans) { let n = 0, reached = -Infinity; for (const [a, b] of spans.sort((x, y) => x[0] - y[0])) { n += Math.max(0, b - Math.max(a, reached)); reached = Math.max(reached, b); } return n; }

/* Who of a team could go at a time: a big cooldown ready or just pressed, and not controlled themselves. */
function goers(m, team, t) {
  const b = board(m);
  return team.filter(p => !HEALERS.has(p.spec) && !b.cc[p.index].some(e => e.t <= t && e.end > t + 1)).filter(p => b.off[p.index].some(e => e.t <= t && t - e.t < BURST_LASTS && cooldowns[e.id]?.[1] >= 45) || b.kit[p.index].burst.some(x => cooldowns[x.id]?.[1] >= 60 && stillUp(x, t)));
}
/* Everything that is known about one possible target at a time. */
function facts_(m, x, t, going) {
  /* A second holds the lowest health in it, so only the one before is known. */
  const b = board(m), s = Math.max(0, Math.floor(t) - 1), them = m.players.filter(p => p.side === x.side), healer = them.find(p => p !== x && HEALERS.has(p.spec));
  return {hp: b.hp[x.index][s] ?? 100, trinket: trinketUp(m, x, t), walls: b.kit[x.index].walls.filter(w => stillUp(w, t)), had: b.kit[x.index].walls.length, running: b.walls[x.index].find(e => e.t <= t && (e.end ?? e.t) > t + 1) || null,
    healer, external: healer ? b.kit[healer.index].externals.find(w => stillUp(w, t)) || null : null, outside: healer ? b.kit[healer.index].externals.length : 0, held: healer ? heldFor(m, healer, t) : 0,
    damp: m.dampening?.filter(([at]) => at <= t).at(-1)?.[1] || 0, going: going ?? goers(m, m.players.filter(p => p.side !== x.side), t).length, three: them.length > 2};
}
/* The same as numbers, in the words of targets.json. */
const weighed = f => ({health: (100 - f.hp) / 10, trinket: +!f.trinket, bare: +!f.walls.length, two: +(f.walls.length > 1), running: +!!f.running, external: +(!!f.healer && !f.external), held: +(f.held >= HELD), together: +(f.going > 1), damp: f.damp / 10, three: +f.three});
const chanceOf = f => { let sum = engine.base; for (const [key, value] of Object.entries(weighed(f))) sum += (engine.weights[key] || 0) * value; return 1 / (1 + Math.exp(-sum)); };

/* When a team could have killed somebody: every stretch in which a burst was much more likely to end in a kill than usual, with its best second.
   `used` is the burst that began in it, `died` whether the target died of it. Without a burst it is missed only if somebody could go all the time. */
function killWindows(m, side = "ally") {
  if (!m.enemies.length || m.us.length !== m.enemies.length) return [];
  const b = board(m), us = m.players.filter(p => p.side === side), them = m.players.filter(p => p.side && p.side !== side), found = [], running = new Map();
  for (let t = 5; t < b.until; t++) {
    const going = goers(m, us, t);
    for (const x of them) {
      const f = facts_(m, x, t, going.length), chance = going.length ? chanceOf(f) : 0, last = running.get(x);
      if (chance < engine.open) continue;
      if (last && t - last.end <= SAME) { last.end = t; if (chance > last.chance) Object.assign(last, {chance, best: t, facts: f}); last.free += 1; }
      else { const w = {side, target: x.index, t, end: t, best: t, chance, facts: f, free: 1}; running.set(x, w); found.push(w); }
    }
  }
  const pressed = us.filter(p => !HEALERS.has(p.spec)).flatMap(p => b.off[p.index].filter(e => cooldowns[e.id]?.[1] >= 45)).sort((p, q) => p.t - q.t), death = m.events.find(e => e.type === "death");
  for (const w of found) {
    w.used = pressed.find(e => e.t >= w.t - 2 && e.t <= w.end + 2) || pressed.findLast(e => e.t < w.t && w.t - e.t < BURST_LASTS) || null;
    w.died = !!death && death.on === w.target && death.t >= w.t && death.t <= w.end + 10;
    w.missed = !w.used && !w.died && w.free >= 4;
  }
  return found.sort((p, q) => p.t - q.t);
}
/* Whom to go for at a time, best first. */
const targets = (m, side, t) => { const going = goers(m, m.players.filter(p => p.side === side), t).length; return m.players.filter(p => p.side && p.side !== side).map(p => { const f = facts_(m, p, t, going); return {p, facts: f, chance: chanceOf(f)}; }).sort((a, b) => b.chance - a.chance); };
