"""Build assets/cutscene/meridian_cutscene_atlas.png: one 1024 px atlas for all
Meridian cutscene meshes (docs/design/visual-upgrade-plan.md section 5).

Pure Python (zlib + struct), no Pillow needed. Deterministic: same colours on
every run. Regions are top-left pixel rectangles and match the UV table in
blender/cutscene_assets.py and assets/cutscene/cutscene_atlas_layout.json.

Run:  python blender/make_cutscene_atlas.py
"""

import json
import os
import random
import struct
import zlib

SIZE = 1024
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "assets", "cutscene")
OUT_PNG = os.path.join(OUT_DIR, "meridian_cutscene_atlas.png")
OUT_JSON = os.path.join(OUT_DIR, "cutscene_atlas_layout.json")

GOLD = (255, 200, 87)
PAPER = (245, 241, 232)
COBALT = (27, 59, 139)
CHARCOAL = (34, 36, 44)
RUST = (156, 88, 54)
DEEP_BLUE = (18, 30, 54)

# name: (x, y, w, h) in pixels, top-left origin
REGIONS = {
    "Toll": (0, 0, 256, 256),
    "TrainShell": (256, 0, 512, 256),
    "TowerWindows": (768, 0, 256, 256),
    "SeatFabric": (0, 256, 128, 128),
    "Metal": (128, 256, 128, 128),
    "Frame": (0, 384, 128, 128),
    "Strap": (128, 384, 128, 128),
    "Page": (0, 512, 128, 128),
    "Gold": (128, 512, 64, 64),
    "Skyline": (0, 640, 256, 256),
    "CrackGlow": (192, 576, 64, 64),
    "GiantHide": (192, 640, 64, 128),
}

px = [[(6, 8, 14) for _ in range(SIZE)] for _ in range(SIZE)]


def clamp(v):
    return max(0, min(255, int(round(v))))


def put(x, y, rgb):
    px[y][x] = (clamp(rgb[0]), clamp(rgb[1]), clamp(rgb[2]))


def fill(name, fn):
    x0, y0, w, h = REGIONS[name]
    for j in range(h):
        for i in range(w):
            put(x0 + i, y0 + j, fn(i / max(1, w - 1), j / max(1, h - 1), i, j))


def mix(a, b, t):
    return tuple(a[k] + (b[k] - a[k]) * t for k in range(3))


def draw_toll(u, v, i, j):
    # 4 colour blocks: gold, charcoal, paper, cobalt.
    block = (i * 4) // REGIONS["Toll"][2]
    return (GOLD, CHARCOAL, PAPER, COBALT)[min(3, block)]


def draw_train_shell(u, v, i, j):
    col = CHARCOAL
    if 0.08 < v < 0.2:
        col = RUST
    if 0.34 < v < 0.7 and (i % 128) > 14 and (i % 128) < 118:
        lit = (255, 226, 178)
        col = mix(lit, col, 0.15 + 0.5 * (1 - v))
    if (i % 170) in (0, 1, 2):
        col = (14, 15, 20)
    if 0.86 < v < 0.92:
        col = (42, 46, 58)
    return col


def draw_tower_windows(u, v, i, j):
    cols, rows = 8, 16
    cw, ch = REGIONS["TowerWindows"][2] / cols, REGIONS["TowerWindows"][3] / rows
    ci, cj = int(i / cw), int(j / ch)
    lu, lv = (i % cw) / cw, (j % ch) / ch
    if lu < 0.22 or lu > 0.78 or lv < 0.25 or lv > 0.75:
        return (10, 13, 22)
    rnd = random.Random(ci * 131 + cj * 977)
    roll = rnd.random()
    if roll < 0.18:
        return (255, 214, 150)
    if roll < 0.36:
        return (150, 200, 240)
    if roll < 0.48:
        return (96, 104, 132)
    return (18, 22, 36)


def draw_seat(u, v, i, j):
    edge = 1.0 - min(u, 1 - u, v, 1 - v) * 2
    noise = ((i * 7 + j * 13) % 11) / 11.0
    col = mix((44, 44, 54), (60, 58, 70), noise * 0.6)
    if edge < 0.12:
        col = mix(col, (92, 86, 96), 0.5)
    return col


def draw_metal(u, v, i, j):
    band = 0.5 + 0.5 * (1 - abs(u - 0.4) * 2)
    return mix((54, 62, 80), (128, 140, 164), band * 0.8)


def draw_frame(u, v, i, j):
    return mix((26, 28, 36), (48, 52, 66), 0.5 + 0.5 * v)


def draw_strap(u, v, i, j):
    weave = 1.0 if (i % 6) < 3 else 0.82
    return tuple(c * weave for c in (76, 84, 106))


def draw_page(u, v, i, j):
    line = 1.0
    if 0.14 < v < 0.86 and (int(v * 14) % 2 == 1) and 0.12 < u < 0.88:
        line = 0.82
    fold = 1.0 - 0.08 * abs(u - 0.5) * 2
    return tuple(c * line * fold for c in PAPER)


def draw_gold(u, v, i, j):
    return mix((214, 158, 52), (255, 226, 140), 0.75 - 0.5 * v + 0.22 * (1 - abs(u - 0.5) * 2))


def draw_skyline(u, v, i, j):
    return mix((20, 28, 48), (11, 14, 24), v)


def draw_crack_glow(u, v, i, j):
    band = 1 - abs(u - 0.5) * 2
    return mix((54, 70, 96), (196, 242, 255), band ** 2)


def draw_giant_hide(u, v, i, j):
    grain = ((i * 5 + j * 11) % 7) / 14.0
    return mix((4, 6, 12), (14, 20, 34), 0.3 + 0.5 * v + grain)


def write_png(path, width, height, rows):
    raw = bytearray()
    for row in rows:
        raw.append(0)
        for r, g, b in row:
            raw += bytes((r, g, b))

    def chunk(tag, data):
        body = tag + data
        return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body) & 0xFFFFFFFF)

    header = struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n")
        f.write(chunk(b"IHDR", header))
        f.write(chunk(b"IDAT", zlib.compress(bytes(raw), 9)))
        f.write(chunk(b"IEND", b""))


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    fill("Toll", draw_toll)
    fill("TrainShell", draw_train_shell)
    fill("TowerWindows", draw_tower_windows)
    fill("SeatFabric", draw_seat)
    fill("Metal", draw_metal)
    fill("Frame", draw_frame)
    fill("Strap", draw_strap)
    fill("Page", draw_page)
    fill("Gold", draw_gold)
    fill("Skyline", draw_skyline)
    fill("CrackGlow", draw_crack_glow)
    fill("GiantHide", draw_giant_hide)
    write_png(OUT_PNG, SIZE, SIZE, px)
    layout = {
        "image": "meridian_cutscene_atlas.png",
        "size": SIZE,
        "origin": "top-left pixels",
        "regions": {k: {"x": v[0], "y": v[1], "w": v[2], "h": v[3]} for k, v in REGIONS.items()},
    }
    with open(OUT_JSON, "w", encoding="utf-8", newline="\n") as f:
        json.dump(layout, f, indent=2)
        f.write("\n")
    print("wrote", OUT_PNG, os.path.getsize(OUT_PNG), "bytes")
    print("wrote", OUT_JSON)


if __name__ == "__main__":
    main()
