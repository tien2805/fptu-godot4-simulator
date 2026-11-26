# File: res://scripts/mischief/LiftPanel.gd
# The BE6 lift's floor panel (notebook line "Bấm hết các tầng", spec 9.3): opened by [E] at BE6Site.lift() through
# Interact (PrankDetectors.BamHetTang). Thirty floor buttons, 6 x 5. The mouse clicks a button; [A] / [D] move the cursor,
# [Space] presses the button under it and moves on to the next dark one; [Esc] or [E] closes. The FLOOR_S timer starts at
# the first press: all 30 lit inside it emits all_lit(secs); when it runs out the lights go off and the player may try
# again. While open the player's controls are off and the mouse is free (both given back on close, also when freed).
# Modal: while open it eats every key press ([F] bike, [P] phone, [B] emotes, [G] tools, [E]...) and the middle mouse
# button (the weapon wheel); the prank wheel asks MischiefBook.modal_open(). It closes by itself when must_close() turns
# true (a cinematic, a mission, a bust: set by PrankDetectors.BamHetTang) and then leaves the controls to whoever took them.
# Code-built UI only. `manual` (tests): no _process, drive with advance(dt).
class_name LiftPanel
extends CanvasLayer

signal all_lit(secs: float)
signal floor_pressed(n: int)
signal closed(lit: int)

const FLOORS: int = 30
const COLS: int = 6
const FLOOR_S: float = 6.0
const T_TITLE: String = "THANG MÁY BE6"
const T_HELP: String = "Bấm hết 30 tầng trong 6 giây · [A] [D] chọn, [Space] bấm, [Esc] thoát"
const T_READY: String = "Bấm nút đầu tiên để bắt đầu tính giờ"
const T_LEFT: String = "Còn %.1f giây · %d/30"
const T_OUT: String = "Hết giờ! Đèn tắt hết rồi, bấm lại đi"
const T_ALL: String = "Sáng hết 30 tầng!"
const GOLD := Color("#FFE14D")
const PINK := Color("#FF4FA3")
const CYAN := Color("#3FF2FF")
const DARK := Color(0.10, 0.07, 0.16, 1.0)

var manual: bool = false
var player: Node3D = null
var lit: Array[bool] = []
var cursor: int = 0
var running: bool = false
var left: float = 0.0
var used: float = 0.0
var finished: bool = false
var buttons: Array[Button] = []
var status: Label = null
var _close_left: float = -1.0
var _took_controls: bool = false
var _mouse_was: int = Input.MOUSE_MODE_VISIBLE
var _took_mouse: bool = false
var _style_on: StyleBoxFlat
var _style_off: StyleBoxFlat
var _style_cur: StyleBoxFlat
## true = something else needs the player now (a cinematic, a mission, a bust, the bike): the panel closes and does not
## give the controls back. Empty = never.
var must_close: Callable = Callable()


func _ready() -> void:
	layer = 8
	name = "LiftPanel"
	lit.resize(FLOORS)
	lit.fill(false)
	_build()
	visible = false
	set_process(false)
	set_process_input(false)


func _exit_tree() -> void:
	_give_back()


func is_open() -> bool:
	return visible


func lit_count() -> int:
	return lit.count(true)


## Opens the panel for `p` (the player): controls off, the mouse free, all lights off.
func open(p: Node3D) -> void:
	player = p
	lit.fill(false)
	cursor = 0
	running = false
	finished = false
	left = 0.0
	used = 0.0
	_close_left = -1.0
	visible = true
	if player and "controls_enabled" in player and bool(player.get("controls_enabled")):
		player.set("controls_enabled", false)
		_took_controls = true
	_mouse_was = Input.mouse_mode
	if not manual:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_took_mouse = true
	set_process(not manual)
	set_process_input(true)
	_refresh()


func close() -> void:
	if not visible:
		return
	visible = false
	set_process(false)
	set_process_input(false)
	_give_back(not _held_elsewhere())
	closed.emit(lit_count())


func _held_elsewhere() -> bool:
	return must_close.is_valid() and bool(must_close.call())


## The mouse always; the controls only when `controls` (nobody else holds the player now) and still off.
func _give_back(controls: bool = true) -> void:
	if _took_controls:
		_took_controls = false
		if controls and is_instance_valid(player) and not bool(player.get("controls_enabled")):
			player.set("controls_enabled", true)
	if _took_mouse:
		_took_mouse = false
		Input.mouse_mode = _mouse_was as Input.MouseMode


## Lights floor `i` (0-based); the first press starts the timer. false when closed, lit already or finished.
func press_floor(i: int) -> bool:
	if not visible or finished or i < 0 or i >= FLOORS or lit[i]:
		return false
	if not running:
		running = true
		left = FLOOR_S
		used = 0.0
	lit[i] = true
	floor_pressed.emit(i + 1)
	if lit_count() >= FLOORS:
		finished = true
		running = false
		_close_left = 0.8
		all_lit.emit(used)
	else:
		cursor = _next_dark(i)
	_refresh()
	return true


func move_cursor(step: int) -> void:
	cursor = posmod(cursor + step, FLOORS)
	_refresh()


func _next_dark(from: int) -> int:
	for k: int in range(1, FLOORS + 1):
		var j: int = (from + k) % FLOORS
		if not lit[j]:
			return j
	return from


func _process(delta: float) -> void:
	advance(delta)


func advance(dt: float) -> void:
	if _held_elsewhere():
		close()
		return
	if _close_left >= 0.0:
		_close_left -= dt
		if _close_left < 0.0:
			close()
		return
	if not running:
		return
	left -= dt
	used += dt
	if left <= 0.0:
		running = false
		lit.fill(false)
		cursor = 0
		_refresh()
		status.text = T_OUT
		return
	status.text = T_LEFT % [left, lit_count()]


