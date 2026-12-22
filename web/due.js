// A borrowed book's due date as an iCalendar file (RFC 5545): one all-day event, with a reminder at 9 the morning
// before. `due` is "YYYY-MM-DD". The UID is the row's id, so a renewed date can replace the old event.
const esc = s => s.replace(/[\\;,]/g, '\\$&').replace(/\s*\n\s*/g, '\\n');

export function dueCalendar({ id, title }, due, now = new Date()) {
  const summary = `SUMMARY:${esc(`Due back: ${title}`)}`.replace(/.{60}(?=.)/gu, '$&\r\n ');   // long lines are folded
  return ['BEGIN:VCALENDAR', 'VERSION:2.0', 'PRODID:-//Kernel//Due dates//EN', 'BEGIN:VEVENT',
    `UID:due-${id}@kernel.jaybulb.com`, `DTSTAMP:${now.toISOString().replace(/[-:]|\.\d+/g, '')}`,
    `DTSTART;VALUE=DATE:${due.replace(/-/g, '')}`, summary, 'TRANSP:TRANSPARENT',
    'BEGIN:VALARM', 'ACTION:DISPLAY', 'DESCRIPTION:Library book due tomorrow', 'TRIGGER:-PT15H', 'END:VALARM',
    'END:VEVENT', 'END:VCALENDAR', ''].join('\r\n');
}
