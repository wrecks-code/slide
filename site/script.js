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
