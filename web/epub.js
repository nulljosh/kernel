// An EPUB you own (no DRM) becomes a book: one chapter per section of its reading order.
// Unzipped in the browser with DecompressionStream; nothing is uploaded but the text you save.
// The apps do the same in Ebook.swift. ponytail: plain text only; images and tables are dropped.

/** The files of a zip, by name. Stored and deflated entries only, which is all EPUBs use. */
export async function unzip(buf) {
  const b = new Uint8Array(buf), v = new DataView(b.buffer, b.byteOffset, b.byteLength), files = new Map();
  let end = b.length - 22;
  while (end >= 0 && v.getUint32(end, true) !== 0x06054b50) end--;
  if (end < 0) throw new Error('That file is not an EPUB.');
  let p = v.getUint32(end + 16, true);
  for (let n = v.getUint16(end + 10, true); n > 0; n--) {
    const method = v.getUint16(p + 10, true), size = v.getUint32(p + 20, true);
    const nameLen = v.getUint16(p + 28, true), extra = v.getUint16(p + 30, true), note = v.getUint16(p + 32, true), local = v.getUint32(p + 42, true);
    const name = new TextDecoder().decode(b.subarray(p + 46, p + 46 + nameLen));
    const start = local + 30 + v.getUint16(local + 26, true) + v.getUint16(local + 28, true), raw = b.subarray(start, start + size);
    files.set(name, method === 0 ? raw : new Uint8Array(await new Response(new Blob([raw]).stream().pipeThrough(new DecompressionStream('deflate-raw'))).arrayBuffer()));
    p += 46 + nameLen + extra + note;
  }
  return files;
}

const decode = s => s.replace(/&(#x[0-9a-f]+|#\d+|amp|lt|gt|quot|apos|nbsp);/gi, (m, e) =>
  e[0] === '#' ? String.fromCodePoint(e[1].toLowerCase() === 'x' ? parseInt(e.slice(2), 16) : +e.slice(1)) : { amp: '&', lt: '<', gt: '>', quot: '"', apos: "'", nbsp: ' ' }[e.toLowerCase()]);
const text = s => decode(s.replace(/<[^>]+>/g, '')).replace(/\s+/g, ' ').trim();

/** A section's XHTML as Markdown: its first heading as the chapter title, paragraphs and list items as text. */
export function section(xhtml) {
  const body = (xhtml.match(/<body[\s\S]*<\/body>/i) || [xhtml])[0];
  const title = text((body.match(/<h[1-3][^>]*>([\s\S]*?)<\/h[1-3]>/i) || [])[1] || '');
  const parts = [...body.matchAll(/<(p|li|h[4-6])[^>]*>([\s\S]*?)<\/\1>/gi)].map(m => (m[1].toLowerCase() === 'li' ? '- ' : '') + text(m[2])).map(noHash).filter(t => t.replace('- ', ''));
  return { title, text: parts.join('\n\n') };
}

/** Pages nobody wants read to them: a contents list or an index is mostly links, a copyright page has no heading and says so. */
export function unspoken(xhtml, s) {
  const body = (xhtml.match(/<body[\s\S]*<\/body>/i) || [xhtml])[0];
  const links = [...body.matchAll(/<a\b[^>]*href=[^>]*>([\s\S]*?)<\/a>/gi)].reduce((n, m) => n + text(m[1]).length, 0);
  return links > text(body).length * 0.6 || (!s.title && s.text.length < 8000 && /all rights reserved|copyright ©/i.test(s.text));
}

/** { title, markdown } for a whole EPUB: "# Title", then "## " per section in reading order. */
export async function epubToMarkdown(buf) {
  const files = await unzip(buf), str = n => files.has(n) ? new TextDecoder().decode(files.get(n)) : '';
  const opfPath = (str('META-INF/container.xml').match(/full-path="([^"]+)"/) || [])[1];
  const opf = str(opfPath || '');
  if (!opf) throw new Error('That file is not an EPUB.');
  const dir = opfPath.includes('/') ? opfPath.slice(0, opfPath.lastIndexOf('/') + 1) : '';
  const items = Object.fromEntries([...opf.matchAll(/<item\b[^>]*>/g)].map(m => [(m[0].match(/id="([^"]+)"/) || [])[1], (m[0].match(/href="([^"]+)"/) || [])[1]]));
  const title = text((opf.match(/<dc:title[^>]*>([\s\S]*?)<\/dc:title>/) || [])[1] || 'Untitled');
  let md = `# ${title}\n`, n = 0;
  for (const [, idref] of opf.matchAll(/<itemref\b[^>]*idref="([^"]+)"/g)) {
    const page = str(dir + decodeURIComponent(items[idref] || '')), s = section(page);
    if (s.text.length < 200 || skips(s.title) || unspoken(page, s)) continue;   // covers, title pages, copyright
    md += `\n## ${s.title || `Section ${++n}`}\n\n${s.text}\n`;
  }
  return { title, markdown: md };
}

