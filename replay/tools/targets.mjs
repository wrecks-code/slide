/* Learns what makes a burst end in a kill and says how good that is, from matches with who hit whom (tools/targets_log.py reads them out of the logs):
   node tools/targets.mjs <folder> [--final]
   Every fourth evening is held back. Without --final it is not looked at: what goes into the engine is decided on the others alone. */
import {readFileSync, readdirSync, writeFileSync, existsSync} from "node:fs";
import {join} from "node:path";
import {homedir} from "node:os";
import {load} from "./rules.mjs";

const folder = process.argv[2], final = process.argv.includes("--final"), read = file => JSON.parse(readFileSync(file, "utf8")), APP = new URL("../app/", import.meta.url);
const raw = readdirSync(join(folder, "matches")).sort().map(f => read(join(folder, "matches", f))), hits = new Map(raw.map(m => [m.id, m]));
const names = `${homedir()}/.local/share/slide-replay/names.json`, rules = load({facts: existsSync(names) ? {names: read(names)} : {}});
rules.run(readFileSync(new URL("targets.js", APP), "utf8"));
const run = rules.run, all = rules.of(raw), HEALERS = run("HEALERS"), cds = run("cooldowns"), isWall = run("isWall"), EXTERNAL = run("EXTERNAL"), SOFTENS = run("SOFTENS"), IMMUNE = run("IMMUNE"), session = run("session"), SHORT = run("SHORT");
const rounds = all.flatMap(rules.partsOf).filter(m => m.enemies.length && m.us.length === m.enemies.length && m.kind !== "Skirmish"), evenings = [...new Set(all.filter(m => rules.partsOf(m).some(r => r.players.length > 3 && r.enemies.length && r.us.length === r.enemies.length)).map(m => session(m.start)))].sort((a, b) => a - b), back = new Set(evenings.filter((_, i) => i % 4 === 3));
const seen = rounds.filter(m => !back.has(session(m.start))), kept = rounds.filter(m => back.has(session(m.start)));

/* What a spec usually has: pressed in 3 of 10 rounds of a minute or more, cooldowns to go with in half of them. */
const SAVES = new Set(["Exhilaration", "Desperate Prayer", "Death Pact", "Enraged Regeneration", "Vampiric Embrace"]);
function usual(test, share) {
  const count = new Map(), of = new Map(), add = (map, key) => map.set(key, (map.get(key) || 0) + 1), found = {};
  for (const m of seen) if (m.duration >= 60) for (const p of m.players) { add(of, p.spec); for (const key of new Set(m.events.filter(e => e.by === p.index && test(e)).map(e => `${p.spec}|${e.name}|${e.id}`))) add(count, key); }
  for (const [key, n] of [...count].sort((a, b) => b[1] - a[1])) { const [spec, name, id] = key.split("|"); if (n >= of.get(+spec) * share) (found[spec] ||= []).push([name, id]); }
  return found;
}
const kit = {walls: usual(e => e.type === "def" && !EXTERNAL.has(e.name) && isWall(e.id, e.name, 60) && (SOFTENS.has(e.name) || IMMUNE.has(e.name) || SAVES.has(e.name)), 0.3),
  externals: usual(e => e.type === "def" && EXTERNAL.has(e.name), 0.3), burst: usual(e => e.type === "off" && cds[e.id][1] >= 45, 0.5)};
const set = run("found => { engine = found; }"), facts = run("facts_"), weighed = run("weighed"), windows = run("killWindows"), goers = run("goers");
set({kit, base: 0, weights: {}, usual: 0, open: 1});

