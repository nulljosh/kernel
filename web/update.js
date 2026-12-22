// Registers the offline cache on every page. When a new version of the site takes over a page that opened under the old
// one, that page may be mixing new HTML with old files, so it reloads once, by itself.
if ('serviceWorker' in navigator) {
  const returning = !!navigator.serviceWorker.controller;
  let done = false;
  navigator.serviceWorker.addEventListener('controllerchange', () => { if (returning && !done) { done = true; location.reload(); } });
  addEventListener('load', () => navigator.serviceWorker.register('/sw.js'));
}
