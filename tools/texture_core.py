#!/usr/bin/env python3
"""Shared helpers for the MERIDIAN texture library generator.

Pure Pillow and the Python standard library: seamless value noise, colour ramps,
normal maps from height, wet puddle masks and the size-capped PNG writer.
"""

from __future__ import annotations

import math
import os
import random

from PIL import Image, ImageChops, ImageDraw, ImageFilter

SIZE = 512
OUT = os.path.join("assets", "textures")
PALETTE = {
    "charcoal": (8, 12, 20),
    "night": (11, 20, 38),
    "panel": (7, 17, 41),
    "gold": (255, 200, 87),
    "gold_hot": (255, 233, 173),
    "gold_deep": (176, 124, 40),
    "cyan": (79, 195, 247),
    "paper": (245, 241, 232),
    "warm": (255, 226, 176),
}

# ------------------------------------------------------------------------- helpers


def clamp(v: float, lo: float = 0.0, hi: float = 1.0) -> float:
    return lo if v < lo else hi if v > hi else v


def noise(lattice: int, seed: int, size: int = SIZE) -> Image.Image:
    """Seamless smooth value noise at the given lattice size (tiles on both axes)."""
    rnd = random.Random(seed)
    w = max(1, min(lattice, size))
    vals = [[rnd.random() for _ in range(w)] for _ in range(w)]
    im = Image.new("L", (w + 1, w + 1))
    for y in range(w + 1):
        row = vals[y % w]
        for x in range(w + 1):
            im.putpixel((x, y), int(row[x % w] * 255))
    return im.resize((size, size), Image.BICUBIC)


def fbm(seed: int, base: int = 4, octaves: int = 4, persistence: float = 0.55, size: int = SIZE) -> Image.Image:
    out = Image.new("L", (size, size), 0)
    amp = 1.0
    total = 0.0
    lattice = base
    for o in range(octaves):
        layer = noise(lattice, seed + o * 101, size)
        layer = layer.point(lambda v, a=amp: int(clamp(v / 255.0 * a) * 255))
        if total == 0.0:
            out = layer
        else:
            out = add(out, layer)
        total += amp
        amp *= persistence
        lattice *= 2
    scale = 1.0 / max(total, 0.001)
    return out.point(lambda v: int(clamp(v / 255.0 * scale) * 255))


def ramp(gray: Image.Image, stops: list[tuple[float, tuple[int, int, int]]]) -> Image.Image:
    """Map a greyscale image through a colour ramp."""
    lut_r, lut_g, lut_b = [], [], []
    for i in range(256):
        t = i / 255.0
        c = stops[0][1]
        for k in range(len(stops) - 1):
            t0, c0 = stops[k]
            t1, c1 = stops[k + 1]
            if t0 <= t <= t1:
                f = (t - t0) / max(t1 - t0, 1e-6)
                c = tuple(int(c0[j] + (c1[j] - c0[j]) * f) for j in range(3))
                break
        else:
            c = stops[-1][1]
        lut_r.append(c[0])
        lut_g.append(c[1])
        lut_b.append(c[2])
    if gray.mode == "L":
        gray = Image.merge("RGB", (gray, gray, gray))
    else:
        gray = gray.convert("RGB")
    r, g, b = gray.split()
    return Image.merge("RGB", (r.point(lut_r), g.point(lut_g), b.point(lut_b)))


def normal_from_height(height: Image.Image, strength: float = 2.0) -> Image.Image:
    """Seamless tangent-space normal map from a height map (R = X, G = Y, B = Z)."""
    src = height.tobytes()
    size = height.size[0]
    out = bytearray(size * size * 3)
    i = 0
    for y in range(size):
        ym = ((y - 1) % size) * size
        yp = ((y + 1) % size) * size
        row = y * size
        for x in range(size):
            xm = (x - 1) % size
            xp = (x + 1) % size
            dx = (src[row + xp] - src[row + xm]) / 255.0
            dy = (src[yp + x] - src[ym + x]) / 255.0
            nx = -dx * strength
            ny = dy * strength
            nz = 1.0
            ln = math.sqrt(nx * nx + ny * ny + nz * nz)
            out[i] = int(clamp(nx / ln * 0.5 + 0.5) * 255)
            out[i + 1] = int(clamp(ny / ln * 0.5 + 0.5) * 255)
            out[i + 2] = int(clamp(nz / ln * 0.5 + 0.5) * 255)
            i += 3
    return Image.frombytes("RGB", (size, size), bytes(out))


def blend(a: Image.Image, b: Image.Image, alpha: float) -> Image.Image:
    return ImageChops.blend(a.convert("RGB"), b.convert("RGB"), alpha)


def mix_mask(a: Image.Image, b: Image.Image, mask: Image.Image) -> Image.Image:
    """Pick a where mask is white and b where mask is black (soft edges)."""
    ma = a.mode if a.mode in ("RGB", "L") else "RGB"
    mb = b.mode if b.mode in ("RGB", "L") else "RGB"
    if ma != mb:
        if ma == "L":
            a = a.convert("RGB")
        if mb == "L":
            b = b.convert("RGB")
        ma = "RGB"
    if mask.mode != "L":
        mask = mask.convert("L")
    return Image.composite(a, b, mask)


