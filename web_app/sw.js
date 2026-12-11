// ============================================================
// CrowdPulse PWA Engine — Service Worker v3.0
// Offline Caching & Real-Time Network-First Architecture
// ============================================================

const CACHE_NAME = 'crowdpulse-app-v3.0';
const DYNAMIC_CACHE_NAME = 'crowdpulse-dynamic-v3.0';

// Essential App Shell Resources
const APP_SHELL_ASSETS = [
  './',
  './index.html',
  './styles.css',
  './app.js',
  './firebase-config.js',
  './manifest.json',
  'https://cdn.jsdelivr.net/npm/chart.js@4.4.2/dist/chart.umd.min.js'
];

// Install Event — Force skip waiting to activate immediately
self.addEventListener('install', event => {
  console.log('[CrowdPulse SW v3] Installing & skipping waiting...');
  self.skipWaiting();
});

// Activate Event — Immediately purge ALL old caches
self.addEventListener('activate', event => {
  console.log('[CrowdPulse SW v3] Activating & purging stale caches...');
  event.waitUntil(
    caches.keys().then(keys => {
      return Promise.all(
        keys.map(key => {
          if (key !== CACHE_NAME && key !== DYNAMIC_CACHE_NAME) {
            console.log('[CrowdPulse SW v3] Deleted obsolete cache:', key);
            return caches.delete(key);
          }
        })
      );
    }).then(() => self.clients.claim())
  );
});

// Fetch Event — Network-First for real-time live data and active code
self.addEventListener('fetch', event => {
  const req = event.request;
  const url = new URL(req.url);

  // 1. Live API endpoints & SSE Streams — ALWAYS NETWORK ONLY, never cache
  if (url.pathname.startsWith('/api/') || url.pathname.includes('/stream')) {
    return;
  }

  // 2. Ignore non-GET requests
  if (req.method !== 'GET') return;

  // 3. Firebase SDKs / Google APIs — bypass
  if (url.hostname.includes('firestore.googleapis.com') ||
      url.hostname.includes('firebaseinstallations.googleapis.com') ||
      url.hostname.includes('identitytoolkit.googleapis.com') ||
      url.hostname.includes('googleapis.com')) {
    return;
  }

  // 4. Code & Styles (app.js, styles.css, index.html) — NETWORK FIRST
  // Fetches latest changes from server immediately, falls back to cache only when offline
  if (url.pathname.endsWith('.js') || url.pathname.endsWith('.css') || req.mode === 'navigate' || req.headers.get('accept')?.includes('text/html')) {
    event.respondWith(
      fetch(req, { cache: 'no-cache' })
        .then(networkRes => {
          if (networkRes && networkRes.status === 200) {
            const resClone = networkRes.clone();
            caches.open(DYNAMIC_CACHE_NAME).then(cache => cache.put(req, resClone));
          }
          return networkRes;
        })
        .catch(() => caches.match(req))
    );
    return;
  }

  // 5. Other static assets (images, fonts, third-party CDN)
  event.respondWith(
    caches.match(req).then(cachedRes => {
      if (cachedRes) return cachedRes;
      return fetch(req).then(networkRes => {
        if (networkRes && networkRes.status === 200) {
          const resClone = networkRes.clone();
          caches.open(DYNAMIC_CACHE_NAME).then(cache => cache.put(req, resClone));
        }
        return networkRes;
      }).catch(err => {
        console.warn('[CrowdPulse SW v3] Fetch failed:', req.url);
      });
    })
  );
});

// Push Notifications Event
self.addEventListener('push', event => {
  let data = { title: 'CrowdPulse Live Alert', body: 'New crowd level update received!' };
  if (event.data) {
    try { data = event.data.json(); } catch(e) { data.body = event.data.text(); }
  }

  const options = {
    body: data.body,
    icon: 'data:image/svg+xml,<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100"><rect width="100" height="100" rx="20" fill="%233b82f6"/><text y=".8em" x="15" font-size="70">⚡</text></svg>',
    vibrate: [200, 100, 200],
    data: { url: data.url || '/' }
  };

  event.waitUntil(self.registration.showNotification(data.title, options));
});

self.addEventListener('notificationclick', event => {
  event.notification.close();
  event.waitUntil(clients.openWindow(event.notification.data?.url || '/'));
});
