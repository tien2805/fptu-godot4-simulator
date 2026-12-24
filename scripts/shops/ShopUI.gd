# File: res://scripts/shops/ShopUI.gd
# The one shop panel (Wave 9 stream shops, spec 2026-11-17-waves-8-9-master-design.md section 12.0), in the style of the
# Màn 5 shop: the list on the left, the name, the description and the price on the right, the keys at the bottom
# ("[Enter] Mua   [Esc] Thôi"), arrows or W / S or the mouse. It blocks the player's controls (and the bike's), keeps the
# mouse visible, does not pause the world, and eats every key while open so FreeRoam does not see them.
# The rows come from a provider (ShopHost): rows_fn() -> Array[Dictionary] of
#   {"title": String, "right": String (the price or "Đã có"), "desc": String, "price": String, "dim": bool,
#    "actions": [{"key": "enter" | "tab", "label": String, "fn": Callable -> String ("" = done, else why not)}]}
# and are rebuilt after every action. A refused action shakes the panel and shows its reason ("Không đủ Cóc Vàng").
# closes_fn() -> String: checked at 4 Hz; a non-empty reason closes the panel and is flashed on the roam.
#
# The purchase rules (static, so tests drive them without a panel): price(base, kind) applies Perks.mul("stall_price")
# or "garage_price"; writable() is the profile check of the emote shop (NotebookPage.writable) plus the write test seam;
# kept(id) reads the profile back from disk after an unlock. Every purchase checks the wallet, then that the profile can
# be saved, then unlocks (or eats), and spends last: a failed write costs nothing.
# No autoload identifiers here (class_name scripts compile before the autoloads in tests).
class_name ShopUI
extends CanvasLayer

signal closed

const T_HINT: String = "[Enter] Mua   [Esc] Thôi"
const T_HINT_TAB: String = "[Enter] %s   [Tab] %s   [Esc] Thôi"
const T_HINT_ONE: String = "[Enter] %s   [Esc] Thôi"
const T_SHORT: String = "Không đủ Cóc Vàng"
const T_WANTED: String = "Đang bị truy nã, chủ quán đóng cửa rồi!"
const T_NOSAVE: String = "Hồ sơ chưa lưu được, chưa mua"
const T_WALLET: String = "Ví: %s Cóc Vàng"
const T_PRICE: String = "%s Cóc Vàng"
const T_EMPTY: String = "Chưa có gì để chọn."
const PINK := Color("#FF4FA3")
const CYAN := Color("#3FF2FF")
const GOLD := Color("#FFE14D")
const TEXT := Color("#F4F1FF")
const MUTED := Color("#B8A9D9")
const INK := Color("#1B0F33")
const BG := Color(0.08, 0.04, 0.16, 0.94)
const CHECK_S: float = 0.25
const SHAKE_PX: float = 10.0

var title: String = ""
var subtitle: String = ""
var rows_fn: Callable
var closes_fn: Callable
var roam: Node = null
var rows: Array[Dictionary] = []
var sel: int = 0
var note: String = ""
var shakes: int = 0                    # tests: how many refusals shook the panel
var last_result: String = ""           # tests: what the last action returned

var panel: PanelContainer
var list_box: VBoxContainer
var name_label: Label
var desc_label: Label
var price_label: Label
var note_label: Label
var wallet_label: Label
var hint_label: Label
var action_box: HBoxContainer
var _check_t: float = 0.0
var _open: bool = false
var _controls_was: bool = true
var _bike_lock_was: bool = false
var _mouse_was: int = Input.MOUSE_MODE_VISIBLE
var _shake_tw: Tween


# ---------------------------------------------------------------------------
# The purchase rules
# ---------------------------------------------------------------------------
## The price after the discounts: kind "stall" (street food) or "garage". Never below 1 for a priced item.
static func price(base: int, kind: String) -> int:
	if base <= 0:
		return 0
	var key: String = ShopData.GARAGE_PRICE_KEY if kind == "garage" else ShopData.STALL_PRICE_KEY
	return maxi(1, int(round(float(base) * Perks.mul(key))))


