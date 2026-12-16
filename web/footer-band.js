// Footer band: Kernel's own things in a row (an open book, the read-aloud highlight, headphones, a bookmark, a chapter, the progress bar), cut like a line engraving in plain 2D canvas. Faint rules
// run across the band; inside the glyphs they thicken, and thicken again on the edge facing away from the light, so the
// glyphs look cut into the page, and each one moves a little. Same engine as the Hermes landing; only the glyphs differ.
(function () {
  var band = document.querySelector('.word-band'), canvas = band && band.querySelector('canvas');
  if (!canvas) return;

  // Each glyph is drawn white on a 100 unit square, `t` seconds in. At 0 it holds its resting pose.
  var GLYPHS = [
    function (c, t) { // an open book, a page turning now and then
      c.beginPath(); c.moveTo(50, 28); c.bezierCurveTo(36, 18, 20, 18, 10, 24); c.lineTo(10, 80); c.bezierCurveTo(22, 74, 38, 76, 50, 84);
      c.bezierCurveTo(62, 76, 78, 74, 90, 80); c.lineTo(90, 24); c.bezierCurveTo(80, 18, 64, 18, 50, 28); c.closePath(); c.fill();
      var p = Math.min(1, (t % 4) / 1.6), x = 50 + 38 * Math.cos(Math.PI * p), up = 16 * Math.sin(Math.PI * p);
      if (p > 0 && p < 1) {
        c.beginPath(); c.moveTo(50, 28); c.quadraticCurveTo((50 + x) / 2, 18 - up, x, 24 - up); c.lineTo(x, 80 - up); c.quadraticCurveTo((50 + x) / 2, 74 - up, 50, 84); c.closePath(); c.fill();
        c.globalCompositeOperation = 'destination-out'; c.lineWidth = 3; c.stroke();
      }
      c.globalCompositeOperation = 'destination-out'; c.fillRect(48.5, 28, 3, 56);
    },
    function (c, t) { // the read-aloud highlight stepping along a line
      var W = [[14, 20], [39, 27], [71, 15]], at = t / 0.7, n = Math.floor(at), k = Math.min(1, (at - n) * 4), b = W[n % 3], a = n ? W[(n + 2) % 3] : b;
      c.globalAlpha = .45; c.beginPath(); c.roundRect(a[0] + (b[0] - a[0]) * k - 4, 38, a[1] + (b[1] - a[1]) * k + 8, 21, 4); c.fill(); c.globalAlpha = 1;
      W.forEach(function (w) { c.fillRect(w[0], 44, w[1], 9); });
      c.fillRect(14, 68, 60, 6); c.fillRect(14, 24, 50, 6);
    },
    function (c, t) { // listening, the sound moving between the cups
      c.lineWidth = 8; c.beginPath(); c.arc(50, 54, 30, Math.PI, 0); c.stroke();
      c.beginPath(); c.roundRect(14, 52, 16, 30, 6); c.fill(); c.beginPath(); c.roundRect(70, 52, 16, 30, 6); c.fill();
      for (var i = 0; i < 3; i++) { var h = 13 + 9 * Math.sin(t * 5 + i * 2.1); c.fillRect(38 + i * 9, 67 - h / 2, 5, h); }
    },
    function (c, t) { // a bookmark, hanging
      c.translate(50, 12); c.rotate(0.09 * Math.sin(t * 1.8)); c.translate(-50, -12);
      c.beginPath(); c.moveTo(30, 12); c.lineTo(70, 12); c.lineTo(70, 88); c.lineTo(50, 70); c.lineTo(30, 88); c.closePath(); c.fill();
    },
    function (c, t) { // one chapter, its lines written one by one
      var p = t ? (t % 6) / 0.6 : 9;
      c.beginPath(); c.roundRect(20, 12, 60, 76, 4); c.fill(); c.globalCompositeOperation = 'destination-out';
      c.fillRect(30, 24, 26, 8);
      [40, 40, 40, 22].forEach(function (w, i) { c.fillRect(30, 40 + i * 10, w * Math.max(0, Math.min(1, p - i)), 4); });
    },
    function (c, t) { // the progress bar, filling
      var x = 15 + 70 * ((0.67 + t / 9) % 1);
      c.lineWidth = 4; c.beginPath(); c.roundRect(10, 42, 80, 16, 8); c.stroke(); c.beginPath(); c.roundRect(10, 42, x - 10, 16, 8); c.fill();
      c.beginPath(); c.arc(x, 50, 11, 0, 7); c.fill();
    }
  ];
  // Lays the glyphs out evenly across a w by h 2D context: one row, or two on a narrow band.
  function grid(w, h) {
    var n = GLYPHS.length, rows = w < h * 3 ? 2 : 1, per = Math.ceil(n / rows);
    return { rows: rows, per: per, cell: Math.min(h / rows * 0.86, w / per) };
  }
  function paint(c, w, h, t) {
    var g = grid(w, h), gap = (w - g.cell * g.per) / g.per, rowH = h / g.rows;
    GLYPHS.forEach(function (draw, i) {
      var col = i % g.per, row = Math.floor(i / g.per);
      c.save(); c.translate(gap / 2 + col * (g.cell + gap), row * rowH + (rowH - g.cell) / 2 + rowH * 0.04); c.scale(g.cell / 100, g.cell / 100);
      c.fillStyle = c.strokeStyle = '#fff'; draw(c, t); c.restore();
    });
  }

  var ctx = canvas.getContext('2d');
  if (!ctx) return;
  function layer(w, h) { var c = document.createElement('canvas'); c.width = w; c.height = h; return c; }
  // Horizontal rules `t` px thick, one every `pitch` px.
  function rules(w, h, pitch, t, colour) {
    var c = layer(w, h), x = c.getContext('2d');
    x.fillStyle = colour;
    for (var y = 0; y < h; y += pitch) x.fillRect(0, Math.round(y + (pitch - t) / 2), w, Math.max(1, Math.round(t)));
    return c;
  }
  var W = 0, H, edge, faint, mid, thick, glyphs, shade, cut, fade;   // everything that only changes with size or theme
  function size() {
    var dpr = Math.min(window.devicePixelRatio || 1, 2), w = Math.round(canvas.clientWidth * dpr), h = Math.round(canvas.clientHeight * dpr);
    if (!w || !h) return;
    W = canvas.width = w; H = canvas.height = h;
    var colour = getComputedStyle(band).color, pitch = Math.min(5 * dpr, Math.max(3 * dpr, grid(w, h).cell / 22));
    edge = Math.max(2, h * 0.014);
    faint = rules(w, h, pitch, dpr * 0.75, colour); mid = rules(w, h, pitch, pitch * 0.32, colour); thick = rules(w, h, pitch, pitch * 0.6, colour);
    glyphs = layer(w, h).getContext('2d'); shade = layer(w, h).getContext('2d'); cut = layer(w, h).getContext('2d');
    fade = ctx.createLinearGradient(0, h * 0.88, 0, h);   // toward the legal line
    fade.addColorStop(0, '#000'); fade.addColorStop(1, 'rgba(0,0,0,0)');
  }
  function put(c, op, img, d) { c.globalCompositeOperation = op; c.drawImage(img, d || 0, d || 0); }
  function draw(t) {
    if (!W) return;
    glyphs.clearRect(0, 0, W, H); paint(glyphs, W, H, t);
    // the shadow side: glyph pixels whose neighbour down and right is outside the glyph (light from the top left)
    put(shade, 'copy', glyphs.canvas); put(shade, 'destination-out', glyphs.canvas, -edge);
    ctx.clearRect(0, 0, W, H);
    ctx.globalAlpha = 0.28; put(ctx, 'source-over', faint); ctx.globalAlpha = 1;
    put(cut, 'copy', mid); put(cut, 'destination-in', glyphs.canvas); put(ctx, 'source-over', cut.canvas);
    put(cut, 'copy', thick); put(cut, 'destination-in', shade.canvas); put(ctx, 'source-over', cut.canvas);
    ctx.globalCompositeOperation = 'destination-in'; ctx.fillStyle = fade; ctx.fillRect(0, 0, W, H);
  }

  // Moves only while the band is on screen, about 25 frames a second, and never with Reduce Motion on.
  var still = matchMedia('(prefers-reduced-motion: reduce)'), raf = 0, seen = false, t = 0, last = 0;
  function tick(now) {
    raf = requestAnimationFrame(tick);
    if (now - last < 38) return;
    t += Math.min(0.1, (now - last) / 1000); last = now; draw(t);
  }
  function play() { cancelAnimationFrame(raf); if (seen && !still.matches) raf = requestAnimationFrame(tick); }
  function redraw() { size(); draw(t); }
  band.classList.add('live');
  redraw();
  new IntersectionObserver(function (e) { seen = e[e.length - 1].isIntersecting; play(); }).observe(band);
  still.addEventListener('change', function () { t = 0; draw(0); play(); });
  // iOS fires resize as the toolbar slides; only a width change needs new layers
  window.addEventListener('resize', function () { if (Math.round(canvas.clientWidth * Math.min(window.devicePixelRatio || 1, 2)) !== W) redraw(); });
  matchMedia('(prefers-color-scheme: dark)').addEventListener('change', redraw);
})();
