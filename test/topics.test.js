import assert from 'node:assert/strict';
import { topicsOf, shelfTopics, inProgress, keeps } from '../topics.js';

assert.deepEqual(topicsOf('AI Investing for Dummies'), ['AI and tech', 'Money']);
assert.deepEqual(topicsOf('Calculus For Dummies'), ['Science and math']);
assert.deepEqual(topicsOf('Apple: The First 50 Years'), ['AI and tech', 'Lives and history']);
assert.deepEqual(topicsOf('Fiend'), []);
assert.deepEqual(topicsOf('Said Daily'), []);                       // "ai" only as a whole word
assert.deepEqual(shelfTopics(['How AI Thinks', 'AI in Business', 'Fiend', 'Calculus For Dummies']), ['AI and tech']);
// A finished book leaves Currently playing, In progress and Not started.
const row = (title, ch, finished) => ({ title, updated_at: 'v', listen: { for: 'v', pos: { ch, line: 0 } }, notes: finished ? { finished: '2026-12-13' } : null });
const all = [row('A', 3), row('B', 3, true), row('C', 0), row('D', 0, true)], kept = show => all.filter(r => keeps(show, r)).map(r => r.title).join('');
assert.deepEqual(['started', 'new', 'finished', 'all'].map(kept), ['A', 'C', 'BD', 'ABCD']);
assert.equal(inProgress({ title: 'E', updated_at: 'v2', listen: { for: 'v1', pos: { ch: 3 } } }), false);   // the text changed since
console.log('topics ok');
