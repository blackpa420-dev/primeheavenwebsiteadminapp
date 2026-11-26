/* ============================================================================
   Prime Heaven Admin — Service Worker (PWA)
   ----------------------------------------------------------------------------
   HOSTING NOTE: this file sits at the REPO ROOT next to index.html
   (same folder). A service worker can only control pages in its own
   folder or below, so the root copy is the one that controls the app.
   Bump CACHE_VERSION whenever the site files change, so the app opens
   the new version instead of a stale cached copy.
   ----------------------------------------------------------------------------
   IMPORTANT — Supabase is NEVER cached: every request to the Supabase
   project (cross-origin) is left to the network untouched, so products,
   orders and customers are always fresh. Only the app shell and icons
   (same-origin files) are cached.
   ============================================================================ */
var CACHE_VERSION = 'ph-admin-v1';
var STATIC_CACHE = CACHE_VERSION + '-static';
var RUNTIME_CACHE = CACHE_VERSION + '-runtime';

var BASE = './';
var CORE = [
  BASE,
  BASE + 'index.html',
  BASE + 'manifest.webmanifest',
  BASE + 'icon-192.png',
  BASE + 'icon-512.png',
  BASE + 'icon-maskable-512.png'
];

self.addEventListener('install', function (event) {
  event.waitUntil(
    caches.open(STATIC_CACHE).then(function (cache) {
      /* add files one by one so a single missing asset never blocks install. */
      return Promise.all(CORE.map(function (url) {
        return cache.add(url).catch(function () { /* optional asset */ });
      }));
    }).then(function () { return self.skipWaiting(); })
  );
});

self.addEventListener('activate', function (event) {
  event.waitUntil(
    caches.keys().then(function (keys) {
      return Promise.all(keys.map(function (key) {
        if (key !== STATIC_CACHE && key !== RUNTIME_CACHE) return caches.delete(key);
      }));
    }).then(function () { return self.clients.claim(); })
  );
});

self.addEventListener('fetch', function (event) {
  var req = event.request;
  if (req.method !== 'GET') return;
  var url = new URL(req.url);

  /* Supabase API calls (cross-origin): NEVER intercept, NEVER cache.
     The admin must always read live data from the database. */
  if (url.origin !== self.location.origin) return;

  /* Page navigations: network first, fall back to the cached shell so the
     app still opens offline. */
  if (req.mode === 'navigate') {
    event.respondWith(
      fetch(req).then(function (res) {
        var copy = res.clone();
        caches.open(STATIC_CACHE).then(function (cache) { cache.put(BASE + 'index.html', copy); });
        return res;
      }).catch(function () {
        return caches.match(BASE + 'index.html', { ignoreSearch: true })
          .then(function (hit) { return hit || caches.match(BASE, { ignoreSearch: true }); });
      })
    );
    return;
  }

  /* Images and fonts: stale-while-revalidate. */
  var isMedia = req.destination === 'image' || req.destination === 'font'
    || /\.(webp|png|jpe?g|gif|svg|woff2?)$/i.test(url.pathname);
  if (isMedia) {
    event.respondWith(
      caches.match(req, { ignoreSearch: true }).then(function (hit) {
        var network = fetch(req).then(function (res) {
          if (res && res.status === 200) {
            var copy = res.clone();
            caches.open(RUNTIME_CACHE).then(function (cache) { cache.put(req, copy); });
          }
          return res;
        }).catch(function () { return hit; });
        return hit || network;
      })
    );
    return;
  }

  /* Everything else same-origin (manifest, icons, the worker itself):
     cache first, then network, keeping a runtime copy for next time. */
  event.respondWith(
    caches.match(req, { ignoreSearch: true }).then(function (hit) {
      if (hit) return hit;
      return fetch(req).then(function (res) {
        if (res && res.status === 200) {
          var copy = res.clone();
          caches.open(RUNTIME_CACHE).then(function (cache) { cache.put(req, copy); });
        }
        return res;
      });
    })
  );
});
