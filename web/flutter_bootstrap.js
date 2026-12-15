{{flutter_js}}
{{flutter_build_config}}

if ('serviceWorker' in navigator) {
  navigator.serviceWorker.getRegistrations().then(function (regs) {
    for (const r of regs) r.unregister();
  });
  if ('caches' in window) {
    caches.keys().then(function (keys) {
      for (const k of keys) caches.delete(k);
    });
  }
}

_flutter.loader.load();
