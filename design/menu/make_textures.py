#!/usr/bin/env python3
"""Generate the committed menu textures into assets/menu/.

Run from the repo root:
    python3 design/menu/make_textures.py

Files:
    window_grid.png  512 x 512  dark facade with lit window grid (near skyline)
    glow.png         128 x 128  soft round glow dot (dust, lamp halo, headlight)
    ring.png         128 x 128  soft expanding ring (rain splash on puddles)
    rain_streak.png   32 x 128  thin vertical rain streak

These are committed files. Upload them in Studio and paste the asset ids into
MenuData.Menu.Textures. With the slots empty the scene uses its part fallback.
No network, no paid services, deterministic output.
"""
from __future__ import annotations

import math
import os
import random

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "assets", "menu")
os.makedirs(OUT, exist_ok=True)


def window_grid() -> None:
    size = 512
    img = Image.new("RGBA", (size, size), (11, 18, 32, 255))
    px = img.load()
    rng = random.Random(87)
    cols, rows = 12, 16
    cell_w = size / cols
    cell_h = size / rows
    # Facade bands and pilasters.
    for y in range(size):
        row = int(y // cell_h)
        shade = 2 if row % 4 == 0 else 0
        for x in range(size):
            r, g, b, a = px[x, y]
            px[x, y] = (min(255, r + shade), min(255, g + shade), min(255, b + shade + 1), a)
    # Windows.
    for row in range(rows):
        for col in range(cols):
            x0 = int(col * cell_w + cell_w * 0.22)
            x1 = int((col + 1) * cell_w - cell_w * 0.22)
            y0 = int(row * cell_h + cell_h * 0.26)
            y1 = int((row + 1) * cell_h - cell_h * 0.32)
            roll = rng.random()
            if roll < 0.30:
                colour = (255, 200, 87)  # warm gold, the one warm light
                dim = rng.uniform(0.82, 1.0)
            elif roll < 0.46:
                colour = (191, 216, 255)  # cold star cyan
                dim = rng.uniform(0.55, 0.8)
            elif roll < 0.60:
                colour = (58, 74, 104)  # unlit glass
                dim = 1.0
            else:
                continue
            for y in range(y0, y1):
                for x in range(x0, x1):
                    # Soft vertical falloff inside each window.
                    v = (y - y0) / max(1, (y1 - y0 - 1))
                    fade = 1.0 - 0.28 * v
                    # Thin mullion cross.
                    if x == (x0 + x1) // 2 or y == (y0 + y1) // 2:
                        fade *= 0.55
                    r, g, b, a = px[x, y]
                    px[x, y] = (
                        min(255, int(colour[0] * dim * fade)),
                        min(255, int(colour[1] * dim * fade)),
                        min(255, int(colour[2] * dim * fade)),
                        a,
                    )
            # Window sill highlight.
            for x in range(x0, x1):
                yy = min(size - 1, y1 + 1)
                px[x, yy] = (20, 30, 48, 255)
    # Sparse extra dark windows so the grid does not read as a solid block.
    img = img.quantize(colors=64, method=Image.FASTOCTREE)
    img.save(os.path.join(OUT, "window_grid.png"), optimize=True)


def glow() -> None:
    size = 128
    img = Image.new("RGBA", (size, size), (255, 255, 255, 0))
    px = img.load()
    c = (size - 1) / 2
    for y in range(size):
        for x in range(size):
            d = math.hypot(x - c, y - c) / c
            if d >= 1:
                continue
            a = (1 - d) ** 2.2
            px[x, y] = (255, 255, 255, int(255 * a))
    img.save(os.path.join(OUT, "glow.png"), optimize=True)


def ring() -> None:
    size = 128
    img = Image.new("RGBA", (size, size), (255, 255, 255, 0))
    px = img.load()
    c = (size - 1) / 2
    for y in range(size):
        for x in range(size):
            d = math.hypot(x - c, y - c) / c
            band = 1 - abs(d - 0.78) / 0.16
            if band <= 0:
                continue
            a = band ** 1.6 * (0.35 + 0.65 * d)
            px[x, y] = (255, 255, 255, int(255 * min(1, a)))
    img.save(os.path.join(OUT, "ring.png"), optimize=True)


def rain_streak() -> None:
    w, h = 32, 128
    img = Image.new("RGBA", (w, h), (255, 255, 255, 0))
    px = img.load()
    c = (w - 1) / 2
    for y in range(h):
        v = y / (h - 1)
        fade = math.sin(v * math.pi) ** 1.4
        for x in range(w):
            d = abs(x - c) / c
            if d >= 1:
                continue
            a = fade * (1 - d) ** 2.4
            px[x, y] = (255, 255, 255, int(255 * min(1, a)))
    img.save(os.path.join(OUT, "rain_streak.png"), optimize=True)


if __name__ == "__main__":
    window_grid()
    glow()
    ring()
    rain_streak()
    for name in ("window_grid.png", "glow.png", "ring.png", "rain_streak.png"):
        path = os.path.join(OUT, name)
        print(f"{name}: {os.path.getsize(path)} bytes")
