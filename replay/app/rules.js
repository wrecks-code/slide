/* What the page knows about matches without showing anything: how the files are read, mistakes, good plays, the score.
   Loaded by the page before its own script, and by tools/rules.mjs outside a browser. */
const SPECS = {
  250:["Blood","DK"],251:["Frost","DK"],252:["Unholy","DK"],577:["Havoc","DH"],581:["Vengeance","DH"],1480:["Devourer","DH"],
  102:["Balance","Druid"],103:["Feral","Druid"],104:["Guardian","Druid"],105:["Resto","Druid"],
  1467:["Devastation","Evoker"],1468:["Preservation","Evoker"],1473:["Augmentation","Evoker"],
  253:["Beast Mastery","Hunter"],254:["Marksman","Hunter"],255:["Survival","Hunter"],
  62:["Arcane","Mage"],63:["Fire","Mage"],64:["Frost","Mage"],268:["Brewmaster","Monk"],269:["Windwalker","Monk"],270:["Mistweaver","Monk"],
  65:["Holy","Paladin"],66:["Protection","Paladin"],70:["Ret","Paladin"],256:["Discipline","Priest"],257:["Holy","Priest"],258:["Shadow","Priest"],
  259:["Assassination","Rogue"],260:["Outlaw","Rogue"],261:["Subtlety","Rogue"],262:["Elemental","Shaman"],263:["Enhancement","Shaman"],264:["Resto","Shaman"],
  265:["Affliction","Warlock"],266:["Demonology","Warlock"],267:["Destruction","Warlock"],71:["Arms","Warrior"],72:["Fury","Warrior"],73:["Protection","Warrior"]};
/* What players call them. */
const SHORT = {
  250:"BDK",251:"FDK",252:"UHDK",577:"Havoc DH",581:"VDH",1480:"Devourer",102:"Boomy",103:"Feral",104:"Bear",105:"rDruid",
  1467:"Dev Evoker",1468:"Prevoker",1473:"Aug",253:"BM Hunter",254:"MM Hunter",255:"SV Hunter",62:"Arcane Mage",63:"Fire Mage",64:"Frost Mage",
  268:"Brewmaster",269:"WW Monk",270:"MW Monk",65:"hPal",66:"Prot Pala",70:"Ret",256:"Disc",257:"hPriest",258:"sPriest",
  259:"Assa Rogue",260:"Outlaw",261:"Sub Rogue",262:"Ele",263:"Enh",264:"rSham",265:"Affli",266:"Demo Lock",267:"Destro",71:"Arms",72:"Fury",73:"Prot War"};
const HEALERS = new Set([105,1468,270,65,256,257,264]);
const HARD = new Set(["stun", "incapacitate", "disorient"]);
/* What counts as time in crowd control: roots and disarms leave you able to play. */
const counted = e => e.type === "cc" && e.by !== undefined && e.on !== undefined && e.end > e.t && (HARD.has(e.cat) || e.cat === "silence");
/* Healers get their trinket back sooner. */
const trinketWait = spec => HEALERS.has(spec) ? 90 : 120;
const clock = s => `${s < 0 ? "-" : ""}${Math.floor(Math.abs(s) / 60)}:${String(Math.floor(Math.abs(s) % 60)).padStart(2, "0")}`;
const secs = n => (Math.round(n * 10) / 10) + " s";
const sum = (list, f) => list.reduce((s, x) => s + f(x), 0);
const spec = id => id ? (SPECS[id] || ["Spec " + id, ""]).join(" ") : "Unknown spec";
/* A session ends with a break of an hour, so there can be several a day, and one can run past midnight. */
const BREAK = 3600, sessions = new Map();
const session = s => sessions.get(s);
/* Your characters by name. The realm joins it where two share one; a renamed character goes by its latest name. */
let owners = new Map();
const owner = m => owners.get(m.me) || m.mine.name;
function learnOwners() {
  const latest = [...Map.groupBy([...all, ...battles].sort((a, b) => b.start - a.start), m => m.me)].map(([id, [m]]) => [id, m.mine]);
  owners = new Map(latest.map(([id, p]) => [id, latest.filter(([, o]) => o.name === p.name).length > 1 && p.realm ? `${p.name}, ${p.realm}` : p.name]));
}
/* What belongs together: one sitting with one character in one spec, so ratings and scores of two never mix. */
const sittings = ms => [...Map.groupBy(ms, m => `${sessionOf(m)} ${m.me} ${specOf(m)}`).values()];
/* A battleground may not know your spec before the scoreboard comes. Then it goes with the others of that session. */
const specOf = m => m.mine.spec || battles.find(o => o.me === m.me && o.mine.spec && sessionOf(o) === sessionOf(m))?.mine.spec || 0;
const mixed = ms => new Set(ms.map(m => m.me)).size > 1 || new Set(ms.map(m => m.mine.spec).filter(Boolean)).size > 1;
function findSessions(matches, into = sessions) {
  let from, until = -Infinity;
  for (const m of [...matches].sort((a, b) => a.start - b.start)) { if (m.start - until > BREAK) from = m.start; until = m.start + m.duration; for (const part of [m, ...m.rounds || []]) into.set(part.start, from); }
}
const order = players => [...players].sort((a, b) => HEALERS.has(a.spec) - HEALERS.has(b.spec) || a.spec - b.spec);
const comp = players => order(players).map(p => spec(p.spec)).join(", ");
let icons = new Set();
const listed = names => names.length < 2 ? names.join("") : names.slice(0, -1).join(", ") + " and " + names.at(-1);
const tally = (list, key) => [...Map.groupBy(list, key)].sort((a, b) => b[1].length - a[1].length);
const median = list => list.length ? [...list].sort((a, b) => a - b)[Math.floor((list.length - 1) / 2)] : 0;
const unique = list => [...new Set(list)];

let all = [], battles = [], cooldowns = {};
let kickWait = {}, kickOf = new Map();
/* What talents do to cooldowns and lengths, from app/cooldowns.json: tools/cooldowns.py makes that file and says what is in it. */
let talented = {wait: {}, spec: {}, talents: {}, pvp: {}, sets: [], needs: {}, sooner: {}, unsure: {}};
let trinketUsers = new Set(), habits = new Map();

function seat(m) {
  m.mine = m.players.find(p => p.guid === m.me) || {name: "Unknown", rating: 0, index: -1};
  m.us = m.players.filter(p => p.side === "ally").sort((a, b) => (b === m.mine) - (a === m.mine));
  m.allies = m.us.filter(p => p !== m.mine);
  m.enemies = m.players.filter(p => p.side === "enemy");
  return m;
}
/* What can be judged with two teams: a match, or the rounds of a Solo Shuffle. */
const partsOf = m => m.rounds?.length ? m.rounds : [m];
/* Silence is a kick and a control in one: where it landed it did its job, whether it stopped a cast or not. */
function markLanded(m) {
  for (const e of m.events) if (e.type === "miss" && !e.landed && m.events.some(c => c.type === "cc" && c.id === e.id && c.by === e.by && c.on === e.on && Math.abs(c.t - e.t) < 0.3)) { e.landed = true; m.players[e.by].kicksUsed--; }
}
/* The log never says that Penance was kicked. The channel lasts up to two seconds, and whoever goes on with Holy spells right away or got Precognition was not. */
const HOLY = new Set(["Penance", "Flash Heal", "Power Word: Shield", "Power Word: Radiance", "Power Word: Life", "Smite", "Holy Fire", "Renew", "Plea", "Benediction", "Prayer of Mending", "Ultimate Penitence"]);
function markPenance(m) {
  for (const e of m.events) {
    if (e.type !== "miss" || e.landed || e.on === undefined) continue;
    const q = m.players[e.on], began = pressedAt(m, q, "Penance").findLast(t => t <= e.t && e.t - t < 1.7);
    if (began === undefined || [...HOLY].some(name => pressedAt(m, q, name).some(t => t > began && t < e.t + 1.9)) || (q.guards || []).some(([a, , name]) => name === "Precognition" && a >= e.t - 0.2 && a <= e.t + 0.7)) continue;
    kickNames.set(e.id, e.name);
    Object.assign(e, {type: "kick", kick: e.id, id: "47540", name: "Penance", fake: undefined});
    m.players[e.by].kicks++;
  }
}
function prepare(matches) {
  matches = matches.filter(m => m.kind !== "Rated BG" && !m.battle);
  const previous = {}, names = new Map(matches.flatMap(m => m.players).filter(p => p.name).map(p => [p.guid, p.name]));
  trinketUsers = new Set(); habits = new Map(); kickOf = new Map();
  findSessions(matches);
  for (const m of matches) {
    m.events ||= [];
    /* Someone who left at once never shows up by name in that match's log. */
    m.players.forEach((p, i) => { p.name ||= names.get(p.guid) || "Unknown"; p.index = i; });
    seat(m);
    /* Every round of a Solo Shuffle is a small match with teams of its own; `from` is when it began in the whole one. */
    m.rounds = (m.rounds || []).map((r, i) => seat({...r, id: `${m.id}#${i + 1}`, n: i + 1, whole: m, from: r.start - m.start, me: m.me, kind: m.kind, map: m.map, zone: m.zone, mmr: m.mmr, spells: m.spells, note: "",
      players: r.players.map((p, j) => ({...m.players[j], ...p}))}));
    [m, ...m.rounds].forEach(x => { markLanded(x); markPenance(x); markLonger(x); });
    m.enemyComp = comp(m.enemies.length ? m.enemies : m.players.filter(p => p !== m.mine));
    m.haystack = [m.map, m.kind, m.note, ...m.players.flatMap(p => [p.name, p.realm, spec(p.spec)])].join(" ").toLowerCase();
    /* The addon's scoreboard has what a match changed. Until it is saved, the next match's rating tells. */
    const key = m.me + m.kind, before = previous[key];
    if (before && before.mine.change === undefined && before.mine.rating && m.mine.rating) before.mine.change = m.mine.rating - before.mine.rating;
    previous[key] = m;
    if (m.kind === "Skirmish") m.players.forEach(p => { p.rating = 0; });
    for (const e of m.events) {
      if (e.by === undefined) continue;
      const p = m.players[e.by];
      if (e.type === "trinket") trinketUsers.add(p.guid);
      if ((e.type === "miss" || e.type === "kick") && KICK_RANGE[e.kick || e.id]) kickOf.set(p.guid + p.spec, e.kick || e.id);
      if (e.type === "def" && e.on === undefined) {
        const seen = p.guid + p.spec + session(m.start);
        habits.set(seen, (habits.get(seen) || new Map()).set(e.id, e.name));
      }
    }
  }
  matches.forEach(m => { m.change = m.mine.rating || m.mine.change ? m.mine.change : undefined; });
  return matches.reverse();
}

/* Battlegrounds stay apart: they have sessions of their own, no rule judges them, and nothing arenas are measured by comes from them. */
const outings = new Map(), sessionOf = m => m.battle ? outings.get(m.start) : session(m.start);
function prepareBattles(matches) {
  matches = matches.filter(m => m.battle);
  findSessions(matches, outings);
  for (const m of matches) {
    m.players.forEach((p, i) => { p.index = i; p.name ||= "Unknown"; });
    seat(m).rounds = [];
    m.mine.casts = m.mine.pressed; m.change = m.mine.change; m.mmr = m.mine.mmr ? [m.mine.mmr] : null;
    m.haystack = [m.map, m.kind, m.note, ...m.players.flatMap(p => [p.name, p.realm, p.spec ? spec(p.spec) : ""])].join(" ").toLowerCase();
  }
  return matches.reverse();
}
/* What you still had at a time in a battleground, each with its icon: your trinket, the defensives you pressed in it and those your arenas know you by. */
function stillYours(m, t) {
  const p = m.mine, trinkets = m.events.filter(e => e.type === "trinket"), used = trinkets.findLast(e => e.t < t), found = new Map();
  if ((trinkets.length || trinketUsers.has(p.guid)) && (!used || t - used.t >= trinketWait(p.spec))) found.set("Trinket", "336126");
  for (const [id, name] of [...walls(m, p), ...(p.casts || []).filter(([, id]) => cooldowns[id]?.[0] === "def").map(([, id]) => [id, m.spells[id]])])
    if (cooldowns[id]?.[1] >= 45 && !NO_SAVE.has(name) && !found.has(name) && isUp(m, p, id, name, t)) found.set(name, id);
  return [...found];
}

/* The defensives someone has: used in that session, or in half of their last matches. */
const walls = (m, p) => { const often = regulars.get(p.guid + p.spec); return new Map([...habits.get(p.guid + p.spec + session(m.start)) || [], ...often && m.start >= often.from ? often.names : []]); };
/* What someone still had when they died. */
function leftover(m, death) {
  const p = m.players[death.on], mine = m.events.filter(e => e.by === death.on && e.t < death.t);
  const used = mine.filter(e => e.type === "trinket").at(-1);
  const trinket = trinketUsers.has(p.guid) ? (!used || death.t - used.t >= trinketWait(p.spec) ? "ready" : "used") : null;
  const defensives = [...walls(m, p)].filter(([id, name]) => cooldowns[id]?.[1] >= 45 && !NO_SAVE.has(name) && name !== "Blessing of Sacrifice" && isUp(m, p, id, name, death.t) && !forbidden(m, death.on, name, death.t)).map(([, name]) => name);
  return {trinket, defensives};
}

/* In what happened, the spec says more than a name. Only when a spec is there twice does it take the name. */
const called = (m, p) => SPECS[p.spec] && m.players.filter(q => q.spec === p.spec).length === 1 ? SHORT[p.spec] : p.name;
const plain = (text, m) => text.replace(/\{(\d)\}/g, (_, i) => called(m, m.players[i]));
const possessive = (m, p) => p === m.mine ? "you" : p.name;

/* What the logs leave out: talent and item names, loaded once. */
let facts = {usual: {}, fallen: {}, counted: "", rarity: {}, rarer: {}, specs: {}, entries: {}, names: {}, sockets: {}, crafted: [], effects: {}, enchants: {}};
/* The class of an item's rarity. Where its bonuses are unknown it counts as the rarest one seen in a match. */
let rarest = new Map();
const rarity = (id, bonus) => bonus?.map(b => facts.rarer[b]).filter(Boolean).at(-1) || facts.rarity[id] || 0;

/* The most important kinds first, six at most, then in order of time. */
const slipped = (m, p, light) => verdict(m, p).bad.filter(x => LIGHT.has(x.key) === light).slice(0, 6).sort((a, b) => a.t - b.t);
const mistakes = (m, p) => [...slipped(m, p, false), ...slipped(m, p, true)];
/* Someone fell to 40% or lower outside every known burst: an attempt too, just without a big cooldown. Two dips count as one
   until the player is back above 60%. */
function dips(m, taken) {
  if (!m.enemies.length) return [];
  return m.players.flatMap(p => {
    const found = []; let dip = null;
    for (const [s, v] of Object.entries(p.hp || {}).map(([s, v]) => [+s, v]).sort((a, b) => a[0] - b[0])) {
      if (v <= 40 && !dip) found.push(dip = {start: s, end: s, low: v});
      else if (dip && (v > 60 || s - dip.end > 15)) dip = v <= 40 ? (found.push({start: s, end: s, low: v}), found.at(-1)) : null;
      if (dip) { dip.end = s; dip.low = Math.min(dip.low, v); }
    }
    return found.filter(x => !taken.some(({w, d}) => w ? w.target === p.index && w.t - 3 <= x.end && x.start <= w.end + 5 : d.on === p.index && x.start <= d.t + 1 && x.end >= d.t - 8)).filter(x => !m.events.some(e => e.type === "death" && e.on === p.index && e.t >= x.start && e.t <= x.end + 10)).map(x => ({t: x.start - 3, w: {t: x.start - 3, end: x.end, side: p.side === "ally" ? "enemy" : "ally", spells: [], target: p.index, low: x.low, killed: null,
      answers: m.events.filter(e => (e.type === "def" || e.type === "trinket") && (e.by === p.index || e.on === p.index) && e.t >= x.start - 4 && e.t <= x.end).map(e => [e.by, e.name, e.id, e.t])}}));
  });
}
/* The death a burst ended in: its own, or one within 10 seconds that no healing above half health came before. */
function fatal(m, w) {
  const on = w.killed ?? w.target, d = m.events.find(e => e.type === "death" && e.on === on && e.t >= w.t && e.t <= w.end + 10);
  if (!d || w.killed !== null && d.t <= w.end + 3) return d;
  const hp = Object.entries(m.players[on].hp || {}).map(([s, v]) => [+s, v]).filter(([s]) => s >= w.t && s <= d.t), low = hp.findIndex(([, v]) => v <= Math.max(w.low, 20));
  return low < 0 || hp.slice(low).some(([, v]) => v > 50) ? undefined : d;
}
/* When the target of a burst was lowest. */
const lowAt = (m, w) => { const hp = Object.entries(m.players[w.target].hp || {}).map(([s, v]) => [+s, v]).filter(([s]) => s >= w.t - 1 && s <= w.end + 3); return hp.length ? hp.reduce((a, b) => b[1] < a[1] ? b : a)[0] : w.t + 3; };
/* The kill attempts and deaths of a match. Bursts that never got the target below 70% are left out: nobody was close to dying.
   Several bursts into one death are one attempt, and the last of them says what it took. */
