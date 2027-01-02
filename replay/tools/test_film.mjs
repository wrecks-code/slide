/* Which scenes of a session make it into the film, on made-up verdicts. */
import {readFileSync} from "node:fs";
import {load} from "./rules.mjs";
const rules = load();
let failed = 0, checked = 0;
const check = (what, ok, seen) => { checked++; if (!ok) { failed++; console.log(`FAIL ${what}\n     ${JSON.stringify(seen)}`); } };
/* The film is loaded with the verdicts written in, as if the rules had found them. */
const film = rules.run(`(() => { let made; const verdict = m => made.find(x => x.id === m.id).said, praised = m => verdict(m).good;
${readFileSync(new URL("../app/film.js", import.meta.url), "utf8")}
return list => { made = list; return filmOf(list.map(({said, ...m}) => m)); }; })()`);
const slip = (key, t, id = "1") => ({key, t, id, text: key, short: x => x.text}), play = (t, kind) => ({t, id: "9", text: "Kobe", kind});
const match = (n, bad, {good = [], death, result = "Loss", video = "x.mp4"} = {}) => { const mine = {index: 0, side: "ally", spec: 253}; return {id: `m${n}`, start: 1e9 + n * 600, duration: 200, kind: "2v2", video, result, rounds: [], enemies: [{}, {}], players: [mine], mine, spells: {}, events: death ? [{type: "death", on: 0, t: death}] : [], said: {bad, good}}; };
const long = f => f.reduce((s, x) => s + x.to - x.from, 0), keys = f => f.map(x => x.good ? "good" : x.key).join();
const three = [match(1, [slip("open", 20)]), match(2, [slip("trap", 40)]), match(3, [slip("ready", 100)], {death: 105, good: [play(50)]})];
check("in the order they happened, a good play at the end", keys(film(three)) === "open,trap,ready,good", keys(film(three)));
check("a death is shown to its end", film(three)[2].to === 106.5 && film(three)[2].from === 95, film(three)[2]);
check("slips that weigh little stay out", keys(film([...three, match(4, [slip("dr", 10), slip("miss", 60)])])).match(/dr|miss/) === null, null);
const many = Array.from({length: 30}, (_, i) => match(i, [slip(["open", "trap", "ready", "outside", "sat", "wall", "broke", "early", "late", "blind", "burst", "chain"][i % 12], 30 + i)]));
check("a minute and a half at most, no kind more than twice", long(film(many)) <= 90 && film(many).every(x => film(many).filter(y => y.key === x.key).length <= 2), long(film(many)));
check("two of a round at most", film([match(1, [slip("open", 20), slip("trap", 60), slip("ready", 100), slip("sat", 140)]), ...three.slice(1)]).filter(x => x.m.id === "m1").length === 2, null);
check("nothing twice out of the same seconds", film([match(1, [slip("open", 20), slip("trap", 24)]), ...three.slice(1), match(5, [slip("sat", 9)])]).filter(x => x.m.id === "m1").length === 1, null);
check("heavy ones before light ones when time is short", keys(film(many)).includes("ready") && keys(film(many)).includes("outside"), keys(film(many)));
check("fewer than three make no film", film(three.slice(0, 2)).length === 0, null);
check("without a video nothing", film(three.map(m => ({...m, video: null}))).length === 0, null);
console.log(failed ? `${failed} of ${checked} checks failed` : `All ${checked} checks passed`); process.exit(failed ? 1 : 0);
