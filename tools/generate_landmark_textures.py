# -*- coding: utf-8 -*-
"""Textures of the wave "phố thật", stream landmarks (plan docs/superpowers/plans/2026-11-19-rs-landmarks.md).
Drawn entirely by code (Pillow + numpy): no photo, no Street View image, no AI image. Every word is a real place name
(Glory Heights, VèoBus is the game's own bus), a generic sign word (NHÀ THUỐC, MẸ VÀ BÉ, GIẢM GIÁ) or a parody name
from scripts/roam/StreetNames.gd; no chain name, no copy of a real logo.

  landmark_atlas.png     1024 x 1024  the textured pieces of scripts/city/Landmarks.gd, one shared material:
                                      four poster banners of the VinMall ground band (food and sale, parody names),
                                      the blue corrugated pharmacy box of the Nguyễn Văn Tăng corner, the pink sign
                                      tower and its shop board, the D1 gantry direction board, the "Glory Heights" rock
                                      wall with gold letters, plain rock, the depot office sign
  landmark_atlas_e.png    512 x 512   night emission at half size: letters and lit panels at full value, the posters
                                      at about 45 %, everything else black (Landmarks draws it additively, night only)

CELLS is the contract with Landmarks.ATLAS_CELLS (pixel rects x, y, w, h on the 1024 atlas); tests/test_landmarks.gd
checks the two tables agree. Each file gets a .import stub with importer="keep" (the project loads images through
FileAccess, FPTUCampusBuilder.load_texture).
Run:  python tools/generate_landmark_textures.py
"""
import os
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "textures")
os.makedirs(OUT_DIR, exist_ok=True)
SIZE = 1024

CELLS = {
    "poster0": (0, 0, 384, 256),
    "poster1": (384, 0, 384, 256),
    "poster2": (0, 256, 384, 256),
    "poster3": (384, 256, 384, 256),
    "pink_tower": (768, 0, 128, 512),
    "pharmacy": (0, 512, 512, 256),
    "gantry": (512, 512, 512, 192),
    "pink_board": (512, 704, 512, 128),
    "depot_sign": (512, 832, 512, 96),
    "glory": (0, 768, 512, 128),
    "rock": (0, 896, 512, 128),
}