function attempts(m) {
  const deaths = m.events.filter(e => e.type === "death"), ends = new Map(), moments = [];
  for (const w of m.windows || []) { const d = fatal(m, w), known = d && ends.get(d); if (known) { known.w = w; continue; } const x = {t: w.t, w, d}; if (d) ends.set(d, x); moments.push(x); }
  deaths.filter(d => !ends.has(d)).forEach(d => moments.push({t: d.t - 6, d}));
  return [...moments, ...dips(m, moments)].filter(({w, d}) => d || w.low <= 70).map(x => ({...x, at: x.d ? x.d.t : lowAt(m, x.w)})).sort((a, b) => a.t - b.t);
}
const attacked = (m, {w, d}) => w ? w.side === "ally" : m.players[d.on].side === "enemy";
/* `go` turns a time into what makes a button jump there. */
/* The three spells that did the most in the last seconds of a life. */
const causes = d => [...Map.groupBy(d.last || [], r => r[2]).values()].map(rs => [rs[0], sum(rs, r => r[4])]).sort((a, b) => b[1] - a[1]).slice(0, 3);
/* What decides an attempt: the target's trinket when it began, and how long the healer beside them was controlled. */
function decided(m, {t, w, d}) {
  const on = d ? d.on : w.target, q = m.players[on], from = w ? w.t : t, to = d ? d.t : w.end, trinket = leftover(m, {on, t: from}).trinket;
  const healer = m.players.find(p => p.side && p.side === q.side && p !== q && HEALERS.has(p.spec));
  let held = 0, end = from;
  if (healer) for (const e of m.events.filter(e => counted(e) && e.on === healer.index && e.t < to && e.end > from).sort((a, b) => a.t - b.t)) { held += Math.max(0, Math.min(to, e.end) - Math.max(end, e.t)); end = Math.max(end, Math.min(to, e.end)); }
  return {q, trinket, healer, held};
}
/* Seconds of the last few before `t` in which your own healer could act but not see you. */
function unseenBy(m, p, t, last = 6) {
  const healer = m.players.find(q => q.side && q.side === p.side && q !== p && HEALERS.has(q.spec)); if (!p.heal || !healer) return {n: 0, healer};
  let n = 0; for (let s = Math.max(0, Math.floor(t - last)); s < t; s++) n += p.heal[s] === "0" && !m.events.some(e => (e.type === "cc" && e.on === healer.index && (HARD.has(e.cat) || e.cat === "silence") && e.t <= s && e.end > s) || (e.type === "death" && e.on === healer.index && e.t <= s) || (e.type === "cc" && e.on === p.index && HARD.has(e.cat) && e.t <= s - 1 && e.end > s));
  return {n, healer};
}
const EXTERNAL = new Set(["Roar of Sacrifice", "Ironbark", "Pain Suppression", "Guardian Spirit", "Life Cocoon", "Blessing of Protection", "Lay on Hands", "Blessing of Sacrifice", "Time Dilation", "Guardian of the Forgotten Queen"]);
/* What keeps a mate alive: externals and the big heals. */
const RESCUE = new Set([...EXTERNAL, "Healing Tide Totem", "Ascendance", "Spirit Link Totem", "Restoral", "Revival", "Invoke Chi-Ji", "Invoke Yu'lon", "Rewind", "Emerald Communion", "Ultimate Penitence", "Power Word: Barrier", "Aura Mastery", "Incarnation: Tree of Life", "Tranquility", "Apotheosis", "Divine Hymn", "Holy Word: Serenity", "Nature's Swiftness", "Ancient of Lore", "Blessing of Spellwarding", "Rescue", "Rallying Cry", "Anti-Magic Zone", "Darkness"]);
/* What a team still had when one of them died: the dead their trinket and defensives, the others what could have saved them.
   Only buttons someone was seen using that day count. Cooldowns are fresh in every round of a Solo Shuffle, so only this round matters. */
function readyAt(m, d) {
  const dead = m.players[d.on], team = m.players.filter(p => p.side === dead.side && (p === dead || !m.events.some(e => e.type === "death" && e.on === p.index && e.t <= d.t)));
  return team.sort((a, b) => (b === dead) - (a === dead) || HEALERS.has(b.spec) - HEALERS.has(a.spec)).map(p => {
    const left = leftover(m, {on: p.index, t: d.t}), key = p.guid + p.spec + session(m.start), had = [];
    if (left.trinket === "ready" && (p === dead || HEALERS.has(p.spec) && free(m, p, d.t - 3, d.t) < 3)) had.push("Trinket");
    if (p === dead) had.push(...left.defensives);
    else for (const [id, name] of new Map([...(habits.get(key) || []), ...(externals.get(key) || [])])) if (RESCUE.has(name) && cooldowns[id] && cooldowns[id][0] !== "off" && isUp(m, p, id, name, d.t) && !forbidden(m, d.on, name, d.t)) had.push(name);
    return {p, had: unique(had).filter(name => spellIds.has(name))};
  }).filter(x => x.had.length);
}
/* What weighs most first; the same thing twice counts once. */
const weightiest = (r, p) => { const seen = new Set(), rank = x => LESSONS.findIndex(l => l.key === x.key); return mistakes(r, p).sort((a, b) => weigh(b.key) - weigh(a.key) || rank(a) - rank(b)).filter(x => !seen.has(x.short(x)) && seen.add(x.short(x))); };
const praised = (r, p) => [...verdict(r, p).good];
/* Everything said about one player, with one verdict for each press: `at` is when it was pressed, `t` when it showed.
   Several mistakes in one press are the weightiest of them, the others are kept in `also`. A press that worked out is no slip,
   and what is left of a heavy mistake is no good play. Nobody makes a mistake after their death. */
const verdicts = new Map();
function verdict(m, p) {
  const key = `${m.id}:${p.index}`; if (verdicts.has(key)) return verdicts.get(key);
  const dead = m.events.find(e => e.type === "death" && e.on === p.index)?.t ?? Infinity, named = x => x.id === undefined ? null : m.spells?.[x.id] || m.events.find(e => String(e.id) === String(x.id))?.name || String(x.id);
  const times = x => [x.t, x.at ?? x.t], same = (a, b) => named(a) !== null && named(a) === named(b) && times(a).some(s => times(b).some(t => Math.abs(s - t) <= 1));
  /* A kick into nothing gives them Precognition, and everything that fails on it afterwards is that same mistake. */
  const caused = (a, b) => a.key === "miss" && b.key === "immune" && b.up === "Precognition" && b.on === a.on && b.t >= a.t && b.t - a.t < 5;
  const found = !m.enemies.length ? [] : LESSONS.flatMap((l, rank) => l.find(m, p)[1].filter(x => x.t <= dead).map(x => ({...x, key: l.key, short: l.short, rank}))), kept = [];
  for (const x of [...found].sort((a, b) => weigh(b.key) - weigh(a.key) || a.rank - b.rank || a.t - b.t)) {
    const first = kept.find(y => same(x, y) || caused(y, x)) || found.find(y => caused(y, x));
    first ? (first.also ||= []).push(x.short(x)) : kept.push(x);
  }
  const plays = PLAYS.flatMap((f, sort) => f(m, p).map(x => ({...x, sort}))), heavy = kept.filter(x => HEAVY.has(x.key));
  const good = plays.filter(x => !heavy.some(y => same(x, y))), bad = kept.filter(x => HEAVY.has(x.key) || !good.some(y => same(x, y))).sort((a, b) => a.rank - b.rank || a.t - b.t);
  verdicts.set(key, {good, bad});
  return verdicts.get(key);
}
const SOLID = e => HARD.has(e.cat) || e.cat === "silence";

/* What can be measured per player and minute, with the icon it has everywhere. */
const minutes = m => Math.max(0.5, m.duration / 60);
const GAUGES = [
  ["damage", "Damage", "sword", (m, p) => p.damage / minutes(m)], ["healing", "Healing", "heal", (m, p) => p.healing / minutes(m)],
  ["ccDone", "CC dealt", "lock", (m, p) => p.ccDone / minutes(m)], ["ccTaken", "CC taken", "wait", (m, p) => p.ccTaken / minutes(m)]];
let scales = new Map(), histories = new Map();
const counts = m => m.enemies.length && m.duration >= 30;
/* Numbers in order, many times quicker than a sort that has to ask for every pair. */
const ascending = xs => Float64Array.from(xs).sort();
/* Every value ever seen per spec, sorted, and the matches of every player, newest first. */
function measure() {
  const real = all.flatMap(partsOf).filter(counts), seen = real.flatMap(m => m.players.map(p => ({m, p})));
  histories = Map.groupBy(seen, x => x.p.guid + x.p.spec + x.m.kind);
  scales = new Map();
  for (const [key, , , get] of GAUGES) for (const [group, of] of [["spec", p => p.spec], ["role", p => HEALERS.has(p.spec) ? "healer" : "dps"]])
    for (const [who, xs] of Map.groupBy(seen, x => of(x.p))) { if (group === "role" || xs.length >= 12) scales.set(key + who, ascending(xs.map(x => get(x.m, x.p))));
      const rounds = xs.filter(x => x.m.kind === "Solo Shuffle"); if (group === "role" || rounds.length >= 12) scales.set(key + who + "round", ascending(rounds.map(x => get(x.m, x.p)))); }
  scores.clear(); openings.clear(); verdicts.clear();
}
/* How much more than this player's average of the last 40 matches, as a share. Nothing below 5 matches. */
function usual(m, p, get) {
  const past = (histories.get(p.guid + p.spec + m.kind) || []).filter(x => x.m !== m).slice(0, 40).map(x => get(x.m, x.p));
  if (past.length < 5 || !counts(m)) return null;
  const mean = sum(past, v => v) / past.length, spread = Math.sqrt(sum(past, v => (v - mean) ** 2) / (past.length - 1)), now = get(m, p);
  return {mean, now, off: mean ? now / mean - 1 : 0, rare: spread ? Math.abs(now - mean) / spread : 0};
}
/* What a spec usually does at this rating, from wowarenalogs.com: damage and healing a second and how many players that is. */
const bandOf = m => { const at = m.mmr?.[0] ? (m.mmr[0] + m.mmr[1]) / 2 : m.mine.rating; return !at ? "all" : at < 1400 ? "0" : at < 1800 ? "1400" : at < 2100 ? "1800" : "2100"; };
const BAND = {0: "below 1400", 1400: "at 1400 to 1799", 1800: "at 1800 to 2099", 2100: "at 2100+", all: "of all ratings"};
function usualOf(m, p) {
  for (const band of [bandOf(m), "all"]) { const found = facts.usual[bracketOf(m)]?.[band]?.[p.spec]; if (found) return {dps: found[0], hps: found[1], n: found[2], where: BAND[band]}; }
  return null;
}
/* A rough score out of 10: damage or healing next to the average of that spec and next to the others with that role in the same match, crowd control dealt and taken,
   good kicks, avoided control, other good plays, mistakes, deaths and who won. Good plays weigh little: more of them are known for some classes than for others. Gear never counts. */
const scores = new Map();
function score(m, p) {
  const key = m.id + p.index;
  if (scores.has(key)) return scores.get(key);
  if (m.rounds?.length) {
    const each = m.rounds.map(r => [r, score(r, r.players[p.index])]).filter(x => x[1]);
    scores.set(key, each.length ? {total: sum(each, x => x[1].total) / each.length, note: "Average of the rounds. Each round has its own score",
      parts: each.map(([r, s]) => { const won = r.result && (r.result === "Win") === (r.players[p.index].side === "ally"); return {icon: won ? "up" : "less", text: `Round ${r.n}, ${won ? "won" : "lost"}`, mark: s.total.toFixed(1)}; })} : null);
    return scores.get(key);
  }
  if (!counts(m)) return null;
  const healer = HEALERS.has(p.spec), parts = [], scaleOf = name => { const kind = m.kind === "Solo Shuffle" ? "round" : ""; return scales.get(name + p.spec + kind) || scales.get(name + (healer ? "healer" : "dps") + kind) || []; };
  const rank = (gauge, weight) => { const [name, text, icon, get] = GAUGES.find(g => g[0] === gauge), scale = scaleOf(name), better = scale.filter(v => v < get(m, p)).length / Math.max(1, scale.length - 1);
    parts.push({icon, text: `${text} beats ${Math.round(Math.min(1, better) * 100)}%`, points: (Math.min(1, better) - 0.5) * weight}); };
  /* Less is better here. How much control a healer sits in says more about who wins than for the others. */
  const calm = weight => { const scale = scaleOf("ccTaken"), mine = p.ccTaken / minutes(m), better = Math.min(1, scale.filter(v => v > mine).length / Math.max(1, scale.length - 1));
    parts.push({icon: "wait", text: `Less time in CC than ${Math.round(better * 100)}%`, points: (better - 0.5) * weight}); };
  const norm = usualOf(m, p), icon = healer ? "heal" : "sword", name = healer ? "Healing" : "Damage";
  if (norm) { const off = (healer ? p.healing : p.damage) / (m.fight || m.duration) / (healer ? norm.hps : norm.dps) - 1, whole = Math.round(Math.abs(off) * 100);
    parts.push({icon, text: whole ? `${name} ${whole}% ${off > 0 ? "above" : "below"} average` : `${name} average`, points: Math.max(-1, Math.min(1, off / 0.5)) * 1.5}); }
  else rank(healer ? "healing" : "damage", 3);
  const done = q => healer ? q.healing : q.damage, rivals = m.players.filter(q => q !== p && HEALERS.has(q.spec) === healer && done(q)), usually = sum(rivals, done) / rivals.length;
  if (rivals.length) { const off = done(p) / usually - 1, whole = Math.round(Math.abs(off) * 100), them = healer ? "the other healer" : `the other ${rivals.length === 1 ? "damage dealer" : "DPS"}`;
    parts.push({icon, text: whole ? `${whole}% ${off > 0 ? "more" : "less"} than ${them}` : `As much as ${them}`, points: Math.max(-1, Math.min(1, off / 0.4)) * (healer ? 1.2 : 2)}); }
  rank("ccDone", 2); calm(healer ? 2.5 : 1.5);
  const {good: plays, bad: slips} = verdict(m, p), of = kind => plays.filter(x => x.kind === kind).length, good = of(undefined), kicked = of("kick"), dodged = of("dodge"), wrong = slips.map(x => x.key).filter(key => key !== "idle"), bad = wrong.length, listed = mistakes(m, p).length || bad;
  if (kicked) parts.push({icon: "stop", text: `${kicked} good ${kicked === 1 ? "kick" : "kicks"}`, points: Math.min(1.5, kicked * 0.5)});
  if (dodged) parts.push({icon: "shield", text: `Avoided CC or burst ${dodged === 1 ? "once" : `${dodged} times`}`, points: Math.min(1.5, dodged * 0.5)});
  if (good) parts.push({icon: "star", text: `${good} good ${good === 1 ? "play" : "plays"}`, points: Math.min(0.8, good * 0.2)});
  if (bad) parts.push({icon: "alert", text: `${listed} ${listed === 1 ? "mistake" : "mistakes"}`, points: -Math.min(2.4, sum(wrong, weigh) * 0.35)});
  if (p.deaths) parts.push({icon: "death", text: "Died", points: -1});
  if (m.result === "Win" || m.result === "Loss") { const won = (m.result === "Win") === (p.side === "ally"); parts.push({icon: won ? "up" : "less", text: won ? "Won" : "Lost", points: won ? 0.7 : -0.7}); }
  const found = {total: Math.max(0, Math.min(10, 5.9 + sum(parts, x => x.points))), parts, note: norm && `${name} next to ${norm.n} games of SPEC ${norm.where} (wowarenalogs.com), CC next to your own matches`};
  scores.set(key, found);
  return found;
}
const bracketOf = m => m.kind in {"2v2": 1, "3v3": 1, "Solo Shuffle": 1} ? m.kind : m.players.length > 4 ? "3v3" : "2v2";
/* Yards, five more are allowed for movement. What interrupts and is not in here, like the stun of a pet, is nobody's kick. */
const KICK_RANGE = {147362: 40, 187707: 5, 57994: 30, 2139: 40, 47528: 15, 6552: 5, 96231: 5, 106839: 13, 1766: 5, 183752: 10, 351338: 25, 15487: 40, 116705: 5, 78675: 40, 19647: 40, 132409: 40, 115781: 40, 171138: 40};
/* Where one spec has it otherwise than the rest of its class: Wind Shear for Restoration, Nature's Swiftness of druids with a PvP talent, Fortifying Brew for Brewmaster, Disrupt for Devourer. */
const SPEC_WAITS = {"264/57994": 30, "105/132158": 120, "268/115203": 360}, SPEC_RANGE = {"1480/183752": 30};
/* These hold through some damage, so breaking them is no mistake. */
const TOUGH = new Set(["Psychic Scream", "Fear", "Howl of Terror", "Intimidating Shout", "Blinding Light", "Blinding Sleet", "Sigil of Misery", "Song of Chi-Ji", "Seduction", "Sleep Walk"]);
const NOT_KICKABLE = new Set(["Capacitor Totem", "War Stomp", "Haymaker", "Unstable Affliction"]);
const NO_SAVE = new Set(["Spirit of Redemption", "Spiritwalker's Grace", "Spirit Walk", "Evangelism", "Nature's Swiftness", "Zen Focus Tea", "Disarm", "Bladestorm", "Avenging Crusader", "Stasis", "Berserker Shout", "Berserker Rage",
  "Lichborne", "Shield of Vengeance", "Tyr's Deliverance", "Demonic Circle: Teleport", "Rescue", "Transcendence: Transfer", "Cauterized", "Hand of Divinity", "Reverse Magic", "Nether Ward", "Searing Glare", "Soul Rip", "Aura Mastery", "Time Stop", "Cauterizing Flame"]);
const hardOn = (m, p) => m.events.filter(e => e.type === "cc" && e.on === p.index && HARD.has(e.cat));
/* Seconds between a and b in which a player was free to act. */
function free(m, p, a, b) {
  let n = b - a, from = a;
  for (const e of hardOn(m, p).sort((x, y) => x.t - y.t)) { const l = Math.max(from, e.t), r = Math.min(b, e.end); if (r > l) { n -= r - l; from = r; } }
  return n;
}
/* The longest of those stretches: two halves of a second each are no time to do something. */
function stretch(m, p, a, b) {
  let most = 0, from = a;
  for (const e of hardOn(m, p).sort((x, y) => x.t - y.t)) if (e.end > from && e.t < b) { most = Math.max(most, e.t - from); from = Math.max(from, e.end); }
  return Math.max(most, b - from);
}
const fallen = (m, q, t) => m.events.some(e => e.type === "death" && e.on === q.index && e.t <= t);
/* The lowest health of anyone of a side between two times. The dead don't count, nor does whoever is named. */
const lowest = (m, side, a, b, but) => Math.min(100, ...m.players.filter(q => q.side === side && q !== but && !fallen(m, q, a)).flatMap(q => [level(q, a), ...Object.entries(q.hp || {}).filter(([s]) => s > a && s <= b).map(x => x[1])]));
const foeOf = p => p.side === "ally" ? "enemy" : "ally";
/* Alone against all of them nobody lives long, whatever is pressed. In the recorded matches such a side won 3 times out of 307. */
const alone = (m, p, t) => { const mates = m.players.filter(q => q.side === p.side && q !== p), foes = m.players.filter(q => q.side && q.side !== p.side); return mates.length > 0 && foes.length > 1 && mates.every(q => fallen(m, q, t)) && !foes.some(q => fallen(m, q, t)); };
/* These can be pressed out of a stun. None of the healing ones can be out of a silence. */
const STUNNED = new Set(["Pain Suppression", "Guardian Spirit", "Roar of Sacrifice"]);
function able(m, p, name, a, b) {
  let n = b - a, from = a;
  for (const e of m.events.filter(e => e.type === "cc" && e.on === p.index && (HARD.has(e.cat) ? !(e.cat === "stun" && STUNNED.has(name)) : e.cat === "silence" && HEALERS.has(p.spec))).sort((x, y) => x.t - y.t)) { const l = Math.max(from, e.t), r = Math.min(b, e.end); if (r > l) { n -= r - l; from = r; } }
  return n;
}
/* How long a crowd control lasts when nothing ends it early, learned from all matches: the first one and the shortened ones apart. */
let lasting = new Map();
const wouldLast = e => { const [add, by] = e.longer || [0, 1], usual = lasting.get(e.name + 0);
  return lasting.get(lengthKey(e)) ?? (e.longer ? undefined : lasting.get(e.name + (e.dr || 0))) ?? (usual ? usual * by + add : e.end - e.t) / (e.dr ? 2 : 1); };
