/* Practise: against dying with something still up. Your own videos stop where you were low and free to act, and you say whether to press a defensive or hold it.
   Half of the moments ended in your death with one ready, in the other half you pressed nothing and lived. Whether it helps is counted in real matches, before and since the first go.
   Loaded after rules.js. */
const HALF = 5, LEAD = 8;

/* The defensives a player presses on themselves, the four most used. The order stays, so the keys do too. Blessing of Sacrifice shows up on its caster but only ever helps somebody else. */
function trusted(games) {
  const presses = new Map();
  for (const {m, p} of games) for (const e of m.events) if (e.type === "def" && e.by === p.index && (e.on ?? e.by) === p.index && e.name !== "Blessing of Sacrifice" && isWall(e.id, e.name, 45)) presses.set(e.name, (presses.get(e.name) || 0) + 1);
  return [...presses].sort((a, b) => b[1] - a[1] || a[0].localeCompare(b[0])).slice(0, 4).map(([name]) => name);
}
/* Each defensive at a time: whether it could be pressed, and how long until it is back. Forbearance and its like count once rules.js knows them. */
function atHand(m, p, names, t) {
  const had = new Map([...walls(m, p)].map(([id, name]) => [name, id]));
  return names.filter(name => had.has(name)).map(name => { const id = had.get(name), back = downs(usesOf(m, p, name).filter(x => x < t), comes(p, id)).findLast(([, b]) => b > t)?.[1];
    return {id, name, left: back ? Math.ceil(back - t) : 0, ready: isUp(m, p, id, name, t) && !(typeof forbidden === "function" && forbidden(m, p.index, name, t))}; });
}
/* One moment of a round at most, so that nobody has to learn a round by heart. */
function momentOf(m, p, names) {
  const own = m.events.filter(e => e.type === "def" && (e.on ?? e.by) === p.index), death = m.events.find(e => e.type === "death" && e.on === p.index);
  /* The health stored for a second is the one at its end, so what the video shows now is the one of the second before. */
  const low = (t, least) => level(p, t - 1) < 70 && level(p, t - 1) >= least, open = t => free(m, p, t - 0.5, t + 1.5) > 1.9 && !own.some(e => e.t < t + 1.5 && Math.max(e.end ?? e.t, e.t + 3) > t);
  const found = (t, end) => { const had = atHand(m, p, names, t); return had.some(d => d.ready) ? {m, p, t, end, died: !!death, had, late: death && own.find(e => e.by === p.index && e.t > t && e.t < end)} : null; };
  if (death) {
    for (let t = Math.max(LEAD, death.t - 8); t <= death.t - 2.5; t += 0.5) if (low(t, 15) && open(t)) { const x = found(t, death.t); if (x) return x; }
    return null;
  }
  /* Of the seconds you could have pressed and didn't, the one with the least health: the hardest to hold. */
  let best = null;
  for (let t = 15; t < m.duration - 15; t++) {
    if (!low(t, 40) || best && level(p, t - 1) >= level(p, best.t - 1) || !open(t) || own.some(e => e.t > t && e.t < t + 12)) continue;
    if (Array.from({length: 13}, (_, i) => level(p, t + i)).every(x => x >= 40)) best = found(t, t + LEAD) || best;
  }
  return best;
}
/* Every moment of the player who recorded, on the spec played last. None at all when there are too few for one go of ten. */
function lowMoments(ms) {
  const last = ms.find(m => !m.battle && partsOf(m).some(counts)); if (!last) return [];
  const games = ms.filter(m => m.me === last.me && !m.battle).flatMap(partsOf).filter(m => counts(m) && m.result && m.mine.spec === last.mine.spec).map(m => ({m, p: m.mine})), names = trusted(games);
  const all_ = names.length ? games.filter(({m}) => (m.whole || m).video).map(({m, p}) => momentOf(m, p, names)).filter(Boolean) : [], died = all_.filter(x => x.died), lived = all_.filter(x => !x.died);
  return died.length >= HALF && lived.length >= HALF ? [...died, ...lived] : [];
}
const momentKey = x => `${(x.m.whole || x.m).id} ${x.m.n || 0}`;
/* What comes next: new ones, then those you got wrong, then the rest, and as many deaths as not. In no order that gives the answer away. */
function nextTen(all_, seen = {}) {
  const rank = x => [undefined, 0, 1].indexOf(seen[momentKey(x)]), mixed = x => [...momentKey(x)].reduce((h, c) => (h * 31 + c.charCodeAt(0)) % 9973, 7);
  const pick = died => all_.filter(x => x.died === died).sort((a, b) => rank(a) - rank(b) || b.m.start - a.m.start).slice(0, HALF);
  return [...pick(true), ...pick(false)].sort((a, b) => mixed(a) - mixed(b));
}
/* `name` is the defensive pressed, or nothing when it was held. */
const isRight = (x, name) => x.died ? x.had.some(d => d.name === name && d.ready) : !name;

