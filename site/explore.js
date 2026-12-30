// The clip runs while it is in sight. Once the mouse rests on it, a still takes its place whose parts can be pointed at. Scrolling past never does that.
const screen = document.querySelector(".screen");
const explore = document.querySelector(".explore");
const video = document.querySelector(".screen__video");
const moving = root.classList.contains("moving");
let seen = false, looking = false, still = false, dwell;
// The still stands there until the whole clip has arrived: played while it loads, it stops again and again on a slow line. What this browser can't play is passed over.
let clip;
const load = () => clip ??= [...video.querySelectorAll("source")].filter((one) => matchMedia(one.media || "all").matches && video.canPlayType(one.type)).reduce((before, one) => before.catch(async () => {
  const file = await fetch(one.src);
  if (!file.ok) throw file.status;
  video.src = URL.createObjectURL(await file.blob());
  await new Promise((good, bad) => { video.oncanplay = good; video.onerror = bad; });
}), Promise.reject());
const look = (on) => {
  clearTimeout(dwell);
  looking = on || still || !moving;
  explore.classList.toggle("on", looking);
  const wide = innerWidth >= 1100;
  video.classList.toggle("over", looking && wide);
  if (!looking) open(null);
  const runs = () => moving && seen && !(looking && innerWidth >= 1100);
  if (runs()) load().then(() => { if (runs()) return video.play(); }).catch(() => {});
  else video.pause();
};
new IntersectionObserver(([entry]) => { seen = entry.isIntersecting; look(looking); }, { threshold: 0.15 }).observe(video);
const resting = (event) => event.pointerType === "mouse" && (event.movementX || event.movementY) && performance.now() - scrolled > 300;
screen.addEventListener("pointermove", (event) => {
  if (looking || !resting(event)) return;
  clearTimeout(dwell);
  dwell = setTimeout(look, 120, true);
});
screen.addEventListener("pointerleave", () => { clearTimeout(dwell); dwell = setTimeout(look, 400, false); });
screen.addEventListener("pointerenter", () => clearTimeout(dwell));
screen.addEventListener("click", (event) => {
  const early = !looking; // a quick click still hits the clip
  look(true);
  if (early) document.elementFromPoint(event.clientX, event.clientY)?.closest(".scene__tab")?.click();
});
screen.addEventListener("focusin", () => look(true));
screen.addEventListener("focusout", (event) => { if (!screen.contains(event.relatedTarget)) look(false); });

// Looking around: a part opens after a moment and stays while the mouse is on it, on what grew out of it or on its text.
const parts = all(".part");
const first = document.querySelector(".scene").id;
let shown = null, next = null, pinned = false, timer;
function open(part, pin = false) {
  clearTimeout(timer);
  next = null;
  pinned = pin;
  if (part === shown) return;
  shown?.classList.remove("part--on");
  part?.classList.add("part--on");
  shown = part;
}
const later = (part, wait) => {
  clearTimeout(timer);
  timer = setTimeout(open, wait, part);
};
parts.forEach((part) => {
  part.addEventListener("pointermove", (event) => {
    if (part === shown || pinned || part === next || !resting(event)) return;
    next = part;
    later(part, shown ? 220 : 90);
  });
  part.addEventListener("pointerover", (event) => {
    if (event.pointerType !== "mouse" || pinned) return;
    if (part === shown) clearTimeout(timer);
  });
  part.addEventListener("pointerout", (event) => {
    if (part === next && !part.contains(event.relatedTarget)) next = null;
    if (event.pointerType === "mouse" && !pinned && !part.contains(event.relatedTarget)) later(null, 350);
  });
  part.addEventListener("focusin", (event) => { if (event.target.matches(":focus-visible")) open(part, true); });
});
document.addEventListener("click", (event) => {
  const scene = event.target.closest("[data-scene]");
  if (scene) {
    all(".scenes [data-scene]").forEach((one) => one.setAttribute("aria-pressed", one.dataset.scene === scene.dataset.scene));
    all(".scene").forEach((one) => { one.hidden = one.id !== scene.dataset.scene; });
    still = scene.dataset.scene !== first; // only the first one has a clip
    look(false);
  }
  const part = event.target.closest(".part");
  if (part) open(part, true);
  else if (shown) open(null);
});
document.addEventListener("keydown", (event) => {
  if (event.key === "Escape") open(null);
  const near = parts.filter((part) => !part.closest("[hidden]"));
  const at = near.findIndex((part) => part.contains(document.activeElement));
  const step = { ArrowRight: 1, ArrowLeft: -1 }[event.key];
  if (at < 0 || !step) return;
  event.preventDefault();
  near[(at + step + near.length) % near.length].querySelector("button").focus();
});

let scrolled = 0;
addEventListener("scroll", () => {
  scrolled = performance.now();
  if (shown && !pinned) open(null);
}, { passive: true });
