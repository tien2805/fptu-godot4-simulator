# -*- coding: utf-8 -*-
"""Street layer atlas (wave "phố thật", stream street; plan docs/superpowers/plans/2026-11-19-rs-street.md, spec 14.6).

Everything is drawn by code with Pillow: no photo, no download, no AI image. Every shop word is a plain Vietnamese sign
word or an invented name from scripts/roam/StreetNames.gd (spec 18.3); real place names only. No emoji, no symbols.

street_signs.png    2048 x 1024, the one texture of the street layer's atlas material (scripts/roam/StreetLayer.gd reads
                    the same cell table, keep the two in step):
  LIGHTBOX  32 cells  64 x 256 px   x = i * 64,               y 0 .. 256      vertical lightbox faces, words read upward
  BOARD     32 cells 256 x  64 px   x = (i % 8) * 256,        y 256 + (i // 8) * 64     flat shop signboards
  BANNER     8 cells 512 x  64 px   x = (i % 2) * 512,        y 512 + (i // 2) * 64     red cloth banners, yellow words
  STALL     16 cells 256 x  64 px   x = 1024 + (i % 4) * 256, y 512 + (i // 4) * 64     stall and cart signs
  CORR       4 tiles 192 x 256 px   x = i * 192,              y 768 .. 1024   corrugated sheet: blue-green #5F8F9A,
                                                                              green #3F7A4A, rust #8C7A6B, blue #3D6FB8
                                                                              (1.5 m x 2 m)
  STRIPE     2 tiles 256 x 128 px   x 768, y 768 / 896        awning cloth: green and white, blue and white stripes
  BILLBOARD  1 cell  512 x 128 px   x 1024, y 768             "Lọ Academy: Học thật, đậu thật" (the story's own brand)
  NOTICE     1 cell  256 x 128 px   x 1024, y 896             "CẤM ĐỔ RÁC" board
  STENCIL    1 cell  256 x 128 px   x 1280, y 896             "KHOAN CẮT BÊ TÔNG 0123 456 789" stencil on grey
  PHARMACY   1 cell  512 x 128 px   x 1536, y 768             blue corrugated box face, big white "NHÀ THUỐC"
  SWATCH    16 cells  32 x 128 px   x 1536 + i * 32, y 896    flat colours for box sides (see SWATCHES)
street_signs_e.png  1024 x 512 (half size): the night emission map. Lightboxes and stall signs full value, boards and
                    the billboard and the pharmacy letters about 70 %, everything else black. StreetLayer's atlas
                    material is a ViceStyle soft emitter at the sign energy (1.6 > the night glow threshold 1.4).
Writes a .import stub with importer="keep" beside each new file (the game loads images through FileAccess).
Run: python generate_street_textures.py
"""
import os
import random

from PIL import Image, ImageDraw, ImageFont

OUT_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "assets", "textures")
W, H = 2048, 1024

RED = (215, 38, 46)        # #D7262E
YELLOW = (255, 212, 0)     # #FFD400
WHITE = (250, 250, 246)
BLACK = (24, 24, 26)
GREEN = (30, 143, 78)      # #1E8F4E
BLUE = (31, 95, 168)       # #1F5FA8
GOLD = (226, 182, 70)
PINK = (236, 72, 152)
ORANGE = (242, 140, 40)