/* Your deaths, and those with something still up: the same count as under Mistakes, before and since a time. */
function readyDeaths(ms, guid, from = Infinity) {
  const lesson = LESSONS.find(l => l.key === "ready"), out = {before: {n: 0, deaths: 0}, since: {n: 0, deaths: 0}};
  for (const m of ms.flatMap(partsOf).filter(m => counts(m) && m.result)) {
    const p = m.us.find(p => p.guid === guid), side = m.start >= from ? out.since : out.before; if (!p) continue;
    side.deaths += lesson.find(m, p)[0]; side.n += verdict(m, p).bad.filter(x => x.key === "ready").length;
  }
  return out;
}
/* What may be said about the two: nothing with few deaths, and a gap only when chance makes one like it in fewer than 1 of 20 cases. */
function verdictOf({before: a, since: b}) {
  if (!b.deaths) return "Your next matches show whether it gets rarer";
  const few = "Too few deaths yet to tell"; if (b.deaths < 10 || a.deaths < 10) return few;
  const both = (a.n + b.n) / (a.deaths + b.deaths), gap = (a.n / a.deaths - b.n / b.deaths) / (Math.sqrt(both * (1 - both) * (1 / a.deaths + 1 / b.deaths)) || 1);
  return gap > 2 ? "It got rarer" : gap < -2 ? "It got more common" : few;
}
const shareOf = ({n, deaths}) => `${Math.round(n / deaths * 100)}%`;
/* Bars by session, with a line where the practice began. */
const sessionBars = (evenings, from) => { const most = Math.max(...evenings.map(e => e.share || 0)) || 1, first = evenings.findIndex(e => e.s >= from);
  return `<span class="trend">${evenings.map((e, i) => `<i ${i === first && i ? 'class="since"' : ""} data-tip="${esc(`${dayName(e.s)}: ${e.share === null ? "no deaths" : `${e.n} of ${e.chances} deaths`}`)}" style="--part:${(e.share || 0) / most}"></i>`).join("")}</span>`; };

