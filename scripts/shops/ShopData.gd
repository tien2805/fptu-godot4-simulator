# File: res://scripts/shops/ShopData.gd
# Every shop item and place as data (Wave 9 stream shops, spec 2026-11-17-waves-8-9-master-design.md sections 12.0 to
# 12.3 and 3.3). One place to tune prices: the dishes of 12.1, the garage of 12.2, the bus fare of 12.3.
#   DISHES  id -> {name, price, heal (-1 = full), buff ("" = none, else a BUFFS id), carry, desc}
#   BUFFS   id -> {name, secs, desc}; the numbers live in Perks.TABLE (rows "buff.<id>"), held by Buffs while they last
#   GARAGE  [{id, name, price, kind ("tier", "underglow", "horn", "paint"), ...}] in the panel's order
#   PLACES  [{id, name, kind ("food", "garage", "clothes", "booth", "toys"), at (a map Vector2 or a named anchor), sells, style}]
#   Wave 11 (stream shops2): the clothes are Outfits.LIST / HATS, the toys PrankTools.TOOLS, the room's things DecorShop.ITEMS.
# Shop names come from StreetNames (spec 18.3) and from nowhere else: name_ok() is checked by tests/test_shops.gd.
# Buff values: no tuned number moves more than 10 % (spec 12.1 "capped at 10 % on tuned numbers", and the Perks cap of
# 15 % with every source stacked), so the food buffs are +10 % (or -10 % damage taken, +10 max health) everywhere, and
# the texts say so. The spec's free-roam figures (50 %, 30 %, 20 %) would be clamped by Perks.mul and the texts would lie.
# Static data only, no node, no autoload identifiers (class_name scripts compile before the autoloads in tests).
class_name ShopData
extends RefCounted

const BUS_FARE: int = 10
const STALL_PRICE_KEY: String = "stall_price"
const GARAGE_PRICE_KEY: String = "garage_price"
const GARAGE_SLOGAN: String = "vá lốp lấy liền, độ pô lấy tiếng"
const CLOTHES_SLOGAN: String = "hàng thùng chọn lọc"
const BOOTH_SLOGAN: String = "phòng thử đồ"

