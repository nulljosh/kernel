// A whole book: every place, search and highlight counts the same lines the player shows.
import test from 'node:test';
import assert from 'node:assert/strict';
import { findLine } from '../web/search.js';
import { kindleMarks } from '../web/kindle.js';
import { passages } from '../web/lines.js';
import { excerpt } from '../functions/api/ask.js';

const long = Array.from({ length: 30 }, (_, i) => `Sentence number ${i} fills the paragraph with a fair few words.`).join(' ');
const md = `# Book\n\n## One\n\n${long}\n\nThe needle is here.\n\n## Two\n\nMore text.`;

test('search finds the passage the player shows', () => {
  const f = findLine(md, 'needle', true);
  assert.equal(passages(`## One\n\n${long}\n\nThe needle is here.`)[f.line].line, 'The needle is here.');
  assert.ok(f.line > findLine(md, 'needle').line);
});
test('Kindle lines become highlights in the chapter that holds them, once', () => {
  assert.deepEqual(kindleMarks(md, ['More text.', 'The needle is here.', 'old'], [{ ch: 0, text: 'old' }]), [{ ch: 1, text: 'More text.' }, { ch: 0, text: 'The needle is here.' }]);
});
test('a question about the end of a long chapter gets that part', () => {
  const chapter = `${`${long}\n\n`.repeat(30)}Hannibal crossed the mountains with elephants.\n\n${`${long}\n\n`.repeat(5)}`;
  const out = excerpt(chapter, 'How did Hannibal cross?');
  assert.ok(out.part && out.text.length <= 12000 && out.text.includes('elephants'));
  assert.deepEqual(excerpt('Short.', 'Why?'), { text: 'Short.', part: false });
});
