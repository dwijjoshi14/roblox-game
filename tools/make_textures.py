#!/usr/bin/env python3
"""Generate the MERIDIAN texture library.

Every map is a seamless PNG written to assets/textures/:
  - ten materials, each with albedo (ColorMap), normal (NormalMap) and roughness (RoughnessMap)
  - three 256 x 256 VFX sprite sheets (smoke puff, light shaft, dust mote)
  - a star field, a nebula gradient and a paper sheet

No downloads, no paid assets. Only Pillow and the Python standard library.
Run from the repo root:  python3 tools/make_textures.py
Every file is kept under 45 KB; if a map still will not fit it is written at 256 x 256
and the script prints DROPPED TO 256 for it. Helpers live in tools/texture_core.py and
the materials in tools/texture_maps.py.
"""

from __future__ import annotations

import math
import os
import random

from PIL import Image, ImageChops, ImageDraw, ImageFilter

from texture_core import OUT, SIZE, blend, clamp, fbm, mul, ramp, save_png, screen
from texture_maps import MATERIALS

# ------------------------------------------------------------------------- VFX sheets


def smoke_puff():
    """2 x 2 sheet of soft smoke puffs, 128 px per frame, RGBA with soft alpha."""
    sheet = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    for f in range(4):
        frame = Image.new("L", (128, 128), 0)
        d = ImageDraw.Draw(frame)
        rnd = random.Random(400 + f)
        for _ in range(9):
            cx = 64 + rnd.randrange(-16, 17)
            cy = 64 + rnd.randrange(-14, 15)
            r = rnd.randrange(18, 34)
            d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=rnd.randrange(90, 170))
        frame = frame.filter(ImageFilter.GaussianBlur(9))
        # Radial falloff so the frame fades to nothing at the edges.
        px = frame.load()
        for y in range(128):
            for x in range(128):
                dx = (x - 63.5) / 63.5
                dy = (y - 63.5) / 63.5
                fall = clamp(1.0 - math.sqrt(dx * dx + dy * dy))
                a = int(clamp(px[x, y] / 255.0 * fall * fall * 1.4) * 255)
                px[x, y] = a
        tint = Image.new("RGBA", (128, 128), (226, 232, 244, 255))
        tint.putalpha(frame)
        sheet.paste(tint, ((f % 2) * 128, (f // 2) * 128))
    return sheet


def light_shaft():
    """2 x 2 sheet of soft light shaft streaks, 128 px per frame."""
    sheet = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    for f in range(4):
        frame = Image.new("L", (128, 128), 0)
        d = ImageDraw.Draw(frame)
        rnd = random.Random(520 + f)
        for band in range(3):
            cx = 40 + band * 24 + rnd.randrange(-8, 9)
            w = rnd.randrange(6, 16)
            d.polygon([(cx - w, 0), (cx + w, 0), (cx + w + 18, 128), (cx - w + 18, 128)], fill=rnd.randrange(110, 200))
        frame = frame.filter(ImageFilter.GaussianBlur(6))
        px = frame.load()
        for y in range(128):
            fade_y = min(1.0, y / 22.0) * min(1.0, (127 - y) / 40.0)
            for x in range(128):
                a = int(clamp(px[x, y] / 255.0 * fade_y * 0.85) * 255)
                px[x, y] = a
        tint = Image.new("RGBA", (128, 128), (255, 236, 196, 255))
        tint.putalpha(frame)
        sheet.paste(tint, ((f % 2) * 128, (f // 2) * 128))
    return sheet


def dust_mote():
    """2 x 2 sheet of dust motes, 128 px per frame, soft round alpha."""
    sheet = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    for f in range(4):
        frame = Image.new("L", (128, 128), 0)
        d = ImageDraw.Draw(frame)
        rnd = random.Random(640 + f)
        spots = [(30, 92, 6), (88, 44, 9), (64, 70, 5), (40, 40, 3)]
        for sx, sy, sr in spots:
            x = (sx + rnd.randrange(-10, 11)) % 128
            y = (sy + rnd.randrange(-10, 11)) % 128
            r = sr + rnd.randrange(0, 3)
            d.ellipse([x - r, y - r, x + r, y + r], fill=rnd.randrange(130, 210))
            d.ellipse([x - r * 2, y - r * 2, x + r * 2, y + r * 2], fill=45)
        frame = frame.filter(ImageFilter.GaussianBlur(3.2))
        px = frame.load()
        for y in range(128):
            for x in range(128):
                dx = (x - 63.5) / 63.5
                dy = (y - 63.5) / 63.5
                fall = clamp(1.0 - (dx * dx + dy * dy))
                px[x, y] = int(clamp(px[x, y] / 255.0 * fall) * 255)
        tint = Image.new("RGBA", (128, 128), (255, 240, 210, 255))
        tint.putalpha(frame)
        sheet.paste(tint, ((f % 2) * 128, (f // 2) * 128))
    return sheet


def star_field():
    """512 star field with faint constellation dust, seam-free on both axes."""
    rnd = random.Random(700)
    base = ramp(fbm(711, base=3, octaves=3), [(0.0, (4, 7, 16)), (1.0, (12, 20, 40))])
    img = base.copy()
    px = img.load()
    for _ in range(900):
        x, y = rnd.randrange(0, SIZE), rnd.randrange(0, SIZE)
        b = rnd.uniform(0.25, 1.0) ** 2
        tint = (int(180 + 75 * b), int(208 + 40 * b), 255)
        r = 1 if b < 0.6 else 2
        for ox in (-SIZE, 0, SIZE):
            for oy in (-SIZE, 0, SIZE):
                for dx in range(-r, r + 1):
                    for dy in range(-r, r + 1):
                        if dx * dx + dy * dy <= r * r:
                            xx, yy = (x + dx + ox) % SIZE, (y + dy + oy) % SIZE
                            cur = px[xx, yy]
                            px[xx, yy] = (
                                int(clamp(cur[0] / 255.0 + tint[0] / 255.0 * b) * 255),
                                int(clamp(cur[1] / 255.0 + tint[1] / 255.0 * b) * 255),
                                int(clamp(cur[2] / 255.0 + tint[2] / 255.0 * b) * 255),
                            )
    return img


def paper_fibre():
    """256 paper sheet for the loading pages: soft mottle, warm fibres and flecks."""
    size = 256
    mottle = fbm(830, base=6, octaves=4, size=size)
    grain = fbm(841, base=48, octaves=2, size=size)
    base = ramp(
        blend(mottle, grain, 0.4),
        [(0.0, (214, 203, 178)), (0.5, (236, 227, 206)), (1.0, (249, 243, 226))],
    )
    fibres = Image.new("L", (size, size), 0)
    rnd = random.Random(850)
    lines = []
    for _ in range(420):
        x = rnd.randrange(0, size)
        y = rnd.randrange(0, size)
        ang = rnd.uniform(0, math.pi)
        length = rnd.randrange(6, 26)
        lines.append(((x, y, x + math.cos(ang) * length, y + math.sin(ang) * length), 1, rnd.randrange(40, 150)))
    # draw_lines wraps on SIZE, so draw at native size and wrap by hand.
    d = ImageDraw.Draw(fibres)
    for (x0, y0, x1, y1), width, fill in lines:
        for ox in (-size, 0, size):
            for oy in (-size, 0, size):
                d.line([(x0 + ox, y0 + oy), (x1 + ox, y1 + oy)], fill=fill, width=width)
    fibres = fibres.filter(ImageFilter.GaussianBlur(0.4))
    fleck = ramp(mottle, [(0.0, (160, 142, 112)), (1.0, (206, 192, 164))])
    img = blend(base, Image.composite(fleck, base, fibres), 0.55)
    # A few darker ink flecks.
    dots = Image.new("L", (size, size), 0)
    dd = ImageDraw.Draw(dots)
    for _ in range(90):
        x, y = rnd.randrange(0, size), rnd.randrange(0, size)
        r = rnd.choice([1, 1, 2])
        dd.ellipse([x - r, y - r, x + r, y + r], fill=rnd.randrange(40, 110))
    dots = dots.filter(ImageFilter.GaussianBlur(0.5))
    img = blend(img, Image.composite(fleck, img, dots), 0.4)
    return img


def nebula_gradient():
    """512 nebula cloud gradient, tileable, deep blue to violet with gold dust."""
    a = fbm(801, base=3, octaves=4, persistence=0.6)
    b = fbm(811, base=5, octaves=4, persistence=0.55)
    c = fbm(821, base=4, octaves=3)
    deep = ramp(c, [(0.0, (6, 10, 24)), (0.5, (16, 28, 66)), (1.0, (36, 52, 110))])
    violet = ramp(a, [(0.0, (18, 8, 44)), (0.6, (72, 44, 128)), (1.0, (126, 88, 186))])
    teal = ramp(b, [(0.0, (8, 28, 44)), (1.0, (40, 104, 132))])
    img = blend(deep, violet, 0.45)
    img = screen(img, teal.point(lambda v: int(v * 0.65)))
    # Warm gold dust in the brightest knots.
    hot = mul(a, b).point(lambda v: int(clamp((v / 255.0 - 0.32) * 2.4) * 255))
    img = screen(img, Image.merge("RGB", (hot, hot.point(lambda v: int(v * 0.8)), hot.point(lambda v: int(v * 0.45)))))
    return img


# ------------------------------------------------------------------------- main


def main() -> None:
    os.makedirs(OUT, exist_ok=True)
    report = []
    seed = 100
    for name, fn in MATERIALS.items():
        seed += 37
        albedo, normal, rough = fn(seed)
        for suffix, img in (("albedo", albedo), ("normal", normal), ("roughness", rough)):
            fname = f"{name}_{suffix}.png"
            size = save_png(img, fname)
            w = Image.open(os.path.join(OUT, fname)).size[0]
            report.append((fname, w, size))
            print(f"{fname:40s} {w}px {size / 1024:5.1f} KB")

    extras = {
        "vfx_smoke_puff.png": smoke_puff(),
        "vfx_light_shaft.png": light_shaft(),
        "vfx_dust_mote.png": dust_mote(),
        "sky_star_field.png": star_field(),
        "sky_nebula_gradient.png": nebula_gradient(),
        "paper_fibre.png": paper_fibre(),
    }
    for fname, img in extras.items():
        size = save_png(img, fname)
        w = Image.open(os.path.join(OUT, fname)).size[0]
        report.append((fname, w, size))
        print(f"{fname:40s} {w}px {size / 1024:5.1f} KB")

    over = [r for r in report if r[2] > 45 * 1024]
    print(f"\n{len(report)} files written to {OUT}. Over 45 KB: {len(over)}")
    if over:
        raise SystemExit("Files over the 45 KB limit: " + ", ".join(r[0] for r in over))


if __name__ == "__main__":
    main()
