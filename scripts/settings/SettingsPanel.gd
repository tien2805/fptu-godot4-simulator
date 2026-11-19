# File: res://scripts/settings/SettingsPanel.gd
# The one settings panel of the game (Wave 7, stream system): four tabs, built once here and shown by both the main menu
# (MainMenu settings modal) and the pause menu (StageManager). Every control applies at once and saves through GameFX.
#   Hiển thị    quality tier, fullscreen, fill the screen (aspect), frame cap, V-Sync, 3D render scale, art style, rim light
#   Âm thanh    the four bus volumes
#   Điều khiển  mouse sensitivity, invert Y, the weapon wheel key, then the key guide (the rows passed to build())
#   Lối chơi    Chế độ Dễ, Giảm hù dọa, Hù dọa ngẫu nhiên, camera shake strength, flash strength
# Use:  var p := SettingsPanel.new(); p.build(StageManager.CONTROLS_GUIDE); parent.add_child(p); p.sync() when it is shown.
# The pages scroll inside a fixed height (PAGE_H), so the panel has one size whatever the tab: it never grows past the
# screen. Node names other code and the tests look up: QualityButton0..2, FullscreenCheck, AspectCheck, FrameCapOption,
# VSyncCheck, RenderScaleSlider, ArtStyleOption, ArtStyleHint, RimLightCheck, MouseSensSlider, InvertYCheck,
# WheelKeyOption, EasyModeCheck, ReduceScaresCheck, RandomScaresCheck, ShakeSlider, FlashSlider, Tab_<id>, Page_<id>.
# The GameFX identifier is not used (class_name scripts may compile before the autoloads): the autoload is found through
# the tree and its statics through the preloaded script.
class_name SettingsPanel
extends VBoxContainer

const GFX: Script = preload("res://scripts/GameFX.gd")
const TABS: Array = [["display", "HIỂN THỊ"], ["audio", "ÂM THANH"], ["controls", "ĐIỀU KHIỂN"], ["gameplay", "LỐI CHƠI"]]
const PAGE_H: float = 340.0
const PANEL_W: float = 720.0
const LABEL_W: float = 210.0
## A check row is as wide as the label column plus the switch, so the switch sits where the other rows' controls start.
const CHECK_W: float = LABEL_W + 12.0 + 44.0
const TEXT := Color("#DFE6E9")
const HINT := Color("#A79FC0")
const VALUE := Color("#F1C40F")

signal quality_changed(q: int)

var fx: Node = null
var current: String = "display"
var quality_buttons: Array[Button] = []
## The scroll of the Điều khiển page (the key guide lives in it).
var guide_scroll: ScrollContainer = null
var _tabs: Dictionary = {}
var _pages: Dictionary = {}
var _syncs: Array[Callable] = []
var _built: bool = false


static func _autoload() -> Node:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("GameFX") if tree and tree.root else null


## Builds the tabs and pages. guide: rows [title, keys] for the key list under Điều khiển (may be empty).
func build(guide: Array = []) -> void:
	if _built:
		return
	_built = true
	fx = _autoload()
	custom_minimum_size = Vector2(PANEL_W, 0.0)
	add_theme_constant_override("separation", 10)
	var bar := HBoxContainer.new()
	bar.name = "Tabs"
	bar.add_theme_constant_override("separation", 6)
	add_child(bar)
	for t: Array in TABS:
		var id: String = String(t[0])
		var b := Button.new()
		b.name = "Tab_" + id
		b.text = String(t[1])
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_ALL
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0.0, 38.0)
		b.add_theme_font_size_override("font_size", 15)
		b.pressed.connect(show_tab.bind(id))
		bar.add_child(b)
		_tabs[id] = b
		var scroll := ScrollContainer.new()
		scroll.name = "Page_" + id
		scroll.custom_minimum_size = Vector2(0.0, PAGE_H)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.visible = false
		add_child(scroll)
		var page := VBoxContainer.new()
		page.name = "Rows"
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		page.add_theme_constant_override("separation", 7)
		scroll.add_child(page)
		_pages[id] = scroll
		match id:
			"display": _build_display(page)
			"audio": build_audio_rows(fx, page)
			"controls": _build_controls(page, guide)
			"gameplay": _build_gameplay(page)
	guide_scroll = _pages["controls"]
	if fx:
		fx.connect("art_style_changed", _on_art_style_changed)
		fx.connect("option_changed", _on_option_changed)
	show_tab(current)


