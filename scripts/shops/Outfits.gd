# File: res://scripts/shops/Outfits.gd
# The outfits (Wave 11 stream shops2, spec 2026-11-17-waves-8-9-master-design.md section 12.4): the clothes of "Shop Đồ
# Si Tuyển" and its fitting booth, their looks, their perks, and the lines people say about them.
#   - LIST: eight outfits for sale (5 000 together), plus "Áo khoác Đại ca", the 75 % milestone's gift (not sold).
#     HATS: six accessories (800 together), one at a time.
#   - Buying follows the shop rule (Garage.buy): the wallet, a profile that can be saved, the unlock (read back from
#     disk), then the spend; a bought piece is worn at once. Worn = Progress [equip] "outfit" / "hat"; current() and
#     hat() give the worn id only while it is owned ("" otherwise).
#   - look(id, hat) is the WearKit spec; apply_player(model, id, hat) dresses a hero in place; SideRewards.apply_rider
#     puts the same spec in the rider's options. refresh(roam) shows a change on both.
#   - Perks: hold_perk() holds the worn outfit's row under the source "outfit" (at the start of the roam and on every
#     change), or releases it. Keys: no_snitch (Reactions), delivery_pay (Payouts), star1_lose (WantedDirector).
#   - fill_page(list, phone): the wardrobe section of the phone's "Tủ đồ" (StoryPhone calls it last).
# No autoload identifiers here.
class_name Outfits
extends RefCounted

const SLOT: String = "outfit"
const HAT_SLOT: String = "hat"
const SOURCE: String = "outfit"
const T_REASON: String = "Shop Đồ Si Tuyển"
const T_SUB: String = "hàng thùng chọn lọc · mua xong mặc luôn"
const T_BOOTH_SUB: String = "Phòng thử đồ: thử, mua, hoặc thay đồ cho khỏi ai nhận ra"
const T_OWN: String = "Đồ của mình"
const T_OWN_DESC: String = "Áo khoác, quần jean và ba lô như cũ."
const T_NO_HAT: String = "Không đội gì"
const T_NO_HAT_DESC: String = "Để đầu trần cho mát."
const T_WORN: String = "Đang mặc"
const T_OWNED: String = "Đã có"
const T_FREE: String = "Có sẵn"
const T_BUY: String = "Mua"
const T_WEAR: String = "Mặc"
const T_BOUGHT: String = "Mặc lên người luôn rồi!"
const T_CHANGED: String = "Đã thay."
const T_NOT_OWNED: String = "Chưa có món này"
const T_LOCK_VOVINAM: String = "Cần học Vovinam cấp 1 trước"
const T_LOCK_ENDING: String = "Cần tới kết cục A hoặc F trước"
const T_PAGE_HEAD: String = "Bộ đồ"
const T_PAGE_HAT: String = "Phụ kiện"
const T_PAGE_EMPTY: String = "Chưa có bộ nào. Shop Đồ Si Tuyển ở Phố Thương Mại, phòng thử đồ ở trước VinMall."
const T_HAT_BIKE: String = "Đội mũ bảo hiểm khi chạy xe, mũ nón khác hiện lúc đi bộ."
const T_CHANGE: String = "Thay đồ cắt đuôi"
const T_CHANGE_DESC: String = "Đổi nguyên cây rồi đi ra như người khác. Bớt sao truy nã khi không ai đang nhìn."
const T_CHANGE_DO: String = "Thay"
const T_CHANGE_OK: String = "Thay đồ xong · bớt %d sao"
const T_CHANGE_WAIT: String = "Mới thay rồi, chờ %d giây nữa"
const T_CHANGE_SEEN: String = "Đang bị nhìn thấy, thay đồ không ăn thua"
const T_CHANGE_NONE: String = "Có ai đuổi đâu mà thay"
const T_CHANGE_NO: String = "Lúc này thay đồ cũng không thoát được"

