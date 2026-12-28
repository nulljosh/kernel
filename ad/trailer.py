#!/usr/bin/env python3
"""Kernel's trailer, in the grammar of Joshua Tree's (joshuatree/tools/film/build.py): one open book, and inside its outline
museum art (Cleveland Museum of Art, Open Access, CC0), faster and faster, until it is Kernel's own hills at dusk. Then words
alone on paper, the real app cut to the beat, and the name over the dusk. No voice: the app reads with your device's voice, so
a hired one here would promise something else. The song is made below from sums of sines and noise, nothing sampled.
Needs numpy, Pillow, ffmpeg and rsvg-convert. Shots come from web/screens (scripts in ios/scripts, .github/workflows/shots.yml).
Usage: python3 ad/trailer.py   -> web/trailer.mp4 and web/trailer.jpg"""
import glob, io, math, os, re, subprocess, wave
from multiprocessing import Pool
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
W, H, FPS, BEAT = 1920, 1080, 30, 60 / 96
PAPER, INK, SOFT, GOLD, NIGHT = (252, 252, 252), (10, 10, 10), (108, 110, 114), (165, 98, 0), (10, 10, 10)   # web/tokens.css: white and cool greys
ease = lambda t: (lambda t: t * t * (3 - 2 * t))(max(0.0, min(1.0, t)))
face = lambda size, w="Bold": ImageFont.truetype(glob.glob(f"web/fonts/KernelSans-{w}.otf")[0], size)

def dusk(w, h):
    svg = re.search(r'<svg class="hero-art".*?</svg>', open("web/index.html").read(), re.S).group(0).replace("<svg ", '<svg xmlns="http://www.w3.org/2000/svg" ', 1)
    return Image.open(io.BytesIO(subprocess.run(["rsvg-convert", "-w", str(w), "-h", str(h)], input=svg.encode(), capture_output=True, check=True).stdout)).convert("RGB")

def book_mask(s=2):
    """An open book from the front: two pages that sag into the spine."""
    m = Image.new("L", (W * s, H * s)); d = ImageDraw.Draw(m); cx, top, bot, half = W / 2, 300, 770, 440
    curve = lambda y, x: y - 62 * math.sin(math.pi * min(1, x / half) ** .72) + 34 * (1 - x / half)
    xs = [half * i / 80 for i in range(81)]
    for side in (-1, 1):
        d.polygon([((cx + side * x) * s, curve(top, x) * s) for x in xs] + [((cx + side * x) * s, curve(bot, x) * s) for x in reversed(xs)], fill=255)
    d.rectangle([(cx - 3) * s, 0, (cx + 3) * s, H * s], fill=0)
    return m.resize((W, H), Image.LANCZOS)

def cover(im, w, h, zoom=1.0, fx=.5, fy=.5):
    k = max(w / im.width, h / im.height) * zoom; cw, ch = w / k, h / k
    x, y = (im.width - cw) * fx, (im.height - ch) * fy
    return im.resize((w, h), Image.BICUBIC, box=(x, y, x + cw, y + ch))

def rounded(im, r):
    m = Image.new("L", (im.width * 2, im.height * 2)); ImageDraw.Draw(m).rounded_rectangle([0, 0, im.width * 2 - 1, im.height * 2 - 1], r * 2, fill=255)
    return m.resize(im.size, Image.LANCZOS)

A = {}
def load():
    A["dusk"] = dusk(2400, 1350); A["mask"] = book_mask()
    A["fills"] = [Image.open(f).convert("RGB") for f in sorted(glob.glob("ad/art/fill-*.jpg"))]
    for f in glob.glob("web/screens/*.jpg"): A[os.path.basename(f)[:-4]] = Image.open(f).convert("RGB")
    A["covers"] = [Image.open(f).convert("RGB").resize((280, 420), Image.LANCZOS) for f in sorted(glob.glob("web/covers/shelf/*.jpg"))]
load()

def book(src, zoom, ground=PAPER):
    im = Image.new("RGB", (W, H), ground)
    sh = A["mask"].filter(ImageFilter.GaussianBlur(26)).point(lambda v: v * 0.20)
    im.paste((20, 22, 26), (0, 22), sh)
    im.paste(cover(src, W, H, zoom), (0, 0), A["mask"]); return im

