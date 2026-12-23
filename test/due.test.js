import assert from 'node:assert/strict';
import { dueCalendar } from '../web/due.js';

const now = new Date('2026-12-22T10:20:30.456Z');
const lines = dueCalendar({ id: 'r1', title: 'Sun, Moon; Stars' }, '2027-01-05', now).split('\r\n');
assert.equal(lines[0], 'BEGIN:VCALENDAR'); assert.equal(lines.at(-2), 'END:VCALENDAR'); assert.equal(lines.at(-1), '');
assert.ok(lines.includes('DTSTART;VALUE=DATE:20270105'));
assert.ok(lines.includes('DTSTAMP:20261222T102030Z'));
assert.ok(lines.includes('UID:due-r1@kernel.jaybulb.com'));
assert.ok(lines.includes('SUMMARY:Due back: Sun\\, Moon\\; Stars'));   // commas and semicolons are escaped
// A long title is folded, and unfolds to itself.
const title = 'A very long book title '.repeat(8).trim(), long = dueCalendar({ id: 'r2', title }, '2027-01-05', now);
assert.ok(long.split('\r\n').every(l => l.length <= 75));
assert.ok(long.replace(/\r\n /g, '').includes(`SUMMARY:Due back: ${title}\r\n`));
console.log('due ok');
