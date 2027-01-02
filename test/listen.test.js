// node --test — the listen player and its helpers, driven by a fake synth so the
// sequencing bugs the user hit (restarted lines, a gap at every chapter, no pause while
// loading) fail here before they reach a browser.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { passages, jumpLine, coverCandidates, chapters, blocks, chunk, pickVoices, voicePair, matchCover, progress, createPlayer, shareUrl } from '../web/listen.js';

const MD = '# Book\n\n## One\n\nFirst para.\nstill first.\n\n- a\n- b\n\n## Two\n\nSecond.';

test('chapters split on ## and fall back to one chapter', () => {
  assert.deepEqual(chapters(MD).map(c => c.title), ['One', 'Two']);
  assert.deepEqual(chapters('just text').map(c => c.title), ['Whole book']);
  assert.deepEqual(chapters(''), []);
  assert.deepEqual(chapters('# Book\n\n# Intro\n\ntext\n\n# Two\n\nmore').map(c => c.title), ['Intro', 'Two'], 'H1 chapters, title dropped');
  assert.deepEqual(chapters('# Only\n\ntext').map(c => c.title), ['Only']);
  assert.deepEqual(chapters('# Book\n\n# One\n\n## Sub a\n\nx\n\n## Sub b\n\n# Two\n\ny').map(c => c.title), ['One', 'Two'], 'H1 chapters beat H2 subsections');
});

test('blocks: paragraphs join, list items stay separate, rules drop', () => {
  assert.deepEqual(blocks('## One\n\nFirst para.\nstill first.\n\n---\n\n- a\n- b\n\nTail.').map(b => b.line),
    ['One', 'First para. still first.', 'a', 'b', 'Tail.']);
  assert.equal(blocks('- **a**')[0].md, '- **a**');
});

test('chunk never cuts a word in half and loses nothing', () => {
  for (const line of ['extraordinary '.repeat(60).trim(), 'a long clause of words, '.repeat(40).trim()]) {
    const c = chunk(line);
    assert.ok(c.length > 1 && c.every(x => x.text.length <= 200));
    assert.equal(c.map(x => x.text).join(''), line);
    for (const x of c) { assert.equal(line.slice(x.offset, x.offset + x.text.length), x.text); assert.ok(!/\w$/.test(x.text) || x === c.at(-1)); }
  }
});

test('chunk keeps offsets and caps length', () => {
  const c = chunk('One two. Three four! ' + 'x'.repeat(450));
  assert.deepEqual(c.slice(0, 2), [{ text: 'One two.', offset: 0 }, { text: 'Three four!', offset: 9 }]);
  assert.equal(c.length, 5);
  assert.equal(c[2].offset, 21);
  assert.equal(c[3].offset, 221);
});

test('pickVoices: same language, local first, capped at six, preferred kept', () => {
  const all = [...Array(20)].map((_, i) => ({ name: 'v' + i, lang: i % 3 ? 'en-US' : 'fr-FR', localService: i > 10 }));
  const l = pickVoices(all, 'en-CA', 'v1');
  assert.equal(l.length, 7);
  assert.ok(l.every(v => v.lang === 'en-US'));
  assert.ok(l[0].localService);
  assert.ok(l.some(v => v.name === 'v1'));
  assert.equal(pickVoices([{ name: 'x', lang: 'de' }], 'en').length, 1, 'no match = whatever exists');
  const [a, b] = voicePair(l, 'v1');
  assert.equal(a.name, 'v1'); assert.notEqual(b, a);
});

test('pickVoices: a downloaded better voice comes first and is never past the cap', () => {
  const v = (name, more = {}) => ({ name, lang: 'en-US', localService: true, ...more });
  const plain = [...Array(8)].map((_, i) => v('v' + i, { default: i === 0 }));
  assert.deepEqual(pickVoices([...plain, v('Zoe (Enhanced)'), v('Ava (Premium)')], 'en-US').slice(0, 3).map(x => x.name),
    ['Ava (Premium)', 'Zoe (Enhanced)', 'v0']);
  const best = v('Ava', { voiceURI: 'com.apple.voice.premium.en-US.Ava' });
  const l = pickVoices([v('Ava', { voiceURI: 'com.apple.voice.compact.en-US.Ava' }), ...plain, best], 'en-US');
  assert.equal(l[0], best, 'two of one name: the better one is kept');
  assert.equal(l.filter(x => x.name === 'Ava').length, 1);
  assert.equal(pickVoices([v('Cloud (Premium)', { localService: false }), ...plain], 'en-US')[0].name, 'v0', 'on the device still beats quality');
});