func show_tab(id: String) -> void:
	if not _pages.has(id):
		return
	current = id
	for k: String in _pages.keys():
		(_pages[k] as Control).visible = k == id
		var b: Button = _tabs[k]
		b.set_pressed_no_signal(k == id)
		_style_tab(b, k == id)


## The visible page's scroll (tests: it must stay inside the screen).
func page(id: String = "") -> ScrollContainer:
	return _pages.get(id if id != "" else current) as ScrollContainer


## Brings every control in line with the current settings without emitting (call when the panel is shown).
func sync() -> void:
	if fx == null:
		fx = _autoload()
	if fx == null:
		return
	for c: Callable in _syncs:
		c.call()
	fx.call("sync_style_settings", self)
	refresh_quality()
	for k: String in _tabs.keys():
		_style_tab(_tabs[k], k == current)


func _on_art_style_changed(_style: String) -> void:
	sync()


func _on_option_changed(_name: String) -> void:
	for c: Callable in _syncs:
		c.call()


# ---------------------------------------------------------------------------
# Pages
# ---------------------------------------------------------------------------
func _build_display(page: VBoxContainer) -> void:
	var qrow := HBoxContainer.new()
	qrow.name = "QualityRow"
	qrow.alignment = BoxContainer.ALIGNMENT_CENTER
	qrow.add_theme_constant_override("separation", 8)
	page.add_child(qrow)
	quality_buttons.clear()
	for q: int in range(3):
		var b := Button.new()
		b.name = "QualityButton%d" % q
		b.focus_mode = Control.FOCUS_ALL
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0.0, 54.0)
		b.add_theme_font_size_override("font_size", 13)
		b.pressed.connect(set_quality.bind(q))
		qrow.add_child(b)
		quality_buttons.append(b)
	_check_row(page, "FullscreenCheck", "Toàn màn hình", "",
		func() -> bool: return bool(fx.get("fullscreen")),
		func(on: bool) -> void: fx.call("set_fullscreen", on))
	_check_row(page, "AspectCheck", "Lấp đầy màn hình", "bỏ viền đen trên màn 16:10 và màn siêu rộng",
		func() -> bool: return bool(fx.get("aspect_expand")),
		func(on: bool) -> void: fx.call("set_option", "aspect_expand", on))
	var caps: Array = []
	for c: int in GFX.FRAME_CAPS:
		caps.append(["Không giới hạn" if c == 0 else ("%d khung hình / giây" % c), c])
	var cap_opt: OptionButton = _option_row(page, "FrameCapOption", "Giới hạn khung hình", caps, FRAME_CAP_HINT,
		func() -> Variant: return int(fx.get("frame_cap")),
		func(v: Variant) -> void: fx.call("set_option", "frame_cap", int(v)))
	var cap_hint: Label = cap_opt.get_parent().get_node_or_null("FrameCapOptionHint") as Label
	if cap_hint and fx:
		var show_cap: Callable = func() -> void: cap_hint.text = frame_cap_hint(screen_hz(), int(fx.get("frame_cap")))
		show_cap.call()
		_syncs.append(show_cap)
	_check_row(page, "VSyncCheck", "V-Sync", "chống xé hình",
		func() -> bool: return bool(fx.get("vsync")),
		func(on: bool) -> void: fx.call("set_option", "vsync", on))
	_slider_row(page, "RenderScaleSlider", "Độ phân giải 3D", GFX.RENDER_SCALE_MIN, 1.0, 0.05, "giảm để nhẹ máy, chữ và HUD vẫn nét",
		func() -> float: return float(fx.get("render_scale")),
		func(v: float, keep: bool) -> void: fx.call("set_option", "render_scale", v, keep))
	build_style_rows(fx, page)


