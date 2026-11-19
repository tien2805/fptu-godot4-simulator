# -*- coding: utf-8 -*-
"""Checks the code-drawn city textures written by generate_city_textures.py (plan Task 2):
existence + .import "keep" stub, 512 px width, the documented tile sizes, RGBA road overlay,
normal maps mostly facing +Z, seamless tiling along x (and along y where one tile = one storey), and that the
shophouse tile (2 storeys: shopfront + windows) matches the storey height of every shophouse in mapdata.json.
Run from the project root:  python tests/test_city_textures.py   (exit code 0 = OK)
"""
import json
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEX = os.path.join(ROOT, "assets", "textures")

# name -> (width, height, mode, must tile along y)
SPEC = {
    "city_tower_facade.png": (512, 546, "RGB", True),
    "city_tower_facade_n.png": (512, 546, "RGB", True),
    "city_beverly_facade.png": (512, 546, "RGB", True),
    "city_beverly_facade_n.png": (512, 546, "RGB", True),
    "city_mall_facade.png": (512, 273, "RGB", True),
    "city_shophouse_facade.png": (2048, 1024, "RGB", False),  # W8 atlas: 8 fronts 4 m x 2 storeys over 32 m of side wall
    "city_shophouse_facade_shut.png": (2048, 1024, "RGB", False),   # W8: the night albedo, six fronts shuttered
    "city_industrial_facade.png": (512, 273, "RGB", True),
    "city_canal_water.png": (512, 512, "RGB", True),
    "city_road_overlay.png": (512, 256, "RGBA", False),
    "city_roof_flat.png": (512, 512, "RGB", True),
    "city_ground_vice.png": (512, 512, "RGB", True),   # W8 city: the calm vice ground (generate_ground_textures.py)
}
# Shophouse tile contract (generate_city_textures.TILE_W / TILE_STOREYS, MapBuilder "FACADE UV CONTRACT"): the tile is
# SHOPHOUSE_STOREYS storeys high (shopfront below, windows above); MapBuilder maps the ground storey of a shophouse to
# the lower half and every upper storey to the upper half, so any storey count works as long as every shophouse has
# the tile's storey height. The OSM shophouses are exactly SHOPHOUSE_STOREYS storeys (one tile over the whole
# building, as drawn); the Microsoft tube houses ("source": "msft") have 1-4.
SHOPHOUSE_TILE_W_M = 32.0         # W8 city atlas: 8 cells of 4 m across, 64 px/m
SHOPHOUSE_STOREYS = 2
SHOPHOUSE_ROWS = 2                # top row: the open fronts; bottom row: the side and back walls
SHOPHOUSE_STOREY_M = 3.6          # the storey height the atlas is drawn at (generate_city_textures.SHOPHOUSE_STOREY_M)


def check_shophouse_fits_data(errors, png_height):
    """Every style == "shophouse" building in mapdata.json must share one storey height (height / levels) and the
    tile must be drawn at SHOPHOUSE_STOREYS of those storeys (px/m = 512 / tile width), or the facade bands land
    off the floors (squashed windows, shutters above the pavement). OSM shophouses must have exactly
    SHOPHOUSE_STOREYS levels."""
    with open(os.path.join(ROOT, "assets", "data", "mapdata.json"), encoding="utf-8") as f:
        shops = [b for b in json.load(f)["buildings"] if b.get("style") == "shophouse"]
    if not shops:
        errors.append("mapdata.json: no shophouse buildings, nothing to fit the tile to")
        return
    osm_levels = sorted({int(b["levels"]) for b in shops if b.get("source", "osm") != "msft"})
    storey_h = sorted({round(float(b["height"]) / max(1, int(b["levels"])), 2) for b in shops})
    if osm_levels and osm_levels != [SHOPHOUSE_STOREYS]:
        errors.append("city_shophouse_facade.png: tile draws %d storeys but OSM shophouses have levels %s"
                      % (SHOPHOUSE_STOREYS, osm_levels))
    if len(storey_h) != 1:
        errors.append("city_shophouse_facade.png: mapdata shophouses have several storey heights %s, one tile cannot fit all"
                      % storey_h)
    if abs(storey_h[0] - SHOPHOUSE_STOREY_M) > 0.01:
        errors.append("city_shophouse_facade.png: drawn at %.1f m storeys, mapdata shophouses have %.2f m"
                      % (SHOPHOUSE_STOREY_M, storey_h[0]))
    if png_height % (SHOPHOUSE_ROWS * SHOPHOUSE_STOREYS):
        errors.append("city_shophouse_facade.png: %d px do not split into %d rows of %d storeys"
                      % (png_height, SHOPHOUSE_ROWS, SHOPHOUSE_STOREYS))


# W8 city (spec 14.2): the night emission maps. name -> (albedo it belongs to, has lit signs)
EMISSION = {
    "city_tower_facade_e.png": ("city_tower_facade.png", False),
    "city_beverly_facade_e.png": ("city_beverly_facade.png", False),
    "city_mall_facade_e.png": ("city_mall_facade.png", True),
    "city_shophouse_facade_e.png": ("city_shophouse_facade.png", True),
    "city_industrial_facade_e.png": ("city_industrial_facade.png", False),
}
WINDOW_LO, WINDOW_HI = 0.30 * 255, 0.45 * 255   # lit windows: 30 to 45 % value
SIGN_MIN = 0.9 * 255                             # signs: their own colour at full value
# Tower and beverly (spec 14.2 item 2): an 8 x 8 grid of window tiles sampled on UV2, 30 to 40 % of the cells lit.
GRID_MAPS = ("city_tower_facade_e.png", "city_beverly_facade_e.png")
GRID = 8