test('pickVoices: a downloaded Premium or Enhanced voice comes before the plain default', () => {
  const v = (name, voiceURI, more) => ({ name, voiceURI, lang: 'en-US', localService: true, ...more });
  const all = [
    v('Samantha', 'com.apple.voice.compact.en-US.Samantha', { default: true }),
    v('Zoe', 'com.apple.voice.compact.en-US.Zoe'),
    v('Evan (Enhanced)', 'Evan (Enhanced)'),
    v('Zoe', 'com.apple.voice.premium.en-US.Zoe'),
  ];
  const l = pickVoices(all, 'en-US');
  assert.deepEqual(l.map(x => x.name), ['Zoe', 'Evan (Enhanced)', 'Samantha']);
  assert.equal(l[0].voiceURI, 'com.apple.voice.premium.en-US.Zoe', 'the better of two with one name');
});

test('matchCover: exact, prefix, then contains', () => {
  const books = [{ title: 'Adult Autism Essentials', cover: 'x' }, { title: 'AI in Business', cover: 'y' }, { title: 'No Cover' }];
  assert.equal(matchCover('Adult Autism', books), 'x');
  assert.equal(matchCover('ai in business', books), 'y');
  assert.equal(matchCover('Business', books), 'y');
  assert.equal(matchCover('No Cover', books), null);
  assert.equal(matchCover('', books), null);
});

test('progress weights chapters equally', () => {
  assert.equal(progress(0, 0, 10, 4), 0);
  assert.equal(progress(1, 5, 10, 4), 0.375);
  assert.equal(progress(3, 10, 10, 4), 1);
  assert.equal(progress(0, 0, 0, 0), 0);
});

test('shareUrl', () => assert.equal(shareUrl('https://x.y', 'abc'), 'https://x.y/share.html?t=abc'));

// ---- player against a fake synth ----
function fakeSynth() {
  const s = { spoken: [], queue: [], cancels: 0 };
  s.cancel = () => { s.cancels++; const q = s.queue.splice(0); q.forEach(u => u.onerror?.({ error: 'interrupted' })); };
  s.speak = u => { s.queue.push(u); s.spoken.push(u.text); };
  // finish the current utterance, like the browser firing `end`
  s.finish = () => { const u = s.queue.shift(); u?.onend?.(); };
  s.drain = async () => { while (s.queue.length) { s.finish(); await tick(); } };
  return s;
}
const tick = () => new Promise(r => setTimeout(r, 0));
class Utterance { constructor(t) { this.text = t; } }
const scripts = { 0: [{ host: 'A', line: 'Hello there.' }, { host: 'B', line: 'Why?' }], 1: [{ host: 'A', line: 'Chapter two.' }] };

function make(synth, extra = {}) {
  const calls = [], lines = [];
  const p = createPlayer({
    synth, Utterance, count: () => 2, voices: () => [null, null], rate: () => 1,
    scriptFor: async i => { calls.push(i); await tick(); return scripts[i]; },
    onLine: i => lines.push(i), ...extra,
  });
  return { p, calls, lines };
}

test('plays every line once, in order, across the chapter boundary without a refetch gap', async () => {
  const synth = fakeSynth();
  const done = [];
  const { p, calls, lines } = make(synth, { onDone: w => done.push(w) });
  await p.play(0, 0);
  assert.deepEqual(calls, [0, 1], 'chapter 1 is prefetched while chapter 0 plays');
  await synth.drain();
  assert.deepEqual(synth.spoken, ['Hello there.', 'Why?', 'Chapter two.']);
  assert.deepEqual(lines, [0, 1, 0]);
  assert.deepEqual(calls, [0, 1], 'the prefetched script was reused, not fetched again');
  assert.deepEqual(done, ['end']);
  assert.equal(p.playing, false);
});

