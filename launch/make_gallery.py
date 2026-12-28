#!/usr/bin/env python3
"""Product Hunt gallery, 1270x760, from Mac shots. usage: make_gallery.py <folder with the mac-shots artifact>"""
import os, sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
F = R + '/web/fonts/KernelSans-Semibold.otf'
W, H, X = 1270, 760, 2
for out, shot, text, bg, fg in [
    ('01-book', 'book-light', 'Turn the books you own into audiobooks.', (74, 43, 20), (247, 240, 226)),
    ('02-summary', 'summary-light', 'Short on time? Get the short version.', (240, 231, 212), (40, 27, 17)),
    ('03-dark', 'book-dark', 'Every word, day or night.', (28, 21, 16), (247, 186, 62))]:
    im = Image.new('RGB', (W * X, H * X), bg); d = ImageDraw.Draw(im)
    f = ImageFont.truetype(F, 50 * X); d.text((W * X // 2, 72 * X), text, font=f, fill=fg, anchor='mm')
    s = Image.open(f'{sys.argv[1]}/{shot}.png').convert('RGBA')
    base = Image.new('RGBA', s.size, (30, 30, 30, 255) if 'dark' in shot else (255, 255, 255, 255)); base.alpha_composite(s)
    w = 1150 * X; h = round(w * s.height / s.width); s = base.convert('RGB').resize((w, h), Image.LANCZOS)
    m = Image.new('L', (w, h), 0); ImageDraw.Draw(m).rounded_rectangle((0, 0, w - 1, h - 1), 16 * X, fill=255)
    x, y = (W * X - w) // 2, 150 * X
    sh = Image.new('L', im.size, 0); ImageDraw.Draw(sh).rounded_rectangle((x, y + 14 * X, x + w, y + h + 14 * X), 16 * X, fill=110)
    im.paste((0, 0, 0), mask=sh.filter(ImageFilter.GaussianBlur(20 * X))); im.paste(s, (x, y), m)
    im.resize((W, H), Image.LANCZOS).save(f'{R}/launch/gallery/{out}.png', optimize=True)
