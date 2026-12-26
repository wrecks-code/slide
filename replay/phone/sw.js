// Runs on the phone while the app is closed: turns a message from the PC into a notification and keeps the last one for the page.
// Other pages share this address, so only caches with our name are touched.
const SHELL = "slide-companion-1", NEWS = "slide-companion-news";
const FILES = ["./", "manifest.webmanifest", "icon-192.png", "sign.png", "name.svg", "stroke.svg", "manrope.woff2", "pairing.js"];

self.addEventListener("install", e => {
  self.skipWaiting();
  e.waitUntil(caches.open(SHELL).then(cache => cache.addAll(FILES)));
});

self.addEventListener("activate", e => e.waitUntil((async () => {
  for (const name of await caches.keys()) if (name.startsWith("slide-companion-") && name !== SHELL && name !== NEWS) await caches.delete(name);
  await clients.claim();
})()));

// The page opens from the cache at once, since a queue pop doesn't wait, and is brought up to date behind it.
self.addEventListener("fetch", e => {
  if (e.request.method !== "GET" || !e.request.url.startsWith(registration.scope)) return;
  const fresh = fetch(e.request).then(async answer => {
    if (answer.ok) await (await caches.open(SHELL)).put(e.request, answer.clone());
    return answer;
  });
  e.respondWith(caches.open(SHELL).then(cache => cache.match(e.request, {ignoreSearch: true})).then(kept => kept || fresh));
  e.waitUntil(fresh.catch(() => {}));
});

function words(news) {
  if (news.kind === "paired") return ["Paired", "This is how a queue pop arrives"];
  if (news.kind === "test") return ["Test", `Arrived in ${Math.max((Date.now() - news.at) / 1000, 0.1).toFixed(1)} seconds`];
  if (news.kind === "removed") return ["Removed", "Slide Replay on your PC no longer rings this phone"];
  if (news.kind !== "pop") return ["Slide Replay", "Your PC says something this app doesn't know yet. Open it once"];
  const left = Math.round((news.until - Date.now()) / 1000);
  return [`${news.queue} popped`, left > 0 ? `${left} seconds to accept` : "Accept it in WoW"];
}

self.addEventListener("push", e => e.waitUntil((async () => {
  const news = {...e.data.json(), got: Date.now()}, [title, body] = words(news);
  await registration.showNotification(title, {
    body, icon: "icon-192.png", badge: "sign.png", tag: "queue", renotify: true, requireInteraction: true,
    vibrate: [400, 150, 400, 150, 800], timestamp: news.at,
  });
  await (await caches.open(NEWS)).put("news", new Response(JSON.stringify(news)));
  for (const page of await clients.matchAll({type: "window", includeUncontrolled: true})) page.postMessage(news);
})()));

self.addEventListener("notificationclick", e => {
  e.notification.close();
  e.waitUntil(clients.matchAll({type: "window", includeUncontrolled: true}).then(pages => {
    const own = pages.find(page => page.url.startsWith(registration.scope));
    return own ? own.focus() : clients.openWindow("./");
  }));
});