test('a stale chapter never speaks after stop() or a new play()', async () => {
  const synth = fakeSynth();
  const { p } = make(synth);
  const first = p.play(0, 0);
  p.stop();               // pause while still "Loading…"
  await first;
  assert.equal(synth.spoken.length, 0, 'nothing queued from the cancelled play');
  assert.equal(p.playing, false);
  await p.play(1, 0);
  await synth.drain();
  assert.deepEqual(synth.spoken, ['Chapter two.']);
});

test('resume from a saved line skips what was already heard', async () => {
  const synth = fakeSynth();
  const { p } = make(synth);
  await p.play(0, 1);
  await synth.drain();
  assert.deepEqual(synth.spoken, ['Why?', 'Chapter two.']);
});

test('non-cancel utterance errors move on instead of stalling', async () => {
  const synth = fakeSynth();
  const { p } = make(synth);
  await p.play(0, 0);
  synth.queue.shift().onerror({ error: 'synthesis-failed' });
  await tick();
  assert.deepEqual(synth.spoken, ['Hello there.', 'Why?']);
  assert.equal(p.line, 1);
});

test('empty script ends cleanly', async () => {
  const synth = fakeSynth();
  const done = [];
  const p = createPlayer({ synth, Utterance, count: () => 1, voices: () => [null, null], rate: () => 1,
    scriptFor: async () => [{ host: 'A', line: '   ' }], onDone: w => done.push(w) });
  await p.play(0, 0);
  assert.deepEqual(done, ['empty']);
  assert.equal(synth.spoken.length, 0);
});

test('coverCandidates: work cover, then isbn, then edition, none when empty', () => {
  const c = coverCandidates({ cover_i: 5, isbn: ['1', '2'], edition_key: ['OL1M'] });
  assert.deepEqual(c, ['https://covers.openlibrary.org/b/id/5-M.jpg',
    'https://covers.openlibrary.org/b/isbn/1-M.jpg?default=false', 'https://covers.openlibrary.org/b/isbn/2-M.jpg?default=false',
    'https://covers.openlibrary.org/b/olid/OL1M-M.jpg?default=false']);
  assert.deepEqual(coverCandidates(null), []);
  assert.deepEqual(coverCandidates({}), []);
});

import { minutes } from '../web/listen.js';
assert.equal(minutes(''), 1);
assert.equal(minutes('x'.repeat(1100 * 7)), 7);
console.log('minutes ok');
import { duration } from '../web/listen.js';
assert.equal(duration(45), '45 min'); assert.equal(duration(261), '4 hr 21 min'); assert.equal(duration(120), '2 hr');
console.log('duration ok');

test('findLine finds the chapter and line that hold the words, any case', async () => {
  const { findLine } = await import('../web/search.js');
  const md = '# Book\n\n## One\n\nFirst para.\n\n- A list item about Ideas.\n\n## Two\n\nThe kernel of it all.';
  assert.deepEqual(findLine(md, 'IDEAS'), { ch: 0, line: 2, title: 'One', text: 'A list item about Ideas.' });
  assert.equal(findLine(md, 'kernel').ch, 1);
  assert.equal(findLine(md, 'nowhere'), null);
  assert.equal(findLine(md, '  '), null);
});

test('passages cuts a long paragraph at sentence ends, and leaves short ones alone', () => {
  const s = 'A sentence of a fair length, to add up to a passage worth cutting somewhere. ';
  const out = passages(`## One\n\nShort.\n\n${s.repeat(12).trim()}`);
  assert.deepEqual(out.slice(0, 2).map(l => l.line), ['One', 'Short.']);
  assert.ok(out.length > 4 && out.slice(2).every(l => l.line.length <= 400 && l.line.endsWith('.')));
  assert.equal(out.slice(2).map(l => l.line).join(' '), s.repeat(12).trim());
});

test('jumpLine moves by length and stops at the ends', () => {
  const sizes = [100, 300, 300, 300];
  assert.equal(jumpLine(sizes, 1, 550), 3); assert.equal(jumpLine(sizes, 0, 9999), 3);
  assert.equal(jumpLine(sizes, 3, -275), 2); assert.equal(jumpLine(sizes, 0, -275), 0);
});
