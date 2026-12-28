// Runs the open voice model away from the page, so scrolling stays smooth. Text in, a WAV out. See openvoice.js.
// The library keeps the model (about 90 MB) in the browser's own cache after the first download.
import { KokoroTTS } from 'https://cdn.jsdelivr.net/npm/kokoro-js@1.2.1/dist/kokoro.web.js';

let model = null;
const load = () => model ||= KokoroTTS.from_pretrained('onnx-community/Kokoro-82M-v1.0-ONNX', {
  dtype: 'q8', device: 'wasm',
  progress_callback: p => { if (p.status === 'progress' && p.file?.endsWith('.onnx')) postMessage({ progress: Math.round(p.progress) }); },
}).catch(e => { model = null; throw e; });

onmessage = async ({ data: text }) => {
  try {
    const tts = await load(), from = performance.now();   // the download is not part of how fast it speaks
    const out = await tts.generate(text, { voice: 'af_heart' });
    postMessage({ wav: out.toBlob(), seconds: out.audio.length / out.sampling_rate, took: (performance.now() - from) / 1000 });
  } catch (e) { postMessage({ error: String(e) }); }
};