## true for an event the open panel keeps from the roam: every key press (and its echoes) and the middle mouse button.
## The left button is not eaten (the floor buttons are Controls).
func eats(event: InputEvent) -> bool:
	if not visible:
		return false
	if event is InputEventKey:
		return (event as InputEventKey).pressed or (event as InputEventKey).echo
	if event is InputEventMouseButton:
		return (event as InputEventMouseButton).button_index == MOUSE_BUTTON_MIDDLE
	return false


func _input(event: InputEvent) -> void:
	if not eats(event):
		return
	get_viewport().set_input_as_handled()      # modal: [F] [P] [B] [G] and the weapon wheel stay off while it is open
	if not (event is InputEventKey):
		return
	var k: InputEventKey = event
	if k.echo:
		return
	match k.physical_keycode:
		KEY_A, KEY_LEFT:
			move_cursor(-1)
		KEY_D, KEY_RIGHT:
			move_cursor(1)
		KEY_W, KEY_UP:
			move_cursor(COLS)   # up = a higher floor
		KEY_S, KEY_DOWN:
			move_cursor(-COLS)
		KEY_SPACE, KEY_ENTER:
			press_floor(cursor)
		KEY_ESCAPE, KEY_E:
			close()


func _box(bg: Color, border: Color, w: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(w)
	s.set_corner_radius_all(30)
	return s


func _build() -> void:
	var holder := Control.new()
	holder.name = "Holder"
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.55, 0.57, 0.62, 0.97)        # brushed steel
	sb.border_color = Color(0.28, 0.29, 0.33)
	sb.set_border_width_all(6)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 28.0
	sb.content_margin_right = 28.0
	sb.content_margin_top = 16.0
	sb.content_margin_bottom = 18.0
	panel.add_theme_stylebox_override("panel", sb)
	holder.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	col.add_child(_label(T_TITLE, 26, Color("#1B0F33")))
	col.add_child(_label(T_HELP, 15, Color("#2A2140")))
	var grid := GridContainer.new()
	grid.name = "Floors"
	grid.columns = COLS
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	col.add_child(grid)
	_style_off = _box(DARK, Color(0.75, 0.76, 0.8), 3)
	_style_on = _box(Color(1.0, 0.86, 0.3), Color(1.0, 0.97, 0.75), 4)
	_style_cur = _box(DARK, PINK, 5)
	# the top floor first, like a real panel: rows 30..25, 24..19 ...
	for r: int in FLOORS / COLS:
		for c: int in COLS:
			var n: int = FLOORS - r * COLS - (COLS - 1 - c)
			var b := Button.new()
			b.name = "Floor_%d" % n
			b.text = str(n)
			b.custom_minimum_size = Vector2(60.0, 60.0)
			b.focus_mode = Control.FOCUS_NONE
			b.add_theme_font_size_override("font_size", 22)
			b.pressed.connect(press_floor.bind(n - 1))
			grid.add_child(b)
	buttons.resize(FLOORS)
	for b: Node in grid.get_children():
		buttons[int(String(b.name).trim_prefix("Floor_")) - 1] = b as Button
	status = _label(T_READY, 18, Color("#1B0F33"))
	status.name = "Status"
	col.add_child(status)


func _label(text: String, size: int, c: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _refresh() -> void:
	for i: int in buttons.size():
		var b: Button = buttons[i]
		if b == null:
			continue
		var st: StyleBoxFlat = _style_on if lit[i] else (_style_cur if i == cursor else _style_off)
		for k: String in ["normal", "hover", "pressed", "disabled"]:
			b.add_theme_stylebox_override(k, st)
		var fc: Color = Color("#3A2400") if lit[i] else (GOLD if i == cursor else Color(0.85, 0.86, 0.9))
		for k2: String in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(k2, fc)
	if status:
		if finished:
			status.text = T_ALL
		elif running:
			status.text = T_LEFT % [left, lit_count()]
		else:
			status.text = T_READY


## A code-built wall post for an [E] spot: "lift" (a steel call plate with an up arrow button on a pillar) or "intercom"
## (a dark keypad box with a small screen and a bell button). Origin on the ground; about 1.3 m tall.
static func build_post(kind: String) -> Node3D:
	var root := Node3D.new()
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.62, 0.64, 0.68)
	steel.metallic = 0.7
	steel.roughness = 0.35
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.12, 0.12, 0.15)
	dark.roughness = 0.6
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color("#FFE14D") if kind == "lift" else Color("#3FF2FF")
	glow.emission_enabled = true
	glow.emission = glow.albedo_color
	glow.emission_energy_multiplier = 1.6
	_part(root, Vector3(0.12, 1.0, 0.12), Vector3(0.0, 0.5, 0.0), steel if kind == "lift" else dark)
	if kind == "lift":
		_part(root, Vector3(0.34, 0.52, 0.06), Vector3(0.0, 1.22, 0.0), steel)
		_part(root, Vector3(0.12, 0.12, 0.03), Vector3(0.0, 1.30, -0.045), glow)
		_part(root, Vector3(0.12, 0.12, 0.03), Vector3(0.0, 1.12, -0.045), dark)
	else:
		_part(root, Vector3(0.26, 0.38, 0.08), Vector3(0.0, 1.18, 0.0), dark)
		_part(root, Vector3(0.18, 0.08, 0.02), Vector3(0.0, 1.30, -0.05), glow)
		_part(root, Vector3(0.07, 0.07, 0.03), Vector3(0.0, 1.10, -0.05), steel)
	return root


static func _part(root: Node3D, size: Vector3, pos: Vector3, mat: StandardMaterial3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi
