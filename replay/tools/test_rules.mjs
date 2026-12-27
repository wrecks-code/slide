/* Every rule once on a made-up match where it has to speak up, and once where it has to stay quiet. */
import {load, verdicts} from "./rules.mjs";

const BM = 253, WARRIOR = 71, DISC = 256, SHAMAN = 264, PALADIN = 70, PRIEST_SPELL = "8122";
const ID = {"Freezing Trap": "187650", "Intimidation": "19577", "Binding Shot": "109248", "Scatter Shot": "213691", "Exhilaration": "109304", "Aspect of the Turtle": "186265", "Survival of the Fittest": "264735", "Roar of Sacrifice": "53480",
  "Bestial Wrath": "19574", "Counter Shot": "147362", "Polymorph": "118", "Hammer of Justice": "853", "Avatar": "107574", "Obsidian Scales": "363916", "Pain Suppression": "33206", "Divine Shield": "642", "Lay on Hands": "633", "Blessing of Protection": "1022", "Blessing of Spellwarding": "204018", "Trinket": "336126", "Psychic Scream": PRIEST_SPELL,
  "Purify": "527", "Die by the Sword": "118038", "Blessing of Sanctuary": "210256", "Barbed Shot": "217200", "Kill Command": "34026", "Fade": "586", "Grounding Totem": "204336", "Nullifying Shroud": "378464", "Precognition": "377362", "Recklessness": "1719", "Enraged Regeneration": "184364", "Penance": "47540", "Power Infusion": "10060", "Flash Heal": "2061", "Unending Resolve": "104773", "Spiritwalker's Grace": "79206", "Convoke the Spirits": "391528"};
const NAME = Object.fromEntries(Object.entries(ID).map(([name, id]) => [id, name])), CAT = {"Freezing Trap": "incapacitate", "Polymorph": "incapacitate", "Scatter Shot": "incapacitate", "Intimidation": "stun", "Binding Shot": "stun", "Hammer of Justice": "stun", "Psychic Scream": "disorient"};
let failed = 0, checked = 0, clock = 1.7e9;

/* Player 0 is you, a hunter with a healer (1) against a warrior (2) and their healer (3). More players come behind them. */
function match({result = "Loss", duration = 120, events = [], windows = [], extra = [], ...over} = {}) {
  const base = (guid, side, spec) => ({guid, side, spec, name: guid, realm: "", rating: 0, damage: 1e6, healing: HEAL.has(spec) ? 1e6 : 1e4, kicks: 0, kicksUsed: 0, dispels: 0, hp: {1: 100}, ccTaken: 0, ccWasted: 0, ccDone: 0, trinkets: 0, casts: [], deaths: 0, gear: [], pvp: []});
  const players = [base("Me", "ally", BM), base("Friend", "ally", DISC), base("Foe", "enemy", WARRIOR), base("Healer", "enemy", SHAMAN), ...extra.map(([guid, side, spec]) => base(guid, side, spec))];
  for (const [i, more] of Object.entries(over)) if (/^\d$/.test(i)) Object.assign(players[i], more, more.casts ? {casts: more.casts.map(([t, name]) => [t, ID[name], 1])} : {});
  events = events.map(e => ({id: ID[e.name], ...e, ...(e.type === "cc" ? {cat: CAT[e.name], cast: 0, dr: 0, ...e} : {})})).sort((a, b) => a.t - b.t);
  for (const e of events) if (e.type === "death") players[e.on].deaths++;
  return {id: over.id || `m${clock}`, start: over.start || (clock += 7200), kind: "2v2", zone: 1505, me: "Me", result, duration, players, events, windows: windows.map(w => ({before: 100, away: 0, hidden: 0, killed: null, answers: [], spells: [[w.side === "ally" ? 0 : 2, w.side === "ally" ? "Bestial Wrath" : "Avatar", w.side === "ally" ? ID["Bestial Wrath"] : ID.Avatar]], ...w})), rounds: [], decisive: over.decisive, spells: NAME, note: "", star: false};
}
const HEAL = new Set([DISC, SHAMAN]);
const cc = (t, end, by, on, name, more = {}) => ({type: "cc", t, end, by, on, name, ...more}), def = (t, end, by, name, on) => ({type: "def", t, end, by, name, ...(on === undefined ? {} : {on})}), trinket = (t, by) => ({type: "trinket", t, by, name: "Trinket", id: ID.Trinket}), death = (t, on, last = []) => ({type: "death", t, on, last});
const hp = pairs => Object.fromEntries(pairs), burst = (t, end, low, more = {}) => ({side: "enemy", target: 0, t, end, low, ...more});

const known = {names: {}}; for (const [id, wait] of [[ID.Intimidation, 60], [ID["Scatter Shot"], 30], [ID["Binding Shot"], 45], [ID[`Hammer of Justice`], 45], [ID["Psychic Scream"], 45]]) known.names[`cd/${id}`] = [wait];
/* What the player gets told, looked up in the last of the matches. The others are there to learn from. */
function judge(...matches) { return judged({}, ...matches); }
function judged(more, ...matches) {
  const rules = load({facts: known, ...more}), all = rules.of(matches.map(m => structuredClone(m))), m = all.find(m => m.id === matches.at(-1).id);
  return (index = 0, round = 0) => { const r = round ? m.rounds[round - 1] : m, {bad, good} = rules.run("verdict")(r, r.players[index]);
    return {bad: bad.map(x => ({key: x.key, t: x.t, text: x.short(x), also: x.also || []})), good: good.map(x => ({key: rules.PLAY_NAMES[x.sort], t: x.t, text: x.text})), rules, m: r}; };
}
function check(what, ok, seen) { checked++; if (!ok) { failed++; console.log(`FAIL ${what}\n     ${JSON.stringify(seen)}`); } }
/* `yes` must be blamed for `key` exactly once, `no` never. */
function rule(key, what, yes, no, index = 0) {
  for (const [ms, n] of [[yes, 1], [no, 0]]) { const {bad} = judge(...[ms].flat())(index); check(`${key}: ${what}, ${n ? "found once" : "not found"}`, bad.filter(x => x.key === key).length === n, bad); }
}

/* Exhilaration was pressed at 0:10 and is back after two minutes. */
const fell = (at, more = {}) => match({events: [def(10, 12, 0, "Exhilaration"), death(at, 0), ...more.events || []], 0: {casts: [[10, "Exhilaration"]]}, duration: at + 1});
rule("ready", "a defensive that was back at a death", fell(135), fell(60));
{
  const texts = m => judge(m)().bad.filter(x => x.key === "ready").map(x => x.text);
  const early = texts({...fell(141, {events: [cc(136.2, 141, 2, 0, "Hammer of Justice"), trinket(100, 0)]}), windows: [{...burst(131, 141, 0), answers: [], spells: [[2, "Avatar", ID.Avatar]]}]});
  check("ready: free at the start of the burst, stunned at its end", early.length === 1, early);
  const [brief, long] = [0.7, 3].map(n => texts(match({duration: 201, events: [trinket(5, 0), cc(196, 196 + n, 2, 0, "Hammer of Justice"), death(200, 0)]})));
  check("ready: the trinket only for a control that lasted", !brief.length && /Trinket/.test(long[0]), [brief, long]);
  const names = ["Exhilaration", "Survival of the Fittest", "Aspect of the Turtle", "Roar of Sacrifice"], all = texts(match({duration: 401, events: [...names.map((n, i) => def(5 + i, 7 + i, 0, n)), trinket(5, 0), cc(395, 398, 2, 0, "Hammer of Justice"), death(400, 0)], 0: {casts: names.map((n, i) => [5 + i, n])}}));
  check("ready: names everything that was up", ["Trinket", ...names].every(n => all[0]?.includes(n)), all);
}
rule("ready", "stunned from start to end there was nothing to press", fell(135), fell(135, {events: [cc(128, 135, 2, 0, "Hammer of Justice"), trinket(100, 0)]}));
{
  /* With the talent it comes back after a minute, which the matches before show. Another hunter in them has no such talent. */
  const quick = Array.from({length: 4}, () => match({duration: 200, events: [10, 71, 132, 193].map(t => def(t, t + 2, 0, "Exhilaration")), 0: {casts: [10, 71, 132, 193].map(t => [t, "Exhilaration"])}, extra: [["Other", "enemy", BM]], 4: {casts: [[10, "Exhilaration"], [135, "Exhilaration"]]}}));
  check("ready: goes by the cooldown the player really has", judge(...quick, fell(80))().bad.some(x => x.key === "ready"), judge(...quick, fell(80))().bad);
}
{
  /* What talents do, with a file made up for it: 1 takes up to a minute off Exhilaration, 2 brings it back sooner by what one does, 3 is Turtle, 4 a second Exhilaration, 5 may use it up. */
  const talented = {wait: {109304: 120, 186265: 180, 19577: 60}, spec: {}, talents: {1: [["s", [-30, -60], 109304]], 4: [["n", 1, 109304]], 6: [["%", -50, 109304], ["s", -20, 109304]], 7: [["l", 2, 19577], ["l%", 50, 118]]},
    pvp: {77: [["s", 60, 109304]]}, sets: [[[11, 12, 13], 2, BM, [["s", -60, 109304]]]], needs: {186265: [[3], []]}, sooner: {109304: [[2], []]}, unsure: {109304: [[5], []]}};
  const with_ = (at, talents, ranks = talents.map(() => 1), more = {}, press = [10]) => match({events: [...press.map(t => def(t, t + 2, 0, "Exhilaration")), death(at, 0)], 0: {casts: press.map(t => [t, "Exhilaration"]), talents, ranks, ...more}, duration: at + 1});
  const up = (...ms) => judged({talented}, ...ms)().bad.some(x => x.key === "ready" && /Exhilaration/.test(x.text));
  check("talents: back sooner after a single press", up(with_(80, [1], [2])) && !up(with_(80, [9])), [up(with_(80, [1], [2])), up(with_(80, [9]))]);
  check("talents: the rank counts", !up(with_(80, [1], [1])) && up(with_(110, [1], [1])));
  check("talents: percent after seconds", up(with_(62, [6])) && !up(with_(55, [6])));
  check("talents: a PvP talent and two pieces of a set count too", !up(with_(135, [9], [1], {pvp: ["77"]})) && up(with_(80, [9], [1], {gear: [[11], [12]]})) && !up(with_(80, [9], [1], {gear: [[11]]})));
  check("talents: with a second charge one press leaves one", up(with_(20, [4])) && !up(with_(40, [4], [1], {}, [10, 20])));
  check("talents: never blamed for what may be used up already", !up(with_(200, [5])));
  /* The matches before show it back after a minute: that counts for the same talents, but not where only the fight did it. */
  const before = talents => Array.from({length: 4}, () => ({...with_(200, talents, [1], {}, [10, 71, 132, 193]), events: []}));
  check("talents: what was seen has the last word", up(...before([9]), with_(80, [9])) && !up(...before([9]), with_(80, [1], [1])));
  check("talents: what a fight brings back sooner is no promise for the next one", !up(...before([2]), with_(80, [2])) && up(...before([2]), with_(133, [2])));
  const past = Array.from({length: 6}, () => match({events: [def(30, 38, 0, "Aspect of the Turtle")], 0: {casts: [[30, "Aspect of the Turtle"]]}})), turtle = talents => judged({talented}, ...past, match({events: [death(70, 0)], duration: 71, 0: {talents, ranks: [1]}}))().bad.some(x => /Turtle/.test(x.text));
  check("talents: nobody had what they did not pick", turtle([3]) && !turtle([9]));
  const {rules, m} = judged({talented}, match({events: [cc(10, 15, 0, 2, "Intimidation"), cc(30, 36, 0, 2, "Polymorph"), cc(50, 55, 1, 2, "Intimidation")], 0: {talents: [7], ranks: [1]}}))(), last = rules.run("wouldLast");
  check("talents: a longer control is measured apart", JSON.stringify(m.events.map(e => e.longer)) === "[[2,1],[0,1.5],null]" && last(m.events[0]) === 5, m.events);
}
{
  /* Turtle in every match but this one. Never pressed is one mistake if it would have saved a life, and none if nobody needed it. */
  const past = Array.from({length: 6}, () => match({events: [def(30, 38, 0, "Aspect of the Turtle")], 0: {casts: [[30, "Aspect of the Turtle"]]}}));
  const died = judge(...past, match({events: [death(70, 0)], duration: 71}))().bad, fine = judge(...past, match({events: [death(70, 1)], duration: 71}))().bad;
  check("ready: a defensive never pressed is one mistake at a death", died.filter(x => /Turtle/.test(x.text)).length === 1, died);
  check("ready: a defensive never pressed at full health is none", !fine.some(x => /Turtle/.test(x.text)), fine);
}
{
  /* The second round of a shuffle still knows what was pressed in the first. */
  const one = match({events: [def(10, 12, 0, "Exhilaration")], 0: {casts: [[10, "Exhilaration"]]}, duration: 60}), two = match({events: [death(50, 0)], duration: 51});
  const whole = {...match({events: [...one.events, death(150, 0)], duration: 151}), kind: "Solo Shuffle", rounds: [{...one, n: 1, from: 0}, {...two, n: 2, from: 100}]};
  check("ready: every round of a shuffle knows the whole session", judge(whole)(0, 2).bad.some(x => x.key === "ready"), judge(whole)(0, 2).bad);
}
rule("outside", "an external ready as a mate died", match({duration: 150, events: [def(10, 20, 0, "Roar of Sacrifice", 1), death(140, 1)], 0: {casts: [[10, "Roar of Sacrifice"]]}}), match({events: [def(80, 90, 0, "Roar of Sacrifice", 1), death(90, 1)], 0: {casts: [[80, "Roar of Sacrifice"]]}}));
{
  /* A paladin next to you. Forbearance keeps his blessing off you for half a minute, and the two blessings share a cooldown. */
  const blessed = (events, casts) => match({start: 1.6e9 + 600, duration: 141, extra: [["Pala", "ally", PALADIN], ["Fourth", "enemy", 62]], events: [...events, death(140, 0)], 4: {casts}});
  const first = [5, "Blessing of Protection"], sat = (...m) => judge(...m)(4).bad.filter(x => x.key === "outside");
  const past = match({start: 1.6e9, duration: 60, extra: [["Pala", "ally", PALADIN]], events: [def(5, 15, 4, "Blessing of Protection", 1), def(20, 21, 4, "Lay on Hands", 1)], 4: {casts: [first, [20, "Lay on Hands"]]}});
  check("outside: Lay on Hands and Blessing of Protection ready as a mate died", sat(past, blessed([], [])).some(x => /Protection/.test(x.text) && /Lay on Hands/.test(x.text)), sat(past, blessed([], [])));
  check("outside: not on someone with Forbearance", !sat(past, blessed([def(120, 128, 0, "Divine Shield")], [])).length, sat(past, blessed([def(120, 128, 0, "Divine Shield")], [])));
  check("outside: Blessing of Spellwarding uses up Blessing of Protection", !sat(past, blessed([def(60, 70, 4, "Blessing of Spellwarding", 1)], [[60, "Blessing of Spellwarding"]])).some(x => /Protection/.test(x.text)), sat(past, blessed([def(60, 70, 4, "Blessing of Spellwarding", 1)], [])));
}
{
  /* The day's first match shows who has what. */
  const day = 1.65e9, roar = match({start: day, duration: 60, events: [def(5, 17, 0, "Roar of Sacrifice", 1), def(8, 16, 1, "Pain Suppression", 0), trinket(9, 1)], 0: {casts: [[5, "Roar of Sacrifice"]]}, 1: {casts: [[8, "Pain Suppression"]]}});
  const lost = (on, events, more = {}) => match({start: day + 300, duration: 101, events: [death(100, on), ...events], extra: [["Mate", "ally", PALADIN]], ...more});
  rule("outside", "one that can be pressed in a stun", [roar, lost(4, [cc(95, 100, 2, 0, "Hammer of Justice")])], [roar, lost(4, [cc(95, 100, 2, 0, "Polymorph")])]);
  rule("late", "the trinket kept in control as a mate died", [roar, lost(0, [cc(94, 100, 2, 1, "Hammer of Justice")])], [roar, lost(0, [cc(97.5, 100, 2, 1, "Hammer of Justice")])], 1);
}
rule("ready", "not alone against both of them", fell(135), fell(135, {events: [death(120, 1)]}));
rule("ready", "not what came back in the last two seconds", fell(135), fell(71));
rule("trinket", "not to go for a kill", ...[80, 30].map(low => match({2: {hp: hp([[1, 100], [28, low]])}, events: [cc(29, 31, 2, 0, "Hammer of Justice"), trinket(31, 0), ...[1, 2, 3, 4, 5, 6].map(i => cc(40 + i * 10, 46 + i * 10, 2, 0, "Hammer of Justice"))]})));
{
  const left = (more = {}) => match({...more, 1: {casts: [[1, "Purify"]], ...more[1]}, events: [cc(30, 38, 2, 0, "Polymorph"), ...more.events || []]});
  rule("dispel", "a control left on a mate", left(), left({events: [{type: "dispel", t: 33, by: 1, on: 0, name: "Polymorph", id: ID.Polymorph}], 1: {casts: [[33, "Purify"]]}}), 1);
  rule("dispel", "not where a stun holds them all the while", left(), left({events: [cc(29.8, 37.5, 2, 0, "Kidney Shot", {id: "408", cat: "stun"})]}), 1);
  rule("dispel", "not while someone is dying", left(), left({1: {hp: hp([[1, 100], [29, 20]])}}), 1);
  rule("dispel", "not in two halves of a second", left(), left({events: [cc(31.5, 36.5, 2, 1, "Hammer of Justice")]}), 1);
  rule("dispel", "not while the dispel is still away", left(), left({1: {casts: [[29.5, "Purify"]]}}), 1);
}
rule("blind", "out of the healer's sight at a death", match({events: [death(50, 0)], 0: {heal: "2".repeat(44) + "0".repeat(16)}}), match({events: [death(50, 0)], 0: {heal: "2".repeat(60)}}));
{
  const open = {0: {casts: [[5, "Scatter Shot"]], reach: "1".repeat(120)}}, first = cc(5, 9, 0, 3, "Scatter Shot"), sat = judge(match({...open, events: [first]}))().bad.filter(x => x.key === "sat");
  check("sat: a control that would have worked on their healer", sat.length === 1, sat);
  for (const name of ["Ultimate Penitence", "Psychic Shroud", "Nullifying Shroud", "Precognition", "Phase Shift", "Spirit of Redemption"]) { const {bad} = judge(match({...open, 3: {guards: [[30, 120, name]]}, events: [first]}))(); check(`sat: not while their healer had ${name}`, !bad.some(x => x.key === "sat"), bad); }
  const stun = {0: {casts: [[5, "Intimidation"]], reach: "1".repeat(120)}, events: [cc(5, 9, 0, 3, "Intimidation")]}, held = judge(match({...stun, 3: {guards: [[60, 120, "Blessing of Sanctuary"]]}}))().bad;
  const again = [22, 32, 42, 52, 62, 72, 82, 92, 102, 112].map(t => [t, null, "IMMUNE", "Freezing Trap", ["dr"]]), traps = judge(match({0: {...open[0], traps: again}, events: [cc(5, 9, 0, 3, "Scatter Shot")]}))().bad;
  check("sat: not while a trap on them was still immune", !traps.some(x => x.key === "sat"), traps);
  check("sat: a stun counts, but not into Blessing of Sanctuary", judge(match(stun))().bad.some(x => x.key === "sat") && !held.some(x => x.key === "sat"), held);
}
{
  const base = {0: {casts: [[5, "Scatter Shot"]], reach: "1".repeat(120)}, events: [cc(5, 9, 0, 3, "Scatter Shot")]}, low = Object.fromEntries(Array.from({length: 120}, (_, i) => [i + 1, 40]));
  rule("sat", "not while you are dying", match(base), match({...base, 0: {...base[0], hp: low}}));
  rule("sat", "not while their healer is dying", match(base), match({...base, 3: {hp: low}}));
}
const calmCc = end => [cc(20, end, 2, 0, "Hammer of Justice"), trinket(end, 0)];
const pinned = wait => ({events: [cc(20, 20 + wait, 2, 0, "Hammer of Justice"), trinket(20 + wait, 0), ...[1, 2, 3, 4, 5, 6].map(i => cc(40 + i * 6, 45.8 + i * 6, 2, 1, "Hammer of Justice"))], windows: [burst(19, 30, 40)], 0: {hp: hp([[1, 100], [21, 40]])}});
rule("trinket", "the trinket with nobody in danger", match({events: calmCc(22)}), match(pinned(1)));
{
  const good = judge(match({events: [...calmCc(20.5), death(26, 2)]}), match({events: [...[1, 2, 3, 4, 5, 6].flatMap(i => [cc(20 + i * 8, 25 + i * 8, 2, 1, "Hammer of Justice")])]}), match({events: [...calmCc(20.5), death(26, 2)]}))();
  check("trinket: one press is never good and bad", !(good.bad.some(x => x.key === "trinket") && good.good.some(x => x.key === "Good trinkets")), good);
}
rule("trinket", "not to kick something", match({events: calmCc(20.8)}), match({events: [...calmCc(20.8), {type: "kick", t: 21.5, by: 0, on: 3, name: "Convoke the Spirits", id: "391528", kick: ID["Counter Shot"]}]}));
rule("late", "a trinket that waited while it burned", match(pinned(3)), match(pinned(1)));
rule("idle", "nothing pressed with the enemy in range", match({0: {idle: [[30, 4, 4]]}}), match({0: {idle: [[30, 4, 1]]}}));
const poly = (more = {}) => ({events: [cc(30, 36, 2, 1, "Polymorph", {cast: 1.5, dists: [20, 20, 0, 20]}), {type: "kick", t: 3, by: 0, on: 2, name: "Polymorph", kick: ID["Counter Shot"]}, ...more.events || []]});
rule("idle", "not while every enemy is immune", match({0: {idle: [[30, 4, 4]]}}), match({0: {idle: [[30, 4, 4]]}, events: [def(29, 37, 2, "Divine Shield")]}));
rule("open", "a cast that a ready kick let through", match(poly()), match(poly({events: [{type: "miss", t: 20, by: 0, on: 2, name: "Counter Shot", id: ID["Counter Shot"]}]})));
{
  const big = (cast = {}, more = {}) => ({...poly(), 0: {reach: "2".repeat(120)}, decisive: [{t: 60, type: "cast", name: "Glacial Spike", id: "199786", by: 2, on: 1, cast: 2, dists: [20, 20, 0, 20], share: 25, died: 1, ...cast}], ...more});
  const heal = more => big({name: "Flash Heal", id: "2061", by: 3, on: 2, died: undefined, low: 20, ...more}), gone = more => match({...big(), ...more, events: [...poly().events, ...more.events || []]});
  rule("through", "what somebody died to, with the kick ready", match(big()), match(big({dists: [45, 20, 0, 20]})));
  rule("through", "the heal that saved their target", match(heal()), match(heal({share: 11})));
  rule("through", "not what no kick stops", match(big()), match(big({name: "Collapsing Star"})));
  rule("through", "not from behind a pillar", match(big()), match(big({hidden: [0]})));
  rule("through", "not while the kick was on cooldown", match(big()), gone({events: [{type: "miss", t: 50, by: 0, on: 2, name: "Counter Shot", id: ID["Counter Shot"]}]}));
  const healer = hp => match(big({on: 0}, {0: {hp}, 1: {spec: SHAMAN, reach: "2".repeat(120)}, events: [{type: "kick", t: 5, by: 1, on: 2, name: "Polymorph", kick: "57994"}]}));
  rule("through", "not from a healer whose mate is about to die", healer({1: 100}), healer({1: 100, 58: 20}), 1);
  rule("through", "not while stunned", match(big()), gone({events: [cc(57, 61, 2, 0, "Hammer of Justice")]}));
}
rule("open", "nothing stops them in Precognition, only what is left of the cast after it", match({...poly(), 2: {guards: [[26, 29.4, "Precognition"]]}}), match({...poly(), 2: {guards: [[26, 29.6, "Precognition"]]}}));
rule("open", "none after the own death, three against three", match({...poly(), extra: [["Third", "ally", PALADIN], ["Fourth", "enemy", 62]]}), match({...poly({events: [death(25, 0)]}), extra: [["Third", "ally", PALADIN], ["Fourth", "enemy", 62]]}));
{
  const quiet = (what, m) => { const {bad} = judge(m)(); check(`open: ${what}`, !bad.some(x => x.key === "open"), bad); };
  const caster = more => match({...poly(), 2: more}), whole = poly(), seen = more => match({...whole, events: whole.events.map(e => e.type === "cc" ? {...e, ...more} : e)});
  quiet("not from behind a pillar", seen({hidden: [0]}));
  quiet("not where nobody knows how far it was", seen({dists: [null, 20, 0, 20]}));
  quiet("not from inside Aspect of the Turtle", match(poly({events: [def(27, 35, 0, "Aspect of the Turtle")]})));
  quiet("not into Unending Resolve", match(poly({events: [def(27, 35, 2, "Unending Resolve")]})));
  quiet("not into the first seconds of Spiritwalker's Grace", match(poly({events: [def(26, 41, 2, "Spiritwalker's Grace")]})));
  quiet("not into Obsidian Scales with the talent for it", match({...poly({events: [def(26, 38, 2, "Obsidian Scales")]}), 2: {pvp: [378444]}}));
  for (const m of [match(poly({events: [def(20, 35, 2, "Spiritwalker's Grace")]})), match(poly({events: [def(26, 38, 2, "Obsidian Scales")]}))]) { const {bad} = judge(m)(); check("open: into what lets kicks through it counts", bad.some(x => x.key === "open"), bad); }
}
const trapped = more => match({events: [cc(30, 38, 2, 0, "Freezing Trap"), {type: "dispel", t: 2, by: 1, on: 0, name: "Polymorph", id: "118"}, ...more], windows: []});
rule("dispel", "magic control left on a mate", trapped([]), trapped([{type: "dispel", t: 29.5, by: 1, on: 0, name: "Fear", id: "5782"}]), 1);
const eaten = low => match({0: {hp: hp([[1, 100], [29, low]])}, 1: {pvp: [408557]}, events: [cc(30, 36, 2, 1, "Polymorph", {cast: 1.5, dists: [20, 20, 0, 20]})]});
rule("ate", "a cast eaten with Fade up while a mate was hurt", eaten(50), eaten(90), 1);
rule("help", "a mate left in a stun that Sanctuary ends", match({extra: [["Pala", "ally", PALADIN], ["Fourth", "enemy", 62]], 4: {casts: [[1, "Blessing of Sanctuary"]]}, events: [cc(80, 85, 2, 1, "Hammer of Justice")]}), match({extra: [["Pala", "ally", PALADIN], ["Fourth", "enemy", 62]], 4: {casts: [[50, "Blessing of Sanctuary"]]}, events: [cc(80, 85, 2, 1, "Hammer of Justice")]}), 4);
{
  const left = more => match({extra: [["Pala", "ally", PALADIN], ["Fourth", "enemy", 62]], 4: {casts: [[1, "Blessing of Sanctuary"]]}, events: [cc(80, 85, 2, 1, "Hammer of Justice"), ...more]});
  rule("help", "not while they sat in something else as well", left([]), left([cc(81, 84, 3, 1, "Cyclone", {cat: "disorient"})]), 4);
}
rule("whiff", "a scream that reached nobody", match({1: {casts: [[30, "Psychic Scream"]]}}), match({1: {casts: [[30, "Psychic Scream"]]}, events: [cc(30, 36, 1, 2, "Psychic Scream")]}), 1);
const long = [1, 2, 3, 4, 5, 6].map(i => cc(i * 9, i * 9 + 8, 1, 3, "Freezing Trap")), hit = (t, press) => match({duration: 200, events: [...long, cc(100, t, 1, 3, "Freezing Trap"), {type: "break", t, by: 0, on: 3, name: "Freezing Trap", id: ID["Freezing Trap"], hit: [ID["Barbed Shot"], "Barbed Shot"]}], 0: {casts: [[press, "Barbed Shot"]]}});
rule("broke", "damage pressed into the own control", hit(103, 103), hit(103, 98));
rule("broke", "none after the own death", hit(103, 103), {...hit(103, 102), events: [...hit(103, 102).events, death(102.5, 0)]});
const answered = (low, wall) => match({events: [def(5, 7, 0, "Aspect of the Turtle"), ...wall], 0: {casts: [[5, "Aspect of the Turtle"]], hp: hp([[1, 100], [205, low]])}, windows: [burst(200, 212, low)], duration: 240});
rule("burst", "nothing pressed into a burst", answered(30, []), answered(30, [def(202, 210, 1, "Pain Suppression", 0)]));
rule("low", "a wall that came at 20%", match({windows: [burst(20, 32, 20)], 0: {hp: hp([[1, 100], [23, 45], [25, 20]]), casts: [[26, "Aspect of the Turtle"]]}, events: [def(26, 34, 0, "Aspect of the Turtle")]}), match({windows: [burst(20, 32, 60)], 0: {hp: hp([[1, 100], [25, 60]]), casts: [[26, "Aspect of the Turtle"]]}, events: [def(26, 34, 0, "Aspect of the Turtle")]}));
{
  const wall = (from, more = []) => match({windows: [burst(20, 32, 20)], 0: {hp: hp([[1, 100], [from, 45], [25, 20]]), casts: [[26, "Aspect of the Turtle"]]}, events: [def(26, 34, 0, "Aspect of the Turtle"), ...more]});
  rule("low", "not where health fell in a second", wall(23), wall(25));
  rule("low", "not alone against both of them", wall(23), wall(23, [death(15, 1)]));
}
{
  const shot = {...hit(103, 103)}, blow = name => { const m = structuredClone(shot); m.events.find(e => e.type === "break").hit = ["1", name]; return judge(m)().bad.filter(x => x.key === "broke").length; };
  check("broke: not by what nobody pressed, like an automatic shot", blow("Auto Shot") === 0 && blow("Stomp") === 1, [blow("Auto Shot"), blow("Stomp")]);
}
const twice = level => match({windows: [burst(28, 40, level)], 0: {hp: hp([[1, 100], [29, level]]), casts: [[31, "Survival of the Fittest"]]}, events: [def(30, 38, 1, "Pain Suppression", 0), def(31, 37, 0, "Survival of the Fittest")]});
rule("double", "a second wall at high health", twice(90), twice(50));
rule("early", "a wall with nobody hurt", match({0: {casts: [[30, "Survival of the Fittest"]]}, events: [def(30, 36, 0, "Survival of the Fittest")]}), match({windows: [burst(28, 40, 60)], 0: {hp: hp([[1, 100], [30, 60]]), casts: [[30, "Survival of the Fittest"]]}, events: [def(30, 36, 0, "Survival of the Fittest")]}));
rule("double", "not where the trinket ended something the log doesn't know", ...[["Hammer of Justice"], []].map(broke => match({windows: [burst(28, 40, 90, {answers: [[0, "Trinket", ID.Trinket, 30], [0, "Survival of the Fittest", ID["Survival of the Fittest"], 31]]})], 0: {hp: hp([[1, 100], [29, 90]]), casts: [[31, "Survival of the Fittest"]]}, events: [{...trinket(30, 0), broke}, def(31, 37, 0, "Survival of the Fittest"), {type: "off", t: 28, end: 40, by: 2, name: "Avatar"}]})));
const gift = low => match({1: {hp: hp([[1, 100], [28, low]])}, 0: {casts: [[30, "Roar of Sacrifice"]]}, windows: [burst(26, 40, low, {target: 1})], events: [def(30, 42, 0, "Roar of Sacrifice")]});
rule("early", "an external on yourself while a mate is dying", gift(25), gift(80));
const into = up => match({windows: [{side: "ally", target: 2, t: 30, end: 42, low: 70}], events: [def(up, up + 8, 2, "Die by the Sword"), {type: "off", t: 30, end: 45, by: 0, name: "Bestial Wrath"}]});
rule("wall", "a big cooldown into a running wall", into(28), into(31));
{
  const other = (name, more) => match({windows: [{side: "ally", target: 2, t: 30, end: 42, low: 70}], events: [def(28, 36, 2, name), {type: "off", t: 30, end: 45, by: 0, name: "Bestial Wrath"}], ...more});
  rule("wall", "a small one is no reason to wait", other("Die by the Sword"), other("Barkskin"));
  rule("wall", "not where somebody else was being hit", other("Die by the Sword"), other("Die by the Sword", {3: {hp: hp([[1, 100], [32, 50]])}}));
}
rule("into", "hits into an immunity that was there to see", match({events: [def(30, 38, 2, "Divine Shield")], 0: {casts: [[33, "Kill Command"], [34, "Barbed Shot"]], into: [[33, ID["Kill Command"], "Kill Command", 2, "IMMUNE"], [34, ID["Barbed Shot"], "Barbed Shot", 2, "IMMUNE"]]}}), match({events: [def(30, 38, 2, "Divine Shield")], 0: {casts: [[30.5, "Kill Command"], [31, "Barbed Shot"]], into: [[30.5, ID["Kill Command"], "Kill Command", 2, "IMMUNE"], [31, ID["Barbed Shot"], "Barbed Shot", 2, "IMMUNE"]]}}));
{
  const row = (t, name) => [t, ID[name] || "1", name, 2, "IMMUNE"], bubble = (casts, rows) => match({events: [def(30, 38, 2, "Divine Shield")], 0: {casts, into: rows}});
  rule("into", "one press that misses twice is one", bubble([[33, "Kill Command"], [35, "Kill Command"]], [row(33, "Kill Command"), row(35, "Kill Command")]), bubble([[33, "Kill Command"]], [row(33, "Kill Command"), row(33.2, "Kill Command")]));
  const mirror = name => match({3: {}, 2: {guards: [[28, 33, "Spell Reflection"]]}, 0: {into: [[32, "1", name, 2, "REFLECT"]]}});
  rule("into", "a quick spell to take a reflect off is no mistake", mirror("Chaos Bolt"), mirror("Shadow Word: Pain"));
}
const shrouded = (name, from, press, land = press) => match({3: {guards: [[from, from + 8, "Nullifying Shroud"]]}, 0: {casts: [[press, name]], missed: [[land, ID[name], name, 3, "IMMUNE", ["up", "Nullifying Shroud", ID["Nullifying Shroud"], 3]]]}});
rule("immune", "control into a shroud that was up", shrouded("Intimidation", 28, 30), shrouded("Intimidation", 29.8, 30));
rule("immune", "never for what waits on the ground, anyone can walk out of it", shrouded("Intimidation", 28, 30), shrouded("Binding Shot", 28, 30, 32));
rule("immune", "a buff that had just come up", shrouded("Intimidation", 28.9, 30), shrouded("Intimidation", 29.2, 30));
rule("trap", "a trap that caught nobody", match({0: {traps: [[30, null, null, null, null]]}}), match({0: {traps: [[30, 0.6, null, null, null]]}}));
{
  const {bad} = judge(match({0: {traps: [[30, 8, null, null, null]]}, events: [cc(38, 44, 0, 3, "Freezing Trap")]}))();
  check("trap: somebody walking into it later is a miss", bad.some(x => x.key === "trap" && /walked in 8 s later/.test(x.text)), bad);
  const short = judge(match({0: {traps: [[30, null, null, null, null]]}, events: [cc(26, 30.5, 0, 3, "Intimidation")]}))().bad;
  check("trap: says when the stun was too short", short.some(x => /with only 0.5 s left on Intimidation/.test(x.text)), short);
}
{
  const stray = by => match({windows: [{side: "ally", target: 2, t: 28, end: 40, low: 60}], 0: {casts: [[30, "Freezing Trap"], [31.6, "Kill Command"]], traps: [[30, 0.8, null, null, null]]}, events: [cc(30.8, 32, 0, 2, "Freezing Trap"), {type: "break", t: 32, by, on: 2, name: "Freezing Trap", id: ID["Freezing Trap"], hit: [ID["Kill Command"], "Kill Command"]}, ...[1, 2, 3, 4, 5].map(i => cc(50 + i * 9, 58 + i * 9, 0, 3, "Freezing Trap"))]});
  rule("trap", "it caught the one being killed", stray(0), match({0: {traps: [[30, 0.6, null, null, null]]}}));
  const {bad} = judge(stray(0))(); check("broke: the throw was the mistake, not the shot", !bad.some(x => x.key === "broke"), bad);
}
const totem = t => match({0: {traps: [[30, null, "IMMUNE", "Grounding Totem", null]]}, 3: {casts: [[t, "Grounding Totem"]]}});
const thrown = (...events) => match({0: {traps: [[30, null, null, null, null]]}, events}), said = (key, m) => judge(m)().bad.filter(x => x.key === key).map(x => x.text);
rule("trap", "not where the healer trinketed as it flew", thrown({...trinket(28, 3), broke: ["Intimidation"]}), thrown({...trinket(29.8, 3), broke: ["Intimidation"]}));
rule("trap", "not where one of them dies that moment", thrown(), thrown(death(30.4, 2)));
check("trap: what came too late says so", /, 1 s after Intimidation ended$/.test(said("trap", thrown(cc(25, 29, 0, 3, "Intimidation")))[0]), said("trap", thrown(cc(25, 29, 0, 3, "Intimidation"))));
rule("trap", "a totem that was there to see", totem(28.5), totem(30.2));
const late = met => match({duration: 60, 0: {casts: [[5, "Barbed Shot"], [10, "Kill Command"], [18, "Kill Command"], [26, "Kill Command"], [34, "Kill Command"], [40, "Bestial Wrath"]]}, events: [cc(met, met + 4, 2, 0, "Hammer of Justice")]});
rule("big", "held back from the moment the teams met", late(5), late(25));
rule("big", "a big cooldown left ready", match({duration: 60, 0: {casts: [[5, "Barbed Shot"], [10, "Kill Command"], [18, "Kill Command"], [26, "Kill Command"], [40, "Bestial Wrath"]]}}), match({duration: 60, 0: {casts: [[5, "Bestial Wrath"]]}}));
rule("big", "not while there was nothing to hit", late(5), match({duration: 60, 0: {casts: [[5, "Barbed Shot"], [40, "Bestial Wrath"]]}, events: [cc(5, 9, 2, 0, "Hammer of Justice")]}));
{
  const off = (t, end, by, name, on) => ({type: "off", t, end, by, name, ...(on === undefined ? {} : {on})}), priest = (at, runs) => match({duration: 100, 1: {casts: [[at, "Power Infusion"]]}, events: [off(at, at + 15, 1, "Power Infusion", 0), ...runs]});
  rule("alone", "on a mate with nothing up", priest(20, [off(45, 60, 0, "Avatar")]), priest(20, [off(22, 40, 0, "Avatar")]), 1);
  rule("alone", "as the burst of a mate runs out", priest(38, [off(20, 40, 0, "Avatar")]), priest(24, [off(20, 40, 0, "Avatar")]), 1);
}
rule("miss", "a kick into nothing", match({events: [{type: "miss", t: 30, by: 0, on: 2, name: "Counter Shot", id: ID["Counter Shot"]}]}), match({events: [{type: "kick", t: 30, by: 0, on: 2, name: "Polymorph", id: "118", kick: ID["Counter Shot"]}]}));
const bounced = from => match({events: [{type: "miss", t: 30, by: 0, on: 2, name: "Counter Shot", id: ID["Counter Shot"], immune: true}], 2: {guards: [[from, 33, "Precognition"]]}});
rule("miss", "not into what came up that very moment", bounced(27), bounced(29.8));
check("miss: it says what the kick bounced off", /, immune in Precognition$/.test(said("miss", bounced(27))[0]), said("miss", bounced(27)));
rule("miss", "not where a mate was a moment faster", ...[29, 29.9].map(t => match({events: [{type: "kick", t, by: 1, on: 2, name: "Polymorph", id: "118", kick: "15487"}, {type: "miss", t: 30, by: 0, on: 2, name: "Counter Shot", id: ID["Counter Shot"]}]})));
{
  /* Penance: the log has no line for it. */
  const penance = (casts, more = {}) => match({events: [{type: "miss", t: 30, by: 0, on: 3, name: "Counter Shot", id: ID["Counter Shot"]}], 0: {kicksUsed: 1}, 3: {spec: DISC, casts, ...more}}), missed = m => judge(m)().bad.some(x => x.key === "miss");
  const got = judge(penance([[29.2, "Penance"]]))();
  check("miss: a kick into Penance is a kick", !got.bad.some(x => x.key === "miss") && got.m.players[0].kicks === 1 && got.m.events.some(e => e.type === "kick" && e.name === "Penance"), [got.bad, got.m.events]);
  check("miss: not if they went on with Holy spells", missed(penance([[29.2, "Penance"], [30.8, "Flash Heal"]])));
  check("miss: not if Penance was over", missed(penance([[27, "Penance"]])));
  check("miss: not if it gave them Precognition", missed(penance([[29.2, "Penance"]], {guards: [[30.1, 34, "Precognition"]]})));
  const one = penance([[29.2, "Penance"]]), whole = {...structuredClone(one), id: "whole", kind: "Solo Shuffle", rounds: [{...structuredClone(one), n: 1, from: 0}]}, part = judge(whole)(0, 1);
  check("miss: the same in a round of a shuffle", !part.bad.some(x => x.key === "miss") && part.m.players[0].kicks === 1, part.m.players[0].kicks);
}
{
  const drop = more => match({duration: 100, windows: [{side: "ally", target: 2, t: 48, end: 62, low: 60}], 2: {hp: hp([[1, 100], [49, 60]])}, 0: {casts: [[5, "Freezing Trap"], ...more]}, events: [cc(5, 13, 0, 3, "Freezing Trap"), cc(50, 53, 1, 3, "Hammer of Justice")]});
  rule("chain", "their healer free in the middle of a burst with a trap ready", drop([]), drop([[53.5, "Freezing Trap"]]));
  const with_ = (more, own = {}) => { const m = drop([]); m.events.push(...more); m.events.sort((a, b) => a.t - b.t); Object.assign(m.players[0], own); return m; };
  rule("chain", "not on diminishing returns", drop([]), with_([cc(36, 40, 1, 3, "Polymorph", {cat: "incapacitate", id: ID.Polymorph, dr: 0})]));
  rule("chain", "not from out of reach", with_([], {reach: "2".repeat(100)}), with_([], {reach: "0".repeat(100)}));
  rule("chain", "not once the burst came to nothing", drop([]), (m => { m.players[2].hp = hp([[1, 100], [49, 60], [52, 95]]); return m; })(drop([])));
  rule("chain", "not while dying", drop([]), with_([], {hp: hp([[1, 100], [50, 30]])}));
}
const stacked = start => match({0: {casts: [[30, "Intimidation"]]}, events: [cc(start, start + 6, 1, 3, "Psychic Scream"), cc(30, 35, 0, 3, "Intimidation")]});
{
  const start = clock += 7200, scatter = pvp => match({start, duration: 200, 0: {casts: [[5, "Scatter Shot"]], pvp}, events: [cc(5, 9, 0, 2, "Scatter Shot")]}), other = pvp => ({...scatter(pvp), id: "next", start: start + 300, players: scatter(pvp).players.map((p, i) => i ? p : {...p, casts: []}), events: []});
  rule("held", "not a PvP talent that wasn't picked", [scatter([213691]), other([213691])], [scatter([213691]), other([356962])]);
}
rule("overlap", "control into control that had been running for a second", stacked(29), stacked(29.8));
{
  const half = (more = {}) => match({...more, 0: {casts: [[30, "Intimidation"]]}, events: [cc(20, 25, 1, more.on ?? 3, "Hammer of Justice"), cc(30, 32.5, 0, more.on ?? 3, "Intimidation", {dr: 1}), ...more.events || []]});
  rule("dr", "not on their healer while the other one is dying", half(), half({2: {hp: hp([[1, 100], [29, 40]])}}));
  rule("dr", "not to stop them while a mate is dying", half({on: 2}), half({on: 2, 1: {hp: hp([[1, 100], [29, 40]])}}));
  rule("dr", "not where a full control followed", half(), half({events: [cc(32.4, 38, 1, 3, "Polymorph")]}));
  const area = both => match({0: {casts: [[30, "Binding Shot"]]}, events: [cc(20, 25, 1, 3, "Hammer of Justice"), cc(32, 34, 0, 3, "Binding Shot", {dr: 1}), ...both ? [cc(31, 35, 0, 2, "Binding Shot")] : []]});
  rule("dr", "not where it caught the other one at full length", area(false), area(true));
}
const again = start => match({0: {casts: [[30, "Freezing Trap"]]}, events: [cc(start, 29.7, 1, 3, "Polymorph"), cc(30.8, 34.8, 0, 3, "Freezing Trap", {dr: 1})]});
rule("dr", "control on the same diminishing returns", again(24), again(29.6));
rule("held", "a stun not pressed for more than a minute", match({duration: 200, 0: {casts: [[5, "Intimidation"]]}, events: [cc(5, 10, 0, 2, "Intimidation")]}), match({duration: 100, 0: {casts: [[5, "Intimidation"]]}, events: [cc(5, 10, 0, 2, "Intimidation")]}));

