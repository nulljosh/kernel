// The open voice's queue, driven by a fake worker: the line being waited for comes first, and a failure never stalls the book.
import test from 'node:test';
import assert from 'node:assert/strict';
import { createOpenVoice, wordTimes } from '../web/openvoice.js';

function fake() {
  const w = { asked: [], made: 0, postMessage: t => w.asked.push(t), terminate() {} };
  w.answer = () => w.onmessage({ data: { wav: new Blob(['x']), seconds: 2 } });
  return { w, voice: createOpenVoice(() => { w.made++; return w; }) };
}

test('wordTimes places each word by where it starts', () => {
  assert.deepEqual(wordTimes('One two.', 2), [{ i: 0, n: 3, t: 0 }, { i: 4, n: 4, t: 1 }]);
});

test('makes one line at a time and has the next one ready', async () => {
  const { w, voice } = fake();
  const a = voice.speak('a', ['b', 'c']);
  assert.deepEqual(w.asked, ['a']);
  w.answer();
  assert.equal((await a).words.length, 1);
  assert.deepEqual(w.asked, ['a', 'b']);
  w.answer();
  await voice.speak('b', ['c']);
  assert.deepEqual(w.asked, ['a', 'b', 'c'], 'b was ready, not made again');
  assert.equal(w.made, 1);
});

test('a jump drops the lines that were waiting', async () => {
  const { w, voice } = fake();
  voice.speak('a', ['b', 'c']);
  const x = voice.speak('x', ['y']);
  w.answer();
  assert.deepEqual(w.asked, ['a', 'x']);
  w.answer();
  assert.ok((await x).url);
});

test('slow once three lines take longer to make than to play, whatever one odd line did', () => {
  const { w, voice } = fake();
  const made = (text, took) => { voice.speak(text); w.onmessage({ data: { wav: new Blob(['x']), seconds: 2, took } }); };
  made('a', 900); made('b', 1.2);
  assert.equal(voice.slow(), false, 'too early to say');
  made('c', 1.2);
  assert.equal(voice.slow(), false, 'one line held up does not count');
  assert.equal(voice.slow(2), true, 'at double speed it cannot keep up');
  made('d', 5); made('e', 5);
  assert.equal(voice.slow(), true);
  voice.retry();
  assert.equal(voice.slow(), false);
});

test('a failed line is null, and is tried again when asked for', async () => {
  const { w, voice } = fake();
  const a = voice.speak('a');
  w.onmessage({ data: { error: 'no' } });
  assert.equal(await a, null);
  const again = voice.speak('a');
  w.onerror();
  assert.equal(await again, null);
  const third = voice.speak('a');
  assert.equal(w.made, 2, 'a worker that did not load is started again');
  w.answer();
  assert.ok((await third).url);
});