## The thirteen dishes (spec 12.1). heal -1 = full health. carry: can be bought "mang đi" (three bag slots). Every dish
## has a buff (the coordinator's call on review S10: a fight starts at full health, so heal alone is useless): the five
## cheap heal dishes give a small short one, "Giải khát" or "Lót dạ" (+5 %, one or two minutes).
const DISHES: Dictionary = {
	"tra_da": {"name": "Trà đá", "price": 5, "heal": 15, "buff": "giai_khat", "carry": false,
		"desc": "Ly trà đá vỉa hè. Cô Sáu kể thêm một chuyện: chỉ chỗ một tấm thẻ chưa nhặt được."},
	"ca_vien": {"name": "Cá viên chiên", "price": 15, "heal": 25, "buff": "lot_da", "carry": false,
		"desc": "Một xiên cá viên chiên, tương ớt tùy thích. Chó trong khu cũng mê món này."},
	"banh_bao": {"name": "Bánh bao", "price": 15, "heal": 30, "buff": "lot_da", "carry": true,
		"desc": "Bánh bao trứng cút, nóng hổi. Bỏ túi mang đi được."},
	"che": {"name": "Chè", "price": 20, "heal": 40, "buff": "giai_khat", "carry": false,
		"desc": "Chè ba màu, đá bào thật nhiều."},
	"nuoc_mia": {"name": "Nước mía", "price": 20, "heal": 20, "buff": "mat_nguoi", "carry": false,
		"desc": "Nước mía tắc, ép tại chỗ."},
	"ca_phe": {"name": "Cà phê sữa đá", "price": 25, "heal": 10, "buff": "tinh_tao", "carry": false,
		"desc": "Cà phê sữa đá đậm, thức tới sáng vẫn được."},
	"mi_tron": {"name": "Mì trộn", "price": 25, "heal": 50, "buff": "lot_da", "carry": false,
		"desc": "Mì trộn Inđômì, thêm trứng ốp la."},
	"banh_mi": {"name": "Bánh mì", "price": 30, "heal": 60, "buff": "no_bung", "carry": true,
		"desc": "Ổ bánh mì đầy đủ topping, to bằng cánh tay. Bỏ túi mang đi được."},
	"chich_dau": {"name": "Chích Dâu", "price": 30, "heal": 0, "buff": "chich_dien", "carry": false,
		"desc": "Lon nước tăng lực vị dâu, uống xong tỉnh cả người."},
	"quai_thu": {"name": "Quái Thú", "price": 35, "heal": 0, "buff": "hang_mau", "carry": true,
		"desc": "Lon Quái Thú xanh lè. Bỏ túi mang đi được."},
	"tra_sua": {"name": "Trà sữa", "price": 40, "heal": 30, "buff": "tang_dong", "carry": false,
		"desc": "Trà sữa full topping, size to nhất."},
	"com_tam": {"name": "Cơm tấm", "price": 45, "heal": -1, "buff": "suon_bi_cha", "carry": false,
		"desc": "Dĩa cơm tấm sườn bì chả, miếng sườn to hơn cái dĩa."},
	"bun_bo": {"name": "Bún bò", "price": 50, "heal": -1, "buff": "chac_bung", "carry": false,
		"desc": "Tô bún bò giò heo, bà Tám vừa múc vừa kể chuyện cả xóm."},
}
## The order of the "Thực đơn" list (spec 12.1, cheapest first).
const DISH_ORDER: Array[String] = ["tra_da", "ca_vien", "banh_bao", "che", "nuoc_mia", "ca_phe", "mi_tron", "banh_mi",
	"chich_dau", "quai_thu", "tra_sua", "com_tam", "bun_bo"]

## The timed buffs. Their numbers are the Perks.TABLE rows "buff.<id>" (Buffs holds them while they last).
const BUFFS: Dictionary = {
	"mat_nguoi": {"name": "Mát người", "secs": 180.0, "desc": "thể lực hồi nhanh hơn 10 %"},
	"tinh_tao": {"name": "Tỉnh táo", "secs": 240.0, "desc": "nitro nạp nhanh hơn 10 %"},
	"no_bung": {"name": "No bụng", "secs": 240.0, "desc": "máu hồi nhanh hơn 10 % ngoài trận"},
	"chich_dien": {"name": "Chích điện", "secs": 180.0, "desc": "thanh tập trung đầy nhanh hơn 10 %"},
	"hang_mau": {"name": "Hăng máu", "secs": 180.0, "desc": "đòn tay chân mạnh hơn 10 %"},
	"tang_dong": {"name": "Tăng động", "secs": 180.0, "desc": "chạy nước rút lâu hơn 10 %"},
	"suon_bi_cha": {"name": "Sườn bì chả", "secs": 240.0, "desc": "máu tối đa +10"},
	"chac_bung": {"name": "Chắc bụng", "secs": 240.0, "desc": "bị đánh đau ít hơn 10 %"},
	"giai_khat": {"name": "Giải khát", "secs": 60.0, "desc": "thể lực hồi nhanh hơn 5 %"},
	"lot_da": {"name": "Lót dạ", "secs": 120.0, "desc": "máu hồi nhanh hơn 5 % ngoài trận"},
}