def card(t, k, text):
    im = Image.new("RGB", (W, H), PAPER); d = ImageDraw.Draw(im)
    a = ease(k * 5) * ease((1 - k) * 7); d.text((W / 2, H / 2), text, font=face(124), fill=tuple(round(p + (i - p) * a) for p, i in zip(PAPER, INK)), anchor="mm"); return im

LINES = ["All warfare is based on", "deception. Hence, when able", "to attack, we must seem", "unable; when using our", "forces, we must seem inactive."]
def reading(t, k, beats):
    """The page as the app shows it: a word lights on every half beat."""
    im = Image.new("RGB", (W, H), PAPER); d = ImageDraw.Draw(im); f = face(104, "Medium"); n = int(t / (BEAT / 2)); i = 0
    for r, line in enumerate(LINES):
        x = 230
        for w in line.split():
            ww = d.textlength(w, font=f); y = 240 + r * 150
            if i == n: d.rounded_rectangle([x - 14, y - 66, x + ww + 14, y + 66], 22, fill=GOLD)
            d.text((x, y), w, font=f, fill=(255, 255, 255) if i == n else INK if i < n else (172, 174, 178), anchor="lm")
            x += ww + d.textlength(" ", font=f); i += 1
    return im

def mac(t, k, name, a, b, ground):
    """A Mac window on its ground, the camera moving from a to b: (zoom, centre x, centre y) in the window's own terms."""
    e = ease(k); z, cx, cy = (p + (q - p) * e for p, q in zip(a, b)); src = A[name]
    w = round(1500 * z); h = round(w * src.height / src.width); win = src.resize((w, h), Image.LANCZOS)
    im = cover(A["dusk"], W, H, 1.05 + .04 * k, .5, .7) if ground == "dusk" else Image.new("RGB", (W, H), ground)
    x, y = round(W / 2 - w * cx), round(H / 2 - h * cy); m = rounded(win, round(18 * z))
    sh = Image.new("L", (W, H)); sh.paste(m.point(lambda v: v * .45), (x, y + 26)); im.paste((8, 9, 12), (0, 0), sh.filter(ImageFilter.GaussianBlur(34)))
    im.paste(win, (x, y), m); return im

def phone(t, k, name, side, ground):
    src = A[name]; h = 1500; w = round(h * src.width / src.height); im = Image.new("RGB", (W, H), ground)
    p = src.resize((w, h), Image.LANCZOS); m = rounded(p, 92); x = round(W * side - w / 2); y = round(96 - 70 * ease(k))
    sh = Image.new("L", (W, H)); sh.paste(m.point(lambda v: v * .3), (x, y + 20)); im.paste((8, 9, 12), (0, 0), sh.filter(ImageFilter.GaussianBlur(30)))
    im.paste(p, (x, y), m); return im

def shelf(t, k):
    im = cover(A["dusk"], W, H, 1.1, .5, 1); x0 = 120 - 900 * k
    for i, c in enumerate(A["covers"]):
        x = round(x0 + i * 320)
        if -300 < x < W: im.paste(c, (x, 330), rounded(c, 12))
    return im

def end(t, k):
    im = cover(A["dusk"], W, H, 1.12 - .1 * ease(k), .5, .6); a = ease((t - .5) / .9) * ease((t - T_END) / -.8)
    if a > 0:
        lay = Image.new("L", (W, H)); d = ImageDraw.Draw(lay); d.text((W / 2, 430), "Kernel", font=face(190), fill=255, anchor="mm")
        s = ease((t - 1.5) / .9); d.text((W / 2, 580), "Your books, read to you.", font=face(54, "Medium"), fill=round(235 * s), anchor="mm")
        im.paste((255, 255, 255), (0, 0), lay.point(lambda v: v * a))
    return im