def hexc(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def font(size, bold=True):
    for name in (["arialbd.ttf", "segoeuib.ttf"] if bold else ["arial.ttf", "segoeui.ttf"]):
        try:
            return ImageFont.truetype(name, size)
        except Exception:
            pass
    return ImageFont.load_default()


def fit_font(draw, text, max_w, max_h, bold=True):
    size = max_h
    while size > 8:
        f = font(size, bold)
        l, t, r, b = draw.textbbox((0, 0), text, font=f)
        if r - l <= max_w and b - t <= max_h:
            return f
        size -= 2
    return font(8, bold)


def centred(draw, box, text, fill, max_h, bold=True, stroke=0, stroke_fill=None):
    x, y, w, h = box
    f = fit_font(draw, text, int(w * 0.92), max_h, bold)
    l, t, r, b = draw.textbbox((0, 0), text, font=f, stroke_width=stroke)
    draw.text((x + (w - (r - l)) / 2 - l, y + (h - (b - t)) / 2 - t), text, font=f, fill=fill, stroke_width=stroke,
              stroke_fill=stroke_fill)


def noise(w, h, seed, scale=16):
    rng = np.random.default_rng(seed)
    acc = np.zeros((h, w), np.float32)
    amp, total = 1.0, 0.0
    s = scale
    while s >= 2:
        g = rng.random((h // s + 2, w // s + 2)).astype(np.float32)
        up = np.kron(g, np.ones((s, s), np.float32))[:h, :w]
        acc += up * amp
        total += amp
        amp *= 0.55
        s //= 2
    return acc / total


# ---------------------------------------------------------------------------------------------------------- the pieces
def poster(atlas, em, cell, kind):
    ox, oy, w, h = cell
    im = Image.new("RGB", (w, h))      # drawn on its own canvas (the stripes would spill into the next cell)
    x, y = 0, 0
    d = ImageDraw.Draw(im)
    if kind == 0:     # food: Cơm Tấm Sườn Khổng Lồ, a plate on a warm red ground
        d.rectangle((x, y, x + w - 1, y + h - 1), fill=hexc("#C8282D"))
        d.ellipse((x + 40, y + 70, x + 190, y + 220), fill=hexc("#F4F1E8"), outline=hexc("#E0D8C4"), width=6)
        d.ellipse((x + 70, y + 110, x + 160, y + 170), fill=hexc("#F7F3EA"))
        d.polygon([(x + 95, y + 120), (x + 165, y + 105), (x + 170, y + 135), (x + 100, y + 150)], fill=hexc("#8A4A22"))
        d.ellipse((x + 78, y + 150, x + 128, y + 182), fill=hexc("#F2C230"))
        centred(d, (x + 200, y + 40, 176, 70), "CƠM TẤM", hexc("#FFD400"), 60)
        centred(d, (x + 200, y + 110, 176, 40), "Sườn Khổng Lồ", hexc("#FFFFFF"), 34)
        centred(d, (x + 200, y + 170, 176, 50), "35K", hexc("#FFD400"), 48)
        lit = [(x + 200, y + 40, 176, 190)]
    elif kind == 1:   # sale: GIẢM GIÁ 50%, Shop Đồ Si Tuyển
        d.rectangle((x, y, x + w - 1, y + h - 1), fill=hexc("#F2C230"))
        for i in range(-h, w, 36):
            d.polygon([(x + i, y + h), (x + i + 18, y + h), (x + i + 18 + h, y), (x + i + h, y)], fill=hexc("#F5CF52"))
        centred(d, (x + 16, y + 20, w - 32, 70), "GIẢM GIÁ", hexc("#C8282D"), 66)
        centred(d, (x + 16, y + 90, w - 32, 100), "50%", hexc("#1E1E24"), 100)
        centred(d, (x + 16, y + 200, w - 32, 40), "Shop Đồ Si Tuyển", hexc("#C8282D"), 34)
        lit = [(x + 16, y + 20, w - 32, 220)]
    elif kind == 2:   # drinks: Trà Sữa Đường Đời, a cup on teal
        d.rectangle((x, y, x + w - 1, y + h - 1), fill=hexc("#1F8F8A"))
        d.polygon([(x + 60, y + 70), (x + 150, y + 70), (x + 138, y + 230), (x + 72, y + 230)], fill=hexc("#E9D6B8"))
        d.rectangle((x + 54, y + 58, x + 156, y + 72), fill=hexc("#F4F1E8"))
        d.line((x + 118, y + 20, x + 108, y + 66), fill=hexc("#F2C230"), width=8)
        for k in range(9):
            cx = x + 78 + (k % 3) * 22
            cy = y + 180 + (k // 3) * 14
            d.ellipse((cx, cy, cx + 12, cy + 12), fill=hexc("#3A2418"))
        centred(d, (x + 180, y + 50, 190, 64), "TRÀ SỮA", hexc("#FFFFFF"), 58)
        centred(d, (x + 180, y + 120, 190, 40), "Đường Đời", hexc("#FFE08A"), 36)
        centred(d, (x + 180, y + 175, 190, 46), "MUA 1 TẶNG 1", hexc("#FFFFFF"), 30)
        lit = [(x + 180, y + 50, 190, 175)]
    else:             # food: Phở Tái Lăn Tăn, a bowl on cream
        d.rectangle((x, y, x + w - 1, y + h - 1), fill=hexc("#F4EAD2"))
        d.pieslice((x + 30, y + 60, x + 200, y + 230), 0, 180, fill=hexc("#E7E2D6"), outline=hexc("#2F5FA8"), width=6)
        d.rectangle((x + 30, y + 140, x + 200, y + 146), fill=hexc("#2F5FA8"))
        d.ellipse((x + 40, y + 118, x + 190, y + 162), fill=hexc("#D9A441"))
        for k in range(5):
            d.line((x + 70 + k * 12, y + 40, x + 120 + k * 10, y + 130), fill=hexc("#5A3A22"), width=4)
        centred(d, (x + 210, y + 40, 166, 70), "PHỞ", hexc("#C8282D"), 70)
        centred(d, (x + 210, y + 115, 166, 40), "Tái Lăn Tăn", hexc("#1E1E24"), 34)
        centred(d, (x + 210, y + 175, 166, 46), "TẦNG 4", hexc("#2F5FA8"), 40)
        lit = [(x + 210, y + 40, 166, 180)]
    d.rectangle((x, y, x + w - 1, y + h - 1), outline=hexc("#F4F4F0"), width=6)
    atlas.paste(im, (ox, oy))
    # night: the whole poster faintly (a backlit banner), the words brighter
    half = im.resize((w // 2, h // 2), Image.BILINEAR)
    arr = (np.asarray(half).astype(np.float32) * 0.45).astype(np.uint8)
    em.paste(Image.fromarray(arr), (ox // 2, oy // 2))
    for (lx, ly, lw, lh) in lit:
        crop = im.crop((lx, ly, lx + lw, ly + lh)).resize((lw // 2, lh // 2), Image.BILINEAR)
        a = np.asarray(crop).astype(np.float32)
        lum = a.max(axis=2, keepdims=True)
        bright = np.where(lum > 200, a, a * 0.45).astype(np.uint8)
        em.paste(Image.fromarray(bright), ((ox + lx) // 2, (oy + ly) // 2))


def corrugated(im, cell, base, rib_px=12, seed=0):
    x, y, w, h = cell
    a = np.zeros((h, w, 3), np.float32)
    col = np.array(base, np.float32)
    u = np.arange(w, dtype=np.float32)
    shade = 0.82 + 0.18 * np.abs(np.sin(u * np.pi / rib_px))
    n = noise(w, h, seed, 8) * 0.08 + 0.96
    a[:, :, :] = col[None, None, :] * shade[None, :, None] * n[:, :, None]
    im.paste(Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)), (x, y))


def pharmacy(im, em, cell):
    x, y, w, h = cell
    corrugated(im, cell, hexc("#1F5FA8"), 10, 3)
    d = ImageDraw.Draw(im)
    e = ImageDraw.Draw(em)
    # a green cross (the generic pharmacy cross) and the words, white
    cx, cy = x + 62, y + 92
    for (bx, by, bw, bh) in ((cx - 16, cy - 46, 32, 92), (cx - 46, cy - 16, 92, 32)):
        d.rectangle((bx, by, bx + bw, by + bh), fill=hexc("#2FB25A"), outline=hexc("#FFFFFF"), width=4)
        e.rectangle((bx // 2, by // 2, (bx + bw) // 2, (by + bh) // 2), fill=hexc("#3FD86E"))
    centred(d, (x + 120, y + 26, w - 136, 112), "NHÀ THUỐC", hexc("#FFFFFF"), 104)
    centred(e, (x // 2 + 60, y // 2 + 13, (w - 136) // 2, 56), "NHÀ THUỐC", hexc("#FFFFFF"), 52)
    # the white and green promo banner under the box (SV13.5)
    d.rectangle((x, y + 168, x + w - 1, y + h - 1), fill=hexc("#F4F6F2"))
    d.rectangle((x, y + 168, x + w - 1, y + 176), fill=hexc("#2FB25A"))
    centred(d, (x + 12, y + 182, w - 24, 60), "Nhà Thuốc Uống Là Khỏi", hexc("#1E7A44"), 48)
    centred(e, (x // 2 + 6, y // 2 + 91, (w - 24) // 2, 30), "Nhà Thuốc Uống Là Khỏi", (110, 200, 140), 24)


def pink_tower(im, em, cell):
    x, y, w, h = cell
    d = ImageDraw.Draw(im)
    e = ImageDraw.Draw(em)
    d.rectangle((x, y, x + w - 1, y + h - 1), fill=hexc("#FF5FA8"))
    d.rectangle((x + 6, y + 6, x + w - 7, y + h - 7), outline=hexc("#FFFFFF"), width=4)
    # a baby bottle drawn with shapes (no logo)
    d.rounded_rectangle((x + 40, y + 40, x + 88, y + 120), 12, fill=hexc("#FFFFFF"))
    d.rectangle((x + 46, y + 28, x + 82, y + 42), fill=hexc("#7FD3F0"))
    d.ellipse((x + 54, y + 12, x + 74, y + 32), fill=hexc("#F6C945"))
    for i, word in enumerate(("MẸ", "VÀ", "BÉ")):
        centred(d, (x + 8, y + 150 + i * 110, w - 16, 100), word, hexc("#FFFFFF"), 96)
        centred(e, (x // 2 + 4, y // 2 + 75 + i * 55, (w - 16) // 2, 50), word, hexc("#FFE6F3"), 48)
    e.rounded_rectangle((x // 2 + 20, y // 2 + 20, x // 2 + 44, y // 2 + 60), 6, fill=(200, 200, 200))


def pink_board(im, em, cell):
    x, y, w, h = cell
    d = ImageDraw.Draw(im)
    e = ImageDraw.Draw(em)
    d.rectangle((x, y, x + w - 1, y + h - 1), fill=hexc("#FF5FA8"))
    for k in range(0, w, 48):
        d.ellipse((x + k + 6, y + h - 22, x + k + 22, y + h - 6), fill=hexc("#FFD6EA"))
    centred(d, (x + 12, y + 8, w - 24, 84), "SHOP MẸ VÀ BÉ", hexc("#FFFFFF"), 80)
    centred(e, (x // 2 + 6, y // 2 + 4, (w - 24) // 2, 42), "SHOP MẸ VÀ BÉ", hexc("#FFE6F3"), 40)


def gantry(im, em, cell):
    x, y, w, h = cell
    d = ImageDraw.Draw(im)
    d.rectangle((x, y, x + w - 1, y + h - 1), fill=hexc("#1E7A44"))
    d.rectangle((x + 8, y + 8, x + w - 9, y + h - 9), outline=hexc("#F4F4F0"), width=5)
    # two destinations with arrows (real place names only)
    centred(d, (x + 24, y + 22, 330, 64), "ĐH FPT", hexc("#FFFFFF"), 60)
    centred(d, (x + 24, y + 100, 330, 64), "KHU CÔNG NGHỆ CAO", hexc("#FFFFFF"), 46)
    ax, ay = x + 410, y + 54
    d.polygon([(ax, ay - 30), (ax + 34, ay + 6), (ax + 14, ay + 6), (ax + 14, ay + 40), (ax - 14, ay + 40),
               (ax - 14, ay + 6), (ax - 34, ay + 6)], fill=hexc("#FFFFFF"))
    bx, by = x + 410, y + 132
    d.polygon([(bx + 40, by), (bx + 4, by - 32), (bx + 4, by - 12), (bx - 36, by - 12), (bx - 36, by + 12),
               (bx + 4, by + 12), (bx + 4, by + 32)], fill=hexc("#FFFFFF"))
    # retro-reflective words: faint at night
    e = ImageDraw.Draw(em)
    centred(e, (x // 2 + 12, y // 2 + 11, 165, 32), "ĐH FPT", (70, 80, 74), 30)
    centred(e, (x // 2 + 12, y // 2 + 50, 165, 32), "KHU CÔNG NGHỆ CAO", (70, 80, 74), 23)


def rock(im, cell, seed, letters=None, em=None):
    x, y, w, h = cell
    n = noise(w, h, seed, 16)
    n2 = noise(w, h, seed + 7, 4)
    base = np.array(hexc("#8C8478"), np.float32)
    light = np.array(hexc("#B3AA9C"), np.float32)
    dark = np.array(hexc("#5E574E"), np.float32)
    t = np.clip(n * 1.4 - 0.2, 0, 1)[:, :, None]
    a = base * (1 - t) + light * t
    crack = (np.abs(noise(w, h, seed + 3, 8) - 0.5) < 0.025)[:, :, None]
    a = np.where(crack, dark, a) * (0.9 + 0.2 * n2[:, :, None])
    stone = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.1))
    im.paste(stone, (x, y))
    if letters:
        d = ImageDraw.Draw(im)
        centred(d, (x + 16, y + 10, w - 32, h - 20), letters, hexc("#E3B33A"), h - 30, stroke=3,
                stroke_fill=hexc("#6B5323"))
        if em is not None:
            e = ImageDraw.Draw(em)
            centred(e, (x // 2 + 8, y // 2 + 5, (w - 32) // 2, (h - 20) // 2), letters, (150, 118, 40), (h - 30) // 2)


def depot_sign(im, em, cell):
    x, y, w, h = cell
    d = ImageDraw.Draw(im)
    e = ImageDraw.Draw(em)
    d.rectangle((x, y, x + w - 1, y + h - 1), fill=hexc("#F4F6F2"))
    d.rectangle((x, y, x + 90, y + h - 1), fill=hexc("#8CC63F"))
    d.rounded_rectangle((x + 16, y + 24, x + 74, y + 66), 8, fill=hexc("#FFFFFF"))
    d.rectangle((x + 22, y + 30, x + 68, y + 46), fill=hexc("#8CC63F"))
    centred(d, (x + 100, y + 10, w - 116, 76), "TRẠM VÈOBUS", hexc("#2E6B1F"), 64)
    centred(e, (x // 2 + 50, y // 2 + 5, (w - 116) // 2, 38), "TRẠM VÈOBUS", hexc("#B8F07A"), 32)


# ------------------------------------------------------------------------------------------------------------- output
def save(im, name):
    path = os.path.join(OUT_DIR, name)
    im.save(path, optimize=True)
    imp = path + ".import"
    if not os.path.exists(imp):
        with open(imp, "w", encoding="utf-8", newline="\n") as f:
            f.write('[remap]\n\nimporter="keep"\n')
    print("  wrote", name)


def main():
    random.seed(2026)
    im = Image.new("RGB", (SIZE, SIZE), hexc("#808080"))
    em = Image.new("RGB", (SIZE // 2, SIZE // 2), (0, 0, 0))
    for k in range(4):
        poster(im, em, CELLS["poster%d" % k], k)
    pharmacy(im, em, CELLS["pharmacy"])
    pink_tower(im, em, CELLS["pink_tower"])
    pink_board(im, em, CELLS["pink_board"])
    gantry(im, em, CELLS["gantry"])
    rock(im, CELLS["glory"], 11, "Glory Heights", em)
    rock(im, CELLS["rock"], 12)
    depot_sign(im, em, CELLS["depot_sign"])
    save(im, "landmark_atlas.png")
    save(em, "landmark_atlas_e.png")


if __name__ == "__main__":
    main()