## The garage (spec 12.2): three lines of three tiers, then the looks. "zin" rows (price 0) are the bike as it came;
## "earned" rows are not sold (the completion milestones give them) and show only once owned.
const GARAGE: Array[Dictionary] = [
	{"id": "bike.po_1", "name": "Pô độ cấp 1", "price": 250, "kind": "tier", "line": "po", "tier": 1, "desc": "Tốc độ tối đa +2 %."},
	{"id": "bike.po_2", "name": "Pô độ cấp 2", "price": 600, "kind": "tier", "line": "po", "tier": 2, "desc": "Tốc độ tối đa +4 %."},
	{"id": "bike.po_3", "name": "Pô độ cấp 3", "price": 1200, "kind": "tier", "line": "po", "tier": 3, "desc": "Tốc độ tối đa +6 % (khoảng 127 km/h)."},
	{"id": "bike.nitro_1", "name": "Bình nitro cấp 1", "price": 250, "kind": "tier", "line": "nitro", "tier": 1, "desc": "Nitro cháy lâu hơn 15 %."},
	{"id": "bike.nitro_2", "name": "Bình nitro cấp 2", "price": 600, "kind": "tier", "line": "nitro", "tier": 2, "desc": "Nitro cháy lâu hơn 30 %."},
	{"id": "bike.nitro_3", "name": "Bình nitro cấp 3", "price": 1200, "kind": "tier", "line": "nitro", "tier": 3, "desc": "Nitro cháy lâu hơn 45 % (4,35 giây một bình đầy)."},
	{"id": "bike.lop_1", "name": "Lốp bám cấp 1", "price": 250, "kind": "tier", "line": "lop", "tier": 1, "desc": "Drift nạp nitro nhanh hơn 15 %."},
	{"id": "bike.lop_2", "name": "Lốp bám cấp 2", "price": 600, "kind": "tier", "line": "lop", "tier": 2, "desc": "Drift nạp nitro nhanh hơn 30 %."},
	{"id": "bike.lop_3", "name": "Lốp bám cấp 3", "price": 1200, "kind": "tier", "line": "lop", "tier": 3, "desc": "Drift nạp nitro nhanh hơn 45 %."},
	{"id": "", "name": "Không đèn gầm", "price": 0, "kind": "underglow", "color": "", "desc": "Gầm xe tối như cũ."},
	{"id": "bike.underglow_cyan", "name": "Đèn gầm Xanh neon", "price": 200, "kind": "underglow", "color": "#3FF2FF", "desc": "Gầm xe sáng xanh neon, ban đêm nhìn rõ nhất."},
	{"id": "bike.underglow_lime", "name": "Đèn gầm Xanh chuối", "price": 200, "kind": "underglow", "color": "#7CFF4F", "desc": "Xanh lá chuối non, chói mà vui."},
	{"id": "bike.underglow_violet", "name": "Đèn gầm Tím mộng mơ", "price": 200, "kind": "underglow", "color": "#A35CFF", "desc": "Tím như phim tình cảm lúc nửa đêm."},
	{"id": "bike.underglow_orange", "name": "Đèn gầm Cam hoàng hôn", "price": 200, "kind": "underglow", "color": "#FF8A1F", "desc": "Cam ấm như trời Thủ Đức lúc 6 giờ chiều."},
	{"id": "bike.underglow_pink", "name": "Đèn gầm Hồng neon", "price": 0, "kind": "underglow", "color": "#FF4FA3", "earned": true, "desc": "Quà mốc 50 % của hồ sơ."},
	{"id": "", "name": "Còi zin", "price": 0, "kind": "horn", "sfx": "", "desc": "Còi của xe (hoặc giai điệu còi riêng của bạn)."},
	{"id": "bike.horn_xe_tai", "name": "Còi hơi xe tải", "price": 250, "kind": "horn", "sfx": "horn_truck", "desc": "Một tiếng còi hơi to như xe container."},
	{"id": "bike.horn_vit", "name": "Còi vịt cao su", "price": 250, "kind": "horn", "sfx": "horn_duck", "desc": "Bóp một cái kêu như con vịt cao su."},
	{"id": "bike.horn_tau", "name": "Còi tàu hỏa", "price": 250, "kind": "horn", "sfx": "horn_train", "desc": "Hai nốt trầm như tàu đêm vào ga."},
	{"id": "", "name": "Sơn Bạc zin", "price": 0, "kind": "paint", "color": "#C3C8CE", "desc": "Màu bạc như lúc mới mua."},
	{"id": "bike.paint_do_ot", "name": "Sơn Đỏ ớt", "price": 300, "kind": "paint", "color": "#D7263D", "desc": "Đỏ cay như ớt hiểm."},
	{"id": "bike.paint_xanh_ngoc", "name": "Sơn Xanh ngọc", "price": 300, "kind": "paint", "color": "#1FB5A8", "desc": "Xanh ngọc, mát mắt."},
	{"id": "bike.paint_tim", "name": "Sơn Tím mộng mơ", "price": 300, "kind": "paint", "color": "#7B4FD1", "desc": "Tím đậm, bóng loáng."},
	{"id": "bike.paint_hong", "name": "Sơn Hồng cánh sen", "price": 300, "kind": "paint", "color": "#FF5FA8", "desc": "Hồng cánh sen, ai nhìn cũng nhớ."},
	{"id": "bike.paint_den_nham", "name": "Sơn Đen nhám", "price": 300, "kind": "paint", "color": "#2B2E34", "desc": "Đen nhám, ngầu kiểu không nói nhiều."},
	{"id": "bike.paint_gold", "name": "Sơn Vàng Cóc", "price": 0, "kind": "paint", "color": "#E8B923", "earned": true, "desc": "Quà mốc 100 % của hồ sơ."},
]
## Equip slots of the looks (Progress [equip]).
const LOOK_SLOTS: Dictionary = {"underglow": "underglow", "horn": "horn", "paint": "paint"}
## The three performance lines: line id -> [Progress level id, title].
const LINES: Dictionary = {"po": ["bike.po", "Pô độ"], "nitro": ["bike.nitro", "Bình nitro"], "lop": ["bike.lop", "Lốp bám"]}