## id -> {name, price (0 = not sold), desc, lines (two, spec 10.1), look (WearKit), perk (a Perks row), lock}.
const LIST: Dictionary = {
	"outfit.pijama": {"name": "Bộ pijama và dép tổ ong", "price": 500,
		"desc": "Đồ ngủ chấm bi, dép tổ ong. Mặc đi học cũng được, bảo vệ chỉ nhìn chứ chưa nói gì.",
		"lines": ["Ủa ra đường mặc vậy luôn?", "Bộ đồ ngủ đẹp đó."],
		"look": {"m": "casual", "f": "casual", "shirt": "dots:#A9D6F5:#FFFFFF", "trousers": "dots:#F7B9CF:#FFFFFF", "arms": true,
			"shoe": "skin", "sole": "#E9A63A", "seams": "shirt", "seam_color": "#6E93B5"}},
	"outfit.ao_mua": {"name": "Áo mưa cánh dơi", "price": 500,
		"desc": "Áo mưa xanh trong suốt. Chạy xe là vạt áo bay phần phật như con dơi.",
		"lines": ["Trời nắng chang chang mà áo mưa?", "Coi chừng áo mưa cuốn vô bánh xe nha."],
		"look": {"m": "casual", "f": "casual", "shirt": "#F2F2EE", "trousers": "#39465E", "shoe": "#F2F2F2", "poncho": "#5AAEF588",
			"hat": "hood", "hat_color": "#7CC0F7"}},
	"outfit.ninja": {"name": "Ninja chống nắng", "price": 600,
		"desc": "Áo chống nắng trùm mũ, khẩu trang, váy quấn. Không ai nhận ra bạn: người đi đường không mách bảo vệ nữa.",
		"lines": ["Ninja kìa, né ra tụi bây!", "Kín mít vậy ai mà biết là ai."],
		"look": {"m": "hoodie", "f": "casual", "shirt": "#F2A7C3", "trousers": "#4A3B4F", "arms": true, "skirt": "floral:b", "seams": "zip",
			"hat": "hood", "hat_color": "#F2A7C3", "mask": "#2B2B33", "shoe": "#5B3A1E"},
		"perk": {"no_snitch": true, "line": "người đi đường không mách bảo vệ"}},
	"outfit.ba_lo": {"name": "Áo ba lỗ quần đùi hoa", "price": 400,
		"desc": "Áo ba lỗ trắng, quần đùi hoa. Đồng phục mùa hè của mọi con hẻm.",
		"lines": ["Mát ha, đi biển hả?", "Quần hoa của má ai vậy?"],
		"look": {"m": "casual", "f": "casual", "shirt": "#F7F7F2", "trousers": "floral:a", "tank": true, "shorts": true,
			"shoe": "skin", "sole": "#3C7DD9"}},
	"outfit.shipper": {"name": "Đồ shipper", "price": 600,
		"desc": "Áo khoác xanh và thùng giao hàng. Bảo vệ cho vào tòa nhà để giao đồ, tiền giao hàng thêm 10 %.",
		"lines": ["Đơn của em hả anh?", "Shipper ơi, để hàng ở sảnh giùm!"],
		"look": {"m": "hoodie", "f": "casual", "shirt": "#1E8C4E", "trousers": "#2B2F3A", "arms": true, "ship_box": true, "seams": "zip"},
		"perk": {"delivery_pay": 1.1, "line": "giao hàng được thêm 10 % tiền"}},
	"outfit.bao_ve": {"name": "Đồ bảo vệ", "price": 800,
		"desc": "Sơ mi bảo vệ, mũ có phù hiệu. Bảo vệ thật tưởng đồng nghiệp: một sao tan nhanh hơn 15 %.",
		"lines": ["Chú ơi cho con gửi xe!", "Bảo vệ gì trẻ dữ vậy?"],
		"look": {"m": "worker", "f": "worker", "shirt": "#D8DEE6", "collar": "#BFC8D4", "trousers": "#1C2A4A", "badge": true, "seams": "shirt",
			"hat": "cap", "hat_color": "#1C2A4A"},
		"perk": {"star1_lose": 0.8, "line": "một sao tan nhanh hơn 15 %"}},
	"outfit.vo_phuc": {"name": "Võ phục Vovinam", "price": 700, "lock": "vovinam",
		"desc": "Võ phục xanh, đai vàng. Chỉ bán cho người đã học Vovinam cấp 1.",
		"lines": ["Cẩn thận, người ta có võ đó.", "Biểu diễn chân tấn công số 1 đi!"],
		"look": {"m": "casual", "f": "casual", "shirt": "#1F5FBF", "trousers": "#1F5FBF", "arms": true, "belt": "#F1C40F",
			"shoe": "skin", "sole": "skin"}},
	"outfit.lo_academy": {"name": "Vest Lọ Academy", "price": 900, "lock": "ending",
		"desc": "Vest trắng, sơ mi hồng, đúng mẫu thầy Lọ. Mặc cho vui, không dạy ai được điều gì.",
		"lines": ["Khóa này học phí bao nhiêu vậy thầy?", "Trời, tưởng ông Lọ quay lại!"],
		"look": {"m": "suit", "f": "formal", "shirt": "#F6F4EE", "trousers": "#F6F4EE", "inner": "#FF8FB8", "tie": "#C2185B", "arms": true,
			"shoe": "#FFFFFF", "sole": "#D9D9D9"}},
	"outfit.huyen_thoai": {"name": "Áo khoác Đại ca", "price": 0,
		"desc": "Quà mốc 75 % của hồ sơ. Áo khoác đen viền vàng, đi tới đâu người ta nhường đường tới đó.",
		"lines": ["Đại ca tới, đại ca tới!", "Áo này đâu có bán, phải lì mới có."],
		"look": {"m": "hoodie", "f": "casual", "shirt": "#17171C", "trousers": "#22242C", "arms": true, "seams": "zip", "seam_color": "#E8B923",
			"shoe": "#17171C", "sole": "#E8B923"}},
}
const HATS: Dictionary = {
	"hat.non_la": {"name": "Nón lá", "price": 150, "desc": "Nón lá che nắng, che mưa, che luôn cái mặt.", "look": {"hat": "non_la"}},
	"hat.tai_beo": {"name": "Mũ tai bèo", "price": 150, "desc": "Mũ tai bèo màu kem, đi học hay đi câu đều hợp.", "look": {"hat": "bucket", "hat_color": "#E9DDBF"}},
	"hat.kinh_den": {"name": "Kính đen", "price": 150, "desc": "Kính đen gọng to. Đeo buổi tối thì tự chịu.", "look": {"glasses": "dark"}},
	"hat.toc_gia": {"name": "Tóc giả xoăn", "price": 150, "desc": "Bộ tóc giả xoăn tít, to gấp đôi cái đầu.", "look": {"hat": "wig", "hat_color": "#7A3E1D"}},
	"hat.khau_trang": {"name": "Khẩu trang hoạt hình", "price": 100, "desc": "Khẩu trang hồng in mặt chuột cười.", "look": {"mask": "#FFB3CB", "mask_face": true}},
	"hat.trung": {"name": "Mũ bảo hiểm \"quả trứng\"", "price": 100, "desc": "Mũ bảo hiểm vỏ trứng, còn dính lòng đỏ. Chạy xe cũng đội.", "look": {"hat": "egg"}},
}