# (word, background, letters): the order IS the cell index (StreetLayer.LIGHTBOX_WORDS)
LIGHTBOX = [
    ("CƠM TẤM", RED, YELLOW), ("PHỞ BÒ", WHITE, RED), ("TRÀ SỮA", PINK, WHITE), ("CÀ PHÊ", BLACK, GOLD),
    ("NHÀ THUỐC", GREEN, WHITE), ("SỬA XE", YELLOW, BLACK), ("RỬA XE", BLUE, WHITE), ("NỘI THẤT", WHITE, RED),
    ("RÈM CỬA", YELLOW, RED), ("ĐIỆN NƯỚC", BLUE, YELLOW), ("LẨU DÊ", RED, YELLOW), ("CẮT TÓC", WHITE, BLUE),
    ("GẠO", YELLOW, RED), ("TẠP HÓA", GREEN, YELLOW), ("BÁNH MÌ", YELLOW, RED), ("HỦ TIẾU", RED, WHITE),
    ("BÚN BÒ", WHITE, RED), ("PHOTOCOPY", BLUE, WHITE), ("GIẶT ỦI", WHITE, BLUE), ("SIM THẺ", RED, WHITE),
    ("NHÀ NGHỈ", WHITE, RED), ("INOX", BLUE, WHITE), ("NƯỚC MÍA", GREEN, WHITE), ("CHÈ", YELLOW, BLACK),
    ("ỐC", RED, YELLOW), ("SỬA KHÓA", YELLOW, BLACK), ("MINIMART", BLUE, YELLOW), ("ĐIỆN THOẠI", ORANGE, WHITE),
    ("CẦM ĐỒ", RED, YELLOW), ("MẸ VÀ BÉ", PINK, WHITE), ("KARAOKE", BLACK, PINK), ("SƠN NƯỚC", WHITE, GREEN),
]
# (big line, small line, background, letters): StreetLayer.BOARD_* indices
BOARD = [
    ("NỘI THẤT", "Giường tủ bàn ghế - giá tốt", WHITE, RED),          # 0
    ("RÈM CỬA", "May đo lắp đặt tận nơi", YELLOW, RED),               # 1
    ("SỬA XE", "Vá vỏ - thay nhớt - rửa xe", RED, YELLOW),            # 2
    ("RỬA XE", "Rửa xe máy - ô tô", BLUE, WHITE),                     # 3
    ("ĐIỆN NƯỚC", "Sửa chữa lắp đặt 0123 456 789", YELLOW, BLACK),    # 4
    ("CƠM BÌNH DÂN", "Cơm phần - cơm hộp", RED, YELLOW),              # 5
    ("LẨU DÊ", "Dê tươi mỗi ngày", RED, YELLOW),                      # 6
    ("CẮT TÓC", "Nam nữ - gội đầu", WHITE, RED),                      # 7
    ("NHÀ THUỐC", "Tư vấn miễn phí", GREEN, WHITE),                   # 8
    ("GẠO", "Gạo các loại - giao tận nhà", YELLOW, RED),              # 9
    ("TẠP HÓA", "Bia nước ngọt - đồ dùng", WHITE, RED),               # 10
    ("Nội Thất Ế Ẩm", "NỘI THẤT", WHITE, RED),                        # 11
    ("Tiệm Sửa Xe Tư Lốp", "SỬA XE", RED, YELLOW),                    # 12
    ("Rửa Xe Bọt Tuyết Mùa Hè", "RỬA XE", BLUE, WHITE),               # 13
    ("Điện Nước Rò Rỉ", "ĐIỆN NƯỚC", YELLOW, BLACK),                  # 14
    ("Lẩu Dê Ông Nội", "LẨU DÊ", RED, YELLOW),                        # 15
    ("Cắt Tóc Chú Ba Kéo", "CẮT TÓC", WHITE, RED),                    # 16
    ("Nhà Thuốc Uống Là Khỏi", "NHÀ THUỐC", GREEN, WHITE),            # 17
    ("Gạo Ngon Hết Sẩy", "GẠO", YELLOW, RED),                         # 18
    ("Tạp Hóa Cô Ba", "không bán chịu", WHITE, RED),                  # 19
    ("Trà Sữa Đường Đời", "TRÀ SỮA", PINK, WHITE),                    # 20
    ("Cà Phê Võng Ngủ Quên", "CÀ PHÊ", BLACK, GOLD),                  # 21
    ("Phở Tái Lăn Tăn", "PHỞ BÒ", WHITE, RED),                        # 22
    ("Bánh Mì Ổ Bự", "BÁNH MÌ", YELLOW, RED),                         # 23
    ("ĐIỆN THOẠI", "Sim thẻ - phụ kiện", ORANGE, WHITE),              # 24
    ("CẦM ĐỒ", "Xe máy - điện thoại - laptop", RED, YELLOW),          # 25
    ("MẸ VÀ BÉ", "Sữa - tã - đồ sơ sinh", PINK, WHITE),               # 26
    ("Photocopy Kịp Deadline", "PHOTO - IN ẤN", BLUE, WHITE),         # 27
    ("Bún Bò Bà Tám Lắm Lời", "BÚN BÒ", RED, WHITE),                  # 28
    ("Hủ Tiếu Gõ Không Gõ", "HỦ TIẾU", YELLOW, RED),                  # 29
    ("Cóc Mart 24h", "MỞ CỬA 24 GIỜ", GREEN, YELLOW),                 # 30
    ("VẬT LIỆU XÂY DỰNG", "Cát đá - xi măng - sắt thép", BLUE, WHITE),  # 31
]
BANNER = ["KHU PHỐ VĂN HÓA", "CHÀO MỪNG TÂN SINH VIÊN", "CẤM ĐỔ RÁC", "TUYẾN PHỐ VĂN MINH", "GIỮ GÌN VỆ SINH CHUNG",
          "AN TOÀN GIAO THÔNG", "CHỢ ĐÊM", "NHIỆT LIỆT CHÀO MỪNG"]
