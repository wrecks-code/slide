/* What a change to the rules changes in your own matches: node tools/compare.mjs [commit] [match]
   Compares app/rules.js here with the one of a commit (HEAD if none is named) and lists what is gone (-) and new (+). */
import {execFileSync} from "node:child_process";
import {homedir} from "node:os";
import {load, stored, verdicts} from "./rules.mjs";

const [commit = "HEAD", only = ""] = process.argv.slice(2), {matches, facts} = stored(process.env.SLIDE_REPLAY_DATA || `${homedir()}/.local/share/slide-replay`);
const source = execFileSync("git", ["show", `${commit}:../app/rules.js`], {cwd: import.meta.dirname, encoding: "utf8", maxBuffer: 1e8});
const [before, after] = [load({source, facts}), load({facts})].map(rules => new Map(rules.of(structuredClone(matches)).map(m => [m.id, verdicts(rules, m)])));
const clock = t => `${Math.floor(Math.max(0, t) / 60)}:${String(Math.floor(Math.max(0, t) % 60)).padStart(2, "0")}`, counts = new Map();
for (const [id, now] of [...after].sort()) for (const [i, player] of now.entries()) for (const kind of ["bad", "good"]) {
  const key = x => JSON.stringify(x), then = before.get(id)[i][kind];
  const gone = then.filter(x => !player[kind].some(y => key(y) === key(x))), fresh = player[kind].filter(x => !then.some(y => key(y) === key(x)));
  for (const [sign, list] of [["-", gone], ["+", fresh]]) for (const [rule, t, text] of list) {
    const at = counts.get(rule) || counts.set(rule, {"-": 0, "+": 0, mine: 0}).get(rule); at[sign]++; at.mine += player.me;
    if (id.startsWith(only) && (only || player.me)) console.log(`${sign} ${id}${player.round ? ` round ${player.round}` : ""} ${clock(t)} ${player.spec}: ${rule}, ${text}`);
  }
}
console.log(counts.size ? "" : "No difference");
for (const [rule, n] of [...counts].sort()) console.log(`${rule.padEnd(30)} -${n["-"]} +${n["+"]}, ${n.mine} of them yours`);