## Tests: the reached endings (null = StoryChapters' file).
static var test_endings: Variant = null


# ---------------------------------------------------------------------------
# Data
# ---------------------------------------------------------------------------
static func table(slot: String) -> Dictionary:
	return HATS if slot == HAT_SLOT else LIST


static func item(id: String) -> Dictionary:
	return LIST.get(id, HATS.get(id, {}))


static func slot_of(id: String) -> String:
	return HAT_SLOT if HATS.has(id) else SLOT


## The ids for sale in a slot, in the shop's order.
static func sold(slot: String) -> Array[String]:
	var out: Array[String] = []
	for id: String in table(slot).keys():
		if int(table(slot)[id]["price"]) > 0:
			out.append(id)
	return out


static func _worn(slot: String) -> String:
	var id: String = Progress.equipped(slot)
	return id if table(slot).has(id) and Progress.has(id) else ""


## The worn outfit ("" = the hero's own clothes).
static func current() -> String:
	return _worn(SLOT)


## The worn accessory ("" = none).
static func hat() -> String:
	return _worn(HAT_SLOT)


## Why an outfit cannot be bought yet ("" = it can).
static func locked(id: String) -> String:
	match String(item(id).get("lock", "")):
		"vovinam":
			return "" if Progress.level("class.vovinam") >= 1 else T_LOCK_VOVINAM
		"ending":
			var ends: Array = test_endings if test_endings is Array else Array(StoryChapters.reached_endings())
			return "" if ends.has("A") or ends.has("F") else T_LOCK_ENDING
	return ""


