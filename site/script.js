const root = document.documentElement;
root.classList.add("script");
const all = (selector) => [...document.querySelectorAll(selector)];

// Every stroke is painted once, when it is seen for the first time.
const brush = new IntersectionObserver((seen) => seen.forEach(({ isIntersecting, target }) => {
  if (!isIntersecting) return;
  target.classList.add("pulled");
  brush.unobserve(target);
}), { rootMargin: "0px 0px -15% 0px" });
all(".stroke").forEach((stroke) => brush.observe(stroke));

// Where you are, under the entry in the bar.
const near = all("[data-near]").flatMap((link) => link.dataset.near.split(" ").map((id) => [link, document.getElementById(id)]));
const here = () => {
  const middle = innerHeight * 0.45;
  const now = near.filter(([, part]) => { const { top, bottom } = part.getBoundingClientRect(); return top < middle && bottom > middle; });
  const link = (now.find(([, part]) => part.matches(":target")) ?? now[0])?.[0];
  near.forEach(([one]) => link === one ? one.setAttribute("aria-current", "true") : one.removeAttribute("aria-current"));
};
let waiting = false, scrolled = 0;
addEventListener("scroll", () => {
  scrolled = performance.now();
  if (shown && !pinned) open(null);
  if (!waiting) requestAnimationFrame(() => { waiting = false; here(); });
  waiting = true;
}, { passive: true });
addEventListener("hashchange", here);

// The clip runs while it is in sight. Once the mouse rests on it, a still takes its place whose parts can be pointed at. Scrolling past never does that.
const screen = document.querySelector(".screen");
const explore = document.querySelector(".explore");
const video = document.querySelector(".screen__video");
const moving = root.classList.contains("moving");
let seen = false, looking = false, still = false, dwell;
const look = (on) => {
  clearTimeout(dwell);
  looking = on || still || !moving;
  explore.classList.toggle("on", looking);
  const wide = innerWidth >= 900;
  video.classList.toggle("over", looking && wide);
  if (!looking) open(null);
  if (moving && seen && !(looking && wide)) video.play().catch(() => {});
  else video.pause();
};
new IntersectionObserver(([entry]) => { seen = entry.isIntersecting; look(looking); }, { threshold: 0.15 }).observe(screen);
const resting = (event) => event.pointerType === "mouse" && (event.movementX || event.movementY) && performance.now() - scrolled > 300;
screen.addEventListener("pointermove", (event) => {
  if (looking || !resting(event)) return;
  clearTimeout(dwell);
  dwell = setTimeout(look, 120, true);
});
screen.addEventListener("pointerleave", () => { clearTimeout(dwell); dwell = setTimeout(look, 400, false); });
screen.addEventListener("pointerenter", () => clearTimeout(dwell));
screen.addEventListener("click", () => look(true));
screen.addEventListener("focusin", () => look(true));
screen.addEventListener("focusout", (event) => { if (!screen.contains(event.relatedTarget)) look(false); });

// Looking around: a part opens after a moment and stays while the mouse is on it, on what grew out of it or on its text.
const parts = all(".part");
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
    all("[data-scene]").forEach((one) => one.setAttribute("aria-pressed", one === scene));
    all(".scene").forEach((one) => { one.hidden = one.id !== scene.dataset.scene; });
    still = scene.dataset.scene !== "scene-arena"; // only the arena has a clip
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

// The action bars in three layouts. Places are pixels of the picture, 56.5 from button to button.
const buttons = all(".desk__screen i");
const home = buttons.map((button) => [button.style.getPropertyValue("--x"), button.style.getPropertyValue("--y")]);
const inBlock = buttons.map((button, index) => index - buttons.findIndex((one) => one.dataset.block === button.dataset.block));
const row = (across, first) => (cell) => [690 - across * 28.25 + cell % across * 56.5, first + Math.floor(cell / across) * 56.5];
const column = (left, across, first) => (cell) => [left + cell % across * 56.5, first + Math.floor(cell / across) * 56.5];
const LAYOUTS = [
  null,
  [row(8, 506), row(12, 619), row(12, 675.5)],
  [row(8, 619), column(36, 3, 506), column(1177, 3, 506)],
];
const layouts = all("[data-layout]");
const arrange = (number) => {
  layouts.forEach((one, index) => one.setAttribute("aria-pressed", index === number));
  buttons.forEach((button, index) => {
    const [x, y] = LAYOUTS[number]?.[button.dataset.block](inBlock[index]) ?? home[index];
    button.style.setProperty("--x", x);
    button.style.setProperty("--y", y);
  });
};
let turn = 0, turning;
layouts.forEach((one, index) => one.addEventListener("click", () => {
  watch.disconnect();
  clearInterval(turning);
  arrange(index);
}));
const watch = new IntersectionObserver(([entry]) => {
  clearInterval(turning);
  if (entry.isIntersecting) turning = setInterval(() => {
    arrange(turn = (turn + 1) % LAYOUTS.length);
    if (turn === 0) { // shown once, then it rests
      clearInterval(turning);
      watch.disconnect();
    }
  }, 2600);
}, { threshold: 0.6 });
if (root.classList.contains("moving")) watch.observe(document.querySelector(".desk__screen"));

// Procs: what is switched on shows below the character, three at most, as in the game.
const lit = document.querySelector(".spells__lit");
const spells = all("[data-proc]");
spells.forEach((spell) => spell.addEventListener("click", () => {
  const on = spell.getAttribute("aria-pressed") !== "true";
  const before = spells.filter((one) => one.getAttribute("aria-pressed") === "true");
  if (on && before.length === 3) before.find((one) => one !== spell).setAttribute("aria-pressed", false);
  spell.setAttribute("aria-pressed", on);
  lit.replaceChildren(...spells.filter((one) => one.getAttribute("aria-pressed") === "true").map((one) => {
    const icon = one.querySelector("img").cloneNode();
    icon.alt = one.textContent.trim();
    return icon;
  }));
}));

// The alerts: every line is a switch.
all('[role="switch"]').forEach((one) => one.addEventListener("click", () => one.setAttribute("aria-checked", one.getAttribute("aria-checked") !== "true")));
here();
