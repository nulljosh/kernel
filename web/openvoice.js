// The open voice for whole books: Kokoro (Apache 2.0) run in this browser by openvoice-worker.js, so a book costs nothing
// to read and its text never leaves the device. The model is fetched the first time it is asked to speak.

// Kokoro gives no word times, so each word is placed by how far into the text it starts.
export const wordTimes = (text, seconds) => [...text.matchAll(/\S+/g)].map(m => ({ i: m.index, n: m[0].length, t: seconds * m.index / text.length }));

// One line is made at a time, the one being waited for first, then the ones after it.
export function createOpenVoice(makeWorker) {
  const clips = new Map();   // text -> Promise<{ url, words } | null>
  let worker = null, busy = null, waiting = [];
  let paces = [];            // the last five lines: seconds to make one second of speech
  const v = { onProgress: null };
  // True once this device makes speech slower than it plays at `rate`. The middle of the last few, so one line held up
  // by a locked phone does not count. Never before three lines.
  v.slow = (rate = 1) => paces.length > 2 && [...paces].sort((a, b) => a - b)[paces.length >> 1] * rate > 1;
  v.retry = () => { paces = []; };
  const finish = clip => {
    const job = busy; busy = null;
    if (job) { if (!clip) clips.delete(job.text); job.done(clip); }   // a failed line is tried again next time
    pump();
  };
  function start() {
    worker = makeWorker();
    worker.onmessage = ({ data }) => {
      if (data.took && data.seconds) paces = [...paces, data.took / data.seconds].slice(-5);
      if (data.progress != null) v.onProgress?.(data.progress);
      else finish(data.wav ? { url: URL.createObjectURL(data.wav), words: wordTimes(busy.text, data.seconds) } : null);
    };
    worker.onerror = () => { worker.terminate(); worker = null; finish(null); };   // its script did not load: no connection
  }
  function pump() {
    if (busy || !waiting.length) return;
    busy = waiting.shift();
    try { if (!worker) start(); worker.postMessage(busy.text); } catch { finish(null); }
  }
  // The clip for `text`, or null. `after` is what comes next; everything else is dropped.
  v.speak = (text, after = []) => {
    const want = [text, ...after];
    for (const [t, clip] of clips) if (!want.includes(t)) { clips.delete(t); clip.then(c => c && URL.revokeObjectURL(c.url)); }
    for (const j of waiting) if (!want.includes(j.text)) j.done(null);
    waiting = waiting.filter(j => want.includes(j.text));
    for (const t of want) if (!clips.has(t)) clips.set(t, new Promise(done => waiting.push({ text: t, done })));
    waiting.sort((a, b) => want.indexOf(a.text) - want.indexOf(b.text));
    const clip = clips.get(text);
    pump();
    return clip;
  };
  return v;
}
// One for the page, so opening another book does not load the model twice.
export const openVoice = createOpenVoice(() => new Worker('/openvoice-worker.js', { type: 'module' }));
