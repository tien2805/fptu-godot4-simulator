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


# ---------------------------------------------------------------- wave "phố thật": tower skins
# city_skin_<skin>.png (512 x 768) + city_skin_<skin>_e.png (256 x 256), the atlas contract of scripts/city/TowerKit.gd
# (header "ATLAS CONTRACT"): nine rows of one storey; row 0 the crown storey, rows 1-6 body storeys (TowerSkins rows),
# rows 7-8 the podium (eight 64 px shopfront cells, one bay x two storeys: row 8 the ground storey, row 7 the sign above
# the 4.0 m canopy and the mezzanine). Rows 0-6 span 18 m (six 3 m bays) and tile along x. The emission map is an 8 x 8
# grid of one-bay one-storey cells (UV2): row 0 crown (dark but lumiere / mall lines), rows 1-6 lit windows (about 35 %,
# warm 60 / cool 25 / TV 15 %, at 30-40 % value), row 7 the eight shops (glass glow, the sign at full value).
# SKINS holds the hexes of scripts/city/TowerSkins.gd (tests/test_city_textures.py checks they are the same).
SKIN_W, SKIN_H, SKIN_ROWS = 512, 768, 9
SKIN_TILE_M = 18.0
SKIN_E = 256
SKINS = {
    "beverly": {"body": "#46484D", "glass": "#3A4652", "band": "#C9A04A", "accent": "#EDEDEA", "podium": "#5C5A52", "crown": "#EDEDEA", "canopy": "#3E4046"},
    "oasis": {"body": "#5A524C", "glass": "#3E4650", "band": "#D9CBB0", "accent": "#C9CCCF", "podium": "#D8C9B0", "crown": "#D9CBB0", "canopy": "#D8C9B0"},
    "solari": {"body": "#6E6A66", "glass": "#3C4550", "band": "#C9A04A", "accent": "#EDEDE8", "podium": "#D6D0C4", "crown": "#EDEDE8", "canopy": "#D6D0C4"},
    "glory": {"body": "#3B3E44", "glass": "#3A4652", "band": "#EDEDE8", "accent": "#E3B33A", "podium": "#DCD8CE", "crown": "#E3B33A", "canopy": "#DCD8CE"},
    "rainbow": {"body": "#F1F1EE", "glass": "#4C5A68", "band": "#9DA1A6", "accent": "#3A3C40", "podium": "#F1F1EE", "crown": "#F1F1EE", "canopy": "#E4E4E0"},
    "origami": {"body": "#E6E8EA", "glass": "#4A5560", "band": "#9DA1A6", "accent": "#C4C8CC", "podium": "#E6E8EA", "crown": "#E6E8EA", "canopy": "#D8DADC"},
    "masteri": {"body": "#F2F3F3", "glass": "#4A4F55", "band": "#7FA7C9", "accent": "#DADDE0", "podium": "#6B5640", "crown": "#F2F3F3", "canopy": "#6B5640"},
    "lumiere": {"body": "#EEE9E0", "glass": "#4A5058", "band": "#B7AA98", "accent": "#4E7A3E", "podium": "#4A4A4A", "crown": "#EEE9E0", "canopy": "#4A4A4A"},
    "opus": {"body": "#A9A9A4", "glass": "#2E3236", "band": "#8E8E8A", "accent": "#4F8F5A", "podium": "#A9A9A4", "crown": "#A9A9A4", "canopy": "#2E7DBA"},
    "mall": {"body": "#6FC3D6", "glass": "#5BAFC4", "band": "#E8EEF0", "accent": "#A7DCE6", "podium": "#A9B8C2", "crown": "#E8EEF0", "canopy": "#3C3F44", "pleat": "#B9D3E3", "line": "#7FF3FF"},
    "ginza": {"body": "#EFE8DA", "glass": "#2E3440", "band": "#D8C49A", "accent": "#F6F4EE", "podium": "#D8C49A", "crown": "#F6F4EE", "canopy": "#D8C49A"},
    "office": {"body": "#F2F3F3", "glass": "#6F94B8", "band": "#4E7A3E", "accent": "#DCDFE2", "podium": "#C9CED4", "crown": "#F2F3F3", "canopy": "#C9CED4"},
}
# The emission cell window box per skin (x0, y0, x1, y1 in 0..1 of a cell), = TowerSkins "em_win".
SKIN_EM_WIN = {
    "beverly": (0.12, 0.1, 0.88, 0.86), "oasis": (0.14, 0.12, 0.86, 0.84), "solari": (0.14, 0.12, 0.86, 0.84),
    "glory": (0.14, 0.14, 0.86, 0.84), "rainbow": (0.18, 0.16, 0.82, 0.8), "origami": (0.05, 0.22, 0.95, 0.74),
    "masteri": (0.2, 0.18, 0.8, 0.78), "lumiere": (0.16, 0.14, 0.84, 0.82), "opus": (0.2, 0.2, 0.8, 0.8),
    "mall": (0.0, 0.08, 1.0, 0.92), "ginza": (0.25, 0.15, 0.75, 0.85), "office": (0.0, 0.3, 1.0, 0.72),
}
SKIN_NIGHT_CROWN = ("lumiere", "mall")
SKIN_DARK_BODY = ("opus",)          # a construction site: no lit rooms
LED_WARM = (255, 233, 200)
# The podium shopfront cells (PodiumPlan.cell_of: 0-2 drinks, 3-4 shops, 5-6 services, 7 food): generic words only,
# plain colours that are no chain's livery.
PODIUM_SIGNS = [
    ("CÀ PHÊ", (92, 62, 40), (246, 236, 214)),
    ("TRÀ SỮA", (236, 150, 176), (255, 255, 255)),
    ("NƯỚC ÉP", (244, 152, 40), (255, 255, 255)),
    ("MINIMART", (40, 150, 150), (255, 255, 255)),
    ("TẠP HÓA", (246, 206, 70), (120, 40, 24)),
    ("NHÀ THUỐC", (246, 246, 242), (30, 140, 70)),
    ("NGÂN HÀNG", (40, 52, 84), (230, 196, 110)),
    ("CƠM PHỞ", (196, 40, 36), (255, 220, 90)),
]
GINZA_PLATES = ["MINIMART", "TRÀ SỮA", "CÀ PHÊ", "NHÀ ĐẤT"]
MALL_BANNERS = [("ẨM THỰC", (226, 84, 60)), ("GIẢM GIÁ 50%", (240, 196, 40)), ("THỜI TRANG", (120, 70, 170))]