func _build_controls(page: VBoxContainer, guide: Array) -> void:
	_slider_row(page, "MouseSensSlider", "Độ nhạy chuột", UserPrefs.SENS_MIN, UserPrefs.SENS_MAX, 0.05, "",
		func() -> float: return UserPrefs.mouse_sens,
		func(v: float, keep: bool) -> void: fx.call("set_option", "mouse_sens", v, keep))
	_check_row(page, "InvertYCheck", "Đảo trục dọc", "kéo chuột xuống để nhìn lên",
		func() -> bool: return UserPrefs.invert_y,
		func(on: bool) -> void: fx.call("set_option", "invert_y", on))
	var keys: Array = []
	for row: Array in UserPrefs.WHEEL_KEYS:
		keys.append([String(row[1]), int(row[0])])
	_option_row(page, "WheelKeyOption", "Phím vòng vũ khí", keys, "giữ phím để mở vòng, chuột giữa vẫn dùng được",
		func() -> Variant: return int(UserPrefs.wheel_key),
		func(v: Variant) -> void: fx.call("set_option", "wheel_key", int(v)))
	if guide.is_empty():
		return
	page.add_child(HSeparator.new())
	var head: Label = GFX.make_label("PHÍM ĐIỀU KHIỂN", 15, VALUE, HORIZONTAL_ALIGNMENT_LEFT)
	head.name = "GuideHeading"
	page.add_child(head)
	for ln: Array in guide:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		page.add_child(row)
		var k: Label = GFX.make_label(String(ln[0]), 12, VALUE, HORIZONTAL_ALIGNMENT_LEFT)
		k.custom_minimum_size = Vector2(150.0, 0.0)
		k.autowrap_mode = TextServer.AUTOWRAP_OFF
		k.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(k)
		var d: Label = GFX.make_label(String(ln[1]), 12, TEXT, HORIZONTAL_ALIGNMENT_LEFT)
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(d)


func _build_gameplay(page: VBoxContainer) -> void:
	build_story_rows(fx, page)
	_slider_row(page, "ShakeSlider", "Rung màn hình", 0.0, 1.0, 0.05, "0% = tắt hẳn rung và giật camera, trừ cảnh phim",
		func() -> float: return UserPrefs.shake,
		func(v: float, keep: bool) -> void: fx.call("set_option", "shake", v, keep))
	_slider_row(page, "FlashSlider", "Chớp sáng", 0.0, 1.0, 0.05, "0% = tắt hẳn chớp sáng toàn màn hình",
		func() -> float: return UserPrefs.flash,
		func(v: float, keep: bool) -> void: fx.call("set_option", "flash", v, keep))


# ---------------------------------------------------------------------------
# Quality tier
# ---------------------------------------------------------------------------
## Sets the quality tier, re-applies the open scene's lighting preset and refreshes the buttons.
func set_quality(q: int) -> void:
	if fx == null:
		return
	fx.call("set_visual_quality", q)
	var tree: SceneTree = get_tree() if is_inside_tree() else Engine.get_main_loop() as SceneTree
	var cs: Node = tree.current_scene if tree else null
	if cs:
		GFX.upgrade_scene_visuals(cs, String(cs.get_meta("visual_preset", "morning")))
	refresh_quality()
	fx.call("play_ui", "pop", -6.0)
	quality_changed.emit(q)


func refresh_quality() -> void:
	if fx == null:
		return
	var vice: bool = GFX.is_vice_ui()
	for q: int in range(quality_buttons.size()):
		var b: Button = quality_buttons[q]
		var cap: PackedStringArray = fx.call("quality_caption", q)
		b.text = "%s\n%s" % [cap[0], cap[1]]
		var active: bool = q == int(fx.get("visual_quality"))
		b.add_theme_color_override("font_color", VALUE if active else Color("#F4F5F6"))
		b.add_theme_color_override("font_hover_color", VALUE)
		b.add_theme_color_override("font_focus_color", VALUE)
		var border: Color = VALUE if active else (Color(GFX.VICE_PINK, 0.45) if vice else Color(0.18, 0.8, 0.44, 0.45))
		var bg: Color = Color(0.12, 0.1, 0.03, 0.96) if active else Color(0.05, 0.07, 0.12, 0.86)
		b.add_theme_stylebox_override("normal", GFX.make_panel_style(border, bg, 10))
		b.add_theme_stylebox_override("hover", GFX.make_panel_style(VALUE, Color(0.1, 0.12, 0.2, 0.96), 10))
		b.add_theme_stylebox_override("focus", GFX.make_panel_style(VALUE, Color(0.1, 0.12, 0.2, 0.0), 10))
		b.add_theme_stylebox_override("pressed", GFX.make_panel_style(VALUE, Color(0.18, 0.1, 0.03, 0.98), 10))


