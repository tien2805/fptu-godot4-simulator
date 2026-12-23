#!/usr/bin/env python3
"""
Sky textures of Wave 11 (stream look3), drawn by code (numpy + Pillow, no image model, no photo):

  sky_clouds.png    1024 x 512, tiles in x. R = cloud banks (each bank has its own strength 0.45..1, so the shader's
                    `cover` keeps few or many), G = how lit (tops 1, flat undersides 0), B = high thin streaks.
  skyline_ring.png  2048 x 128, tiles in x. R = the far row of buildings, G = the near row, B = lit windows.
  puddle.png        256 x 256. RGB white, A = one puddle blob (RainNight).

Run:  python generate_sky_textures.py      (seed 1114, the output is the same every time)
"""
import os
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "assets", "textures")


def wrap_blur(a, rx, ry):
    """Gaussian blur that tiles in x (numpy float array)."""
    h, w = a.shape
    pad = int(max(rx, ry) * 3) + 1
    big = np.concatenate([a[:, -pad:], a, a[:, :pad]], axis=1)
    im = Image.fromarray(np.clip(big * 255.0, 0, 255).astype(np.uint8))
    if rx == ry:
        im = im.filter(ImageFilter.GaussianBlur(rx))
    else:
        im = im.resize((max(1, int(im.width / (rx / ry))), im.height), Image.BILINEAR).filter(ImageFilter.GaussianBlur(ry)).resize(im.size, Image.BILINEAR)
    return np.asarray(im, dtype=np.float32)[:, pad:pad + w] / 255.0


def make_clouds():
    rng = random.Random(1114)
    w, h = 1024, 512
    r = np.zeros((h, w), np.float32)
    g = np.zeros((h, w), np.float32)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    # rows of banks: small and many near the horizon (bottom), a few big ones higher up
    rows = [(470, 15, 0.34), (425, 11, 0.5), (350, 8, 0.78), (250, 6, 1.05), (150, 4, 1.2)]
    order = 0
    for base_y, count, size in rows[::-1]:
        for k in range(count):
            order += 1
            cx = (k + rng.uniform(0.1, 0.9)) * w / count
            by = base_y + rng.uniform(-22, 22)
            strength = rng.choice([1.0, 0.92, 0.8, 0.7, 0.6, 0.52, 0.46])
            length = rng.uniform(70, 140) * size
            shape = np.zeros((h, w), np.float32)
            light = np.zeros((h, w), np.float32)
            n = rng.randint(6, 10)
            for i in range(n):
                t = (i + 0.5) / n * 2.0 - 1.0
                rad = (1.0 - t * t * 0.75) * rng.uniform(26, 46) * size
                px = cx + t * length
                py = by - rad * rng.uniform(0.35, 0.75)
                dx = np.abs(xx - px)
                dx = np.minimum(dx, w - dx)
                d = np.sqrt((dx / 1.35) ** 2 + (yy - py) ** 2) / rad
                blob = np.clip((1.0 - d) * 5.0, 0.0, 1.0)
                shape = np.maximum(shape, blob)
                light = np.maximum(light, blob * np.clip(0.62 - (yy - py) / rad * 0.62, 0.0, 1.0))
            shape *= np.clip((by - yy) / (5.0 * size + 2.0), 0.0, 1.0)      # the flat underside
            soft = wrap_blur(shape, 2.0, 2.0)
            m = soft * strength
            keep = m >= r
            g = np.where(keep, light, g)
            r = np.maximum(r, m)
    g = wrap_blur(g, 3.0, 3.0)
    # high streaks: long thin strokes, tiling
    im = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(im)
    for _ in range(46):
        x = rng.uniform(0, w)
        y = rng.uniform(16, h - 16)
        ln = rng.uniform(90, 320)
        a = rng.randint(70, 220)
        for s in range(rng.randint(2, 5)):
            oy = rng.uniform(-9, 9)
            ox = rng.uniform(-40, 40)
            pts = [(x + ox + ln * t, y + oy + 7 * np.sin(t * 3.0 + s)) for t in np.linspace(0, 1, 9)]
            for sh in (-w, 0, w):
                d.line([(p[0] + sh, p[1]) for p in pts], fill=a, width=rng.choice([1, 2, 3]))
    b = wrap_blur(np.asarray(im, dtype=np.float32) / 255.0, 3.0, 3.0) * 1.8
    b[:8] *= np.linspace(0, 1, 8)[:, None]
    b[-8:] *= np.linspace(1, 0, 8)[:, None]
    out = np.stack([r, g, np.clip(b, 0, 1)], axis=2)
    Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8)).save(os.path.join(OUT, "sky_clouds.png"), optimize=True)
    print("Created sky_clouds.png")


