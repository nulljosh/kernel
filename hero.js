// Hero: real covers on the shelf, and the read-aloud highlight moving over one line. Silent, decoration only.
(function () {
  var shelf = document.getElementById('shelf'), line = document.querySelector('#line span');
  if (!shelf || !line) return;
  fetch('/books.json').then(function (r) { return r.json(); }).then(function (d) {
    var covers = d.map(function (b) { return b.cover; }).filter(Boolean);
    [].forEach.call(shelf.children, function (slot, i) {
      if (!covers[i]) return;
      var img = new Image(); img.alt = ''; img.width = 56; img.height = 84;
      img.onerror = function () { img.remove(); };   // the slot's own colour stays
      img.src = covers[i]; slot.append(img);
    });
  }).catch(function () {});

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
