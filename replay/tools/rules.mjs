/* Runs the rules of the page (app/rules.js) outside a browser. */
import {readFileSync, readdirSync, existsSync} from "node:fs";
import {join} from "node:path";
import vm from "node:vm";

const APP = new URL("../app/", import.meta.url);
const json = file => JSON.parse(readFileSync(file, "utf8"));
const NAMES = "score mistakes praised weightiest partsOf attempts plain review learn LESSONS PLAYS PLAY_NAMES SHORT".split(" ");

/* `rules.of(matches)` prepares matches as the page does. The names above are there right away, `run` gets at everything else. */
export function load({source = readFileSync(new URL("rules.js", APP), "utf8"), facts = {}, talented = json(new URL("cooldowns.json", APP))} = {}) {
  const context = vm.createContext({}), run = code => vm.runInContext(code, context), spells = json(new URL("spells.json", APP));
  run(source);
  run("(cds, kicks, known, changes) => { cooldowns = cds; kickWait = kicks; Object.assign(facts, known); talented = changes; }")(spells.cds, spells.kicks, facts, talented);
  return {...run(`({${NAMES}})`), run, of: run("matches => { all = prepare(matches); learn(); return all; }")};
}

/* Everything the page would say about one match: a list for each player of each round. Rules from before there was one verdict for each press come as they are. */
export function verdicts(rules, m) {
  const judged = rules.run("typeof verdict") === "function" ? rules.run("verdict") : (r, p) => ({bad: rules.LESSONS.flatMap(l => l.find(r, p)[1].map(x => ({...x, key: l.key, short: l.short}))), good: rules.PLAYS.flatMap((find, sort) => find(r, p).map(x => ({...x, sort})))});
  return rules.partsOf(m).flatMap(r => r.players.map(p => { const {bad, good} = judged(r, p), line = (rule, x, text) => [rule, x.t, rules.plain(text, r)];
    return {round: r.n || 0, index: p.index, spec: rules.SHORT[p.spec], me: p === r.mine, result: r.result, score: rules.score(r, p)?.total ?? null,
      bad: bad.map(x => line(x.key, x, x.short(x))).sort((a, b) => a[1] - b[1]), good: good.map(x => line(rules.PLAY_NAMES[x.sort], x, x.text)).sort((a, b) => a[1] - b[1])}; }));
}

/* The matches in a data folder, and the names the service has collected there. */
export function stored(folder) {
  const names = join(folder, "names.json"), matches = join(folder, "matches");
  return {matches: readdirSync(matches).filter(f => f.endsWith(".json")).sort().map(f => json(join(matches, f))), facts: existsSync(names) ? {names: json(names)} : {}};
}
