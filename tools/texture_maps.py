#!/usr/bin/env python3
"""The ten MERIDIAN materials: each returns (albedo, normal, roughness) images."""

from __future__ import annotations

import math
import random

from PIL import Image, ImageChops, ImageDraw, ImageFilter

from texture_core import (
    SIZE,
    add,
    blend,
    clamp,
    draw_dots,
    draw_lines,
    fbm,
    mix_mask,
    mul,
    noise,
    normal_from_height,
    ramp,
    screen,
    sub,
    wet_masks,
)

# ------------------------------------------------------------------------- materials


def concrete_wet(seed: int):
    blot = fbm(seed, base=4, octaves=4)
    grain = fbm(seed + 11, base=32, octaves=2, persistence=0.5)
    puddle, ripple = wet_masks(seed + 21)

    # Slab joins every 256 px, wrapping at the tile edge.
    seams = Image.new("L", (SIZE, SIZE), 0)
    lines = []
    for p in (0, 256):
        lines += [((p, 0, p, SIZE - 1), 4, 255), ((0, p, SIZE - 1, p), 4, 255)]
    draw_lines(seams, lines)
    seams = seams.filter(ImageFilter.GaussianBlur(1.2))

    base = ramp(
        add(ImageChops.blend(blot, grain, 0.4), seams.point(lambda v: v // 4)),
        [
            (0.0, (17, 22, 31)),
            (0.35, (30, 37, 48)),
            (0.65, (42, 50, 62)),
            (1.0, (62, 70, 82)),
        ],
    )
    # Wet areas get darker and bluer.
    albedo = Image.composite(mul(base, Image.new("RGB", (SIZE, SIZE), (150, 168, 196))), base, puddle)

    height = add(grain.point(lambda v: v // 3), sub(Image.new("L", (SIZE, SIZE), 160), seams))
    height = ImageChops.blend(height, sub(ripple, Image.new("L", (SIZE, SIZE), 110)), 0.25)
    height = sub(height, puddle.point(lambda v: v // 3))
    normal = normal_from_height(height, 2.2)

    rough_dry = ImageChops.blend(grain.point(lambda v: 110 + v // 3), blot.point(lambda v: 150 + v // 4), 0.5)
    rough = mix_mask(puddle.point(lambda v: 34), rough_dry, puddle)
    return albedo, normal, rough.convert("RGB")


def steel_plate_rust(seed: int):
    plate = fbm(seed, base=3, octaves=3)
    grain = fbm(seed + 5, base=48, octaves=2)
    rust_noise = fbm(seed + 9, base=5, octaves=4, persistence=0.6)
    rust = rust_noise.point(lambda v: int(clamp((v / 255.0 - 0.5) * 3.2) * 255))

    rivets = Image.new("L", (SIZE, SIZE), 0)
    dots = []
    for i in range(8):
        p = 32 + i * 64
        for xy in ((p, 32), (p, 480), (32, p), (480, p)):
            dots.append((xy[0], xy[1], 6, 220))
    draw_dots(rivets, dots)
    rivets = rivets.filter(ImageFilter.GaussianBlur(1.0))

    # Panel seams at the tile edges.
    seam = Image.new("L", (SIZE, SIZE), 0)
    draw_lines(seam, [((0, 3, SIZE - 1, 3), 5, 200), ((3, 0, 3, SIZE - 1), 5, 200)])
    seam = seam.filter(ImageFilter.GaussianBlur(1.0))

    steel = ramp(
        ImageChops.blend(plate, grain, 0.35),
        [(0.0, (42, 48, 58)), (0.5, (62, 70, 82)), (1.0, (92, 100, 112))],
    )
    rust_col = ramp(rust_noise, [(0.0, (72, 34, 18)), (0.5, (128, 62, 24)), (1.0, (176, 96, 36))])
    albedo = Image.composite(rust_col, steel, rust)
    albedo = sub(albedo, seam.point(lambda v: v // 4))
    albedo = add(albedo, rivets.point(lambda v: v // 2))

    height = ImageChops.blend(grain, rust_noise, 0.4)
    height = add(height, rivets.point(lambda v: v))
    height = sub(height, seam, scale=2)
    normal = normal_from_height(height, 2.6)

    rough = ImageChops.blend(
        Image.new("L", (SIZE, SIZE), 92),
        ImageChops.blend(rust.point(lambda v: 170 + v // 4), grain, 0.3),
        0.75,
    )
    rough = mix_mask(rust.point(lambda v: 80), rough, rust)
    return albedo, normal, rough.convert("RGB")


def station_tile(seed: int):
    rnd = random.Random(seed + 3)
    field = fbm(seed, base=4, octaves=3)
    grout_n = fbm(seed + 13, base=24, octaves=2)

    tile_size = 128
    grout = Image.new("L", (SIZE, SIZE), 0)
    lines = []
    for i in range(0, SIZE + 1, tile_size):
        lines += [((i, 0, i, SIZE - 1), 5, 255), ((0, i, SIZE - 1, i), 5, 255)]
    draw_lines(grout, lines)
    grout = grout.filter(ImageFilter.GaussianBlur(0.8))

    # Chips and cracks near grout lines.
    chips = Image.new("L", (SIZE, SIZE), 0)
    dots = []
    cracks = []
    for _ in range(26):
        gx = rnd.randrange(0, SIZE // tile_size) * tile_size
        gy = rnd.randrange(0, SIZE // tile_size) * tile_size
        side = rnd.choice([0, 1])
        off = rnd.randrange(16, tile_size - 16)
        x, y = (gx, gy + off) if side == 0 else (gx + off, gy)
        dots.append(((x + rnd.randrange(-8, 8)) % SIZE, (y + rnd.randrange(-8, 8)) % SIZE, rnd.randrange(4, 9), 220))
    for _ in range(7):
        x, y = rnd.randrange(0, SIZE), rnd.randrange(0, SIZE)
        ang = rnd.uniform(0, math.tau)
        cracks.append(((x, y, x + math.cos(ang) * rnd.randrange(28, 70), y + math.sin(ang) * rnd.randrange(28, 70)), 2, 210))
    draw_dots(chips, dots)
    draw_lines(chips, cracks)
    chips = chips.filter(ImageFilter.GaussianBlur(0.7))

    glaze = ramp(
        ImageChops.blend(field, grout_n, 0.3),
        [(0.0, (198, 190, 168)), (0.5, (222, 214, 190)), (1.0, (242, 235, 214))],
    )
    cream = glaze
    green_stripe = Image.new("RGB", (SIZE, SIZE), (44, 92, 96))
    # One band row of teal tiles, two rows up, reads as a station tile scheme.
    band = Image.new("L", (SIZE, SIZE), 0)
    ImageDraw.Draw(band).rectangle([0, 128, SIZE, 255], fill=255)
    albedo = Image.composite(green_stripe, cream, band)
    albedo = ImageChops.blend(albedo, ramp(field, [(0.0, (18, 18, 16)), (1.0, (150, 140, 118))]), 0.18)
    grout_col = ramp(grout_n, [(0.0, (26, 26, 28)), (1.0, (58, 56, 54))])
    albedo = Image.composite(grout_col, albedo, grout)
    chip_col = ramp(grout_n, [(0.0, (96, 76, 58)), (1.0, (150, 124, 98))])
    albedo = Image.composite(chip_col, albedo, chips)

    height = Image.new("L", (SIZE, SIZE), 190)
    height = sub(height, grout, scale=2)
    height = sub(height, chips, scale=2)
    height = add(height, fbm(seed + 31, base=32, octaves=2).point(lambda v: v // 8))
    normal = normal_from_height(height, 2.0)

    rough = ImageChops.blend(
        Image.new("L", (SIZE, SIZE), 42),
        fbm(seed + 17, base=6, octaves=3).point(lambda v: 30 + v // 2),
        0.35,
    )
    rough = mix_mask(grout.point(lambda v: 205), rough, grout)
    rough = mix_mask(chips.point(lambda v: 175), rough, chips)
    return albedo, normal, rough.convert("RGB")


def brass_patina(seed: int):
    brushed = Image.new("L", (SIZE, SIZE), 0)
    rnd = random.Random(seed + 2)
    lines = []
    for _ in range(150):
        y = rnd.randrange(0, SIZE)
        x = rnd.randrange(0, SIZE)
        length = rnd.randrange(40, 180)
        lines.append(((x, y, x + length, y + rnd.randrange(-1, 2)), 1, rnd.randrange(60, 150)))
    draw_lines(brushed, lines, wrap=False)
    brushed = brushed.filter(ImageFilter.GaussianBlur(0.6))

    cloud = fbm(seed + 9, base=5, octaves=4, persistence=0.6)
    patina_noise = fbm(seed + 21, base=6, octaves=4)
    patina_mask = patina_noise.point(lambda v: int(clamp((v / 255.0 - 0.52) * 3.5) * 255))

    gold = ramp(
        ImageChops.blend(cloud, brushed, 0.25),
        [(0.0, (116, 82, 34)), (0.45, (176, 132, 58)), (0.75, (220, 178, 92)), (1.0, (246, 214, 138))],
    )
    patina = ramp(
        patina_noise,
        [(0.0, (30, 74, 62)), (0.5, (56, 118, 96)), (1.0, (104, 160, 128))],
    )
    albedo = Image.composite(patina, gold, patina_mask)
    albedo = mix_mask(gold, albedo, patina_mask.point(lambda v: 255 - v // 2))

    height = add(brushed, patina_mask.point(lambda v: v // 2))
    normal = normal_from_height(height, 1.4)

    rough = ImageChops.blend(
        Image.new("L", (SIZE, SIZE), 78),
        patina_mask.point(lambda v: 168 + v // 6),
        0.85,
    )
    rough = add(rough, brushed.point(lambda v: v // 3))
    return albedo, normal, rough.convert("RGB")


def carriage_enamel(seed: int):
    paint = fbm(seed, base=4, octaves=3)
    streak_noise = fbm(seed + 7, base=6, octaves=4)
    rnd = random.Random(seed + 5)

    # Vertical grime streaks: draw thin soft columns and blur vertically.
    streaks = Image.new("L", (SIZE, SIZE), 0)
    d = ImageDraw.Draw(streaks)
    for _ in range(46):
        x = rnd.randrange(0, SIZE)
        y = rnd.randrange(0, SIZE)
        length = rnd.randrange(40, 160)
        alpha = rnd.randrange(40, 130)
        w = rnd.randrange(1, 4)
        for ox in (-SIZE, 0, SIZE):
            d.rectangle([x + ox, y, x + ox + w, y + length], fill=alpha)
    streaks = streaks.filter(ImageFilter.GaussianBlur(1.6))

    # Panel seam line near the bottom edge (wraps).
    seam = Image.new("L", (SIZE, SIZE), 0)
    draw_lines(seam, [((0, 500, SIZE - 1, 500), 3, 200), ((500, 0, 500, SIZE - 1), 3, 120)])
    seam = seam.filter(ImageFilter.GaussianBlur(0.8))

    enamel = ramp(
        ImageChops.blend(paint, streak_noise, 0.35),
        [(0.0, (10, 34, 46)), (0.5, (16, 58, 74)), (1.0, (32, 92, 108))],
    )
    grime_col = ramp(streak_noise, [(0.0, (24, 22, 20)), (1.0, (62, 52, 40))])
    grime_amount = mul(streaks, streak_noise.point(lambda v: 150 + v // 3))
    albedo = Image.composite(grime_col, enamel, grime_amount.point(lambda v: int(v * 0.85)))
    albedo = sub(albedo, seam.point(lambda v: v // 5))
    # A thin gold belt line near the top edge.
    belt = Image.new("L", (SIZE, SIZE), 0)
    ImageDraw.Draw(belt).rectangle([0, 84, SIZE, 90], fill=255)
    albedo = Image.composite(Image.new("RGB", (SIZE, SIZE), (226, 184, 106)), albedo, belt)
    albedo = ImageChops.blend(albedo, Image.new("RGB", (SIZE, SIZE), (8, 14, 24)), 0.06)

    height = add(fbm(seed + 13, base=32, octaves=2).point(lambda v: v // 4), streak_noise.point(lambda v: v // 10))
    height = sub(height, seam, scale=2)
    normal = normal_from_height(height, 1.2)

    rough = ImageChops.blend(
        Image.new("L", (SIZE, SIZE), 70),
        streak_noise.point(lambda v: 70 + v // 3),
        0.5,
    )
    rough = add(rough, grime_amount.point(lambda v: v // 2))
    return albedo, normal, rough.convert("RGB")


def carriage_glass(seed: int):
    smudge_noise = fbm(seed, base=4, octaves=4)
    smudge = smudge_noise.point(lambda v: int(clamp((v / 255.0 - 0.45) * 2.6) * 255))
    rnd = random.Random(seed + 4)
    marks = Image.new("L", (SIZE, SIZE), 0)
    lines = []
    for _ in range(90):
        x = rnd.randrange(0, SIZE)
        y = rnd.randrange(0, SIZE)
        length = rnd.randrange(10, 46)
        dx = rnd.randrange(-6, 7)
        lines.append(((x, y, x + dx, y + length), rnd.choice([1, 1, 2]), rnd.randrange(70, 190)))
    draw_lines(marks, lines)
    marks = marks.filter(ImageFilter.GaussianBlur(0.7))
    drops = Image.new("L", (SIZE, SIZE), 0)
    dots = []
    for _ in range(70):
        dots.append((rnd.randrange(0, SIZE), rnd.randrange(0, SIZE), rnd.choice([2, 2, 3, 4]), rnd.randrange(110, 230)))
    draw_dots(drops, dots)
    drops = drops.filter(ImageFilter.GaussianBlur(0.9))

    glass = ramp(
        ImageChops.blend(smudge_noise, fbm(seed + 8, base=16, octaves=2), 0.3),
        [(0.0, (9, 20, 34)), (0.5, (16, 40, 62)), (1.0, (30, 68, 96))],
    )
    albedo = mix_mask(Image.new("RGB", (SIZE, SIZE), (206, 224, 240)), glass, marks)
    albedo = mix_mask(Image.new("RGB", (SIZE, SIZE), (224, 238, 250)), albedo, drops)

    height = ImageChops.blend(smudge, marks, 0.5)
    height = add(height, drops)
    normal = normal_from_height(height, 1.5)

    rough = ImageChops.blend(
        Image.new("L", (SIZE, SIZE), 34),
        smudge.point(lambda v: 50 + v // 2),
        0.75,
    )
    rough = add(rough, marks.point(lambda v: v // 2))
    rough = mix_mask(drops.point(lambda v: 40), rough, drops)
    return albedo, normal, rough.convert("RGB")


def wet_cloth(seed: int):
    weave_a = Image.new("L", (SIZE, SIZE), 0)
    weave_b = Image.new("L", (SIZE, SIZE), 0)
    lines_a, lines_b = [], []
    step = 8
    for i in range(0, SIZE, step):
        lines_a.append(((0, i, SIZE - 1, i), 3, 170))
        lines_b.append(((i, 0, i, SIZE - 1), 3, 170))
    draw_lines(weave_a, lines_a)
    draw_lines(weave_b, lines_b)
    weave = ImageChops.blend(weave_a, weave_b, 0.5).filter(ImageFilter.GaussianBlur(0.7))
    fold = fbm(seed, base=3, octaves=4, persistence=0.6)
    damp = fbm(seed + 17, base=4, octaves=4)
    damp_mask = damp.point(lambda v: int(clamp((v / 255.0 - 0.5) * 3.0) * 255))

    cloth = ramp(
        ImageChops.blend(fold, weave, 0.35),
        [(0.0, (20, 18, 30)), (0.4, (42, 36, 54)), (0.75, (72, 58, 82)), (1.0, (104, 86, 110))],
    )
    wet_col = ramp(damp, [(0.0, (12, 14, 26)), (1.0, (34, 34, 56))])
    albedo = Image.composite(wet_col, cloth, damp_mask)

    height = add(weave, fold.point(lambda v: v // 2))
    normal = normal_from_height(height, 2.2)

    rough = ImageChops.blend(
        ImageChops.blend(
            Image.new("L", (SIZE, SIZE), 190),
            weave.point(lambda v: 150 + v // 3),
            0.4,
        ),
        damp_mask.point(lambda v: 58),
        0.8,
    )
    return albedo, normal, rough.convert("RGB")


def timber_platform(seed: int):
    grain_n = fbm(seed, base=8, octaves=4, persistence=0.6)
    rnd = random.Random(seed + 6)
    grain = Image.new("L", (SIZE, SIZE), 0)
    lines = []
    for _ in range(140):
        y = rnd.randrange(0, SIZE)
        x = rnd.randrange(0, SIZE)
        length = rnd.randrange(60, 220)
        lines.append(((x, y, x + length, y + rnd.randrange(-2, 3)), 1, rnd.randrange(60, 160)))
    draw_lines(grain, lines)
    grain = grain.filter(ImageFilter.GaussianBlur(0.6))

    # Four planks, gaps between them, wrapped.
    plank_gap = Image.new("L", (SIZE, SIZE), 0)
    lines = []
    for i in range(0, SIZE + 1, 128):
        lines.append(((0, i, SIZE - 1, i), 4, 255))
    draw_lines(plank_gap, lines)
    plank_gap = plank_gap.filter(ImageFilter.GaussianBlur(0.8))

    # Worn paint: blotchy chips showing bare wood.
    wear_n = fbm(seed + 23, base=5, octaves=4)
    wear = wear_n.point(lambda v: int(clamp((v / 255.0 - 0.56) * 4.5) * 255))
    paint = ramp(
        ImageChops.blend(grain_n, grain, 0.4),
        [(0.0, (128, 92, 28)), (0.5, (176, 132, 44)), (1.0, (210, 166, 64))],
    )
    wood = ramp(grain_n, [(0.0, (42, 28, 18)), (0.5, (74, 52, 32)), (1.0, (112, 82, 50))])
    albedo = Image.composite(wood, paint, wear)
    gap_col = ramp(grain_n, [(0.0, (12, 10, 8)), (1.0, (30, 24, 18))])
    albedo = Image.composite(gap_col, albedo, plank_gap)

    height = add(grain, grain_n.point(lambda v: v // 3))
    height = sub(height, plank_gap, scale=2)
    height = sub(height, wear.point(lambda v: v // 2))
    normal = normal_from_height(height, 2.4)

    rough = ImageChops.blend(
        Image.new("L", (SIZE, SIZE), 146),
        wear.point(lambda v: 188 + v // 8),
        0.7,
    )
    rough = add(rough, plank_gap.point(lambda v: v // 2))
    return albedo, normal, rough.convert("RGB")


def soot_stone(seed: int):
    block_n = fbm(seed, base=4, octaves=4)
    fine = fbm(seed + 9, base=32, octaves=2)
    soot_n = fbm(seed + 15, base=6, octaves=4)

    mortar = Image.new("L", (SIZE, SIZE), 0)
    lines = []
    for row, y in enumerate(range(0, SIZE + 1, 128)):
        lines.append(((0, y, SIZE - 1, y), 5, 255))
        offset = 64 if row % 2 else 0
        for x in range(offset, SIZE + 1, 128):
            lines.append(((x, y, x, y + 128), 5, 255))
    draw_lines(mortar, lines)
    mortar = mortar.filter(ImageFilter.GaussianBlur(0.8))

    pits = Image.new("L", (SIZE, SIZE), 0)
    rnd = random.Random(seed + 4)
    dots = [(rnd.randrange(0, SIZE), rnd.randrange(0, SIZE), rnd.randrange(1, 4), rnd.randrange(100, 220)) for _ in range(260)]
    draw_dots(pits, dots)
    pits = pits.filter(ImageFilter.GaussianBlur(0.5))

    stone = ramp(
        ImageChops.blend(block_n, soot_n, 0.4),
        [(0.0, (14, 15, 18)), (0.45, (30, 32, 38)), (0.8, (52, 54, 62)), (1.0, (78, 80, 88))],
    )
    soot = ramp(soot_n, [(0.0, (8, 8, 10)), (1.0, (26, 24, 24))])
    soot_mask = soot_n.point(lambda v: int(clamp((v / 255.0 - 0.4) * 1.8) * 255))
    albedo = Image.composite(soot, stone, soot_mask)
    albedo = mix_mask(Image.new("RGB", (SIZE, SIZE), (6, 6, 8)), albedo, mortar)
    albedo = sub(albedo, pits.point(lambda v: v // 4))

    height = ImageChops.blend(block_n, fine, 0.3)
    height = sub(height, mortar, scale=2)
    height = sub(height, pits, scale=1)
    normal = normal_from_height(height, 2.6)

    rough = ImageChops.blend(
        Image.new("L", (SIZE, SIZE), 204),
        soot_mask.point(lambda v: 150 + v // 4),
        0.55,
    )
    rough = add(rough, fine.point(lambda v: v // 5))
    return albedo, normal, rough.convert("RGB")


def gold_leaf(seed: int):
    hammer = fbm(seed, base=3, octaves=4)
    fine = fbm(seed + 5, base=64, octaves=1)
    rnd = random.Random(seed + 8)
    scratches = Image.new("L", (SIZE, SIZE), 0)
    lines = []
    for _ in range(170):
        x = rnd.randrange(0, SIZE)
        y = rnd.randrange(0, SIZE)
        ang = rnd.uniform(-0.5, 0.5) + (0 if rnd.random() > 0.2 else math.pi / 2)
        length = rnd.randrange(14, 120)
        lines.append(((x, y, x + math.cos(ang) * length, y + math.sin(ang) * length), 1, rnd.randrange(70, 200)))
    draw_lines(scratches, lines)
    scratches = scratches.filter(ImageFilter.GaussianBlur(0.5))

    albedo = ramp(
        ImageChops.blend(hammer, fine, 0.3),
        [(0.0, (128, 86, 22)), (0.4, (190, 142, 50)), (0.75, (232, 186, 84)), (1.0, (255, 228, 150))],
    )
    albedo = mix_mask(Image.new("RGB", (SIZE, SIZE), (255, 246, 214)), albedo, scratches)

    height = add(hammer, fine.point(lambda v: v // 4))
    height = sub(height, scratches, scale=2)
    normal = normal_from_height(height, 1.8)

    rough = ImageChops.blend(
        ImageChops.blend(
            Image.new("L", (SIZE, SIZE), 52),
            hammer.point(lambda v: 44 + v // 5),
            0.5,
        ),
        scratches.point(lambda v: 126),
        0.75,
    )
    return albedo, normal, rough.convert("RGB")


MATERIALS = {
    "concrete_wet": concrete_wet,
    "steel_plate_rust": steel_plate_rust,
    "station_tile": station_tile,
    "brass_patina": brass_patina,
    "carriage_enamel": carriage_enamel,
    "carriage_glass": carriage_glass,
    "wet_cloth": wet_cloth,
    "timber_platform": timber_platform,
    "soot_stone": soot_stone,
    "gold_leaf": gold_leaf,
}
