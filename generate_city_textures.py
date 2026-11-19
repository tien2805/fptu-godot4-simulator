# -*- coding: utf-8 -*-
"""Texture THÀNH PHỐ cho thế giới mở trên bản đồ thật (MapBuilder, plan Task 2) theo art direction GTA Vice City:
mặt đứng pastel (hồng / bạc hà / đào / tím nhạt) với các dải ngang art-deco, kính xanh ngọc ánh hoàng hôn,
tô phẳng kiểu PS2. Vẽ hoàn toàn bằng code Pillow/numpy, KHÔNG dùng ảnh thật, KHÔNG dùng ảnh AI.

Mỗi file rộng 512 px, lặp được theo x; mặt đứng 1 tầng cũng lặp được theo y. "Tile" = kích thước thật một lần lặp
phủ lên tường, ghi trong bảng TILE_W / TILE_STOREYS dưới đây (plan Task 2 Output và Task 3 build_building chép lại
bảng này). Mesh của MapBuilder có UV u = chiều dài cạnh / 3 m, v = số tầng (levels), nên _mat_for_style(style) đặt
uv1_scale = Vector3(3.0 / TILE_W[style], 1.0 / TILE_STOREYS[style], 1.0). Quy tắc duy nhất cho trục v: 1 / số tầng
mỗi tile; với shophouse TILE_STOREYS = 2 = levels của mọi shophouse trong mapdata.json (height 7,2 m), tức một tile
phủ trọn một căn từ lan can mái xuống vỉa hè. Mép DƯỚI ảnh = mạch sàn (vỉa hè với shophouse).

  city_tower_facade.png (+_n)    3,0 m x 1 tầng    tháp kính (Rainbow S1..S10): 1 nhịp = 2 ô kính 1,16 m, trụ hồng, dải spandrel
  city_beverly_facade.png (+_n)  3,0 m x 1 tầng    The Beverly: tường kem, sàn ban công trắng, lan can kính xanh ngọc, cửa lùa
  city_mall_facade.png           6,0 m x 1 tầng    Vincom: 4 tấm kính lớn 1,3 m dưới dải biển hiệu cam
  city_shophouse_facade.png     atlas 2048 x 1024  (Wave 8 city) hàng trên 8 mặt tiền mở 4 m x 2 tầng (TRÀ SỮA .. CƠM TẤM),
                                 hàng dưới tường hông / sau 32 m liền (lặp theo u); emission _e nửa cỡ
  city_shophouse_facade_shut.png như atlas         ban đêm: 6 mặt tiền kéo cửa cuốn, NET CỎ 5K và CƠM TẤM vẫn mở
  city_industrial_facade.png     6,0 m x 1 tầng    tôn sóng bạc hà, cửa cuốn, ô cửa sổ cao 1,2 m, ống thoát nước
  city_<style>_facade_e.png      như mặt đứng      bản đồ phát sáng ban đêm (Wave 8 city): biển hiệu đủ sáng, cửa sổ 30-45 %
                                 (tower, beverly: lưới 8 x 8 ô cửa trên UV2, 22 / 64 ô sáng)
  city_canal_water.png           8 m x 8 m          nước kênh xanh ngọc, lặp 2 chiều
  city_road_overlay.png (RGBA)   4 m dọc x 1 lòng đường ngang: vạch mép trắng + vạch tim vàng đứt (2 m vạch / 2 m trống)
  city_roof_flat.png             4 m x 4 m          mái bằng xám hồng nhạt với khe co giãn 2 m, lặp 2 chiều
Kèm file .import "keep" để Godot đóng gói nguyên bản (dự án nạp ảnh bằng FileAccess + load_png_from_buffer).
Chạy:  python generate_city_textures.py      (kiểm tra: python tests/test_city_textures.py)
"""
import os
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFont

OUT_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "assets", "textures")
os.makedirs(OUT_DIR, exist_ok=True)
random.seed(1986)

W = 512          # chiều rộng mọi texture
STOREY_M = 3.2   # chiều cao một tầng nhà cao tầng (mapdata: tower/beverly height = levels x 3,2; BE6 30 tầng = 96 m)
SHOPHOUSE_STOREY_M = 3.6   # tầng nhà phố theo mapdata (mọi shophouse: levels 2, height 7,2 m)
# Hợp đồng tile cho MapBuilder._mat_for_style(style): uv1_scale = Vector3(3.0 / TILE_W[style], 1.0 / TILE_STOREYS[style], 1.0)
TILE_W = {"tower": 3.0, "beverly": 3.0, "mall": 6.0, "industrial": 6.0, "shophouse": 32.0}   # m tường thật mỗi lần lặp theo u
TILE_STOREYS = {"tower": 1, "beverly": 1, "mall": 1, "industrial": 1, "shophouse": 2}        # số tầng mỗi lần lặp theo v

# Bảng màu Vice City (Miami thập niên 80)
PAL = {
    "pink": (242, 172, 206), "hot_pink": (236, 96, 164), "magenta": (214, 58, 150),
    "mint": (166, 228, 210), "mint_pale": (204, 228, 218), "teal": (52, 188, 190),
    "peach": (250, 204, 166), "peach_dark": (226, 170, 136), "salmon": (246, 150, 136),
    "lilac": (198, 176, 230), "lilac_light": (224, 212, 240), "lemon": (250, 236, 170), "sky": (172, 216, 236),
    "cream": (248, 240, 222), "white": (252, 250, 244), "white_warm": (246, 240, 228),
    "frame": (232, 232, 236), "silver": (226, 228, 230),
    "orange": (255, 148, 66), "orange_deep": (236, 96, 84),
    "dark": (48, 44, 62), "slab": (150, 120, 134), "concrete": (184, 182, 176),
    "shutter": (206, 206, 212), "door_teal": (112, 184, 178),
}


# Emission maps (Wave 8 city, spec 14.2): city_<style>_facade_e.png beside each facade. Signs in their own colour at
# full value (ViceStyle sign energy 1.6 > the night glow threshold 1.4: they bloom), lit windows at 30 to 45 % in a warm
# interior colour (x 1.6 stays under the threshold). ViceStyle reads these maps; no pixel test on the albedo any more.
WIN_WARM = (255, 196, 128)
WIN_COOL = (214, 228, 255)
WIN_TV = (120, 160, 255)
# Tower and beverly (spec 14.2 item 2): the map is an 8 x 8 grid of the window tile, sampled on UV2 (MapBuilder writes
# uv2 = (uv + a per-building whole-cell offset) / 8): 22 of 64 cells lit (13 warm, 6 cool white, 3 TV blue; 3 of them a
# little brighter), so a tower shows scattered lit rooms instead of every window at once.
WINDOW_GRID = 8
GRID_LIT = 22
GRID_COLOURS = [WIN_WARM] * 13 + [WIN_COOL] * 6 + [WIN_TV] * 3