## The ten food places and the two garage branches (spec 12.1, 12.2). "at": a map Vector2 (x, z) or a named anchor
## (ShopHost.anchor): "be6:<BE6Site point>", "gate" (12 m outside the FPTU main gate), "campus_shop" (the Cóc Mart sign).
const PLACES: Array[Dictionary] = [
	{"id": "banh_mi", "name": "Bánh Mì Ổ Bự", "kind": "food", "at": "be6:stall_banh_mi", "sells": ["banh_mi", "ca_vien"], "style": "cart", "color": "#F2A93B"},
	{"id": "tra_da", "name": "Trà Đá Cô Sáu Hóng", "kind": "food", "at": "be6:stall_tra_da", "sells": ["tra_da", "che"], "style": "cart", "color": "#3FB8AF"},
	{"id": "tra_sua", "name": "Trà Sữa Đường Đời", "kind": "food", "at": Vector2(3568.0, -231.0), "sells": ["tra_sua"], "style": "cart", "color": "#C77DFF"},
	{"id": "ca_phe", "name": "Cà Phê Thức Tới Sáng", "kind": "food", "at": Vector2(3614.0, -483.0), "sells": ["ca_phe"], "style": "cart", "color": "#8D5B3E"},
	{"id": "nuoc_mia", "name": "Nước Mía Chắc Sạch", "kind": "food", "at": Vector2(2809.2, 159.7), "sells": ["nuoc_mia"], "style": "cart", "color": "#7BC950"},
	{"id": "bun_bo", "name": "Bún Bò Bà Tám Lắm Lời", "kind": "food", "at": Vector2(2090.5, 72.0), "sells": ["bun_bo"], "style": "cart", "color": "#E4572E"},
	{"id": "com_tam", "name": "Cơm Tấm Sườn Khổng Lồ", "kind": "food", "at": Vector2(2133.0, 231.3), "sells": ["com_tam"], "style": "cart", "color": "#F6AE2D"},
	{"id": "che", "name": "Chè Bà Ba Mươi", "kind": "food", "at": Vector2(1962.7, -83.0), "sells": ["che", "tra_da"], "style": "cart", "color": "#FF7EB6"},
	{"id": "ca_vien", "name": "Cá Viên Chiên Cổng Trường", "kind": "food", "at": "gate", "sells": ["ca_vien", "nuoc_mia"], "style": "cart", "color": "#FFB627"},
	{"id": "coc_mart", "name": "Cóc Mart 24h", "kind": "food", "at": "campus_shop", "sells": ["quai_thu", "chich_dau", "mi_tron", "banh_bao"], "style": "counter", "color": "#FF4FA3"},
	{"id": "garage_corridor", "name": "Tiệm Sửa Xe Tư Lốp", "kind": "garage", "at": Vector2(2153.8, 369.9), "style": "garage", "color": "#3FF2FF"},
	{"id": "garage_home", "name": "Tiệm Sửa Xe Tư Lốp", "kind": "garage", "at": Vector2(3626.0, -490.0), "style": "garage", "color": "#3FF2FF"},
	# Wave 11 (spec 12.4, 12.5), after the others so the twelve old places keep their spots
	{"id": "si_tuyen", "name": "Shop Đồ Si Tuyển", "kind": "clothes", "at": Vector2(3022.9, -391.6), "style": "clothes", "color": "#FF6FB5"},
	{"id": "fitting_booth", "name": "Shop Đồ Si Tuyển", "kind": "booth", "at": Vector2(3568.0, -231.0), "style": "booth", "color": "#FF6FB5"},
	{"id": "ba_tron", "name": "Sạp Đồ Chơi Ba Trợn", "kind": "toys", "at": Vector2(1962.7, -83.0), "style": "toys", "color": "#7CDB5A"},
]