## Tests only: writable() says yes even with Progress.fail_writes on, so a write that fails after the check (a file
## locked by a sync client, a full disk) runs the rollback path.
static var assume_writable: bool = false


## The profile is kept on disk (not the guard's memory run, not a locked, unsaved or newer file, no failed-write test).
static func writable() -> bool:
	if assume_writable:
		return true
	return not Progress.fail_writes and not Progress.guarded() \
		and Progress.load_now() in ["ok", "recovered", "missing", "corrupt"]


## A one-time purchase (w11-shops2: outfits, toys, the room's things): the wallet, a profile that can be saved, the unlock
## read back from the file, then the spend. "" = bought, else why not (nothing spent, nothing unlocked).
static func buy_once(id: String, p: int, reason: String) -> String:
	if Progress.wallet() < p:
		return T_SHORT
	if not writable():
		return T_NOSAVE
	if not Progress.unlock(id) or not kept(id):
		undo_unlock(id)
		return T_NOSAVE
	Progress.spend(p, reason)
	return ""


## Undoes an unlock that did not reach the disk: Progress.unlock keeps the key in memory when its write fails, and the
## next good write of anything would save it for free. Progress has no lock(): the key goes from its ConfigFile, then
## one more write (best effort) so the disk agrees.
static func undo_unlock(id: String) -> void:
	var cfg: ConfigFile = Progress._data()
	if cfg != null and cfg.has_section_key("unlock", id):
		cfg.erase_section_key("unlock", id)
		Progress._write()
		Progress._emit("", [])


## true when the profile on disk holds the unlock (read back after the write).
static func kept(id: String) -> bool:
	if not writable():
		return false
	var r: Dictionary = SaveFile.read(Progress.path, Progress.judge)
	var cfg: Variant = r.get("cfg")
	if not (cfg is ConfigFile):
		return false
	var v: Variant = (cfg as ConfigFile).get_value("unlock", id, false)
	return v is bool and v


## A wanted player is refused at the counter ("" = served).
static func wanted_refusal(r: Node) -> String:
	if r == null or not is_instance_valid(r):
		return ""
	var w: Variant = r.get("wanted")
	if w is Object and is_instance_valid(w) and (int(w.get("stars")) > 0 or String(w.get("state")) != "free"):
		return T_WANTED
	return ""


# ---------------------------------------------------------------------------
# The panel
# ---------------------------------------------------------------------------
func _init() -> void:
	name = "ShopUI"
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()


func _build() -> void:
	var root := Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	panel = PanelContainer.new()
	panel.name = "Panel"
	var sb := StyleBoxFlat.new()
	sb.bg_color = BG
	sb.border_color = PINK
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 14
	sb.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = Vector2(760.0, 420.0)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	root.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var t: Label = _label("", 22, PINK)
	t.name = "Title"
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	wallet_label = _label("", 15, GOLD)
	wallet_label.name = "Wallet"
	wallet_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	head.add_child(wallet_label)
	var sub: Label = _label("", 13, MUTED)
	sub.name = "Subtitle"
	v.add_child(sub)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 16)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(body)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(330.0, 300.0)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(sc)
	list_box = VBoxContainer.new()
	list_box.name = "List"
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_box.add_theme_constant_override("separation", 3)
	sc.add_child(list_box)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 8)
	body.add_child(right)
	name_label = _label("", 19, GOLD)
	name_label.name = "ItemName"
	right.add_child(name_label)
	desc_label = _label("", 14, TEXT)
	desc_label.name = "ItemDesc"
	right.add_child(desc_label)
	price_label = _label("", 16, CYAN)
	price_label.name = "ItemPrice"
	right.add_child(price_label)
	action_box = HBoxContainer.new()
	action_box.add_theme_constant_override("separation", 8)
	right.add_child(action_box)
	note_label = _label("", 14, PINK)
	note_label.name = "Note"
	right.add_child(note_label)
	hint_label = _label(T_HINT, 13, MUTED)
	hint_label.name = "Hint"
	v.add_child(hint_label)


