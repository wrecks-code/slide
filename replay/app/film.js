/* The evening as a film of a minute and a half: what weighed most in a session, cut out of its videos, with one line each, and a good play at the end.
   Nothing is written to the disk, the videos are only played from one place to the next. Loaded after rules.js. */
const FILM = 90, BEFORE = 5, AFTER = 3;

/* A death says more than the slips before it, and a mistake in a lost round more than in a won one. */
function scenesOf(ms) {
  const parts = ms.filter(m => !m.battle && m.video).flatMap(partsOf).filter(m => counts(m) && m.mine.side), scene = (m, x, more) => ({m, id: x.id, from: Math.max(0, x.t - BEFORE), to: Math.min(m.duration, x.t + AFTER), ...more});
  const bad = parts.flatMap(m => { const d = m.events.find(e => e.type === "death" && e.on === m.mine.index);
    return verdict(m, m.mine).bad.filter(x => !LIGHT.has(x.key)).map(x => { const dead = d && d.t - x.t >= 0 && d.t - x.t < 12; return scene(m, x, {key: x.key, text: plain(x.short(x), m), to: Math.min(m.duration, dead ? d.t + 1.5 : x.t + AFTER), dead, weight: weigh(x.key) * (dead ? 3 : 1) * (m.result === "Loss" ? 1.5 : 1)}); }); });
  const good = parts.flatMap(m => praised(m, m.mine).filter(x => x.id).map(x => scene(m, x, {good: true, text: plain(x.text, m), weight: (x.kind ? 1 : 2) * (m.result === "Win" ? 1.5 : 1)})));
  return {bad, good};
}
/* The heaviest first, no kind and no round more than twice, none out of the same seconds, until the time is up. Then in the order they happened. */
function filmOf(ms) {
  const {bad, good} = scenesOf(ms), taken = [], long = x => x.to - x.from, near = (a, b) => a.m.id === b.m.id && a.from < b.to && b.from < a.to;
  const best = good.sort((a, b) => b.weight - a.weight || b.m.start - a.m.start)[0]; let left = FILM - (best ? long(best) : 0);
  for (const x of bad.sort((a, b) => b.weight - a.weight || b.m.start - a.m.start)) if (long(x) <= left && taken.filter(y => y.key === x.key).length < 2 && taken.filter(y => y.m === x.m).length < 2 && !taken.some(y => near(x, y))) { taken.push(x); left -= long(x); }
  taken.sort((a, b) => a.m.start - b.m.start || a.from - b.from);
  return taken.length < 3 ? [] : best && !taken.some(y => near(best, y)) ? [...taken, best] : taken;
}

const cinema = {};
function showFilm(ms) {
  const box = $("#film"), list = filmOf(ms), whole = x => x.m.whole || x.m, zero = x => whole(x).gatesAt + (x.m.from || 0); let at = -1;
  /* Two players: while one plays, the other already has the next scene ready, so the cuts are clean. */
  box.innerHTML = `<video playsinline></video><video playsinline></video><div class="bars">${list.map(() => "<i><b></b></i>").join("")}</div><button type="button" class="icon" data-film="close" aria-label="Close" data-tip="Close (Esc)">${svg(ICONS.close, 24)}</button><div class="line" aria-live="polite"></div>`;
  const players = [...box.querySelectorAll("video")], bars = [...box.querySelectorAll(".bars b")], line = $(".line", box);
  for (const v of players) { v.volume = localStorage.volume ?? 0.6; v.muted = mix.Game < 1 || mix.Discord < 1; }
  const load = (v, i) => { const x = list[i]; if (!x || v.dataset.at === String(i)) return; v.dataset.at = i; v.src = `/video/${encodeURIComponent(whole(x).video)}`; v.currentTime = zero(x) + x.from; };
  const now = () => players[at % 2 & 1];
  function go(i) {
    if (i < 0) i = 0; if (i >= list.length) return over(); const x = list[at = i], v = now(), other = players.find(o => o !== v); other.pause(); other.classList.remove("on");
    load(v, i); v.currentTime = zero(x) + x.from; v.classList.add("on"); v.play().catch(() => {}); load(other, i + 1);
    bars.forEach((b, j) => { b.style.width = j < i ? "100%" : "0"; });
    line.innerHTML = `<h2>${svg(x.good ? ICONS.star : ICONS.alert, 24)}${pic(x.id)}<span>${esc(x.text)}</span></h2><p class="soft">${x.m.n ? `Round ${x.m.n}, ` : ""}${esc(whole(x).map)}, ${(x.m.result || "left").toLowerCase()}</p>`;
  }
  function over() { players.forEach(v => v.pause()); bars.forEach(b => { b.style.width = "100%"; }); at = list.length;
    const kinds = tally(list.filter(x => !x.good), x => x.key).slice(0, 1).map(([key]) => LESSONS.find(l => l.key === key).name)[0];
    line.innerHTML = `<h2><span>${esc(kinds)}</span></h2><p class="soft">What came up most in this film</p><div class="foot"><button type="button" class="pill main" data-film="again">Again</button><button type="button" class="pill" data-film="close">Done</button></div>`; box.classList.add("over"); }
  const act = what => {
    if (what === "close" || what === "open") { cinema.now = null; players.forEach(v => { v.pause(); v.removeAttribute("src"); }); box.innerHTML = ""; box.classList.remove("over"); box.hidePopover(); }
    if (what === "open" && list[at]) openMatch(whole(list[at]).id, list[at].from + (list[at].m.from || 0));
    if (what === "again") { box.classList.remove("over"); go(0); }
    if (what === "pause" && list[at]) now().paused ? now().play().catch(() => {}) : now().pause();
  };
  const watch = () => { if (cinema.now !== act) return; const x = list[at], v = x && now();
    if (x && !v.seeking) { const t = v.currentTime - zero(x); bars[at].style.width = `${Math.max(0, Math.min(1, (t - x.from) / (x.to - x.from))) * 100}%`; if (t >= x.to || v.ended) go(at + 1); }
    requestAnimationFrame(watch); };
  players.forEach(v => { v.onerror = () => { if (v.getAttribute("src") && v === now() && list[at]) go(at + 1); }; });
  cinema.now = act;
  box.onclick = e => { const b = e.target.closest("[data-film]"); if (b) { e.stopPropagation(); return act(b.dataset.film); } if (e.target.matches("video")) act("pause"); };
  box.onkeydown = e => { if (e.ctrlKey || e.altKey || e.metaKey) return; e.stopPropagation();
    if (e.key === "Escape") return act("close");
    if (e.target.closest("button")) return;
    if (e.key === "ArrowRight") go(at + 1); if (e.key === "ArrowLeft") { box.classList.remove("over"); go(at - 1); } if (e.key === " ") { e.preventDefault(); act("pause"); } if (e.key === "Enter") act(at < list.length ? "open" : "again"); };
  if (!box.matches(":popover-open")) box.showPopover();
  box.focus(); go(0); watch();
}