{
  /* A trap nothing held them for is a Kobe, on diminishing returns or not. */
  const {bad, good} = judge(match({0: {casts: [[30, "Freezing Trap"]], traps: [[30, 0.8, null, null, null]]}, events: [cc(20, 26, 1, 3, "Polymorph"), cc(30.8, 34.8, 0, 3, "Freezing Trap", {dr: 1})]}))();
  check("verdict: a Kobe trap is no mistake", good.some(x => x.key === "Kobe traps") && !bad.some(x => x.key === "dr"), {bad, good});
  const broken = by => judge(match({0: {casts: [[30, "Freezing Trap"]], traps: [[30, 0.8, null, null, null]]}, events: [cc(30.8, 33, 0, 3, "Freezing Trap"), {type: "break", t: 33, by, on: 3, name: "Freezing Trap", id: ID["Freezing Trap"], hit: [ID["Barbed Shot"], "Barbed Shot"]}, ...[0, 1, 2, 3, 4, 5].map(i => cc(50 + i * 9, 58 + i * 9, 1, 3, "Freezing Trap"))]}))().good.filter(x => x.key === "Kobe traps" && x.t < 40).length;
  check("verdict: no Kobe if your own team broke it", broken(1) === 0 && broken(2) === 1, [broken(1), broken(2)]);
  /* Silence is a kick and a control: where it lands it did its job. */
  const silence = {type: "miss", t: 30, by: 0, on: 3, name: "Silence", id: "15487"}, hit = cc(30, 34, 0, 3, "Silence", {id: "15487", cat: "silence"});
  const [fine, wasted] = [judge(match({events: [silence, hit], 0: {kicksUsed: 1}}))(), judge(match({events: [silence], 0: {kicksUsed: 1}}))()];
  check("miss: a silence that lands is none, one that does not is", !fine.bad.some(x => x.key === "miss") && wasted.bad.filter(x => x.key === "miss").length === 1, [fine.bad, wasted.bad]);
  check("miss: it does not count as a used kick either", fine.m.players[0].kicksUsed === 0 && wasted.m.players[0].kicksUsed === 1, fine.m.players[0].kicksUsed);
}
{
  /* A kick into nothing gives them Precognition. What fails on it is the same mistake. */
  const late = judge(match({3: {guards: [[30, 34, "Precognition"]]}, events: [{type: "miss", t: 30, by: 0, on: 3, name: "Counter Shot", id: ID["Counter Shot"]}], 0: {casts: [[31.5, "Intimidation"]], missed: [[31.5, ID.Intimidation, "Intimidation", 3, "IMMUNE", ["up", "Precognition", ID.Precognition, 3]]]}}))().bad;
  check("verdict: what follows from a mistake is part of it", late.length === 1 && late[0].key === "miss" && late[0].also.length === 1, late);
}
{
  /* At 0% first, dead a few seconds after the burst: one attempt, one moment. */
  const low = hp([[1, 100], [30, 60], [34, 8], [38, 20], [44, 5]]), burned = judge(match({windows: [burst(30, 40, 8)], 0: {hp: low}, events: [death(45, 0)]}))(), healed = judge(match({windows: [burst(30, 40, 8)], 0: {hp: {...low, 40: 80}}, events: [death(45, 0)]}))();
  const tries = x => x.rules.attempts(x.m).map(y => [y.at, !!y.d]);
  check("attempts: a death right after a burst belongs to it", JSON.stringify(tries(burned)) === "[[45,true]]", tries(burned));
  check("attempts: healed up in between, the burst was survived, and its time is the lowest health", JSON.stringify(tries(healed)) === "[[34,false],[45,true]]", tries(healed));
}
{
  /* Wins and losses side by side, from 40 of each on. Only a gap too big for chance moves a mistake up. */
  const {compared} = load().run("({compared})"), side = (hit, n) => ({hit, n});
  check("odds: nothing with few matches", compared(side(1, 39), side(20, 60)) === null);
  check("odds: a clear gap tells something", compared(side(1, 100), side(14, 100)).tells === true);
  check("odds: a small one does not, nor one the other way round", !compared(side(35, 100), side(42, 100)).tells && !compared(side(14, 100), side(1, 100)).tells);
}
{
  /* Two characters in one evening, and one of them in two specs: every list and score stands for one of them only. */
  const rules = load(), at = (start, me, spec, name = me, realm = "Here") => { const m = structuredClone(match({start, id: `m${start}`})), mine = m.players.find(p => p.guid === me); m.me = me; Object.assign(mine, {spec, name, realm}); return m; };
  const list = (...ms) => { rules.of(ms); rules.run("learnOwners()"); return [rules.run("sittings(all).map(ms => ms.map(m => m.start - 1e9))"), rules.run("all.map(m => owner(m))")]; };
  const [groups, names] = list(at(1e9, "Me", BM, "Old"), at(1e9 + 200, "Friend", DISC), at(1e9 + 400, "Me", BM, "New"), at(1e9 + 600, "Me", 254, "New"), at(1e9 + 9000, "Me", BM, "New"));
  check("list: a sitting for each character and spec, the latest first", JSON.stringify(groups) === "[[9000],[600],[400,0],[200]]", groups);
  check("list: a renamed character is one character", names.join() === "New,New,New,Friend,New", names);
  check("list: two of the same name go by their realm", list(at(1e9, "Me", BM, "Same", "Here"), at(1e9 + 200, "Friend", DISC, "Same", "There"))[1].join(";") === "Same, There;Same, Here");
}
{
  /* A battleground is judged by no rule, and arenas say the same whether there are battlegrounds beside them or not. Here it lies in the same evening, with the same people. */
  const past = Array.from({length: 6}, () => match({events: [def(30, 38, 0, "Aspect of the Turtle"), trinket(20, 2)], 0: {casts: [[30, "Aspect of the Turtle"]]}})), last = match({events: [def(10, 12, 0, "Exhilaration"), death(100, 0)], 0: {casts: [[10, "Exhilaration"]]}, duration: 101});
  const battle = (events, pressed = [], more = {}) => ({...match({events, duration: 900}), id: "battle", battle: true, start: last.start + 1200, kind: "Blitz", map: "Eye of the Storm", windows: undefined,
    players: [{guid: "Me", side: "ally", spec: BM, name: "Me", realm: "", change: 12, pressed: pressed.map(([t, name]) => [t, ID[name]])}, {guid: "Foe", side: "enemy", spec: 0, class: "MAGE", name: "", realm: ""}], ...more});
  const bg = battle([trinket(20, 0), def(50, 58, 0, "Survival of the Fittest"), death(300, 0)], [[50, "Survival of the Fittest"], [60, "Psychic Scream"]]), says = list => { const rules = load({facts: known}), all = rules.of(structuredClone(list)); return JSON.stringify([all.map(m => [m.id, m.change, rules.run("session")(m.start), verdicts(rules, m)]), rules.run("[[...trinketUsers], [...habits.keys()], [...regulars.keys()]]")]); };
  check("battleground: arenas stay as they are beside one", says([...past, last]) === says([...past, last, bg]));
  const seen = (b, arenas = [...past, last]) => { const rules = load({facts: known}); rules.of(structuredClone(arenas)); const [m] = rules.run("list => battles = prepareBattles(list)")(structuredClone([...arenas, b])); return {rules, m, still: t => rules.run("stillYours")(m, t).map(x => x[0])}; };
  const {rules, m, still} = seen(bg);
  check("battleground: it is listed on its own", rules.run("battles").length === 1 && rules.run("all").length === 7 && m.change === 12 && m.us.length === 1 && m.enemies.length === 1 && m.players[1].name === "Unknown", m);
  check("battleground: found by map, not by a spec nobody knows", /eye of the storm/.test(m.haystack) && !/spec 0/.test(m.haystack), m.haystack);
  check("battleground: evenings of their own", rules.run("sessionOf")(m) === m.start && rules.run("session")(m.start) === undefined);
  const evening = specs => { const r = load({facts: known}); r.of([structuredClone(last)]); r.run("list => battles = prepareBattles(list)")(specs.map((id, i) => { const b = structuredClone(bg); b.id = `b${i}`; b.start += i * 1000; b.players[0].spec = id; delete b.players[0].change; return b; })); return [r.run("sittings(battles).map(ms => ms.map(m => m.id).join())").join(";"), r.run("mixed(battles)"), r.run("sittings(battles).map(ms => specOf(ms[0]))").join()]; };
  check("battleground: your spec not known yet, it stays with the others of that evening", evening([BM, 0, BM]).join(" ") === `b2,b1,b0 false ${BM}`, evening([BM, 0, BM]));
  check("battleground: your spec never known, one list all the same", evening([0, 0]).join(" ") === "b1,b0 false 0", evening([0, 0]));
  check("battleground: two specs stay apart", evening([BM, DISC]).join(" ") === `b1;b0 true ${DISC},${BM}`, evening([BM, DISC]));
  check("battleground: right after its use neither trinket nor defensive is ready", !still(70).includes("Trinket") && !still(70).includes("Survival of the Fittest"), still(70));
  check("battleground: later both are, and so is what the arenas know you by", JSON.stringify(still(300)) === JSON.stringify(["Trinket", "Aspect of the Turtle", "Survival of the Fittest"]), still(300));
  check("battleground: other spells don't count as a way out", !still(300).includes("Psychic Scream"), still(300));
  check("battleground: a trinket nobody ever saw is not promised", !seen(battle([death(300, 0)]), []).still(300).length, seen(battle([death(300, 0)]), []).still(300));
}
console.log(failed ? `${failed} of ${checked} checks failed` : `${checked} checks passed`);
process.exit(failed ? 1 : 0);