func _label(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", 3 if size >= 18 else 2)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func is_open() -> bool:
	return _open


## Opens the panel for the roam (blocks its player and bike). false when a reason refuses it at once.
func open(r: Node, head: String, sub: String, rows_provider: Callable, closes_provider: Callable = Callable()) -> bool:
	roam = r
	title = head
	subtitle = sub
	rows_fn = rows_provider
	closes_fn = closes_provider
	if closes_fn.is_valid():
		var why: String = String(closes_fn.call())
		if why != "":
			_flash(why)
			return false
	note = ""
	sel = 0
	_open = true
	visible = true
	var pl: Object = _player()
	if pl != null:
		_controls_was = bool(pl.get("controls_enabled"))
		pl.set("controls_enabled", false)
	var bk: Object = _bike()
	if bk != null and bool(r.get("mounted")):
		_bike_lock_was = bool(bk.get("is_controls_locked"))
		bk.set("is_controls_locked", true)
	_mouse_was = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	(panel.find_child("Title", true, false) as Label).text = title
	(panel.find_child("Subtitle", true, false) as Label).text = subtitle
	refresh()
	return true


func close() -> void:
	if not _open:
		return
	_open = false
	visible = false
	var pl: Object = _player()
	if pl != null:
		var on: bool = _controls_was if roam == null or not is_instance_valid(roam) else not bool(roam.get("mounted"))
		pl.set("controls_enabled", on)
	var bk: Object = _bike()
	if bk != null and roam != null and is_instance_valid(roam) and bool(roam.get("mounted")):
		bk.set("is_controls_locked", _bike_lock_was)
	if _mouse_was == Input.MOUSE_MODE_CAPTURED and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()


func _player() -> Object:
	if roam == null or not is_instance_valid(roam):
		return null
	var p: Variant = roam.get("player")
	return p if p is Object and is_instance_valid(p) else null


func _bike() -> Object:
	if roam == null or not is_instance_valid(roam):
		return null
	var b: Variant = roam.get("bike")
	return b if b is Object and is_instance_valid(b) else null


func _flash(text: String) -> void:
	if roam != null and is_instance_valid(roam) and roam.has_method("flash_hint"):
		roam.call("flash_hint", text)


## Rebuilds the rows from the provider and redraws the list and the right side.
func refresh() -> void:
	rows.clear()
	if rows_fn.is_valid():
		for r: Variant in rows_fn.call():
			if r is Dictionary:
				rows.append(r)
	sel = clampi(sel, 0, maxi(0, rows.size() - 1))
	wallet_label.text = T_WALLET % ShopData.money(Progress.wallet())
	for c: Node in list_box.get_children():
		list_box.remove_child(c)
		c.queue_free()
	for i: int in rows.size():
		var b := Button.new()
		b.name = "Row_%d" % i
		b.focus_mode = Control.FOCUS_NONE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		var right: String = String(rows[i].get("right", ""))
		b.text = String(rows[i].get("title", "")) + (("  ·  " + right) if right != "" else "")
		b.add_theme_font_size_override("font_size", 15)
		var col: Color = MUTED if bool(rows[i].get("dim", false)) else TEXT
		if i == sel:
			col = GOLD
		b.add_theme_color_override("font_color", col)
		b.add_theme_color_override("font_hover_color", GOLD)
		b.pressed.connect(_pick.bind(i))
		list_box.add_child(b)
	_show_sel()
	_scroll_to_sel.call_deferred()


## Keeps the selected row in view (w11-shops2: the clothes and the online market have long lists).
func _scroll_to_sel() -> void:
	if not _open or sel >= list_box.get_child_count():
		return
	(list_box.get_parent() as ScrollContainer).ensure_control_visible(list_box.get_child(sel) as Control)


func _pick(i: int) -> void:
	if i == sel:
		run_action("enter")
		return
	sel = i
	refresh()


func _show_sel() -> void:
	for c: Node in action_box.get_children():
		action_box.remove_child(c)
		c.queue_free()
	note_label.text = note
	if rows.is_empty():
		name_label.text = T_EMPTY
		desc_label.text = ""
		price_label.text = ""
		hint_label.text = "[Esc] Thôi"
		return
	var r: Dictionary = rows[sel]
	name_label.text = String(r.get("title", ""))
	desc_label.text = String(r.get("desc", ""))
	price_label.text = String(r.get("price", ""))
	var acts: Array = r.get("actions", [])
	var labels: Dictionary = {}
	for a: Variant in acts:
		var ad: Dictionary = a
		labels[String(ad["key"])] = String(ad["label"])
		var b := Button.new()
		b.name = "Act_" + String(ad["key"])
		b.text = String(ad["label"])
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 15)
		b.add_theme_color_override("font_color", GOLD)
		b.pressed.connect(run_action.bind(String(ad["key"])))
		action_box.add_child(b)
	if labels.has("enter") and labels.has("tab"):
		hint_label.text = T_HINT_TAB % [labels["enter"], labels["tab"]]
	elif labels.has("enter"):
		hint_label.text = T_HINT_ONE % labels["enter"]
	else:
		hint_label.text = "[Esc] Thôi"