// ---- PDFs and summaries ----
// pdf.js loads only when someone picks a PDF. ponytail: text PDFs only; scanned pages need the apps' on-device OCR.
const PDFJS = 'https://cdnjs.cloudflare.com/ajax/libs/pdf.js/4.4.168/';

/** [name, page] for each chapter heading near the top of a page, for a PDF with no outline. A page naming two is a contents
 *  list, and the same one again is a running head. Same as Ebook.headings. */
const HEADING = /^(chapter (?:\d{1,3}|[ivxl]{1,7}|(?:twenty|thirty|forty|fifty)(?:[- ](?:one|two|three|four|five|six|seven|eight|nine))?|one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|thirteen|fourteen|fifteen|sixteen|seventeen|eighteen|nineteen)|prologue|introduction|preface|foreword|epilogue|afterword)(?![\p{L}\d])(.*)$/iu;
export function headings(pages) {
  const out = [];
  let last = '';
  pages.forEach((page, p) => {
    const found = page.split(/\r?\n/).map(l => l.replace(/\s+/g, ' ').trim()).filter(Boolean).flatMap((s, i) => {
      const m = s.length < 80 && /^\p{Lu}/u.test(s) && s.match(HEADING);
      // "Chapter 3: Home" and "Chapter 3 Home" are headings; "Chapter 3 shows that" and "Introduction to Law" are not.
      return m && (!m[2] || /^ ?[.:\u2013\u2014-]/.test(m[2]) || (/^chapter/i.test(s) && /^ \p{Lu}/u.test(m[2]) && !s.endsWith('.'))) ? [{ key: m[1].toLowerCase(), name: s, i }] : [];
    });
    if (new Set(found.map(f => f.key)).size !== 1 || found[0].i > 2 || found[0].key === last) return;
    last = found[0].key;
    out.push([found[0].name, p]);
  });
  return out;
}

/** { title, markdown } for a PDF: a "## " per top-level outline entry. With no outline, per chapter heading found on the
 *  pages, or ten pages at a time when there are none. Same as Ebook.swift. */
export async function pdfToMarkdown(buf, name = 'Untitled') {
  const lib = await import(PDFJS + 'pdf.min.mjs');
  lib.GlobalWorkerOptions.workerSrc = PDFJS + 'pdf.worker.min.mjs';
  const doc = await lib.getDocument({ data: buf }).promise, pages = doc.numPages;
  const title = (await doc.getMetadata().catch(() => null))?.info?.Title?.trim().replace(/^(.*Microsoft Word.*|untitled|chapter|book)$/i, '') || name.replace(/\.pdf$/i, '');
  const marks = [];
  const top = ((await doc.getOutline()) || []).flatMap(o => [o, ...(/^part /i.test(o.title) && o.items || [])]);   // "Part I" opens into its chapters, and keeps what it says before them
  for (const o of top) {
    try { const d = typeof o.dest === 'string' ? await doc.getDestination(o.dest) : o.dest; marks.push([o.title, await doc.getPageIndex(d[0])]); } catch {}
  }
  marks.sort((a, b) => a[1] - b[1]);
  const all = [];
  for (let p = 0; p < pages; p++) all.push((await (await doc.getPage(p + 1)).getTextContent()).items.map(i => i.str + (i.hasEOL ? '\n' : '')).join(''));
  if (marks.length < 2) {
    const found = headings(all);
    if (found.length >= 2) marks.splice(0, marks.length, ...(found[0][1] > 0 ? [['Opening', 0]] : []), ...found);   // what comes before the first one is kept
  }
  const parts = marks.length >= 2 ? marks.map(([t, s], i) => [t, s, i + 1 < marks.length ? marks[i + 1][1] : pages])
    : Array.from({ length: Math.ceil(pages / 10) }, (_, i) => [`Pages ${i * 10 + 1} to ${Math.min(i * 10 + 10, pages)}`, i * 10, Math.min(i * 10 + 10, pages)]);
  let md = `# ${title}\n`;
  const cleaned = clean(all);
  for (const [t, s, e] of parts) {
    const body = join(cleaned.slice(s, e));
    if (body.length >= 200 && !skips(t)) md += `\n## ${t}\n\n${body}\n`;
  }
  return { title, markdown: md };
}

/** Each page's lines without its running head, foot and page number, judged over the whole document. Two signs: the same
 *  line sits at the edge of a page one or two away, or its number climbs with the pages, like a page number does.
 *  "Chapter 3" on its own climbs too, so a heading word with a number is never dropped for that. Same as Ebook.clean. */
const ROMAN = 1e6;   // keeps "xviii" apart from 18: front matter has its own run, and it is short
const roman = s => /^(xl|l?x{0,3})(ix|iv|v?i{0,3})$/.test(s)
  ? ROMAN + [...s].map(c => ({ i: 1, v: 5, x: 10, l: 50 }[c])).reduce((t, v, i, a) => t + (v < (a[i + 1] || 0) ? -v : v), 0) : null;