## The WearKit spec of an outfit with an accessory over it ({} = nothing worn).
static func look(id: String, hat_id: String = "") -> Dictionary:
	var out: Dictionary = {}
	if LIST.has(id):
		out = (LIST[id]["look"] as Dictionary).duplicate()
	if HATS.has(hat_id):
		out.merge(HATS[hat_id]["look"] as Dictionary, true)
	return out


## What a passer-by says about the outfit ("" = nothing to say).
static func line(id: String, i: int) -> String:
	var l: Array = item(id).get("lines", [])
	return "" if l.is_empty() else String(l[posmod(i, l.size())])


# ---------------------------------------------------------------------------
# Wearing
# ---------------------------------------------------------------------------
## Dresses a hero's model in place (the animator, the weapons and the pose helpers keep their nodes). "" = his own.
static func apply_player(model: Node3D, id: String, hat_id: String = "") -> bool:
	return WearKit.dress(model, look(id, hat_id))


## Holds the worn outfit's perks, or releases them.
static func hold_perk() -> void:
	var row: Dictionary = item(current()).get("perk", {})
	if row.is_empty():
		Perks.release(SOURCE)
		return
	var v: Dictionary = row.duplicate()
	v["name"] = String(item(current())["name"])
	Perks.hold(SOURCE, v)


## Shows what is worn on the free-roam hero and on the bike's rider, and holds its perk.
static func refresh(roam: Node) -> void:
	hold_perk()
	if roam == null or not is_instance_valid(roam):
		return
	var pl: Variant = roam.get("player")
	if pl is Object and is_instance_valid(pl) and (pl as Object).get("model") is Node3D:
		apply_player((pl as Object).get("model"), current(), hat())
	if roam.get("bike") != null:
		SideRewards.apply_live(roam)


## Wears an owned piece, or takes the slot off (id ""). "" = done, else why not.
static func wear(slot: String, id: String, roam: Node = null) -> String:
	if id != "" and (not table(slot).has(id) or not Progress.has(id)):
		return T_NOT_OWNED
	Progress.equip(slot, id)
	refresh(roam)
	return ""


## Buys a piece and wears it. "" = done, else why not (nothing spent).
static func buy(id: String, roam: Node = null) -> String:
	var it: Dictionary = item(id)
	if it.is_empty():
		return ShopUI.T_EMPTY
	if Progress.has(id):
		return wear(slot_of(id), id, roam)
	var p: int = int(it["price"])
	if p <= 0:
		return T_NOT_OWNED
	var why: String = locked(id)
	if why != "":
		return why
	if Progress.wallet() < p:
		return ShopUI.T_SHORT
	if not ShopUI.writable():
		return ShopUI.T_NOSAVE
	if not Progress.unlock(id) or not ShopUI.kept(id):
		ShopUI.undo_unlock(id)
		return ShopUI.T_NOSAVE
	Progress.spend(p, T_REASON)
	return wear(slot_of(id), id, roam)


# ---------------------------------------------------------------------------
# The shop's rows (ShopUI)
# ---------------------------------------------------------------------------
static func rows(roam_fn: Callable) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for slot: String in [SLOT, HAT_SLOT]:
		var own: bool = slot == SLOT
		out.append(_row(slot, "", T_OWN if own else T_NO_HAT, T_OWN_DESC if own else T_NO_HAT_DESC, roam_fn))
		for id: String in table(slot).keys():
			var it: Dictionary = table(slot)[id]
			if int(it["price"]) <= 0 and not Progress.has(id):
				continue                                # the milestone's coat shows once it is earned
			out.append(_row(slot, id, String(it["name"]), String(it["desc"]), roam_fn))
	return out


static func _row(slot: String, id: String, name: String, desc: String, roam_fn: Callable) -> Dictionary:
	var have: bool = id == "" or Progress.has(id)
	var acts: Array = []
	var right: String = ""
	var price: String = ""
	if have:
		var on: bool = _worn(slot) == id
		right = T_WORN if on else (T_FREE if id == "" else T_OWNED)
		price = right
		if not on:
			acts.append({"key": "enter", "label": T_WEAR, "done": T_CHANGED, "fn": func() -> String: return Outfits.wear(slot, id, roam_fn.call())})
	else:
		var p: int = int(item(id)["price"])
		var why: String = locked(id)
		right = ShopData.money(p)
		price = ShopUI.T_PRICE % ShopData.money(p) if why == "" else why
		acts.append({"key": "enter", "label": T_BUY, "done": T_BOUGHT, "fn": func() -> String: return Outfits.buy(id, roam_fn.call())})
	return {"title": name, "right": right, "desc": desc, "price": price, "dim": not have and locked(id) != "", "actions": acts, "id": id}


