import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { test } from 'node:test';
import vm from 'node:vm';

const serviceWorkerSource = await readFile(
  new URL('../web/smartpantry-sw.js', import.meta.url),
  'utf8',
);

function createServiceWorker(fetchImplementation) {
  const listeners = new Map();
  const entries = new Map();
  let skippedWaiting = false;
  const cache = {
    async addAll(urls) {
      for (const url of urls) entries.set(url, new Response(`cached:${url}`));
    },
    async match(request) {
      return entries.get(typeof request === 'string' ? request : request.url);
    },
    async put(request, response) {
      entries.set(typeof request === 'string' ? request : request.url, response);
    },
  };
  const worker = {
    location: { origin: 'https://smartpantry.test' },
    registration: { scope: 'https://smartpantry.test/' },
    clients: { claim: async () => {} },
    skipWaiting: async () => {
      skippedWaiting = true;
    },
    addEventListener(type, handler) {
      listeners.set(type, handler);
    },
  };
  const cacheStorage = {
    async open() {
      return cache;
    },
    async match(request) {
      return cache.match(request);
    },
    async keys() {
      return ['smartpantry-shell-v1'];
    },
    async delete() {
      return true;
    },
  };
  vm.runInNewContext(serviceWorkerSource, {
    caches: cacheStorage,
    fetch: fetchImplementation,
    Promise,
    Response,
    URL,
    self: worker,
  });

  return {
    entries,
    listeners,
    get skippedWaiting() {
      return skippedWaiting;
    },
  };
}

test('install precaches the PWA shell for a first offline revisit', async () => {
  const serviceWorker = createServiceWorker(async () => {
    throw new Error('network offline');
  });
  let installPromise;

  serviceWorker.listeners.get('install')({
    waitUntil(promise) {
      installPromise = promise;
    },
  });
  await installPromise;

  assert.equal(serviceWorker.skippedWaiting, true);
  assert.ok(serviceWorker.entries.has('https://smartpantry.test/'));
  assert.ok(serviceWorker.entries.has('https://smartpantry.test/manifest.json'));
  assert.ok(
    serviceWorker.entries.has(
      'https://smartpantry.test/flutter_bootstrap.js',
    ),
  );
  assert.ok(
    serviceWorker.entries.has('https://smartpantry.test/main.dart.js'),
  );
});

test('offline navigation falls back to the cached application shell', async () => {
  const serviceWorker = createServiceWorker(async () => {
    throw new Error('network offline');
  });
  let installPromise;
  serviceWorker.listeners.get('install')({
    waitUntil(promise) {
      installPromise = promise;
    },
  });
  await installPromise;

  let responsePromise;
  serviceWorker.listeners.get('fetch')({
    request: {
      method: 'GET',
      mode: 'navigate',
      url: 'https://smartpantry.test/pantry',
    },
    respondWith(promise) {
      responsePromise = promise;
    },
  });

  const response = await responsePromise;
  assert.equal(response.status, 200);
  assert.match(await response.text(), /cached:https:\/\/smartpantry\.test\//);
});

test('an offline first navigation reports that no cached shell is available', async () => {
  const serviceWorker = createServiceWorker(async () => {
    throw new Error('network offline');
  });
  let responsePromise;

  serviceWorker.listeners.get('fetch')({
    request: {
      method: 'GET',
      mode: 'navigate',
      url: 'https://smartpantry.test/',
    },
    respondWith(promise) {
      responsePromise = promise;
    },
  });

  const response = await responsePromise;
  assert.equal(response.status, 503);
  assert.match(await response.text(), /requiere conexión para la primera carga/);
});

test('offline static assets are served from the runtime cache', async () => {
  const serviceWorker = createServiceWorker(async () => {
    throw new Error('network offline');
  });
  serviceWorker.entries.set(
    'https://smartpantry.test/main.dart.js',
    new Response('cached application bundle'),
  );
  let responsePromise;

  serviceWorker.listeners.get('fetch')({
    request: {
      method: 'GET',
      mode: 'cors',
      url: 'https://smartpantry.test/main.dart.js',
    },
    respondWith(promise) {
      responsePromise = promise;
    },
  });

  assert.equal(await (await responsePromise).text(), 'cached application bundle');
});
