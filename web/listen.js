// Listen: the player and the pure helpers behind it, shared by library.html (owner) and
// share.html (anyone with a link). No DOM in here except what mount() builds itself, so
// listen.test.js can drive the player with a fake synth.
//
// ponytail: one utterance in flight at a time, chained on `end`. Queueing a whole chapter
// at once is what made Chrome drop or restart lines; chaining also lets Pause work while
// the next chapter's script is still loading.

// Chapters, lines and passages live in lines.js; re-exported so pages and tests keep importing from here.
import { chapters, plain, blocks, passages, jumpLine, chunk } from './lines.js';
export { chapters, plain, blocks, passages, jumpLine, chunk };
// Device voices live in voices.js; re-exported so pages and tests keep importing from here.
import { trackReading } from './reading.js';
import { pickVoices, voicePair } from './voices.js';
import { openVoice } from './openvoice.js';
export { pickVoices, voicePair };

// Covers and share links live in covers.js; re-exported so pages keep importing from here.
export { matchCover, coverCandidates, fallbackCover, shareUrl } from './covers.js';

// 0..1 across the whole book. Chapters are weighted equally because unfetched ones have
// no line count yet.
export function progress(ch, line, len, count) {
  if (!count) return 0;
  return Math.min(1, (ch + (len ? Math.min(line, len) / len : 0)) / count);
}


// ---- player ----
// opts: { synth, scriptFor(i) -> Promise<lines>, count() -> chapters, voices() -> [a, b],
//         rate() -> number, onLine(i, chIndex), onWord(lineIdx, start, end), onState(), onDone() }
export function createPlayer(o) {
  const p = {
    ch: 0, line: 0, playing: false, loading: false, script: null,
    prefetch: new Map(), // ch -> Promise<lines>
    token: 0,
  };
  const emit = () => o.onState?.(p);
  const scriptFor = i => {
    if (!p.prefetch.has(i)) p.prefetch.set(i, Promise.resolve(o.scriptFor(i)).catch(() => null));
    return p.prefetch.get(i);
  };
  p.invalidate = () => p.prefetch.clear();

  p.stop = () => { p.token++; o.synth.cancel(); p.playing = false; p.loading = false; emit(); };

  // `fraction` (0..1) resumes at the same place in another script, e.g. after a mode switch.
  p.play = async (ch = p.ch, line = p.line, fraction = null) => {
    const tok = ++p.token;
    o.synth.cancel();
    p.ch = ch; p.line = line; p.playing = true; p.loading = true; p.script = null; emit();
    const script = await scriptFor(ch);
    if (tok !== p.token) return;
    p.loading = false;
    if (!script || !script.length || !plain(script.map(l => l.line).join(' '))) { p.playing = false; emit(); o.onDone?.('empty'); return; }
    p.script = script; p.line = Math.min(fraction == null ? line : Math.floor(fraction * script.length), script.length - 1); emit();
    if (ch + 1 < o.count()) scriptFor(ch + 1); // next chapter warms while this one plays
    speakLine(tok);
  };

  function speakLine(tok) {
    if (tok !== p.token) return;
    const script = p.script, i = p.line;
    if (i >= script.length) return nextChapter(tok);
    const l = script[i];
    const [a, b] = o.voices();
    const voice = l.host === 'B' ? b : a;
    const parts = chunk(l.line);
    o.onLine?.(i, p.ch);
    let k = 0;
    const speakPart = () => {
      if (tok !== p.token) return;
      if (k >= parts.length) { p.line = i + 1; return speakLine(tok); }
      const c = parts[k++];
      const u = new o.Utterance(c.text.trim());
      if (voice) { u.voice = voice; u.lang = voice.lang; }
      u.rate = o.rate();
      u.onboundary = e => { if (tok === p.token && e.name === 'word') o.onWord?.(i, c.offset + e.charIndex, c.offset + e.charIndex + (e.charLength || wordLen(c.text, e.charIndex))); };
      u.onend = speakPart;
      // "interrupted"/"canceled" are our own cancel(); else move on.
      u.onerror = e => { if (tok === p.token && !/interrupted|canceled/.test(e.error || '')) speakPart(); };
      o.synth.speak(u);
    };
    speakPart();
  }
  function nextChapter(tok) {
    if (tok !== p.token) return;
    if (p.ch + 1 < o.count()) p.play(p.ch + 1, 0);
    else { p.line = 0; p.playing = false; emit(); o.onDone?.('end'); }
  }
  return p;
}
const wordLen = (t, i) => (t.slice(i).match(/^\S+/) || [''])[0].length;