## Runs the selected row's action for key ("enter" / "tab"). Returns what it returned ("" = done).
func run_action(key: String) -> String:
	if rows.is_empty():
		return "none"
	for a: Variant in rows[sel].get("actions", []):
		var ad: Dictionary = a
		if String(ad["key"]) != key:
			continue
		var fn: Callable = ad["fn"]
		var res: String = String(fn.call()) if fn.is_valid() else "none"
		last_result = res
		if not _open:
			return res               # the action closed the panel (a bus ride)
		if res == "":
			note = String(ad.get("done", ""))
			ShopSfx.play_ui(self, "cash")
		else:
			note = res
			_shake()
		refresh()
		return res
	return "none"


func move(step: int) -> void:
	if rows.is_empty():
		return
	sel = posmod(sel + step, rows.size())
	note = ""
	refresh()


func _shake() -> void:
	shakes += 1
	ShopSfx.play_ui(self, "refuse")
	if not is_inside_tree():
		return
	if _shake_tw and _shake_tw.is_valid():
		_shake_tw.kill()
	if not panel.has_meta("x0"):
		panel.set_meta("x0", panel.position.x)
	var x0: float = float(panel.get_meta("x0"))
	_shake_tw = create_tween()
	for k: int in 4:
		_shake_tw.tween_property(panel, "position:x", x0 + (SHAKE_PX if k % 2 == 0 else -SHAKE_PX), 0.04)
	_shake_tw.tween_property(panel, "position:x", x0, 0.04)


func _input(event: InputEvent) -> void:
	if not _open:
		return
	if event is InputEventKey:
		var k: InputEventKey = event
		get_viewport().set_input_as_handled()
		if not k.pressed or k.echo and k.keycode not in [KEY_UP, KEY_DOWN, KEY_W, KEY_S]:
			return
		match k.keycode:
			KEY_UP, KEY_W:
				move(-1)
			KEY_DOWN, KEY_S:
				move(1)
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				run_action("enter")
			KEY_TAB:
				run_action("tab")
			KEY_ESCAPE, KEY_BACKSPACE, KEY_E:
				close()
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			return                   # the list scrolls
		if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			get_viewport().set_input_as_handled()
			close()


func _process(delta: float) -> void:
	if not _open:
		return
	_check_t -= delta
	if _check_t > 0.0:
		return
	_check_t = CHECK_S
	if roam == null or not is_instance_valid(roam):
		close()
		return
	if closes_fn.is_valid():
		var why: String = String(closes_fn.call())
		if why != "":
			close()
			_flash(why)