## The driver's announcements on the bus card (spec 12.3), one picked per ride.
const DRIVER_LINES: Array[String] = [
	"Tài xế: \"Ngồi cho vững, xe chạy êm như ru.\"",
	"Tài xế: \"Ai chưa quẹt vé thì quẹt giùm chú cái.\"",
	"Tài xế: \"Trạm kế tiếp... à mà thôi, tới đâu hay tới đó.\"",
	"Tài xế: \"Đừng ăn sầu riêng trên xe nha con.\"",
	"Tài xế: \"Chạy chậm mà chắc, tới nơi là được.\"",
	"Tài xế: \"Ghế ưu tiên dành cho người đang chạy deadline.\"",
]


static func dish(id: String) -> Dictionary:
	return DISHES.get(id, {})


static func buff(id: String) -> Dictionary:
	return BUFFS.get(id, {})


## The Perks source id of a buff ("buff.<id>").
static func buff_source(id: String) -> String:
	return "buff." + id


static func place(id: String) -> Dictionary:
	for p: Dictionary in PLACES:
		if String(p["id"]) == id:
			return p
	return {}


static func garage_item(id: String) -> Dictionary:
	for it: Dictionary in GARAGE:
		if String(it["id"]) == id and id != "":
			return it
	return {}


## The tier rows of one line, in order.
static func tiers(line: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for it: Dictionary in GARAGE:
		if String(it["kind"]) == "tier" and String(it.get("line", "")) == line:
			out.append(it)
	return out


## The nine performance tiers (the completion group "garage", spec 4.2).
static func tier_ids() -> PackedStringArray:
	var out := PackedStringArray()
	for it: Dictionary in GARAGE:
		if String(it["kind"]) == "tier":
			out.append(String(it["id"]))
	return out


## A tier's "garage" mark id ("po_2" for bike.po_2).
static func mark_id(item_id: String) -> String:
	return item_id.trim_prefix("bike.")


## True when every shop name is one of the invented names (spec 18.3).
static func name_ok(n: String) -> bool:
	return StreetNames.has_name(n)


## "1 250" style money (spaces between thousands, as the rest of the game writes it).
static func money(n: int) -> String:
	var s: String = str(absi(n))
	var out: String = ""
	while s.length() > 3:
		out = " " + s.right(3) + out
		s = s.left(s.length() - 3)
	return ("-" if n < 0 else "") + s + out