FILL = [1, 1, .75, .75, .5, .5, .5, .5, .25, .25, .25, .25, .25, .25, .25, .25, .25, .25]   # beats per picture, 8 in all
SHOTS = [(n, lambda t, k, i=i: book(A["fills"][i], 1.25 + .06 * k)) for i, n in enumerate(FILL)] + [
    (2, lambda t, k: book(A["dusk"], 1.0)),
    (2, lambda t, k: cover(A["dusk"], W, H, 1.16 - .1 * k, .5, .7)),
    (2, lambda t, k: card(t, k, "Your books.")),
    (2, lambda t, k: card(t, k, "Read to you.")),
    (2, lambda t, k: card(t, k, "Every word.")),
    (10, lambda t, k: reading(t, k, 10)),
    (4, lambda t, k: mac(t, k, "mac-light", (1.02, .5, .5), (1.12, .52, .48), "dusk")),
    (2, lambda t, k: mac(t, k, "mac-light", (1.6, .72, .4), (1.5, .7, .42), PAPER)),
    (1, lambda t, k: phone(t, k, "library-light", .5, PAPER)), (1, lambda t, k: phone(t, k, "summary-dark", .5, NIGHT)),
    (1, lambda t, k: phone(t, k, "chapter-light", .5, PAPER)), (1, lambda t, k: phone(t, k, "player-dark", .5, NIGHT)),
    (4, shelf),
    (2, lambda t, k: card(t, k, "No internet? Fine.")),
    (2, lambda t, k: mac(t, k, "mac-light", (1.2, .5, .5), (1.18, .5, .5), PAPER)),
    (2, lambda t, k: mac(t, k, "mac-dark", (1.18, .5, .5), (1.16, .5, .5), NIGHT)),
    (10, end),
]
T_END = SHOTS[-1][0] * BEAT - .2
BEATS = sum(s[0] for s in SHOTS); LEN = BEATS * BEAT

def frame(n):
    t = n / FPS; at = 0
    for beats, draw in SHOTS:
        d = beats * BEAT
        if t < at + d - 1e-6 or draw is SHOTS[-1][1]: return draw(t - at, min(1, (t - at) / d)).tobytes()
        at += d

