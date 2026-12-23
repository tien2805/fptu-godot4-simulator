import os
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import random

# next to this script (it used to name one checkout by its absolute path, which wrote into the wrong tree from a worktree)
OUT_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "assets", "textures")
os.makedirs(OUT_DIR, exist_ok=True)

def get_font(size):
    try:
        # Standard Windows fonts that support Vietnamese accents
        return ImageFont.truetype("arialbd.ttf", size)
    except:
        try:
            return ImageFont.truetype("segoeui.ttf", size)
        except:
            return ImageFont.load_default()

def get_font_regular(size):
    try:
        return ImageFont.truetype("arial.ttf", size)
    except:
        return ImageFont.load_default()

# 1. Realistic Asphalt Texture (1024x1024)
def make_asphalt():
    im = Image.new("RGB", (1024, 1024), (45, 48, 52))
    draw = ImageDraw.Draw(im)
    random.seed(42)
    # Add noise & aggregate stones
    for _ in range(50000):
        x = random.randint(0, 1023)
        y = random.randint(0, 1023)
        c = random.randint(30, 75)
        im.putpixel((x, y), (c, c, c + 2))
    for _ in range(1500):
        x = random.randint(0, 1020)
        y = random.randint(0, 1020)
        s = random.randint(2, 4)
        c = random.randint(60, 100)
        draw.ellipse([x, y, x + s, y + s], fill=(c, c, c))
    im = im.filter(ImageFilter.GaussianBlur(0.6))
    im.save(os.path.join(OUT_DIR, "asphalt_road.png"))
    print("Created asphalt_road.png")

