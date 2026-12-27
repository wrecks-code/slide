/* The first control on the enemy healer, for matches that are over: did it land, and what held the healer as it was thrown.
   Loaded after rules.js, by the page and by tools/firsts.mjs. How much it tells is in docs/first-control.md. */

/* What each class mainly holds a healer with. tools/firsts.mjs checks it against what was played. */
const MAIN = {Hunter: "Freezing Trap", Priest: "Psychic Scream", Mage: "Polymorph", Warlock: "Fear", Druid: "Cyclone", Shaman: "Hex", Rogue: "Kidney Shot", Paladin: "Hammer of Justice",
  Warrior: "Intimidating Shout", Monk: "Paralysis", DK: "Strangulate", DH: "Imprison", Evoker: "Sleep Walk"};
const mainOf = p => MAIN[SPECS[p.spec]?.[1]];
/* A trap takes a moment to fly. What walks in later was luck, and in a stun with less than this left the healer can still step aside. */
const CATCH = 3, SAFE = 1;
/* What the healer was in at a time: the control that lasted longest, how long it still had, and whether control of this kind was on DR. */
function heldAt(m, healer, name, t) {
  const on = m.events.filter(e => e.type === "cc" && e.on === healer.index && e.end), cat = m.events.find(e => e.type === "cc" && e.name === name)?.cat;
  const now = on.filter(e => e.name !== name && (HARD.has(e.cat) || e.cat === "root") && e.t <= t + 0.1 && e.end > t).sort((a, b) => b.end - a.end)[0], dr = cat && drFrom(m, healer.index, cat, t - 0.1);
  return {in: now ? now.cat === "stun" || now.cat === "root" ? now.cat : "control" : null, name: now?.name, left: now ? now.end - t : 0, dr: dr || null};
}
/* Every time a player threw their main control at the enemy healer. A cast at one target only counts where the log names the healer:
   one that did nothing without a reason could have been for anybody. A trap that caught somebody else is left out, what goes off around you isn't. */
function thrown(m, p) {
  const name = mainOf(p), healer = m.players.find(q => q.side && p.side && q.side !== p.side && HEALERS.has(q.spec)); if (!name || !healer || !p.casts) return [];
  const caught = m.events.filter(e => e.type === "cc" && e.name === name && e.by === p.index), got = caught.filter(e => e.on === healer.index), near = (list, t, last) => list.find(e => e.t >= t - 0.3 && e.t <= t + last);
  const found = name === "Freezing Trap" ? (p.traps || []).filter(([t]) => near(got, t, CATCH) || !near(caught, t, CATCH)).map(([t]) => ({t, landed: !!near(got, t, CATCH)}))
    : AROUND.has(name) ? pressedAt(m, p, name).map(t => ({t, landed: !!near(got, t, 1)}))
    : [...got.map(e => ({t: e.t, landed: true})), ...(p.missed || []).filter(x => x[2] === name && x[3] === healer.index).map(x => ({t: x[0], landed: false}))];
  return found.sort((a, b) => a.t - b.t).map(x => ({...x, name, healer: healer.index, ...heldAt(m, healer, name, x.t)}));
}
/* How it was set up: "set" with something holding the healer long enough, "late" with less than a second of it left, "free" with nothing. */
const setupOf = x => !x.in ? "free" : x.left >= SAFE ? "set" : "late";
/* One for each round of these matches that has a result and in which it was thrown, oldest first. */
const firsts = (matches, who = r => r.mine) => matches.flatMap(partsOf).filter(r => r.result === "Win" || r.result === "Loss").sort((a, b) => (a.whole?.start ?? a.start) + (a.from || 0) - (b.whole?.start ?? b.start) - (b.from || 0))
  .flatMap(r => { const p = who(r), x = p && thrown(r, p)[0]; return x ? [{...x, round: r, setup: setupOf(x), won: (r.result === "Win") === (p.side === "ally")}] : []; });
