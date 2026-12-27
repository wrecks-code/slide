/* How often the first control on the enemy healer landed, and how those rounds ended.
   node tools/firsts.mjs [data folder]     default: ~/.local/share/slide-replay. Prints numbers only, no names. */
import {readFileSync} from "node:fs";
import {homedir} from "node:os";
import {join} from "node:path";
import {load, stored} from "./rules.mjs";
const {matches, facts} = stored(process.argv[2] || join(homedir(), ".local/share/slide-replay")), rules = load({facts}), run = rules.run;
run(readFileSync(new URL("../app/firsts.js", import.meta.url), "utf8"));
const all = rules.of(matches).filter(m => m.kind !== "Skirmish"), SPECS = run("SPECS"), HEALERS = run("HEALERS"), MAIN = run("MAIN"), CONTROL = new Set(["stun", "incapacitate", "disorient", "silence"]), firsts = run("firsts"), klass = p => SPECS[p.spec]?.[1];
let seed = 1; const random = () => (seed = (seed * 1103515245 + 12345) % 2147483648) / 2147483648;
const rate = (l, key) => l.filter(x => x[key]).length / l.length, line = l => { const won = l.filter(x => x.won).length; return `${won}-${l.length - won} (${l.length ? Math.round(won / l.length * 100) : 0}%)`; };
const landing = l => rate(l.filter(x => x.landed), "won") - rate(l.filter(x => !x.landed), "won"), setting = l => rate(l.filter(x => x.setup === "set"), "landed") - rate(l.filter(x => x.setup === "free"), "landed");
/* The same, but only between rounds against the same healer in the same bracket. */
function alike(l) {
  let all = 0, weight = 0;
  for (const group of Map.groupBy(l, x => x.round.kind + x.round.players[x.healer].spec).values()) { const a = group.filter(x => x.landed).length, b = group.length - a; if (a && b) { all += a * b / group.length * landing(group); weight += a * b / group.length; } }
  return all / weight;
}
/* Whole matches are drawn again and again: the six rounds of a Shuffle belong together. */
function range(l, of) {
  const groups = [...Map.groupBy(l, x => (x.round.whole || x.round).id).values()], seen = [];
  for (let i = 0; i < 1500; i++) { const d = of(groups.flatMap(() => groups[Math.floor(random() * groups.length)])); if (!Number.isNaN(d)) seen.push(d); }
  seen.sort((a, b) => a - b); const at = share => Math.round(seen[Math.floor(seen.length * share)] * 100);
  return `${Math.round(of(l) * 100)} points (${at(0.025)} to ${at(0.975)})`;
}
const both = l => l.filter(x => x.landed).length >= 5 && l.filter(x => !x.landed).length >= 5, tell = (name, l) => console.log(`${name.padEnd(22)} landed ${line(l.filter(x => x.landed))}, not ${line(l.filter(x => !x.landed))}${both(l) ? `, difference ${range(l, landing)}, same healer and bracket ${range(l, alike)}` : ""}`);

const seconds = {};
for (const r of all.flatMap(rules.partsOf)) for (const e of r.events) { const by = r.players[e.by], on = r.players[e.on]; if (e.type === "cc" && CONTROL.has(e.cat) && e.end && by && on && by.side !== on.side && HEALERS.has(on.spec)) { const k = seconds[klass(by)] ??= {}; k[e.name] = (k[e.name] || 0) + e.end - e.t; } }
console.log("What healers were held with, in seconds"); for (const [name, k] of Object.entries(seconds)) console.log(`  ${name.padEnd(8)} ${Object.entries(k).sort((a, b) => b[1] - a[1]).slice(0, 3).map(([n, s]) => `${n}${n === MAIN[name] ? "*" : ""} ${Math.round(s)}`).join(", ")}`);
for (const name of Object.keys(MAIN)) {
  const own = firsts(all, r => r.mine && klass(r.mine) === name ? r.mine : null); if (own.length < 30) continue;
  console.log(`\nYou, ${name}`); tell("  all", own);
  for (const [kind, l] of Map.groupBy(own, x => x.round.kind)) tell(`  ${kind}`, l);
  for (const [id, l] of Map.groupBy(own, x => x.round.players[x.healer].spec)) tell(`  against ${rules.SHORT[id]}`, l);
  for (const s of ["set", "late", "free"]) { const l = own.filter(x => x.setup === s); console.log(`  ${s.padEnd(6)} ${l.length} thrown, ${Math.round(rate(l, "landed") * 100)}% landed, ${line(l)}`); }
  console.log(`  landed more often when set than when free: ${range(own, setting)}`);
}
console.log("\nEverybody else"); const others = Object.keys(MAIN).map(name => [name, all.flatMap(rules.partsOf).flatMap(r => r.players.filter(p => p !== r.mine && p.side && klass(p) === name).flatMap(p => firsts([r], () => p)))]);
for (const [name, l] of others) tell(`  ${name}`, l); tell("  all", others.flatMap(x => x[1]));
