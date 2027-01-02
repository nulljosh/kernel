// A book's text as the player needs it: chapters, spoken lines and passages. No DOM, shared by listen.js and its tests.

// Chapters: the coarsest heading level that yields at least two, "# " before "## ", the
// same rule Speaker.swift uses. A leading heading with nothing under it is the book
// title, not a chapter. No headings = one chapter.
export function chapters(md) {
  const src = String(md || '');
  const split = mark => src.split(new RegExp(`^(?=${mark} )`, 'm')).filter(c => c.startsWith(mark + ' '))
    .map(c => { const nl = c.indexOf('\n'); return { title: c.slice(mark.length + 1, nl < 0 ? undefined : nl).trim(), text: c, body: nl < 0 ? '' : c.slice(nl).trim() }; });
  const h1 = split('#').filter((c, i) => i > 0 || c.body);
  const parts = h1.length > 1 ? h1 : (split('##').length ? split('##') : h1);
  return parts.length ? parts.map(({ title, text }) => ({ title, text })) : (src.trim() ? [{ title: 'Whole book', text: src }] : []);
}
export const plain = md => String(md || '').replace(/[#*_`>\[\]()]/g, ' ').replace(/\s+/g, ' ').trim();

// "Read the notes" mode: every markdown block (paragraph, list item, heading) is one
// spoken line, so the transcript can highlight it like a host line.
export function blocks(md) {
  const out = [];
  let open = false; // a plain paragraph line is being accumulated
  for (const raw of String(md || '').split('\n')) {
    const t = raw.trim();
    if (!t || /^---+$/.test(t)) { open = false; continue; }
    const special = /^[-*] |^\d+\. |^#/.test(t);
    if (special || !open) { out.push({ host: 'A', md: t }); open = !special; }
    else out[out.length - 1].md += ' ' + t;
  }
  // `line` is what gets spoken and highlighted; `md` is what gets rendered.
  return out.map(b => ({ host: 'A', line: plain(b.md.replace(/^([-*]|\d+\.) /, '')), md: b.md }));
}

// A whole book's lines: the same blocks, with a long paragraph cut at the ends of sentences into passages of 300
// characters or so. Same as passages() in SpeakerExtras.swift, or a saved line would land elsewhere on the other device.
export function passages(text) {
  return blocks(text).flatMap(b => {
    if (b.line.length <= 500) return [b];
    const out = [''];
    for (const w of b.md.split(/ +/)) {
      out[out.length - 1] += (out.at(-1) ? ' ' : '') + w;
      if (out.at(-1).length >= 300 && /[.!?]["'\u201D\u2019)\]]*$/.test(w)) out.push('');
    }
    return out.filter(Boolean).map(t => ({ host: 'A', line: plain(t.replace(/^([-*]|\d+\.) /, '')), md: t }));
  });
}
// A chapter as the player shows it. Every search and saved line must be counted in the same lines.
export const bookLines = (text, full) => (full ? passages : blocks)(text);
// The line about `chars` characters on from a line (or back, when negative): at least one line, never past the ends.
export function jumpLine(sizes, line, chars) {
  let i = line, left = Math.abs(chars);
  const d = chars < 0 ? -1 : 1;
  while (left > 0 && i + d >= 0 && i + d < sizes.length) { left -= sizes[d > 0 ? i : i - 1]; i += d; }
  return i;
}

// Chrome truncates utterances past ~15s, so split at sentence bounds and hard-cap the
// length, at a comma or a space so no word is cut in half. Each chunk keeps its offset into the line for word highlighting.
export function chunk(line, max = 200) {
  const out = [];
  let at = 0;
  for (const s of line.split(/(?<=[.!?])\s+/)) {
    const start = line.indexOf(s, at); at = start + s.length;
    for (let i = 0; i < s.length;) {
      let n = max;
      if (s.length - i > max) {
        const part = s.slice(i, i + max);
        const comma = Math.max(...[', ', '; ', ': '].map(m => part.lastIndexOf(m))) + 2, space = part.lastIndexOf(' ') + 1;
        n = comma > max / 2 ? comma : space || max;   // one word longer than max is still cut
      }
      out.push({ text: s.slice(i, i + n), offset: start + i });
      i += n;
    }
  }
  return out.filter(c => c.text.trim());
}
