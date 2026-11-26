# -*- coding: utf-8 -*-
"""Road textures of the wave "phố thật", stream roads (plan docs/superpowers/plans/2026-11-19-rs-roads.md, task R2).

Drawn entirely by code (Pillow + random with a fixed seed): no photos, no AI images, no Street View pixels. The
colours are the Street View estimates of .claude/research/street-view-notes-2026-11-19.md (SV6, SV7.1, SV13).

  road_tiles2.png     256 x 256 RGB   2 m x 2 m   two-tone sidewalk tiles, beige #D8C9A8 / grey #A9A9A4, 1 m tiles in a
                                                  checker with 1 cm grout (commercial streets: Rodeo, Ginza, Masteri)
  road_forecourt.png  256 x 256 RGB   4 m x 4 m   mottled concrete #B5B0A6 with earth patches #9A7B5A (Nguyễn Xiển)
  road_brick.png      256 x 256 RGB   2 m x 2 m   red #B9715E and grey #A9A7A1 brick pavers, 0.25 x 0.125 m, running
                                                  bond, a grey band every fourth row (Anh Đào 5, SV13.3)
  road_kerb_rw.png    128 x 16 RGB    2 m along   red #C8302C / white #EEEEEA kerb paint, 1 m each (SV6)
  road_chevron.png    256 x 64 RGB    2 m along   red / white chevrons on the Nguyễn Xiển median barrier (SV7.1)
  road_fence.png      64 x 64 RGBA    0.5 m       green welded mesh #4F8F5A, transparent holes (the viaduct fence, SV9)

MapBuilder maps aprons at u, v = world x, z / 2 m, so a 2 m texture uses uv1_scale 1 and the 4 m forecourt 0.5.
Each PNG gets a `.png.import` stub with importer="keep" (the game loads images through FileAccess).
Run:  python generate_road_textures.py          check:  python generate_road_textures.py --check
"""
import os
import random
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageStat

OUT_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "assets", "textures")

BEIGE = (0xD8, 0xC9, 0xA8)
GREY = (0xA9, 0xA9, 0xA4)
CONCRETE = (0xB5, 0xB0, 0xA6)
EARTH = (0x9A, 0x7B, 0x5A)
BRICK_RED = (0xB9, 0x71, 0x5E)
BRICK_GREY = (0xA9, 0xA7, 0xA1)
KERB_RED = (0xC8, 0x30, 0x2C)
KERB_WHITE = (0xEE, 0xEE, 0xEA)
FENCE = (0x4F, 0x8F, 0x5A)

# file -> (size, sample pixel, expected colour) for --check (within 8 % per channel)
CHECKS = {
    "road_tiles2.png": ((256, 256), (64, 64), BEIGE),
    "road_forecourt.png": ((256, 256), None, CONCRETE),
    "road_brick.png": ((256, 256), None, BRICK_RED),
    "road_kerb_rw.png": ((128, 16), (32, 8), KERB_RED),
    "road_chevron.png": ((256, 64), None, None),
    "road_fence.png": ((64, 64), (0, 0), FENCE),
}


def _jitter(c, rng, amount):
    return tuple(max(0, min(255, int(v + rng.uniform(-amount, amount)))) for v in c)


def tiles2():
    rng = random.Random(11)
    im = Image.new("RGB", (256, 256), BEIGE)
    d = ImageDraw.Draw(im)
    px = 128   # 1 m tile
    for ty in range(2):
        for tx in range(2):
            base = BEIGE if (tx + ty) % 2 == 0 else GREY
            for y in range(ty * px, (ty + 1) * px):
                for x in range(tx * px, (tx + 1) * px):
                    im.putpixel((x, y), _jitter(base, rng, 5))
    grout = (0x8E, 0x8A, 0x80)
    for k in range(0, 257, px):
        d.rectangle([k - 1, 0, k, 255], fill=grout)
        d.rectangle([0, k - 1, 255, k], fill=grout)
    return im