# ---------------------------------------------------------------------------
# Rows
# ---------------------------------------------------------------------------
func _tick(pitch: float = 1.3) -> void:
	if fx:
		fx.call("play_ui", "tick", -10.0, pitch)


## A CheckButton with its own grey hint to the right. getter -> bool; setter(on).
func _check_row(page: Control, node_name: String, text: String, hint: String, getter: Callable, setter: Callable) -> CheckButton:
	var cb: CheckButton = check_row(fx, page, node_name, text, hint)
	cb.set_pressed_no_signal(bool(getter.call()) if fx else false)
	cb.toggled.connect(func(on: bool) -> void:
		setter.call(on)
		_tick())
	_syncs.append(func() -> void: cb.set_pressed_no_signal(bool(getter.call())))
	return cb


## Label, slider, the value in percent, hint. getter -> float; setter(v, keep): keep = write settings.cfg now. A mouse
## drag applies every step at once but writes the file once, on drag_ended (a drag used to write it on every step);
## a key press or a wheel step writes at once.
func _slider_row(page: Control, node_name: String, text: String, lo: float, hi: float, step: float, hint: String, getter: Callable, setter: Callable) -> HSlider:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	page.add_child(row)
	row.add_child(_row_label(text))
	var slider := HSlider.new()
	slider.name = node_name
	slider.min_value = lo
	slider.max_value = hi
	slider.step = step
	slider.custom_minimum_size = Vector2(190.0, 24.0)
	slider.focus_mode = Control.FOCUS_ALL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)
	var pct: Label = GFX.make_label("", 14, VALUE, HORIZONTAL_ALIGNMENT_RIGHT)
	pct.autowrap_mode = TextServer.AUTOWRAP_OFF
	pct.custom_minimum_size = Vector2(52.0, 0.0)
	row.add_child(pct)
	if hint != "":
		row.add_child(_hint_label(hint))
	var show: Callable = func(v: float) -> void: pct.text = "%d%%" % int(round(v * 100.0))
	slider.set_value_no_signal(float(getter.call()) if fx else hi)
	show.call(slider.value)
	var drag: Array[bool] = [false]
	slider.drag_started.connect(func() -> void: drag[0] = true)
	slider.drag_ended.connect(func(changed: bool) -> void:
		drag[0] = false
		if changed:
			setter.call(slider.value, true))
	slider.value_changed.connect(func(v: float) -> void:
		setter.call(v, not drag[0])
		show.call(v)
		_tick(1.0 + (v - lo) / maxf(hi - lo, 0.001) * 0.5))
	_syncs.append(func() -> void:
		slider.set_value_no_signal(float(getter.call()))
		show.call(slider.value))
	return slider


## Label, OptionButton over items [[text, value], ...], hint. getter -> value; setter(value).
func _option_row(page: Control, node_name: String, text: String, items: Array, hint: String, getter: Callable, setter: Callable) -> OptionButton:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	page.add_child(row)
	row.add_child(_row_label(text))
	var opt := OptionButton.new()
	opt.name = node_name
	for i: int in range(items.size()):
		opt.add_item(String(items[i][0]), i)
		opt.set_item_metadata(i, items[i][1])
	opt.custom_minimum_size = Vector2(190.0, 30.0)
	opt.add_theme_font_size_override("font_size", 14)
	opt.focus_mode = Control.FOCUS_ALL
	row.add_child(opt)
	if hint != "":
		var h: Label = _hint_label(hint)
		h.name = node_name + "Hint"
		row.add_child(h)
	var pick: Callable = func() -> void:
		var v: Variant = getter.call()
		for i2: int in range(opt.item_count):
			if opt.get_item_metadata(i2) == v:
				opt.select(i2)
				return
	if fx:
		pick.call()
	opt.item_selected.connect(func(idx: int) -> void:
		setter.call(opt.get_item_metadata(idx))
		if fx:
			fx.call("play_ui", "pop", -6.0))
	_syncs.append(pick)
	return opt


