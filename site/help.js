// One answer at a time. Each question has an address of its own, such as ui/help/#macro, to send to somebody.
const asks = all(".ask");
const open = (ask) => asks.forEach((one) => {
  one.setAttribute("aria-expanded", one === ask);
  document.getElementById(one.getAttribute("aria-controls")).hidden = one !== ask;
});
const asked = () => { const ask = asks.find((one) => `#${one.id}` === location.hash); if (ask) { open(ask); ask.scrollIntoView({ block: "nearest" }); } };
asks.forEach((ask) => ask.addEventListener("click", () => {
  open(ask);
  history.replaceState(null, "", `#${ask.id}`);
}));
addEventListener("hashchange", asked);
asked();
