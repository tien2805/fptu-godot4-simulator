# File: res://scripts/home/DecorShop.gd
# "Chợ mạng Chốt Đơn" (Wave 11 stream shops2, spec 2026-11-17-waves-8-9-master-design.md section 13.3): the catalogue on
# the desk of Phòng 0611. Sixteen things for the room, 4 400 together, each bought once and in its place at once
# (RoomDecor.KNOWN holds the places and shapes; its refresh follows Progress "changed").
#   - rows() feeds ShopUI; buy(id) follows the shop rule (ShopUI.buy_once).
#   - ids() feeds the completion group "room" (ShopHost.register_groups).
# No autoload identifiers here.
class_name DecorShop
extends RefCounted

const T_TITLE: String = "Chợ mạng Chốt Đơn"
const T_SUB: String = "đồ trang trí Phòng 0611 · chốt là có liền"
const T_USE: String = "Chợ mạng"
const T_REASON: String = "Chợ mạng Chốt Đơn"
const T_DONE: String = "Ting! Đơn tới rồi, đặt vô phòng luôn."
const T_HAVE: String = "Đang ở trong phòng"

const ITEMS: Array[Dictionary] = [
	{"id": "decor.poster_coc", "name": "Poster Cóc Vàng", "price": 100, "desc": "Con cóc vàng ngồi trên đống xu. Nhìn mỗi sáng cho có động lực."},
	{"id": "decor.poster_hoc_that", "name": "Poster \"Học thật, đậu thật\" bị gạch chéo", "price": 150, "desc": "Khẩu hiệu cũ của trường, ai đó gạch chéo đỏ. Bán lại nguyên trạng."},
	{"id": "decor.lich_gieng", "name": "Lịch treo tường còn nguyên tháng Giêng", "price": 150, "desc": "Lịch chưa ai xé tờ nào. Trong phòng này lúc nào cũng mới Tết xong."},
	{"id": "decor.dong_ho_sai", "name": "Đồng hồ treo tường chạy sai giờ", "price": 150, "desc": "Mỗi ngày chỉ đúng hai lần. Vẫn đúng hơn lịch họp nhóm."},
	{"id": "decor.den_nhay", "name": "Dây đèn nháy", "price": 200, "desc": "Treo quanh cửa sổ, nháy xanh đỏ như quán trà sữa."},
	{"id": "decor.quat_may", "name": "Quạt máy", "price": 150, "desc": "Quạt đứng ba cánh, quay cả ngày. Không có nút hẹn giờ."},
	{"id": "decor.tham_xop", "name": "Thảm xốp ghép", "price": 150, "desc": "Mười hai miếng xốp nhiều màu. Mất một miếng là nhớ cả đời."},
	{"id": "decor.kim_tien", "name": "Cây kim tiền", "price": 200, "desc": "Người bán nói tưới đều là tiền vô. Không nói vô túi ai."},
	{"id": "decor.ban_xep", "name": "Bàn xếp ăn mì", "price": 200, "desc": "Bàn xếp thấp, tô mì để sẵn. Mì để trưng, đừng ăn."},
	{"id": "decor.ghe_luoi", "name": "Ghế lười", "price": 300, "desc": "Ngồi xuống thì dễ, đứng lên là chuyện của ngày mai."},
	{"id": "decor.tu_mi", "name": "Tủ mì gói", "price": 300, "desc": "Bốn tầng mì gói xếp theo màu. Của để dành cuối tháng."},
	{"id": "decor.chan_mau_don", "name": "Bộ chăn hoa mẫu đơn", "price": 250, "desc": "Chăn đỏ hoa mẫu đơn, đúng loại nhà bà ngoại nào cũng có."},
	{"id": "decor.den_neon", "name": "Đèn ngủ neon hồng", "price": 300, "desc": "Đèn neon hồng để bàn. Làm đồ án mà tưởng đang ở quán bar."},
	{"id": "decor.be_ca", "name": "Bể cá vàng", "price": 500, "desc": "Ba con cá vàng nhìn bạn làm đồ án và không nói gì."},
	{"id": "decor.dan_loa", "name": "Dàn loa", "price": 600, "desc": "Hai thùng loa đứng, mở được các đài radio. Hàng xóm chưa biết tin này."},
	{"id": "decor.ghe_gaming", "name": "Ghế gaming", "price": 700, "desc": "Ghế đua đỏ đen thay cái ghế cũ. Điểm không tăng nhưng lưng đỡ mỏi."},
]


static func item(id: String) -> Dictionary:
	for it: Dictionary in ITEMS:
		if String(it["id"]) == id:
			return it
	return {}


static func ids() -> Array[String]:
	var out: Array[String] = []
	for it: Dictionary in ITEMS:
		out.append(String(it["id"]))
	return out


## Buys a thing for the room. "" = done, else why not (nothing spent). `from` plays the "ting".
static func buy(id: String, from: Node = null) -> String:
	var it: Dictionary = item(id)
	if it.is_empty() or Progress.has(id):
		return T_HAVE
	var why: String = ShopUI.buy_once(id, int(it["price"]), T_REASON)
	if why == "" and from != null and from.is_inside_tree():
		ShopSfx.play_ui(from, "ting")
	return why


static func rows(from: Node = null) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for it: Dictionary in ITEMS:
		var id: String = it["id"]
		var have: bool = Progress.has(id)
		var p: String = ShopData.money(int(it["price"]))
		var acts: Array = []
		if not have:
			acts.append({"key": "enter", "label": Outfits.T_BUY, "done": T_DONE,
				"fn": func() -> String: return DecorShop.buy(id, from if is_instance_valid(from) else null)})
		out.append({"title": it["name"], "right": Outfits.T_OWNED if have else p, "desc": it["desc"],
			"price": T_HAVE if have else ShopUI.T_PRICE % p, "dim": false, "actions": acts, "id": id})
	return out