## The frame cap's hint. The default; or, when the screen's refresh rate is known and the cap does not divide it
## evenly (60 on a 144 Hz screen), one honest line: some frames stay up longer than others, the motion is a little
## uneven, and what to pick instead. Only words: the default cap stays 60 and nothing is changed for the player.
const FRAME_CAP_HINT: String = "game chuyển động 60 nhịp mỗi giây"
static func frame_cap_hint(hz: float, cap: int) -> String:
	var r: int = int(round(hz))
	if r <= 0 or cap <= 0 or r % cap == 0:
		return FRAME_CAP_HINT
	if cap > r:
		return "Màn %d Hz chỉ hiện được %d khung hình mỗi giây, thử %d" % [r, r, r]
	var try_cap: String = "Không giới hạn"
	for c: int in GFX.FRAME_CAPS:
		if c > 0 and r % c == 0 and c != cap:
			try_cap = str(c)   # the largest that divides the screen evenly (the list is in rising order)
	var screen: int = cap * floori(float(r) / float(cap))
	return "Màn %d Hz: %d có thể hơi không đều. Thử %s, hoặc đặt màn hình về %d Hz" % [r, cap, try_cap, screen]


## The refresh rate of the screen the window is on, in Hz; -1 when it is not known (headless, some drivers).
static func screen_hz() -> float:
	if DisplayServer.get_name() == "headless":
		return -1.0
	return DisplayServer.screen_get_refresh_rate(DisplayServer.window_get_current_screen())


static func _row_label(text: String) -> Label:
	var lbl: Label = GFX.make_label(text, 15, TEXT, HORIZONTAL_ALIGNMENT_LEFT)
	lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	lbl.custom_minimum_size = Vector2(LABEL_W, 0.0)
	return lbl


static func _hint_label(text: String) -> Label:
	var h: Label = GFX.make_label(text, 12, HINT, HORIZONTAL_ALIGNMENT_LEFT)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return h


## One CheckButton row (the switch has a visible track when off) with its own hint. Shared with the GameFX builders.
static func check_row(gfx: Node, page: Control, node_name: String, text: String, hint: String, tooltip: String = "") -> CheckButton:
	var row := HBoxContainer.new()
	row.name = node_name + "Row"
	row.add_theme_constant_override("separation", 12)
	page.add_child(row)
	var cb := CheckButton.new()
	cb.name = node_name
	cb.text = text
	cb.tooltip_text = tooltip
	cb.custom_minimum_size = Vector2(CHECK_W, 30.0)
	cb.add_theme_font_size_override("font_size", 15)
	cb.add_theme_color_override("font_color", TEXT)
	cb.add_theme_color_override("font_pressed_color", Color.WHITE)
	cb.add_theme_color_override("font_hover_color", Color.WHITE)
	cb.add_theme_color_override("font_hover_pressed_color", Color.WHITE)
	for nm: String in ["normal", "pressed", "hover", "hover_pressed", "disabled"]:
		cb.add_theme_stylebox_override(nm, StyleBoxEmpty.new())   # no inner margin: the text lines up with the row labels
	style_check(gfx, cb)
	row.add_child(cb)
	if hint != "":
		row.add_child(_hint_label(hint))
	return cb


## Switch icons drawn by code: off = a dark track with a light rim and a grey knob (the default icon's dark track
## vanished on the dark panel, so "off" read as a lone dot), on = an accent track with a white knob.
static func style_check(gfx: Node, cb: CheckButton) -> void:
	var on_tex: Texture2D = _switch_texture(gfx, true)
	var off_tex: Texture2D = _switch_texture(gfx, false)
	for nm: String in ["checked", "checked_mirrored", "checked_disabled", "checked_disabled_mirrored"]:
		cb.add_theme_icon_override(nm, on_tex)
	for nm2: String in ["unchecked", "unchecked_mirrored", "unchecked_disabled", "unchecked_disabled_mirrored"]:
		cb.add_theme_icon_override(nm2, off_tex)


