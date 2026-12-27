/* The first control on the enemy healer, on made-up rounds. */
import {readFileSync} from "node:fs";
import {load} from "./rules.mjs";
const HUNTER = 253, DISC = 256, ROGUE = 261, SHAMAN = 264, MAGE = 64; let failed = 0, checked = 0, clock = 1.7e9;
const check = (what, ok, seen) => { checked++; if (!ok) { failed++; console.log(`FAIL ${what}\n     ${JSON.stringify(seen)}`); } };
/* You (0) and a mate (1) against a rogue (2) and their healer (3). */
function round({spec = HUNTER, mate = DISC, theirs = SHAMAN, events = [], traps = [], casts = [], missed = [], result = "Win"} = {}) {
  const player = (guid, side, spec) => ({guid, side, spec, name: guid, realm: "", rating: 0, damage: 1e6, healing: 1e5, kicks: 0, kicksUsed: 0, hp: {}, casts: [], traps: [], missed: [], deaths: 0, gear: [], pvp: []});
  const rules = load(); rules.run(readFileSync(new URL("../app/firsts.js", import.meta.url), "utf8"));
  const [m] = rules.of([{id: `m${clock}`, start: clock += 7200, kind: "2v2", zone: 1505, me: "Me", result, duration: 100, players: [{...player("Me", "ally", spec), traps, casts, missed}, player("Mate", "ally", mate), player("Rogue", "enemy", ROGUE), player("Healer", "enemy", theirs)],
    events: events.sort((a, b) => a.t - b.t), windows: [], rounds: [], spells: {"8122": "Psychic Scream", "187650": "Freezing Trap"}, note: ""}]);
  return {all: rules.run("thrown")(m, m.mine), first: rules.run("firsts")([m])[0]};
}
const cc = (t, end, name, cat, on = 3, by = 0) => ({type: "cc", t, end, by, on, name, id: "1", cat, dr: 0}), caught = (t, on = 3) => cc(t, t + 6, "Freezing Trap", "incapacitate", on), stun = (t, end, on = 3) => cc(t, end, "Intimidation", "stun", on), trap = (t, after = null) => [t, after, null, null, null];

const free = round({traps: [trap(10, 0.6)], events: [caught(10.6)]}).first;
check("a trap on a free healer that lands", free.landed && free.setup === "free" && free.won && free.t === 10, free);
const set = round({traps: [trap(10, 0.4)], events: [stun(8, 12), caught(10.4)]}).first;
check("thrown into a stun with two seconds left", set.landed && set.setup === "set" && set.in === "stun" && Math.abs(set.left - 2) < 0.01 && set.name === "Intimidation", set);
const late = round({traps: [trap(10)], events: [stun(7, 10.5)], result: "Loss"}).first;
check("the last half second of a stun is late", !late.landed && late.setup === "late" && !late.won, late);
check("a stun on somebody else is no setup", round({traps: [trap(10)], events: [stun(8, 12, 2)]}).first.setup === "free", null);
check("a stun that comes after the throw is no setup", round({traps: [trap(10)], events: [stun(10.5, 13)]}).first.setup === "free", null);
check("a root holds too", round({traps: [trap(10)], events: [cc(9, 14, "Earthgrab", "root", 3, 1)]}).first.in === "root", null);
check("what walks in much later was luck", !round({traps: [trap(10, 9)], events: [caught(19)]}).first.landed, null);
const other = round({traps: [trap(10, 0.5), trap(40)], events: [caught(10.5, 2)]});
check("a trap that caught a damage dealer isn't the first one on the healer", other.all.length === 1 && other.first.t === 40, other.all);
const again = round({traps: [trap(10), trap(40, 0.5)], events: [caught(40.5)]}).first;
check("only the first throw counts", !again.landed && again.t === 10, again);
const dr = round({traps: [trap(30, 0.4)], events: [cc(12, 16, "Gouge", "incapacitate", 3, 1), caught(30.4)]}).first;
check("DR of the same kind is noted", dr.dr?.name === "Gouge" && dr.setup === "free", dr);
check("a stun gives no DR for a trap", !round({traps: [trap(30, 0.4)], events: [stun(12, 16), caught(30.4)]}).first.dr, null);

const scream = round({spec: DISC, mate: ROGUE, casts: [[15, "8122", null], [50, "8122", null]], events: [cc(50.1, 56, "Psychic Scream", "disorient")]});
check("a scream that doesn't reach the healer counts as missed", scream.all.length === 2 && !scream.all[0].landed && scream.all[1].landed, scream.all);
const poly = round({spec: MAGE, missed: [[20, "118", "Polymorph", 3, "IMMUNE", ["up", "Grounding Totem", "204336", 3]], [5, "118", "Polymorph", 2, "IMMUNE", null]], events: [cc(12, 14, "Polymorph", "incapacitate", 2), cc(33, 39, "Polymorph", "incapacitate")]});
check("a spell at one target counts where the healer is named", poly.all.length === 2 && poly.first.t === 20 && !poly.first.landed && poly.all[1].landed, poly.all);
check("nothing without a healer on their side", !round({theirs: MAGE, traps: [trap(10)]}).all.length, null);
check("nothing where it was never thrown", !round().first, null);
console.log(failed ? `${failed} of ${checked} checks failed` : `All ${checked} checks passed`); process.exit(failed ? 1 : 0);