export function clean(pages) {
  const lines = pages.map(p => p.split(/\r?\n/).map(l => l.replace(/\s+/g, ' ').trim()).filter(Boolean));
  const edges = lines.map(l => [...l.slice(0, 2), ...l.slice(2).slice(-2)]);
  const folios = (s, p) => {   // how far each number at either end of the line is from the page it is on
    if (s.length >= 80) return [];
    const a = s.match(/^[^\p{L}\d]*(\d{1,4})(?!\d)(.*)$/u), b = s.match(/^(?:.*\D)?(\d{1,4})[^\p{L}\d]*$/u);
    const c = s.match(/^([ivxl]{1,7}) (.*)$/), d = s.match(/^(.*) ([ivxl]{1,7})$/);   // front matter: "xviii Foreword"
    return [a && [+a[1], a[2]], b && [+b[1], b[0].slice(0, -b[1].length)], c && [roman(c[1]), c[2]], d && [roman(d[2]), d[1]]].filter(x => x && x[0] !== null)
      .filter(([, rest]) => !/^(chapter|part|section|book|unit|lesson|act|scene|day|week|appendix)$/.test(rest.toLowerCase().replace(/[^\p{L}\d]/gu, '')))   // "14 Chapter 2" is still a head
      .map(([n]) => n - p);
  };
  const climbs = new Map();
  edges.forEach((e, p) => { for (const o of new Set(e.flatMap(s => folios(s, p)))) climbs.set(o, (climbs.get(o) || 0) + 1); });
  const enough = Math.max(3, Math.floor(pages.length / 10)), same = edges.map(e => new Set(e.map(s => s.toLowerCase())));
  return lines.map((l, p) => l.filter((s, i) => {
    if ((i >= 2 && i < l.length - 2) || s.length >= 80) return true;
    return !([-2, -1, 1, 2].some(d => same[p + d]?.has(s.toLowerCase())) || folios(s, p).some(o => climbs.get(o) >= (o > ROMAN / 2 ? 3 : enough)) || /^[ivxl]{1,7}$/.test(s));
  }));
}

/** Printed pages as prose to listen to: a word broken over two lines is joined, and lines run on into paragraphs, across
 *  the page break too. Same as Ebook.reflow. */
export const reflow = pages => join(clean(pages));
function join(cleaned) {
  const kept = cleaned.flat();
  const widths = kept.map(s => s.length).sort((a, b) => a - b), full = widths[Math.floor(widths.length * 3 / 4)] || 0;
  const out = [];
  let open = false;
  for (const s of kept) {
    if (!open) out.push(s);
    else if (/\p{L}-$/u.test(out.at(-1)) && /^\p{Ll}/u.test(s)) out[out.length - 1] = out.at(-1).slice(0, -1) + s;
    else out[out.length - 1] += ' ' + s;
    open = !(s.length * 10 < full * 8 && /[.!?:"\u201D]$/.test(s));
  }
  return out.map(noHash).join('\n\n');
}
/** A "#" opening a paragraph would read as a chapter heading. */
const noHash = s => s.replace(/^[# ]+/, '');
/** Nobody listens to these. */
const skips = name => /^(cover|title page|half title|copyright( page)?|(brief |table of )?contents|contents in detail|index)$/i.test(name.trim());

/** Split text at paragraph breaks into pieces of at most `max` characters (a longer paragraph is cut hard). */
export function chunks(text, max = 24000) {
  const out = [''];
  for (const p of text.split(/\n\s*\n/)) {
    for (let i = 0; i < p.length || i === 0; i += max) {
      const piece = p.slice(i, i + max);
      if (out.at(-1).length + piece.length + 2 > max && out.at(-1)) out.push('');
      out[out.length - 1] += (out.at(-1) ? '\n\n' : '') + piece;
    }
  }
  return out.filter(Boolean);
}

/** The same "# Title / ## Chapter" Markdown with each chapter replaced by a summary from /api/summarize. */
export async function summarizeMarkdown(markdown, token, progress = () => {}) {
  const [head, ...secs] = markdown.split(/^## /m);
  let md = head;
  for (const [i, s] of secs.entries()) {
    const nl = s.indexOf('\n'), name = s.slice(0, nl).trim(), body = s.slice(nl + 1);
    progress(i + 1, secs.length, name);
    const sums = [];
    for (const piece of chunks(body)) {
      const r = await fetch('/api/summarize', { method: 'POST', headers: { authorization: `Bearer ${token}`, 'content-type': 'application/json' }, body: JSON.stringify({ text: piece, title: name }) });
      const out = await r.json().catch(() => ({}));
      if (!out.text) throw new Error(out.error || `Could not summarize ${name}.`);
      sums.push(out.text);
    }
    md += `## ${name}\n\n${sums.join('\n\n')}\n\n`;
  }
  return md.trimEnd() + '\n';
}
