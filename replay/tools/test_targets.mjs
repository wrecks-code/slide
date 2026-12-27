/* The engine for kill windows on made-up rounds: what it must see, and what it must not. */
import {readFileSync} from "node:fs";
import {load} from "./rules.mjs";
const APP = new URL("../app/", import.meta.url), learned = JSON.parse(readFileSync(new URL("targets.json", APP), "utf8"));
const BM = 253, DISC = 256, ROGUE = 261, SHAMAN = 264; let failed = 0, checked = 0, clock = 1.7e9;
const check = (what, ok, seen) => { checked++; if (!ok) { failed++; console.log(`FAIL ${what}\n     ${JSON.stringify(seen)}`); } };
/* You (0) and your healer (1) against a rogue (2) and their healer (3). */
function round({events = [], low = {}, casts = {}, duration = 100} = {}) {
  const hp = i => Object.fromEntries(Array.from({length: duration}, (_, s) => [s, low[i]?.(s) ?? 100]));
  const player = (guid, side, spec, i) => ({guid, side, spec, name: guid, realm: "", rating: 0, damage: 1e6, healing: 1e5, kicks: 0, kicksUsed: 0, hp: hp(i), casts: casts[i] || [], deaths: 0, gear: [], pvp: []});
  const rules = load(); rules.run(readFileSync(new URL("targets.js", APP), "utf8")); rules.run("found => { engine = found; }")(learned);
  const [m] = rules.of([{id: `m${clock}`, start: clock += 7200, kind: "2v2", zone: 1505, me: "Me", result: "Win", duration, players: [player("Me", "ally", BM, 0), player("Mate", "ally", DISC, 1), player("Rogue", "enemy", ROGUE, 2), player("Shaman", "enemy", SHAMAN, 3)],
    events: events.sort((a, b) => a.t - b.t), windows: [], rounds: [], spells: {"19574": "Bestial Wrath", "31224": "Cloak of Shadows", "5277": "Evasion"}, note: ""}]);
  return {m, at: (t, side = "ally") => rules.run("targets")(m, side, t), windows: (side = "ally") => rules.run("killWindows")(m, side)};
}
const trinket = (t, by) => ({type: "trinket", t, by, name: "Trinket", id: "336126"}), def = (t, end, by, name, id) => ({type: "def", t, end, by, name, id}), off = (t, by) => ({type: "off", t, by, name: "Bestial Wrath", id: "19574", end: t + 15}), death = (t, on) => ({type: "death", t, on, last: []}), hex = (t, end) => ({type: "cc", t, end, by: 0, on: 3, name: "Freezing Trap", id: "3355", cat: "incapacitate", dr: 0});
const spent = [trinket(20, 2), def(20, 25, 2, "Cloak of Shadows", "31224"), def(22, 32, 2, "Evasion", "5277")], rogue = list => list.find(x => x.p.spec === ROGUE), falling = {2: s => s >= 40 && s < 50 ? 30 : 100};

const fresh = rogue(round().at(45)), bare = rogue(round({events: spent}).at(45)), hurt = rogue(round({events: spent, low: falling}).at(45));
check("a fresh target is hopeless", fresh.chance < 0.03, fresh.chance);
check("without trinket and defensives the chance is higher", bare.chance > fresh.chance * 2, [bare.chance, fresh.chance]);
check("the facts say what is gone", !bare.facts.trinket && !bare.facts.walls.length && fresh.facts.trinket && fresh.facts.walls.length === 2, [bare.facts.walls, fresh.facts.walls]);
check("low health counts most", hurt.chance > bare.chance * 3, [hurt.chance, bare.chance]);
check("a running defensive counts against it", rogue(round({events: spent, low: {2: () => 40}}).at(28)).chance < rogue(round({events: spent, low: {2: () => 40}}).at(45)).chance, null);
check("everything is back later", rogue(round({events: spent, duration: 200}).at(190)).facts.trinket, null);
check("their healer in control counts for it", rogue(round({events: [...spent, hex(44, 50)], low: falling}).at(45)).chance > hurt.chance, null);
/* A second holds the lowest health in it, so the fall itself must not be known before it has happened. */
check("no look ahead at health", rogue(round({events: spent, low: falling}).at(40.2)).facts.hp === 100, rogue(round({events: spent, low: falling}).at(40.2)).facts.hp);
check("what is pressed later is still up now", rogue(round({events: [trinket(60, 2)]}).at(45)).facts.trinket, null);

const seen = round({events: [...spent, off(43, 0)], low: falling}).windows();
check("one window, on the rogue, used", seen.length === 1 && seen[0].target === 2 && !!seen[0].used && !seen[0].missed, seen);
const sat = round({events: spent, low: falling}).windows(); check("ready and not pressed is missed", sat.length === 1 && sat[0].missed, sat);
const gone = round({events: [...spent, off(33, 0)], low: falling}).windows(); check("no window while the burst is on cooldown", !gone.length, gone);
const held = round({events: [...spent, {type: "cc", t: 39, end: 52, by: 2, on: 0, name: "Blind", id: "2094", cat: "disorient", dr: 0}], low: falling}).windows(); check("no window while you are controlled", !held.length, held);
const dead = round({events: [...spent, off(43, 0), death(47, 2)], low: falling}).windows(); check("a kill in it is noted, and nothing after a death counts", dead.length === 1 && dead[0].died && dead[0].end < 47, dead);
check("nothing open in a quiet round", !round().windows().length, null);
console.log(failed ? `${failed} of ${checked} checks failed` : `All ${checked} checks passed`); process.exit(failed ? 1 : 0);
