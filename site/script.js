const root = document.documentElement;
root.classList.add("script");
const all = (selector) => [...document.querySelectorAll(selector)];

// Light or dark: as the system has it, until the button is pressed. Pressed back to what the system has, it follows the system again.
const theme = document.querySelector(".bar__theme");
const night = matchMedia("(prefers-color-scheme: dark)");
const dark = () => (root.dataset.theme || (night.matches ? "dark" : "light")) === "dark";
const say = () => { theme.title = dark() ? "Light page" : "Dark page"; theme.setAttribute("aria-label", theme.title); };
theme.addEventListener("click", () => {
  const next = dark() ? "light" : "dark";
  root.dataset.theme = next === (night.matches ? "dark" : "light") ? "" : next;
  try { localStorage.theme = root.dataset.theme; } catch {}
  say();
});
night.addEventListener("change", say);
say();

// The still stands there until the whole clip has arrived: played while it loads, it stops again and again on a slow line. What this browser can't play is passed over.
const moving = root.classList.contains("moving");
const load = (video) => video.ready ??= [...video.querySelectorAll("source")].filter((one) => matchMedia(one.media || "all").matches && video.canPlayType(one.type)).reduce((before, one) => before.catch(async () => {
  const file = await fetch(one.src);
  if (!file.ok) throw file.status;
  video.src = URL.createObjectURL(await file.blob());
  await new Promise((good, bad) => { video.oncanplay = good; video.onerror = bad; });
}), Promise.reject());

// A clip with nothing to point at runs while it is in sight.
if (moving) all(".clip video").forEach((video) => new IntersectionObserver(([entry]) => {
  video.seen = entry.isIntersecting;
  if (!video.seen) return video.pause();
  load(video).then(() => { if (video.seen) return video.play(); }).then(() => video.classList.add("runs")).catch(() => {});
}, { threshold: 0.15 }).observe(video));