/* Every burst with the facts of its first second for everybody it could have gone for. `goes` is who took the most damage in its first five seconds. */
function burstsOf(m) {
  const found = [], log = hits.get(m.whole ? m.whole.id : m.id), taken = m.whole ? log.parts[m.n - 1] : log.hits, death = m.events.find(e => e.type === "death"), end = death?.t ?? m.duration;
  for (const side of ["ally", "enemy"]) { let last = -99; const us = m.players.filter(p => p.side === side), them = m.players.filter(p => p.side !== side);
    for (const e of m.events.filter(e => e.type === "off" && e.t < end && us.some(p => p.index === e.by && !HEALERS.has(p.spec)) && (cds[e.id][1] >= 60 || kit.burst[m.players[e.by].spec]?.some(([, id]) => id === e.id)))) {
      if (e.t - last < 12) continue; last = e.t;
      const sum = x => { let n = 0; for (let s = Math.floor(e.t); s < e.t + 5; s++) for (const [who, [a, b]] of Object.entries(taken[x.index]?.[s] || {})) if (m.players[who].side === side) n += a + b; return n; };
      const dealt = them.map(sum), most = Math.max(...dealt); if (!most) continue;
      const with_ = new Set(m.events.filter(o => o.type === "off" && us.some(p => p.index === o.by && !HEALERS.has(p.spec)) && cds[o.id][1] >= 45 && o.t >= e.t - 0.1 && o.t <= e.t + 8).map(o => o.by)).size;
      found.push({m, side, t: e.t, evening: session(m.start), options: them.map((x, i) => { const f = facts(m, x, e.t - 0.05, with_); return {x, f, v: weighed(f), goes: dealt[i] === most, dies: !!death && death.on === x.index && death.t - e.t <= 15 ? 1 : 0}; })});
    } }
  return found;
}
const KEYS = ["health", "trinket", "bare", "two", "running", "external", "held", "together", "damp", "three"];
/* Logistic regression with a light pull towards zero. */
function learn(list, keys = KEYS, pull = 2) {
  const n = keys.length + 1, b = Array(n).fill(0), X = list.map(o => [1, ...keys.map(k => o.v[k])]);
  for (let step = 0; step < 30; step++) {
    const A = b.map((_, i) => b.map((_, j) => i === j && i ? pull : 0)), g = b.map((v, i) => i ? -pull * v : 0);
    X.forEach((x, r) => { const p = 1 / (1 + Math.exp(-x.reduce((s, v, i) => s + v * b[i], 0))); for (let i = 0; i < n; i++) { g[i] += x[i] * (list[r].dies - p); for (let j = 0; j < n; j++) A[i][j] += p * (1 - p) * x[i] * x[j]; } });
    for (let i = 0; i < n; i++) { const d = A[i][i]; for (let j = i; j < n; j++) A[i][j] /= d; g[i] /= d; for (let k = 0; k < n; k++) if (k !== i) { const f = A[k][i]; for (let j = i; j < n; j++) A[k][j] -= f * A[i][j]; g[k] -= f * g[i]; } }
    g.forEach((d, i) => { b[i] += d; }); if (Math.max(...g.map(Math.abs)) < 1e-6) break;
  }
  const say = o => 1 / (1 + Math.exp(-keys.reduce((s, k, i) => s + o.v[k] * b[i + 1], b[0]))); say.b = b; return say;
}
/* How often the one that ended in a kill was rated higher than the one that didn't. 0.5 is chance. */
function auc(list, say) { const s = list.map(o => [say(o), o.dies]).sort((a, b) => a[0] - b[0]); let up = 0, i = 0; while (i < s.length) { let j = i; while (j < s.length && s[j][0] === s[i][0]) j++; for (let k = i; k < j; k++) if (s[k][1]) up += (i + 1 + j) / 2; i = j; } const y = s.filter(x => x[1]).length; return (up - y * (y + 1) / 2) / (y * (s.length - y)); }
const share = list => `${list.filter(o => o.dies).length} of ${list.length} (${(100 * list.filter(o => o.dies).length / Math.max(1, list.length)).toFixed(0)}%)`;
const gone = bursts => bursts.map(b => b.options.find(o => o.goes));