def window_grid(em, seed):
    """The 8 x 8 grid map of one window tile's emission layer `em` (lit where em is not black)."""
    w, h = em.size
    cw, ch = w // WINDOW_GRID, max(1, int(round(h / WINDOW_GRID)))
    mask = np.asarray(em.resize((cw, ch), Image.NEAREST)).max(axis=2) > 0
    rng = random.Random(seed)
    cells = list(range(WINDOW_GRID * WINDOW_GRID))
    rng.shuffle(cells)
    out = np.zeros((ch * WINDOW_GRID, cw * WINDOW_GRID, 3), dtype=np.float32)
    for k, cell in enumerate(cells[:GRID_LIT]):
        col = GRID_COLOURS[k]
        val = 0.44 if k % 7 == 3 else 0.36
        gx, gy = cell % WINDOW_GRID, cell // WINDOW_GRID
        block = out[gy * ch:(gy + 1) * ch, gx * cw:(gx + 1) * cw]
        for i in range(3):
            block[..., i][mask] = col[i] * val
    return Image.fromarray(np.clip(np.round(out), 0, 255).astype(np.uint8), "RGB")


def full_value(c):
    """The colour at full value (HSV V = 1): its brightest channel at 255."""
    m = max(1, max(c[:3]))
    return tuple(int(round(v * 255.0 / m)) for v in c[:3])


# ---------------------------------------------------------------- tiện ích (chép từ generate_facade_texture.py)
def save(im, name):
    path = os.path.join(OUT_DIR, name)
    im.save(path)
    imp = path + ".import"
    if not os.path.exists(imp):
        with open(imp, "w", encoding="utf-8", newline="\n") as f:
            f.write('[remap]\n\nimporter="keep"\n')
    print("  wrote", name)


def normal_from_height(h, strength=2.0):
    gx = (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)) * 0.5
    gy = (np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)) * 0.5
    nx, ny, nz = -gx * strength, gy * strength, np.ones_like(h)
    l = np.sqrt(nx * nx + ny * ny + nz * nz)
    rgb = np.stack([nx / l, ny / l, nz / l], axis=-1) * 0.5 + 0.5
    return Image.fromarray((np.clip(rgb, 0, 1) * 255).astype(np.uint8), "RGB")