## The booth: "Thay đồ cắt đuôi" first; while wanted nothing else (the shopkeeper hides).
static func booth_rows(roam_fn: Callable) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var r: Node = roam_fn.call()
	out.append({"title": T_CHANGE, "right": T_FREE, "desc": T_CHANGE_DESC, "price": T_FREE, "dim": false, "id": "change",
		"actions": [{"key": "enter", "label": T_CHANGE_DO, "done": T_CHANGED, "fn": func() -> String: return Outfits.booth_change(roam_fn.call())}]})
	if ShopUI.wanted_refusal(r) == "":
		out.append_array(rows(roam_fn))
	return out


static func booth_change(roam: Node) -> String:
	var res: Dictionary = change_clothes(roam)
	if bool(res["ok"]) and roam != null and roam.has_method("flash_hint"):
		roam.call("flash_hint", String(res["text"]))
	return "" if bool(res["ok"]) else String(res["text"])


## Changes clothes to shake off the police (WantedDirector.change_clothes) and says how it went:
## {"ok": bool, "text": String}. The wardrobe of the room and the booth both use it.
static func change_clothes(roam: Node) -> Dictionary:
	var w: Variant = roam.get("wanted") if roam != null and is_instance_valid(roam) else null
	if not (w is Object) or not is_instance_valid(w) or not (w as Object).has_method("change_clothes"):
		return {"ok": false, "text": T_CHANGE_NONE}
	var o: Object = w
	var before: int = int(o.get("stars"))
	if before <= 0:
		return {"ok": false, "text": T_CHANGE_NONE}
	if bool(o.call("change_clothes")):
		return {"ok": true, "text": T_CHANGE_OK % maxi(1, before - int(o.get("stars")))}
	var cd: float = float(o.call("clothes_cooldown")) if o.has_method("clothes_cooldown") else 0.0
	if cd > 0.0:
		return {"ok": false, "text": T_CHANGE_WAIT % ceili(cd)}
	return {"ok": false, "text": T_CHANGE_SEEN if bool(o.get("seen")) else T_CHANGE_NO}


# ---------------------------------------------------------------------------
# The phone's wardrobe page
# ---------------------------------------------------------------------------
static func fill_page(list: VBoxContainer, phone: Object) -> void:
	var any: bool = false
	for slot: String in [SLOT, HAT_SLOT]:
		var owned: Array[String] = [""]
		for id: String in table(slot).keys():
			if Progress.has(id):
				owned.append(id)
		if owned.size() < 2:
			continue
		any = true
		list.add_child(Buffs.label(T_PAGE_HEAD if slot == SLOT else T_PAGE_HAT, 16, ShopUI.PINK))
		for id2: String in owned:
			var on: bool = _worn(slot) == id2
			var b := Button.new()
			b.name = "Outfit_%s_%s" % [slot, id2.get_slice(".", 1) if id2 != "" else "none"]
			b.text = String(item(id2)["name"]) if id2 != "" else (T_OWN if slot == SLOT else T_NO_HAT)
			if on:
				b.text += "  ·  " + T_WORN
			b.focus_mode = Control.FOCUS_NONE
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.add_theme_font_size_override("font_size", 15)
			b.add_theme_color_override("font_color", ShopUI.CYAN if on else ShopUI.TEXT)
			if not on:
				b.pressed.connect(Outfits._page_wear.bind(slot, id2, phone))
			list.add_child(b)
		if slot == HAT_SLOT:
			list.add_child(Buffs.label(T_HAT_BIKE, 13, ShopUI.MUTED))
	if not any:
		list.add_child(Buffs.label(T_PAGE_EMPTY, 13, ShopUI.MUTED))


static func _page_wear(slot: String, id: String, phone: Object) -> void:
	wear(slot, id, phone.get("roam") as Node)
	if phone.has_method("refresh"):
		phone.call("refresh")