const lengthKey = e => e.name + (e.dr || 0) + (e.longer ? "/" + e.longer : "");
/* Talents of whoever cast it make a control longer or shorter. Such ones are measured apart. */
function markLonger(m) {
  for (const e of m.events) if (e.type === "cc" && e.by !== undefined) { const [add, by] = longer(m.players[e.by], e.id); if (add || by !== 1) e.longer = [add, by]; }
}
/* The crowd control a trinket ended, with the seconds it still had. What was gone a moment before it did not end. */
const broken = (m, use) => use.broke && !use.broke.length ? undefined : hardOn(m, m.players[use.by]).filter(e => e.t < use.t && Math.abs(e.end - use.t) <= 0.4).map(e => ({e, left: Math.max(0, wouldLast(e) - (use.t - e.t))})).sort((a, b) => b.left - a.left)[0];
/* Nobody is bursting and the whole team stays above 70% health. */
/* How long someone waited with the trinket while it was already needed: from the start of the crowd control, or of the burst if that came later. */
const waited = (m, p, use, e) => { const burst = (m.windows || []).find(w => w.side !== p.side && w.t <= use.t && w.end >= use.t); return burst ? use.t - Math.max(e.t, burst.t) : 0; };
const LATE = 2.5;
const calm = (m, p, t, theirs) => !(m.windows || []).some(w => !(theirs && w.side === p.side) && w.t - 1 <= t && t <= w.end + 1) && m.players.filter(q => q.side === p.side).every(q => Object.entries(q.hp || {}).every(([s, v]) => s < t - 2 || s > t + 4 || v > 70));
const usedBy = (m, p, type) => m.events.filter(e => e.type === type && e.by === p.index);
const usedByAll = (m, side, name) => m.events.filter(e => (e.type === "def" || e.type === "off") && e.name === name && m.players[e.by]?.side === side);
const across = (m, p, e) => e.by !== undefined && m.players[e.by].side !== p.side;

/* Every lesson counts moments (what went wrong) out of chances (how often it could have), for one player of a match. */
/* Trades: what a team spent to answer a burst. Only buttons pressed against damage count as a wall. Vanish, healing boosts and the like
   are pressed for other reasons too, and an immunity can be meant for crowd control. */
const IMMUNE = new Set(["Aspect of the Turtle", "Ice Block", "Divine Shield", "Blessing of Protection", "Blessing of Spellwarding", "Cloak of Shadows", "Netherwalk", "Burrow", "Guardian of the Forgotten Queen"]);
const NO_WALL = new Set(["Vanish", "Greater Invisibility", "Ascendance", "Ultimate Penitence", "Incarnation: Tree of Life", "Tranquility", "Divine Hymn", "Apotheosis", "Emerald Communion", "Rain from Above", "Mirror Image", "Lichborne", "Tyr's Deliverance", "Anti-Magic Zone", "Darkness", "Invoke Chi-Ji", "Invoke Yu'lon", "Invoke Niuzao", "Shield of Vengeance", "Demonic Healthstone"]);
const isWall = (id, name, least = 60) => cooldowns[id]?.[0] === "def" && cooldowns[id][1] >= least && !NO_SAVE.has(name) && !NO_WALL.has(name);
const isTrinket = id => ["336126", "59752"].includes(String(id));
const level = (p, t) => { const s = Object.keys(p.hp || {}).map(Number).filter(x => x <= t); return s.length ? p.hp[Math.max(...s)] : 100; };
const healerHeld = (m, side, t) => m.events.some(e => e.type === "cc" && SOLID(e) && m.players[e.on]?.side === side && HEALERS.has(m.players[e.on].spec) && e.t <= t + 1.5 && e.end >= t + 0.5);
const price = (m, by, id) => usually(m.players[by], id)[1];
/* Both sides of a burst: the big cooldowns in it and the walls and trinkets it cost, with what they are worth in seconds. */
function trade(m, w) {
  const once = list => list.filter((x, i) => list.findIndex(y => y[0] === x[0] && y[1] === x[1]) === i);
  const spent = once(w.spells.filter(s => cooldowns[s[2]]?.[1] >= 60)), paid = once(w.answers.filter(a => isTrinket(a[2]) || isWall(a[2], a[1])));
  return {spent, paid, cost: sum(spent, s => price(m, s[0], s[2])), worth: sum(paid, a => price(m, a[0], a[2]))};
}
/* Not immune, but most hits of one school miss. */
/* The control of the same kind that a player's DR came from, 20 seconds back at most. The silence of Unstable Affliction gives none. */
const drFrom = (m, on, cat, t) => m.events.filter(e => e.type === "cc" && e.on === on && e.cat === cat && e.id !== "196364" && e.t < t && t - e.end < 20.2).sort((a, b) => b.t - a.t)[0];
const because = (m, p, from) => `DR from ${from.by === p.index || from.by === undefined ? "" : `{${from.by}} `}${from.name}`;
/* Nobody is just immune: what was up, what they were already in, or whose control used up the DR. */
const immune = (m, p, reason, soon) => { if (!reason) return "immune, reason not in the log"; const [kind, name, , by] = reason;
  return kind === "dr" ? `immune, ${because(m, p, {name, by})}${soon ? ", a second too early" : ""}` : kind === "in" ? `immune, already in ${name}` : kind === "after" ? `immune right after ${name}` : `immune in ${name}`; };
/* The DR would have been gone a moment later. */
const almost = (m, on, reason, t) => { const from = reason?.[0] === "dr" && drFrom(m, on, m.events.find(e => e.type === "cc" && e.name === reason[1])?.cat, t); return !!from && t - from.end >= 18.5; };
const MAGIC_ONLY = new Set(["Cloak of Shadows", "Anti-Magic Shell", "Blessing of Spellwarding", "Diffuse Magic"]), PHYSICAL = new Set(["Hunter", "Rogue", "Warrior"]);
const AVOID = new Set(["Evasion", "Die by the Sword"]);
const SOFTENS = new Set(["Pain Suppression", "Survival of the Fittest", "Obsidian Scales", "Blur", "Divine Protection", "Barkskin", "Ironbark", "Astral Shift", "Icebound Fortitude", "Die by the Sword", "Evasion", "Unending Resolve", "Guardian Spirit", "Life Cocoon", "Time Dilation", "Dispersion", "Touch of Karma", "Fortifying Brew", "Blessing of Sacrifice", "Spirit Link Totem", "Survival Instincts", "Feint", "Diffuse Magic", "Enraged Regeneration", "Shield Wall", "Ardent Defender", "Guardian of Ancient Kings"]);
/* Defensives for someone else, and who was seen using one that day. */
let externals = new Map();
/* Magic that every healer can take off a mate, and whatever else healers were seen dispelling. A dispel is back after 8 seconds. */
const DISPEL = 8, MAGIC = ["Hammer of Justice", "Polymorph", "Freezing Trap", "Fear", "Psychic Scream", "Howl of Terror", "Mortal Coil", "Blinding Light", "Dragon's Breath", "Ring of Frost", "Sleep Walk", "Seduction", "Song of Chi-Ji"];
const CLEANSES = new Set(["Purify", "Cleanse", "Nature's Cure", "Purify Spirit", "Detox", "Naturalize"]);
/* Taken off now and then all the same, but by Mass Dispel, a dispel for enemies or a talent only druids and shamans have. The Imprison of that number is a talent nothing dispels. */
const NEVER_OFF = new Set(["Cyclone", "Mind Control"]), takesOff = (p, e) => dispellable.has(e.name) && e.id !== "221527" && (e.name !== "Hex" || p.spec === 105 || p.spec === 264);
let dispellable = new Set(MAGIC);
/* A trinket could be anyone's, and so could the spell of a class that is there twice. */
const whose = (m, a) => isTrinket(a[2]) || m.players.filter(p => p.side === m.players[a[0]].side && SPECS[p.spec]?.[1] === SPECS[m.players[a[0]].spec]?.[1]).length > 1 ? `{${a[0]}}` : "";
const spell = a => isTrinket(a[2]) ? "Trinket" : a[1];
/* Healing that saves whoever is low, though it is cast on nobody in particular. */
const GROUP = new Set(["Tranquility", "Incarnation: Tree of Life", "Nature's Swiftness", "Divine Hymn", "Apotheosis", "Ascendance", "Ultimate Penitence", "Power Word: Barrier", "Anti-Magic Zone", "Darkness", "Invoke Chi-Ji", "Invoke Yu'lon",
  "Revival", "Restoral", "Emerald Communion", "Rewind", "Spirit Link Totem", "Healing Tide Totem", "Aura Mastery", "Avenging Crusader", "Avenging Wrath", "Rallying Cry", "Tyr's Deliverance", "Zephyr", "Stasis", "Evangelism"]);
/* Everything that kept a target alive through a burst: also what was already running, and what the team did. */
const saves = (m, w) => m.events.filter(e => (e.type === "def" || e.type === "trinket") && e.t <= w.end && Math.max(e.end ?? e.t, e.t + (GROUP.has(e.name) ? 3 : 0)) >= w.t
  && (e.by === undefined || m.players[e.by]?.side === m.players[w.target].side) && (e.on === w.target || (e.on === undefined && (e.by === w.target || (GROUP.has(e.name) && m.players[e.by]?.side === m.players[w.target].side)))));
/* What a healer can press against control on its way: seconds until it is back, and the PvP talent it needs. Without one it counts once it was pressed in that match. */
const ANSWERS = {"Fade": [25, "408557", "586"], "Grounding Totem": [25, "204336", "204336"], "Shadowmeld": [120]};
/* Damage dealers who can take control off a mate: which, and seconds until it is back. */
const FEARS = new Set(["Fear", "Psychic Scream", "Howl of Terror", "Intimidating Shout", "Mortal Coil"]), curse = e => e.name === "Hex";
const HELPS = {"Remove Curse": [8, curse], "Remove Corruption": [8, curse], "Cleanse Spirit": [8, curse], "Blessing of Sanctuary": [60, e => e.cat === "stun" || e.cat === "silence" || FEARS.has(e.name)]};
let helpers = new Map();
/* Crowd control around the player or in front of them, which needs nobody as a target. */
const AROUND = new Set(["Psychic Scream", "Howl of Terror", "Intimidating Shout", "Leg Sweep", "Chaos Nova", "Dragon's Breath", "Shockwave", "Blinding Light", "Blinding Sleet", "Incapacitating Roar", "Capacitor Totem", "Song of Chi-Ji"]);
/* Everything the talents, PvP talents, set and spec of a player change, by spell. Null if the log didn't say what they had. */
const changed = new WeakMap();
function changesOf(p) {
  if (!p.talents?.length) return null;
  if (changed.has(p.talents)) return changed.get(p.talents);
  const found = new Map(), worn = new Set((p.gear || []).map(([id]) => id)), add = (rows, rank = 1) => { for (const [kind, value, ...spells] of rows || []) for (const id of spells) {
    if (!found.has(id)) found.set(id, []); found.get(id).push([kind, Array.isArray(value) ? value[Math.min(rank || 1, value.length) - 1] : value]); } };
  add(talented.spec[p.spec]); p.talents.forEach((entry, i) => add(talented.talents[entry], p.ranks?.[i])); for (const id of p.pvp || []) add(talented.pvp[id]);
  for (const [items, pieces, spec, rows] of talented.sets) if ((!spec || spec === p.spec) && items.filter(id => worn.has(id)).length >= pieces) add(rows);
  changed.set(p.talents, found); return found;
}
const longer = (p, id) => (changesOf(p)?.get(+id) || []).reduce(([add, by], [kind, value]) => kind === "l" ? [add + value, by] : kind === "l%" ? [add, by * (1 + value / 100)] : [add, by], [0, 1]);
const hasOne = (p, by) => by === 1 || !!by && (by[0].some(entry => p.talents?.includes(entry)) || by[1].some(id => p.pvp?.some(x => +x === id)));
/* A button or proc that takes a talent this player didn't have in that match. */
const lacks = (p, id) => !!p.talents?.length && !!talented.needs[id] && !hasOne(p, talented.needs[id]);
/* What someone does in a fight brings it back sooner: how much nobody can say. Whatever is worked out for it is the latest it can be. */
const comesSooner = (p, id) => hasOne(p, talented.sooner[id]);
/* How soon a spell comes back, as [charges, seconds]: without talents, as this player's talents have it, and as it was seen. Nobody presses sooner than
   possible, so what someone showed themselves has the last word, then their spec if nearly everyone there with such talents is faster. */
let returns = new Map(), ccWait = new Map();
const baseWait = (id, spec) => SPEC_WAITS[spec + "/" + id] || cooldowns[id]?.[1] || kickWait[id] || facts.names["cd/" + id]?.[0] || ccWait.get(String(id)) || 0;
function byTalents(p, id) {
  const base = talented.wait[id], mine = base && changesOf(p); if (!mine) return null;
  let [wait, charges = 1] = [base].flat(), share = 1;
  for (const [kind, value] of mine.get(+id) || []) { if (kind === "s") wait += value; if (kind === "n") charges += value; if (kind === "%") share *= 1 + value / 100; }
  return [Math.max(1, charges), Math.round(wait * share * 10) / 10];
}
const expected = (p, id) => byTalents(p, id) || [1, baseWait(id, p.spec)];
const usually = (p, id) => { if (isTrinket(id)) return [1, trinketWait(p.spec)]; const x = expected(p, id), key = `${p.spec}/${id}/${x}`; return returns.get(p.guid + key) || returns.get(key) || x; };
/* When it is back for certain. What a fight brings back sooner than the talents say was only sooner in those fights. */
const comes = (p, id) => comesSooner(p, id) ? expected(p, id) : usually(p, id);
function learnReturns() {
  const spans = new Map(), long = new Map(), early = xs => ascending(xs)[Math.floor(xs.length / 5)];
  for (const m of all.flatMap(partsOf)) for (const p of m.players) for (const [id, times] of presses(p)) {
    if (times.length < 2) continue;
    if (!long.has(id)) long.set(id, (talented.wait[id] ? [talented.wait[id]].flat()[0] : baseWait(id)) >= 15);
    if (!long.get(id)) continue;
    const ts = times.filter((t, i, l) => !i || t - l[i - 1] > 2), known = byTalents(p, id), x = expected(p, id), [n, base] = x, key = `${p.spec}/${id}/${x}`;
    for (const [at, alone] of [[key, false], [p.guid + key, true]]) {
      const got = spans.get(at) || {one: [], two: [], who: new Map(), id, alone, known, n, base}; spans.set(at, got);
      ts.forEach((t, i) => { if (i >= n) { got.one.push(t - ts[i - n]); got.who.set(p.guid, Math.min(got.who.get(p.guid) ?? Infinity, t - ts[i - n])); } if (i > 1) got.two.push(t - ts[i - 2]); });
    }
  }
  returns = new Map([...spans].flatMap(([key, {one, two, who, id, alone, known, n, base}]) => {
    if (one.length < (alone ? 5 : 8) || !alone && [...who.values()].filter(gap => gap < base * 0.95).length < who.size * 0.8) return [];
    /* Without the talents, two presses close together are how a second charge shows. */
    const a = early(one), b = !known && two.length >= 6 ? Math.min(base, early(two)) : base, [charges, wait] = !known && a < b * 0.45 ? [2, b] : [n, Math.min(base, a)];
    /* Defensives that come back sooner the more happens differ from fight to fight: never count on less than half the table. */
    return [[key, [charges, cooldowns[id]?.[0] === "def" ? Math.max(wait, base / 2) : wait]]]; }));
}
/* The times a spell was on cooldown with no charge left. Pressed sooner than expected means it was back sooner. */
function downs(uses, [charges, wait]) {
  const spans = []; let have = charges, back = 0;
  for (const t of uses) {
    while (have < charges && back <= t) { have++; back += wait; }
    if (!have) { have = 1; spans.at(-1)[1] = Math.min(spans.at(-1)[1], t); }
    if (have === charges) back = t + wait;
    if (!--have) spans.push([t, back]);
  }
  return spans;
}
/* When a player used a spell. What pets or items do is no cast, but its effect is in the log. */
function usesOf(m, p, name) {
  const cast = pressedAt(m, p, name), also = m.events.filter(e => e.by === p.index && (["def", "off", "miss"].includes(e.type) && e.name === name || e.type === "kick" && kickNames.get(e.kick) === name)).map(e => e.t);
  return [...cast, ...also.filter(t => !cast.some(c => Math.abs(c - t) < 2))].sort((a, b) => a - b).filter((t, i, l) => !i || t - l[i - 1] > 1);
}
/* These hit whoever stands around, so an immune one among them is no mistake. */
const CLEAVES = new Set(["Void Shield", "Divine Hammer", "Whirlwind", "Cleave", "Bladestorm", "Blade Flurry", "Divine Storm", "Chain Lightning", "Consecration", "Wake of Ashes", "Holy Nova", "Death and Decay", "Fan of Knives", "Spinning Crane Kick", "Eye Beam", "Blade Dance", "Death Sweep", "Immolation Aura", "Swipe", "Thrash", "Arcane Explosion", "Blizzard", "Flamestrike", "Rain of Fire", "Epidemic", "Howling Blast", "Frostscythe", "Multi-Shot", "Stomp", "Beast Cleave", "Shuriken Storm", "Black Powder", "Fire Breath", "Deep Breath", "Crash Lightning", "Sundering", "Thunder Clap", "Shockwave"]);
/* Quick ones that take a Spell Reflection off: the right answer to it. */
const CLEARS = new Set(["Shadow Word: Pain", "Shadow Word: Death", "Moonfire", "Sunfire", "Flame Shock", "Frost Shock", "Earth Shock", "Corruption", "Agony", "Wither", "Fire Blast", "Ice Lance", "Arcane Barrage", "Scorch", "Azure Strike", "Living Flame", "Judgment", "Purge the Wicked", "Vampiric Touch", "Devouring Plague", "Arcane Shot", "Death Coil", "Mind Freeze"]);
/* Two buttons with one cooldown. */
const SHARED = {"Blessing of Protection": "Blessing of Spellwarding", "Blessing of Spellwarding": "Blessing of Protection"};
/* These leave Forbearance for 30 seconds, and all but Divine Shield do nothing for someone who has it. */
const FORBIDS = new Set(["Blessing of Protection", "Blessing of Spellwarding", "Lay on Hands", "Divine Shield"]);
const forbidden = (m, on, name, t) => name !== "Divine Shield" && FORBIDS.has(name) && m.events.some(e => e.type === "def" && FORBIDS.has(e.name) && (e.on ?? e.by) === on && e.t < t && t - e.t < 30);
/* Whether a player had a spell ready at a time. Every rule and the live frames go by this. */
const isUp = (m, p, id, name, t) => { const uses = [name, SHARED[name]].flatMap(n => n ? usesOf(m, p, n) : []).sort((a, b) => a - b);
  /* Not without its talent, and not if something else may have used it up. */
  return !(lacks(p, id) && !uses.length) && !hasOne(p, talented.unsure[id]) && !downs(uses.filter(x => x < t), comes(p, id)).some(([, back]) => back > t); };
