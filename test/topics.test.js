import assert from 'node:assert/strict';
import { topicsOf, shelfTopics, shelfFilters, inProgress, keeps, missingChapters } from '../web/topics.js';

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
// The filter row: counts, and nothing that is empty or the whole shelf.
assert.deepEqual(shelfFilters(all).map(f => f.join(' ')), ['all All books 4', 'started In progress 1', 'new Not started 1', 'finished Finished 2']);
assert.deepEqual(shelfFilters([row('How AI Thinks', 0), row('AI in Business', 0), row('Fiend', 0)]).map(f => f[0] + f[2]), ['all3', 'topic:AI and tech2']);
// A book with chapters missing is found under Partly added, and stays wherever else it was.
const some = [{ ...row('A', 3), notes: { partial: '1' } }, row('B', 0)];
assert.deepEqual(shelfFilters(some).map(f => f.join(' ')), ['all All books 2', 'started In progress 1', 'new Not started 1', 'partial Partly added 1']);
assert.deepEqual(some.filter(r => keeps('partial', r)).map(r => r.title), ['A']);
// A borrowed book with a day it is due back is found under Checked out.
const lent = [{ ...row('A', 3), notes: { due: '2027-01-05' } }, row('B', 0)];
assert.deepEqual(shelfFilters(lent).map(f => f.join(' ')), ['all All books 2', 'started In progress 1', 'new Not started 1', 'due Checked out 1']);
assert.deepEqual(lent.filter(r => keeps('due', r)).map(r => r.title), ['A']);
assert.deepEqual(missingChapters({ notes: { partial: '1', missing: 'Chapter 2: Two\n\n Chapter 3 ' } }), ['Chapter 2: Two', 'Chapter 3']);
assert.deepEqual(missingChapters({ notes: { missing: 'Chapter 2' } }), []);   // you said all chapters are here
console.log('topics ok');