// ---- UI ----
// Builds the listen view inside `root`: progress bar, controls, chapter sidebar and the
// transcript with line + word highlighting. `api`:
//   { title, content, scripts, narrate(i, text, title, total) -> Promise<lines|null>,
//     full: true for the book itself, read word for word by the device voice (no script, no paid voice),
//     save(pos, scripts, marks) (optional), voices() -> SpeechSynthesisVoice[], pos: {ch, line},
//     marks: [{ ch, text }] (saved lines; kept in the row's listen JSON) }
const NATURAL = '__natural', OPEN = '__open';
// Two silent samples. Safari lets a sound start late only on an element that already played during a tap.
const SILENCE = 'data:audio/wav;base64,UklGRigAAABXQVZFZm10IBAAAAABAAEAQB8AAIA+AAACABAAZGF0YQQAAAAAAAAA';
/** Listening time at about 180 words a minute (~1,100 characters), never under one. Same rule as Swift's `minutes`. */
export const minutes = text => Math.max(1, Math.round((text || '').length / 1100));
/** "45 min", "4 hr 21 min", "2 hr". Same as Swift's `duration`. */
export const duration = m => m < 60 ? `${m} min` : m % 60 ? `${Math.floor(m / 60)} hr ${m % 60} min` : `${m / 60} hr`;

