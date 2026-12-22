// node --test: a library's calendar file becomes the books on loan and the day each is due.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { parseLoans } from '../web/loans.js';

const ics = (...events) => ['BEGIN:VCALENDAR', 'VERSION:2.0', ...events.flatMap(e => ['BEGIN:VEVENT', ...e, 'END:VEVENT']), 'END:VCALENDAR', ''].join('\r\n');

test('parseLoans lists the loans, soonest due first', () => {
  assert.deepEqual(parseLoans(ics(
    ['SUMMARY:Deep Work', 'DTSTART;VALUE=DATE:20270115', 'DTEND;VALUE=DATE:20270116'],
    ['DTSTART;TZID="America/Vancouver":20270103T235900', 'SUMMARY;LANGUAGE=en:Sapiens: A Brief History'],
  )), [{ title: 'Sapiens: A Brief History', due: '2027-01-03' }, { title: 'Deep Work', due: '2027-01-15' }]);
});

test('folded lines, escapes and reminders are handled', () => {
  assert.deepEqual(parseLoans(ics(
    ['BEGIN:VALARM', 'SUMMARY:Reminder', 'END:VALARM', 'SUMMARY:Guns\\, Germs', '  and Steel', 'DTSTART:20270201'],
  )), [{ title: 'Guns, Germs and Steel', due: '2027-02-01' }]);
});

test('a UTC time is the day it falls on here', () => {
  const due = new Date(Date.UTC(2027, 0, 4, 7, 59)).toLocaleDateString('en-CA');
  assert.equal(parseLoans(ics(['SUMMARY:Dune', 'DTSTART:20270104T075900Z']))[0].due, due);
});

test('nothing on loan is an empty list, events without a name or day are skipped, other files are refused', () => {
  assert.deepEqual(parseLoans(ics()), []);
  assert.deepEqual(parseLoans(ics(['SUMMARY:No day'], ['DTSTART:20270101'])), []);
  assert.throws(() => parseLoans('Title,Author\n1,2'), /not a calendar file/);
});