const bursts = seen.flatMap(burstsOf), went = gone(bursts), folds = [...new Set(bursts.map(b => b.evening))];
/* Each evening judged by what was learned from the other evenings. */
const cross = keys => { const said = new Map(); for (let k = 0; k < 6; k++) { const out = new Set(folds.filter((_, i) => i % 6 === k)), say = learn(gone(bursts.filter(b => !out.has(b.evening))), keys); for (const b of bursts) if (out.has(b.evening)) for (const o of b.options) said.set(o, say(o)); } return o => said.get(o); };
function report(title, bursts, say) {
  const went = gone(bursts), step = [0, 0.05, 0.1, 0.2, 0.3, 1.01];
  console.log(`\n${title}: ${bursts.length} bursts in ${new Set(bursts.map(b => b.m.id)).size} rounds, kills ${share(went)}`);
  console.log(`  right order: engine ${auc(went, say).toFixed(3)}, health alone ${auc(went, o => o.v.health).toFixed(3)}, trinket alone ${auc(went, o => o.v.trinket).toFixed(3)}, chance 0.5`);
  /* The same rounds drawn again and again: how sure it is that the engine knows more than health alone. */
  const byRound = [...Map.groupBy(bursts, b => b.m.id).values()].map(gone); let seed = 7; const draw = n => (seed = seed * 48271 % 2147483647) % n;
  const gaps = Array.from({length: 300}, () => { const some = byRound.flatMap(() => byRound[draw(byRound.length)]); return auc(some, say) - auc(some, o => o.v.health); }).sort((a, b) => a - b);
  console.log(`  engine over health alone: ${gaps[150].toFixed(3)}, 95 of 100 draws between ${gaps[7].toFixed(3)} and ${gaps[292].toFixed(3)}`);
  for (let i = 0; i + 1 < step.length; i++) { const x = went.filter(o => say(o) >= step[i] && say(o) < step[i + 1]); if (x.length) console.log(`  said ${(100 * x.reduce((s, o) => s + say(o), 0) / x.length).toFixed(0).padStart(3)}%: ${share(x)}`); }
  for (const size of [2, 3]) { const some = bursts.filter(b => b.options.length === size); if (!some.length) continue; const line = (name, rank) => { const best = b => b.options.reduce((a, o) => rank(o) > rank(a) ? o : a), dead = some.filter(b => b.options.some(o => o.dies)); const on = some.filter(b => best(b).goes), off = some.filter(b => !best(b).goes);
      console.log(`  ${size} on ${size}, whom: ${name.padEnd(26)} burst on them ${share(on.map(b => b.options.find(o => o.goes)))}, on another ${share(off.map(b => b.options.find(o => o.goes)))}; named who died ${dead.filter(b => best(b).dies).length} of ${dead.length}`); };
    line("engine", say); line("lowest health, no healer", o => o.v.health - (HEALERS.has(o.x.spec) ? 100 : 0)); line("trinket down", o => o.v.trinket + o.v.health / 100); }
}
/* A window is worth its name if going in it kills more often than not going, and than going outside. */
function windowReport(title, rounds) {
  const all = rounds.flatMap(m => ["ally", "enemy"].flatMap(side => windows(m, side).map(w => ({...w, m})))), dead = w => { const d = w.m.events.find(e => e.type === "death"); return !!d && d.on === w.target && d.t >= w.t && d.t <= w.t + 20; };
  const say = list => `${list.filter(dead).length} of ${list.length} (${(100 * list.filter(dead).length / Math.max(1, list.length)).toFixed(0)}%)`;
  console.log(`\n${title}: ${all.length} windows in ${rounds.length} rounds, ${(all.length / rounds.length / 2).toFixed(1)} for each team and round`);
  console.log(`  target dead within 20 s of the opening: used ${say(all.filter(w => w.used))}, not used ${say(all.filter(w => !w.used))}, of these called missed ${say(all.filter(w => w.missed))}`);
  const mine = rounds.map(m => windows(m, "ally")); console.log(`  own team: ${mine.flat().length} windows, ${mine.flat().filter(w => w.missed).length} missed, rounds without any ${mine.filter(x => !x.length).length} of ${mine.length}`);
}

report("Evenings to learn from, each judged by the others", bursts, cross(KEYS));
const mean = list => list.reduce((s, x) => s + x, 0) / list.length;
for (const key of KEYS) { const say = cross(KEYS.filter(k => k !== key)); console.log(`  without ${key.padEnd(9)} ${auc(went, say).toFixed(3)}`); }
const learned = learn(went), round = v => +v.toFixed(3), made = {kit, base: round(learned.b[0]), weights: Object.fromEntries(KEYS.map((k, i) => [k, round(learned.b[i + 1])])), usual: round(mean(went.map(o => o.dies))), open: 0.25};
console.log("\nweights", JSON.stringify(made.weights), "base", made.base, "usual", made.usual);
set(made); windowReport("Windows on the evenings learned from", seen);
if (final) { report("Held back", kept.flatMap(burstsOf), learned); report("Held back, without what came after the press (held, together)", kept.flatMap(burstsOf), learn(went, KEYS.filter(k => k !== "held" && k !== "together"))); windowReport("Windows, held back", kept); }
if (process.argv.includes("--write")) { writeFileSync(new URL("targets.json", APP), JSON.stringify(made)); console.log("app/targets.json written"); }