STALL = [
    ("BÁNH TRÁNG TRỘN", RED, YELLOW), ("BÁNH MÌ CHẢO", YELLOW, RED), ("KEM QUE", WHITE, BLUE),
    ("BÁNH BỘT LỌC", GREEN, WHITE), ("BÁNH XÈO", YELLOW, RED), ("Bánh Tráng Trộn Cô Hai Lúa", RED, YELLOW),
    ("Cá Viên Chiên Cổng Trường", ORANGE, WHITE), ("Ốc Đêm Không Ngủ", BLUE, YELLOW), ("Chè Bà Ba Mươi", PINK, WHITE),
    ("Bánh Mì Ổ Bự", YELLOW, RED), ("Nước Mía Chắc Sạch", GREEN, YELLOW), ("Sinh Tố Bơ Phờ", GREEN, WHITE),
    ("Trà Sữa Đường Đời", PINK, WHITE), ("Trà Đá Cô Sáu Hóng", WHITE, RED), ("Cà Phê Thức Tới Sáng", BLACK, GOLD),
    ("VÉ SỐ", RED, YELLOW),
]
CORR = [(95, 143, 154), (63, 122, 74), (140, 122, 107), (61, 111, 184)]   # #5F8F9A, #3F7A4A, #8C7A6B, #3D6FB8
# flat colours for box sides and edges (StreetLayer.SW_*)
SWATCHES = [WHITE, (170, 170, 166), (80, 82, 86), BLACK, RED, YELLOW, BLUE, (120, 92, 64),
            PINK, ORANGE, GREEN, (236, 226, 196), (150, 84, 50), (95, 143, 154), (191, 215, 230), (170, 222, 196)]


def font(size, bold=True):
    names = ["arialbd.ttf", "segoeuib.ttf"] if bold else ["arial.ttf", "segoeui.ttf"]
    for name in names:
        try:
            return ImageFont.truetype(name, size)
        except Exception:
            pass
    # PIL's default font has no Vietnamese diacritics: never draw the atlas with it
    raise SystemExit("generate_street_textures: none of %s found (Windows fonts with Vietnamese glyphs needed)" % names)


def fit_font(draw, text, max_w, max_h, size, bold=True):
    while size > 8:
        f = font(size, bold)
        x0, y0, x1, y1 = draw.textbbox((0, 0), text, font=f)
        if x1 - x0 <= max_w and y1 - y0 <= max_h:
            return f
        size -= 1
    return font(8, bold)


def text_center(draw, box, text, fill, size, bold=True):
    x0, y0, x1, y1 = box
    f = fit_font(draw, text, x1 - x0, y1 - y0, size, bold)
    bx0, by0, bx1, by1 = draw.textbbox((0, 0), text, font=f)
    tx = x0 + ((x1 - x0) - (bx1 - bx0)) / 2 - bx0
    ty = y0 + ((y1 - y0) - (by1 - by0)) / 2 - by0
    draw.text((tx, ty), text, font=f, fill=fill)


def lit(c, k):
    return tuple(int(v * k) for v in c)


