# -*- coding: utf-8 -*-
"""Park textures of the wave "phố thật", stream parks (plan docs/superpowers/plans/2026-11-19-rs-parks.md, T1).
Drawn entirely by code (Pillow + numpy): no photos, no AI images, no downloads. Deterministic (fixed seeds).

  park_lattice.png  256 x 256 RGBA  the super-tree lattice (SV5.2): white steel bars #F3F3F0 in a diamond grid with
                                    vertical members, transparent holes (alpha scissor). One tile = 1.5 m x 1.5 m.
  park_net.png      128 x 128 RGBA  the golf-range netting (R5.19): a sparse dark-green grid #3E6B3E, 4 x 4 meshes per
                                    tile (50 cm), mostly transparent. One tile = 2 m x 2 m.
  park_sand.png     256 x 256 RGB   white beach sand #EDE3CC (SV5.1) with grain, darker damp specks and soft wind ripples,
                                    tiles in both directions. One tile = 6 m x 6 m.
  park_paving.png   256 x 256 RGB   grey concrete paving #B9B6AE (SV5.2, SV5.1 path ring): 1 m x 0.5 m slabs in a stretcher
                                    bond, joints and a little mottling. One tile = 4 m x 4 m.

Each file gets a `.png.import` stub with importer="keep": the game loads images through FileAccess
(FPTUCampusBuilder.load_texture), so Godot ships them untouched.
Run:  python generate_park_textures.py
"""
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "assets", "textures")
STUB = '[remap]\n\nimporter="keep"\n'


def save(img: Image.Image, name: str) -> None:
    path = os.path.join(OUT_DIR, name)
    img.save(path, optimize=True)
    with open(path + ".import", "w", encoding="utf-8", newline="\n") as f:
        f.write(STUB)
    print("wrote", name, img.size, img.mode)


def hexrgb(h: str) -> tuple:
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def lattice() -> Image.Image:
    """Diamond lattice: two families of diagonal bars plus a vertical member every half tile. Drawn 4x and scaled down,
    so the bars stay anti-aliased in alpha (alpha scissor at 0.5 keeps them crisp)."""
    s = 1024
    img = Image.new("L", (s, s), 0)
    d = ImageDraw.Draw(img)
    bar = 34
    n = 4                               # diamonds across one tile
    step = s // n
    for k in range(-n, 2 * n + 1):      # wrap: lines that leave one side re-enter on the other
        x0 = k * step
        d.line([(x0, 0), (x0 + s, s)], fill=255, width=bar)
        d.line([(x0, s), (x0 + s, 0)], fill=255, width=bar)
    for k in range(0, n + 1):
        d.line([(k * step, 0), (k * step, s)], fill=255, width=bar + 8)
    # a horizontal ring every tile (the tree's hoops)
    d.line([(0, 0), (s, 0)], fill=255, width=bar + 16)
    d.line([(0, s), (s, s)], fill=255, width=bar + 16)
    a = img.resize((256, 256), Image.LANCZOS)
    rgb = np.zeros((256, 256, 3), np.float32)
    base = np.array(hexrgb("#F3F3F0"), np.float32)
    rgb[:] = base
    # a soft shade toward the bar edges reads as round steel in the vice look
    edge = np.array(a.filter(ImageFilter.GaussianBlur(2)), np.float32) / 255.0
    rgb *= (0.82 + 0.18 * edge)[..., None]
    out = np.dstack([np.clip(rgb, 0, 255).astype(np.uint8), np.array(a)])
    return Image.fromarray(out, "RGBA")


def net() -> Image.Image:
    s = 128
    a = np.zeros((s, s), np.uint8)
    col = hexrgb("#3E6B3E")
    cells = 4
    step = s // cells
    for k in range(cells):
        a[:, k * step:k * step + 2] = 235
        a[k * step:k * step + 2, :] = 235
    rgb = np.zeros((s, s, 3), np.uint8)
    rgb[:] = col
    return Image.fromarray(np.dstack([rgb, a]), "RGBA")


def tile_noise(rng: np.random.Generator, s: int, blur: float) -> np.ndarray:
    """Noise that tiles: blur a 3x3 repeat of random values and keep the middle."""
    n = rng.random((s, s)).astype(np.float32)
    big = np.tile(n, (3, 3))
    im = Image.fromarray((big * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(blur))
    arr = np.array(im, np.float32)[s:2 * s, s:2 * s] / 255.0
    arr -= arr.mean()
    return arr / (np.abs(arr).max() + 1e-6)


def sand() -> Image.Image:
    rng = np.random.default_rng(1512)
    s = 256
    base = np.array(hexrgb("#EDE3CC"), np.float32)
    yy, xx = np.mgrid[0:s, 0:s].astype(np.float32)
    ripple = np.sin((yy / s) * 2 * np.pi * 9 + np.sin((xx / s) * 2 * np.pi * 2) * 1.6) * 0.5 + 0.5
    low = tile_noise(rng, s, 6)
    grain = rng.random((s, s)).astype(np.float32) - 0.5
    shade = 1.0 + 0.035 * (ripple - 0.5) + 0.05 * low + 0.06 * grain
    rgb = base[None, None, :] * shade[..., None]
    specks = rng.random((s, s)) < 0.012
    rgb[specks] *= 0.82
    return Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB")


def paving() -> Image.Image:
    rng = np.random.default_rng(2020)
    s = 256
    base = np.array(hexrgb("#B9B6AE"), np.float32)
    low = tile_noise(rng, s, 10)
    grain = rng.random((s, s)).astype(np.float32) - 0.5
    rgb = base[None, None, :] * (1.0 + 0.05 * low + 0.04 * grain)[..., None]
    # 1 m x 0.5 m slabs on a 4 m tile: 64 px x 32 px, stretcher bond; each slab its own small tone shift
    slab_w, slab_h = 64, 32
    for row in range(s // slab_h):
        off = (slab_w // 2) * (row % 2)
        for col in range(-1, s // slab_w + 1):
            x0 = col * slab_w + off
            tone = 1.0 + (rng.random() - 0.5) * 0.06
            xs = np.arange(x0, x0 + slab_w) % s
            rgb[row * slab_h:(row + 1) * slab_h][:, xs] *= tone
    joint = np.array(hexrgb("#8E8B84"), np.float32)
    for row in range(s // slab_h):
        y = row * slab_h
        rgb[y:y + 2, :] = joint
        off = (slab_w // 2) * (row % 2)
        for col in range(-1, s // slab_w + 1):
            x = (col * slab_w + off) % s
            rgb[y:y + slab_h, x:x + 2] = joint
    return Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB")


def main() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    save(lattice(), "park_lattice.png")
    save(net(), "park_net.png")
    save(sand(), "park_sand.png")
    save(paving(), "park_paving.png")


if __name__ == "__main__":
    main()
