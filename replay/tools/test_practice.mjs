/* The moments to practise, on made-up rounds: which count, what was ready, and which come next. */
import {readFileSync} from "node:fs";
import {load} from "./rules.mjs";
const HUNTER = 253, MAGE = 64, DISC = 256, WARRIOR = 71, ID = {"Survival of the Fittest": "264735", "Exhilaration": "109304", "Aspect of the Turtle": "186265", "Ice Block": "45438", "Alter Time": "342246", "Pain Suppression": "33206", "Blessing of Sacrifice": "6940"};
let failed = 0, checked = 0, clock = 1.7e9;
const check = (what, ok, seen) => { checked++; if (!ok) { failed++; console.log(`FAIL ${what}\n     ${JSON.stringify(seen)}`); } };
const def = (t, end, name, by = 0, on) => ({type: "def", t, end, by, name, id: ID[name], ...(on === undefined ? {} : {on})}), death = (t, on = 0) => ({type: "death", t, on, by: 2, last: []}), stun = (t, end) => ({type: "cc", t, end, by: 2, on: 0, name: "Storm Bolt", id: "107570", cat: "stun", dr: 0, cast: 0});
/* You against a warrior and their healer. Early in every round you press each of your defensives once, so they are known. */
function round({spec = HUNTER, hp = {}, events = [], video = "x.mp4", duration = 120, press = ["Survival of the Fittest", "Aspect of the Turtle"], ...over} = {}) {
  const player = (guid, side, spec) => ({guid, side, spec, name: guid, realm: "", rating: 0, damage: 1e6, healing: 1e5, kicks: 0, kicksUsed: 0, hp: {}, casts: [], traps: [], missed: [], deaths: 0, gear: [], trinkets: 0});
  events = [...press.map((name, i) => def(1 + i, 2 + i, name)), ...events].sort((a, b) => a.t - b.t);
  const casts = events.filter(e => e.type === "def" && e.by === 0).map(e => [e.t, e.id, 1]);
  return {id: `m${clock}`, start: clock += 7200, kind: "2v2", zone: 1505, me: "Me", result: events.some(e => e.type === "death") ? "Loss" : "Win", duration, gatesAt: 10, video, events, windows: [], rounds: [], note: "",
    spells: Object.fromEntries(Object.entries(ID).map(([name, id]) => [id, name])), players: [{...player("Me", "ally", spec), hp, casts}, player("Mate", "ally", DISC), player("Foe", "enemy", WARRIOR), player("Healer", "enemy", DISC)], ...over};
}
/* Survival of the Fittest and Turtle are pressed in the first seconds and stay on cooldown for a while, so the moments lie late. */
const died = (more = {}) => round({duration: 210, hp: {1: 100, 200: 90, 201: 80, 202: 60, 203: 45, 204: 40, 205: 40}, events: [death(206)], ...more});
const lived = (more = {}) => round({duration: 240, hp: Object.fromEntries(Array.from({length: 240}, (_, s) => [s, s >= 200 && s < 215 ? 50 : 100])), ...more});
function found(...matches) {
  const rules = load(); rules.run(readFileSync(new URL("../app/practice.js", import.meta.url), "utf8"));
  const all = rules.of(structuredClone(matches)), run = rules.run, last = all.find(m => m.id === matches.at(-1).id), names = run("trusted")(all.map(m => ({m, p: m.mine})));
  return {run, all, names, one: run("momentOf")(last, last.mine, names), list: run("lowMoments")(all)};
}

const dead = found(died()).one;
check("a death with a defensive ready", dead?.died && dead.end === 206 && dead.t >= 198 && dead.t <= 203.5 && dead.had.every(d => d.ready && !d.left), dead);
check("stops when the health has dropped, not before", dead.t === 203, dead?.t);
check("the ready ones are right, holding is not", (r => r(dead, "Aspect of the Turtle") && !r(dead, ""))(found(died()).run("isRight")), null);
check("held in a stun until the end is no mistake to practise", !found(died({events: [death(206), stun(201, 206)]})).one, null);
check("with one running already it stays out", !found(died({events: [def(200, 206, "Survival of the Fittest"), death(206)]})).one, null);
const down = found(died({events: [def(150, 158, "Aspect of the Turtle"), death(206)]})).one;
check("one on cooldown says for how long, and isn't right", down && (d => !d.ready && d.left > 60)(down.had.find(d => d.name === "Aspect of the Turtle")) && down.had.find(d => d.name === "Survival of the Fittest").ready, down?.had);
check("with nothing ready there is nothing to ask", !found(died({press: ["Aspect of the Turtle"], events: [def(150, 158, "Aspect of the Turtle"), death(206)]})).one, null);
const late = found(died({events: [def(205, 206, "Aspect of the Turtle"), death(206)]})).one;
check("one pressed too late is told", late?.late?.t === 205, late);

