# File: res://scripts/mischief/NotebookPage.gd
# The phone page "Sổ tay" (tab 6, spec 2.3 and 9.1), registered by MischiefBook.register_static through PhonePages:
#   SỔ TAY NGHỊCH NGỢM / "Đã nghịch N/8 · Ví: N Cóc Vàng"
#   three page buttons: Trang BE6, Trang đường phố, Trang campus (a closed page shows its lock line: "Làm 3 trò ở BE6
#   để mở"; an open page whose lines have not shipped yet says so)
#   the lines of the page: the title, "XONG" or the pay, the line in plain text
#   "Đồ nghịch": the prank tools and how they are got; "Emote": the emotes, with "Mua · 200 Cóc Vàng" for the three on sale
# Built by the static build(list, phone) each time the phone refreshes (the registry outlives every phone: nothing here
# holds a node). Buttons call the static handlers with the phone bound, then refresh it.
# phone._label is a private helper of scripts/story/StoryPhone.gd (stream world; tests/test_mischief.gd checks it is
# still there).
class_name NotebookPage
extends RefCounted

const PINK := Color("#FF4FA3")
const CYAN := Color("#3FF2FF")
const GOLD := Color("#FFE14D")
const TEXT := Color("#F4F1FF")
const GREY := Color("#B8A9D9")
const T_HEAD: String = "SỔ TAY NGHỊCH NGỢM"
const T_COUNT: String = "Đã nghịch %d/%d · Ví: %d Cóc Vàng"
const T_DONE: String = "XONG"
const T_PAY: String = "+%d Cóc Vàng"
const T_TOOLS: String = "Đồ nghịch (giữ [G] để chọn, chạm [G] để dùng)"
const T_EMOTES: String = "Emote (giữ [B] để chọn)"
const T_OWNED: String = "Đã có"
const T_BUY: String = "Mua · %d Cóc Vàng"
const T_SHORT: String = "Chưa đủ Cóc Vàng"
const TOOL_ROWS: Array = [["toy.banana", "Vỏ chuối", "Làm 1 trò để có"], ["toy.confetti", "Pháo giấy", "Làm 4 trò để có"]]

## The page shown ("be6", "street", "campus").
static var sub_page: String = "be6"
## A one-time note under the shop (a purchase refused).
static var note: String = ""


static func build(list: VBoxContainer, phone: StoryPhone) -> void:
	list.add_child(phone._label(T_HEAD, 20, PINK, true))
	var total: int = MischiefBook.PRANKS.size()
	list.add_child(phone._label(T_COUNT % [Progress.count("prank"), total, Progress.wallet()], 13, GREY, false))
	var row := HBoxContainer.new()
	row.name = "NotebookPages"
	row.add_theme_constant_override("separation", 4)
	for pg: String in MischiefBook.PAGES:
		var b := Button.new()
		b.name = "Page_" + pg
		b.text = String(MischiefBook.PAGE_TITLES[pg])
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		b.add_theme_font_size_override("font_size", 12)
		b.add_theme_color_override("font_color", CYAN if pg == sub_page else (TEXT if MischiefBook.page_open(pg) else GREY))
		b.pressed.connect(_go.bind(pg, phone))
		row.add_child(b)
	list.add_child(row)
	if not MischiefBook.page_open(sub_page):
		list.add_child(phone._label(String(MischiefBook.PAGE_LOCKS.get(sub_page, "")), 15, GREY, true))
	else:
		var lines: Array[Dictionary] = MischiefBook.page_pranks(sub_page)
		if lines.is_empty():
			list.add_child(phone._label(MischiefBook.PAGE_SOON, 14, GREY, true))
		for p: Dictionary in lines:
			list.add_child(_line_row(p, phone))
	_tools(list, phone)
	_emotes(list, phone)
	if note != "":
		list.add_child(phone._label(note, 13, PINK, false))
		note = ""


static func _line_row(p: Dictionary, phone: StoryPhone) -> Control:
	var box := VBoxContainer.new()
	box.name = "Line_" + String(p["id"])
	box.add_theme_constant_override("separation", 1)
	var top := HBoxContainer.new()
	var done: bool = Progress.done("prank", String(p["id"]))
	var t: Label = phone._label(String(p["title"]), 16, CYAN if done else GOLD, true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(t)
	var st: Label = phone._label(T_DONE if done else T_PAY % int(p["pay"]), 14, PINK if done else GREY, done)
	st.name = "Status"
	st.autowrap_mode = TextServer.AUTOWRAP_OFF
	top.add_child(st)
	box.add_child(top)
	box.add_child(phone._label(String(p["line"]), 14, GREY if done else TEXT, false))
	return box


static func _tools(list: VBoxContainer, phone: StoryPhone) -> void:
	list.add_child(phone._label(T_TOOLS, 15, PINK, true))
	for r: Array in TOOL_ROWS:
		var have: bool = Progress.has(String(r[0]))
		list.add_child(phone._label("%s · %s" % [String(r[1]), T_OWNED if have else String(r[2])], 14, CYAN if have else GREY, false))


static func _emotes(list: VBoxContainer, phone: StoryPhone) -> void:
	var rows: Array = EmoteDirector.shop_rows()
	if rows.is_empty():
		return
	list.add_child(phone._label(T_EMOTES, 15, PINK, true))
	for r: Dictionary in rows:
		var id: String = String(r["unlock"])
		var have: bool = EmoteDirector.owned(r)
		var price: int = int(r.get("price", 0))
		if have or price <= 0:
			list.add_child(phone._label("%s · %s" % [String(r["name"]), T_OWNED if have else String(r.get("how", ""))], 14, CYAN if have else GREY, false))
			continue
		var b := Button.new()
		b.name = "Buy_" + id
		b.text = "%s · %s" % [String(r["name"]), T_BUY % price]
		b.focus_mode = Control.FOCUS_NONE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 14)
		b.add_theme_color_override("font_color", GOLD)
		b.pressed.connect(_buy.bind(id, price, String(r["name"]), phone))
		list.add_child(b)


static func _go(pg: String, phone: StoryPhone) -> void:
	sub_page = pg
	if is_instance_valid(phone):
		phone.refresh()


## Buys an emote: Progress.spend, then the unlock. A short wallet leaves a note.
static func buy(id: String, price: int, name: String) -> bool:
	if Progress.has(id):
		return false
	if not Progress.spend(price, "Emote " + name):
		note = T_SHORT
		return false
	Progress.unlock(id)
	return true


static func _buy(id: String, price: int, name: String, phone: StoryPhone) -> void:
	buy(id, price, name)
	if is_instance_valid(phone):
		phone.refresh()