def noise(w, h, octaves=4, persistence=0.5, seed=0, cell0=4):
    """Như generate_facade_texture.noise nhưng TUẦN HOÀN: lưới ngẫu nhiên mỗi octave được xếp 3x3 trước khi
    phóng to rồi cắt ô giữa, nên kết quả lặp được theo cả hai trục (cần cho texture tile).
    cell0 = cỡ ô (px) của octave mịn nhất; cell0 lớn (16..32) cho nhiễu mềm, không có hạt."""
    rng = np.random.default_rng(seed)
    acc = np.zeros((h, w), dtype=np.float32)
    amp, total = 1.0, 0.0
    for o in range(octaves):
        cell = cell0 * 2 ** o
        small = rng.random((max(2, h // cell), max(2, w // cell))).astype(np.float32)
        big = Image.fromarray((np.tile(small, (3, 3)) * 255).astype(np.uint8), "L").resize((w * 3, h * 3), Image.BICUBIC)
        acc += np.asarray(big, dtype=np.float32)[h:2 * h, w:2 * w] / 255.0 * amp
        total += amp
        amp *= persistence
    return acc / total


def blur_wrap(a, passes=2):
    """Làm mờ hộp 3x3 tuần hoàn (np.roll) để mép bản đồ độ cao thành vát 2-3 px mà vẫn tile được."""
    for _ in range(passes):
        a = sum(np.roll(np.roll(a, dy, 0), dx, 1) for dy in (-1, 0, 1) for dx in (-1, 0, 1)) / 9.0
    return a


def font(size, bold=True):
    for name in (["arialbd.ttf", "segoeuib.ttf"] if bold else ["arial.ttf", "segoeui.ttf"]):
        try:
            return ImageFont.truetype(name, size)
        except Exception:
            pass
    return ImageFont.load_default()


class Canvas:
    """Albedo RGB + bản đồ độ cao L vẽ song song. Mọi hình được vẽ thêm ở +-W (và +-H khi wrap_y) nên hình cắt
    qua mép tile sẽ nối liền ở mép đối diện (tile không có đường nối)."""

    def __init__(self, w, h, base, noise_amp=5.0, seed=0, height=0.6, wrap_y=True):
        self.w, self.h = w, h
        if isinstance(base, np.ndarray):
            arr = base.astype(np.float32)
        else:
            n = noise(w, h, 3, 0.5, seed)
            arr = np.array(base, np.float32)[None, None, :] + ((n - 0.5) * noise_amp)[:, :, None]
        self.im = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGB")
        if isinstance(height, np.ndarray):
            self.hm = Image.fromarray((np.clip(height, 0, 1) * 255).astype(np.uint8), "L")
        else:
            self.hm = Image.new("L", (w, h), int(round(height * 255)))
        self.d = ImageDraw.Draw(self.im, "RGBA")
        self.dh = ImageDraw.Draw(self.hm)
        # Emission layer (spec 14.2 item 1): black; glass() paints the window colour, an opaque rect() drawn later
        # (mullions, frames) paints it black again, rect(..., emit=colour) / text(..., emit=colour) paint signs.
        self.em = Image.new("RGB", (w, h), (0, 0, 0))
        self.de = ImageDraw.Draw(self.em)
        self.win_col = WIN_WARM
        self.win_val = 0.38
        ys = (-h, 0, h) if wrap_y else (0,)
        self.offsets = [(dx, dy) for dx in (-w, 0, w) for dy in ys]

    def _boxes(self, box):
        x0, y0, x1, y1 = [int(round(v)) for v in box]
        return [[x0 + dx, y0 + dy, x1 + dx, y1 + dy] for dx, dy in self.offsets]

    def hrect(self, box, height):
        for b in self._boxes(box):
            self.dh.rectangle(b, fill=int(round(height * 255)))

    def rect(self, box, fill, height=None, emit=None):
        opaque = len(fill) == 3 or fill[3] >= 255
        for b in self._boxes(box):
            self.d.rectangle(b, fill=fill)
            if emit is not None:
                self.de.rectangle(b, fill=tuple(emit[:3]))
            elif opaque:
                self.de.rectangle(b, fill=(0, 0, 0))
        if height is not None:
            self.hrect(box, height)

    def poly(self, pts, fill, height=None):
        for dx, dy in self.offsets:
            p = [(x + dx, y + dy) for x, y in pts]
            self.d.polygon(p, fill=fill)
            if height is not None:
                self.dh.polygon(p, fill=int(round(height * 255)))

    def vgrad(self, box, top, bottom, height=None, emit=False):
        x0, y0, x1, y1 = [int(round(v)) for v in box]
        n = max(1, y1 - y0 - 1)
        for i, yy in enumerate(range(y0, y1)):
            t = i / n
            c = tuple(int(round(top[k] + (bottom[k] - top[k]) * t)) for k in range(3)) + (255,)
            e = full_value(c) if emit else (0, 0, 0)
            for dx, dy in self.offsets:
                self.d.line([(x0 + dx, yy + dy), (x1 - 1 + dx, yy + dy)], fill=c)
                self.de.line([(x0 + dx, yy + dy), (x1 - 1 + dx, yy + dy)], fill=e)
        if height is not None:
            self.hrect(box, height)

    def slats(self, box, color, pitch, height=None, line=1, shade=(0, 0, 0, 70)):
        """Cửa cuốn / tấm lá sách: nền màu + vạch tối mỗi `pitch` px."""
        self.rect(box, color, height)
        x0, y0, x1, y1 = [int(round(v)) for v in box]
        y = y0
        while y < y1:
            self.rect([x0, y, x1, min(y1, y + line)], shade, None if height is None else height - 0.08)
            y += pitch

    def paste(self, img, xy):
        for dx, dy in self.offsets:
            self.im.paste(img, (xy[0] + dx, xy[1] + dy), img)

    def glass(self, box, seed=0, height=None, top=(96, 198, 216), bottom=(28, 62, 112)):
        """Kính: gradient trời xanh ngọc -> xanh đậm, 2 vệt phản chiếu hoàng hôn (cam, hồng) chéo, viền sáng trên."""
        x0, y0, x1, y1 = [int(round(v)) for v in box]
        bw, bh = max(1, x1 - x0), max(1, y1 - y0)
        g = Image.new("RGBA", (bw, bh))
        gd = ImageDraw.Draw(g, "RGBA")
        for yy in range(bh):
            t = yy / max(1, bh - 1)
            gd.line([(0, yy), (bw, yy)], fill=tuple(int(round(top[k] + (bottom[k] - top[k]) * t)) for k in range(3)) + (255,))
        rng = random.Random(seed)
        for col, frac in (((255, 158, 96, 86), 0.5), ((236, 92, 170, 64), 0.18)):
            sx = int(bw * (frac + rng.uniform(-0.08, 0.08)))
            wd = max(2, int(bw * 0.2))
            gd.polygon([(sx, bh), (sx + wd, bh), (sx + wd + bh // 2, 0), (sx + bh // 2, 0)], fill=col)
        gd.rectangle([0, 0, bw, max(1, bh // 18)], fill=(255, 255, 255, 44))
        self.paste(g, (x0, y0))
        lit = tuple(int(round(v * self.win_val)) for v in self.win_col)
        for b in self._boxes(box):
            self.de.rectangle([b[0], b[1], b[2] - 1, b[3] - 1], fill=lit)
        if height is not None:
            self.hrect(box, height)

    def text(self, xy, s, fill, fnt, emit=None):
        for dx, dy in self.offsets:
            self.d.text((xy[0] + dx, xy[1] + dy), s, fill=fill, font=fnt, anchor="mm")
            if emit is not None:
                self.de.text((xy[0] + dx, xy[1] + dy), s, fill=tuple(emit[:3]), font=fnt, anchor="mm")

    def height(self):
        return np.asarray(self.hm, dtype=np.float32) / 255.0

    def normal(self, seed, strength=1.6):
        h = blur_wrap(self.height()) + (noise(self.w, self.h, 4, 0.5, seed) - 0.5) * 0.03
        return normal_from_height(h, strength)


def ppm_for(tile_w_m):
    """px/m và chiều cao ảnh (px) cho một tile rộng tile_w_m, cao 1 tầng."""
    ppm = W / tile_w_m
    return ppm, int(round(STOREY_M * ppm))


# ---------------------------------------------------------------- mặt đứng
def make_tower():
    """Tháp kính 3 m x 1 tầng: trụ hồng rộng 0,6 m nằm giữa mép tile, 2 ô kính 1,16 m, spandrel đào với dải xanh ngọc."""
    ppm, H = ppm_for(TILE_W["tower"])
    P = lambda m: int(round(m * ppm))
    c = Canvas(W, H, PAL["cream"], noise_amp=4, seed=11, height=0.7)
    y_sp = P(2.3)
    c.rect([0, y_sp, W, H], PAL["peach"], 0.72)                              # spandrel
    c.rect([0, y_sp, W, y_sp + P(0.16)], PAL["teal"], 0.74)                   # dải xanh ngọc ngay dưới kính
    c.rect([0, y_sp + P(0.16), W, y_sp + P(0.21)], PAL["white"], 0.74)        # pinstripe trắng
    c.rect([0, H - P(0.32), W, H - P(0.24)], PAL["magenta"], 0.72)            # pinstripe magenta gần sàn
    c.rect([0, H - P(0.04), W, H], PAL["slab"], 0.62)                        # mạch sàn (nửa dưới)
    c.rect([0, 0, W, P(0.04)], PAL["slab"], 0.62)                            # mạch sàn (nửa trên, nối khi lặp)
    gx0, gx1, gy0 = P(0.30), P(2.70), P(0.10)
    c.rect([gx0 - P(0.06), P(0.04), gx1 + P(0.06), y_sp + P(0.03)], PAL["frame"], 0.66)   # khung
    c.glass([gx0, gy0, gx1, y_sp], seed=1, height=0.42)
    c.rect([P(1.46), gy0, P(1.54), y_sp], PAL["frame"], 0.66)                 # đố giữa -> 2 ô 1,16 m
    c.rect([gx0, P(1.25), gx1, P(1.25) + 3], PAL["frame"], 0.66)             # thanh ngang mỏng
    c.rect([-P(0.30), 0, P(0.30), H], PAL["pink"], 0.9)                      # trụ hồng giữa mép
    c.rect([-P(0.035), 0, P(0.035), H], PAL["white"], 0.9)                   # pinstripe dọc trụ
    save(c.im, "city_tower_facade.png")
    save(c.normal(12), "city_tower_facade_n.png")
    save(window_grid(c.em, 101), "city_tower_facade_e.png")


def make_beverly():
    """The Beverly 3 m x 1 tầng: sàn ban công trắng 0,3 m vắt qua mạch tầng, lan can kính xanh ngọc 1,1 m,
    cửa lùa kính phía sau, tường kem, pinstripe xanh ngọc trên lanh tô."""
    ppm, H = ppm_for(TILE_W["beverly"])
    P = lambda m: int(round(m * ppm))
    c = Canvas(W, H, PAL["cream"], noise_amp=4, seed=21, height=0.75)
    c.rect([0, P(0.14), W, P(0.20)], PAL["teal"], 0.78)                      # pinstripe lanh tô
    c.rect([P(0.39), P(0.30), P(2.61), P(2.95)], PAL["frame"], 0.6)           # khung cửa lùa
    c.glass([P(0.45), P(0.36), P(2.55), P(2.95)], seed=2, height=0.4)
    c.rect([P(1.47), P(0.36), P(1.53), P(2.95)], PAL["frame"], 0.6)           # đố giữa cửa lùa
    c.rect([P(0.25), P(1.85), P(2.75), P(2.95)], PAL["teal"] + (150,), 0.62)  # lan can kính (trong mờ)
    c.rect([P(0.25), P(1.85), P(2.75), P(1.90)], PAL["silver"], 0.66)         # tay vịn
    for x in (0.25, 1.5, 2.75):
        c.rect([P(x) - 2, P(1.85), P(x) + 2, P(2.95)], PAL["silver"], 0.66)   # trụ lan can
    c.rect([P(0.25), P(2.95), P(2.75), H], PAL["white"], 1.0)                 # sàn ban công (phần dưới)
    c.rect([P(0.25), 0, P(2.75), P(0.05)], PAL["white"], 1.0)                 # mép trên sàn (nối khi lặp)
    c.rect([P(0.25), H - P(0.06), P(2.75), H], PAL["peach_dark"], 0.95)       # bóng dưới sàn
    c.rect([-P(0.25), 0, P(0.25), H], PAL["white_warm"], 0.85)               # vách ngăn căn hộ giữa mép
    save(c.im, "city_beverly_facade.png")
    save(c.normal(22), "city_beverly_facade_n.png")
    save(window_grid(c.em, 102), "city_beverly_facade_e.png")


def make_mall():
    """Vincom 6 m x 1 tầng: dải biển hiệu cam (gradient) với hoạ tiết thoi, 4 tấm kính 1,3 m, trụ tím nhạt giữa mép."""
    ppm, H = ppm_for(TILE_W["mall"])
    P = lambda m: int(round(m * ppm))
    c = Canvas(W, H, PAL["lilac_light"], noise_amp=3, seed=31, height=0.7)
    c.rect([0, H - P(0.05), W, H], PAL["slab"], 0.6)
    c.rect([0, 0, W, P(0.03)], PAL["slab"], 0.6)
    c.vgrad([0, P(0.03), W, P(0.78)], PAL["orange"], PAL["orange_deep"], 0.76, emit=True)   # dải biển hiệu (phát sáng)
    c.rect([0, P(0.03), W, P(0.08)], (255, 204, 128), 0.76, emit=full_value((255, 204, 128)))
    c.rect([0, P(0.72), W, P(0.78)], PAL["cream"], 0.76, emit=PAL["white"])
    for k in range(5):                                                      # hoạ tiết thoi art-deco
        cx, cy, s = P(1.0 + k), P(0.40), P(0.15)
        diamond = [(cx, cy - s), (cx + s, cy), (cx, cy + s), (cx - s, cy)]
        c.poly(diamond, PAL["cream"] + (210,), 0.78)
        for dx, dy in c.offsets:
            c.de.polygon([(x + dx, y + dy) for x, y in diamond], fill=PAL["white"])
    c.rect([P(0.34), P(0.78), P(5.66), H - P(0.05)], PAL["frame"], 0.66)
    c.glass([P(0.40), P(0.84), P(5.60), H - P(0.05)], seed=3, height=0.4)
    for k in range(1, 4):
        c.rect([P(0.4 + 1.3 * k) - 3, P(0.78), P(0.4 + 1.3 * k) + 3, H - P(0.05)], PAL["frame"], 0.66)
    c.rect([P(0.40), P(1.95) - 2, P(5.60), P(1.95) + 2], PAL["frame"], 0.66)
    c.rect([-P(0.40), 0, P(0.40), H], PAL["lilac"], 0.9)                      # trụ giữa mép
    c.rect([-P(0.05), 0, P(0.05), H], PAL["magenta"], 0.9)
    save(c.im, "city_mall_facade.png")
    save(c.em, "city_mall_facade_e.png")


# Shophouse atlas (Wave 8 city, spec 14.3): 2048 x 1024, 64 px/m across. Top row: eight open fronts of 4 m x 2 storeys
# (the upper storey above, the shop below); bottom row: side and back wall drawn as one continuous 32 m strip that tiles
# along u (plaster, stains, small windows, AC boxes, a painted ad). Drawn at 64 px/m both ways (2048 x 922) and
# stretched to 1024 rows, so each row is 512 px = 2 storeys of 3.6 m. MapBuilder maps a front edge bay by bay onto one
# hashed cell of the top row and a side edge continuously onto the bottom row; the plaster is near white so the
# per-building vertex colour tints it.
SHOP_ATLAS_W, SHOP_ATLAS_H = 2048, 1024
SHOP_PPM = 64.0
SHOP_CELL_M = 4.0
# name, sign colour, letter colour, open at night (interior lit in the emission map, no shutter in the shut map)
FRONT_SHOPS = [
    ("TRÀ SỮA", (236, 96, 164), (252, 250, 244), False),
    ("TẠP HÓA CÔ BA", (40, 176, 180), (252, 250, 244), False),
    ("BÁNH MÌ", (250, 204, 64), (160, 36, 28), False),
    ("SỬA XE", (56, 104, 214), (252, 250, 244), False),
    ("CẮT TÓC NAM NỮ", (206, 52, 140), (252, 250, 244), False),
    ("PHOTOCOPY", (242, 242, 238), (28, 70, 172), False),
    ("NET CỎ 5K", (56, 186, 86), (252, 250, 244), True),
    ("CƠM TẤM", (255, 140, 52), (252, 250, 244), True),
]
SIDE_AD = ("KHOAN CẮT BÊ TÔNG", "0123 456 789")


def fit_font(s, max_w, size):
    """The biggest bold font up to `size` px in which `s` fits in `max_w` px."""
    while size > 8:
        f = font(size)
        if f.getlength(s) <= max_w:
            return f
        size -= 1
    return font(size)


def draw_shophouse(shut=False):
    """The shophouse atlas (albedo, emission at half size). shut = the night albedo: the fronts that close at night
    have their shutters down (ViceStyle swaps it in at night)."""
    P = lambda m: int(round(m * SHOP_PPM))
    h = int(round(2 * TILE_STOREYS["shophouse"] * SHOPHOUSE_STOREY_M * SHOP_PPM))      # 922 px, stretched to 1024
    c = Canvas(SHOP_ATLAS_W, h, (247, 244, 238), noise_amp=6, seed=41, height=0.7, wrap_y=False)
    rng = random.Random(1986)
    for i, shop in enumerate(FRONT_SHOPS):
        draw_front(c, P, i, shop, rng, shut)
    draw_side_row(c, P, 2 * SHOPHOUSE_STOREY_M, random.Random(77))
    im = c.im.resize((SHOP_ATLAS_W, SHOP_ATLAS_H), Image.BICUBIC)
    em = c.em.resize((SHOP_ATLAS_W // 2, SHOP_ATLAS_H // 2), Image.BILINEAR)
    return im, em


def draw_window(c, box, lit, frame=(250, 250, 246), sill=True, seed=0):
    """A frame, glass (lit or dark in the emission map), a centre mullion and a sill."""
    x0, y0, x1, y1 = box
    c.rect([x0 - 4, y0 - 4, x1 + 4, y1 + 4], frame, 0.66)
    c.win_val = 0.38 if lit else 0.0
    c.glass(box, seed=seed, height=0.42)
    c.win_val = 0.38
    mx = (x0 + x1) // 2
    c.rect([mx - 2, y0, mx + 2, y1], frame, 0.66)
    if sill:
        c.rect([x0 - 7, y1 + 4, x1 + 7, y1 + 9], (236, 232, 224), 0.72)


def draw_front(c, P, i, shop, rng, shut):
    name, sign, ink, open_night = shop
    x0 = i * SHOP_CELL_M
    X = lambda m: P(x0 + m)
    g0 = SHOPHOUSE_STOREY_M
    # upper storey: parapet cap, a coloured band, the floor ledge; window layout by i % 4
    c.rect([X(0), P(0), X(4), P(0.28)], (252, 252, 250), 0.82)
    c.rect([X(0), P(0.28), X(4), P(0.34)], PAL["teal"] if i % 2 else PAL["salmon"], 0.8)
    lit = i in (1, 4, 6)
    v = i % 4
    if v == 0:      # two windows, potted plants on the sills
        for k, wx in enumerate((0.5, 2.4)):
            draw_window(c, [X(wx), P(1.0), X(wx + 1.1), P(2.5)], lit and k == 0, seed=50 + i)
            for pk in range(3):
                px = X(wx + 0.15 + pk * 0.33)
                c.rect([px, P(2.32), px + P(0.18), P(2.5)], (176, 92, 60), 0.75)
                c.poly([(px - 4, P(2.34)), (px + P(0.09), P(2.06)), (px + P(0.18) + 4, P(2.34))], (70, 150, 80), 0.78)
    elif v == 1:    # one wide window, an AC box under it
        draw_window(c, [X(0.6), P(0.95), X(3.4), P(2.35)], lit, seed=60 + i)
        c.rect([X(2.6), P(2.62), X(3.5), P(3.12)], (232, 234, 236), 0.8)
        for k in range(6):
            c.rect([X(2.68), P(2.7 + k * 0.065), X(3.15), P(2.7 + k * 0.065) + 2], (150, 154, 160), 0.76)
        c.rect([X(3.2), P(2.72), X(3.42), P(3.02)], (120, 124, 130), 0.76)
        c.rect([X(3.0), P(3.12), X(3.04), P(3.46)], (190, 186, 176, 120))     # drip stain
    elif v == 2:    # balcony door, railing, laundry line
        draw_window(c, [X(1.4), P(0.9), X(2.6), P(3.3)], lit, sill=False, seed=70 + i)
        c.rect([X(0.25), P(2.35), X(3.75), P(2.42)], (250, 250, 246), 0.82)
        for k in range(15):
            bx = X(0.3 + k * 0.24)
            c.rect([bx, P(2.42), bx + 4, P(3.3)], (246, 246, 240), 0.8)
        c.rect([X(0.25), P(3.3), X(3.75), P(3.42)], (236, 232, 224), 0.82)
        c.rect([X(0.3), P(1.15), X(3.7), P(1.15) + 2], (90, 90, 96), 0.7)
        cols = [(236, 96, 164), (66, 140, 220), (250, 220, 90), (250, 250, 250), (120, 200, 160)]
        for k in range(5):
            cx = X(0.45 + k * 0.62)
            c.rect([cx, P(1.17), cx + P(0.38), P(1.17 + 0.42 + 0.12 * (k % 2))], cols[(k + i) % len(cols)], 0.74)
    else:           # two windows with green louvre shutters folded open
        for k, wx in enumerate((0.75, 2.35)):
            draw_window(c, [X(wx), P(1.0), X(wx + 0.9), P(2.45)], lit and k == 1, seed=80 + i)
            for sx in (wx - 0.42, wx + 0.94):
                c.slats([X(sx), P(0.96), X(sx + 0.38), P(2.49)], (96, 168, 120), max(3, P(0.07)), 0.7, shade=(0, 0, 0, 60))
    c.rect([X(0), P(g0 - 0.14), X(4), P(g0)], (252, 252, 250), 0.82)
    # ground storey: the sign, the rolled shutter box, the opening, the step
    c.rect([X(0.12), P(g0 + 0.12), X(3.88), P(g0 + 0.84)], (252, 252, 250), 0.78)
    c.rect([X(0.16), P(g0 + 0.16), X(3.84), P(g0 + 0.80)], sign, 0.78, emit=full_value(sign))
    fnt = fit_font(name, P(3.4), P(0.44))
    c.text((X(2.0), P(g0 + 0.48)), name, ink + (255,), fnt, emit=full_value(ink))
    oy0, oy1 = g0 + 0.98, 2 * g0 - 0.18
    c.rect([X(0.25), P(g0 + 0.84), X(3.75), P(oy0)], (112, 114, 122), 0.7)
    ob = [X(0.3), P(oy0), X(3.7), P(oy1)]
    draw_interior(c, P, X, i, oy0, oy1, rng)
    if open_night:
        a = np.asarray(c.im.crop(ob), dtype=np.float32) * 0.42
        if i == 6:      # the internet cafe: the monitors glow on their own
            a = np.where(a[..., 2:3] > a[..., 0:1] * 1.25, a * 1.35, a * 0.55)
        c.em.paste(Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGB"), (ob[0], ob[1]))
    if shut and not open_night:
        c.slats(ob, PAL["shutter"], max(3, P(0.1)), 0.62)
        c.rect([ob[0], ob[3] - P(0.12), ob[2], ob[3]], (150, 150, 158), 0.6)
        c.rect([X(1.92), ob[3] - P(0.3), X(2.08), ob[3] - P(0.12)], (70, 70, 76), 0.6)     # padlock
        c.rect([ob[0], ob[3] - P(0.5), ob[2], ob[3]], (90, 84, 70, 40))                      # road dust
    for px in (0.0, 3.7):   # pilasters with dirt at the foot
        c.rect([X(px), P(g0 + 0.84), X(px + 0.3), P(2 * g0)], (244, 240, 232), 0.78)
        c.rect([X(px), P(2 * g0 - 0.45), X(px + 0.3), P(2 * g0)], (150, 140, 120, 60))
    c.rect([X(0), P(oy1), X(4), P(2 * g0)], PAL["concrete"], 0.7)
    if i == 4:      # the barber's striped pole on the right pilaster
        px0, px1 = X(3.74), X(3.96)
        c.rect([px0, P(oy0 - 0.1), px1, P(oy0 + 1.0)], (250, 250, 250), 0.8)
        for k in range(10):
            y = P(oy0 - 0.1 + k * 0.11)
            col = [(220, 40, 50), (40, 80, 200)][k % 2]
            c.poly([(px0, y + P(0.06)), (px1, y), (px1, y + P(0.04)), (px0, y + P(0.1))], col, 0.8)
    c.rect([X(0) - 2, P(0), X(0) + 2, P(2 * g0)], (214, 208, 198), 0.85)                # party wall line


def shelf_items(c, x0, x1, y_base, h_max, rng):
    x = x0
    while x < x1 - 4:
        w = rng.randint(6, 16)
        h = rng.randint(int(h_max * 0.5), h_max)
        col = rng.choice([(236, 80, 70), (250, 200, 60), (70, 150, 220), (90, 190, 110), (250, 250, 240), (240, 130, 50)])
        c.rect([x, y_base - h, min(x1, x + w), y_base], col, 0.6)
        x += w + 1


def draw_interior(c, P, X, i, oy0, oy1, rng):
    """The open shop behind the opening (x 0.3 .. 3.7 m of the cell, y oy0 .. oy1)."""
    wall = [(250, 214, 226), (214, 200, 176), (238, 238, 232), (120, 122, 128),
            (206, 236, 226), (220, 228, 238), (34, 38, 66), (250, 226, 170)][i]
    floor = (96, 90, 84) if i in (3, 6) else (176, 160, 140)
    c.rect([X(0.3), P(oy0), X(3.7), P(oy1 - 0.45)], wall, 0.4)
    c.rect([X(0.3), P(oy1 - 0.45), X(3.7), P(oy1)], floor, 0.4)
    c.rect([X(0.3), P(oy0), X(3.7), P(oy0 + 0.12)], (0, 0, 0, 70))       # shadow under the shutter box
    if i == 0:      # milk tea: menu board, counter with cups, a drinks fridge
        c.rect([X(0.6), P(oy0 + 0.2), X(2.2), P(oy0 + 0.9)], (60, 50, 70), 0.45)
        for k in range(5):
            c.rect([X(0.7), P(oy0 + 0.3 + k * 0.12), X(1.6 + 0.1 * (k % 3)), P(oy0 + 0.3 + k * 0.12) + 3], (240, 220, 230), 0.45)
        c.rect([X(2.85), P(oy0 + 0.2), X(3.55), P(oy0 + 1.45)], (200, 230, 240), 0.45)
        for k in range(4):
            c.rect([X(2.9), P(oy0 + 0.45 + k * 0.25), X(3.5), P(oy0 + 0.45 + k * 0.25) + 3], (150, 160, 170), 0.45)
        c.rect([X(0.5), P(oy1 - 1.0), X(3.5), P(oy1)], (250, 246, 246), 0.5)
        c.rect([X(0.5), P(oy1 - 0.75), X(3.5), P(oy1 - 0.65)], (236, 96, 164), 0.5)
        for k in range(7):
            cx = X(0.65 + k * 0.4)
            c.rect([cx, P(oy1 - 1.28), cx + P(0.16), P(oy1 - 1.0)], [(200, 160, 120), (120, 200, 140), (230, 180, 200)][k % 3], 0.5)
            c.rect([cx - 1, P(oy1 - 1.31), cx + P(0.16) + 1, P(oy1 - 1.27)], (250, 250, 250), 0.5)
    elif i == 1:    # grocery: shelves full of boxes, crates, rice sacks
        for k in range(4):
            y = P(oy0 + 0.45 + k * 0.42)
            c.rect([X(0.4), y, X(3.6), y + 4], (150, 110, 70), 0.5)
            shelf_items(c, X(0.42), X(3.58), y, P(0.3), rng)
        for k in range(3):
            c.rect([X(0.4 + k * 0.3), P(oy1 - 0.55), X(0.66 + k * 0.3), P(oy1)], [(220, 60, 50), (250, 200, 50)][k % 2], 0.5)
        for k in range(2):
            c.rect([X(2.5 + k * 0.5), P(oy1 - 0.6), X(2.95 + k * 0.5), P(oy1)], (226, 214, 180), 0.5)
    elif i == 2:    # baguettes: tiled wall and the glass cart
        for k in range(1, 12):
            c.rect([X(0.3 + k * 0.3), P(oy0), X(0.3 + k * 0.3) + 1, P(oy1 - 0.45)], (210, 210, 206), 0.4)
        for k in range(1, 7):
            c.rect([X(0.3), P(oy0 + k * 0.3), X(3.7), P(oy0 + k * 0.3) + 1], (210, 210, 206), 0.4)
        c.rect([X(0.8), P(oy1 - 0.75), X(3.0), P(oy1 - 0.1)], (214, 218, 224), 0.55)
        c.rect([X(0.8), P(oy1 - 1.45), X(3.0), P(oy1 - 0.75)], (200, 230, 240), 0.55)
        for k in range(5):
            bx = X(0.95 + k * 0.4)
            c.d.ellipse([bx, P(oy1 - 1.05), bx + P(0.34), P(oy1 - 0.92)], fill=(214, 160, 90))
        c.rect([X(0.78), P(oy1 - 1.5), X(3.02), P(oy1 - 1.45)], (170, 174, 180), 0.55)
        f = fit_font("BÁNH MÌ", P(1.6), P(0.2))
        c.text((X(1.9), P(oy1 - 0.42)), "BÁNH MÌ", (200, 40, 30, 255), f)
        for wx in (1.0, 2.7):
            c.d.ellipse([X(wx) - 6, P(oy1 - 0.16), X(wx) + 6, P(oy1)], fill=(40, 40, 44))
    elif i == 3:    # motorbike repair: tool board, hanging tyres, compressor, oil stains
        c.rect([X(0.5), P(oy0 + 0.2), X(2.0), P(oy0 + 1.0)], (150, 120, 90), 0.45)
        for k in range(8):
            c.rect([X(0.6 + k * 0.17), P(oy0 + 0.3), X(0.6 + k * 0.17) + 3, P(oy0 + 0.6 + 0.05 * (k % 3))], (60, 60, 66), 0.45)
        for k in range(3):
            cx, cy, r = X(2.6 + k * 0.38), P(oy0 + 0.6 + 0.2 * (k % 2)), P(0.3)
            c.d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(30, 30, 32))
            c.d.ellipse([cx - r // 2, cy - r // 2, cx + r // 2, cy + r // 2], fill=(120, 122, 128))
        c.rect([X(0.5), P(oy1 - 0.6), X(1.2), P(oy1)], (200, 50, 40), 0.5)
        for k in range(3):
            ex = X(1.4 + k * 0.7)
            c.d.ellipse([ex, P(oy1 - 0.25), ex + P(0.5), P(oy1 - 0.1)], fill=(52, 48, 46))
    elif i == 4:    # barber: mirror, shelf, chair, striped pole on the pilaster
        c.rect([X(0.65), P(oy0 + 0.2), X(3.05), P(oy0 + 1.3)], (252, 252, 250), 0.5)
        c.rect([X(0.7), P(oy0 + 0.25), X(3.0), P(oy0 + 1.25)], (178, 214, 232), 0.5)
        c.poly([(X(1.0), P(oy0 + 1.25)), (X(1.5), P(oy0 + 0.25)), (X(1.7), P(oy0 + 0.25)), (X(1.2), P(oy0 + 1.25))], (230, 244, 250, 160), 0.5)
        c.rect([X(0.7), P(oy0 + 1.3), X(3.0), P(oy0 + 1.4)], (250, 250, 246), 0.5)
        for k in range(6):
            c.rect([X(0.85 + k * 0.35), P(oy0 + 1.12), X(0.95 + k * 0.35), P(oy0 + 1.3)], [(90, 60, 160), (60, 160, 120), (220, 120, 60)][k % 3], 0.5)
        c.rect([X(1.3), P(oy1 - 1.05), X(2.3), P(oy1 - 0.45)], (150, 30, 50), 0.5)
        c.rect([X(1.45), P(oy1 - 1.45), X(2.15), P(oy1 - 1.05)], (150, 30, 50), 0.5)
        c.rect([X(1.7), P(oy1 - 0.45), X(1.9), P(oy1 - 0.1)], (190, 194, 200), 0.5)
    elif i == 5:    # print shop: two copiers, paper stacks
        for k in range(2):
            mx = X(0.5 + k * 1.3)
            c.rect([mx, P(oy1 - 1.15), mx + P(1.0), P(oy1)], (196, 198, 204), 0.5)
            c.rect([mx, P(oy1 - 1.25), mx + P(1.0), P(oy1 - 1.15)], (120, 124, 132), 0.5)
            c.rect([mx + P(0.7), P(oy1 - 1.1), mx + P(0.92), P(oy1 - 1.0)], (60, 200, 110), 0.5)
            c.rect([mx + P(0.1), P(oy1 - 0.8), mx + P(0.9), P(oy1 - 0.76)], (150, 152, 160), 0.5)
        for k in range(4):
            y = P(oy0 + 0.35 + k * 0.32)
            c.rect([X(3.0), y, X(3.6), y + 3], (140, 120, 100), 0.5)
            c.rect([X(3.05), y - P(0.16), X(3.55), y], (252, 252, 250), 0.5)
        f = fit_font("IN MÀU - ÉP PLASTIC", P(2.2), P(0.18))
        c.rect([X(0.6), P(oy0 + 0.25), X(2.8), P(oy0 + 0.6)], (252, 252, 250), 0.5)
        c.text((X(1.7), P(oy0 + 0.43)), "IN MÀU - ÉP PLASTIC", (200, 40, 40, 255), f)
    elif i == 6:    # internet cafe: desks, glowing monitors, chair backs
        c.rect([X(0.3), P(oy0 + 0.15), X(3.7), P(oy0 + 0.22)], (90, 40, 140), 0.45)
        for k in range(4):
            mx = X(0.45 + k * 0.82)
            c.rect([mx, P(oy1 - 1.45), mx + P(0.66), P(oy1 - 1.0)], (24, 24, 30), 0.5)
            c.rect([mx + 3, P(oy1 - 1.45) + 3, mx + P(0.66) - 3, P(oy1 - 1.0) - 3], [(110, 200, 255), (130, 230, 200), (150, 170, 255), (110, 210, 250)][k], 0.5)
            c.rect([mx + P(0.3), P(oy1 - 1.0), mx + P(0.36), P(oy1 - 0.9)], (24, 24, 30), 0.5)
        c.rect([X(0.3), P(oy1 - 0.9), X(3.7), P(oy1 - 0.82)], (110, 70, 50), 0.5)
        for k in range(4):
            cx = X(0.6 + k * 0.82)
            c.rect([cx, P(oy1 - 1.05), cx + P(0.36), P(oy1 - 0.3)], (16, 16, 20), 0.5)
    else:           # broken rice: menu board, steel counter with trays, table and plastic stools
        c.rect([X(1.8), P(oy0 + 0.2), X(3.5), P(oy0 + 0.9)], (252, 250, 240), 0.45)
        c.rect([X(1.8), P(oy0 + 0.2), X(3.5), P(oy0 + 0.36)], (255, 140, 52), 0.45)
        for k in range(4):
            c.rect([X(1.9), P(oy0 + 0.45 + k * 0.1), X(3.0 + 0.1 * (k % 3)), P(oy0 + 0.45 + k * 0.1) + 3], (120, 80, 60), 0.45)
        c.rect([X(0.4), P(oy1 - 1.2), X(1.6), P(oy1)], (204, 208, 214), 0.55)
        for k in range(3):
            tx = X(0.48 + k * 0.38)
            c.rect([tx, P(oy1 - 1.32), tx + P(0.3), P(oy1 - 1.2)], [(250, 250, 244), (170, 100, 60), (240, 200, 90)][k], 0.55)
        c.rect([X(1.9), P(oy1 - 0.75), X(3.6), P(oy1 - 0.68)], (240, 240, 236), 0.5)
        for tx in (2.0, 3.45):
            c.rect([X(tx), P(oy1 - 0.68), X(tx) + 3, P(oy1)], (190, 190, 196), 0.5)
        for k in range(4):
            sx = X(1.85 + k * 0.45)
            c.rect([sx, P(oy1 - 0.38), sx + P(0.26), P(oy1)], [(220, 50, 50), (50, 110, 210)][k % 2], 0.5)


def draw_side_row(c, P, s0, rng):
    """Side and back walls (rows y = s0 .. s0 + 7.2 m), one strip over the whole 32 m that tiles along u."""
    g = SHOPHOUSE_STOREY_M
    span = SHOP_ATLAS_W / SHOP_PPM
    c.rect([0, P(s0), c.w, P(s0 + 0.2)], (238, 234, 226), 0.8)                       # parapet cap
    c.rect([0, P(s0 + g - 0.1), c.w, P(s0 + g)], (236, 232, 222), 0.78)               # storey ledge
    for k in range(34):                                                              # rain stains from the top
        x = rng.uniform(0, span)
        w = rng.uniform(0.08, 0.5)
        ln = rng.uniform(0.6, 3.2)
        y0 = s0 + (0.2 if rng.random() < 0.6 else g)
        for t in range(6):
            a = int(34 * (1.0 - t / 6.0))
            c.rect([P(x), P(y0 + ln * t / 6.0), P(x + w), P(y0 + ln * (t + 1) / 6.0)], (120, 110, 96, a))
    for t in range(8):                                                               # damp and moss at the foot
        a = int(70 * (t + 1) / 8.0)
        c.rect([0, P(s0 + 2 * g - 0.8 + t * 0.1), c.w, P(s0 + 2 * g - 0.7 + t * 0.1)], (110, 120, 96, a))
    for k, wx in enumerate((2.0, 7.5, 12.6, 18.1, 23.4, 28.2)):                      # small upper windows with grilles
        bx = [P(wx), P(s0 + 1.1), P(wx + 0.6), P(s0 + 1.9)]
        c.rect([bx[0] - 4, bx[1] - 4, bx[2] + 4, bx[3] + 4], (226, 222, 214), 0.66)
        c.win_val = 0.34 if k in (1, 4) else 0.0
        c.glass(bx, seed=90 + k, height=0.42)
        c.win_val = 0.38
        for q in range(1, 4):
            gx = bx[0] + (bx[2] - bx[0]) * q // 4
            c.rect([gx - 1, bx[1], gx + 1, bx[3]], (70, 70, 76), 0.7)
        c.rect([bx[0], (bx[1] + bx[3]) // 2 - 1, bx[2], (bx[1] + bx[3]) // 2 + 1], (70, 70, 76), 0.7)
        c.rect([bx[0], bx[3] + 4, bx[2], bx[3] + P(0.7)], (120, 110, 96, 30))
    for wx in (4.6, 15.1, 26.0):                                                     # frosted ground-floor windows
        c.rect([P(wx) - 4, P(s0 + g + 1.0) - 4, P(wx + 0.7) + 4, P(s0 + g + 1.6) + 4], (226, 222, 214), 0.66)
        c.rect([P(wx), P(s0 + g + 1.0), P(wx + 0.7), P(s0 + g + 1.6)], (196, 210, 214), 0.5)
    for wx in (5.4, 14.0, 21.1, 30.4):                                               # AC boxes with drip stains
        c.rect([P(wx), P(s0 + 2.15), P(wx + 0.8), P(s0 + 2.65)], (234, 236, 236), 0.8)
        c.d.ellipse([P(wx + 0.1), P(s0 + 2.2), P(wx + 0.5), P(s0 + 2.6)], fill=(150, 154, 160))
        c.rect([P(wx + 0.6), P(s0 + 2.65), P(wx + 0.64), P(s0 + 3.4)], (130, 120, 104, 80))
    c.rect([P(10.4), P(s0), P(10.5), P(s0 + 2 * g)], (150, 154, 160), 0.8)          # drain pipe
    for k in range(5):
        c.rect([P(10.36), P(s0 + 0.6 + k * 1.4), P(10.54), P(s0 + 0.66 + k * 1.4)], (120, 124, 130), 0.8)
    c.rect([P(19.0) - 5, P(s0 + g + 1.2) - 5, P(20.0) + 5, P(s0 + 2 * g - 0.05)], (200, 196, 188), 0.66)   # back door
    c.slats([P(19.0), P(s0 + g + 1.2), P(20.0), P(s0 + 2 * g - 0.05)], (98, 104, 112), max(3, P(0.08)), 0.6)
    f = fit_font(SIDE_AD[0], P(3.6), P(0.36))                                        # the painted ad
    c.text((P(8.4), P(s0 + g + 1.1)), SIDE_AD[0], (196, 36, 40, 235), f)
    f2 = fit_font(SIDE_AD[1], P(3.0), P(0.42))
    c.text((P(8.4), P(s0 + g + 1.65)), SIDE_AD[1], (40, 60, 170, 235), f2)


def make_shophouse():
    """The shophouse atlas (see SHOP_ATLAS_W above) and its night emission map at half size."""
    im, em = draw_shophouse()
    save(im, "city_shophouse_facade.png")
    save(em, "city_shophouse_facade_e.png")
    shut, _ = draw_shophouse(shut=True)   # the night albedo (spec 14.2 item 4): six fronts shuttered, two open
    save(shut, "city_shophouse_facade_shut.png")


def make_industrial():
    """Nhà xưởng 6 m x 1 tầng: tôn sóng bạc hà (40 sóng / tile), dải mái cá hồi, cửa cuốn xanh ngọc 2,8 m,
    ô cửa sổ cao 1,2 m, chân tường bê tông, ống thoát nước."""
    ppm, H = ppm_for(TILE_W["industrial"])
    P = lambda m: int(round(m * ppm))
    x = np.arange(W, dtype=np.float32)
    rib = np.sin(2.0 * np.pi * x * 40.0 / W)
    base = np.array(PAL["mint_pale"], np.float32)[None, None, :] + (rib * 13.0)[None, :, None]
    base = base + ((noise(W, H, 3, 0.5, 61) - 0.5) * 8.0)[:, :, None]
    hbase = np.broadcast_to(0.6 + rib[None, :] * 0.1, (H, W))
    c = Canvas(W, H, base, height=hbase)
    c.win_val = 0.32
    c.rect([0, H - P(0.03), W, H], PAL["dark"], 0.55)
    c.rect([0, 0, W, P(0.03)], PAL["dark"], 0.55)
    c.rect([0, P(0.03), W, P(0.30)], PAL["salmon"], 0.7)                     # dải mái
    c.rect([0, P(0.30), W, P(0.34)], PAL["dark"], 0.6)
    c.rect([0, P(2.75), W, H - P(0.03)], PAL["concrete"], 0.66)               # chân tường
    c.rect([P(0.52), P(0.45), P(3.48), H - P(0.03)], PAL["dark"], 0.5)        # khung cửa cuốn
    c.rect([P(0.52), P(0.45), P(3.48), P(0.70)], (90, 90, 100), 0.7)          # hộp cuốn
    c.slats([P(0.6), P(0.70), P(3.4), H - P(0.03)], PAL["door_teal"], P(0.1), 0.5, line=2)
    c.rect([P(4.14), P(0.54), P(5.46), P(1.26)], PAL["frame"], 0.66)         # ô cửa sổ cao
    c.glass([P(4.2), P(0.6), P(5.4), P(1.2)], seed=4, height=0.42)
    c.rect([P(5.77), 0, P(5.83), H], (110, 110, 120), 0.85)                  # ống thoát nước
    save(c.im, "city_industrial_facade.png")
    save(c.em, "city_industrial_facade_e.png")


# ---------------------------------------------------------------- nước, đường, mái
def make_water():
    S = 512
    n1 = noise(S, S, 4, 0.5, 51, cell0=32)                                    # mảng sáng / tối lớn, mềm
    n2 = noise(S, S, 3, 0.5, 52, cell0=16)                                    # trường mềm -> vân caustic dài
    n3 = noise(S, S, 3, 0.5, 53, cell0=8)                                     # lấp lánh thưa
    deep, light = np.array((20, 116, 142), np.float32), np.array((98, 214, 206), np.float32)
    t = np.clip((n1 - 0.32) / 0.36, 0, 1)
    arr = deep + (light - deep) * t[..., None]
    ridge = np.clip(1.0 - np.abs(n2 - 0.5) / 0.035, 0, 1) ** 2                # vân sáng kiểu caustic
    arr += np.array((150, 70, 60), np.float32) * ridge[..., None]
    sparkle = np.clip((n3 - 0.74) / 0.08, 0, 1)                               # ánh hồng hoàng hôn
    arr += np.array((90, 10, 40), np.float32) * sparkle[..., None]
    save(Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGB"), "city_canal_water.png")


def make_road_overlay():
    """RGBA 4 m dọc đường (x) x 1 lòng đường (y): vạch mép trắng liền, vạch tim vàng đứt 2 m nằm vắt qua mép tile."""
    Wo, Ho = 512, 256
    im = Image.new("RGBA", (Wo, Ho), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    white, yellow = (245, 245, 238, 235), (248, 204, 64, 235)
    d.rectangle([0, 6, Wo, 12], fill=white)
    d.rectangle([0, Ho - 13, Wo, Ho - 7], fill=white)
    yc = Ho // 2
    d.rectangle([384, yc - 3, Wo, yc + 3], fill=yellow)
    d.rectangle([0, yc - 3, 127, yc + 3], fill=yellow)
    a = np.asarray(im).astype(np.float32)
    wear = noise(Wo, Ho, 4, 0.6, 71)
    holes = noise(Wo, Ho, 5, 0.5, 72)
    a[..., 3] *= (0.72 + 0.28 * wear) * (holes < 0.93)
    save(Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA"), "city_road_overlay.png")


def make_roof():
    S = 512
    n = noise(S, S, 5, 0.65, 81)
    lo = noise(S, S, 6, 1.7, 82)                                              # chỉ còn octave thô: mảng ố
    arr = np.array((208, 196, 184), np.float32)[None, None, :] + ((n - 0.5) * 30)[..., None]
    arr += ((lo - 0.5) * 24)[..., None] * np.array((1.0, 0.9, 0.8), np.float32)
    joint = np.array((160, 150, 142), np.float32)
    for k in (0, 256):
        arr[:, [(k - 1) % S, k, (k + 1) % S]] = joint                          # khe co giãn dọc (x = 0 vắt qua mép)
        arr[[(k - 1) % S, k, (k + 1) % S], :] = joint                          # khe co giãn ngang
    save(Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGB"), "city_roof_flat.png")


if __name__ == "__main__":
    make_tower()
    make_beverly()
    make_mall()
    make_shophouse()
    make_industrial()
    make_water()
    make_road_overlay()
    make_roof()
    print("DONE")