def score(path):
    """96 to the minute in G: plucks under the art, four soft hits for the cards, a beat for the app, and it rings out on the name."""
    R = 48000; out = np.zeros((int((LEN + 1) * R), 2)); rng = np.random.default_rng(6)
    hz = lambda m: 440 * 2 ** ((m - 69) / 12)
    def put(beat, s, vol, pan=0):
        i = int(beat * BEAT * R); s = s * np.minimum(1, np.arange(len(s)) / 90) * np.minimum(1, np.arange(len(s))[::-1] / 900)   # never a step: that is a pop
        j = min(len(out), i + len(s)); out[i:j, 0] += s[:j - i] * vol * math.cos((pan + 1) * math.pi / 4); out[i:j, 1] += s[:j - i] * vol * math.sin((pan + 1) * math.pi / 4)
    T = lambda s: np.arange(int(s * R)) / R
    pluck = lambda m, s=1.1: sum(np.sin(2 * np.pi * hz(m) * h * T(s)) * np.exp(-T(s) * (3.2 + 2.6 * h)) / h ** 1.5 for h in (1, 2, 3, 4))
    keys = lambda m, s=3.0: sum(np.sin(2 * np.pi * hz(m) * h * (1 + .0004 * h * h) * T(s)) * np.exp(-T(s) * (.9 + .8 * h)) / h ** 1.7 for h in range(1, 8))
    pad = lambda m, s: sum(np.sin(2 * np.pi * hz(m) * (1 + d) * T(s)) for d in (-.0016, 0, .0016)) / 3 * np.minimum(1, T(s) / .7) * np.minimum(1, T(s)[::-1] / .9)
    bass = lambda m, s=.55: np.tanh(1.6 * np.sin(2 * np.pi * hz(m) * T(s))) * np.exp(-T(s) * 3.5)
    kick = np.sin(2 * np.pi * (46 * T(.35) + 9 * (1 - np.exp(-T(.35) * 28)))) * np.exp(-T(.35) * 11)
    noise = lambda s, d: np.diff(rng.standard_normal(int(s * R) + 1)) * np.exp(-T(s) * d)
    chords = [(43, (59, 62, 67, 71)), (40, (59, 62, 64, 67)), (36, (60, 64, 67, 71)), (38, (57, 62, 66, 69))]   # G, Em7, Cmaj7, D
    at, marks = 0, []
    for b, _ in SHOTS: marks.append(at); at += b
    cards, read, app, last = (int(marks[i]) for i in (20, 23, 24, -1))
    k = 0
    for i, b in enumerate(np.arange(0, cards, .5)):      # the art: one more note each bar
        r, c = chords[int(b // 4) % 4]; put(b, pluck(c[(i * 3) % 4] + 12 * (i % 5 == 4)), .10 + .10 * b / cards, .5 * math.sin(i))
    for b in range(0, cards, 4): r, c = chords[b // 4 % 4]; [put(b, pad(n, 4 * BEAT + .6), .035) for n in c]
    for j in range(3): b = cards + 2 * j; r, c = chords[j]; put(b, kick, .5); put(b, keys(r), .22); [put(b, keys(n), .10, p) for n, p in zip(c, (-.4, -.1, .2, .5))]
    for i, b in enumerate(np.arange(read, app, .5)):     # the words: one soft note to a word
        r, c = chords[int((b - read) // 4) % 4]; put(b, keys(c[(0, 2, 1, 3, 2, 1)[i % 6]] + (12 if i % 6 == 3 else 0), 1.8), .13, .35 * math.sin(i * 1.7))
        if i % 8 == 0: put(b, keys(r), .16); [put(b, pad(n, 4 * BEAT + .6), .03) for n in c]
    for i, b in enumerate(np.arange(app, last, .5)):     # the app: kick, snap, bass
        r, c = chords[int((b - app) // 4) % 4]
        if i % 2 == 0: put(b, kick, .55)
        if i % 4 == 2: put(b, noise(.12, 42), .10, .1); put(b + .02, noise(.09, 55), .06, -.2)
        put(b + .25, noise(.03, 160), .035, .3); put(b, bass(r if i % 8 < 6 else r + 7), .20)
        put(b, pluck(c[(i * 3) % 4] + 12), .11, .5 * math.sin(i * 2))
        if i % 8 == 0: [put(b, keys(n), .09, p) for n, p in zip(c, (-.4, -.1, .2, .5))]
    put(last, kick, .5)
    for n, p in zip((31, 43, 55, 59, 62, 67, 71, 74), np.linspace(-.6, .6, 8)): put(last, keys(n, 6.2), .13, p)
    for n in (43, 55, 59, 62, 67): put(last, pad(n, 6.2), .05)   # holds the chord under the name, to the last frame
    for i, n in enumerate((67, 71, 74, 79, 83)): put(last + 1 + i * .5, pluck(n, 2.4), .09, .4 * math.sin(i * 2))
    wet = out.copy()                                      # a small room
    for ms, g in ((31, .22), (47, .18), (71, .14), (109, .10), (163, .07)): d = int(ms * R / 1000); wet[d:] += out[:-d, ::-1] * g
    n = int(LEN * R); wet = wet[:n]; wet[-int(.8 * R):] *= np.linspace(1, 0, int(.8 * R))[:, None]
    wet *= .82 / np.abs(wet).max()
    with wave.open(path, "wb") as f: f.setnchannels(2); f.setsampwidth(2); f.setframerate(R); f.writeframes((wet * 32767).astype("<i2").tobytes())

if __name__ == "__main__":
    score("ad/trailer.wav"); n = round(LEN * FPS); print(f"{BEATS} beats, {LEN:.1f} s")
    ff = subprocess.Popen(["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}", "-r", str(FPS), "-i", "-", "-i", "ad/trailer.wav",
                           "-c:v", "libx264", "-preset", "slow", "-crf", "20", "-pix_fmt", "yuv420p", "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709", "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart", "-shortest", "web/trailer.mp4"], stdin=subprocess.PIPE)
    with Pool(6) as p:
        for b in p.imap(frame, range(n), 8): ff.stdin.write(b)
    ff.stdin.close(); assert ff.wait() == 0
    im = cover(A["dusk"], W, H, 1.06, .5, .6); ImageDraw.Draw(im).text((W / 2, 290), "Kernel", font=face(170), fill=(255, 255, 255), anchor="mm")
    im.save("web/trailer.jpg", quality=88)   # the poster: the name well above the browser's play button
