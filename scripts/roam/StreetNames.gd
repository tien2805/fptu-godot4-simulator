# File: res://scripts/roam/StreetNames.gd
# The one source of invented shop, stall and sign names (spec 2026-11-17-waves-8-9-master-design.md, section 18.3).
# Real brands are never shown in the game (owner decision D5): every sign, shop and stall of sections 12, 13 and 14 takes
# its name from these lists and from nowhere else. Real place names (FPT, Vinhomes, the towers, the streets) are not here:
# they stay as they are. tools/osm_to_mapdata.py (DISPLAY_NAME) gives the map's real shops names from the same lists.
# Static data only, no node, no autoload name (class_name scripts compile before the autoloads in --script tests).
class_name StreetNames
extends RefCounted

const FOOD: Array[String] = [
	"Phở Tái Lăn Tăn", "Bún Bò Bà Tám Lắm Lời", "Cơm Tấm Sườn Khổng Lồ", "Hủ Tiếu Gõ Không Gõ", "Lẩu Dê Ông Nội",
	"Bánh Mì Ổ Bự", "Cá Viên Chiên Cổng Trường", "Ốc Đêm Không Ngủ", "Chè Bà Ba Mươi", "Bánh Tráng Trộn Cô Hai Lúa",
]
const DRINKS: Array[String] = [
	"Trà Đá Cô Sáu Hóng", "Trà Sữa Đường Đời", "Cà Phê Thức Tới Sáng", "Nước Mía Chắc Sạch", "Sinh Tố Bơ Phờ",
	"Cà Phê Võng Ngủ Quên", "Phê Xỉu Coffee",
]
const SERVICES: Array[String] = [
	"Tiệm Sửa Xe Tư Lốp", "Cắt Tóc Chú Ba Kéo", "Photocopy Kịp Deadline", "Net Cỏ 5K", "Giặt Ủi Thơm Ba Ngày",
	"Rửa Xe Bọt Tuyết Mùa Hè", "Nhà Thuốc Uống Là Khỏi", "Sửa Khóa Ông Sáu Lấy Liền", "Ngân Hàng Cóc Vàng",
]
const SHOPS: Array[String] = [
	"Tạp Hóa Cô Ba (không bán chịu)", "Shop Đồ Si Tuyển", "Sạp Đồ Chơi Ba Trợn", "Nội Thất Ế Ẩm",
	"Nhà Sách Còn Nguyên Seal", "Điện Nước Rò Rỉ", "Gạo Ngon Hết Sẩy", "Cóc Mart 24h", "ThuaMart+", "Thế Giới Nằm",
]
const TRANSPORT: Array[String] = ["VèoBus"]
## The story's own names (unchanged by the parody pass).
const STORY: Array[String] = ["Trà Sữa Lọ", "Lọ Academy"]

## Named fixtures other code refers to by meaning rather than by list position.
const CAMPUS_SHOP: String = "Cóc Mart 24h"          # the campus convenience store (was the real chain)
const CAMPUS_CAFE: String = "Phê Xỉu Coffee"        # the courtyard coffee kiosk
const BUS: String = "VèoBus"                        # the green city bus (the orange F-Bus is FPT's own)
const BUS_SLOGAN: String = "chậm mà chắc"
const KINDS: Array[String] = ["food", "drinks", "services", "shops", "transport", "story"]


## The names of one kind ("food", "drinks", "services", "shops", "transport", "story"); an unknown kind gives [].
static func of_kind(kind: String) -> Array[String]:
	match kind:
		"food":
			return FOOD
		"drinks":
			return DRINKS
		"services":
			return SERVICES
		"shops":
			return SHOPS
		"transport":
			return TRANSPORT
		"story":
			return STORY
	var none: Array[String] = []
	return none


## Every name of every kind, in the order of KINDS.
static func all_names() -> Array[String]:
	var out: Array[String] = []
	for k: String in KINDS:
		out.append_array(of_kind(k))
	return out


## A stable pick for a sign: the same kind and seed always give the same name ("" for an unknown kind).
static func pick(kind: String, seed_value: int) -> String:
	var list: Array[String] = of_kind(kind)
	if list.is_empty():
		return ""
	return list[posmod(seed_value, list.size())]


## True when `n` is one of the invented names (exact match).
static func has_name(n: String) -> bool:
	return all_names().has(n)
