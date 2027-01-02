#!/usr/bin/python3
"""Draws the start-up screen's pictures. Run by hand when the mark or the words
change: draw.py Manrope.ttf OUTDIR. Made at twice the size a normal display needs."""
import re, sys
from PIL import Image, ImageDraw, ImageFont
font, out = sys.argv[1], sys.argv[2]; S = 4          # drawn larger, then shrunk, for clean edges
def done(im, name): im.resize((im.width // S, im.height // S), Image.LANCZOS).save(f"{out}/{name}.png", optimize=True)
# The mark: the strokes in xora-mark.svg, so a new logo only has to change there.
svg = open("system_files/usr/share/xora/xora-mark.svg").read()
d = re.search(r'd="([^"]+)"', svg)[1]; w = float(re.search(r'stroke-width="([\d.]+)"', svg)[1]); k = 240 * S / 24
im = Image.new("RGBA", (240 * S, 240 * S)); g = ImageDraw.Draw(im); r = w * k / 2
for x1, y1, x2, y2 in re.findall(r"M([\d.]+) ([\d.]+) L([\d.]+) ([\d.]+)", d):
    p = [(float(a) * k, float(b) * k) for a, b in ((x1, y1), (x2, y2))]; g.line(p, fill="white", width=int(w * k))
    for a, b in p: g.ellipse((a - r, b - r, a + r, b + r), fill="white")
done(im, "mark")
im = Image.new("RGBA", (600 * S, 80 * S)); ImageDraw.Draw(im).rounded_rectangle((2 * S, 2 * S, 598 * S, 78 * S), 38 * S, fill=(255, 255, 255, 26), outline=(255, 255, 255, 76), width=2 * S); done(im, "field")
im = Image.new("RGBA", (16 * S, 16 * S)); ImageDraw.Draw(im).ellipse((S, S, 15 * S, 15 * S), fill="white"); done(im, "dot")
for name, a in (("track", 46), ("bar", 255)):
    im = Image.new("RGBA", (400 * S, 8 * S)); ImageDraw.Draw(im).rounded_rectangle((0, 0, 400 * S - 1, 8 * S - 1), 4 * S, fill=(255, 255, 255, a)); done(im, name)
def words(name, text, size, alpha):
    f = ImageFont.truetype(font, size * S)
    try: f.set_variation_by_axes([500])
    except OSError: pass
    x1, _, x2, _ = f.getbbox(text); im = Image.new("RGBA", (x2 - x1 + 8 * S, int(size * 1.6) * S))
    ImageDraw.Draw(im).text((4 * S - x1, size * 0.15 * S), text, font=f, fill=(255, 255, 255, alpha)); done(im, name)
words("enter", "Enter your password", 30, 140)
words("again", "That password didn’t work. Try again.", 28, 217)
words("forgot", "Forgot it? Type your recovery key, with the capitals and dashes.", 28, 217)
words("caps", "Caps Lock is on", 28, 217)
