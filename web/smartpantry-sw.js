const CACHE_NAME = 'smartpantry-shell-v1';
const APP_SHELL = [
  new URL('./', self.registration.scope).href,
  new URL('manifest.json', self.registration.scope).href,
  new URL('flutter_bootstrap.js', self.registration.scope).href,
  new URL('flutter.js', self.registration.scope).href,
  new URL('main.dart.js', self.registration.scope).href,
  new URL('assets/AssetManifest.bin', self.registration.scope).href,
  new URL('assets/FontManifest.json', self.registration.scope).href,
  new URL(
    'assets/fonts/MaterialIcons-Regular.otf',
    self.registration.scope,
  ).href,
  new URL(
    'assets/packages/cupertino_icons/assets/CupertinoIcons.ttf',
    self.registration.scope,
  ).href,
  new URL('favicon.png', self.registration.scope).href,
  new URL('icons/Icon-192.png', self.registration.scope).href,
  new URL('icons/Icon-512.png', self.registration.scope).href,
  new URL('icons/Icon-maskable-192.png', self.registration.scope).href,
  new URL('icons/Icon-maskable-512.png', self.registration.scope).href,
];
const STATIC_ASSET_PATTERN =
  /\.(?:js|mjs|css|wasm|json|png|jpe?g|svg|ico|webp|ttf|woff2?|otf)$/i;

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches
      .open(CACHE_NAME)
      .then((cache) => cache.addAll(APP_SHELL))
      .then(() => self.skipWaiting()),
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches
      .keys()
      .then((keys) =>
        Promise.all(
          keys
            .filter(
              (key) => key.startsWith('smartpantry-shell-') && key !== CACHE_NAME,
            )
            .map((key) => caches.delete(key)),
        ),
      )
      .then(() => self.clients.claim()),
  );
});

self.addEventListener('fetch', (event) => {
  const request = event.request;
  const url = new URL(request.url);

  if (request.method !== 'GET' || url.origin !== self.location.origin) return;

  if (request.mode === 'navigate') {
    event.respondWith(
      fetch(request).catch(async () => {
        const cachedShell = await caches.match(
          new URL('./', self.registration.scope).href,
        );
        if (cachedShell) return cachedShell;
        return new Response('SmartPantry requiere conexión para la primera carga.', {
          status: 503,
          headers: { 'Content-Type': 'text/plain; charset=utf-8' },
        });
      }),
    );
    return;
  }

  if (!STATIC_ASSET_PATTERN.test(url.pathname)) return;

  event.respondWith(
    (async () => {
      const cache = await caches.open(CACHE_NAME);
      try {
        const response = await fetch(request);
        if (response.ok) await cache.put(request, response.clone());
        return response;
      } catch (error) {
        const cachedAsset = await cache.match(request);
        if (cachedAsset) return cachedAsset;
        throw error;
      }
    })(),
  );
});
