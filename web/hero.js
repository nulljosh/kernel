// The menu bar's clock, and the read-aloud highlight moving through the hero's page. Silent, decoration only.
(function () {
  var clock = document.getElementById('bar-clock');
  function tick() { clock.textContent = new Date().toLocaleString([], { weekday: 'short', month: 'short', day: 'numeric', hour: 'numeric', minute: '2-digit' }).replace(/,/g, ''); }
  if (clock) { tick(); setInterval(tick, 10000); }

  var box = document.getElementById('player-text'), fill = document.getElementById('player-fill'), pause = document.getElementById('hero-pause');
  if (!box) return;
  var paras = [].slice.call(box.children), words = [];
  paras.forEach(function (p) {
    var ws = p.textContent.split(' '); p.textContent = '';
    ws.forEach(function (w) { var i = document.createElement('i'); i.textContent = w; p.append(i, ' '); words.push(i); });
  });
  var n = 4, timer = null;
  function show() {
    words.forEach(function (w, i) { w.classList.toggle('on', i === n); });
    paras.forEach(function (p) { p.classList.toggle('now', p.contains(words[n])); });
    fill.style.width = (6 + 24 * n / words.length) + '%';
  }
  function step() {
    if (!words[n].offsetParent) n = 0;   // a phone hides the last paragraph
    show();
    var w = words[n].textContent;
    n = (n + 1) % words.length;
    timer = setTimeout(step, 130 + w.length * 34 + (/[.,;]$/.test(w) ? 220 : 0));   // a longer word takes longer to say
  }
  show();
  if (matchMedia('(prefers-reduced-motion: reduce)').matches) return;
  pause.hidden = false;
  pause.onclick = function () {
    var off = pause.classList.toggle('off');
    pause.setAttribute('aria-label', off ? 'Play the highlight' : 'Pause the highlight');
    if (off) clearTimeout(timer); else step();
  };
  step();
})();