export function mount(root, api) {
  if (api.full) api = { ...api, speak: null };   // a whole book would eat ten months of the shared voice budget
  const synth = globalThis.speechSynthesis;
  const chs = chapters(api.content);
  // Old two-host scripts are dropped so they get rebuilt.
  const marks = [...(api.marks || [])];
  let resumed = !!(api.pos && (api.pos.ch || api.pos.line));
  const scripts = Object.fromEntries(Object.entries(api.scripts || {}).filter(([, s]) => !s?.some?.(l => l.host === 'B')));
  root.innerHTML = `
    <div class="lp-bar"><div class="lp-fill"></div></div>
    <div class="lp-controls">
      <button class="lp-prev" aria-label="Previous chapter">◀</button>
      <button class="lp-back" aria-label="Back 15 seconds">−15</button>
      <button class="lp-play primary">Play</button>
      <button class="lp-fwd" aria-label="Forward 30 seconds">+30</button>
      <button class="lp-next" aria-label="Next chapter">▶</button>
      <select class="lp-voice" aria-label="Voice"></select>
      <select class="lp-rate" aria-label="Speed">${[0.75, 0.9, 1, 1.1, 1.2, 1.3, 1.4, 1.5, 1.6, 1.75, 2].map(r => `<option value="${r}">${r}×</option>`).join('')}</select>
      <select class="lp-mode" aria-label="How to read it"><option value="talk">Explain it</option><option value="read">Read the notes</option></select>
      <button class="lp-markbtn" aria-label="Highlight this line">Highlight</button>
      <span class="lp-status msg" aria-live="polite"></span>
    </div>
    <div class="lp-body">
      <nav class="lp-toc" aria-label="Chapters"><ol></ol><div class="lp-marks"></div></nav>
      <div class="lp-text" aria-live="off"></div>
    </div>`;
  const q = s => root.querySelector(s);
  const toc = q('.lp-toc ol'), text = q('.lp-text'), fill = q('.lp-fill'), play = q('.lp-play'), status = q('.lp-status');
  const voiceSel = q('.lp-voice'), rateSel = q('.lp-rate'), modeSel = q('.lp-mode');
  // Speed is kept per book, falling back to the last speed picked anywhere.
  const rateKey = () => `bookrank.rate.${api.title || ''}`;
  const voiceKey = () => `bookrank.voice.${api.title || ''}`;
  rateSel.value = localStorage.getItem(rateKey()) || localStorage.getItem('bookrank.rate') || '1';
  modeSel.value = api.full ? 'read' : localStorage.getItem('bookrank.mode') || 'talk';
  modeSel.hidden = !!api.full;
  const lines = i => (api.full ? passages : blocks)(chs[i]?.text || '');

  let list = [];
  function fillVoices() {
    list = pickVoices(api.voices(), navigator.language, localStorage.getItem('bookrank.voice') || '');
    voiceSel.innerHTML = '';
    if (api.speak) voiceSel.append(new Option('Natural: Alice', NATURAL), new Option('Natural: George', NATURAL + 'B'));
    for (const v of list) voiceSel.append(new Option(v.name, v.name));
    // Last, and only beside a device voice, so the download never starts unless it was picked. The model speaks English only.
    const offerOpen = api.full && list.length && globalThis.Worker && /^en/i.test(navigator.language);
    if (offerOpen) voiceSel.append(new Option('Open voice (90 MB, once)', OPEN));
    const prev = localStorage.getItem(voiceKey()) || localStorage.getItem('bookrank.voice');   // per book first, like speed
    if (prev && (prev === OPEN ? offerOpen : prev.startsWith(NATURAL) ? api.speak : list.some(v => v.name === prev))) voiceSel.value = prev;
    voiceSel.hidden = voiceSel.options.length < 2;
  }
  fillVoices();
  synth.addEventListener?.('voiceschanged', fillVoices);

  chs.forEach((c, i) => {
    const a = Object.assign(document.createElement('a'), { href: '#', textContent: c.title });
    a.append(Object.assign(document.createElement('small'), { textContent: ` ${duration(minutes(c.text))}` }));
    a.onclick = e => { e.preventDefault(); player.play(i, 0); };
    const li = document.createElement('li'); li.append(a); toc.append(li);
  });

  // Natural voices: ElevenLabs audio per line behind a speechSynthesis-shaped object, so one player
  // drives both; server word timestamps light each word. A line that fails falls back to the device voice.
  const natural = () => voiceSel.value.startsWith(NATURAL) && !!api.speak;
  const toReal = u => {
    const r = new globalThis.SpeechSynthesisUtterance(u.text);
    if (u.voice?.voiceURI) { r.voice = u.voice; r.lang = u.voice.lang; }
    r.rate = u.rate || 1; r.onboundary = u.onboundary; r.onend = u.onend; r.onerror = u.onerror;
    return r;
  };
  // The open voice (openvoice.js) makes the audio in this browser instead. One element plays all of it, started inside the
  // tap that pressed Play, because the first line can be a whole download away.
  const open = () => voiceSel.value === OPEN;
  let openEl = null, unlocked = false;
  const unlock = () => {
    if (!open() || unlocked) return;
    openEl ||= new Audio();
    openEl.src = SILENCE;
    openEl.play().then(() => { unlocked = true; }, () => {});
    // The same for the device voice, which may have to take over later with no tap.
    synth.speak(Object.assign(new globalThis.SpeechSynthesisUtterance(' '), { volume: 0 }));
  };
  const openClip = async (u, my) => {
    const ahead = (player.script || []).slice(player.line, player.line + 3).flatMap(l => chunk(l.line).map(c => c.text.trim()));
    const was = status.textContent;
    openVoice.onProgress = n => { if (my === gen) status.textContent = `Getting the open voice ready: ${n}%`; };
    const clip = await openVoice.speak(u.text, ahead.slice(ahead.indexOf(u.text) + 1).slice(0, 4));
    if (my === gen) status.textContent = was;
    return clip;
  };
  let audio = null, gen = 0;
  const voice = {
    cancel() {
      gen++; if (audio) { audio.pause(); audio = null; } synth.cancel();
      if (status.textContent.startsWith('Getting the open voice')) status.textContent = '';   // paused during the download
      unlock();
    },
    async speak(u) {
      // A phone that cannot keep up would leave a gap after every line. Your pick stays saved, so the next visit tries again.
      if (open() && openVoice.slow(u.rate)) {
        voiceSel.value = list[0].name;
        status.textContent = 'The open voice is too slow on this device. Using the device voice.';
      }
      if (!natural() && !open()) return synth.speak(toReal(u));
      const my = gen;
      const r = open() ? await openClip(u, my) : await api.speak(u.text, voiceSel.value === NATURAL + 'B' ? 'B' : 'A', player.ch).catch(() => null);   // one narrator: the voice picked
      if (my !== gen) return;
      if (!r?.audio && !r?.url) { status.textContent = `${open() ? 'Open' : 'Natural'} voice unavailable. Using the device voice.`; return synth.speak(toReal(u)); }
      const a = audio = r.url ? openEl ||= new Audio() : new Audio('data:audio/mpeg;base64,' + r.audio);
      if (r.url) a.src = r.url;
      a.playbackRate = u.rate || 1;
      let w = 0;
      const tick = () => {
        if (audio !== a || my !== gen || a.onended !== ended) return;   // the open voice's element is on its next line
        while (w < r.words.length && r.words[w].t <= a.currentTime) { const x = r.words[w++]; u.onboundary?.({ name: 'word', charIndex: x.i, charLength: x.n }); }
        if (!a.paused && !a.ended) requestAnimationFrame(tick);
      };
      const ended = () => { if (audio === a) { audio = null; u.onend?.(); } };
      const fallback = () => { if (audio === a && a.onended === ended) { audio = null; synth.speak(toReal(u)); } };
      a.onplay = () => requestAnimationFrame(tick);
      a.onended = ended;
      a.onerror = fallback;
      a.play().catch(fallback);
    },
  };
  const player = createPlayer({
    synth: voice, Utterance: class { constructor(t) { this.text = t; } },
    count: () => chs.length,
    voices: () => natural() ? [{ host: 'A' }, { host: 'B' }] : voicePair(list, voiceSel.value),
    rate: () => +rateSel.value,
    scriptFor: async i => {
      if (modeSel.value !== 'talk') return lines(i);
      if (scripts[i]) return scripts[i];
      const s = await api.narrate(i, chs[i].text, chs[i].title, chs.length);
      if (s) scripts[i] = s;
      return s || lines(i);
    },
    onState: st => {
      if (st.playing) resumed = true;   // "Continue" only once there is a place to go back to, never for a chapter just opened
      play.textContent = st.playing ? (st.loading ? 'Loading…' : 'Pause') : resumed ? 'Continue' : 'Play';
      play.disabled = false;
      markToc(st.ch);
      if (st.playing && st.loading) { text.innerHTML = '<p class="lp-loading">Preparing this chapter…</p>'; return; }
      if (st.script) renderScript(st.script, st.ch);
      fill.style.width = (progress(st.ch, st.line, st.script?.length || 0, chs.length) * 100) + '%';
      if (!st.playing) api.save?.({ ch: st.ch, line: st.line }, scripts, marks);
    },
    onLine: (i, ch) => {
      const el = text.children[i]; if (!el) return;
      [...text.querySelectorAll('.on')].forEach(e => { e.classList.remove('on'); e.innerHTML = e.dataset.raw; });
      el.classList.add('on');
      el.scrollIntoView({ behavior: matchMedia('(prefers-reduced-motion: reduce)').matches ? 'auto' : 'smooth', block: 'center' });
      status.textContent = `${chs[ch].title} · ${duration(minutes([...text.children].slice(i).map(e => e.textContent).join('')))} left`;   // as the apps' Now Playing
      fill.style.width = (progress(ch, i, text.children.length, chs.length) * 100) + '%';
    },
    onWord: (i, s, e) => {
      const el = text.children[i]; if (!el) return;
      const raw = el.dataset.line, host = el.dataset.host;
      el.innerHTML = host + esc(raw.slice(0, s)) + '<mark>' + esc(raw.slice(s, e)) + '</mark>' + esc(raw.slice(e));
    },
    onDone: why => { status.textContent = why === 'end' ? 'Finished.' : 'Nothing to read in this chapter.'; },
  });
  player.ch = Math.min(api.pos?.ch || 0, Math.max(0, chs.length - 1));
  player.line = api.pos?.line || 0;

  function renderScript(script, ch) {
    text.innerHTML = '';
    for (const l of script) {
      const host = modeSel.value === 'talk' && script.some(x => x.host === 'B') ? `<b>${esc(l.host)}</b> ` : '';
      const p = document.createElement('div');
      p.dataset.line = l.line; p.dataset.host = host;
      p.innerHTML = host + (l.md ? md(l.md, l.line) : esc(l.line));
      p.dataset.raw = p.innerHTML;
      p.classList.toggle('marked', isMarked(ch, l.line));
      p.onclick = () => player.play(ch, [...text.children].indexOf(p));
      text.append(p);
    }
  }
  // Highlights: a saved line is its chapter and its text, so it survives a rebuilt script.
  function isMarked(ch, t) { return marks.some(m => m.ch === ch && m.text === t); }
  function renderMarks() {
    const box = q('.lp-marks');
    box.innerHTML = marks.length ? '<h4>Highlights</h4>' : '';
    for (const m of marks) {
      const a = Object.assign(document.createElement('a'), { href: '#', textContent: m.text });
      a.onclick = e => { e.preventDefault(); player.stop(); player.ch = m.ch; showChapter(); };
      box.append(a);
    }
  }
  const refreshMarks = () => { renderMarks(); for (const p of text.children) p.classList.toggle('marked', isMarked(player.ch, p.dataset.line)); };
  q('.lp-markbtn').hidden = !api.save;   // share links cannot keep highlights
  q('.lp-markbtn').onclick = () => {
    const el = text.children[player.line] || text.querySelector('.on');
    const t = el?.dataset.line; if (!t) return;
    const k = marks.findIndex(m => m.ch === player.ch && m.text === t);
    if (k >= 0) marks.splice(k, 1); else marks.push({ ch: player.ch, text: t });
    el.classList.toggle('marked', k < 0);
    renderMarks();
    api.save?.({ ch: player.ch, line: player.line }, scripts, marks);
  };
  function markToc(i) { [...toc.querySelectorAll('a')].forEach((a, k) => a.classList.toggle('on', k === i)); api.onChapter?.(i); }
  const showChapter = async () => { // idle view: the current chapter's text, no audio
    markToc(player.ch);
    text.innerHTML = '<p class="lp-loading">…</p>';
    const s = modeSel.value === 'talk' && scripts[player.ch] ? scripts[player.ch] : lines(player.ch);
    renderScript(s, player.ch);
    if (resumed) play.textContent = 'Continue';
    if (api.pos && (api.pos.ch || api.pos.line)) status.textContent = `Resume at ${chs[player.ch].title} · line ${player.line + 1}`;
  };

  // A search.js hit: its chapter's notes, at the line, marked. The mode is not saved.
  const find = f => {
    player.stop(); modeSel.value = 'read'; player.invalidate(); player.ch = f.ch; player.line = f.line; resumed = true;
    showChapter(); moved = Date.now(); const el = text.children[f.line];
    el?.classList.add('found'); el?.scrollIntoView({ block: 'center' }); status.textContent = `Found in ${f.title}`;
  };

  play.onclick = () => player.playing ? player.stop() : player.play();
  q('.lp-prev').onclick = () => player.play(Math.max(0, player.ch - 1), 0);
  const nextCh = () => { if (player.ch + 1 < chs.length) player.play(player.ch + 1, 0); };   // on the last one, play on
  q('.lp-next').onclick = nextCh;
  let moved = 0;   // when we last scrolled the page ourselves: that is not you reading
  // ponytail: lands on the start of a line, near enough at 300 characters each.
  const jump = secs => {
    const sizes = [...text.children].map(e => (e.dataset.line || '').length); if (!sizes.length) return;
    const to = jumpLine(sizes, player.line, secs * 1100 / 60 * +rateSel.value);
    if (secs > 0 && to === player.line) { if (player.playing) nextCh(); return; }   // the last line: on to the next chapter
    if (player.playing) player.play(player.ch, to); else { player.line = to; resumed = true; moved = Date.now(); text.children[to]?.scrollIntoView({ block: 'center' }); api.save?.({ ch: player.ch, line: to }, scripts, marks); }
  };
  q('.lp-back').onclick = () => jump(-15);
  q('.lp-fwd').onclick = () => jump(30);
  // The open voice is kept for this book only: a summary cannot use it, and would lose the voice you picked there.
  voiceSel.onchange = () => { if (open()) openVoice.retry(); else localStorage.setItem('bookrank.voice', voiceSel.value); localStorage.setItem(voiceKey(), voiceSel.value); if (player.playing) player.play(player.ch, player.line); };
  rateSel.onchange = () => { localStorage.setItem('bookrank.rate', rateSel.value); localStorage.setItem(rateKey(), rateSel.value); if (player.playing) player.play(player.ch, player.line); };
  modeSel.onchange = () => { localStorage.setItem('bookrank.mode', modeSel.value); const spot = player.script?.length ? player.line / player.script.length : 0; player.invalidate(); if (player.playing) player.play(player.ch, 0, spot); else showChapter(); };
  if ('mediaSession' in navigator) {
    navigator.mediaSession.metadata = new MediaMetadata({ title: api.title });
    navigator.mediaSession.setActionHandler('play', () => player.play());
    navigator.mediaSession.setActionHandler('pause', () => player.stop());
    navigator.mediaSession.setActionHandler('nexttrack', () => q('.lp-next').onclick());
    navigator.mediaSession.setActionHandler('previoustrack', () => q('.lp-prev').onclick());
    for (const [action, secs] of [['seekbackward', -15], ['seekforward', 30]]) {
      try { navigator.mediaSession.setActionHandler(action, () => jump(secs)); } catch {}
    }
  }
  const persist = () => { if (player.playing) api.save?.({ ch: player.ch, line: player.line }, scripts, marks); };
  trackReading(text, l => { if (!player.playing && Date.now() - moved > 3500 && l !== player.line) { player.line = l; api.save?.({ ch: player.ch, line: l }, scripts, marks); } });
  addEventListener('pagehide', persist);
  document.addEventListener('visibilitychange', () => { if (document.hidden) persist(); });

  if (!chs.length) { text.innerHTML = '<p class="msg">Nothing to read yet.</p>'; play.disabled = true; }
  else showChapter();
  renderMarks();
  return { player, stop: () => player.stop(), scripts, marks, find, refreshMarks };
}
// Markdown from a summary (possibly someone else's, via a share link) is untrusted: render it
// through DOMPurify, and fall back to plain escaped text if either library failed to load.
function md(src, plain) {
  const html = globalThis.marked?.parse?.(src);
  if (html != null && globalThis.DOMPurify) return globalThis.DOMPurify.sanitize(html);
  return /^#+ /.test(src) ? `<h3>${esc(plain)}</h3>` : esc(src.replace(/[*_`]/g, ''));   // the landing page loads neither
}
const esc = s => String(s).replace(/[&<>]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;' }[c]));