const practising = {};
function practise(all_, ms, evenings, started) {
  const box = $("#practice"), seen = JSON.parse(localStorage.practised || "{}"), list = nextTen(all_, seen), right = [];
  let at = -1, x = null, stop = 0, end = 0, stage = "", from = +localStorage.practisedFrom || 0;
  box.innerHTML = `<video playsinline></video><span class="count"></span><button type="button" class="icon" data-practice="close" aria-label="Close" data-tip="Close (Esc)">${svg(ICONS.close, 24)}</button><div class="ask" aria-live="polite" hidden></div>`;
  const video = $("video", box), ask = $(".ask", box);
  video.volume = localStorage.volume ?? 0.6;
  video.muted = mix.Game < 1 || mix.Discord < 1;
  /* A tick is on what was right, a cross on your answer when it wasn't. */
  const mark = icon => `<i>${svg(icon, 24)}</i>`, verdict_ = (name, chosen) => isRight(x, name) ? mark(ICONS.check) : name === chosen ? mark(ICONS.close) : "";
  const tile = (key, icon, name, said = "", kind = "") => `<button type="button" class="tile ${kind}" data-practice="${key}" ${stage === "told" ? "disabled" : ""}><span class="face">${icon}${said}</span><span>${stage === "told" ? "" : `<kbd>${key}</kbd>`}${esc(name)}</span></button>`;
  const tiles = chosen => [...x.had, {name: "", ready: true}].map((d, i) => { const icon = d.id ? pic(d.id, d.name) : svg(ICONS.wait, 24), name = d.name || "Hold";
    return stage === "told" ? tile(i + 1, icon, name, (d.ready ? "" : `<b>${d.left || "–"}</b>`) + verdict_(d.name, chosen), `${d.ready ? "" : "down"} ${chosen === d.name ? "chosen" : ""}`) : tile(i + 1, icon, name); }).join("");
  const show = (head, body, foot = "") => { ask.innerHTML = `<h2>${head}</h2>${body}${foot ? `<div class="foot">${foot}</div>` : ""}`; ask.hidden = false; box.focus(); };
  const button = (what, text, main) => `<button type="button" class="pill ${main ? "main" : ""}" data-practice="${what}">${text}</button>`;
  function next() {
    x = list[++at]; stage = "play"; ask.hidden = true;
    if (!x) { stage = "over"; video.pause(); $(".count", box).textContent = "";
      if (!right.length) return show("These videos are missing", "", button("close", "Close", true));
      if (!from) localStorage.practisedFrom = from = Math.floor(Date.now() / 1000);
      return show(`${right.filter(Boolean).length} of ${right.length} right`, real(), button("again", "Again", true) + button("close", "Done")); }
    const whole = x.m.whole || x.m, zero = whole.gatesAt + (x.m.from || 0);
    stop = zero + x.t; end = zero + x.end + (x.died ? 1 : 0);
    $(".count", box).textContent = `${at + 1} of ${list.length}`;
    video.src = `/video/${encodeURIComponent(whole.video)}`; video.currentTime = Math.max(0, stop - LEAD); video.play().catch(() => {});
  }
  /* What the practice is for: the same deaths in real matches, before and since. */
  function real() {
    const {before, since} = readyDeaths(ms, all_[0].m.me, from), line = (label, r) => `<span>${label}</span><b>${r.deaths ? shareOf(r) : "–"}</b><span class="soft">${r.n} of ${r.deaths} deaths</span>`;
    return `<div class="real"><h3>Deaths with something up, by session</h3>${sessionBars(evenings, from)}<div>${line("Before practising", before)}${since.deaths ? line("Since", since) : ""}</div><p class="soft small">${verdictOf({before, since})}</p></div>`;
  }
  /* Why the answer was right or wrong, from what was ready and what became of it. */
  function why(name, good) {
    const ready = x.had.filter(d => d.ready).map(d => d.name);
    if (!x.died) return `${good ? "You were right" : "Wrong"}: you never fell below ${Math.min(...Array.from({length: 13}, (_, i) => level(x.p, x.t + i)))}%`;
    return good ? `You were right: ${name} was ready` : `Wrong: ${name ? `${name} was on cooldown` : ready.length > 1 ? `you had ${ready.length} ready` : `${ready[0]} was ready`}`;
  }
  function begin() {
    const {before, since} = readyDeaths(ms, all_[0].m.me), n = before.n + since.n, deaths = before.deaths + since.deaths, first = list[0], whole = first.m.whole || first.m; stage = "intro";
    video.src = `/video/${encodeURIComponent(whole.video)}`; video.currentTime = Math.max(0, whole.gatesAt + (first.m.from || 0) + first.t - LEAD);
    show("Press it before you die", `<p>In ${n} of your ${deaths} deaths a defensive or your trinket was still ready.</p><p class="soft">${list.length} moments from your videos. Press a defensive, or hold it?</p>`, button("start", "Start", true));
  }
  function answer(name) {
    stage = "told"; const good = isRight(x, name); right.push(good); seen[momentKey(x)] = +good;
    localStorage.practised = JSON.stringify(Object.fromEntries(Object.entries(seen).slice(-500)));
    const after = t => `${Math.max(1, Math.round(t - x.t))} s later`;
    show(!x.died ? "You held and lived" : x.late ? `You pressed ${after(x.late.t)} and died` : `You died ${after(x.end)}`, `<p>${esc(why(name, good))}</p><div class="tiles">${tiles(name)}</div>`, button("next", at + 1 < list.length ? "Next" : "Finish", true) + button("open", "Open match"));
    video.play().catch(() => {});
  }
  /* The picture stops at the frame, not up to a quarter of a second later as `timeupdate` would. */
  const watch = () => {
    if (!box.isConnected || practising.now !== act) return;
    if (stage === "play" && video.currentTime >= stop && !video.seeking) { video.pause(); stage = "ask"; show("What now?", `<div class="tiles">${tiles()}</div>`); }
    if (stage === "told" && video.currentTime >= end) video.pause();
    requestAnimationFrame(watch);
  };
  video.onerror = () => { if (video.getAttribute("src") && stage === "play") { list.splice(at--, 1); next(); } };
  const act = what => {
    if (what === "close") { practising.now = null; video.pause(); video.removeAttribute("src"); box.innerHTML = ""; box.hidePopover(); return; }
    if (what === "open") { const {m, t} = x; act("close"); return openMatch((m.whole || m).id, t - 4 + (m.from || 0)); }
    if (what === "again") return practise(all_, ms, evenings, true);
    if (what === "start") return stage === "intro" ? next() : undefined;
    if (what === "next") return stage === "told" ? next() : undefined;
    if (stage === "ask" && +what >= 1 && +what <= x.had.length + 1) answer(x.had[what - 1]?.name || "");
  };
  practising.now = act;
  box.onclick = e => { const b = e.target.closest("[data-practice]"); if (b) { e.stopPropagation(); act(b.dataset.practice); } };
  box.onkeydown = e => {
    if (e.ctrlKey || e.altKey || e.metaKey) return;
    e.stopPropagation();
    if (e.key === "Escape") return act("close");
    if (/^[1-5]$/.test(e.key)) return act(e.key);
    if (e.key === "Enter" && !e.target.closest("button")) act(stage === "over" ? "again" : stage === "intro" ? "start" : "next");
  };
  if (!box.matches(":popover-open")) box.showPopover();
  box.focus(); started ? next() : begin(); watch();
}
