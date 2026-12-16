// Hero: the read-aloud highlight moving over one line. Silent, decoration only.
(function () {
  var line = document.querySelector('#line span');
  if (!line) return;
  if (matchMedia('(prefers-reduced-motion: reduce)').matches) return;
  var LINES = ['War is serious, so you plan before you move.', 'Cities that fall without a siege cost nothing.', 'Water avoids high ground and runs to the low places.'];
  var n = 0, j = -1, words = [];
  function next() {
    line.textContent = '';
    words = LINES[n++ % LINES.length].split(' ').map(function (w) { var i = document.createElement('i'); i.textContent = w; line.append(i, ' '); return i; });
    j = -1;
  }
  next();
  setInterval(function () {
    if (j >= 0 && words[j]) words[j].classList.remove('on');
    if (++j > words.length + 2) next(); else if (words[j]) words[j].classList.add('on');
  }, 300);
})();