def check_emission(errors):
    """Every emission map exists with its keep stub, is mostly dark, holds lit windows at 30-45 % value and, for the
    sign styles, signs at full value (brighter than every window)."""
    for name, (albedo, signs) in EMISSION.items():
        path = os.path.join(TEX, name)
        if not os.path.exists(path):
            errors.append("%s: missing" % name)
            continue
        stub = path + ".import"
        if not os.path.exists(stub) or 'importer="keep"' not in open(stub, encoding="utf-8").read():
            errors.append("%s: .import keep stub missing" % name)
        a = np.asarray(Image.open(path).convert("RGB"), dtype=np.float32)
        v = a.max(axis=2)
        lit = v > 8
        if lit.mean() < 0.02 or lit.mean() > 0.85:   # the mall is mostly glass
            errors.append("%s: lit share %.2f, expected a map with dark and lit parts" % (name, lit.mean()))
            continue
        if name == "city_shophouse_facade_e.png" and v.shape != (512, 1024):
            errors.append("%s: size %s, expected half the atlas (1024, 512)" % (name, v.shape[::-1]))
        if name in GRID_MAPS:
            h, w = v.shape
            if h % GRID or w % GRID:
                errors.append("%s: %s is not a whole %d x %d grid of cells" % (name, (w, h), GRID, GRID))
            cells = lit[:h - h % GRID, :w - w % GRID].reshape(GRID, h // GRID, GRID, w // GRID).any(axis=(1, 3))
            if not (0.30 <= cells.mean() <= 0.40):
                errors.append("%s: %.0f %% of the window cells lit, expected 30-40 %%" % (name, cells.mean() * 100))
        win = v[(v > 8) & (v < SIGN_MIN)]
        if win.size == 0 or not (WINDOW_LO - 2 <= np.median(win) <= WINDOW_HI + 2):
            errors.append("%s: lit windows should sit at 30-45 %% value (median %.0f)" % (name, np.median(win) if win.size else -1))
        sign = v[v >= SIGN_MIN]
        if signs and sign.size < 0.002 * v.size:
            errors.append("%s: no sign at full value" % name)
        if not signs and sign.size > 0.002 * v.size:
            errors.append("%s: a window-only map with full-value pixels (%d)" % (name, sign.size))
        if signs and win.size and sign.size and sign.min() <= win.max():
            errors.append("%s: a sign pixel is not brighter than every window" % name)


def seam(a, axis):
    """Mean difference between the two opposite edges vs. the mean difference between ordinary neighbours.
    A tileable image has no bigger step at the wrap-around than inside the image."""
    if axis == 1:
        first, last, adj = a[:, 0], a[:, -1], np.abs(np.diff(a, axis=1)).mean()
    else:
        first, last, adj = a[0], a[-1], np.abs(np.diff(a, axis=0)).mean()
    return float(np.abs(first - last).mean()), float(adj)


def main():
    errors = []
    for name, (w, h, mode, tiles_y) in SPEC.items():
        path = os.path.join(TEX, name)
        if not os.path.exists(path):
            errors.append("%s: missing" % name)
            continue
        stub = path + ".import"
        if not os.path.exists(stub) or 'importer="keep"' not in open(stub, encoding="utf-8").read():
            errors.append("%s: .import keep stub missing" % name)
        im = Image.open(path)
        if im.size != (w, h):
            errors.append("%s: size %s, expected %s" % (name, im.size, (w, h)))
        if im.mode != mode:
            errors.append("%s: mode %s, expected %s" % (name, im.mode, mode))
        if name == "city_shophouse_facade.png":
            check_shophouse_fits_data(errors, im.size[1])
        a = np.asarray(im.convert(mode), dtype=np.float32)
        s, adj = seam(a, 1)
        if s > max(8.0, 2.5 * adj):
            errors.append("%s: visible seam along x (edge diff %.1f, neighbour diff %.1f)" % (name, s, adj))
        if tiles_y:
            s, adj = seam(a, 0)
            if s > max(8.0, 2.5 * adj):
                errors.append("%s: visible seam along y (edge diff %.1f, neighbour diff %.1f)" % (name, s, adj))
        if name.endswith("_n.png"):
            if a[..., 2].mean() < 170.0:
                errors.append("%s: normal map does not face +Z (mean blue %.0f)" % (name, a[..., 2].mean()))
            base = name.replace("_n.png", ".png")
            if base in SPEC and SPEC[base][:2] != (w, h):
                errors.append("%s: size differs from its albedo" % name)
        if mode == "RGBA":
            alpha = a[..., 3]
            if (alpha == 0).mean() < 0.5 or (alpha > 200).mean() < 0.01:
                errors.append("%s: overlay must be mostly transparent with some opaque paint" % name)
        if a.std() < 4.0:
            errors.append("%s: image is flat (std %.1f), nothing drawn" % (name, a.std()))
    check_emission(errors)
    for e in errors:
        print("FAIL", e)
    if errors:
        print("FAILED: %d problem(s)" % len(errors))
        return 1
    print("SUCCESS: CITY TEXTURES OK n=%d" % (len(SPEC) + len(EMISSION)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