def forecourt():
    rng = random.Random(23)
    im = Image.new("RGB", (256, 256), CONCRETE)
    for y in range(256):
        for x in range(256):
            im.putpixel((x, y), _jitter(CONCRETE, rng, 8))
    d = ImageDraw.Draw(im)
    for _ in range(9):   # earth patches, wrapped so the 4 m tile repeats
        cx, cy = rng.randint(0, 255), rng.randint(0, 255)
        rx, ry = rng.randint(12, 34), rng.randint(8, 24)
        col = _jitter(EARTH, rng, 10)
        for ox in (-256, 0, 256):
            for oy in (-256, 0, 256):
                d.ellipse([cx - rx + ox, cy - ry + oy, cx + rx + ox, cy + ry + oy], fill=col)
    for _ in range(5):   # slab joints and cracks
        y = rng.randint(0, 255)
        d.line([(0, y), (255, y + rng.randint(-6, 6))], fill=(0x95, 0x90, 0x86), width=1)
    im = im.filter(ImageFilter.SMOOTH)
    # keep the mean on the concrete: most of the area is concrete
    return im


def brick():
    rng = random.Random(37)
    im = Image.new("RGB", (256, 256), (0x8C, 0x80, 0x78))
    d = ImageDraw.Draw(im)
    bw, bh = 32, 16   # 0.25 x 0.125 m at 128 px per metre
    for row in range(256 // bh):
        base = BRICK_GREY if row % 4 == 3 else BRICK_RED
        off = (bw // 2) if row % 2 else 0
        for k in range(-1, 256 // bw + 1):
            x0 = k * bw + off
            col = _jitter(base, rng, 9)
            d.rectangle([x0 + 1, row * bh + 1, x0 + bw - 1, row * bh + bh - 1], fill=col)
    return im


def kerb_rw():
    im = Image.new("RGB", (128, 16), KERB_WHITE)
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, 63, 15], fill=KERB_RED)
    return im


def chevron():
    im = Image.new("RGB", (256, 64), KERB_WHITE)
    d = ImageDraw.Draw(im)
    # two chevrons per 2 m, pointing along +u
    for k in range(-1, 3):
        x = k * 128
        d.polygon([(x, 0), (x + 48, 0), (x + 80, 32), (x + 48, 63), (x, 63), (x + 32, 32)], fill=KERB_RED)
    d.rectangle([0, 0, 255, 3], fill=(0x9A, 0x9A, 0x96))
    d.rectangle([0, 60, 255, 63], fill=(0x9A, 0x9A, 0x96))
    return im


def fence():
    im = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for k in range(0, 64, 16):   # 12.5 cm mesh
        d.rectangle([k, 0, k + 1, 63], fill=FENCE + (255,))
        d.rectangle([0, k, 63, k + 1], fill=FENCE + (255,))
    return im


MAKERS = {
    "road_tiles2.png": tiles2,
    "road_forecourt.png": forecourt,
    "road_brick.png": brick,
    "road_kerb_rw.png": kerb_rw,
    "road_chevron.png": chevron,
    "road_fence.png": fence,
}


def _mean(im):
    return tuple(ImageStat.Stat(im.convert("RGB")).mean)


def check():
    bad = 0
    for name, (size, at, want) in CHECKS.items():
        path = os.path.join(OUT_DIR, name)
        if not os.path.exists(path):
            print("MISSING", name)
            bad += 1
            continue
        im = Image.open(path)
        if im.size != size:
            print("SIZE", name, im.size, "want", size)
            bad += 1
        if want is None:
            continue
        got = im.convert("RGB").getpixel(at) if at is not None else _mean(im)
        if any(abs(g - w) > 255 * 0.08 for g, w in zip(got, want)):
            print("COLOUR", name, [round(g) for g in got], "want", want)
            bad += 1
        imp = path + ".import"
        if not os.path.exists(imp) or 'importer="keep"' not in open(imp, encoding="utf-8").read():
            print("IMPORT STUB", name)
            bad += 1
    print("road textures: %s" % ("OK" if bad == 0 else "%d problem(s)" % bad))
    return bad


def main():
    if "--check" in sys.argv:
        sys.exit(1 if check() else 0)
    os.makedirs(OUT_DIR, exist_ok=True)
    for name, fn in MAKERS.items():
        path = os.path.join(OUT_DIR, name)
        fn().save(path, optimize=True)
        with open(path + ".import", "w", encoding="utf-8", newline="\n") as f:
            f.write('[remap]\n\nimporter="keep"\n')
        print("wrote", name)
    sys.exit(1 if check() else 0)


if __name__ == "__main__":
    main()
