// The App Store header (3840x1646) and search video (2880x1920): the footer's dotted book on the landing's dusk, being
// read twice over in 27 seconds, so the end meets the start. No sound, no words. Run: node launch/make_banner.mjs
// Then: asc asset-library videos upload, and asc asset-library placements create on each version localization.
import { spawn, spawnSync } from 'node:child_process';
import { readFileSync, mkdtempSync, writeFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
const CELL = 12, FPS = 30, FRAMES = 810, dir = mkdtempSync(tmpdir() + '/banner-'), wait = ms => new Promise(r => setTimeout(r, ms));
// The footer's own drawing, with its clock taken out. Ten rings a loop, so they meet too.
let src = readFileSync(new URL('../web/footer-book.js', import.meta.url), 'utf8');
src = src.slice(0, src.indexOf("  var still = matchMedia")).replace('t * .36)', 't * 10 / (CYCLE * 2))') + '  size(); window.frame = function (i, n) { draw(CYCLE * 2 * i / n, 1); return picture.data; };\n})();';
const chrome = spawn('/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', ['--headless=new', '--mute-audio', '--no-first-run', '--remote-debugging-port=9377', '--user-data-dir=' + dir, 'about:blank'], { stdio: 'ignore' });
try {
  let t; for (let i = 0; i < 60 && !t; i++) { await wait(250); t = await fetch('http://127.0.0.1:9377/json').then(r => r.json()).then(l => l.find(x => x.type === 'page')).catch(() => null); }
  const ws = new WebSocket(t.webSocketDebuggerUrl); await new Promise(r => ws.onopen = r);
  let id = 0; const open = new Map(); ws.onmessage = m => { const d = JSON.parse(m.data); open.get(d.id)?.(d.result); };
  const js = async e => { const r = await new Promise(ok => { open.set(++id, ok); ws.send(JSON.stringify({ id, method: 'Runtime.evaluate', params: { expression: e, returnByValue: true } })); }); if (r.exceptionDetails) throw new Error(r.exceptionDetails.exception.description); return r.result.value; };
  for (const [name, W, H] of [['kernel-header', 3840, 1646], ['kernel-search', 2880, 1920]]) {
    const w = Math.ceil(W / CELL), h = Math.ceil(H / CELL), raw = [];   // the footer draws one dot per 3 px
    await js(`document.body.innerHTML = '<div class="foot-book" style="width:${w * 3}px;height:${h * 3}px"><canvas></canvas></div>'; ${src}`);
    for (let i = 0; i < FRAMES; i += 90) raw.push(Buffer.from(await js(`(() => { let s = ''; for (let i = ${i}; i < ${Math.min(FRAMES, i + 90)}; i++) { const d = frame(i, ${FRAMES}); for (let p = 3; p < d.length; p += 4) s += String.fromCharCode(d[p]); } return btoa(s); })()`), 'base64'));
    writeFileSync(`${dir}/${name}.gray`, Buffer.concat(raw));
    writeFileSync(`${dir}/bg.svg`, `<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}"><defs><linearGradient id="d" x2="0" y2="1"><stop stop-color="#21110a"/><stop offset=".55" stop-color="#5a3010"/><stop offset="1" stop-color="#a8650f"/></linearGradient><radialGradient id="g" cy=".55" r=".5"><stop stop-color="#ffb84a" stop-opacity=".34"/><stop offset="1" stop-color="#ffb84a" stop-opacity="0"/></radialGradient></defs><rect width="100%" height="100%" fill="url(#d)"/><rect width="100%" height="100%" fill="url(#g)"/></svg>`);
    writeFileSync(`${dir}/dots.svg`, `<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}"><defs><pattern id="p" width="${CELL}" height="${CELL}" patternUnits="userSpaceOnUse"><rect width="${CELL - 2}" height="${CELL - 2}" fill="#fff"/></pattern></defs><rect width="100%" height="100%" fill="#000"/><rect width="100%" height="100%" fill="url(#p)"/></svg>`);
    for (const f of ['bg', 'dots']) spawnSync('rsvg-convert', [`${dir}/${f}.svg`, '-o', `${dir}/${f}.png`]);
    const r = spawnSync('ffmpeg', ['-y', '-loglevel', 'error', '-f', 'rawvideo', '-pix_fmt', 'gray', '-s', `${w}x${h}`, '-r', FPS, '-i', `${dir}/${name}.gray`, '-loop', 1, '-r', FPS, '-i', `${dir}/bg.png`, '-loop', 1, '-r', FPS, '-i', `${dir}/dots.png`,
      '-filter_complex', `[0]scale=${w * CELL}:${h * CELL}:flags=neighbor,crop=${W}:${H}:0:0,format=gray[k];[2]format=gray[m];[k][m]blend=all_mode=multiply[a];color=0xffdf9e:s=${W}x${H}:r=${FPS},format=rgb24[ink];[ink][a]alphamerge[i];[1][i]overlay=shortest=1,format=yuv420p`,
      '-frames:v', FRAMES, '-c:v', 'libx264', '-preset', 'medium', '-crf', 18, '-maxrate', '40M', '-bufsize', '80M', '-profile:v', 'high', '-movflags', '+faststart', '-an', `launch/banner/${name}.mp4`], { stdio: 'inherit' });
    console.log(name, r.status === 0 ? 'ok' : 'failed');
  }
} finally { chrome.kill(); await wait(500); rmSync(dir, { recursive: true, force: true }); }
process.exit(0);