const alive = found(lived()), kept = alive.one;
check("low, nothing pressed and lived: holding was right", kept && !kept.died && alive.run("isRight")(kept, "") && !alive.run("isRight")(kept, "Aspect of the Turtle"), kept);
check("whoever pressed a second later didn't hold", !found(lived({events: [def(203, 211, "Survival of the Fittest"), def(214, 222, "Aspect of the Turtle")]})).one, null);
check("a big drop right after is no moment to hold", !found(lived({hp: Object.fromEntries(Array.from({length: 240}, (_, s) => [s, s < 200 || s > 215 ? 100 : s < 206 ? 50 : 20]))})).one, null);

const mage = found(died({spec: MAGE, press: ["Alter Time"]})).one;
check("any class with its own defensives", mage?.had.length === 1 && mage.had[0].name === "Alter Time", mage?.had);
check("what only goes on others is no answer", !found(died({press: ["Survival of the Fittest"], events: [def(5, 13, "Pain Suppression", 0, 1), death(206)]})).names.includes("Pain Suppression"), null);
check("nor what shows on its caster but helps a mate", !found(died({events: [def(5, 13, "Blessing of Sacrifice"), death(206)]})).names.includes("Blessing of Sacrifice"), null);

const many = (n, make, more) => Array.from({length: n}, () => make(more));
check("enough of both", found(...many(5, died), ...many(5, lived)).list.length === 10, null);
check("too few deaths, no practice", found(...many(4, died), ...many(9, lived)).list.length === 0, null);
check("too few held, no practice", found(...many(9, died), ...many(4, lived)).list.length === 0, null);
check("without a video there is nothing to show", found(...many(5, died, {video: null}), ...many(5, lived)).list.length === 0, null);
check("another spec has its own", found(...many(5, died), ...many(5, lived), died({spec: MAGE, press: ["Ice Block"]})).list.length === 0, null);
const {run, list} = found(...many(8, died), ...many(8, lived)), key = run("momentKey"), ten = run("nextTen")(list), seen = Object.fromEntries(ten.map((x, i) => [key(x), +(i % 2 === 0)]));
check("ten, half of them deaths", ten.length === 10 && ten.filter(x => x.died).length === 5, ten.length);
const then = run("nextTen")(list, seen);
check("then the new ones, and the wrong ones before the right ones", list.filter(x => !(key(x) in seen)).every(x => then.includes(x)) && ![true, false].some(d => then.some(x => x.died === d && seen[key(x)] === 1) && list.some(x => x.died === d && seen[key(x)] === 0 && !then.includes(x))), then.map(key));

const w = found(died(), died(), died({press: [], events: [death(206)]})), when = w.all.map(m => m.start).sort((a, b) => a - b), count = from => w.run("readyDeaths")(w.all, "Me", from);
check("before and since add up to all deaths", (c => c.before.deaths === 1 && c.since.deaths === 2)(count(when[1])) && count().before.deaths === 3 && count().since.deaths === 0, count(when[1]));
check("only those with something up count", count().before.n < 3 && count().before.n > 0, count());
const says = (a, b) => w.run("verdictOf")({before: {n: a[0], deaths: a[1]}, since: {n: b[0], deaths: b[1]}});
check("no word on few deaths, nor on what chance does", says([31, 67], [0, 0]).startsWith("Your next") && says([31, 67], [1, 9]).startsWith("Too few") && says([23, 45], [8, 22]).startsWith("Too few"), says([23, 45], [8, 22]));
check("a clear change is said, both ways", says([40, 80], [5, 40]) === "It got rarer" && says([5, 40], [40, 80]) === "It got more common" && says([0, 20], [0, 20]).startsWith("Too few"), says([40, 80], [5, 40]));

console.log(failed ? `${failed} of ${checked} checks failed` : `All ${checked} checks passed`); process.exit(failed ? 1 : 0);