def hexc(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def shade(c, k):
    """c scaled by k (k > 1 lighter towards white, k < 1 darker)."""
    if k >= 1.0:
        return tuple(int(round(v + (255 - v) * (k - 1.0))) for v in c)
    return tuple(int(round(v * k)) for v in c)


def row_y(r):
    return int(round(r * SKIN_H / SKIN_ROWS)), int(round((r + 1) * SKIN_H / SKIN_ROWS))


class SkinAtlas:
    """One skin atlas: rects in metres per row (rows 0-6 wrap along x, 18 m per width), probes for the test."""

    def __init__(self, skin):
        self.skin = skin
        self.c = {k: hexc(v) for k, v in SKINS[skin].items()}
        self.im = Image.new("RGB", (SKIN_W, SKIN_H), self.c["body"])
        self.d = ImageDraw.Draw(self.im)
        self.ppm = SKIN_W / SKIN_TILE_M
        self.probes = []

    def px(self, m):
        return int(round(m * self.ppm))

    def rect(self, r, x0, x1, f0, f1, col, wrap=True):
        """A rect in row r from x0..x1 metres and f0..f1 of the storey (0 = top of the row)."""
        y0, y1 = row_y(r)
        h = y1 - y0
        a, b = self.px(x0), self.px(x1) - 1
        ya, yb = y0 + int(round(f0 * h)), y0 + int(round(f1 * h)) - 1
        if b < a or yb < ya:
            return
        for dx in ((-SKIN_W, 0, SKIN_W) if wrap else (0,)):
            self.d.rectangle([a + dx, ya, b + dx, yb], fill=col)

    def probe(self, key, r, xm, f):
        y0, y1 = row_y(r)
        self.probes.append((key, self.px(xm) % SKIN_W, y0 + int(round(f * (y1 - y0)))))

    def fill_row(self, r, col):
        self.rect(r, 0.0, SKIN_TILE_M, 0.0, 1.0, col)

    def glass(self, r, x0, x1, f0, f1, col=None):
        """Glass: the skin glass, a lighter top line and a pale reflection streak on the right third."""
        g = col or self.c["glass"]
        self.rect(r, x0, x1, f0, f1, g)
        self.rect(r, x0, x1, f0, f0 + 0.04, shade(g, 1.25))
        w = x1 - x0
        self.rect(r, x0 + w * 0.7, x0 + w * 0.8, f0 + 0.06, f1, shade(g, 1.12))

    def bays(self):
        return [i * 3.0 for i in range(6)]

    def windows(self, r, mx=0.35, f0=0.1, f1=0.84, rail=True, skip=()):
        for i, x in enumerate(self.bays()):
            if i in skip:
                continue
            self.glass(r, x + mx, x + 3.0 - mx, f0, f1)
            if rail:
                self.rect(r, x + mx, x + 3.0 - mx, f0 + (f1 - f0) * 0.62, f1, shade(self.c["glass"], 1.18))
                self.rect(r, x + mx, x + 3.0 - mx, f0 + (f1 - f0) * 0.62, f0 + (f1 - f0) * 0.62 + 0.025, shade(self.c["glass"], 1.5))

    def noise(self, amp=3.0, seed=0):
        a = np.asarray(self.im, dtype=np.float32)
        n = noise(SKIN_W, SKIN_H, 3, 0.5, seed, cell0=8) - 0.5
        a += (n * 2.0 * amp)[..., None]
        self.im = Image.fromarray(np.clip(np.round(a), 0, 255).astype(np.uint8), "RGB")
        self.d = ImageDraw.Draw(self.im)


def podium_cells(A, frame, glass, transom=None):
    """Rows 7-8: the eight shopfront cells (64 px, one bay x two storeys). Row 8 the ground storey (frames, glass, a
    door); row 7 the sign board at 4.2-5.2 m (above the 4.0 m canopy) and the mezzanine glass above it."""
    d = A.d
    y7a, y7b = row_y(7)
    y8a, y8b = row_y(8)
    sh = (y8b - y8a) / 3.2                             # px per metre of storey
    for f, (word, bg, ink) in enumerate(PODIUM_SIGNS):
        x0, x1 = f * 64, f * 64 + 63
        d.rectangle([x0, y7a, x1, y8b], fill=frame)
        # ground storey: glass shopfront, interior shelves, a door in the middle
        d.rectangle([x0 + 4, y8a + 6, x1 - 4, y8b - 4], fill=glass)
        d.rectangle([x0 + 4, y8a + 6, x1 - 4, y8a + 8], fill=shade(glass, 1.4))
        for k in range(3):
            yy = y8a + 26 + k * 16
            d.rectangle([x0 + 6, yy, x0 + 22, yy + 3], fill=shade(glass, 1.35))
            d.rectangle([x1 - 22, yy, x1 - 6, yy + 3], fill=shade(glass, 1.35))
        d.rectangle([x0 + 25, y8a + 20, x1 - 25, y8b - 4], fill=shade(glass, 0.75))
        d.rectangle([x0 + 31, y8a + 20, x0 + 32, y8b - 4], fill=frame)
        # upper storey: under-canopy fascia, the sign, the mezzanine glass, an optional transom line
        ys0, ys1 = int(round(y7b - 2.2 * sh)), int(round(y7b - 1.0 * sh))
        d.rectangle([x0 + 2, ys0, x1 - 2, ys1], fill=bg)
        fnt = fit_font(word, 56, 17)
        d.text(((x0 + x1) / 2.0, (ys0 + ys1) / 2.0), word, fill=ink, font=fnt, anchor="mm")
        d.rectangle([x0 + 4, y7a + 5, x1 - 4, ys0 - 5], fill=shade(glass, 1.08))
        d.rectangle([x0 + 31, y7a + 5, x0 + 32, ys0 - 5], fill=frame)
        if transom is not None:
            d.rectangle([x0, y7b - 5, x1, y7b - 1], fill=transom)
    A.probes.append(("podium", 2, y8a + 30))


def podium_emission(em, A):
    """Row 7 of the emission grid: each shop cell, the bottom half (ground storey) glowing, the sign at full value."""
    cw = SKIN_E // 8
    d = ImageDraw.Draw(em)
    y0 = 7 * cw
    for f, (word, bg, ink) in enumerate(PODIUM_SIGNS):
        x0 = f * cw
        glow = tuple(int(round(v * 0.42)) for v in WIN_WARM)
        d.rectangle([x0 + 2, y0 + 17, x0 + cw - 3, y0 + cw - 2], fill=glow)
        sign = full_value(bg if max(bg) - min(bg) > 30 else ink)
        d.rectangle([x0 + 1, y0 + 6, x0 + cw - 2, y0 + 11], fill=sign)


def body_emission(em, skin, seed):
    """Rows 1-6 of the grid: about 35 % of the 48 cells lit (60 % warm, 25 % cool, 15 % TV blue) at 30-40 % value."""
    if skin in SKIN_DARK_BODY:
        site_emission(em, skin, seed)
        return
    cw = SKIN_E // 8
    d = ImageDraw.Draw(em)
    rng = random.Random(seed)
    cells = list(range(48))
    rng.shuffle(cells)
    lit = cells[:17]
    cols = [WIN_WARM] * 10 + [WIN_COOL] * 4 + [WIN_TV] * 3
    bx0, by0, bx1, by1 = SKIN_EM_WIN[skin]
    for k, cell in enumerate(lit):
        gx, gy = cell % 8, 1 + cell // 8
        val = 0.4 if k % 5 == 2 else 0.34
        col = tuple(int(round(v * val)) for v in cols[k])
        d.rectangle([gx * cw + int(bx0 * cw), gy * cw + int(by0 * cw), gx * cw + int(round(bx1 * cw)) - 1,
                     gy * cw + int(round(by1 * cw)) - 1], fill=col)


def site_emission(em, skin, seed):
    """A construction site at night (Opus, S5): no rooms, but the work lights of the floors being fitted out: 22 of the
    48 body cells as bare cool-white tubes or warm lamps across the whole bay, at 60-70 % value (22 cells: the
    route view past the site keeps a night mean of 40 or more)."""
    cw = SKIN_E // 8
    d = ImageDraw.Draw(em)
    rng = random.Random(seed)
    cells = list(range(48))
    rng.shuffle(cells)
    for k, cell in enumerate(cells[:22]):
        gx, gy = cell % 8, 1 + cell // 8
        col = WIN_COOL if k % 3 else WIN_WARM
        val = 0.7 if k % 4 == 0 else 0.6
        col = tuple(int(round(v * val)) for v in col)
        # a lit storey seen through the unglazed openings: the lower two thirds of the cell, a bright tube on top
        d.rectangle([gx * cw + 3, gy * cw + 9, gx * cw + cw - 4, gy * cw + cw - 5], fill=col)
        d.rectangle([gx * cw + 3, gy * cw + 7, gx * cw + cw - 4, gy * cw + 8], fill=full_value(WIN_COOL))


def crown_emission(em, skin):
    cw = SKIN_E // 8
    d = ImageDraw.Draw(em)
    if skin == "lumiere":
        # LED (R1.3): the parapet line along the top of the crown row and the corner line at the left of column 0
        d.rectangle([0, 0, SKIN_E - 1, 2], fill=LED_WARM)
        for gy in range(0, 7):
            d.rectangle([0, gy * cw, 1, gy * cw + cw - 1], fill=LED_WARM)
    elif skin == "mall":
        # the pleat edges (TowerKit maps every pleat pyramid onto one cell: base square border + the diagonals)
        line = hexc(SKINS["mall"]["line"])
        for gx in range(8):
            x0, x1 = gx * cw, gx * cw + cw - 1
            d.rectangle([x0, 0, x1, 1], fill=line)
            d.rectangle([x0, cw - 2, x1, cw - 1], fill=line)
            d.rectangle([x0, 0, x0 + 1, cw - 1], fill=line)
            d.rectangle([x1 - 1, 0, x1, cw - 1], fill=line)
            d.line([(x0, 0), (x1, cw - 1)], fill=line, width=2)
            d.line([(x1, 0), (x0, cw - 1)], fill=line, width=2)


def draw_skin_rows(A):
    s, c = A.skin, A.c
    body, glass, band, acc = c["body"], c["glass"], c["band"], c["accent"]
    if s == "beverly":
        # SV1: charcoal, dark glass with glass rails, gold slab bands every 2 floors stepped one floor between the two
        # 3-bay groups, a white band every 4 floors (cycle 1 2 1 3), a lighter top (the white corner strips are TowerKit
        # geometry on the white band of row 0, so they sit on the corners only)
        for r in range(0, 7):
            A.fill_row(r, body)
            A.windows(r)
        A.rect(1, 0, 9, 0.92, 1.0, band)
        A.rect(2, 9, 18, 0.92, 1.0, band)
        A.rect(3, 0, 18, 0.86, 1.0, acc)
        A.rect(3, 9, 18, 0.80, 0.86, band)
        A.rect(4, 0, 18, 0.86, 1.0, acc)
        A.rect(5, 0, 18, 0.95, 1.0, acc)
        A.rect(6, 0, 9, 0.92, 1.0, band)
        A.rect(0, 0, 18, 0.0, 0.32, acc)                  # also the white corner frames (TowerKit WHITE_V0..V1)
        A.probe("body", 2, 3.12, 0.5)
        A.probe("glass", 2, 3.6, 0.3)
        A.probe("band", 1, 4.5, 0.96)
        A.probe("accent", 3, 6.0, 0.93)
        A.probe("crown", 0, 6.0, 0.15)
    elif s == "oasis":
        # SV3.1: brown-grey, cream bands every 3 floors, cream frames that step one bay at each band (TowerKit shifts u
        # by one bay on every second cycle), lighter top storeys (row 0), light grey glass short faces (row 4)
        for r in range(0, 7):
            A.fill_row(r, body)
            A.windows(r, rail=False)
        for r in (1, 2, 3):
            for x in (0.0, 9.0):
                A.rect(r, x - 0.25, x + 0.25, 0.0, 1.0, band)
        A.rect(3, 0, 18, 0.88, 1.0, band)
        A.fill_row(0, shade(body, 1.1))
        A.windows(0, rail=False)
        A.fill_row(4, acc)
        for i in range(12):
            A.rect(4, i * 1.5 + 0.08, i * 1.5 + 1.42, 0.06, 0.94, (150, 160, 168))
        A.probe("body", 1, 3.15, 0.5)
        A.probe("band", 3, 4.5, 0.94)
        A.probe("accent", 4, 1.47, 0.5)
        A.probe("glass", 1, 3.6, 0.4)
    elif s == "solari":
        # SV3.1: taupe-grey, gold bands every 3 floors, white balcony frames
        for r in range(0, 7):
            A.fill_row(r, body)
            for x in A.bays():
                A.rect(r, x + 0.25, x + 2.75, 0.06, 0.9, acc)
            A.windows(r, mx=0.42, f0=0.14, f1=0.84)
        A.rect(3, 0, 18, 0.9, 1.0, band)
        A.probe("body", 1, 3.1, 0.5)
        A.probe("accent", 1, 3.32, 0.5)
        A.probe("band", 3, 4.5, 0.95)
        A.probe("glass", 1, 3.6, 0.3)
    elif s == "glory":
        # SV3.1, R1.3 photo: charcoal, white slab band every floor, gold strips in every second bay recess, glass rails,
        # the crown storey a 2 m gold band
        for r in range(0, 7):
            A.fill_row(r, body)
            A.windows(r, skip=(1, 3, 5))
            for i in (1, 3, 5):
                A.rect(r, i * 3.0 + 0.3, i * 3.0 + 1.0, 0.0, 1.0, acc)
                A.glass(r, i * 3.0 + 1.2, i * 3.0 + 2.7, 0.1, 0.84)
            A.rect(r, 0, 18, 0.9, 1.0, band)
        A.rect(2, 7.4, 8.3, 0.55, 0.8, (70, 72, 78))      # AC units in the recess
        A.fill_row(0, acc)
        A.rect(0, 0, 18, 0.62, 0.72, band)
        A.probe("body", 1, 3.12, 0.5)
        A.probe("band", 1, 1.5, 0.95)
        A.probe("accent", 1, 3.65, 0.5)
        A.probe("crown", 0, 4.5, 0.3)
    elif s == "rainbow":
        # SV2.1: white, dark square windows, grey full-height recess strips at bays 2 and 5, charcoal balcony frames
        for r in range(0, 7):
            A.fill_row(r, body)
            A.windows(r, mx=0.5, f0=0.16, f1=0.8, rail=False, skip=(1, 4))
            for i in (1, 4):
                A.rect(r, i * 3.0 + 0.3, i * 3.0 + 2.7, 0.0, 1.0, band)
                A.glass(r, i * 3.0 + 0.7, i * 3.0 + 2.3, 0.12, 0.8)
                A.rect(r, i * 3.0 + 0.3, i * 3.0 + 2.7, 0.62, 0.68, acc)
        A.rect(2, 4.0, 5.0, 0.7, 0.9, (190, 192, 194))       # AC unit
        A.probe("body", 1, 0.2, 0.5)
        A.probe("glass", 1, 0.7, 0.3)
        A.probe("band", 1, 3.4, 0.4)
        A.probe("accent", 1, 4.5, 0.65)
    elif s == "origami":
        # SV2.2: light grey-white, dark window bands, grey recess strips
        for r in range(0, 7):
            A.fill_row(r, body)
            A.glass(r, 0, 18, 0.22, 0.74)
            for x in A.bays():
                A.rect(r, x + 1.45, x + 1.55, 0.22, 0.74, acc)
            for i in (2, 5):
                A.rect(r, i * 3.0 + 0.9, i * 3.0 + 2.1, 0.0, 1.0, band)
        A.rect(2, 0, 18, 0.74, 0.8, acc)
        A.probe("body", 1, 1.0, 0.9)
        A.probe("glass", 1, 0.6, 0.4)
        A.probe("band", 1, 7.5, 0.1)
    elif s == "masteri":
        # SV3.2: white, an even square window grid of dark glass in white frames; the blue glass top (row 4)
        for r in range(0, 7):
            A.fill_row(r, body)
            for x in A.bays():
                A.rect(r, x + 0.38, x + 2.62, 0.14, 0.82, acc)
                A.glass(r, x + 0.48, x + 2.52, 0.18, 0.78)
        A.fill_row(4, band)
        for i in range(12):
            A.rect(4, i * 1.5 - 0.05, i * 1.5 + 0.05, 0.0, 1.0, shade(band, 1.3))
        A.rect(4, 0, 18, 0.93, 1.0, shade(band, 1.3))
        A.rect(0, 0, 18, 0.0, 0.3, acc)
        A.probe("body", 1, 0.15, 0.5)
        A.probe("glass", 1, 0.8, 0.4)
        A.probe("band", 4, 0.75, 0.5)
    elif s == "lumiere":
        # SV3.3: cream, greige panels every third bay, a green-wall strip, planters in the balcony recesses; row 4 the
        # storeys under the green walls (they start at storey 3)
        for r in range(0, 7):
            A.fill_row(r, body)
            A.windows(r, mx=0.4, rail=False, skip=(2, 5))
            for i in (2, 5):
                A.rect(r, i * 3.0 + 0.2, i * 3.0 + 2.8, 0.0, 1.0, band)
            for i in (0, 1, 3, 4):
                A.rect(r, i * 3.0 + 0.4, i * 3.0 + 2.6, 0.72, 0.84, (96, 128, 72))   # planter boxes
        for r in (1, 2, 3):
            A.rect(r, 0.6, 2.0, 0.0, 1.0, acc)
            rng = random.Random(500 + r)
            y0, y1 = row_y(r)
            for _ in range(40):
                x = A.px(0.6) + rng.choice((0, A.px(1.0))) + rng.randint(0, A.px(0.4) - 3)
                y = y0 + rng.randint(0, y1 - y0 - 3)
                A.d.rectangle([x, y, x + 2, y + 2], fill=shade(acc, 0.8 if rng.random() < 0.5 else 1.15))
        A.rect(0, 0, 18, 0.0, 0.12, shade(body, 1.05))
        A.probe("body", 4, 0.2, 0.5)
        A.probe("band", 1, 7.5, 0.3)
        A.probe("accent", 1, 1.3, 0.5)
    elif s == "opus":
        # SV10: a site: concrete frame, dark openings, green safety mesh on about 40 % of the bays; row 6 the bare
        # concrete swatch of the open frame
        rng = random.Random(77)
        for r in range(0, 7):
            A.fill_row(r, body)
            if r == 6:
                continue
            for i, x in enumerate(A.bays()):
                A.rect(r, x + 0.3, x + 2.7, 0.1, 0.88, glass)
            mesh = [i for i in range(6) if rng.random() < 0.4] or [r % 6]
            for i in mesh:
                x = i * 3.0
                A.rect(r, x + 0.1, x + 2.9, 0.0, 1.0, acc)
                for k in range(1, 6):
                    A.rect(r, x + k * 0.5 - 0.03, x + k * 0.5 + 0.03, 0.0, 1.0, shade(acc, 1.15))
            A.rect(r, 0, 18, 0.9, 1.0, band)
        A.rect(1, 0.1, 0.4, 0.0, 1.0, acc)
        A.probe("body", 6, 4.5, 0.5)
        A.probe("accent", 1, 0.25, 0.5)
        A.probe("band", 2, 4.5, 0.95)
    elif s == "mall":
        # SV4: aqua glass curtain wall with lighter mullions and a floor band; row 2 the plain light blue-grey east part,
        # row 3 the ground band with banners, row 5 the pleat swatch
        for r in (0, 1, 4, 6):
            A.fill_row(r, body)
            for i in range(12):
                A.rect(r, i * 1.5 - 0.06, i * 1.5 + 0.06, 0.0, 1.0, acc)
            A.rect(r, 0, 18, 0.5, 0.53, acc)
            A.rect(r, 0, 18, 0.9, 1.0, band)
        A.rect(0, 0, 18, 0.0, 0.25, band)
        A.fill_row(2, c["podium"])
        for i in range(6):
            A.rect(2, i * 3.0 - 0.03, i * 3.0 + 0.03, 0.0, 1.0, shade(c["podium"], 0.85))
        A.rect(2, 0, 18, 0.48, 0.5, shade(c["podium"], 0.85))
        A.fill_row(3, glass)
        for i in range(12):
            A.rect(3, i * 1.5 - 0.05, i * 1.5 + 0.05, 0.0, 1.0, acc)
        for k, (word, col) in enumerate(MALL_BANNERS):
            x0 = k * 6.0 + 0.6
            A.rect(3, x0, x0 + 4.8, 0.12, 0.62, col)
            y0, y1 = row_y(3)
            fnt = fit_font(word, A.px(4.4), 20)
            A.d.text(((A.px(x0) + A.px(x0 + 4.8)) / 2.0, y0 + 0.37 * (y1 - y0)), word, fill=(255, 255, 255), font=fnt, anchor="mm")
        A.rect(3, 0, 18, 0.9, 1.0, band)
        pl = hexc(SKINS["mall"]["pleat"])
        A.fill_row(5, pl)
        for i in range(6):
            A.rect(5, i * 3.0, i * 3.0 + 0.08, 0.0, 1.0, shade(pl, 0.85))
        A.probe("body", 1, 0.75, 0.25)
        A.probe("accent", 1, 1.5, 0.25)
        A.probe("podium", 2, 1.5, 0.25)
        A.probe("band", 1, 0.75, 0.95)
        A.probe("pleat", 5, 1.5, 0.5)
    elif s == "ginza":
        # SV2.3: cream upper floors with pilasters, rectangular windows over balustrade balconies (row 1) and arched
        # windows (row 2, row 0 under the cornice); row 3 the white swatch (cornice, dormers); rows 7-8 the stone arcade
        for r in (0, 1, 2, 4, 6):
            A.fill_row(r, body)
            for x in A.bays():
                A.rect(r, x - 0.25, x + 0.25, 0.0, 1.0, acc)        # pilasters
        for r in (0, 1, 2, 4, 6):
            for x in A.bays():
                A.glass(r, x + 0.85, x + 2.15, 0.16, 0.78)
        for x in A.bays():
            for r in (0, 2):
                y0, y1 = row_y(r)
                cx = A.px(x + 1.5)
                rr = A.px(0.65)
                ya = y0 + int(0.16 * (y1 - y0))
                for dx in (-SKIN_W, 0, SKIN_W):
                    A.d.pieslice([cx - rr + dx, ya - rr, cx + rr + dx, ya + rr], 180, 360, fill=body)
                    A.d.chord([cx - rr + 6 + dx, ya - rr + 6, cx + rr - 6 + dx, ya + rr - 6], 180, 360, fill=glass)
            A.rect(1, x + 0.6, x + 2.4, 0.7, 0.9, acc)            # balustrade balcony
            for k in range(7):
                A.rect(1, x + 0.7 + k * 0.25, x + 0.78 + k * 0.25, 0.74, 0.88, shade(acc, 0.86))
        A.fill_row(3, acc)
        y7, _ = row_y(7)
        _, y8 = row_y(8)
        ppm = SKIN_W / 20.0
        A.d.rectangle([0, y7, SKIN_W - 1, y8 - 1], fill=band)
        hp = (y8 - y7) / 5.5
        for k in range(4):
            cx = (k * 5.0 + 2.5) * ppm
            hw = 2.0 * ppm
            ytop = y8 - 5.0 * hp
            A.d.rectangle([cx - hw - 6, ytop + hw - 6, cx + hw + 6, y8 - 1], fill=shade(band, 1.12))
            A.d.ellipse([cx - hw - 6, ytop - 6, cx + hw + 6, ytop + 2 * hw + 6], fill=shade(band, 1.12))
            A.d.rectangle([cx - hw, ytop + hw, cx + hw, y8 - 1], fill=glass)
            A.d.ellipse([cx - hw, ytop, cx + hw, ytop + 2 * hw], fill=glass)
            A.d.rectangle([cx - 2, ytop + 4, cx + 1, y8 - 1], fill=shade(band, 1.12))
            word = GINZA_PLATES[k]
            fnt = fit_font(word, int(2.6 * ppm), 14)
            py = ytop + hw + 10
            A.d.rectangle([cx - 1.4 * ppm, py - 9, cx + 1.4 * ppm, py + 9], fill=(40, 36, 30))
            A.d.text((cx, py), word, fill=(230, 196, 110), font=fnt, anchor="mm")
        A.d.rectangle([0, y7, SKIN_W - 1, y7 + 6], fill=shade(band, 0.9))
        A.probes.append(("band", int(5.0 * ppm), y8 - 20))
        A.probe("body", 1, 0.4, 0.4)
        A.probe("accent", 3, 4.5, 0.5)
        A.probe("glass", 1, 1.2, 0.4)
    elif s == "office":
        # R3: white with blue ribbon windows every storey; row 2 adds F-Town 3's planter line
        for r in range(0, 7):
            A.fill_row(r, body)
            A.glass(r, 0, 18, 0.3, 0.72)
            for i in range(12):
                A.rect(r, i * 1.5 - 0.04, i * 1.5 + 0.04, 0.3, 0.72, acc)
        A.rect(2, 0, 18, 0.82, 0.98, band)
        A.probe("body", 1, 0.75, 0.15)
        A.probe("glass", 1, 0.4, 0.5)
        A.probe("band", 2, 0.75, 0.9)


SKIN_PODIUM = {
    # frame, glass, transom (None = no line)
    "beverly": ("podium", (38, 46, 54), "band"), "oasis": ("podium", (52, 60, 66), None),
    "solari": ("podium", (52, 62, 70), None), "glory": ("podium", (54, 64, 74), None),
    "rainbow": ("podium", (70, 86, 100), None), "origami": ("podium", (70, 86, 100), None),
    "masteri": ("podium", (50, 58, 62), None), "lumiere": ("podium", (46, 52, 58), None),
    "opus": ("podium", (46, 50, 54), None), "mall": ("podium", (70, 140, 160), None),
    "office": ("podium", (70, 100, 130), None),
}


def make_skin(skin, idx):
    A = SkinAtlas(skin)
    draw_skin_rows(A)
    if skin in SKIN_PODIUM:
        fk, g, tk = SKIN_PODIUM[skin]
        podium_cells(A, A.c[fk], g, A.c[tk] if tk else None)
    probes = A.probes
    A.noise(2.5, 900 + idx)
    save(A.im, "city_skin_%s.png" % skin)
    em = Image.new("RGB", (SKIN_E, SKIN_E), (0, 0, 0))
    crown_emission(em, skin)
    body_emission(em, skin, 1300 + idx)
    if skin != "ginza":
        podium_emission(em, A)
    else:
        # the arcade: the four arches glow on row 7 (shop interiors), the plates at full value
        d = ImageDraw.Draw(em)
        cw = SKIN_E // 8
        for f in range(8):
            d.rectangle([f * cw + 6, 7 * cw + 8, f * cw + cw - 7, 8 * cw - 2], fill=tuple(int(v * 0.42) for v in WIN_WARM))
            d.rectangle([f * cw + 9, 7 * cw + 12, f * cw + cw - 10, 7 * cw + 15], fill=full_value((230, 196, 110)))
    save(em, "city_skin_%s_e.png" % skin)
    return probes


def skin_probes():
    """The probe points of every skin atlas (drawn again in memory, nothing written): {skin: [(key, x, y)]}."""
    out = {}
    for skin in SKINS:
        A = SkinAtlas(skin)
        draw_skin_rows(A)
        if skin in SKIN_PODIUM:
            fk, g, tk = SKIN_PODIUM[skin]
            podium_cells(A, A.c[fk], g, A.c[tk] if tk else None)
        out[skin] = A.probes
    return out


def make_skins():
    for i, skin in enumerate(SKINS):
        make_skin(skin, i)


if __name__ == "__main__":
    make_tower()
    make_beverly()
    make_mall()
    make_shophouse()
    make_industrial()
    make_water()
    make_road_overlay()
    make_roof()
    make_skins()
    print("DONE")
