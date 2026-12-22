// Books on loan from a library, from the calendar file (.ics) of due dates some library sites give you.
// Read in the browser and kept in this browser only; nothing goes to Kernel's server.

/** The file's loans, soonest due first: [{ title, due: 'YYYY-MM-DD' }]. An event's name is the book, its start the day it is due. */
export function parseLoans(text) {
  if (!/^\uFEFF?BEGIN:VCALENDAR/i.test(text)) throw new Error('That is not a calendar file (.ics).');
  const out = [];
  const events = text.replace(/\r\n?/g, '\n').replace(/\n[ \t]/g, '')   // long lines are folded onto the next one
    .match(/^BEGIN:VEVENT$[\s\S]*?^END:VEVENT$/gim) || [];
  for (const e of events) {
    const own = e.replace(/^BEGIN:VALARM$[\s\S]*?^END:VALARM$/gim, '');   // a reminder can carry a name of its own
    const get = name => (own.match(new RegExp(`^${name}(?:;(?:"[^"\\n]*"|[^":\\n])*)?:(.*)$`, 'im'))?.[1] ?? '').trim();
    const title = get('SUMMARY').replace(/\\(.)/g, (_, c) => /n/i.test(c) ? ' ' : c).trim();
    const d = get('DTSTART').match(/^(\d{4})(\d\d)(\d\d)(?:T(\d\d)(\d\d)(\d\d)(Z)?)?$/);
    if (!title || !d) continue;
    const [, y, m, day, h, min, s, utc] = d;
    // A UTC time is the day it falls on here; a plain date or a local time already names its day.
    out.push({ title, due: utc ? new Date(Date.UTC(y, m - 1, day, h, min, s)).toLocaleDateString('en-CA') : `${y}-${m}-${day}` });
  }
  return out.sort((a, b) => a.due.localeCompare(b.due));
}