def lightbox(im, em, i, word, bg, fg):
    x0 = i * 64
    cell = Image.new("RGB", (256, 64), bg)            # drawn lying down, turned to read upward
    d = ImageDraw.Draw(cell)
    d.rectangle([0, 0, 255, 63], outline=lit(bg, 0.7), width=3)
    d.rectangle([5, 5, 250, 58], outline=fg, width=2)
    text_center(d, (14, 8, 242, 56), word, fg, 44)
    rot = cell.rotate(90, expand=True)                 # 64 x 256, text reading bottom to top
    im.paste(rot, (x0, 0))
    em.paste(rot.resize((32, 128)), (x0 // 2, 0))


def board(im, em, i, big, small, bg, fg):
    x0, y0 = (i % 8) * 256, 256 + (i // 8) * 64
    d = ImageDraw.Draw(im)
    d.rectangle([x0, y0, x0 + 255, y0 + 63], fill=bg)
    d.rectangle([x0 + 2, y0 + 2, x0 + 253, y0 + 61], outline=lit(bg, 0.75), width=2)
    text_center(d, (x0 + 8, y0 + 4, x0 + 248, y0 + 44), big, fg, 40)
    d.line([x0 + 30, y0 + 46, x0 + 226, y0 + 46], fill=fg, width=1)
    text_center(d, (x0 + 16, y0 + 48, x0 + 240, y0 + 61), small, fg, 13, bold=False)
    cell = im.crop((x0, y0, x0 + 256, y0 + 64))
    em.paste(Image.blend(Image.new("RGB", cell.size, (0, 0, 0)), cell, 0.7).resize((128, 32)), (x0 // 2, y0 // 2))


def banner(im, i, text):
    x0, y0 = (i % 2) * 512, 512 + (i // 2) * 64
    d = ImageDraw.Draw(im)
    d.rectangle([x0, y0, x0 + 511, y0 + 63], fill=RED)
    for k in range(0, 512, 16):                         # cloth folds
        d.line([x0 + k, y0, x0 + k, y0 + 63], fill=(200, 32, 40), width=2)
    d.rectangle([x0, y0, x0 + 511, y0 + 3], fill=(170, 26, 32))
    d.rectangle([x0, y0 + 60, x0 + 511, y0 + 63], fill=(170, 26, 32))
    text_center(d, (x0 + 16, y0 + 8, x0 + 496, y0 + 56), text, YELLOW, 42)


def stall(im, em, i, text, bg, fg):
    x0, y0 = 1024 + (i % 4) * 256, 512 + (i // 4) * 64
    d = ImageDraw.Draw(im)
    d.rectangle([x0, y0, x0 + 255, y0 + 63], fill=bg)
    d.rectangle([x0 + 3, y0 + 3, x0 + 252, y0 + 60], outline=fg, width=2)
    text_center(d, (x0 + 10, y0 + 8, x0 + 246, y0 + 56), text, fg, 40)
    cell = im.crop((x0, y0, x0 + 256, y0 + 64))
    em.paste(cell.resize((128, 32)), (x0 // 2, y0 // 2))


def corrugated(im, i, col):
    x0, y0 = i * 192, 768
    rng = random.Random(40 + i)
    d = ImageDraw.Draw(im)
    for x in range(192):
        k = 0.82 + 0.18 * abs(((x % 16) - 8) / 8.0)    # ridges every 16 px (12.5 cm)
        d.line([x0 + x, y0, x0 + x, y0 + 255], fill=lit(col, k))
    for _ in range(26):                                 # rust streaks and dirt
        x = rng.randrange(192)
        y = rng.randrange(200)
        d.line([x0 + x, y0 + y, x0 + x, y0 + y + rng.randrange(20, 56)], fill=lit(col, 0.68), width=rng.choice([1, 2]))
    d.line([x0, y0 + 127, x0 + 191, y0 + 127], fill=lit(col, 0.6), width=2)   # sheet overlap


def stripes(im, y0, a, b):
    d = ImageDraw.Draw(im)
    for k in range(8):
        d.rectangle([768 + k * 32, y0, 768 + k * 32 + 31, y0 + 115], fill=a if k % 2 == 0 else b)
    for k in range(8):                                   # scalloped hem
        d.pieslice([768 + k * 32, y0 + 100, 768 + k * 32 + 31, y0 + 127], 0, 180, fill=a if k % 2 == 0 else b)


def billboard(im, em):
    x0, y0 = 1024, 768
    d = ImageDraw.Draw(im)
    d.rectangle([x0, y0, x0 + 511, y0 + 127], fill=(246, 238, 214))
    d.rectangle([x0, y0, x0 + 511, y0 + 30], fill=(36, 70, 140))
    text_center(d, (x0 + 10, y0 + 2, x0 + 500, y0 + 28), "TUYỂN SINH - CAM KẾT ĐẦU RA", WHITE, 24)
    text_center(d, (x0 + 20, y0 + 34, x0 + 492, y0 + 86), "Lọ Academy", (36, 70, 140), 56)
    text_center(d, (x0 + 20, y0 + 88, x0 + 492, y0 + 122), "Học thật, đậu thật", RED, 30)
    cell = im.crop((x0, y0, x0 + 512, y0 + 128))
    em.paste(Image.blend(Image.new("RGB", cell.size, (0, 0, 0)), cell, 0.55).resize((256, 64)), (x0 // 2, y0 // 2))


def notice(im):
    x0, y0 = 1024, 896
    d = ImageDraw.Draw(im)
    d.rectangle([x0, y0, x0 + 255, y0 + 127], fill=WHITE)
    d.rectangle([x0 + 4, y0 + 4, x0 + 251, y0 + 123], outline=RED, width=6)
    text_center(d, (x0 + 14, y0 + 14, x0 + 242, y0 + 76), "CẤM ĐỔ RÁC", RED, 44)
    text_center(d, (x0 + 14, y0 + 80, x0 + 242, y0 + 114), "Phạt 500.000 đồng", BLACK, 22, bold=False)


def stencil(im):
    x0, y0 = 1280, 896
    rng = random.Random(7)
    d = ImageDraw.Draw(im)
    d.rectangle([x0, y0, x0 + 255, y0 + 127], fill=(176, 174, 168))
    for _ in range(300):
        x, y = rng.randrange(256), rng.randrange(128)
        d.point((x0 + x, y0 + y), fill=(150, 148, 142))
    text_center(d, (x0 + 10, y0 + 12, x0 + 246, y0 + 60), "KHOAN CẮT BÊ TÔNG", (30, 30, 34), 34)
    text_center(d, (x0 + 10, y0 + 66, x0 + 246, y0 + 116), "0123 456 789", (30, 30, 34), 40)


def pharmacy(im, em):
    x0, y0 = 1536, 768
    d = ImageDraw.Draw(im)
    for x in range(512):
        k = 0.84 + 0.16 * abs(((x % 16) - 8) / 8.0)
        d.line([x0 + x, y0, x0 + x, y0 + 127], fill=lit((30, 92, 190), k))
    text_center(d, (x0 + 24, y0 + 10, x0 + 488, y0 + 118), "NHÀ THUỐC", WHITE, 96)
    e = Image.new("RGB", (256, 64), (0, 0, 0))
    de = ImageDraw.Draw(e)
    text_center(de, (12, 5, 244, 59), "NHÀ THUỐC", (230, 230, 230), 48)
    em.paste(e, (x0 // 2, y0 // 2))


def swatches(im):
    d = ImageDraw.Draw(im)
    for i, c in enumerate(SWATCHES):
        d.rectangle([1536 + i * 32, 896, 1536 + i * 32 + 31, 1023], fill=c)


def save(im, name):
    path = os.path.join(OUT_DIR, name)
    im.save(path, optimize=True)
    imp = path + ".import"
    if not os.path.exists(imp):
        with open(imp, "w", encoding="utf-8", newline="\n") as f:
            f.write('[remap]\n\nimporter="keep"\n')
    print("  wrote", name)


def main():
    im = Image.new("RGB", (W, H), (128, 128, 128))
    em = Image.new("RGB", (W // 2, H // 2), (0, 0, 0))
    for i, (w, bg, fg) in enumerate(LIGHTBOX):
        lightbox(im, em, i, w, bg, fg)
    for i, (big, small, bg, fg) in enumerate(BOARD):
        board(im, em, i, big, small, bg, fg)
    for i, t in enumerate(BANNER):
        banner(im, i, t)
    for i, (t, bg, fg) in enumerate(STALL):
        stall(im, em, i, t, bg, fg)
    for i, c in enumerate(CORR):
        corrugated(im, i, c)
    stripes(im, 768, (46, 140, 80), WHITE)
    stripes(im, 896, (40, 96, 176), WHITE)
    billboard(im, em)
    notice(im)
    stencil(im)
    pharmacy(im, em)
    swatches(im)
    save(im, "street_signs.png")
    save(em, "street_signs_e.png")


if __name__ == "__main__":
    main()