/* When a control was pressed or its cast was through, and what could be seen by then: only what had been there for half a second. */
const SEEN = 0.5, pressOf = (m, p, name, t) => pressedAt(m, p, name).filter(x => x <= t + 0.1 && t - x < 12).at(-1) ?? t;
/* These wait on the ground, and whoever walks in is not always the one they were for. */
const GROUND = new Set(["Binding Shot", "Capacitor Totem", "Sigil of Misery", "Ring of Frost", "Ring of Fire"]);
/* When a buff or control that was on someone at a time had begun. */
const began = (m, on, name, t) => [...(m.players[on].guards || []).filter(g => g[2] === name && g[0] <= t + 0.1 && g[1] >= t - 0.5).map(g => g[0]),
  ...m.events.filter(e => (e.type === "def" || e.type === "cc") && e.name === name && (e.on ?? e.by) === on && e.t <= t + 0.1 && (e.end ?? e.t) >= t - 0.5).map(e => e.t)].sort((a, b) => a - b)[0];
/* Whether whoever pressed a control that did nothing could have known. */
function foreseen(m, p, [t, id, name, on, why, reason]) {
  const at = pressOf(m, p, name, t) - SEEN;
  /* What waits on the ground is told from a miss by whoever leaves it, which can be anyone and long after the throw. */
  if (GROUND.has(name)) return false;
  if (on === null) return !m.players.some(q => q.side !== p.side && pressedAt(m, q, "Grounding Totem").some(x => x > at && x <= t));
  if (why !== "IMMUNE" && !reason) return true;
  if (!reason) return true;
  if (reason[0] === "dr") { const from = drFrom(m, on, m.events.find(e => e.type === "cc" && e.name === reason[1])?.cat, at); return !!from && t - from.end < 20; }
  /* A buff has to be found among many others first. */
  const from = began(m, on, reason[1], t); return from === undefined || from <= at - (reason[0] === "up" ? 0.5 : 0);
}
/* The times of every spell someone pressed, by its id. A match doesn't change any more, so this is worked out once. */
const timesOf = new WeakMap(), NONE = new Map();
function presses(p) {
  if (!p.casts) return NONE;
  let found = timesOf.get(p.casts);
  if (!found) { found = new Map(); for (const c of p.casts) { const id = String(c[1]), ts = found.get(id); ts ? ts.push(c[0]) : found.set(id, [c[0]]); } timesOf.set(p.casts, found); }
  return found;
}
const pressedAt = (m, p, name) => { const lists = []; for (const [id, ts] of presses(p)) if (m.spells[id] === name) lists.push(ts); return lists.length > 1 ? lists.flat().sort((a, b) => a - b) : [...lists[0] || []]; };
/* Instant crowd control that stops a cast, with its range. Left out is what needs combo points, stealth or a delay. */
const STOPS = {"Intimidation": 40, "Scatter Shot": 20, "Hammer of Justice": 10, "Storm Bolt": 20, "Shockwave": 10, "Intimidating Shout": 8, "Mighty Bash": 5, "Incapacitating Roar": 10, "Leg Sweep": 6, "Paralysis": 20, "Chaos Nova": 8, 
  "Imprison": 20, "Asphyxiate": 20, "Blinding Sleet": 12, "Psychic Scream": 8, "Holy Word: Chastise": 30, "Mortal Coil": 20, "Axe Toss": 30, "Blind": 15, "Gouge": 5, "Dragon's Breath": 12, "Lightning Lasso": 20, "Blinding Light": 10, "Void Nova": 30};
/* Nothing stops the cast of someone with Precognition. It has to leave half a second of the cast open to react to. */
const shielded = (m, e) => (m.players[e.by].guards || []).some(([a, b, name]) => name === "Precognition" && a <= e.t && Math.max(0, a - e.t + e.cast) + Math.max(0, e.t - b) < SEEN);
/* No kick stops these. Spiritwalker's Grace holds for 5 seconds with its talent, Obsidian Scales only with a PvP talent. */
/* Damage and heals that were kicked in the logs these rules were tested with. Some look like casts and can't be, such as Collapsing Star. */
const KICKED = new Set(["Benediction", "Chaos Bolt", "Flash Heal", "Glacial Spike", "Greater Pyroblast", "Haunt", "Healing Surge", "Healing Wave", "Holy Light", "Infernal Bolt", "Lava Burst", "Lightning Bolt", "Mindgames", "Prismatic Bolt", "Pyroblast", "Regrowth", "Scorch", "Shadow Mend", "Smite", "Tempest", "Void Blast"]);
const steadfast = (m, e) => m.events.some(x => { const on = x.on ?? x.by, until = x.name === "Spiritwalker's Grace" ? x.t + 5 : x.end;
  return x.type === "def" && on === e.by && (["Unending Resolve", "Divine Shield", "Spiritwalker's Grace"].includes(x.name) || x.name === "Obsidian Scales" && (m.players[on].pvp || []).map(String).includes("378444")) && x.t <= e.t && Math.max(0, x.t - e.t + e.cast) + Math.max(0, e.t - until) < SEEN; });
/* Nobody kicks out of one of these. */
const NO_HANDS = new Set(["Aspect of the Turtle", "Ice Block", "Dispersion", "Ultimate Penitence", "Spirit of Redemption", "Burrow"]);
/* Kicks that are spells themselves: Wind Shear, Counterspell and Silence. Whoever was just kicked can't press them. */
const MAGICAL = new Set(["57994", "2139", "15487"]);
/* A mate was a moment faster. */
/* What a kick bounced off, and since when: only where the log says that it did. */
const PROOF = new Set(["Precognition", "Spiritwalker's Grace", "Ultimate Penitence", "Zen Focus Tea", "Peaceweaver", "Obsidian Scales", "Unending Resolve", "Blessing of Spellwarding"]);
const proof = (m, e) => [...(m.players[e.on].guards || []).map(([a, b, name]) => [name, a, b]), ...m.events.filter(x => x.type === "def" && (x.on ?? x.by) === e.on || x.type === "cc" && x.on === e.on && x.name === "Cyclone").map(x => [x.name, x.t, x.end ?? x.t])]
  .filter(([name, a, b]) => (PROOF.has(name) || IMMUNE.has(name) || name === "Cyclone") && a <= e.t + 0.1 && b >= e.t - 0.1).sort((x, y) => IMMUNE.has(y[0]) - IMMUNE.has(x[0]) || x[1] - y[1])[0];
const beaten = (m, p, e) => m.events.some(x => (x.type === "kick" || x.type === "cc" && SOLID(x)) && x.on === e.on && x.by !== p.index && m.players[x.by]?.side === p.side && e.t - x.t >= -0.11 && e.t - x.t <= 0.5);
/* When the teams met: the first control on the other side, the first burst or the first health lost. Before that nobody holds anything back. */
const contact = m => { const first = [...m.events.filter(e => e.type === "cc" && across(m, m.players[e.on] || {}, e)).map(e => e.t), ...(m.windows || []).map(w => w.t), ...m.players.flatMap(p => Object.entries(p.hp || {}).filter(([, v]) => v < 100).map(([s]) => +s))]; return first.length ? Math.min(...first) : 0; };
/* What stopped a trap came less than half a second before the throw, or after it. */
function sudden(m, [t, , why, name, reason]) {
  const at = t - SEEN, q = m.players.find(q => q.name === name);
  /* The healer got away out of the control it was thrown into. */
  const p = m.players.find(x => x.traps?.some(y => y[0] === t));
  if (p && m.players.some(h => h.side === foeOf(p) && HEALERS.has(h.spec) && (!name || h === q) && hardOn(m, h).some(e => e.t <= t && e.end >= t + SEEN) && ["Transcendence: Transfer", "Fade", "Shadowmeld", "Vanish"].some(n => pressedAt(m, h, n).some(x => x > at && x <= t + 1.5)))) return true;
  /* Or trinketed as it flew, or somebody died at that very moment. */
  if (p && m.events.some(e => e.type === "trinket" && e.broke?.length && m.players[e.by].side === foeOf(p) && HEALERS.has(m.players[e.by].spec) && (!name || e.by === q?.index) && e.t > at && e.t <= t + 1.5 || e.type === "death" && m.players[e.on].side === foeOf(p) && e.t >= t && e.t <= t + 1)) return true;
  if (why !== "IMMUNE") return false;
  if (name === "Grounding Totem") return m.players.some(q => pressedAt(m, q, name).some(x => x > at && x < t + 3)) && !m.players.some(q => pressedAt(m, q, name).some(x => x <= at && at - x < 3));
  if (!q || !reason) return false;
  if (reason[0] === "dr") return !drFrom(m, q.index, "incapacitate", at);
  const spans = [...(q.guards || []).filter(g => g[2] === reason[1]), ...m.events.filter(e => (e.type === "def" || e.type === "cc") && e.name === reason[1] && (e.on ?? e.by) === q.index).map(e => [e.t, e.end ?? e.t])];
  return spans.some(([a]) => a > at && a < t + 3) && !spans.some(([a, b]) => a <= at && b > at);
}
/* The stops a player was seen using in that session, with the cast's id and cooldown. */
let stopsOf = new Map(), kickNames = new Map(), pvpTalents = new Set();
/* PvP talents change between matches of a session: a spell of one that isn't picked can't be held back. */
const toolsOf = (map, m, p) => [...map.get(p.guid + p.spec + session(m.start)) || []].filter(([name, {id}]) => (!p.pvp?.length || !pvpTalents.has(String(id)) || p.pvp.map(String).includes(String(id))) && !(lacks(p, id) && !pressedAt(m, p, name).length))
  .map(([name, x]) => [name, x.wait && byTalents(p, x.id) ? {...x, wait: comes(p, x.id)[1]} : x]);