def _compat(a: Image.Image, b: Image.Image) -> tuple[Image.Image, Image.Image]:
    if a.mode != b.mode:
        if a.mode == "L":
            a = a.convert("RGB")
        if b.mode == "L":
            b = b.convert("RGB")
        if a.mode != b.mode:
            a = a.convert("RGB")
            b = b.convert("RGB")
    return a, b


def add(a: Image.Image, b: Image.Image) -> Image.Image:
    a, b = _compat(a, b)
    return ImageChops.add(a, b)


def sub(a: Image.Image, b: Image.Image, scale: float = 1.0) -> Image.Image:
    a, b = _compat(a, b)
    return ImageChops.subtract(a, b, scale=scale)


def mul(a: Image.Image, b: Image.Image) -> Image.Image:
    a, b = _compat(a, b)
    return ImageChops.multiply(a, b)


def screen(a: Image.Image, b: Image.Image) -> Image.Image:
    a, b = _compat(a, b)
    return ImageChops.screen(a, b)


def draw_lines(img: Image.Image, lines: list[tuple[tuple[int, int, int, int], int, int]], wrap: bool = True) -> None:
    """Draw lines on an L image; wrap copies keep the tile seamless."""
    d = ImageDraw.Draw(img)
    for (x0, y0, x1, y1), width, fill in lines:
        for ox in (-SIZE, 0, SIZE):
            for oy in (-SIZE, 0, SIZE):
                if wrap or (ox == 0 and oy == 0):
                    d.line([(x0 + ox, y0 + oy), (x1 + ox, y1 + oy)], fill=fill, width=width)


def draw_dots(img: Image.Image, dots: list[tuple[int, int, int, int]], wrap: bool = True) -> None:
    d = ImageDraw.Draw(img)
    for x, y, r, fill in dots:
        for ox in (-SIZE, 0, SIZE):
            for oy in (-SIZE, 0, SIZE):
                if wrap or (ox == 0 and oy == 0):
                    d.ellipse([x + ox - r, y + oy - r, x + ox + r, y + oy + r], fill=fill)


def posterize(img: Image.Image, levels: int) -> Image.Image:
    if img.mode == "RGBA":
        r, g, b, a = img.split()
        return Image.merge("RGBA", (posterize(r, levels), posterize(g, levels), posterize(b, levels), a))
    if img.mode == "RGB":
        r, g, b = img.split()
        return Image.merge("RGB", (posterize(r, levels), posterize(g, levels), posterize(b, levels)))
    step = 255.0 / (levels - 1)
    return img.point(lambda v: int(round(v / step) * step))


def save_png(img: Image.Image, name: str, limit_kb: int = 45, allow_shrink: bool = True) -> int:
    """Save under the byte limit. Palette PNGs come first; 256 px only as a last resort."""
    path = os.path.join(OUT, name)
    limit = limit_kb * 1024

    def attempt(im: Image.Image) -> int:
        im.save(path, "PNG", optimize=True, compress_level=9)
        return os.path.getsize(path)

    size = attempt(img)
    if size <= limit:
        return size
    if img.mode != "RGBA":
        for colors in (256, 128, 64):
            q = img.convert("RGB").quantize(colors=colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
            size = attempt(q)
            if size <= limit:
                print(f"  palette {colors} colours for {name} -> {size / 1024:.1f} KB")
                return size
            q2 = posterize(img.convert("RGB"), 32).quantize(colors=colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
            size = attempt(q2)
            if size <= limit:
                print(f"  posterised + palette {colors} for {name} -> {size / 1024:.1f} KB")
                return size
    if allow_shrink and img.size[0] > 256:
        print(f"  DROPPED TO 256: {name}")
        small = img.resize((256, 256), Image.LANCZOS)
        size = attempt(small)
        if size <= limit:
            return size
        for colors in (256, 128, 64):
            if small.mode != "RGBA":
                size = attempt(small.quantize(colors=colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE))
                if size <= limit:
                    return size
    return os.path.getsize(path)


WET_PUDDLE = 0.55


def wet_masks(seed: int) -> tuple[Image.Image, Image.Image]:
    """Puddle mask (dark = smooth wet puddle) and ripple height, both seamless."""
    blot = fbm(seed, base=3, octaves=4)
    # Keep puddles in shape: push toward flat pools with soft edges.
    puddle = blot.point(lambda v: int(clamp((v / 255.0 - WET_PUDDLE) * 4.0 + 0.5) * 255))
    puddle = puddle.filter(ImageFilter.GaussianBlur(2))
    ripple = fbm(seed + 7, base=8, octaves=3)
    both = ImageChops.blend(puddle, ripple, 0.35)
    return puddle, both