def make_skyline():
    rng = random.Random(2511)
    w, h = 2048, 128
    chans = []
    dots = Image.new("L", (w, h), 0)
    dd = ImageDraw.Draw(dots)
    for near in (False, True):
        im = Image.new("L", (w, h), 0)
        d = ImageDraw.Draw(im)
        x = 0
        while x < w:
            # districts: low roofs between groups of towers
            group = np.sin(x / w * np.pi * 2 * (3 if near else 2) + (1.3 if near else 0.2)) * 0.5 + 0.5
            bw = rng.randint(9, 26) if near else rng.randint(7, 20)
            lo, hi = (6, 26) if near else (12, 40)
            bh = int(lo + (hi - lo) * group * rng.uniform(0.4, 1.0)) + (rng.randint(14, 34) if rng.random() < 0.13 * group else 0)
            bw = min(bw, w - x)
            top = h - bh
            d.rectangle([x, top, x + bw - 1, h], fill=255)
            kind = rng.random()
            if bh > 26 and kind < 0.3:                                   # a stepped crown
                d.rectangle([x + bw // 4, top - 5, x + bw - bw // 4 - 1, top], fill=255)
            elif bh > 26 and kind < 0.5:                                 # a mast
                d.line([x + bw // 2, top - rng.randint(6, 13), x + bw // 2, top], fill=255, width=1)
            elif bh > 30 and kind < 0.6:                                 # a tower crane
                cx = x + bw // 2
                d.line([cx, top - 12, cx, top], fill=255, width=1)
                d.line([max(0, cx - 5), top - 10, min(w - 1, cx + 14), top - 10], fill=255, width=1)
            for wy in range(top + 3, h - 3, 4):
                for wx in range(x + 2, x + bw - 2, 4):
                    if rng.random() < (0.13 if near else 0.08):
                        dd.point([wx, wy], fill=rng.randint(120, 255))
            x += bw + (rng.randint(1, 9) if rng.random() < 0.3 else 0)
        chans.append(np.asarray(im))
    out = np.stack([chans[0], chans[1], np.asarray(dots)], axis=2)
    Image.fromarray(out).save(os.path.join(OUT, "skyline_ring.png"), optimize=True)
    print("Created skyline_ring.png")


def make_puddle():
    """An uneven outline (sum of waves round the centre) that fills the picture, with three small pools beside it."""
    n = 256
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    u, v = (xx - 122) / 100.0, (yy - 126) / 92.0
    ang, r = np.arctan2(v, u), np.hypot(u, v)
    edge = 0.80 + 0.13 * np.cos(2 * ang + 0.6) + 0.09 * np.cos(3 * ang + 2.1) + 0.05 * np.cos(5 * ang + 4.0) + 0.03 * np.cos(9 * ang + 1.0)
    a = np.clip((edge - r) * 22.0, 0, 1)
    for cx, cy, rx, ry in ((224, 206, 22, 13), (40, 226, 26, 12), (232, 52, 13, 9)):
        a = np.maximum(a, np.clip((1.0 - np.hypot((xx - cx) / rx, (yy - cy) / ry)) * 5.0, 0, 1))
    out = np.full((n, n, 4), 255, np.uint8)
    out[..., 3] = (a * 255).astype(np.uint8)
    Image.fromarray(out).save(os.path.join(OUT, "puddle.png"), optimize=True)
    print("Created puddle.png")


if __name__ == "__main__":
    make_clouds()
    make_skyline()
    make_puddle()
