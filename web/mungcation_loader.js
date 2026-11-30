/* Static bootstrap only; browser profile data is never uploaded or reset. */
(() => {
  const loading = document.getElementById('mungcation-loading');
  const status = document.getElementById('mungcation-status');
  const showError = () => {
    if (status) status.textContent = '앱을 불러오지 못했습니다. 잠시 후 새로고침해 주세요.';
  };
  window.addEventListener('flutter-first-frame', () => loading?.remove());
  window.addEventListener('error', showError);
  window.addEventListener('unhandledrejection', showError);

  async function start() {
    try {
      const base = new URL(document.baseURI);
      const worker = new URL('flutter_service_worker.js', base);
      if ('serviceWorker' in navigator) {
        for (const registration of await navigator.serviceWorker.getRegistrations()) {
          const owned = [registration.active, registration.waiting, registration.installing]
            .filter(Boolean).some(item => {
              const url = new URL(item.scriptURL);
              return url.origin === worker.origin && url.pathname === worker.pathname;
            });
          if (owned) await registration.unregister();
        }
      }
      if (typeof caches !== 'undefined') {
        for (const name of await caches.keys()) {
          if (!['flutter-app-cache', 'flutter-temp-cache'].includes(name)) continue;
          const cache = await caches.open(name);
          for (const request of await cache.keys()) {
            const url = new URL(request.url);
            if (url.origin !== base.origin || !url.pathname.startsWith(base.pathname)) continue;
            const relative = url.pathname.slice(base.pathname.length);
            if (/^(?:$|index\.html$|main\.dart\.js$|flutter(?:_bootstrap|_service_worker)?\.js$|assets\/|canvaskit\/)/.test(relative)) {
              await cache.delete(request);
            }
          }
        }
      }
    } catch (_) {
      // Private browsing may deny optional cache access. Still start the app.
    }
    const script = document.createElement('script');
    script.src = new URL('flutter_bootstrap.js', document.baseURI).href;
    script.async = true;
    script.onerror = showError;
    document.body.appendChild(script);
  }
  start();
})();
