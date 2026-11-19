# -*- coding: utf-8 -*-
"""Calm ground texture for the Xavalo City art style (Wave 8 city, spec 14.4), drawn by code only (numpy + Pillow): no
photo, no AI image, no download.

  city_ground_vice.png   512 x 512, one tile = 8 m x 8 m (64 px/m), tiles both ways: two flat tones of a dusty
                         green in small soft-edged patches (about 1 m and 0.5 m, so they average out at distance and
                         the 8 m repeat shows no grid from the air) and small drawn grass tufts spread evenly (one per
                         jittered 0.5 m cell). No noise grain: the old lawn photo-like texture repeated every 3.5 m and
                         read as a busy carpet under the city. MapBuilder
                         tints it per material and per ground set (GROUND_SETS: A dusty olive, B calm green).

Writes the PNG and, when missing, its .import stub (importer="keep": the project loads it with FileAccess).
Run:  python generate_ground_textures.py      (check: python tests/test_city_textures.py)
"""
import os
import random

import numpy as np
from PIL import Image, ImageDraw

OUT_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "assets", "textures")
SIZE = 512                 # px, 8 m at 64 px/m
TONE_A = (146, 156, 108)   # the main tone
TONE_B = (139, 149, 103)   # the second tone of the patches (close: no visible 8 m pattern from the air)
TUFT_DARK = (108, 122, 80)
TUFT_LIGHT = (166, 174, 120)


def save(im, name):
    path = os.path.join(OUT_DIR, name)
    im.save(path)
    imp = path + ".import"
    if not os.path.exists(imp):
        with open(imp, "w", encoding="utf-8", newline="\n") as f:
            f.write('[remap]\n\nimporter="keep"\n')
    print("  wrote", name)


def periodic_field(size, cells, seed):
    """A smooth periodic field 0..1: random values on a cells x cells lattice, tiled 3 x 3 and upscaled bicubic, the
    middle tile cut out (so the result wraps both ways)."""
    rng = np.random.default_rng(seed)
    small = rng.random((cells, cells)).astype(np.float32)
    big = Image.fromarray((np.tile(small, (3, 3)) * 255).astype(np.uint8), "L").resize((size * 3, size * 3), Image.BICUBIC)
    return np.asarray(big, dtype=np.float32)[size:2 * size, size:2 * size] / 255.0


def make_ground():
    f = periodic_field(SIZE, 8, 5) * 0.6 + periodic_field(SIZE, 16, 6) * 0.4   # no 4 x 4 lattice: one dark blob per tile
                                                                              # survived the mips as an 8 m checker
    t = np.clip((f - 0.48) / 0.08, 0.0, 1.0)[..., None]          # two tones with a soft 0.6 m edge
    a = np.array(TONE_A, np.float32) * (1.0 - t) + np.array(TONE_B, np.float32) * t
    im = Image.fromarray(np.clip(np.round(a), 0, 255).astype(np.uint8), "RGB")
    d = ImageDraw.Draw(im)
    rng = random.Random(1986)
    cell = SIZE / 16.0
    for gi in range(16 * 16):                                     # small tufts, one per jittered 0.5 m cell: 3 to 5 blades
        x = (gi % 16 + rng.uniform(0.15, 0.85)) * cell
        y = (gi // 16 + rng.uniform(0.15, 0.85)) * cell
        col = TUFT_DARK if rng.random() < 0.65 else TUFT_LIGHT
        blades = rng.randint(3, 5)
        h = rng.uniform(5, 10)
        for k in range(blades):
            ang = (k - (blades - 1) / 2.0) * 0.38 + rng.uniform(-0.12, 0.12)
            tip = (x + np.sin(ang) * h, y - np.cos(ang) * h)
            for dx in (-SIZE, 0, SIZE):
                for dy in (-SIZE, 0, SIZE):
                    d.line([(x + dx, y + dy), (tip[0] + dx, tip[1] + dy)], fill=col, width=2)
    save(im, "city_ground_vice.png")


if __name__ == "__main__":
    make_ground()
    print("DONE")