static func _switch_texture(gfx: Node, on: bool) -> Texture2D:
	var key: String = "switch_on" if on else "switch_off"
	var cache: Variant = gfx.get("ui_tex_cache") if gfx else null
	if cache is Dictionary and (cache as Dictionary).has(key):
		return (cache as Dictionary)[key]
	const W: int = 44
	const H: int = 24
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var track: Color = Color("#FF5FB0") if on else Color(0.17, 0.13, 0.27)
	var rim: Color = Color("#FFD3EA") if on else Color(0.78, 0.74, 0.9)
	var knob: Color = Color.WHITE if on else Color(0.72, 0.69, 0.82)
	var r: float = H * 0.5 - 1.0
	var kc := Vector2(W - 1.0 - r if on else 1.0 + r, H * 0.5)
	for y: int in H:
		for x: int in W:
			var p := Vector2(x + 0.5, y + 0.5)
			# distance to the capsule (segment between the two end centres)
			var a := Vector2(1.0 + r, H * 0.5)
			var b := Vector2(W - 1.0 - r, H * 0.5)
			var t: float = clampf((p - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
			var d: float = (p - a.lerp(b, t)).length() - r
			var col := Color(0.0, 0.0, 0.0, 0.0)
			if d < 0.5:
				col = rim if d > -2.0 else track
				col.a = clampf(0.5 - d, 0.0, 1.0)
			var dk: float = (p - kc).length() - (r - 3.0)
			if dk < 0.5:
				col = col.lerp(knob, clampf(0.5 - dk, 0.0, 1.0))
				col.a = maxf(col.a, clampf(0.5 - dk, 0.0, 1.0))
			img.set_pixel(x, y, col)
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	if cache is Dictionary:
		(cache as Dictionary)[key] = tex
	return tex


func _style_tab(b: Button, active: bool) -> void:
	b.add_theme_color_override("font_color", VALUE if active else TEXT)
	b.add_theme_color_override("font_pressed_color", VALUE)
	b.add_theme_color_override("font_hover_color", VALUE)
	b.add_theme_color_override("font_focus_color", VALUE)
	var edge: Color = VALUE if active else Color(0.95, 0.44, 0.13, 0.4)
	var bg: Color = Color(0.16, 0.1, 0.05, 0.98) if active else Color(0.07, 0.09, 0.15, 0.9)
	for nm: String in ["normal", "pressed"]:
		b.add_theme_stylebox_override(nm, GFX.make_panel_style(edge, bg, 8))
	b.add_theme_stylebox_override("hover", GFX.make_panel_style(VALUE, Color(0.1, 0.12, 0.2, 0.96), 8))
	b.add_theme_stylebox_override("focus", GFX.make_panel_style(VALUE, Color(0.1, 0.12, 0.2, 0.0), 8))


# ---------------------------------------------------------------------------
# Rows that existed before Wave 7 (GameFX.build_style_settings / build_story_settings / build_audio_settings call these)
# ---------------------------------------------------------------------------
## "Phong cách đồ hoạ" (ArtStyleOption in ArtStyleRow) + its hint (ArtStyleHint) + "Viền sáng nhân vật" (RimLightCheck).
static func build_style_rows(gfx: Node, parent: Control) -> void:
	var row := HBoxContainer.new()
	row.name = "ArtStyleRow"
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	row.add_child(_row_label("Phong cách đồ hoạ"))
	var opt := OptionButton.new()
	opt.name = "ArtStyleOption"
	for i: int in range(GFX.ART_STYLES.size()):
		opt.add_item(String(GFX.ART_STYLE_NAMES[GFX.ART_STYLES[i]]), i)
		opt.set_item_metadata(i, GFX.ART_STYLES[i])
	opt.custom_minimum_size = Vector2(190.0, 30.0)
	opt.add_theme_font_size_override("font_size", 14)
	opt.focus_mode = Control.FOCUS_ALL
	row.add_child(opt)
	var hint: Label = _hint_label(GFX.ART_STYLE_HINT)
	hint.name = "ArtStyleHint"
	row.add_child(hint)
	var rim: CheckButton = check_row(gfx, parent, "RimLightCheck", "Viền sáng nhân vật", "viền mờ quanh kẻ địch và vật nhặt được",
		"Viền sáng mờ quanh kẻ địch (đỏ cam) và vật nhặt được (vàng) để dễ nhìn thấy")
	if gfx == null:
		return
	gfx.call("sync_style_settings", parent)
	opt.item_selected.connect(func(idx: int) -> void:
		gfx.call("set_art_style", String(opt.get_item_metadata(idx)))
		gfx.call("play_ui", "pop", -6.0))
	rim.toggled.connect(func(on: bool) -> void:
		gfx.call("set_rim_light", on)
		gfx.call("play_ui", "tick", -10.0, 1.3))


## "Chế độ Dễ" (EasyModeCheck), "Giảm hù dọa" (ReduceScaresCheck), "Hù dọa ngẫu nhiên" (RandomScaresCheck): one row
## each, each with its own hint (before, one grey hint sat after "Chế độ Dễ" and read as its description).
static func build_story_rows(gfx: Node, parent: Control) -> void:
	var easy: CheckButton = check_row(gfx, parent, "EasyModeCheck", "Chế độ Dễ", "đánh nhau, đua xe, đấu súng nhẹ tay hơn (mặc định: Thường)",
		"Đánh nhau, đua xe và đấu súng nhẹ tay hơn (mặc định: Thường, khó)")
	var scares: CheckButton = check_row(gfx, parent, "ReduceScaresCheck", "Giảm hù dọa", "bớt tiếng rít, đèn chớp, rung và loé trong cảnh kinh dị",
		"Cốt truyện TOOL ĐEN: bỏ tiếng rít và đèn chớp, cuộc gọi 3 giờ sáng không rung / loé, âm thanh kinh dị nhỏ hơn")
	var rnd: CheckButton = check_row(gfx, parent, "RandomScaresCheck", "Hù dọa ngẫu nhiên", "thỉnh thoảng có cảnh hù bất ngờ ở thế giới mở",
		"Thế giới mở (cốt truyện và khám phá campus): thỉnh thoảng có cảnh hù bất ngờ")
	if gfx == null:
		return
	gfx.call("sync_style_settings", parent)
	easy.toggled.connect(func(on: bool) -> void:
		gfx.call("set_easy_mode", on)
		gfx.call("play_ui", "tick", -10.0, 1.3))
	scares.toggled.connect(func(on: bool) -> void:
		gfx.call("set_reduce_scares", on)
		gfx.call("play_ui", "tick", -10.0, 1.3))
	rnd.toggled.connect(func(on: bool) -> void:
		gfx.call("set_random_scares", on)
		gfx.call("play_ui", "tick", -10.0, 1.3))


## The four volume sliders (Tổng, Nhạc, Hiệu ứng, Giao diện), named Volume<Bus>. Like _slider_row: a drag writes
## settings.cfg once, on drag_ended.
static func build_audio_rows(gfx: Node, parent: Control) -> void:
	var names: Dictionary = {"Master": "Tổng", "Music": "Nhạc", "SFX": "Hiệu ứng", "UI": "Giao diện"}
	for b: String in GFX.AUDIO_BUSES:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		parent.add_child(row)
		row.add_child(_row_label(String(names[b])))
		var slider := HSlider.new()
		slider.name = "Volume" + b
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.05
		slider.value = float(gfx.call("get_volume", b)) if gfx else 1.0
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.custom_minimum_size = Vector2(260.0, 24.0)
		slider.focus_mode = Control.FOCUS_ALL
		row.add_child(slider)
		var pct: Label = GFX.make_label("%d%%" % int(round(slider.value * 100.0)), 14, VALUE, HORIZONTAL_ALIGNMENT_RIGHT)
		pct.autowrap_mode = TextServer.AUTOWRAP_OFF
		pct.custom_minimum_size = Vector2(52.0, 0.0)
		row.add_child(pct)
		if gfx == null:
			continue
		var drag: Array[bool] = [false]
		slider.drag_started.connect(func() -> void: drag[0] = true)
		slider.drag_ended.connect(func(changed: bool) -> void:
			drag[0] = false
			if changed:
				gfx.call("set_volume", b, slider.value, true))
		slider.value_changed.connect(func(v: float) -> void:
			gfx.call("set_volume", b, v, not drag[0])
			pct.text = "%d%%" % int(round(v * 100.0))
			gfx.call("play_ui", "tick", -12.0, 1.0 + v * 0.5))
