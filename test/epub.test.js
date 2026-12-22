// node --test: an EPUB built here (stored and deflated entries) comes back as chapters in reading order.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { deflateRawSync } from 'node:zlib';
import { clean, epubToMarkdown, headings, reflow, section, unspoken } from '../web/epub.js';

function zip(entries) {   // a minimal zip writer for the test: [name, string, deflate?]
  const parts = [], dir = []; let off = 0;
  for (const [name, body, deflate] of entries) {
    const raw = Buffer.from(body), data = deflate ? deflateRawSync(raw) : raw, n = Buffer.from(name);
    const h = Buffer.alloc(30); h.writeUInt32LE(0x04034b50, 0); h.writeUInt16LE(deflate ? 8 : 0, 8); h.writeUInt32LE(data.length, 18); h.writeUInt32LE(raw.length, 22); h.writeUInt16LE(n.length, 26);
    const c = Buffer.alloc(46); c.writeUInt32LE(0x02014b50, 0); c.writeUInt16LE(deflate ? 8 : 0, 10); c.writeUInt32LE(data.length, 20); c.writeUInt32LE(raw.length, 24); c.writeUInt16LE(n.length, 28); c.writeUInt32LE(off, 42);
    parts.push(h, n, data); dir.push(c, n); off += 30 + n.length + data.length;
  }
  const d = Buffer.concat(dir), e = Buffer.alloc(22); e.writeUInt32LE(0x06054b50, 0); e.writeUInt16LE(entries.length, 10); e.writeUInt32LE(d.length, 12); e.writeUInt32LE(off, 16);
  return Buffer.concat([...parts, d, e]);
}
const long = 'This paragraph is long enough to count as a real section of the book, with plenty of words in it. '.repeat(3);

test('section takes the heading as the title and keeps paragraphs and list items', () => {
  assert.deepEqual(section('<html><body><h2>One &amp; Two</h2><p>First <em>para</em>.</p><ul><li>Item</li></ul></body></html>'), { title: 'One & Two', text: 'First para.\n\n- Item' });
});

test('a contents list and a copyright page are not read out, a chapter with a few links is', () => {
  const says = x => unspoken(x, section(x));
  assert.ok(says(`<body><h1>My Book</h1><ol>${'<li><a href="a.xhtml#b">A chapter with a long name</a></li>'.repeat(20)}</ol></body>`));
  assert.ok(says(`<body><p>${long}</p><p>Copyright © 2025. All rights reserved.</p></body>`));
  assert.ok(!says(`<body><h1>One</h1><p>${long}<a href="n.xhtml">See note 1</a></p></body>`));
});

