const CACHE = "limpeza-industrial-v1";
const ASSETS = [
  "./",
  "./index.html",
  "./programacao.html",
  "./execucao.html",
  "./config.js",
  "./brand.css",
  "./logo-verzani-sandrini.svg",
  "./manifest.json"
];

self.addEventListener("install", event => {
  event.waitUntil(caches.open(CACHE).then(cache => cache.addAll(ASSETS)));
});

self.addEventListener("activate", event => {
  event.waitUntil(
    caches.keys().then(keys =>
      Promise.all(keys.filter(key => key !== CACHE).map(key => caches.delete(key)))
    )
  );
});

self.addEventListener("fetch", event => {
  if (event.request.method !== "GET") return;
  event.respondWith(fetch(event.request).catch(() => caches.match(event.request)));
});