# 2. Sidewalk pavers (512x512 = 4 x 4 m of pavement: 0.5 x 0.25 m stones; the same grid as sidewalk_tiles_n.png). A few
# stones are darker, warmer or replaced, so the repeat does not read as a grid. Seeded: the same picture every time.
def make_sidewalk():
    rng = random.Random(411)
    im = Image.new("RGB", (512, 512), (195, 175, 140)) # Warm yellow-beige paving stones
    draw = ImageDraw.Draw(im)
    tile_w, tile_h = 64, 32
    for y in range(0, 512, tile_h):
        row = (y // tile_h) % 2
        cols = [(195 + n + w, 175 + n, 140 + n - w) for n, w in
                [(rng.randint(-9, 8) - (9 if rng.random() < 0.08 else 0), rng.randint(-2, 3)) for _ in range(8)]]
        for i in range(-1, 9):
            x = i * tile_w + (tile_w // 2 if row else 0)
            draw.rectangle([x, y, x + tile_w - 1, y + tile_h - 1], fill=(148, 133, 108))
            draw.rectangle([x + 1, y + 1, x + tile_w - 2, y + tile_h - 2], fill=cols[i % 8])   # the same stone on both edges
    # worn patches and grit (kept off the edges, so the picture still tiles)
    worn = Image.new("L", (512, 512), 0)
    wd = ImageDraw.Draw(worn)
    for _ in range(7):
        cx, cy, r = rng.randint(110, 400), rng.randint(110, 400), rng.randint(24, 60)
        wd.ellipse([cx - r, cy - r * 0.7, cx + r, cy + r * 0.7], fill=rng.randint(26, 52))
    im = Image.composite(Image.new("RGB", im.size, (120, 108, 90)), im, worn.filter(ImageFilter.GaussianBlur(16)))
    px = im.load()
    for _ in range(9000):
        x, y, d = rng.randint(0, 511), rng.randint(0, 511), rng.randint(-14, 10)
        px[x, y] = tuple(max(0, min(255, c + d)) for c in px[x, y])
    im.save(os.path.join(OUT_DIR, "sidewalk_tiles.png"))
    print("Created sidewalk_tiles.png")

# 3. Curb Stone (Red/White traffic pattern)
def make_curb():
    im = Image.new("RGB", (512, 128), (220, 220, 220))
    draw = ImageDraw.Draw(im)
    seg_w = 64
    for i, x in enumerate(range(0, 512, seg_w)):
        color = (205, 30, 30) if i % 2 == 0 else (240, 240, 240)
        draw.rectangle([x, 0, x + seg_w, 128], fill=color)
        draw.line([x, 0, x, 128], fill=(80, 80, 80), width=2)
    im.save(os.path.join(OUT_DIR, "curb_stone.png"))
    print("Created curb_stone.png")

# 4. "Cà Phê Thức Tới Sáng" facade (an invented cafe of StreetNames.DRINKS; it was a real chain's sign in shop_milano.png)
def make_cafe():
    im = Image.new("RGB", (512, 256), (30, 30, 30))
    draw = ImageDraw.Draw(im)
    # Signboard
    draw.rectangle([0, 0, 512, 110], fill=(20, 20, 20), outline=(60, 60, 60), width=4)
    font_bold = get_font(36)
    font_sub = get_font(18)
    font_small = get_font_regular(14)
    draw.text((256, 40), "CÀ PHÊ THỨC TỚI SÁNG", fill=(255, 255, 255), font=font_bold, anchor="mm")
    draw.text((256, 78), "CÀ PHÊ NGUYÊN CHẤT - PHA PHIN ĐẬM ĐÀ", fill=(220, 180, 100), font=font_sub, anchor="mm")
    draw.text((256, 98), "ĐC: ĐƯỜNG NGUYỄN XIỂN, P. LONG THẠNH MỸ", fill=(180, 180, 180), font=font_small, anchor="mm")
    # Lower shop: Green folding iron gate
    draw.rectangle([0, 110, 512, 256], fill=(35, 75, 55))
    for x in range(0, 512, 24):
        draw.line([x, 110, x, 256], fill=(20, 45, 32), width=3)
    im.save(os.path.join(OUT_DIR, "shop_cafe.png"))
    print("Created shop_cafe.png")

# 5. Sửa Xe Máy Í Chương Facade
def make_suaxe():
    im = Image.new("RGB", (512, 256), (40, 40, 45))
    draw = ImageDraw.Draw(im)
    # Yellow sign with red bold letters (classic VN motorbike repair shop)
    draw.rectangle([0, 0, 512, 110], fill=(245, 195, 35), outline=(180, 130, 10), width=4)
    font_bold = get_font(36)
    font_sub = get_font(20)
    font_small = get_font_regular(15)
    draw.text((256, 36), "SỬA XE Í CHƯƠNG", fill=(210, 20, 20), font=font_bold, anchor="mm")
    draw.text((256, 70), "CHUYÊN VÁ VỎ XE GA - THAY NHỚT CÁC LOẠI", fill=(10, 20, 110), font=font_sub, anchor="mm")
    draw.text((256, 95), "CỨU HỘ XE MÁY ĐƯỜNG NGUYỄN XIỂN - ĐT: 0908.xxx.xxx", fill=(30, 30, 30), font=font_small, anchor="mm")
    # Lower shop: corrugated roller shutter
    draw.rectangle([0, 110, 512, 256], fill=(130, 135, 140))
    for y in range(110, 256, 12):
        draw.line([0, y, 512, y], fill=(85, 90, 95), width=2)
    im.save(os.path.join(OUT_DIR, "shop_suaxe.png"))
    print("Created shop_suaxe.png")

# 6. Bún Bò Huế Facade
def make_bunbo():
    im = Image.new("RGB", (512, 256), (50, 45, 40))
    draw = ImageDraw.Draw(im)
    # Red sign with yellow text
    draw.rectangle([0, 0, 512, 110], fill=(195, 25, 25), outline=(130, 10, 10), width=4)
    font_bold = get_font(38)
    font_sub = get_font(20)
    font_small = get_font_regular(15)
    draw.text((256, 36), "BÚN BÒ HUẾ CÔ NHƯ", fill=(255, 235, 40), font=font_bold, anchor="mm")
    draw.text((256, 70), "BÁNH CANH CUA - PHỞ BÒ - BÁNH MÌ SÁNG", fill=(255, 255, 255), font=font_sub, anchor="mm")
    draw.text((256, 95), "ĐẶC BIỆT CÓ BÁN NƯỚC MÍA SIÊU SẠCH 10K", fill=(255, 220, 150), font=font_small, anchor="mm")
    # Lower shop: metal folding door + tiled bottom
    draw.rectangle([0, 110, 512, 256], fill=(65, 95, 120))
    for x in range(0, 512, 20):
        draw.line([x, 110, x, 256], fill=(40, 60, 80), width=2)
    im.save(os.path.join(OUT_DIR, "shop_bunbo.png"))
    print("Created shop_bunbo.png")

# 7. Tạp Hóa Bà Bảy Facade
def make_taphoa():
    im = Image.new("RGB", (512, 256), (40, 40, 40))
    draw = ImageDraw.Draw(im)
    # Blue sign
    draw.rectangle([0, 0, 512, 110], fill=(25, 90, 180), outline=(15, 50, 110), width=4)
    font_bold = get_font(36)
    font_sub = get_font(19)
    font_small = get_font_regular(15)
    draw.text((256, 36), "TẠP HÓA CÔ BẢY", fill=(255, 255, 255), font=font_bold, anchor="mm")
    draw.text((256, 70), "BIA NƯỚC NGỌT - THUỐC LÁ - THẺ CÀO ĐIỆN THOẠI", fill=(255, 230, 50), font=font_sub, anchor="mm")
    draw.text((256, 95), "BĂNG VỆ SINH - GẠO - TRỨNG - NƯỚC MẮM", fill=(220, 240, 255), font=font_small, anchor="mm")
    # Lower shop
    draw.rectangle([0, 110, 512, 256], fill=(120, 125, 130))
    for y in range(110, 256, 14):
        draw.line([0, y, 512, y], fill=(75, 80, 85), width=2)
    im.save(os.path.join(OUT_DIR, "shop_taphoa.png"))
    print("Created shop_taphoa.png")

# 8. "Bách Hoá XANH LÈ" grocery facade (parody name, spec 18.2; unused by the game, kept as a spare shop front).
# Neon lime with dark green letters, not the real chain's green and yellow.
def make_xanh_le():
    im = Image.new("RGB", (512, 256), (30, 30, 30))
    draw = ImageDraw.Draw(im)
    draw.rectangle([0, 0, 512, 110], fill=(170, 230, 40), outline=(110, 160, 20), width=4)
    font_bold = get_font(40)
    font_sub = get_font(19)
    draw.text((256, 40), "BÁCH HOÁ XANH LÈ", fill=(20, 70, 30), font=font_bold, anchor="mm")
    draw.text((256, 82), "RAU XANH LÈ - CÁ TƯƠI RÓI - GIÁ HƠI CHÓI", fill=(255, 255, 255), font=font_sub, anchor="mm",
              stroke_width=2, stroke_fill=(60, 110, 20))
    draw.rectangle([0, 110, 512, 256], fill=(220, 225, 230))
    # Glass store entrance
    draw.rectangle([60, 125, 452, 256], fill=(140, 190, 220), outline=(60, 60, 60), width=4)
    im.save(os.path.join(OUT_DIR, "shop_xanh_le.png"))
    print("Created shop_xanh_le.png")

# 9. Retractable Awning (Mái hiên di động kẻ sọc)
def make_awnings():
    # Red-white striped
    im_red = Image.new("RGB", (256, 128), (255, 255, 255))
    draw_red = ImageDraw.Draw(im_red)
    stripe_w = 32
    for x in range(0, 256, stripe_w * 2):
        draw_red.rectangle([x, 0, x + stripe_w, 128], fill=(205, 30, 30))
    im_red.save(os.path.join(OUT_DIR, "awning_red.png"))

    # Blue-white striped
    im_blue = Image.new("RGB", (256, 128), (255, 255, 255))
    draw_blue = ImageDraw.Draw(im_blue)
    for x in range(0, 256, stripe_w * 2):
        draw_blue.rectangle([x, 0, x + stripe_w, 128], fill=(25, 95, 205))
    im_blue.save(os.path.join(OUT_DIR, "awning_blue.png"))
    print("Created awning textures")

# 10. Roundabout Traffic Sign (Biển báo Vòng xoay D1/D2)
def make_roundabout_sign():
    im = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    draw = ImageDraw.Draw(im)
    # Circle sign (R403)
    draw.ellipse([30, 30, 482, 482], fill=(20, 85, 215), outline=(255, 255, 255), width=14)
    font_title = get_font(42)
    font_bold = get_font(34)
    font_sub = get_font(26)
    
    # White 3 arrows circle representation
    draw.arc([130, 130, 382, 382], start=0, end=360, fill=(255, 255, 255), width=24)
    # Text directional info
    draw.rectangle([40, 200, 472, 320], fill=(15, 60, 160, 240), outline=(255, 255, 255), width=4)
    draw.text((256, 235), "VÒNG XOAY D1 - D2", fill=(255, 235, 30), font=font_title, anchor="mm")
    draw.text((256, 285), "RẼ PHẢI ➔ ĐƯỜNG D1 (ĐH FPT)", fill=(255, 255, 255), font=font_bold, anchor="mm")
    im.save(os.path.join(OUT_DIR, "roundabout_sign.png"))
    print("Created roundabout_sign.png")

# 11. FPT University Main Gate Signboard
def make_fptu_sign():
    im = Image.new("RGB", (1024, 256), (255, 255, 255))
    draw = ImageDraw.Draw(im)
    # Orange border and background
    draw.rectangle([0, 0, 1024, 256], fill=(243, 112, 33)) # FPT Orange #F37021
    draw.rectangle([12, 12, 1012, 244], outline=(255, 255, 255), width=6)
    font_fpt = get_font(60)
    font_sub = get_font(32)
    font_small = get_font_regular(22)
    draw.text((512, 70), "TRƯỜNG ĐẠI HỌC FPT", fill=(255, 255, 255), font=font_fpt, anchor="mm")
    draw.text((512, 140), "PHÂN HIỆU TP. HỒ CHÍ MINH", fill=(255, 240, 210), font=font_sub, anchor="mm")
    draw.text((512, 195), "LÔ E2A-7, ĐƯỜNG D1, KHU CÔNG NGHỆ CAO, TP. THỦ ĐỨC", fill=(255, 255, 255), font=font_small, anchor="mm")
    im.save(os.path.join(OUT_DIR, "fptu_gate_sign.png"))
    print("Created fptu_gate_sign.png")

# 12. "Cóc Mart 24h" campus convenience-store sign (parody name, spec 18.2): hot pink board, teal trim, a toad face on
# the left. 1024 x 192 (about 5:1, the shape of the campus quad 7 x 1.4 m and the Màn 5 quad 6 x 1 m). No real chain's
# stripes or colours.
def make_coc_mart():
    W, H = 1024, 192
    pink, pink_dk, teal, teal_dk = (255, 84, 160), (205, 40, 120), (0, 178, 170), (0, 105, 105)
    im = Image.new("RGB", (W, H), pink)
    draw = ImageDraw.Draw(im)
    # soft diagonal sheen across the board
    for x0 in range(-200, W, 120):
        draw.polygon([(x0, H), (x0 + 40, H), (x0 + 140, 0), (x0 + 100, 0)], fill=(255, 104, 174))
    draw.rectangle([0, 0, W, 16], fill=teal)
    draw.rectangle([0, H - 16, W, H], fill=teal)
    draw.rectangle([0, 16, W, 22], fill=(255, 255, 255))
    draw.rectangle([0, H - 22, W, H - 16], fill=(255, 255, 255))
    # the toad: a round teal head, two bulging eyes on top, a wide grin, pink cheeks
    cx, cy, r = 112, 112, 56
    draw.ellipse([cx - r, cy - r + 8, cx + r, cy + r], fill=(60, 205, 165), outline=teal_dk, width=5)
    for ex in (cx - 28, cx + 28):
        draw.ellipse([ex - 22, cy - 66, ex + 22, cy - 22], fill=(60, 205, 165), outline=teal_dk, width=5)
        draw.ellipse([ex - 14, cy - 58, ex + 14, cy - 30], fill=(255, 255, 255))
        draw.ellipse([ex - 7, cy - 50, ex + 7, cy - 36], fill=(25, 30, 35))
        draw.ellipse([ex - 3, cy - 48, ex + 1, cy - 44], fill=(255, 255, 255))
    draw.arc([cx - 36, cy - 10, cx + 36, cy + 32], start=15, end=165, fill=teal_dk, width=6)
    draw.ellipse([cx - 48, cy + 2, cx - 30, cy + 16], fill=(255, 150, 190))
    draw.ellipse([cx + 30, cy + 2, cx + 48, cy + 16], fill=(255, 150, 190))
    # the name and the line under it
    font_big = get_font(84)
    font_sub = get_font(28)
    draw.text((600, 82), "CÓC MART 24H", fill=(255, 255, 255), font=font_big, anchor="mm", stroke_width=6, stroke_fill=teal_dk)
    draw.text((600, 146), "CỬA HÀNG TIỆN LỢI FPTU CAMPUS - MỞ CẢ ĐÊM", fill=(255, 255, 255), font=font_sub, anchor="mm",
              stroke_width=3, stroke_fill=pink_dk)
    im.save(os.path.join(OUT_DIR, "coc_mart_sign.png"))
    print("Created coc_mart_sign.png")

# 13. Bridge Barrier (Lan can Cầu Trau Trảu)
def make_bridge_barrier():
    im = Image.new("RGB", (512, 128), (170, 175, 180)) # Galvanized steel
    draw = ImageDraw.Draw(im)
    # Horizontal beams
    draw.rectangle([0, 15, 512, 45], fill=(210, 215, 220), outline=(100, 105, 110), width=2)
    draw.rectangle([0, 75, 512, 105], fill=(210, 215, 220), outline=(100, 105, 110), width=2)
    # Vertical posts
    for x in range(0, 512, 64):
        draw.rectangle([x - 6, 0, x + 6, 128], fill=(90, 95, 100))
    # Hazard stripes on edge posts
    for x in [0, 256, 480]:
        for i in range(0, 32, 8):
            draw.line([x + i, 15, x + i + 8, 45], fill=(245, 195, 35), width=3)
    im.save(os.path.join(OUT_DIR, "bridge_barrier.png"))
    print("Created bridge_barrier.png")

# 14. Vành Đai 3 Construction Pillar texture
def make_ringroad3_pillar():
    im = Image.new("RGB", (256, 512), (160, 165, 170))
    draw = ImageDraw.Draw(im)
    # Concrete formwork seams
    for y in range(0, 512, 64):
        draw.line([0, y, 256, y], fill=(110, 115, 120), width=2)
    # Caution text
    font_cau = get_font(20)
    font_sub = get_font(14)
    draw.rectangle([10, 210, 246, 300], fill=(245, 200, 30), outline=(0, 0, 0), width=3)
    draw.text((128, 235), "CÔNG TRÌNH VÀNH ĐAI 3", fill=(0, 0, 0), font=font_cau, anchor="mm")
    draw.text((128, 265), "CHÚ Ý CẨU THÁP HOẠT ĐỘNG", fill=(200, 20, 20), font=font_sub, anchor="mm")
    im.save(os.path.join(OUT_DIR, "ringroad3_pillar.png"))
    print("Created ringroad3_pillar.png")

# 15. Power Lines & Electric Pole
def make_wire_pole():
    im = Image.new("RGB", (128, 512), (180, 185, 190))
    draw = ImageDraw.Draw(im)
    # Pole seams
    for y in range(0, 512, 48):
        draw.line([0, y, 128, y], fill=(130, 135, 140), width=2)
    # Yellow danger plate with lightning
    draw.rectangle([18, 180, 110, 270], fill=(245, 215, 30), outline=(20, 20, 20), width=3)
    font_d = get_font(18)
    draw.text((64, 210), "CẤM LẠI GẦN", fill=(210, 20, 20), font=font_d, anchor="mm")
    draw.text((64, 240), "ĐIỆN CAO THẾ", fill=(0, 0, 0), font=font_d, anchor="mm")
    im.save(os.path.join(OUT_DIR, "wire_pole.png"))
    print("Created wire_pole.png")

# 16. HUTECH University High Tech Park Signboard
def make_hutech_sign():
    im = Image.new("RGB", (1024, 256), (0, 85, 165)) # HUTECH Royal Blue #0055A5
    draw = ImageDraw.Draw(im)
    draw.rectangle([12, 12, 1012, 244], outline=(255, 209, 0), width=6) # Golden Yellow #FFD100
    font_h = get_font(48)
    font_s = get_font(32)
    font_sm = get_font_regular(20)
    draw.text((512, 65), "TRƯỜNG ĐẠI HỌC CÔNG NGHỆ TP.HCM (HUTECH)", fill=(255, 209, 0), font=font_h, anchor="mm")
    draw.text((512, 135), "VIỆN CÔNG NGHỆ CAO HUTECH", fill=(255, 255, 255), font=font_s, anchor="mm")
    draw.text((512, 195), "LÔ E2B-4, ĐƯỜNG D1, KHU CÔNG NGHỆ CAO, TP. THỦ ĐỨC", fill=(255, 240, 200), font=font_sm, anchor="mm")
    im.save(os.path.join(OUT_DIR, "hutech_sign.png"))
    print("Created hutech_sign.png")

# 17. Vinhomes Grand Park Modern Apartment Facade (1024x1024)
def make_vinhomes_facade():
    im = Image.new("RGB", (1024, 1024), (242, 245, 248)) # Modern white-cream exterior
    draw = ImageDraw.Draw(im)

    # 1. Ground floor podium (Shophouse chân đế & sảnh lễ tân)
    draw.rectangle([0, 860, 1024, 1024], fill=(45, 52, 60))
    # Glass storefronts
    store_w = 230
    for i in range(4):
        x = 20 + i * 250
        draw.rectangle([x, 880, x + store_w, 1010], fill=(120, 175, 205), outline=(20, 25, 30), width=4)
        # Store signs
        # parody shop names (spec 18.2 / scripts/roam/StreetNames.gd), never the real chains
        sign_colors = [(120, 70, 35), (200, 40, 110), (0, 140, 150), (20, 60, 160)]
        sign_names = ["LOWLANDS", "THUAMART+", "GS52", "PHỞ TÁI LĂN TĂN"]
        draw.rectangle([x + 10, 890, x + store_w - 10, 925], fill=sign_colors[i])
        font_s = get_font(18)
        draw.text((x + store_w // 2, 907), sign_names[i], fill=(255, 255, 255), font=font_s, anchor="mm")

    # 2. Upper residential floors (8 floors represented with balconies & windows)
    floor_h = 95
    for f in range(8):
        y_top = 80 + f * floor_h
        y_bot = y_top + floor_h - 10
        # Horizontal concrete floor slab
        draw.rectangle([0, y_bot, 1024, y_bot + 10], fill=(215, 220, 225))

        # Windows and balconies across 6 apartment bays per floor
        bay_w = 150
        for b in range(6):
            bx = 30 + b * 165
            # Window glass (alternating day-sky blue and warm morning interior)
            is_warm = (f + b) % 3 == 0
            glass_col = (255, 235, 170) if is_warm else (90, 150, 195)
            draw.rectangle([bx, y_top + 10, bx + bay_w, y_bot - 4], fill=glass_col, outline=(30, 35, 40), width=2)

            # Modern glass balcony railing
            draw.rectangle([bx - 4, y_bot - 38, bx + bay_w + 4, y_bot], fill=(70, 130, 160), outline=(230, 235, 240), width=3)
            # Balcony handrail
            draw.line([bx - 6, y_bot - 38, bx + bay_w + 6, y_bot - 38], fill=(255, 255, 255), width=3)

    # 3. Top floor architectural crown (Pergola louvers)
    draw.rectangle([0, 0, 1024, 80], fill=(55, 62, 70))
    for x in range(20, 1000, 40):
        draw.rectangle([x, 15, x + 24, 75], fill=(210, 215, 220))

    im.save(os.path.join(OUT_DIR, "vinhomes_facade.png"))
    print("Created vinhomes_facade.png")

# 18. Vinhomes Grand Park Grand Entrance Archway
def make_vinhomes_gate():
    im = Image.new("RGB", (1024, 256), (30, 36, 44))
    draw = ImageDraw.Draw(im)
    draw.rectangle([12, 12, 1012, 244], outline=(220, 185, 110), width=6) # Golden trim
    font_bold = get_font(52)
    font_sub = get_font(26)
    font_sm = get_font_regular(20)
    draw.text((512, 70), "VINHOMES GRAND PARK", fill=(245, 210, 120), font=font_bold, anchor="mm")
    draw.text((512, 140), "ĐẠI ĐÔ THỊ ĐẲNG CẤP QUỐC TẾ - TP. THỦ ĐỨC", fill=(255, 255, 255), font=font_sub, anchor="mm")
    draw.text((512, 195), "CỬA NGÕ NGUYỄN XIỂN - CHÚC QUÝ KHÁCH THƯỢNG LỘ BÌNH AN", fill=(210, 215, 220), font=font_sm, anchor="mm")
    im.save(os.path.join(OUT_DIR, "vinhomes_gate.png"))
    print("Created vinhomes_gate.png")

# 19. FPT University Iconic Alpha Building Undulating Facade (1024x1024)
def make_fptu_alpha_facade():
    im = Image.new("RGB", (1024, 1024), (250, 250, 252)) # Pure architectural white
    draw = ImageDraw.Draw(im)

    # Characteristic checkerboard pattern of FPTU Alpha building with green planters
    cell_w, cell_h = 128, 128
    for r in range(8):
        for c in range(8):
            x = c * cell_w
            y = r * cell_h
            if (r + c) % 2 == 0:
                # White projecting concrete block
                draw.rectangle([x, y, x + cell_w, y + cell_h], fill=(245, 248, 252), outline=(210, 215, 220), width=2)
                # Recessed window
                draw.rectangle([x + 24, y + 24, x + cell_w - 24, y + cell_h - 24], fill=(75, 135, 185), outline=(30, 35, 40), width=2)
            else:
                # Recessed green balcony box
                draw.rectangle([x, y, x + cell_w, y + cell_h], fill=(30, 35, 42))
                # Window
                draw.rectangle([x + 10, y + 10, x + cell_w - 10, y + cell_h - 10], fill=(55, 105, 150))
                # Lush green vegetation spilling over balcony
                draw.rectangle([x + 12, y + cell_h - 45, x + cell_w - 12, y + cell_h - 4], fill=(40, 145, 65))
                for _ in range(12):
                    lx = random.randint(x + 14, x + cell_w - 20)
                    ly = random.randint(y + cell_h - 45, y + cell_h - 2)
                    draw.ellipse([lx, ly, lx + 10, ly + 8], fill=(65, 185, 90))

    # Prominent FPT Orange brand band across middle
    draw.rectangle([0, 500, 1024, 524], fill=(243, 112, 33)) # #F37021
    im.save(os.path.join(OUT_DIR, "fptu_alpha_facade.png"))
    print("Created fptu_alpha_facade.png")

# 20. HUTECH University High-Tech Campus Building Facade
def make_hutech_building():
    im = Image.new("RGB", (1024, 1024), (235, 238, 242))
    draw = ImageDraw.Draw(im)

    # Blue glass curtain wall with Golden yellow louvers
    for f in range(9):
        y = 50 + f * 105
        # Blue glass band
        draw.rectangle([0, y, 1024, y + 75], fill=(25, 90, 170), outline=(15, 55, 110), width=3)
        # Vertical golden-yellow louvers
        for x in range(30, 1000, 60):
            draw.rectangle([x, y - 6, x + 16, y + 81], fill=(255, 210, 0), outline=(180, 140, 0), width=1)
        # White horizontal floor slab
        draw.rectangle([0, y + 75, 1024, y + 105], fill=(245, 248, 252), outline=(190, 195, 200), width=2)

    # HUTECH large header brand
    draw.rectangle([0, 0, 1024, 60], fill=(0, 85, 165))
    font_h = get_font(32)
    draw.text((512, 30), "VIỆN CÔNG NGHỆ CAO HUTECH", fill=(255, 210, 0), font=font_h, anchor="mm")

    im.save(os.path.join(OUT_DIR, "hutech_building.png"))
    print("Created hutech_building.png")

# 21. Courtyard plaque "Kiến trúc xanh" (replaces a photo plaque that showed a real architect): a drawn front of the
# campus in the game's own style (white floors, green planter bands, orange sun shades, stepped roofline), invented text.
# 512 x 512, shown on a 2.2 x 2.2 m quad.
def make_green_arch_plaque():
    W, H = 512, 512
    paper, ink, green, green_dk, orange = (246, 244, 236), (40, 60, 55), (70, 175, 95), (35, 120, 65), (240, 112, 40)
    im = Image.new("RGB", (W, H), paper)
    draw = ImageDraw.Draw(im)
    draw.rectangle([0, 0, W - 1, H - 1], outline=green_dk, width=14)
    draw.rectangle([22, 22, W - 23, H - 23], outline=(200, 196, 180), width=3)
    font_big = get_font(54)
    font_sub = get_font(26)
    font_small = get_font_regular(20)
    draw.text((W // 2, 74), "KIẾN TRÚC XANH", fill=green_dk, font=font_big, anchor="mm")
    draw.text((W // 2, 118), "CAMPUS FPTU", fill=orange, font=font_sub, anchor="mm")
    # sky panel with the drawn building
    sx0, sy0, sx1, sy1 = 48, 146, W - 48, 400
    draw.rectangle([sx0, sy0, sx1, sy1], fill=(205, 232, 245))
    draw.ellipse([sx1 - 82, sy0 + 14, sx1 - 32, sy0 + 64], fill=(255, 214, 90))
    # stepped blocks: each floor a white band, a green planter strip on top, windows and orange shades
    floors = [(sx0 + 20, sx1 - 20), (sx0 + 34, sx1 - 34), (sx0 + 52, sx1 - 52), (sx0 + 74, sx1 - 74), (sx0 + 100, sx1 - 100)]
    fh = 42
    base = sy1 - 18
    for i, (x0, x1) in enumerate(floors):
        y1 = base - i * fh
        y0 = y1 - fh + 8
        draw.rectangle([x0, y0, x1, y1], fill=(250, 250, 248), outline=(150, 150, 150), width=1)
        draw.rectangle([x0 - 4, y0 - 8, x1 + 4, y0], fill=green)
        for bx in range(x0 + 6, x1 - 6, 26):
            draw.ellipse([bx, y0 - 16, bx + 18, y0 - 2], fill=green_dk if (bx // 26) % 2 else green)
        wx = x0 + 12
        k = 0
        while wx + 22 < x1 - 8:
            draw.rectangle([wx, y0 + 10, wx + 22, y1 - 8], fill=(80, 120, 160))
            if (k + i) % 3 == 0:
                draw.rectangle([wx - 2, y0 + 6, wx + 24, y1 - 4], fill=orange)
            wx += 34
            k += 1
    draw.rectangle([sx0, sy1 - 18, sx1, sy1], fill=(120, 190, 90))
    draw.rectangle([sx0, sy0, sx1, sy1], outline=ink, width=3)
    draw.text((W // 2, 430), "MỖI TẦNG MỘT LUỐNG CÂY", fill=ink, font=font_small, anchor="mm")
    draw.text((W // 2, 462), "TRƯỜNG ĐẠI HỌC FPT - TP. HỒ CHÍ MINH", fill=(110, 110, 100), font=font_small, anchor="mm")
    im.save(os.path.join(OUT_DIR, "fptu_green_arch_plaque.png"))
    print("Created fptu_green_arch_plaque.png")

# 22. Courtyard board "Hoạt động sinh viên" (replaces a photo of real students): a drawn club poster, six tiles with
# invented clubs and simple shape icons, no people. 768 x 512, shown on a 3.4 x 2.2 m quad.
def make_student_life_poster():
    W, H = 768, 512
    orange, orange_dk, cream, ink = (243, 112, 33), (190, 80, 20), (255, 246, 232), (45, 40, 40)
    im = Image.new("RGB", (W, H), cream)
    draw = ImageDraw.Draw(im)
    draw.rectangle([0, 0, W, 96], fill=orange)
    draw.rectangle([0, 96, W, 104], fill=orange_dk)
    font_big = get_font(50)
    font_small = get_font_regular(20)
    draw.text((W // 2, 50), "HOẠT ĐỘNG SINH VIÊN FPTU", fill=(255, 255, 255), font=font_big, anchor="mm")
    tiles = [
        ("CLB GUITAR CHIỀU", (52, 152, 219)), ("CLB CODE THÂU ĐÊM", (46, 64, 87)), ("CLB VOVINAM", (39, 174, 96)),
        ("TÌNH NGUYỆN HÈ XANH", (22, 160, 133)), ("NGÀY HỘI CÓC VÀNG", (241, 196, 15)), ("CLB CỜ TƯỚNG", (192, 57, 43)),
    ]
    tw, th, gx, gy, x0, y0 = 224, 168, 24, 20, 24, 124
    for i, (name, col) in enumerate(tiles):
        c, r = i % 3, i // 3
        tx, ty = x0 + c * (tw + gx), y0 + r * (th + gy)
        draw.rounded_rectangle([tx, ty, tx + tw, ty + th], radius=14, fill=col)
        cx, cy = tx + tw // 2, ty + 62
        light = (255, 255, 255)
        if i == 0:   # guitar: two circles and a neck
            draw.ellipse([cx - 30, cy - 4, cx + 6, cy + 32], fill=light)
            draw.ellipse([cx - 20, cy - 22, cx + 4, cy + 2], fill=light)
            draw.line([cx - 4, cy - 12, cx + 40, cy - 52], fill=light, width=7)
            draw.ellipse([cx - 16, cy + 6, cx - 6, cy + 16], fill=col)
        elif i == 1:  # code brackets and a moon
            draw.text((cx - 18, cy), "</>", fill=light, font=get_font(46), anchor="mm")
            draw.ellipse([cx + 22, cy - 40, cx + 52, cy - 10], fill=(255, 230, 120))
            draw.ellipse([cx + 32, cy - 44, cx + 60, cy - 16], fill=col)
        elif i == 2:  # a belt knot
            draw.rectangle([cx - 50, cy - 6, cx + 50, cy + 6], fill=light)
            draw.polygon([(cx - 8, cy), (cx - 30, cy + 40), (cx - 16, cy + 42), (cx, cy + 8)], fill=light)
            draw.polygon([(cx + 8, cy), (cx + 30, cy + 40), (cx + 16, cy + 42), (cx, cy + 8)], fill=light)
            draw.ellipse([cx - 12, cy - 12, cx + 12, cy + 12], fill=light)
        elif i == 3:  # a leaf
            draw.ellipse([cx - 40, cy - 24, cx + 40, cy + 24], fill=light)
            draw.line([cx - 44, cy + 20, cx + 36, cy - 16], fill=col, width=5)
        elif i == 4:  # a toad face
            draw.ellipse([cx - 40, cy - 18, cx + 40, cy + 34], fill=(60, 205, 165), outline=(0, 105, 105), width=4)
            for ex in (cx - 18, cx + 18):
                draw.ellipse([ex - 13, cy - 34, ex + 13, cy - 8], fill=(60, 205, 165), outline=(0, 105, 105), width=4)
                draw.ellipse([ex - 5, cy - 26, ex + 5, cy - 16], fill=(25, 30, 35))
            draw.arc([cx - 22, cy, cx + 22, cy + 24], start=15, end=165, fill=(0, 105, 105), width=4)
        else:         # a chess piece disc with a character-like cross
            draw.ellipse([cx - 36, cy - 36, cx + 36, cy + 36], fill=(250, 235, 200), outline=light, width=4)
            draw.ellipse([cx - 28, cy - 28, cx + 28, cy + 28], outline=col, width=3)
            draw.line([cx - 14, cy, cx + 14, cy], fill=col, width=5)
            draw.line([cx, cy - 16, cx, cy + 16], fill=col, width=5)
        fs = 26
        while fs > 14 and draw.textlength(name, font=get_font(fs)) > tw - 20:
            fs -= 1
        draw.text((cx, ty + th - 30), name, fill=light, font=get_font(fs), anchor="mm",
                  stroke_width=2, stroke_fill=tuple(max(0, v - 70) for v in col))
    draw.text((W // 2, H - 14), "ĐĂNG KÝ TẠI PHÒNG CÔNG TÁC SINH VIÊN - TẦNG TRỆT", fill=ink, font=font_small, anchor="mm")
    im.save(os.path.join(OUT_DIR, "fptu_student_life_poster.png"))
    print("Created fptu_student_life_poster.png")

# 23. Atrium hall board (replaces a photo of a lecture hall with identifiable people): a drawn, empty hall in the game's
# style, wood slat walls, a big screen with an invented event and a drawn stepped building, a podium, rows of empty seats.
# 1024 x 512, shown on the courtyard board (9 x 3.2 m), the Lab 402 board (4 x 2.6 m) and the lobby photo wall.
def make_atrium_hall_board():
    W, H = 1024, 512
    wall, wall_dk, slat, wood = (196, 172, 130), (150, 128, 92), (170, 146, 106), (96, 62, 40)
    im = Image.new("RGB", (W, H), wall)
    draw = ImageDraw.Draw(im)
    # upper wall panels and the dark wood band
    for x in range(0, W, 128):
        draw.line([x, 0, x, 250], fill=wall_dk, width=3)
    draw.rectangle([0, 250, W, 300], fill=wood)
    # lower wall: vertical slats behind the stage
    draw.rectangle([0, 300, W, 372], fill=slat)
    for x in range(0, W, 12):
        draw.line([x, 300, x, 372], fill=wall_dk, width=4)
    # the screen: dark frame, sky, a drawn stepped building, the event title
    sx0, sy0, sx1, sy1 = 250, 40, 760, 290
    draw.rectangle([sx0 - 10, sy0 - 10, sx1 + 10, sy1 + 10], fill=(30, 32, 38))
    for y in range(sy0, sy1):
        t = (y - sy0) / (sy1 - sy0)
        draw.line([sx0, y, sx1, y], fill=(int(70 + 90 * t), int(150 + 60 * t), int(225 + 20 * t)))
    cx, base = 505, 262
    for i, hw in enumerate([150, 130, 110, 88, 64]):
        y1 = base - i * 26
        draw.rectangle([cx - hw, y1 - 22, cx + hw, y1], fill=(248, 248, 246), outline=(160, 160, 160))
        draw.rectangle([cx - hw - 3, y1 - 26, cx + hw + 3, y1 - 22], fill=(70, 175, 95))
        for wx in range(cx - hw + 8, cx + hw - 10, 20):
            draw.rectangle([wx, y1 - 17, wx + 10, y1 - 6], fill=(243, 112, 33) if (wx // 20 + i) % 3 == 0 else (80, 120, 160))
    draw.rectangle([sx0, base, sx1, sy1], fill=(70, 80, 95))
    font_big = get_font(29)
    font_sub = get_font(20)
    draw.text((505, 68), "TUẦN LỄ CHÀO TÂN SINH VIÊN", fill=(255, 255, 255), font=font_big, anchor="mm",
              stroke_width=3, stroke_fill=(30, 60, 110))
    draw.text((505, 104), "HỘI TRƯỜNG ATRIUM - 08:00 THỨ HAI", fill=(255, 240, 200), font=font_sub, anchor="mm",
              stroke_width=2, stroke_fill=(30, 60, 110))
    # the stage and an empty podium with a small orange plate
    draw.rectangle([0, 372, W, 400], fill=(210, 160, 100))
    draw.rectangle([0, 400, W, 410], fill=(120, 80, 50))
    draw.rectangle([800, 300, 880, 372], fill=(225, 222, 215), outline=(150, 150, 150), width=2)
    draw.rectangle([792, 292, 888, 304], fill=(200, 196, 188))
    draw.rectangle([818, 318, 862, 334], fill=(243, 112, 33))
    # rows of empty seats (blue backs) going down the slope
    for r in range(4):
        y0 = 418 + r * 24
        off = (r % 2) * 18
        for x in range(-20 + off, W, 38):
            draw.rounded_rectangle([x, y0, x + 30, y0 + 20], radius=5, fill=(30, 70, 150), outline=(15, 35, 80))
    im.save(os.path.join(OUT_DIR, "fptu_atrium_hall_board.png"))
    print("Created fptu_atrium_hall_board.png")

# 24. Campus map board by the main gate (replaces an aerial photo with people in it): a drawn plan of the campus, the
# ring of wings around the courtyard, the lobby, the canteen side, the parking and the lotus pond, a "you are here" dot.
# 1024 x 576, shown on the 5.6 x 3.2 m board.
def make_campus_map_board():
    W, H = 1024, 576
    orange, ink, paper = (243, 112, 33), (40, 45, 50), (250, 247, 238)
    im = Image.new("RGB", (W, H), paper)
    draw = ImageDraw.Draw(im)
    draw.rectangle([0, 0, W, 70], fill=orange)
    font_big = get_font(38)
    font_lab = get_font(20)
    font_small = get_font_regular(18)
    draw.text((W // 2, 36), "SƠ ĐỒ KHUÔN VIÊN FPTU", fill=(255, 255, 255), font=font_big, anchor="mm")
    # the lot: grass, the D1 road at the bottom
    draw.rectangle([40, 90, W - 40, 480], fill=(170, 215, 140), outline=ink, width=3)
    draw.rectangle([0, 492, W, 540], fill=(90, 95, 100))
    for x in range(10, W, 60):
        draw.rectangle([x, 514, x + 30, 518], fill=(240, 240, 240))
    draw.rectangle([W // 2 - 70, 503, W // 2 + 70, 529], fill=(90, 95, 100))
    draw.text((W // 2, 516), "ĐƯỜNG D1", fill=(255, 255, 255), font=font_lab, anchor="mm")
    # the ring of wings (white blocks) around the courtyard (red brick)
    bx0, by0, bx1, by1 = 230, 130, 800, 430
    draw.rectangle([bx0, by0, bx1, by1], fill=(245, 245, 242), outline=ink, width=3)
    cx0, cy0, cx1, cy1 = bx0 + 70, by0 + 60, bx1 - 70, by1 - 60
    draw.rectangle([cx0, cy0, cx1, cy1], fill=(214, 120, 90), outline=ink, width=2)
    for x in range(cx0 + 40, cx1, 70):
        draw.ellipse([x - 14, cy0 + 20, x + 14, cy0 + 48], fill=(60, 150, 80))
        draw.ellipse([x - 14, cy1 - 48, x + 14, cy1 - 20], fill=(60, 150, 80))
    draw.text(((cx0 + cx1) // 2, (cy0 + cy1) // 2), "SÂN TRONG", fill=(255, 255, 255), font=font_lab, anchor="mm")
    # the lobby gap in the front wing, the back gap to the canteen and parking
    lx = (bx0 + bx1) // 2 - 30
    draw.rectangle([lx - 26, cy1, lx + 26, by1], fill=(240, 200, 120), outline=ink, width=2)
    draw.text((lx, by1 + 18), "SẢNH TRỐNG ĐỒNG", fill=ink, font=font_lab, anchor="mm")
    gx = (bx0 + bx1) // 2 + 120
    draw.rectangle([gx - 22, by0, gx + 22, cy0], fill=(240, 200, 120), outline=ink, width=2)
    draw.text((gx, by0 - 18), "CĂN TIN - CÓC MART 24H", fill=ink, font=font_lab, anchor="mm")
    draw.text((bx0 + 35, (by0 + by1) // 2), "KHU A", fill=ink, font=font_lab, anchor="mm")
    draw.text((bx1 - 35, (by0 + by1) // 2), "KHU B", fill=ink, font=font_lab, anchor="mm")
    # parking (west) and the lotus pond (east)
    draw.rectangle([W - 210, 120, W - 60, 300], fill=(150, 150, 155), outline=ink, width=2)
    for y in range(135, 295, 22):
        draw.line([W - 200, y, W - 130, y], fill=(250, 250, 250), width=2)
    draw.text((W - 135, 320), "BÃI XE", fill=ink, font=font_lab, anchor="mm")
    draw.ellipse([60, 150, 200, 280], fill=(80, 170, 200), outline=ink, width=2)
    for px, py in [(100, 190), (140, 230), (160, 180)]:
        draw.ellipse([px - 10, py - 7, px + 10, py + 7], fill=(60, 150, 80))
        draw.ellipse([px - 3, py - 3, px + 3, py + 3], fill=(255, 150, 190))
    draw.text((130, 300), "HỒ SEN", fill=ink, font=font_lab, anchor="mm")
    # gates on D1 and the "you are here" dot
    for gx2, name in [(110, "CỔNG CHÍNH"), (W - 110, "CỔNG BÃI XE")]:
        draw.rectangle([gx2 - 30, 474, gx2 + 30, 492], fill=orange, outline=ink, width=2)
        draw.text((gx2, 458), name, fill=ink, font=font_lab, anchor="mm")
    draw.ellipse([214, 462, 238, 486], fill=(220, 30, 40), outline=(255, 255, 255), width=3)
    draw.text((248, 474), "BẠN ĐANG Ở ĐÂY", fill=(200, 20, 30), font=font_lab, anchor="lm")
    draw.text((W // 2, 558), "LÔ E2A-7, ĐƯỜNG D1, KHU CÔNG NGHỆ CAO, TP. THỦ ĐỨC", fill=ink, font=font_small, anchor="mm")
    im.save(os.path.join(OUT_DIR, "fptu_campus_map_board.png"))
    print("Created fptu_campus_map_board.png")

if __name__ == "__main__":
    make_asphalt()
    make_sidewalk()
    make_curb()
    make_cafe()
    make_suaxe()
    make_bunbo()
    make_taphoa()
    make_xanh_le()
    make_awnings()
    make_roundabout_sign()
    make_fptu_sign()
    make_coc_mart()
    make_bridge_barrier()
    make_ringroad3_pillar()
    make_wire_pole()
    make_hutech_sign()
    make_vinhomes_facade()
    make_vinhomes_gate()
    make_fptu_alpha_facade()
    make_hutech_building()
    make_green_arch_plaque()
    make_student_life_poster()
    make_atrium_hall_board()
    make_campus_map_board()
    print("ALL REALISTIC TEXTURES GENERATED SUCCESSFULLY!")