/* Stops one player had ready for a whole enemy cast, in range, free to act, and not about to use for a setup. */
function stops(m, p, e) {
  const from = e.t - e.cast, far = e.dists?.[p.index], caster = m.players[e.by];
  /* Whoever was still busy with the spell before had no moment for a stun. A kick needs none. */
  const seen = from + 0.7, last = (p.casts || []).findLast(c => c[0] <= seen)?.[0], late = e.t - 0.1; if (last !== undefined && late - last < 1.2 && !(p.casts || []).some(c => c[0] > seen && c[0] < e.t - SEEN)) return [];
  if (HEALERS.has(p.spec) && lowest(m, p.side, from, e.t) <= 35) return [];
  if (e.cast < 1 || far === undefined || far === null || m.events.some(x => x.type === "def" && IMMUNE.has(x.name) && (x.on ?? x.by) === e.by && x.t <= e.t && x.end >= from)) return [];
  return toolsOf(stopsOf, m, p).filter(([name, {wait}]) => {
    const used = p.casts?.filter(c => m.spells[c[1]] === name).map(c => c[0]) || [], cat = m.events.find(x => x.type === "cc" && x.name === name)?.cat;
    if (far > STOPS[name] || used.some(t => t > from - wait && t < e.t + 12)) return false;
    if (name === "Intimidation" && !(p.traps || []).some(([t]) => t < from && from - t < 22)) return false;
    return m.events.filter(x => x.type === "cc" && x.on === caster.index && x.cat === cat && x.t < e.t && e.t - x.end < 20).length < 2;
  }).map(([name]) => name);
}
/* What a mistake costs. Slips happen as often in wins as in losses, so they count little and get one line. */
const LIGHT = new Set(["dr", "miss", "overlap", "held", "immune", "into"]), HEAVY = new Set(["ready", "blind", "outside", "sat", "late", "burst", "through"]);
const weigh = key => LIGHT.has(key) ? 0.3 : HEAVY.has(key) ? 2 : 1;
const LESSONS = [
  {key: "ready", name: "Died with something up", short: x => `Died with ${x.text}`, of: "deaths",
    find: (m, p) => { const deaths = m.events.filter(e => e.type === "death" && e.on === p.index && !alone(m, p, e.t - 5));
      return [deaths.length, deaths.flatMap(d => { const left = leftover(m, d), able = free(m, p, d.t - 5, d.t), trinket = left.trinket === "ready" && able <= 3.5;
        /* What came back in the last two seconds nobody could count on. */
        const sooner = leftover(m, {...d, t: d.t - 2}).defensives; left.defensives = left.defensives.filter(name => sooner.includes(name));
        /* Whoever is stunned at the end may have had time before, in the same burst. */
        const go = (m.windows || []).find(w => w.side !== p.side && w.target === p.index && w.t < d.t - 5 && w.end + 3 >= d.t), before = go ? free(m, p, Math.max(go.t, d.t - 12), d.t) : 0;
        const had = [trinket && "Trinket", ...(able >= 1 || before >= 3 || trinket ? left.defensives : [])].filter(Boolean); return had.length && !(had.length === 1 && (had[0] === "Anti-Magic Zone" || trinket && able > 2.5)) ? [{t: d.t - 5, text: `${listed(had)} up`}] : []; })]; }},
  {key: "outside", name: "Mate died, external up", short: x => `Sat on ${x.text}`, of: "deaths of mates",
    find: (m, p) => { const mine = externals.get(p.guid + p.spec + session(m.start)); if (!mine) return [0, []];
      const deaths = m.events.filter(d => d.type === "death" && d.on !== p.index && m.players[d.on].side === p.side && !m.events.some(e => e.type === "death" && e.on === p.index && e.t <= d.t));
      return [deaths.length, deaths.flatMap(d => { const had = [...mine].filter(([id, name]) => isUp(m, p, id, name, d.t) && isUp(m, p, id, name, d.t - 2) && !forbidden(m, d.on, name, d.t) && able(m, p, name, d.t - 4, d.t) >= 2);
        return had.length ? [{t: d.t - 4, id: had[0][0], text: `${listed(had.map(x => x[1]))} as ${possessive(m, m.players[d.on])} died`}] : []; })]; }},
  {key: "blind", name: "Out of your healer's sight", short: x => x.text, of: "times you got low",
    find: (m, p) => { if (HEALERS.has(p.spec) || !p.heal) return [0, []];
      const lows = attempts(m).filter(({w, d}) => (d ? d.on : w.target) === p.index && (d || w.low <= 35)).map(({w, d, at}) => ({d, low: w?.low, at}));
      return [lows.length, lows.flatMap(x => { const {n, healer} = unseenBy(m, p, x.at); return n >= 3 ? [{t: x.at - 6, dead: !!x.d, text: `Out of ${healer === m.mine ? "your" : `${healer.name}'s`} sight for ${n} s, ${x.d ? "died" : `down to ${x.low}%`}`}] : []; })]; }},
  /* A trap mostly comes within 6 of those seconds, other control within 12, all in one piece. One gap is one mistake, and the trap says it best. */
  {key: "sat", name: "CC up, healer off DR", short: x => x.text, of: "times it would have worked",
    find: (m, p) => { const longest = name => name === "Freezing Trap" ? 6 : 12, all_ = openTimes(m, p), taken = [], healer = m.players.find(q => q.side && q.side !== p.side && HEALERS.has(q.spec));
      const found = all_.filter(x => x.n >= longest(x.name)).sort((a, b) => (b.name === "Freezing Trap") - (a.name === "Freezing Trap") || b.n - a.n).filter(x => !taken.some(y => x.since < y.t && x.t > y.since) && taken.push(x));
      return [all_.filter(x => x.used || x.n >= longest(x.name)).length, found.map(x => ({t: x.since, id: x.id, name: x.name, text: `Sat on ${x.with ? `${x.with} and ` : ""}${x.name} for ${x.n} s, ${healer === m.mine ? "you" : healer.name} off DR`}))]; }},
  {key: "trinket", name: "Trinket wasted", short: x => `Trinketed ${x.text}`, of: "trinkets",
    find: (m, p) => { const all = usedBy(m, p, "trinket");
      return [all.length, all.flatMap(use => { const b = broken(m, use), safe = calm(m, p, use.t); if (!b && hardOn(m, p).some(e => e.t < use.t && Math.abs(e.end - use.t) <= 0.6)) return []; if (b ? b.left >= 1 && !safe : use.broke?.length || !safe) return [];
        /* Saving a mate, or going for a kill, is what it is for too. */
        const foes = m.players.filter(q => q.side && q.side !== p.side), low = lowest(m, foeOf(p), use.t - 1, use.t + 1);
        if (lowest(m, p.side, use.t - 1, use.t + 1) <= 40 || !(b?.left < 1) && (foes.some(q => fallen(m, q, use.t)) || low <= 45 || low <= 80 && healerHeld(m, foeOf(p), use.t))) return [];
        /* Out of it to kick or control something is what it is for. */
        if (m.events.some(k => (k.type === "kick" || k.type === "cc" && HARD.has(k.cat) && !k.dr) && k.by === p.index && k.t >= use.t - 0.1 && k.t - use.t <= 1.5)) return [];
        const d = m.events.find(e => e.type === "death" && e.on === p.index && e.t > use.t && e.t - use.t < trinketWait(p.spec)), after = d && d.t - use.t <= 45 ? `, dead ${Math.round(d.t - use.t)} s later` : "";
        return [{t: use.t, id: b?.e.id || use.id, text: b ? `${b.e.name}, ${b.left < 0.3 ? "just as it ended" : `${b.left < 1 ? "only " : ""}${secs(b.left)} left`}${safe ? ", nobody low" : ""}${after}` : `no hard CC, nobody low${after}`}]; })]; }},
  {key: "idle", name: "Nothing pressed", short: x => x.text, of: "rounds",
    find: (m, p) => { if (p.guid !== m.me && p !== m.mine) return [0, []];
      const immune = m.events.filter(e => e.type === "def" && IMMUNE.has(e.name) && (e.on ?? e.by) === p.index);
      const foes = m.players.filter(q => q.side && q.side !== p.side && !HEALERS.has(q.spec)), gone = (q, t, n) => m.events.some(e => e.type === "death" && e.on === q.index && e.t <= t || e.type === "def" && IMMUNE.has(e.name) && (e.on ?? e.by) === q.index && Math.min(e.end, t + n) - Math.max(e.t, t) >= n / 2);
      return [1, (p.idle || []).filter(([t, n, near]) => t >= 8 && near >= 3 && near >= n * 0.6 && !immune.some(e => e.t < t + n && e.end > t) && !(foes.length && foes.every(q => gone(q, t, n)))).map(([t, n]) => ({t, text: `Nothing pressed for ${secs(Math.round(n))}, enemy in range`}))]; }},
  {key: "late", name: "Trinket too late", short: x => x.text, of: "trinkets",
    find: (m, p) => { const all = usedBy(m, p, "trinket").map(use => ({use, b: broken(m, use)})).filter(x => x.b && (x.b.left >= 1 || lowest(m, p.side, x.use.t - 1, x.use.t + 1) <= 40));
      /* Before anyone was hurt there was nothing to wait for. */
      const hurt = (a, b) => { let n = 0; for (let t = Math.floor(a); t < b; t++) n += lowest(m, p.side, t, t) <= 60 && Math.min(b, t + 1) - Math.max(a, t); return n; };
      const found = all.flatMap(({use, b}) => { const n = waited(m, p, use, b.e); return n >= LATE && !calm(m, p, use.t) && hurt(use.t - n, use.t) >= 1.5 ? [{t: use.t, id: b.e.id, text: `Trinketed ${b.e.name} only after ${secs(use.t - b.e.t)}`}] : []; });
      /* Or not at all: a healer held to the end while a mate dies. A silence no trinket ends. */
      const kept = !HEALERS.has(p.spec) || !trinketUsers.has(p.guid) ? [] : m.events.filter(d => d.type === "death" && d.on !== p.index && m.players[d.on].side === p.side && !fallen(m, p, d.t) && !m.players.some(q => q.side !== p.side && fallen(m, q, d.t))).flatMap(d => {
        const used = usedBy(m, p, "trinket").findLast(e => e.t < d.t), e = hardOn(m, p).findLast(e => e.t <= d.t - 2 && e.end >= d.t - 1.5);
        return e && !(used && d.t - used.t < trinketWait(p.spec) + 3) && free(m, p, d.t - 5, d.t) <= 2 && !m.events.some(x => x.type === "cc" && x.on === p.index && x.cat === "silence" && x.t < d.t && x.end > d.t - 3) ? [{t: d.t - 4, id: e.id, text: `Kept the trinket in ${e.name} as ${possessive(m, m.players[d.on])} died`}] : []; });
      return [all.length + kept.length, found.concat(kept)]; }},
  {key: "open", name: "CC not stopped", short: x => x.text, of: "control casts",
    find: (m, p) => { const id = kickOf.get(p.guid + p.spec), wait = id && comes(p, id)[1] || Infinity, far = SPEC_RANGE[p.spec + "/" + id] || KICK_RANGE[id], busy = e => m.events.some(c => (c.type === "cc" && c.on === p.index && c !== e && (SOLID(c) || c.cat === "disarm" && SPECS[p.spec]?.[1] === "Hunter") || c.type === "def" && c.by === p.index && NO_HANDS.has(c.name)) && c.t < e.t && c.end > Math.min(e.t - e.cast + 0.4, e.t - 1));
      /* It has to have cost something: a second at least, on someone not held anyway, and at half length only while someone could die. */
      const cost = e => { const q = m.players[e.on], ended = m.events.some(x => (x.type === "trinket" && x.by === e.on || x.type === "dispel" && x.on === e.on) && Math.abs(x.t - e.end) <= 0.4), until = m.events.filter(x => x.type === "cc" && x !== e && x.on === e.on && (HARD.has(x.cat) || x.cat === "silence" && HEALERS.has(q.spec)) && x.t <= e.t - 0.4 && x.end > e.t).map(x => x.end);
        return (ended || e.end - e.t >= 1.1) && !(until.length && e.end - Math.max(...until) < 1) && !(e.dr && !HEALERS.has(q.spec) && !(m.windows || []).some(w => w.side !== p.side && w.t - 1 <= e.t && w.end >= e.t) && lowest(m, p.side, e.t - 1, e.end + 1) > 50); };
      const died = m.events.find(d => d.type === "death" && d.on === p.index)?.t ?? Infinity, casts = m.events.filter(e => e.type === "cc" && e.t < died && across(m, p, e) && e.cast >= 0.5 && cost(e) && HARD.has(e.cat) && !NOT_KICKABLE.has(e.name) && !shielded(m, e)), names = new Set(casts.map(e => e.name).concat([...controlCasts]));
      const kicks = m.events.filter(e => (e.type === "kick" || e.type === "miss") && e.by === p.index), stopped = kicks.filter(e => e.type === "kick" && names.has(e.name));
      const locked = e => MAGICAL.has(String(id)) && m.events.some(k => k.type === "kick" && k.on === p.index && k.t < e.t && k.t + 3 > e.t - 0.7);
      const kick = e => id && !locked(e) && (e.dists?.[p.index] ?? 99) <= far + 3 && !steadfast(m, e) && !kicks.some(k => k.t <= e.t && e.t - e.cast - k.t < wait) ? [kickNames.get(id) || "a kick"] : [];
      /* The one heal nothing stops once it runs: 1.2 seconds to kick it. */
      const big = !id ? [] : usedByAll(m, foeOf(p), "Ultimate Penitence").filter(e => { const from = e.t - 1.2, q = m.players[e.by], guard = g => (g[2] === "Precognition" || SHUT.has(g[2]) && g[2] !== "Ultimate Penitence") && g[0] <= e.t && g[1] >= from;
        return e.t < died && p.reach && [Math.floor(from), Math.floor(e.t)].every(t => +p.reach[t] > 0 && +p.reach[t] * 10 <= Math.max(10, far)) && !kicks.some(k => k.t <= e.t + 0.2 && from - k.t < wait) && !locked({...e, cast: 1.2}) && free(m, p, from - 0.3, e.t) >= 1.45 && !(q.guards || []).some(guard) && !m.events.some(x => x.type === "def" && IMMUNE.has(x.name) && (x.on ?? x.by) === e.by && x.t <= e.t && x.end >= from); });
      const open = casts.filter(e => !busy(e) && !e.hidden?.includes(p.index)).map(e => ({e, had: [...kick(e), ...stops(m, p, e)]})).filter(x => x.had.length);
      return [open.length + stopped.length + big.length, big.map(e => ({t: e.t - 1.2, id: e.id, text: `Let Ultimate Penitence go off with ${kickNames.get(id) || "a kick"} up`})).concat(open.map(({e, had}) => ({t: e.t - e.cast, text: `Let ${e.name} go off on ${possessive(m, m.players[e.on])} with ${listed(had.slice(0, 2))} up`, id: e.id})))]; }},
  /* Only casts that decided something: the hit somebody died to, or the heal that pulled their target up from the edge. */
  {key: "through", name: "Big cast not kicked", short: x => x.text, of: "casts that decided something",
    find: (m, p) => { const id = kickOf.get(p.guid + p.spec), range = SPEC_RANGE[p.spec + "/" + id] || KICK_RANGE[id]; if (!id) return [0, []];
      const wait = comes(p, id)[1], kicks = m.events.filter(e => (e.type === "kick" || e.type === "miss") && e.by === p.index), died = m.events.find(d => d.type === "death" && d.on === p.index)?.t ?? Infinity, fell = (on, a, b) => m.events.some(d => d.type === "death" && d.on === on && d.t >= a && d.t <= b);
      const all = (m.decisive || []).filter(e => m.players[e.by].side === foeOf(p) && e.t < died && KICKED.has(e.name) && e.share >= 15 && (e.died !== undefined || !fell(e.on, e.t, e.t + 5)));
      return [all.length, all.filter(e => { const from = e.t - e.cast;
        /* A healer has something better to do while somebody could die. */
        return !(HEALERS.has(p.spec) && lowest(m, p.side, from, e.t) <= 35) && (e.dists[p.index] ?? 99) <= range && Array.from({length: Math.floor(e.t) - Math.floor(from) + 1}, (_, i) => +p.reach?.[Math.floor(from) + i] > 0).some(Boolean) && !e.hidden?.includes(p.index) && !shielded(m, e) && !steadfast(m, e) && !kicks.some(k => k.t <= e.t + 0.2 && from - k.t < wait) && free(m, p, from + SEEN, e.t) >= Math.min(0.5, e.cast - SEEN - 0.1)
          && !(MAGICAL.has(String(id)) && m.events.some(k => k.type === "kick" && k.on === p.index && k.t < e.t && k.t + 3 > from + SEEN)) && !m.events.some(x => x.type === "def" && (IMMUNE.has(x.name) || x.name === "Spirit of Redemption") && (x.on ?? x.by) === e.by && x.t <= e.t && x.end >= from); })
        .map(e => ({t: e.t - e.cast, id: e.id, on: e.on, text: e.died !== undefined ? `Let ${e.name} go off with ${kickNames.get(id) || "a kick"} up, ${possessive(m, m.players[e.on])} died right after` : `Let ${e.name} go off on ${possessive(m, m.players[e.on])} at ${e.low}% with ${kickNames.get(id) || "a kick"} up`}))]; }},
  /* Here line of sight is no excuse: getting there is part of the job. Only what lasts three seconds is over by then, and healers leave
     that alone unless something is at stake. */
  {key: "dispel", name: "CC not dispelled", short: x => x.text, of: "dispellable CC on mates",
    find: (m, p) => { if (!HEALERS.has(p.spec) || !m.enemies.length) return [0, []];
      const own = usedBy(m, p, "dispel").filter(d => d.on !== undefined && m.players[d.on].side === p.side), pressed = [...own.map(d => d.t), ...[...CLEANSES].flatMap(name => pressedAt(m, p, name))].sort((a, b) => a - b), died = m.events.find(d => d.type === "death" && d.on === p.index)?.t ?? Infinity;
      const all = m.events.filter(e => e.type === "cc" && takesOff(p, e) && e.on !== p.index && m.players[e.on].side === p.side && across(m, p, e) && e.t < died);
      return [all.length, all.flatMap(e => { const last = pressed.findLast(t => t < e.t), from = Math.max(e.t, last === undefined ? 0 : last + DISPEL), q = m.players[e.on];
        /* Healing comes first while someone is dying, and nothing matters much with one of them dead. */
        const low = lowest(m, p.side, e.t, e.t), brief = e.end - e.t <= 3.6 && (wouldLast(e) <= 3.6 || e.dr), foes = (m.windows || []).some(w => w.side !== p.side && w.t - 1 <= e.end && w.end >= e.t);
        if (low <= 35 || low <= 45 && lowest(m, p.side, e.t, e.end) <= 25 || from > e.t + 1.5 && lowest(m, p.side, from, e.end) <= 60 || m.players.some(x => x.side === foeOf(p) && fallen(m, x, e.t))) return [];
        if (brief && (!(level(q, e.t) < 60 || foes && lowest(m, p.side, e.t, e.end + 1) <= 70 || m.events.some(x => x.type === "off" && x.by === e.on && x.t <= e.t && x.end > e.t + 1)) || q.heal && Array.from({length: Math.floor(e.end) - Math.floor(e.t) + 1}, (_, i) => q.heal[Math.floor(e.t) + i]).every(x => x === "0"))) return [];
        /* Taking it off frees nobody who is held by something else all the while. */
        const others = Math.max(from, ...m.events.filter(x => x.type === "cc" && x !== e && x.on === e.on && HARD.has(x.cat) && !takesOff(p, x) && x.t <= from + 0.5).map(x => x.end));
        if (e.end - others < 1) return [];
        const locked = m.events.some(x => x.on === p.index && (x.type === "cc" && x.cat === "silence" && x.t < e.end && x.end > from || x.type === "kick" && x.t < e.end && x.t + 4 > from));
        return !locked && !own.some(d => d.t >= e.t && d.t <= e.end + 0.4) && e.end > from && stretch(m, p, from, e.end) >= 2 ? [{t: e.t, id: e.id, text: `Left ${e.name} on ${possessive(m, m.players[e.on])} for ${secs(e.end - e.t)}`}] : []; })]; }},
  {key: "ate", name: "Healer ate avoidable CC", short: x => x.text, of: "casts that hit you while a mate was hurt",
    find: (m, p) => { if (!HEALERS.has(p.spec) || !m.enemies.length) return [0, []];
      const hurt = e => m.players.filter(q => q !== p && q.side === p.side).map(q => [Math.min(level(q, e.t), ...Object.entries(q.hp || {}).filter(([s]) => s > e.t && s <= e.t + 1).map(x => x[1])), q]).filter(([hp]) => hp > 0).sort((a, b) => a[0] - b[0])[0];
      const all = m.events.filter(e => e.type === "cc" && e.on === p.index && across(m, p, e) && HARD.has(e.cat) && e.cast >= 1 && !e.dr && e.end - e.t >= 3).map(e => ({e, low: hurt(e)})).filter(x => x.low?.[0] < 75);
      return [all.length, all.flatMap(({e, low}) => { if (hardOn(m, p).some(c => c !== e && c.t < e.t && c.end > e.t - 1) || e.hidden?.includes(p.index) || m.events.some(c => c.type === "cc" && c.on === p.index && c.cat === "silence" && c.t <= e.t - e.cast + 0.3 && c.end >= e.t - 0.5)) return [];
        /* A kick on a Shadow spell takes Fade away too. */
        const locked = m.events.some(k => k.type === "kick" && k.on === p.index && !HOLY.has(k.name) && k.t < e.t && k.t + 3 > e.t - 0.5);
        const had = Object.entries(ANSWERS).filter(([name, [usual, talent, id]]) => { if (name === "Fade" && locked || name === "Grounding Totem" && e.name === "Capacitor Totem") return false; const at = pressedAt(m, p, name), wait = id && byTalents(p, id) ? comes(p, id)[1] : usual; return (talent ? p.pvp?.map(String).includes(talent) : at.length) && !at.some(t => t > e.t - e.cast - wait && t <= e.t + 0.2); }).map(x => x[0]);
        return had.length ? [{t: e.t - e.cast, id: e.id, text: `Ate ${e.name} with ${listed(had.slice(0, 2))} up, ${possessive(m, low[1])} at ${low[0]}%`}] : []; })]; }},
  {key: "help", name: "Mate left in CC", short: x => x.text, of: "CC on mates you could end",
    find: (m, p) => { const mine = HEALERS.has(p.spec) ? null : helpers.get(p.guid + p.spec + session(m.start)); if (!mine) return [0, []];
      const died = m.events.find(d => d.type === "death" && d.on === p.index)?.t ?? Infinity, found = [];
      const all = m.events.filter(e => e.type === "cc" && e.on !== p.index && m.players[e.on].side === p.side && across(m, p, e) && e.end > e.t && e.t < died).flatMap(e => [...mine].filter(name => HELPS[name][1](e)).map(name => ({e, name})));
      for (const {e, name} of all) { const at = pressedAt(m, p, name);
        if (!m.result || m.players.some(q => q.side === foeOf(p) && fallen(m, q, e.end))) continue;
        /* The long cooldown is for the healer. */
        if (e.end - e.t < 3.5 || (HELPS[name][0] > 30 && !HEALERS.has(m.players[e.on].spec)) || at.some(t => t > e.t - HELPS[name][0] && t <= e.end + 0.4) || free(m, p, e.t, e.end) < 2.5 || m.events.some(c => c !== e && c.type === "cc" && c.on === e.on && HARD.has(c.cat) && !HELPS[name][1](c) && Math.min(c.end, e.end) - Math.max(c.t, e.t) > 1)) continue;
        found.push({t: e.t, id: e.id, text: `Left ${possessive(m, m.players[e.on])} in ${e.name} with ${name} up`}); }
      return [all.length, found]; }},
  {key: "whiff", name: "CC hit nobody", short: x => x.text, of: "AoE crowd controls",
    find: (m, p) => { const all = (p.casts || []).filter(c => AROUND.has(m.spells[c[1]]));
      return [all.length, all.flatMap(([t, id]) => { const name = m.spells[id], hit = m.events.some(e => e.type === "cc" && e.by === p.index && e.name === name && e.t >= t - 0.5 && e.t <= t + 4) || (p.missed || []).some(x => x[2] === name && Math.abs(x[0] - t) < 3);
        return hit || t > m.duration - 1 ? [] : [{t, id: String(id), text: `Hit nobody with ${name}`}]; })]; }},
  {key: "broke", name: "Own CC broken", short: x => x.text, of: "crowd controls of your team",
    find: (m, p) => { const own = m.events.filter(e => e.type === "cc" && HARD.has(e.cat) && !TOUGH.has(e.name) && m.players[e.by]?.side === p.side && m.players[e.on]?.side !== p.side);
      /* Whoever is being killed is no one to hold, nor is the last one standing. */
      const fair = (cc, t) => !(m.windows || []).some(w => w.side === p.side && cc.by !== p.index && w.target === cc.on && w.t + 0.5 <= cc.t && w.end >= cc.t) && m.players.some(q => q.side === foeOf(p) && q.index !== cc.on && !fallen(m, q, t)) && !strayed(m, null, cc.t).length;
      return [own.length, usedBy(m, p, "break").filter((e, i, l) => l.findIndex(x => x.t === e.t && x.on === e.on) === i).flatMap(e => { const cc = own.find(c => c.on === e.on && c.name === e.name && c.t <= e.t && Math.abs(c.end - e.t) <= 0.4), left = cc ? wouldLast(cc) - (e.t - cc.t) : 0;
        /* A dot or a shot from before the control is nobody's mistake. */
        const by = e.hit[1].replace(/ \(.*/, ""), at = (by === "Stomp" ? ["Barbed Shot", "Bestial Wrath"] : [by]).flatMap(n => pressedAt(m, p, n)).filter(t => t <= e.t + 0.2).sort((a, b) => a - b).at(-1);
        /* Nor is an automatic shot, a proc, or a press nobody could hold back any more. */
        return left >= 1.5 && at >= cc.t + SEEN && fair(cc, e.t) && !m.events.some(d => d.type === "death" && d.on === e.on && d.t >= e.t && d.t - e.t < 4) ? [{t: e.t, id: e.id, text: `Broke ${e.name} on ${possessive(m, m.players[e.on])} with ${e.hit[1]}, ${secs(left)} left`}] : []; })]; }},
  {key: "burst", name: "No defensive in time", short: x => `No wall into ${x.text}`, of: "bursts with a defensive ready",
    find: (m, p) => { const on = (m.windows || []).filter(w => w.side !== p.side && w.target === p.index && !fatal(m, w) && !alone(m, p, w.t)).map(w => ({w, had: leftover(m, {on: p.index, t: w.t}).defensives.filter(name => !NO_WALL.has(name) && !(MAGIC_ONLY.has(name) && w.spells.every(([by]) => PHYSICAL.has(SPECS[m.players[by]?.spec]?.[1]))))})).filter(({w, had}) => had.length && free(m, p, w.t, w.end) >= 2);
      return [on.length, on.filter(({w}) => !saves(m, w).length && w.low <= 35 && lowAt(m, w) < m.duration - 2).map(({w, had}) => ({t: w.t, text: `${listed(unique(w.spells.map(s => s[1])).slice(0, 2))}, at ${w.low}% with ${listed(had.slice(0, 2))} up`, id: w.spells[0][2]}))]; }},
  {key: "low", name: "Defensive too late", short: x => x.text, of: "bursts answered",
    find: (m, p) => { const own = (m.windows || []).filter(w => w.side !== p.side && w.target === p.index && !alone(m, p, w.t)).map(w => ({w, e: m.events.find(e => e.type === "def" && e.by === p.index && isWall(e.id, e.name, 45) && e.t >= w.t && e.t <= w.end)})).filter(x => x.e);
      /* Time to press it is time below half health: nobody needs one before. */
      const time = (w, e) => { let n = 0; for (let t = Math.floor(w.t); t < e.t; t++) if (level(p, t) <= 50) n += free(m, p, Math.max(t, w.t), Math.min(t + 1, e.t)); return n; };
      return [own.length, own.filter(({w, e}) => level(p, e.t) <= 35 && time(w, e) >= 1.9).map(({e}) => ({t: e.t, id: e.id, text: `${e.name} only at ${level(p, e.t)}%`}))]; }},
  {key: "double", name: "Defensives overlapped", short: x => x.text, of: "big defensives",
    find: (m, p) => { const walls = m.events.filter(e => e.type === "def" && isWall(e.id, e.name, 90)), own = walls.filter(e => e.by === p.index), found = [];
      const on = e => m.players[e.on ?? e.by], burst = e => (m.windows || []).find(w => w.side !== p.side && w.t - 1 <= e.t && e.t <= w.end), heavy = e => { const w = burst(e); return w && trade(m, w).spent.length > 1; };
      for (const e of own) { const hp = Math.min(level(on(e), e.t), level(on(e), e.t - 1)), first = walls.find(o => o !== e && on(o) === on(e) && o.t < e.t && !(o.by !== e.by && e.t - o.t < 1) && (o.end ?? o.t) > e.t + 3);
        /* Healing for the whole group is not for whoever cast it. */
        if (first && !IMMUNE.has(e.name) && !(e.name === "Icebound Fortitude" && hardOn(m, p).some(c => c.cat === "stun" && c.t < e.t && Math.abs(c.end - e.t) <= 0.4)) && !GROUP.has(e.name) && !GROUP.has(first.name) && Math.min(...Object.entries(on(e).hp || {}).filter(([s]) => s >= e.t && s <= e.t + 8).map(x => x[1]), 100) > 55 && hp >= 70 && !heavy(e) && !healerHeld(m, p.side, e.t)) found.push({t: e.t, id: e.id, text: `Overlapped ${e.name} with ${first.name} at ${hp}%`}); }
      for (const w of (m.windows || []).filter(w => w.side !== p.side && w.killed === null && w.low >= 55)) { const {spent, paid} = trade(m, w), mine = paid.filter(a => a[0] === p.index), wall = mine.find(a => !isTrinket(a[2])), trinket = mine.find(a => isTrinket(a[2]));
        /* A trinket that ended nothing the log knows ended something it doesn't. */
        const blank = trinket && m.events.some(e => e.type === "trinket" && e.by === p.index && Math.abs(e.t - trinket[3]) < 0.1 && e.broke && !e.broke.length);
        if (wall && trinket && !blank && spent.length === 1 && !healerHeld(m, p.side, trinket[3])) found.push({t: trinket[3], id: wall[2], text: `Overtraded Trinket and ${wall[1]} for just ${spent[0][1]}`}); }
      return [own.length, found]; }},
  {key: "early", name: "Defensive for nothing", short: x => x.text, of: "big defensives",
    find: (m, p) => { const own = usedBy(m, p, "def").filter(e => isWall(e.id, e.name, 90));
      /* On yourself in good health, while a mate is dying. Blessing of Sacrifice only goes on others. */
      const selfish = own.filter(e => EXTERNAL.has(e.name) && e.name !== "Blessing of Sacrifice" && e.on === undefined && level(p, e.t) >= 70 && !(m.windows || []).some(w => w.side !== p.side && w.target === p.index && w.t - 1 <= e.t && w.end >= e.t)).flatMap(e => {
        const [hp, q] = m.players.filter(q => q !== p && q.side === p.side && !m.events.some(d => d.type === "death" && d.on === q.index && d.t <= e.t)).map(q => [level(q, e.t), q]).sort((a, b) => a[0] - b[0])[0] || [];
        return hp <= 40 ? [{t: e.t, id: e.id, text: `${e.name} not on ${possessive(m, q)} at ${hp}%`}] : []; });
      return [own.length, selfish.concat(own.filter(e => !IMMUNE.has(e.name) && (calm(m, p, e.t) || calm(m, p, e.t, true) && lowest(m, p.side, e.t - 2, Math.max(e.t + 4, e.end ?? 0)) >= 85) && !GROUP.has(e.name) && lowest(m, p.side, e.t - 8, e.t) > 40 && lowest(m, p.side, e.t, Math.min(e.end ?? e.t, e.t + 12)) > 60
        && !(healerHeld(m, p.side, e.t) && m.events.some(x => x.type === "off" && m.players[x.by]?.side === foeOf(p) && x.t <= e.t + 1 && (x.end ?? x.t) >= e.t - 0.5)) && !(m.windows || []).some(w => w.side !== p.side && w.t >= e.t && w.t - e.t < 5)).map(e => {
        const [charges, wait] = comes(p, e.id), d = charges === 1 && !comesSooner(p, e.id) && m.events.find(d => d.type === "death" && d.on === (e.on ?? e.by) && d.t > e.t && d.t - e.t < wait);
        return {t: e.t, id: e.id, text: `Wasted ${e.name}, nobody low${d && d.t - e.t <= 45 ? `, dead ${Math.round(d.t - e.t)} s later` : ""}`}; }))]; }},
  /* Pressed although the target already had a big one running that takes hits off for a while. Not when a mate was in already or the target nearly
     dead, nor with a button that is back in half a minute, like Bestial Wrath. */
  {key: "wall", name: "Burst into defensive", short: x => x.text, of: "big cooldowns in a burst",
    find: (m, p) => { if (HEALERS.has(p.spec)) return [0, []];
      const own = (m.windows || []).filter(w => w.side === p.side && w.killed === null).flatMap(w => w.spells.filter(([by, , id]) => by === p.index && cooldowns[id]?.[1] >= 60 && price(m, by, id) >= 60).map(([, name, id]) => ({w, e: m.events.find(e => e.type === "off" && e.by === p.index && e.id === id && e.t >= w.t - 0.1 && e.t <= w.end)}))).filter(x => x.e);
      const joined = e => m.events.some(o => o.type === "off" && m.players[o.by]?.side === p.side && price(m, o.by, o.id) >= 60 && o.t < e.t - 0.5 && o.end >= e.t + 3),
        /* Somebody else was the one losing health. */
        elsewhere = (w, e) => { const lost = q => level(q, e.t) - Math.min(level(q, e.t + 3), level(q, e.t + 6)); return m.players.some(q => q.side === foeOf(p) && q.index !== w.target && lost(q) >= lost(m.players[w.target]) + 10); }, lasts = (up, e) => up.end - e.t >= Math.min(5, (e.end - e.t) * 0.4 || 5);
      return [own.length, own.filter((x, i) => !own.slice(0, i).some(y => Math.abs(y.e.t - x.e.t) < 5)).flatMap(({w, e}) => { if (joined(e) || elsewhere(w, e) || level(m.players[w.target], e.t) <= 50) return []; const up = m.events.find(d => d.type === "def" && (d.on ?? d.by) === w.target && m.players[d.by]?.side !== p.side && (SOFTENS.has(d.name) && !["Barkskin", "Blessing of Sacrifice", "Feint"].includes(d.name) || IMMUNE.has(d.name)) && d.t < e.t - 1 && d.end >= e.t + 3 && lasts(d, e));
        return up ? [{t: e.t, id: e.id, text: `${e.name} into ${up.name}, ${secs(Math.round(up.end - e.t))} left on it`}] : []; })]; }},
  {key: "into", name: "Hit into immunity", short: x => x.text, of: "enemy immunities",
    find: (m, p) => { const walls = m.events.filter(e => e.type === "def" && (IMMUNE.has(e.name) || AVOID.has(e.name)) && m.players[e.on ?? e.by].side !== p.side);
      const back = (p.into || []).filter(h => h[4] === "REFLECT" && !CLEARS.has(h[2]) && began(m, h[3], "Spell Reflection", h[0]) <= h[0] - 1.3).filter((h, i, l) => !l.slice(0, i).some(x => x[3] === h[3] && h[0] - x[0] < 5)).map(h => ({t: h[0], id: h[1], text: `Cast ${h[2]} into Spell Reflection`}));
      /* One press can miss several times, and what a totem, a pet or the ground does is no press. */
      const pressesOf = hits => new Set(hits.map(h => pressedAt(m, p, h[2]).findLast(t => t <= h[0] + 0.3 && h[0] - t <= 1.6)).filter(t => t !== undefined)).size;
      return [walls.length + back.length, back.concat(walls.flatMap(e => { const on = e.on ?? e.by, hits = (p.into || []).filter(h => h[3] === on && h[0] >= e.t + 1.5 && h[0] <= e.end + 0.3 && (h[4] === "IMMUNE") === IMMUNE.has(e.name) && h[2] !== "Mass Dispel" && !CLEAVES.has(h[2])), n = pressesOf(hits);
        return n >= (IMMUNE.has(e.name) ? 2 : 3) ? [{t: hits[0][0], id: e.id, text: `Hit ${e.name} ${n} times with ${listed(unique(hits.map(h => h[2])).slice(0, 2))}`}] : []; }))]; }},
  {key: "immune", name: "CC into immunity", short: x => x.text, of: "crowd controls",
    find: (m, p) => { const own = m.events.filter(e => e.type === "cc" && HARD.has(e.cat) && e.by === p.index), all = p.missed || [];
      return [own.length + all.length, all.filter(x => foreseen(m, p, x)).map(([t, id, name, on, why, reason]) => { return {t, at: pressOf(m, p, name, t), id, on, up: reason?.[1], text: on === null ? `${name} got grounded` : `${name} on ${possessive(m, m.players[on])}, ${why !== "IMMUNE" ? `missed${reason?.[0] === "up" ? ` in ${reason[1]}` : ""}` : immune(m, p, reason, almost(m, on, reason, t))}`}; })]; }},
  {key: "trap", name: "Trap missed", short: x => x.text, of: "traps",
    find: (m, p) => { const all = p.traps || [], healer = m.players.find(q => q.side && q.side !== p.side && HEALERS.has(q.spec)), walked = (t, after) => { if (after <= 4) return []; const e = m.events.find(e => walkedIn(p, e) && Math.abs(t + after - e.t) < 0.3); return e ? [{t, id: "3355", text: `Missed Freezing Trap, ${possessive(m, m.players[e.on])} walked in ${Math.round(after)} s later`}] : []; };
      const held = t => m.events.filter(e => e.type === "cc" && HARD.has(e.cat) && e.name !== "Freezing Trap" && m.players[e.on]?.side !== p.side && m.players[e.by]?.side === p.side && (!healer || e.on === healer.index) && e.t <= t && e.end >= t).sort((a, b) => b.end - a.end)[0];
      const short = t => { const e = held(t), left = e && e.end - t; return !e || left >= 0.7 ? "" : left < 0.15 ? ` just as ${e.name} ended` : ` with only ${secs(left)} left on ${e.name}`; };
      const late = t => { const e = healer && m.events.findLast(e => e.type === "cc" && HARD.has(e.cat) && e.name !== "Freezing Trap" && e.on === healer.index && m.players[e.by]?.side === p.side && e.end < t && t - e.end <= 2); return e ? `, ${secs(t - e.end)} after ${e.name} ended` : ""; };
      return [all.length, all.flatMap(([t, after]) => after === null ? [] : after <= 1.5 ? strayed(m, p, t + after).map(e => ({t, id: "3355", text: `Freezing Trap caught ${possessive(m, m.players[e.on])}, ${(m.windows || []).some(w => w.side === p.side && w.target === e.on && w.t - 2 <= e.t && w.end >= e.t) ? "the one you were hitting" : "broken right away"}`})) : walked(t, after)).concat(all.filter(x => x[1] === null && !sudden(m, x)).map(([t, , why, name, reason]) => ({t, id: "3355", text: why === null ? `Missed Freezing Trap${setUp(m, p, t, healer?.name) ? short(t) : late(t) || ", no CC first"}` : why === "IMMUNE" ? name === "Grounding Totem" ? "Freezing Trap got grounded" : `Freezing Trap on ${name}, ${m.players.some(q => q.name === name) ? immune(m, p, reason) : "not a player"}` : `Missed Freezing Trap on ${name}${setUp(m, p, t, name) ? "" : ", no CC first"}`})))]; }},
  {key: "alone", name: "Power Infusion wasted", short: x => x.text, of: "Power Infusions",
    find: (m, p) => { const own = usedBy(m, p, "off").filter(e => e.name === "Power Infusion" && e.on !== undefined && e.on !== p.index && m.players[e.on].side === p.side);
      return [own.length, own.flatMap(e => { const q = m.players[e.on], runs = m.events.filter(o => o.type === "off" && o.by === e.on), rest = runs.filter(o => (o.end ?? 0) > e.t - 1 && o.t <= e.t + 12);
        /* Or it came as theirs ran out. */
        const spent = lowest(m, p.side, e.t - 1, e.t) > 50 && rest.length && rest.every(o => o.t < e.t - 6 && o.end < e.t + 3) && rest.find(o => price(m, e.on, o.id) >= 60); if (spent) return [{t: e.t, id: e.id, text: `Power Infusion with ${spent.end > e.t ? `only ${secs(spent.end - e.t)} of ${spent.name} left` : `${spent.name} just over`}`}];
        const next = runs.find(o => o.t > e.t + 12 && o.t <= e.t + 45 && (price(m, e.on, o.id) >= 60 || o.name === "Secret Technique"));
        if (!next || runs.some(o => o.t <= e.t + 12 && (o.end ?? o.t + 1) >= e.t - 1) || own.some(o => o.t > e.t && o.t <= next.t + 12) || lowest(m, foeOf(p), e.t - 1, e.t + 15) <= 45 || lowest(m, p.side, e.t, e.t) <= 50 || level(q, e.t) < 60) return [];
        return [{t: e.t, id: e.id, text: `Power Infusion with nothing up, ${next.name} came ${Math.round(next.t - e.t)} s later`}]; })]; }},
  {key: "big", name: "Big cooldown held back", short: x => x.text, of: "times it was ready",
    find: (m, p) => { if (!p.casts || m.duration < 45) return [0, []];
      /* Power Infusion waits for the cooldown of a mate, and a hunter who presses nothing was not in the fight. What a healer has for healing is no burst. */
      const mate = (a, b) => m.events.find(o => o.type === "off" && o.by !== p.index && m.players[o.by]?.side === p.side && (price(m, o.by, o.id) >= 60 || o.name === "Secret Technique") && o.t >= a - 2 && o.t <= b);
      const fought = (name, a, b) => name === "Power Infusion" ? !!mate(a, b) : name !== "Bestial Wrath" || !pressedAt(m, p, "Revive Pet").some(t => t >= a && t <= b + 3) && ["Kill Command", "Barbed Shot", "Cobra Shot", "Kill Shot"].reduce((n, x) => n + pressedAt(m, p, x).filter(t => t >= a && t <= b).length, 0) >= 3;
      const went = (name, a, b) => name === "Power Infusion" ? `, ${mate(a, b).name} at ${clock(mate(a, b).t)} went without` : "";
      const death = m.events.find(e => e.type === "death" && e.on === p.index), until = death ? death.t : m.duration, ids = new Set([...(bigOnes.get(p.guid + p.spec) || []), ...p.casts.map(c => String(c[1])).filter(isBig)]);
      let ready = 0; const late = [], met = contact(m);
      for (const id of ids) { const name = m.spells[id] || bigNames.get(id), uses = p.casts.filter(c => String(c[1]) === id && c[0] <= until).map(c => c[0]), wait = comes(p, id)[1];
        if (!uses.length && lacks(p, id) || HEALERS.has(p.spec) && (name === "Deep Breath" || name === "Tip the Scales")) continue;
        if (!uses.length) { if (until > met && free(m, p, met, until) >= 45 && fought(name, met, until)) { ready++; late.push({t: Math.max(0, until - 15), id, text: `Never pressed ${name}${went(name, met, until)}`}); } continue; }
        ready += uses.length;
        if (uses[0] > met && free(m, p, met, uses[0]) >= 30 && fought(name, met, uses[0] - 3)) late.push({t: uses[0], id, text: `Held first ${name} until ${clock(uses[0])}${went(name, met, uses[0] - 3)}`});
        uses.forEach((t, i) => { const from = t + wait, to = uses[i + 1] ?? until, n = to > from ? free(m, p, from, to) : 0; if (n >= 15 && fought(name, from, to - 3)) { late.push({t: from, id, text: `Sat on ${name} for ${Math.round(n)} s${went(name, from, to - 3)}`}); if (i === uses.length - 1) ready++; } }); }
      return [ready, late]; }},
  /* The log never says whom a Solar Beam silenced. */
  {key: "miss", name: "Kick hit no cast", short: x => x.text, of: "kicks",
    find: (m, p) => { const kicks = m.events.filter(e => (e.type === "kick" || e.type === "miss") && e.by === p.index); return [kicks.length, kicks.filter(e => e.type === "miss" && !e.landed && !beaten(m, p, e) && !(e.immune && !e.fake && proof(m, e)?.[1] > e.t - SEEN) && e.name !== "Solar Beam" && !kicks.some(k => k.type === "kick" && Math.abs(k.t - e.t) <= 0.3)).map(e => ({t: e.t, on: e.on, text: e.fake ? `Got faked by ${possessive(m, m.players[e.on])}, ${e.name} wasted` : e.immune ? `${e.name} on ${possessive(m, m.players[e.on])}, immune${proof(m, e)?.[0] ? " in " + proof(m, e)[0] : ""}` : `Missed ${e.name}${e.on === undefined ? "" : " on " + possessive(m, m.players[e.on])}`, id: e.id}))]; }},
  {key: "chain", name: "CC chain dropped", short: x => x.text, of: "bursts with their healer in CC", find: dropped},
  {key: "overlap", name: "CC overlapped", short: x => x.text.split(", ")[0], of: "crowd controls",
    find: (m, p) => { const hard = m.events.filter(e => e.type === "cc" && HARD.has(e.cat)), own = hard.filter(e => e.by === p.index);
      return [own.length, own.flatMap(e => { const at = Math.min(pressOf(m, p, e.name, e.t), e.t - (e.cast || 0)), other = hard.find(o => o !== e && o.on === e.on && o.t <= at - SEEN && o.end - e.t >= 1.5); return other && !wide(m, p, e, true) && lowest(m, p.side, e.t - 1, e.t) > 40 && !(e.cat === "stun" && TOUGH.has(other.name) && (m.windows || []).some(w => w.side === p.side && w.target === e.on && w.t - 2 <= e.t && w.end >= e.t)) && !(e.name === "Freezing Trap" && other.cat !== "incapacitate" && other.end - e.t <= 2.5) ? [{t: e.t, at, text: `Overlapped ${e.name} with ${other.name} on ${possessive(m, m.players[e.on])}, ${secs(other.end - e.t)} left`, id: e.id}] : []; })]; }},
  {key: "dr", name: "CC into DR", short: x => x.text, of: "crowd controls",
    find: (m, p) => { const own = m.events.filter(e => e.type === "cc" && HARD.has(e.cat) && e.by === p.index);
      return [own.length, own.filter(e => e.dr && !meant(m, p, e) && !m.events.some(o => o.type === "cc" && HARD.has(o.cat) && o !== e && o.on === e.on && o.t < e.t && o.end - e.t >= 1.5)).flatMap(e => { const at = pressOf(m, p, e.name, e.t), from = drFrom(m, e.on, e.cat, at - SEEN);
        return from ? [{t: e.t, at, id: e.id, text: `${e.name} on ${possessive(m, m.players[e.on])}, ${because(m, p, from)}`}] : []; })]; }},
  {key: "held", name: "CC held back", short: x => x.text, of: "times it was ready",
    find: (m, p) => { const mine = toolsOf(stopsOf, m, p); if (!mine.length || !p.casts) return [0, []];
      /* Ten of those seconds their healer has to have been near, in sight and off DR, unless a mate was dying meanwhile. */
      const healer = m.players.find(q => q.side && q.side !== p.side && HEALERS.has(q.spec)), chance = (name, a, b) => { if (!healer || !p.reach) return true;
        const cat = m.events.find(e => e.type === "cc" && e.name === name)?.cat, far = STOPS[name] <= 15 ? 20 : 30, dr = m.events.filter(e => e.type === "cc" && e.on === healer.index && e.cat === cat); let n = 0;
        for (let t = Math.floor(a); t < b; t++) n += +p.reach[t] > 0 && +p.reach[t] * 10 <= far && !dr.some(e => e.t <= t && t < e.end + 20); return n >= (lowest(m, p.side, a, b) <= 20 ? 3 : 10); };
      const until = m.events.find(e => e.type === "death" && e.on === p.index)?.t ?? m.duration, met = contact(m); let ready = 0;
      const found = mine.flatMap(([name, {id, wait}]) => { let from = met, most = [0, 0, 0];
        const hits = m.events.filter(e => e.type === "cc" && e.by === p.index && e.name === name).map(e => e.t);
        for (const t of [...new Set([...p.casts.filter(c => m.spells[c[1]] === name).map(c => c[0]), ...hits])].sort((a, b) => a - b).concat(until)) { ready++; const n = t > from ? free(m, p, from, t) : 0; if (n > most[0]) most = [n, from, t]; from = t + wait; }
        const [n, since, end] = most, whole = Math.round(n);
        /* Ready since the gates: what tells something is when it was pressed at last, not 0:00. */
        const later = since !== met; return n >= 60 && chance(name, since, end) ? [{t: later ? since : end, id, text: later ? `Sat on ${name} for ${whole} s` : end === until ? `Never pressed ${name}` : `Held first ${name} until ${clock(end)}`}] : []; });
      const sat = openTimes(m, p).filter(x => x.total >= 8).map(x => x.name); return [ready, found.filter(x => !sat.includes(m.spells[x.id]))]; }}];

/* Control around the player that also caught someone at full length was for them. */
const wide = (m, p, e, short) => m.events.some(x => x !== e && x.type === "cc" && x.by === p.index && x.name === e.name && x.on !== e.on && (short || !x.dr) && Math.abs(x.t - e.t) <= (GROUND.has(e.name) ? 10 : 3.5) && !m.events.some(o => o !== x && o.type === "cc" && HARD.has(o.cat) && o.on === x.on && o.t < x.t - 0.6 && o.end - x.t >= 1.5));
/* Half a control is still worth it on whoever is about to die, on their healer meanwhile, to save a mate, or to set up the next one. */
function meant(m, p, e) {
  const q = m.players[e.on], foes = foeOf(p), going = on => (m.windows || []).some(w => w.side === p.side && (on === undefined || w.target === on) && w.t - 2 <= e.t && w.end >= e.t), dies = x => m.events.some(d => d.type === "death" && d.on === x.index && d.t >= e.t && d.t - e.t <= 8);
  const low = (x, hp) => Math.min(level(x, e.t), ...Object.entries(x.hp || {}).filter(([s]) => s > e.t && s <= e.t + 3).map(y => y[1])) <= hp;
  if (going(e.on) || !HEALERS.has(q.spec) && m.events.some(o => o.type === "off" && o.by === p.index && o.t <= e.t && o.end > e.t) || m.events.some(o => o.type === "off" && o.by === e.on && o.t <= e.t + 0.5 && o.end >= e.t && price(m, e.on, o.id) >= 30 && !HEALERS.has(q.spec)) || low(q, 50) || dies(q) || wide(m, p, e)) return true;
  if (HEALERS.has(q.spec)) { if (m.players.some(x => x.side === foes && x !== q && !fallen(m, x, e.t) && (low(x, 50) || dies(x))) || going() && m.events.some(x => x.type === "cc" && HARD.has(x.cat) && x !== e && x.on === e.on && x.t < e.t && x.end >= e.t - 2)) return true; }
  else if ((m.windows || []).some(w => w.side !== p.side && w.t - 1 <= e.t && w.end >= e.t) || lowest(m, p.side, e.t - 1, e.t + 1) <= 50) return true;
  return m.events.some(x => x.type === "cc" && HARD.has(x.cat) && x.on === e.on && m.players[x.by]?.side === p.side && !x.dr && x.t > e.t && x.t <= e.end + 0.5 && x.end - x.t >= 2);
}
/* Big offensive cooldowns: who has which. */
const isBig = id => cooldowns[id]?.[0] === "off" && cooldowns[id][1] >= 60;
let bigOnes = new Map(), bigNames = new Map();
/* A trap someone walks into long after the throw is luck, not a play. */
const lucky = (p, e) => e.name === "Freezing Trap" && !(p.traps || []).some(([t, after]) => after !== null && after <= 3 && Math.abs(t + after - e.t) < 0.3);
const walkedIn = (p, e) => e.type === "cc" && e.name === "Freezing Trap" && e.by === p.index && (p.traps || []).some(([t, after]) => after > 3 && Math.abs(t + after - e.t) < 0.3);
/* The other side: what a player did well. */
const cheap = (m, w) => { const {spent, paid, cost, worth} = trade(m, w); return !fatal(m, w) && spent.length > 1 && cost >= 150 && paid.length === 1 && worth <= cost / 2 && w.low >= 20; };
/* Hard CC of one team back to back on one target: no gap over half a second, no overlap of a second or more, nothing on DR. */
/* Whether anything held an enemy as the trap was thrown: any class, any control, roots too. Without a name any enemy counts. */
const setUp = (m, p, t, name) => m.events.some(e => e.type === "cc" && m.players[e.on]?.side !== p.side && m.players[e.by]?.side === p.side && (!name || !m.players.some(q => q.name === name) || m.players[e.on].name === name) && e.t <= t + 0.3 && e.end >= t - 0.5);
/* A trap that caught the one being killed, not their healer: the throw was the mistake, not the shot that broke it. */
const strayed = (m, p, at) => m.events.filter(e => e.type === "cc" && e.name === "Freezing Trap" && (!p || e.by === p.index) && Math.abs(e.t - at) < 0.3 && !HEALERS.has(m.players[e.on].spec) && m.events.some(x => { const side = m.players[e.by].side; return x.type === "break" && x.on === e.on && x.name === e.name && Math.abs(x.t - e.end) <= 0.4 && x.t - e.t <= 2.5 && m.players[x.by]?.side === side
  && (x.by === e.by || (m.windows || []).some(w => w.side === side && w.target === e.on && w.t - 2 <= e.t && w.end >= e.t) || healerHeld(m, foeOf(m.players[e.by]), e.t)); }));
/* A Kobe: the trap was thrown at someone nothing held in place, it landed, and nobody of your own broke it. */
const kobes = (m, p) => m.events.filter(e => e.type === "cc" && e.name === "Freezing Trap" && e.by === p.index && !lucky(p, e) && !m.events.some(x => x.type === "break" && x.on === e.on && x.name === e.name && Math.abs(x.t - e.end) <= 0.4 && m.players[x.by]?.side === p.side && wouldLast(e) - (x.t - e.t) >= 1.5) && !m.events.some(x => x !== e && x.type === "cc" && x.on === e.on && x.t <= e.t && x.end >= e.t - 0.5));
/* Control that can follow another one on the healer, with its cooldown where the log or the spell data knows none. */
const FOLLOW = {"Hex": 30, "Freezing Trap": 25, "Polymorph": 0, "Cyclone": 0, "Fear": 0, "Sleep Walk": 0};
let followers = new Map(), ccKinds = new Map();
/* Bursts during which the control on the healer ran out while someone who was free still had one that would have worked. */
function dropped(m, p) {
  const mine = toolsOf(followers, m, p); if (!mine.length || !p.casts) return [0, []];
  const bursts = (m.windows || []).filter(w => w.side === p.side && !HEALERS.has(m.players[w.target].spec)); let n = 0;
  const found = bursts.flatMap(w => {
    const held = m.events.filter(e => e.type === "cc" && SOLID(e) && e.on !== w.target && HEALERS.has(m.players[e.on]?.spec) && m.players[e.on].side !== p.side && m.players[e.by]?.side === p.side && e.end - e.t >= 2 && e.t < w.end && e.end > w.t).sort((a, b) => a.end - b.end);
    if (!held.length) return []; n++;
    const last = held.at(-1), at = last.end, on = last.on;
    if (at > w.end - 3 || w.killed !== null || m.events.some(e => e.type === "break" && e.on === on && Math.abs(e.t - at) <= 0.5) || m.events.some(e => e.type === "trinket" && e.by === on && Math.abs(e.t - at) <= 0.5) || m.events.some(e => e.type === "death" && e.t < at + 3) || free(m, p, at - 2, at + 1) < 2.5) return [];
    /* Not while fighting for your own life, nor from out of reach or behind a pillar. */
    const reach = +p.reach?.[Math.floor(at)]; if (lowest(m, p.side, at - 1, at) <= (HEALERS.has(p.spec) ? 60 : 40) || p.reach && !reach) return [];
    /* Nor once the burst has come to nothing, or while nothing works on the healer. */
    const target = m.players[w.target], away = q => (q.guards || []).some(([a, b, name]) => SHUT.has(name) && a <= at + 0.5 && b > at + 0.5) || m.events.some(e => e.type === "def" && IMMUNE.has(e.name) && (e.on ?? e.by) === q.index && e.t <= at + 0.5 && e.end > at + 0.5);
    if (level(target, at) >= 80 || away(target) || away(m.players[on]) || m.events.some(e => e.type === "cc" && HARD.has(e.cat) && e.on === on && m.players[e.by]?.side === p.side && e.t > at && e.t <= at + 2.6)) return [];
    /* Someone was already on it, even if it missed. A trap needs someone who stands still. */
    if (m.players.some(q => q.side === p.side && q.casts?.some(c => c[0] >= at - 1.5 && c[0] <= at + 2 && (m.spells[c[1]] in FOLLOW || m.spells[c[1]] in STOPS)))) return [];
    const had = mine.filter(([name, {wait, cat}]) => { if (name === "Freezing Trap" && (last.cat === "silence" || last.cat === "disorient")) return false; if (reach * 10 > Math.max(10, STOPS[name] || 30)) return false; const uses = p.casts.filter(c => m.spells[c[1]] === name).map(c => c[0]);
      return !uses.some(t => t > at - Math.max(wait, 3) && t < at + 3) && !m.events.some(e => e.type === "cc" && e.on === on && e.cat === cat && e.t < at + 0.1 && at - e.end < 20); });
    return had.length ? [{t: last.t, id: had[0][1].id, text: `${listed(had.map(x => x[0]).slice(0, 2))} not used after ${last.name} on ${possessive(m, m.players[on])}`}] : []; });
  return [n, found];
}
/* Seconds in which a ready control would have worked on the enemy healer: in range and in sight, no DR, not controlled or immune,
   not the one your team is bursting, and you free to press it. Every spell on its own; control of the same kind on the healer starts the count again. */
/* Nothing works on a healer in one of these. In Blessing of Sanctuary a stun is hardly worth it. */
const SHUT = new Set([...IMMUNE, "Ultimate Penitence", "Psychic Shroud", "Nullifying Shroud", "Precognition", "Phase Shift", "Spirit of Redemption", "Peaceweaver", "Ancient of Lore", "Shadowmeld", "Vanish"]);
const openings = new Map();
function openTimes(m, p) {
  const key = m.id + p.index; if (openings.has(key)) return openings.get(key);
  const found = [], healer = m.players.find(q => q.side && q.side !== p.side && HEALERS.has(q.spec)); openings.set(key, found);
  if (!healer || !p.reach || !p.casts || !p.side) return found;
  const tools = new Map([...toolsOf(followers, m, p), ...toolsOf(stopsOf, m, p)]), on = m.events.filter(e => e.type === "cc" && e.on === healer.index && e.end), own = hardOn(m, p);
  /* What was immune for the diminishing returns says that they weren't over, whatever the count says. */
  const refused = m.players.flatMap(q => (q.missed || []).filter(x => x[3] === healer.index && x[4] === "IMMUNE" && (!x[5] || x[5][0] === "dr")).map(x => ({t: x[0], cat: ccKinds.get(x[2])})).concat((q.traps || []).filter(x => x[2] === "IMMUNE" && (!x[4] || x[4][0] === "dr")).map(x => ({t: x[0], cat: "incapacitate"}))));
  const until = Math.min(m.duration, ...m.events.filter(e => e.type === "death" && (e.on === p.index || e.on === healer.index)).map(e => e.t));
  const safe = t => (healer.guards || []).some(([a, b, name]) => SHUT.has(name) && a <= t + 0.5 && b > t), sure = t => (healer.guards || []).some(([a, b, name]) => name === "Blessing of Sanctuary" && a <= t + 0.5 && b > t);
  const shut = t => safe(t) || on.some(e => SOLID(e) && e.t <= t && e.end > t) || own.some(e => e.t <= t && e.end > t) || m.events.some(e => e.type === "def" && IMMUNE.has(e.name) && (e.on ?? e.by) === healer.index && e.t <= t && e.end > t) || (m.windows || []).some(w => w.side === p.side && w.target === healer.index && w.t <= t && w.end >= t)
    /* They are the one being killed, or you are. */
    || level(healer, t) < 60 || level(p, t) < 50;
  const quiet = Array.from({length: Math.ceil(until)}, (_, t) => !shut(t));
  for (const [name, {id, wait}] of tools) {
    const cat = ccKinds.get(name), range = name in STOPS ? STOPS[name] : 30; if (!(wait >= 15) || !HARD.has(cat)) continue;
    const presses = p.casts.filter(c => m.spells[c[1]] === name).map(c => c[0]), dr = on.filter(e => e.cat === cat);
    /* A trap is thrown out of a stun. Without one ready, waiting for it is right. */
    const stun = name === "Freezing Trap" && tools.get("Intimidation"), pets = stun ? p.casts.filter(c => m.spells[c[1]] === "Intimidation").map(c => c[0]) : [], stuns = stun ? on.filter(e => e.cat === "stun") : [];
    const bare = t => stun && (sure(t) || pets.some(x => x < t && t - x < stun.wait) || stuns.some(e => e.t <= t && t < e.end + 20));
    /* The longest stretch of them, with a second missing at most. */
    let n = 0, since = 0, last = 0, total = 0, best = null; const keep = () => { if (n && !(best?.n >= n)) best = {n, since}; n = 0; }, close = (t, used) => { keep(); if (best) found.push({name, id, ...best, total, t, used, with: stun ? "Intimidation" : undefined}); best = null; total = 0; };
    for (let t = 0; t < until; t++) {
      if (presses.some(x => x >= t && x < t + 1)) { close(t, true); continue; }
      if (dr.some(e => e.t >= t && e.t < t + 1)) close(t, false);
      if (!quiet[t] || cat === "stun" && sure(t) || !(+p.reach[t] && +p.reach[t] * 10 <= Math.max(10, range)) || presses.some(x => x < t && t - x < wait) || dr.some(e => e.t <= t && t < e.end + 20) || refused.some(e => e.cat === cat && Math.abs(e.t - t) < 12) || bare(t) || HEALERS.has(p.spec) && lowest(m, p.side, t, t) < 70) continue;
      if (n && t - last > 2) keep();
      if (!n) since = t; n++; total++; last = t;
    }
    close(until, false);
  }
  return found;
}
function chains(m) {
  const found = [];
  for (const q of m.players) {
    let run = [];
    const close = () => { const length = run.length > 1 ? run.at(-1).end - run[0].t : 0; if (length >= 7) found.push({run, length, on: q}); run = []; };
    for (const e of hardOn(m, q).filter(e => across(m, q, e) && !walkedIn(m.players[e.by], e)).sort((a, b) => a.t - b.t)) {
      const last = run.at(-1);
      if (last && (e.dr || e.t - last.end > 0.5 || last.end - e.t >= 1)) close();
      if (!e.dr) run.push(e);
    }
    close();
  }
  return found;
}
/* A kick that mattered: on control, on a big cooldown, or on a heal while someone of theirs is low. */
const goodKicks = (m, p) => usedBy(m, p, "kick").flatMap(e => {
  const from = e.on === undefined ? "" : ` from ${possessive(m, m.players[e.on])}`, big = controlCasts.has(e.name) || cooldowns[e.id];
  const [low, q] = e.on !== undefined && HEALERS.has(m.players[e.on].spec) ? m.players.filter(q => q.side !== p.side).map(q => [level(q, e.t), q]).filter(([hp]) => hp > 0).sort((a, b) => a[0] - b[0])[0] || [100] : [100];
  return big || low <= 45 ? [{t: e.t, id: e.id, kind: "kick", text: `Kicked ${e.name}${from}${low <= 45 ? `${m.players[e.on] === q ? "" : `, ${possessive(m, q)}`} at ${low}%` : ""}`}] : []; });
/* Control that did nothing because of a well-timed button. What one press avoided is one play. */
const dodges = (m, p) => {
  const found = [];
  for (const [t, , name, by, button, id, on] of p.avoided || []) { const answer = button === "Shadowmeld" ? "Meld" : button, last = found.at(-1); if (last && last.answer === answer && last.on === on && t - last.t < 4) { if (!last.names.includes(name)) last.names.push(name); } else found.push({t, by, answer, id, on, names: [name]}); }
  return found.map(x => ({t: x.t, id: x.id, kind: "dodge", text: x.answer === "pillar" ? `Pillared ${listed(x.names)}${m.players[x.by] ? ` from ${m.players[x.by].name}` : ""}` : x.on === p.index || x.answer === "Grounding Totem" ? `Avoided ${listed(x.names)} with ${x.answer}` : `Kept ${possessive(m, m.players[x.on])} out of ${listed(x.names)} with ${x.answer}`}));
};
const PLAYS = [
  dodges, goodKicks,
  (m, p) => kobes(m, p).map(e => ({t: e.t, id: e.id, text: `Kobe ${e.name} on ${possessive(m, m.players[e.on])}`})),
  (m, p) => chains(m).filter(c => c.run[0].by === p.index).map(c => ({t: c.run[0].t, id: c.run[0].id, text: `${secs(c.length)} CC on ${possessive(m, c.on)}: ${c.run.map(e => e.name).join(" into ")}`})),
  (m, p) => m.events.filter(e => e.type === "miss" && e.fake && !e.landed && e.on === p.index && across(m, p, e)).map(e => ({t: e.t, id: e.id, text: `Faked ${possessive(m, m.players[e.by])} with ${e.fake}, ate ${e.name}`})),
  /* One button against several, and one button that cost them several. */
  (m, p) => (m.windows || []).filter(w => w.side !== p.side && cheap(m, w)).flatMap(w => { const {spent, paid: [a]} = trade(m, w);
    return a[0] === p.index ? [{t: a[3], id: a[2], text: `Traded only ${spell(a)} for ${listed(unique(spent.map(s => s[1])).slice(0, 3))}`}] : []; }),
  (m, p) => (m.windows || []).filter(w => w.side === p.side && w.killed === null).flatMap(w => { const {spent, paid, cost, worth} = trade(m, w), mine = spent.filter(s => s[0] === p.index);
    return mine.length && spent.length === 1 && paid.length > 1 && worth >= 180 && worth >= cost * 2 ? [{t: w.t, id: mine[0][2], text: `Forced ${listed(unique(paid.map(a => whose(m, a) + spell(a))).slice(0, 3))} with ${mine[0][1]}`}] : []; }),
  (m, p) => (m.windows || []).flatMap(w => { const mine = w.answers.filter(a => a[0] === p.index && !NO_SAVE.has(a[1]) && cooldowns[a[2]]?.[0] === "def"), q = m.players[w.target];
    return w.side !== p.side && !fatal(m, w) && w.low <= 35 && mine.length && !(cheap(m, w) && trade(m, w).paid[0][0] === p.index) && !(q === p && tooLate(m, p).some(x => x.t >= w.t && x.t <= w.end)) ? [{t: mine[0][3], id: mine[0][2], text: `${q === p ? "Lived" : `Saved ${possessive(m, q)}`} with ${listed(unique(mine.map(a => a[1])).slice(0, 2))}, ${w.low}% at the lowest`}] : []; }),
  (m, p) => (m.windows || []).filter(w => w.side === p.side && w.killed !== null).flatMap(w => { const d = m.events.find(e => e.type === "death" && e.on === w.killed && e.t >= w.t);
    const e = d && m.events.find(e => e.type === "cc" && e.by === p.index && HARD.has(e.cat) && !lucky(p, e) && e.on !== w.killed && m.players[e.on]?.side !== p.side && HEALERS.has(m.players[e.on]?.spec) && Math.min(e.end, d.t) - Math.max(e.t, w.t - 1) >= 2.5);
    return e ? [{t: e.t, id: e.id, text: `${e.name} on the healer for the kill`}] : []; }),
  (m, p) => usedBy(m, p, "trinket").flatMap(use => { const b = broken(m, use);
    if (!(b?.left >= 2.5) || waited(m, p, use, b.e) >= LATE) return [];
    /* Ending crowd control is worth nothing by itself: someone has to live through it, or the other side has to die. */
    const died = mine => m.events.some(e => e.type === "death" && (m.players[e.on].side === p.side) === mine && e.t >= use.t && e.t - use.t < 8);
    const lowest = q => Math.min(100, ...Object.entries(q.hp || {}).filter(([s]) => s >= use.t - 2 && s <= use.t + 5).map(x => x[1]));
    const [low, q] = m.players.filter(q => q.side === p.side).map(q => [lowest(q), q]).sort((x, y) => x[0] - y[0])[0];
    if (died(true)) return [];
    const why = died(false) ? "got the kill" : low <= 40 ? `${q === m.mine ? "you" : q.name} ${level(q, use.t) <= 40 ? `at ${level(q, use.t)}` : `down to ${low}`}%` : "";
    return why ? [{t: use.t, id: b.e.id, text: `Trinketed ${b.e.name} after ${secs(use.t - b.e.t)}, ${why}`}] : []; }),
  /* The kill comes while the trinket is down, and a wall goes up the moment nobody can heal. */
  (m, p) => (m.windows || []).filter(w => w.side === p.side && w.killed !== null && w.spells.some(s => s[0] === p.index)).flatMap(w => { const use = m.events.filter(e => e.type === "trinket" && e.by === w.killed && e.t < w.t).at(-1), mine = w.spells.find(s => s[0] === p.index);
    return use && w.t - use.t < 60 ? [{t: w.t, id: mine[2], text: `${m.players[w.killed] === m.mine ? "Killed you" : `Killed ${m.players[w.killed].name}`} with ${mine[1]}, ${Math.round(w.t - use.t)} s after trinket`}] : []; }),
  (m, p) => HEALERS.has(p.spec) ? [] : usedBy(m, p, "def").filter(e => isWall(e.id, e.name, 45) && level(p, e.t) >= 50).flatMap(e => { const cc = m.events.find(c => c.type === "cc" && HARD.has(c.cat) && m.players[c.on].side === p.side && HEALERS.has(m.players[c.on].spec) && e.t >= c.t && e.t - c.t <= 2 && c.end - e.t >= 2);
    const w = cc && (m.windows || []).find(w => w.side !== p.side && w.target === p.index && w.t <= e.t + 3 && w.end >= e.t && !fatal(m, w));
    return w ? [{t: e.t, id: e.id, text: `${e.name} as the healer got ${cc.name}`}] : []; }),
  (m, p) => usedBy(m, p, "dispel").flatMap(x => { const e = x.on !== undefined && m.players[x.on].side === p.side && hardOn(m, m.players[x.on]).find(e => e.name === x.name && e.t < x.t && Math.abs(e.end - x.t) <= 0.4), left = e ? wouldLast(e) - (x.t - e.t) : 0;
    return left >= 2 ? [{t: x.t, id: x.id, text: `Dispelled ${x.name}, ${secs(left)} left`}] : []; }),
  /* A burst that cost nobody a button because its target was out of reach or behind a pillar. Not when their own crowd control kept them away. */
  (m, p) => (m.windows || []).filter(w => w.side !== p.side && w.target === p.index && !fatal(m, w) && !w.answers.length && (w.away >= 60 || w.hidden >= 50)).flatMap(w => {
    const by = unique(w.spells.map(s => s[0])), long = Math.max(1, w.end - w.t), stuck = sum(m.events.filter(e => e.type === "cc" && by.includes(e.on) && e.by !== p.index && e.end), e => Math.max(0, Math.min(e.end, w.end) - Math.max(e.t, w.t))) / by.length;
    return stuck / long > 0.4 ? [] : [{t: w.t, id: w.spells[0][2], kind: "dodge", text: `${w.hidden >= 50 ? "Pillared" : "Kited"} ${m.players[w.spells[0][0]].name} with ${w.spells[0][1]}, no defensive needed`}]; }),
  /* They were on this player, popped, and had to go on someone else. */
  (m, p) => (m.windows || []).filter(w => w.side !== p.side && w.left === p.index && !m.events.some(e => e.type === "cc" && e.on === w.spells[0][0] && e.end && Math.min(e.end, w.end) - Math.max(e.t, w.t) > 3)).map(w => ({t: w.t, id: w.spells[0][2], kind: "dodge", text: `Pillared ${m.players[w.spells[0][0]].name} with ${w.spells[0][1]}, made them swap`}))];
const PLAY_NAMES = ["CC avoided", "Good kicks", "Kobe traps", "CC chains", "Kicks faked", "Traded one for several", "Forced several with one", "Lived or saved a mate", "CC on the healer for the kill", "Good trinkets", "Kill while trinket was down", "Wall as the healer got CC", "Dispelled CC early", "Burst kited or pillared", "Made them swap"];
const tooLate = (m, p) => LESSONS.find(l => l.key === "low").find(m, p)[1];
let regulars = new Map(), controlCasts = new Set(), spellIds = new Map();

/* What `learn` looks at in a match, sorted once, as neither events nor casts change any more. `named` is every spell with a name once, the last one last. */
const sorted = new WeakMap();
function sortedEvents(m) {
  let found = sorted.get(m.events);
  if (!found) {
    const by = Object.groupBy(m.events, e => e.type), named = new Map();
    for (const e of m.events) if (e.id && e.name) { const key = e.id + e.name; named.delete(key); named.set(key, [e.name, String(e.id)]); }
    const cc = by.cc || [];
    sorted.set(m.events, found = {named: [...named.values()], hits: m.events.filter(e => e.hit).map(e => e.hit), miss: by.miss || [], def: by.def || [], dispel: by.dispel || [], hard: cc.filter(e => HARD.has(e.cat)), ended: cc.filter(e => e.end > e.t)});
  }
  return found;
}

/* A regular defensive is one used in at least half of a player's last 40 matches of a minute or more, from 5 matches on. */
function learn() {
  spellIds = new Map();
  for (const m of all) for (const id in m.spells) { const name = m.spells[id]; if (name.length > 3 && icons.has(id)) spellIds.set(name, id); }
  const seen = all.map(sortedEvents), rounds = all.flatMap(partsOf);
  for (const {named} of seen) for (const [name, id] of named) if (icons.has(id)) spellIds.set(name, id);
  for (const {hits, miss} of seen) { for (const [id, name] of hits) if (icons.has(id) && !spellIds.has(name)) spellIds.set(name, id); for (const e of miss) { kickNames.set(e.id, e.name); if (icons.has(String(e.id))) spellIds.set(e.name, e.id); } }
  spellIds.set("Trinket", "336126");
  externals = new Map();
  const taken = all.flatMap((m, i) => seen[i].dispel.filter(e => e.on !== undefined && e.by !== e.on && HEALERS.has(m.players[e.by].spec) && m.players[e.by].side === m.players[e.on].side).map(e => e.name)), hard = new Set(seen.flatMap(x => x.hard.map(e => e.name)));
  dispellable = new Set([...MAGIC, ...taken.filter((n, i) => hard.has(n) && !NEVER_OFF.has(n) && taken.indexOf(n) !== i)]);
  for (const [i, m] of all.entries()) for (const e of seen[i].def) if (e.by !== undefined && EXTERNAL.has(e.name) && cooldowns[e.id]) { const p = m.players[e.by], who = p.guid + p.spec + session(m.start); externals.set(who, (externals.get(who) || new Map()).set(e.id, e.name)); }
  rarest = new Map(); for (const m of all) for (const p of m.players) for (const [id, , , , bonus] of p.gear || []) if (id) rarest.set(id, Math.max(rarest.get(id) || 0, rarity(id, bonus)));
  const kinds = ccKinds = new Map(seen.flatMap(x => x.hard.map(e => [e.name, e.cat])));
  /* What someone has to help, to follow up and to stop a cast with, by session. Most spells are none of these, which is found out once for each. */
  helpers = new Map(); followers = new Map(); stopsOf = new Map(); pvpTalents = new Set(all.flatMap(m => m.players.flatMap(p => (p.pvp || []).map(String))));
  const uses = new Map(), use = (id, name) => { const cd = facts.names["cd/" + id]?.[0], follow = kinds.has(name) ? FOLLOW[name] ?? (STOPS[name] && cd) : undefined, stop = STOPS[name] && cd, help = name in HELPS; return help || follow !== undefined || stop ? {name, help, follow, stop} : null; };
  const put = (map, who, name, what) => { if (!map.has(who)) map.set(who, new Map()); map.get(who).set(name, what); };
  for (const m of rounds) { const evening = session(m.start); for (const p of m.players) { const who = p.guid + p.spec + evening; for (const id of presses(p).keys()) {
    let x = uses.get(id); if (x === undefined) uses.set(id, x = use(id, m.spells[id])); if (!x) continue;
    if (x.help) helpers.set(who, (helpers.get(who) || new Set()).add(x.name));
    if (x.follow !== undefined) put(followers, who, x.name, {id, wait: x.follow, cat: kinds.get(x.name)});
    if (x.stop) put(stopsOf, who, x.name, {id, wait: x.stop});
  } } }
  ccWait = new Map([...followers.values()].flatMap(kinds => [...kinds.values()].map(x => [String(x.id), x.wait])));
  learnReturns();
  measure();
  const first = Map.groupBy(seen.flatMap(x => x.ended), lengthKey);
  lasting = new Map([...first].filter(([, es]) => es.length >= 5).map(([key, es]) => { const l = ascending(es.map(e => e.end - e.t)); return [key, l[Math.floor(l.length * 0.9)]]; }));
  controlCasts = new Set(seen.flatMap(x => x.hard.filter(e => e.cast >= 0.5 && !NOT_KICKABLE.has(e.name)).map(e => e.name)));
  const played = rounds.filter(m => m.enemies.length).flatMap(m => m.players.filter(p => p.casts).map(p => ({m, p, big: [...presses(p).keys()].filter(isBig)})));
  bigNames = new Map(played.flatMap(({m, big}) => big.map(id => [id, m.spells[id]])));
  bigOnes = new Map([...Map.groupBy(played.filter(x => x.m.duration >= 60), x => x.p.guid + x.p.spec)].filter(([, xs]) => xs.length >= 5).map(([who, xs]) => {
    const recent = xs.slice(0, 40); return [who, tally(recent.flatMap(x => x.big), id => id).filter(([, ids]) => ids.length >= recent.length * 0.7).map(([id]) => id)]; }));
  regulars = new Map([...Map.groupBy(all.filter(m => m.duration >= 60).flatMap(m => m.players.map(p => ({m, p}))), x => x.p.guid + x.p.spec)].filter(([, xs]) => xs.length >= 5).map(([who, xs]) => {
    const recent = xs.slice(0, 40), used = recent.flatMap(({m, p}) => [...new Map(sortedEvents(m).def.filter(e => e.by === p.index && e.on === undefined && cooldowns[e.id]?.[1] >= 45 && !NO_SAVE.has(e.name)).map(e => [e.id, e.name]))]);
    return [who, {from: recent.at(-1).m.start, names: new Map(tally(used, ([id]) => id).filter(([, es]) => es.length >= recent.length / 2).map(([id, es]) => [id, es[0][1]]))}];
  }));
}

/* How often a mistake happens in wins and in losses, from 40 of each on. It tells something when chance makes such a gap in 1 of 50 mistakes. */
function compared(won, lost) {
  if (won.n < 40 || lost.n < 40) return null;
  const all_ = (won.hit + lost.hit) / (won.n + lost.n), spread = Math.sqrt(all_ * (1 - all_) * (1 / won.n + 1 / lost.n)), gap = lost.hit / lost.n - won.hit / won.n;
  return {won, lost, tells: spread > 0 && gap / spread > 2.3};
}
function review(ms, guid) {
  const played = ms.flatMap(partsOf).filter(m => counts(m) && m.result).flatMap(m => { const p = m.us.find(p => p.guid === guid); return p ? [{m, p}] : []; }), evenings = unique(played.map(g => session(g.m.start)));
  return LESSONS.map(lesson => {
    const found = played.map(({m, p}) => { return {m, chances: lesson.find(m, p)[0], moments: verdict(m, p).bad.filter(x => x.key === lesson.key)}; });
    const rate = list => { const chances = sum(list, f => f.chances), n = sum(list, f => f.moments.length); return {n, chances, share: chances ? n / chances : null}; };
    const share = result => { const list = found.filter(f => f.m.duration >= 45 && f.m.result === result); return {n: list.length, hit: list.filter(f => f.moments.length).length}; };
    return {...lesson, odds: compared(share("Win"), share("Loss")), total: rate(found), now: rate(found.filter(f => session(f.m.start) === evenings[0])), before: rate(found.filter(f => session(f.m.start) !== evenings[0])),
      evenings: evenings.slice(0, 8).reverse().map(s => ({s, ...rate(found.filter(f => session(f.m.start) === s))})), moments: found.flatMap(f => f.moments.map(x => ({...x, m: f.m})))};
  }).filter(l => l.total.n).sort((a, b) => !!b.odds?.tells - !!a.odds?.tells || b.total.n * weigh(b.key) - a.total.n * weigh(a.key));
}
