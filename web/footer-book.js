// The footer's book, a drawing in one ink: every dot is wholly ink or wholly paper (Bayer's 8 by 8), the way Joshua Tree
// ends its page. The highlight reads across both pages word by word, the page turns, and it starts again.
// 25 pictures a second, only while on screen; with Reduce Motion, one still picture.
(function () {
  var box = document.querySelector('.foot-book'), canvas = box && box.querySelector('canvas'), out = canvas && canvas.getContext('2d');
  if (!out) return;
  var DOT = 3, WORD = 0.26, TURN = 1.5;
  var LINES = [[.16, .2, .12, .2], [.24, .1, .2, .14], [.12, .22, .2, .14], [.2, .14, .12, .2], [.14, .24, .14, .16], [.22, .16, .1]];   // word widths, a line at a time
  var words = [];
  [-1, 1].forEach(function (side) { LINES.forEach(function (line, row) {
    var x = side < 0 ? -.9 : .12;
    (side < 0 ? line : line.slice().reverse()).forEach(function (w) { words.push({ side: side, a: x, b: x + w, row: row }); x += w + .045; });
  }); });
  var CYCLE = words.length * WORD + TURN;
  var b2 = function (x, y) { return ((x >> 0) / 2 + y * y * .75) % 1; }, BAYER = [];
  for (var i = 0; i < 64; i++) { var bx = i % 8, by = i >> 3; BAYER.push(b2(bx >> 2, by >> 2) / 16 + b2(bx >> 1, by >> 1) / 4 + b2(bx, by) + .008); }

  var ink = document.createElement('canvas'), c = ink.getContext('2d', { willReadFrequently: true });   // grey is how much ink, alpha is where the book is
  var W = 0, H = 0, U, cx, cy, far, rim, when, picture, rgb;
  var smooth = function (a, b, x) { x = Math.max(0, Math.min(1, (x - a) / (b - a))); return x * x * (3 - 2 * x); };
  var grey = function (n) { var v = Math.round(255 * (1 - n)); return 'rgb(' + v + ',' + v + ',' + v + ')'; };

  // Where a point of a page lands. u runs from the fold to the edge, v down the page, a is how far over it is (0 right, 1 left).
  function at(u, v, a) {
    var turn = Math.PI * a, flat = Math.abs(Math.cos(turn)), arch = -.17 * Math.sin(Math.PI * Math.pow(u, .6)) * flat;
    return [cx + U * u * Math.cos(turn), cy + U * (arch + v * (1 + .1 * u * Math.sin(turn)) - .5 * u * Math.sin(turn) * (1 - .25 * u))];
  }
  function sheet(v0, v1, a, wide) {
    c.beginPath();
    for (var i = 0; i <= 16; i++) c.lineTo.apply(c, at(i / 16 * (wide || 1), v0, a));
    for (i = 16; i >= 0; i--) c.lineTo.apply(c, at(i / 16 * (wide || 1), v1, a));
    c.closePath();
  }
  function page(a, lift) {
    var end = at(1, 0, a)[0], g = c.createLinearGradient(cx, 0, Math.abs(end - cx) < 2 ? cx + 2 : end, 0);
    g.addColorStop(0, grey(.62)); g.addColorStop(.1, grey(.26)); g.addColorStop(.3, grey(.05 + lift)); g.addColorStop(.75, grey(.02 + lift)); g.addColorStop(1, grey(.16 + lift));
    sheet(-.56, .56, a); c.fillStyle = g; c.fill(); c.lineWidth = 1.2; c.strokeStyle = grey(1); c.stroke();
  }
  function word(w, v0, v1, pad, over) {
    var a = over || (w.side < 0 ? 1 : 0), p = Math.abs(w.a) , q = Math.abs(w.b), lo = Math.min(p, q) - pad, hi = Math.max(p, q) + pad;
    c.beginPath();
    for (var i = 0; i <= 4; i++) c.lineTo.apply(c, at(lo + (hi - lo) * i / 4, v0, a));
    for (i = 4; i >= 0; i--) c.lineTo.apply(c, at(lo + (hi - lo) * i / 4, v1, a));
    c.closePath(); c.fill();
  }
  function book(t) {
    var now = t % CYCLE, n = Math.floor(now / WORD), turning = Math.max(0, (now - words.length * WORD) / TURN), thick = Math.max(.035, 1.1 / U);
    c.clearRect(0, 0, W, H);
    [0, 1].forEach(function (a) { sheet(-.6, .68, a, 1.06); c.fillStyle = grey(.86); c.fill(); });   // the cover, then the block of pages on it
    for (var k = 3; k; k--) [0, 1].forEach(function (a) { sheet(-.56, .56 + k * .026, a, 1 + k * .008); c.fillStyle = grey(k % 2 ? .1 : .7); c.fill(); });
    page(1, 0); page(0, 0);
    words.forEach(function (w, i) {
      if (turning && w.side > 0 && turning > .04) i = 1e3;   // the page underneath has not been read
      var v = -.36 + w.row * .152, lit = i === n;
      c.fillStyle = grey(lit ? 1 : i < n ? .8 : .36); word(w, v - thick - (lit ? .028 : 0), v + thick + (lit ? .028 : 0), lit ? .02 : 0);
    });
    if (!turning) return;
    var a = turning * turning * (3 - 2 * turning);
    page(a, .1 * Math.sin(Math.PI * turning));
    if (a > .56) words.forEach(function (w) { if (w.side < 0) { var v = -.36 + w.row * .152; c.fillStyle = grey(.36); word(w, v - thick, v + thick, 0, a); } });   // the back of it, coming down
  }

  function size() {
    var w = Math.ceil(box.clientWidth / DOT), h = Math.ceil(box.clientHeight / DOT);
    if (!w || !h) return;
    W = canvas.width = ink.width = w; H = canvas.height = ink.height = h;
    canvas.style.width = w * DOT + 'px'; canvas.style.height = h * DOT + 'px';
    U = Math.min(h * .49, w * .34); cx = w / 2; cy = h * .53;
    far = new Float32Array(w * h); rim = new Float32Array(w * h); when = new Float32Array(w * h); picture = out.createImageData(w, h);
    for (var y = 0, i = 0; y < h; y++) for (var x = 0; x < w; x++, i++) {
      var qx = (x - cx) / U, qy = (y - cy) / U, s = Math.sin(x * 127.1 + y * 311.7) * 43758.5453;
      far[i] = Math.pow(Math.pow(Math.abs(qx) / 1.12, 2.5) + Math.pow(Math.abs(qy) / .78, 2.5), .4);
      rim[i] = smooth(.02, .3, x / w) * smooth(.98, .7, x / w) * smooth(.01, .2, y / h) * smooth(.99, .8, y / h);
      when[i] = (s - Math.floor(s)) * .55 + Math.sqrt(qx * qx + qy * qy) * .28;   // each dot arrives in its own moment, from the fold out
    }
    rgb = (getComputedStyle(box).color.match(/[\d.]+/g) || [165, 98, 0]).slice(0, 3).map(Number);
  }
  function draw(t, grow) {
    if (!W) return;
    book(t);
    var src = c.getImageData(0, 0, W, H).data, dst = picture.data, come = grow * 1.4, air = smooth(.5, 1, grow);
    for (var y = 0, i = 0; y < H; y++) for (var x = 0; x < W; x++, i++) {
      var th = BAYER[(y & 7) * 8 + (x & 7)], tone = 0, d = far[i];
      if (src[i * 4 + 3] > 127) tone = when[i] < come ? 1 - src[i * 4] / 255 : 0;
      else if (d > 1.02 && rim[i] > .01) tone = Math.pow(.5 + .5 * Math.cos((d * 2.3 - t * .36) * 6.2832), 5) * Math.exp(-(d - 1) * .9) * .46 * smooth(1.02, 1.3, d) * rim[i] * air;   // the voice, going out
      var p = i * 4; dst[p] = rgb[0]; dst[p + 1] = rgb[1]; dst[p + 2] = rgb[2]; dst[p + 3] = tone > th ? 255 : 0;
    }
    out.putImageData(picture, 0, 0);
  }

  var still = matchMedia('(prefers-reduced-motion: reduce)'), raf = 0, seen = false, t = 1.4, grow = 0, last = 0;
  function now() { draw(still.matches ? WORD * 14.5 : t, still.matches ? 1 : grow); }
  function tick(ms) {
    raf = requestAnimationFrame(tick);
    if (ms - last < 38) return;
    var dt = Math.min(.1, (ms - last) / 1000); last = ms; t += dt; grow = Math.min(1, grow + dt / 1.6); now();
  }
  function play() { cancelAnimationFrame(raf); if (seen && !still.matches) raf = requestAnimationFrame(tick); }
  function redraw() { size(); now(); }
  box.classList.add('live'); redraw();
  new IntersectionObserver(function (e) { seen = e[e.length - 1].isIntersecting; play(); }).observe(box);
  still.addEventListener('change', function () { now(); play(); });
  addEventListener('resize', function () { if (Math.ceil(box.clientWidth / DOT) !== W) redraw(); });   // not when iOS slides its toolbar
  matchMedia('(prefers-color-scheme: dark)').addEventListener('change', redraw);
})();
