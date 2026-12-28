// Browse by topic: a book's topics from its title, on the device. The keyword list below is plain JSON; scripts/build.py
// copies it into the apps as topics.json for Topics.swift. A book can sit in more than one topic.
// ponytail: title only; read the opening text too if titles leave too many books out.
const TOPICS = {
  "AI and tech": ["ai", "artificial intelligence", "machine learning", "agentic", "computer", "computing", "software", "programming", "code", "coding", "hackers?", "system design", "apple", "macos", "iphone", "internet", "tech", "technology", "video games?", "game design", "data"],
  "Money": ["money", "invest\\w*", "econom\\w*", "financ\\w*", "trading", "stocks?", "markets?", "budget\\w*", "tax\\w*", "debt", "wealth", "accounting", "business"],
  "Health": ["health\\w*", "exercise", "fitness", "diet", "nutrition", "sleep", "ibs", "sobriety", "sober", "medical", "medicine", "autism", "adhd", "anxiety"],
  "Science and math": ["science", "physics", "statistics", "biology", "chemistry", "math\\w*", "calculus", "algebra", "pre-calculus", "universe", "evolution"],
  "Lives and history": ["history", "biography", "becoming", "life of", "first \\d+ years", "memoir", "brothers", "optimist", "contrarian", "steve jobs"]
};

const RE = Object.fromEntries(Object.entries(TOPICS).map(([t, ks]) => [t, new RegExp(`\\b(?:${ks.join('|')})\\b`, 'i')]));
export const topicsOf = title => Object.keys(RE).filter(t => RE[t].test(title || ''));
// Where you are with a book. One rule for the list, Resume and the Show filter; the same as SummaryEntry in Book.swift.
const begun = r => !!(r.listen && r.listen.for === r.updated_at && r.listen.pos && (r.listen.pos.ch || r.listen.pos.line));
/** Partway through: a saved place, and not marked finished. */
export const inProgress = r => begun(r) && !r.notes?.finished;
/** Whether a row stays under a Show filter: all, started, new, finished, partial (you said chapters are missing), due (borrowed, with a day to give it back) or "topic:<name>". */
export const keeps = (show, r) => show === 'started' ? inProgress(r) : show === 'new' ? !begun(r) && !r.notes?.finished
  : show === 'finished' ? !!r.notes?.finished : show === 'partial' ? !!r.notes?.partial : show === 'due' ? !!r.notes?.due : show.startsWith('topic:') ? topicsOf(r.title).includes(show.slice(6)) : true;
/** The chapters a partly added book lacks, one a line in its notes under "missing". Same as SummaryEntry.missing in Book.swift. */
export const missingChapters = r => r?.notes?.partial ? (r.notes.missing || '').split('\n').map(s => s.trim()).filter(Boolean) : [];
/** The topics two books or more share, in the list's own order. */
export const shelfTopics = titles => Object.keys(RE).filter(t => titles.filter(x => RE[t].test(x || '')).length >= 2);
/** The filters worth offering, each with its count: [value, name, count]. One that holds nothing, or every book, says nothing new. */
export const shelfFilters = rows => [['all', 'All books'], ['started', 'In progress'], ['new', 'Not started'], ['finished', 'Finished'], ['partial', 'Partly added'], ['due', 'Checked out'],
  ...shelfTopics(rows.map(r => r.title)).map(t => ['topic:' + t, t])]
  .map(([v, name]) => [v, name, rows.filter(r => keeps(v, r)).length]).filter(([v, , n]) => v === 'all' || (n && n < rows.length));
