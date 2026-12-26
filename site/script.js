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

// The screen grows from a preview to the full window while it scrolls to the top. There the clip stops and its parts can be pointed at.
const explore = document.querySelector(".explore");
const video = document.querySelector(".screen__video");
if (root.classList.contains("moving")) {
  const show = document.querySelector(".show");
  const stage = document.querySelector(".show__stage");
  const screen = document.querySelector(".screen");
  const wide = matchMedia("(min-width: 900px)");
  let waiting = false;
  const draw = () => {
    waiting = false;
    if (!wide.matches) {
      screen.style.transform = "";
      explore.classList.remove("on");
      video.classList.remove("over");
      video.play().catch(() => {});
      return;
    }
    const top = show.getBoundingClientRect().top;
    const grown = 1 - Math.min(1, Math.max(0, top / Math.min(show.offsetTop, innerHeight)));
    const above = (stage.clientHeight - screen.offsetHeight) / 2;
    screen.style.transform = `translateY(${-above * (1 - grown)}px) scale(${0.84 + 0.16 * grown})`;
    const full = grown > 0.93;
    if (full === explore.classList.contains("on")) return;
    explore.classList.toggle("on", full);
    video.classList.toggle("over", full);
    if (full) video.pause();
    else {
      open(null);
      video.play().catch(() => {});
    }
  };
  const later = () => {
    if (!waiting) requestAnimationFrame(draw);
    waiting = true;
  };
  addEventListener("scroll", later, { passive: true });
  addEventListener("resize", later);
  video.play().catch(() => {});
  later();
} else explore.classList.add("on");

// Looking around: a part opens after a moment and stays while the mouse is on it, on what grew out of it or on its text.
const parts = all(".part");
let shown = null, pinned = false, timer;
function open(part, pin = false) {
  clearTimeout(timer);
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
  part.addEventListener("pointerover", (event) => {
    if (event.pointerType !== "mouse" || pinned) return;
    if (part === shown) clearTimeout(timer);
    else later(part, shown ? 220 : 90);
  });
  part.addEventListener("pointerout", (event) => {
    if (event.pointerType === "mouse" && !pinned && !part.contains(event.relatedTarget)) later(null, 350);
  });
  part.addEventListener("focusin", (event) => { if (event.target.matches(":focus-visible")) open(part, true); });
});
document.addEventListener("click", (event) => {
  const scene = event.target.closest("[data-scene]");
  if (scene) {
    all("[data-scene]").forEach((one) => one.setAttribute("aria-pressed", one === scene));
    all(".scene").forEach((one) => { one.hidden = one.id !== scene.dataset.scene; });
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

// The signs without colours.
const colours = document.querySelector("[data-colours]");
colours.addEventListener("click", () => colours.setAttribute("aria-pressed", colours.getAttribute("aria-pressed") !== "true"));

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