test('epubToMarkdown follows the spine and skips the cover', async () => {
  const buf = zip([
    ['mimetype', 'application/epub+zip'],
    ['META-INF/container.xml', '<container><rootfiles><rootfile full-path="OEBPS/content.opf"/></rootfiles></container>', true],
    ['OEBPS/content.opf', '<package><metadata><dc:title>My Book</dc:title></metadata><manifest><item id="c" href="cover.xhtml"/><item id="b" href="two.xhtml"/><item id="a" href="one.xhtml"/></manifest><spine><itemref idref="c"/><itemref idref="a"/><itemref idref="b"/></spine></package>', true],
    ['OEBPS/cover.xhtml', '<body><p>Cover</p></body>', true],
    ['OEBPS/one.xhtml', `<body><h1>Start</h1><p>${long}</p></body>`, true],
    ['OEBPS/two.xhtml', `<body><p>${long}</p></body>`],
  ]);
  const { title, markdown } = await epubToMarkdown(buf);
  assert.equal(title, 'My Book');
  assert.match(markdown, /^# My Book\n\n## Start\n\nThis paragraph/);
  assert.match(markdown, /\n## Section 1\n\nThis paragraph/);
  assert.doesNotMatch(markdown, /Cover/);
});

test('chunks splits at paragraphs and never goes over the cap', async () => {
  const { chunks } = await import('../web/epub.js');
  const text = Array.from({ length: 50 }, (_, i) => `Paragraph ${i} `.repeat(20)).join('\n\n');
  const out = chunks(text, 1000);
  assert.ok(out.length > 1 && out.every(c => c.length <= 1000));
  assert.equal(out.join('\n\n').replace(/\s+/g, ''), text.replace(/\s+/g, ''));
  assert.ok(chunks('x'.repeat(2500), 1000).every(c => c.length <= 1000));
});

// The same pages and answer as testHeadings in KernelTests.swift.
test('headings finds chapters, not contents lists, running heads or sentences', () => {
  assert.deepEqual(headings([
    'Contents\nChapter 1: Home 3\nChapter 2: Away 9',
    'Introduction\nWhy this book.',
    'CHAPTER ONE\nIt began.',
    'Chapter One\nand went on.',
    'Chapter 3 shows how this ends.\nMore.',
    '12\nChapter 2 Away\nThen it ended.',
    'Some text\nmore text\nand more\nChapter 9',
  ]), [['Introduction', 1], ['CHAPTER ONE', 2], ['Chapter 2 Away', 5]]);
});

// The same pages and answer as testReflow in KernelTests.swift.
test('reflow drops running heads and page numbers, mends hyphens and joins across pages', () => {
  const page = (n, body) => `${n} THE BOOK\n${body}`;
  const out = reflow([
    page(1, 'The first line of the page runs the full width here\nand the second one ends with a bro-\nken word. Short end.'),
    page(2, '# not a heading, only a note that runs the full width\nand this sentence carries on over the page to the next'),
    page(3, 'one, where it stops.\n3'),
  ]);
  assert.equal(out, 'The first line of the page runs the full width here and the second one ends with a broken word. Short end.\n\nnot a heading, only a note that runs the full width and this sentence carries on over the page to the next one, where it stops.');
});

test('clean judges heads over the whole document and leaves real text alone', () => {
  const body = 'This line of body text runs the full width of a page\nand so does the second line of body text on this page';
  // chapter headings that climb with the pages stay
  const heads = reflow(['Chapter 1', 'Chapter 2', 'Chapter 3'].map(h => `${h}\n${body}`));
  for (const h of ['Chapter 1', 'Chapter 2', 'Chapter 3']) assert.ok(heads.includes(h), h);
  // a year alone on a line is not a page number
  assert.ok(reflow([`${body}\nin the spring of the year`, `1945.\n${body}`, body + ' x']).includes('1945.'));
  // left and right pages carry different heads, four pages in all
  const out = reflow([12, 13, 14, 15].map(n => `${n % 2 ? `THE CHAPTER ${n}` : `${n} THE BOOK`}\n${body}`));
  assert.ok(!/THE (CHAPTER|BOOK)|1[2-5]/.test(out), out);
  // a page number beside "Chapter 2" is a head, on every page it sits on
  assert.ok(!/Chapter 2/.test(reflow([14, 15, 16, 17].map(n => `${n % 2 ? `Objects ${n}` : `${n} Chapter 2`}\n${body}`))));
  // front matter: roman numerals climb too, and a sentence that opens with one stays
  const front = reflow([14, 15, 16, 17].map((n, i) => `${['xiv Foreword', 'Foreword xv', 'xvi Foreword', 'Foreword xvii'][i]}\n${body} ${n}a`));
  assert.ok(!/Foreword|xv/.test(front), front);
  assert.ok(reflow([`i am the first line\n${body}`, `${body} b`, `${body} c`]).includes('i am the first line'));
  // "Exercises" once a chapter is a heading, not a head
  assert.equal(clean(Array.from({ length: 30 }, (_, i) => `${i % 10 ? 'x' + i : 'Exercises'}\n${body} ${'abcdefghijklmnopqrstuvwxyzABCDEF'[i]}`)).flat().filter(l => l === 'Exercises').length, 3);
});
