# File: res://scripts/combat/bike/BikeHUD.gd
# HUD of the Phase C bike chase (spec C-D1), owned by BikeChase. Code-drawn, plain text (no emoji or decorative symbols;
# key glyphs only in the kick hints), vice / classic styles through CombatHUD's helpers:
#   - top centre: "Độ vững xe" with the stability bar and number (blinks below 25 %), under it "Bầy Sói còn: N" and
#     "Đợt i/n";
#   - bottom centre (above FreeRoam's hint line): "[Q] Đạp trái" and "[E] Đạp phải", dimmed during the kick cooldown,
#     lit on the side being kicked;
#   - left / right edge: a red arrow and "BÊN TRÁI" / "BÊN PHẢI" while a biker on that side winds up a kick;
#   - centre popups: the start line, "ĐẠP BAY!", "BỊ VÂY!", "Húc đuôi!", the knocked-off line, the win line.
# Day 2 (spec 2026-10-27): a third panel row "Hạ gục: N" (takedowns), the film letterbox (letterbox(on): two black bars
# slide in, the panel and the kick hints hide), and a blinking prompt line for the set pieces (set_prompt(text): "[CTRL]
# CÚI XUỐNG", "DRIFT!", the wrong way warning; "" hides it).
# Popup, linger and letterbox timers run on real time (slow motion does not stretch them).
# State for tests: popup_text, popups, warn_left, warn_right, prompt_text, letterboxed.
class_name BikeHUD
extends CanvasLayer

const PANEL_SIZE := Vector2(440.0, 104.0)
const PANEL_TOP: float = 18.0
const HINT_SIZE := Vector2(400.0, 40.0)
const HINT_BOTTOM: float = 112.0          # px above the bottom edge (FreeRoam's hint line sits below)
const WARN_SIZE := Vector2(190.0, 70.0)
const STAB_COL := Color("#3FE07A")
const LOW_COL := Color("#FF3B3B")
const LETTER_H: float = 0.11              # letterbox bar height (viewport fraction)
const LETTER_IN_S: float = 0.35

var chase: BikeChase
var panel: Control
var hints: Control
var warn_l: Control
var warn_r: Control
var popup_label: Label
var popup_text: String = ""
var popup_left: float = 0.0
var popup_len: float = 1.0
var popups: int = 0
var warn_left: bool = false
var warn_right: bool = false
var _linger: float = -1.0
## Texts rebuilt only when their number changes (no string building per frame).
var left_text: String = ""
var wave_text: String = ""
var stab_text: String = ""
var _left_n: int = -1
var _wave_n: int = -1
var _stab_n: int = -1
var td_text: String = ""
var _td_n: int = -1
var letter_top: ColorRect
var letter_bottom: ColorRect
var letterboxed: bool = false
var _lb: float = 0.0
var prompt_label: Label
var prompt_text: String = ""


func _ready() -> void:
	layer = 1
	# Wave 7 (stream hud): the panel and the kick hints are HudSlots claims (top-centre order 0, bottom-centre order 2:
	# above the key strip, under the story objective bar that used to cover them)
	panel = _make(Panel_.new(), "BikePanel", Control.PRESET_TOP_LEFT)
	panel.custom_minimum_size = PANEL_SIZE
	panel.size = PANEL_SIZE
	HudSlots.claim(panel, HudSlots.TOP_CENTER, 0)
	hints = _make(Hints.new(), "BikeKickHints", Control.PRESET_TOP_LEFT)
	hints.custom_minimum_size = HINT_SIZE
	hints.size = HINT_SIZE
	HudSlots.claim(hints, HudSlots.BOTTOM_CENTER, 2)
	warn_l = _make(Warn.new(), "BikeWarnLeft", Control.PRESET_CENTER_LEFT)
	(warn_l as Warn).right = false
	warn_l.offset_left = 12.0
	warn_l.offset_right = 12.0 + WARN_SIZE.x
	warn_l.offset_top = -WARN_SIZE.y * 0.5
	warn_l.offset_bottom = WARN_SIZE.y * 0.5
	warn_r = _make(Warn.new(), "BikeWarnRight", Control.PRESET_CENTER_RIGHT)
	(warn_r as Warn).right = true
	warn_r.offset_left = -12.0 - WARN_SIZE.x
	warn_r.offset_right = -12.0
	warn_r.offset_top = -WARN_SIZE.y * 0.5
	warn_r.offset_bottom = WARN_SIZE.y * 0.5
	popup_label = Label.new()
	popup_label.name = "BikePopup"
	popup_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	popup_label.offset_left = -380.0
	popup_label.offset_right = 380.0
	popup_label.offset_top = -190.0
	popup_label.offset_bottom = -130.0
	popup_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	popup_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	popup_label.add_theme_font_size_override("font_size", 40)
	popup_label.add_theme_color_override("font_outline_color", CombatHUD.INK)
	popup_label.add_theme_constant_override("outline_size", 10)
	popup_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	popup_label.visible = false
	add_child(popup_label)
	prompt_label = Label.new()
	prompt_label.name = "BikePrompt"
	prompt_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	prompt_label.offset_left = -380.0
	prompt_label.offset_right = 380.0
	prompt_label.offset_top = 90.0
	prompt_label.offset_bottom = 140.0
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	prompt_label.add_theme_font_size_override("font_size", 34)
	prompt_label.add_theme_color_override("font_outline_color", CombatHUD.INK)
	prompt_label.add_theme_constant_override("outline_size", 10)
	prompt_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_label.visible = false
	add_child(prompt_label)
	for i: int in 2:
		var bar := ColorRect.new()
		bar.name = "LetterTop" if i == 0 else "LetterBottom"
		bar.color = Color(0.0, 0.0, 0.0, 1.0)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.set_anchors_preset(Control.PRESET_TOP_WIDE if i == 0 else Control.PRESET_BOTTOM_WIDE)
		bar.visible = false
		add_child(bar)
		if i == 0:
			letter_top = bar
		else:
			letter_bottom = bar
	visible = false


func _make(c: Control, nm: String, preset: int) -> Control:
	c.name = nm
	c.set("hud", self)
	c.set_anchors_and_offsets_preset(preset)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	return c


func show_hud() -> void:
	_linger = -1.0
	visible = true


func hide_hud() -> void:
	letterboxed = false
	_lb = 0.0
	set_prompt("")
	if _linger < 0.0:
		visible = false


## Stay visible `secs` more (a last popup), then hide.
func linger(secs: float) -> void:
	_linger = secs
	visible = true


## Film letterbox on / off (the bars slide in and out over LETTER_IN_S; the panel and the kick hints hide while on).
func letterbox(on: bool) -> void:
	letterboxed = on
	if on:
		visible = true


## The set-piece prompt line (blinking; "" hides it).
func set_prompt(text: String, col: Color = CombatHUD.GOLD) -> void:
	if text == prompt_text:
		return
	prompt_text = text
	prompt_label.text = text
	prompt_label.add_theme_font_override("font", CombatHUD.font())
	prompt_label.add_theme_color_override("font_color", col)
	prompt_label.visible = text != ""


## A centre popup for `secs` (default colour: the style accent).
func popup(text: String, col: Color = Color(0.0, 0.0, 0.0, 0.0), secs: float = 1.0) -> void:
	popup_text = text
	popup_len = maxf(secs, 0.3)
	popup_left = popup_len
	popups += 1
	popup_label.text = text
	popup_label.add_theme_font_override("font", CombatHUD.font())
	popup_label.add_theme_color_override("font_color", col if col.a > 0.0 else CombatHUD.accent())
	popup_label.visible = true
	popup_label.modulate.a = 1.0


func _process(delta_scaled: float) -> void:
	var delta: float = delta_scaled / maxf(Engine.time_scale, 0.01)   # real seconds: popups and the letterbox ignore slow motion
	if _linger >= 0.0:
		_linger -= delta
		if _linger < 0.0:
			visible = false
	if popup_left > 0.0:
		popup_left -= delta
		var u: float = clampf(1.0 - popup_left / popup_len, 0.0, 1.0)
		popup_label.modulate.a = clampf(popup_left / 0.3, 0.0, 1.0)
		popup_label.pivot_offset = popup_label.size * 0.5
		popup_label.scale = Vector2.ONE * (1.0 + 0.25 * maxf(0.0, 1.0 - u * 6.0))
		if popup_left <= 0.0:
			popup_label.visible = false
	_refresh_texts()
	_lb = move_toward(_lb, 1.0 if letterboxed else 0.0, delta / LETTER_IN_S)
	var vh: float = get_viewport().get_visible_rect().size.y if is_inside_tree() else 720.0
	var bh: float = roundf(vh * LETTER_H * _lb)
	letter_top.visible = _lb > 0.0
	letter_bottom.visible = _lb > 0.0
	letter_top.offset_top = 0.0
	letter_top.offset_bottom = bh
	letter_bottom.offset_top = -bh
	letter_bottom.offset_bottom = 0.0
	panel.visible = _lb <= 0.0
	hints.visible = _lb <= 0.0
	if prompt_text != "":
		prompt_label.modulate.a = 0.55 + 0.45 * absf(sin(float(Time.get_ticks_msec()) / 1000.0 * 6.0))
	var m: int = chase.warn_mask() if chase and chase.state == "running" else 0
	warn_left = (m & 1) != 0
	warn_right = (m & 2) != 0
	if visible:
		panel.queue_redraw()
		hints.queue_redraw()
		warn_l.visible = warn_left
		warn_r.visible = warn_right
		if warn_left:
			warn_l.queue_redraw()
		if warn_right:
			warn_r.queue_redraw()


func _refresh_texts() -> void:
	if chase == null or chase.combat == null:
		return
	var n: int = chase.remaining()
	if n != _left_n:
		_left_n = n
		left_text = BikeCombatData.T_LEFT % n
	var w: int = clampi(chase.wave + 1, 1, maxi(chase.waves.size(), 1))
	if w != _wave_n:
		_wave_n = w
		wave_text = BikeCombatData.T_WAVE % [w, chase.waves.size()]
	var st: int = int(ceil(chase.combat.stability))
	if st != _stab_n:
		_stab_n = st
		stab_text = str(st)
	if chase.takedowns != _td_n:
		_td_n = chase.takedowns
		td_text = BikeCombatData.T_TD_COUNT % _td_n


static func _text(ci: CanvasItem, f: Font, pos: Vector2, s: String, sz: int, col: Color, align: HorizontalAlignment, w: float) -> void:
	ci.draw_string_outline(f, pos, s, align, w, sz, 4, CombatHUD.INK)
	ci.draw_string(f, pos, s, align, w, sz, col)


## Stability bar, bikers left, wave.
class Panel_ extends Control:
	var hud: BikeHUD

	func _draw() -> void:
		var ch: BikeChase = hud.chase
		if ch == null or ch.combat == null:
			return
		var c: PlayerBikeCombat = ch.combat
		var f: Font = CombatHUD.font()
		var acc: Color = CombatHUD.accent()
		var k: float = clampf(c.stability / maxf(c.max_stability, 1.0), 0.0, 1.0)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.02, 0.08, 0.55))
		draw_rect(Rect2(Vector2.ZERO, size), Color(acc, 0.8), false, 2.0)
		BikeHUD._text(self, f, Vector2(12.0, 28.0), BikeCombatData.T_STABILITY, 17, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, 110.0)
		var r := Rect2(Vector2(122.0, 14.0), Vector2(size.x - 122.0 - 56.0, 16.0))
		draw_rect(r, Color(0.0, 0.0, 0.0, 0.6))
		var col: Color = STAB_COL.lerp(LOW_COL, 1.0 - k) if k < 0.6 else STAB_COL
		if k < 0.25 and fmod(float(Time.get_ticks_msec()) / 1000.0, 0.5) < 0.25:
			col = col.lightened(0.45)
		draw_rect(Rect2(r.position, Vector2(r.size.x * k, r.size.y)), col)
		draw_rect(r, Color(1.0, 1.0, 1.0, 0.5), false, 1.0)
		BikeHUD._text(self, f, Vector2(size.x - 50.0, 28.0), hud.stab_text, 17, acc, HORIZONTAL_ALIGNMENT_RIGHT, 42.0)
		BikeHUD._text(self, f, Vector2(12.0, 60.0), hud.left_text, 17, CombatHUD.GOLD, HORIZONTAL_ALIGNMENT_LEFT, 240.0)
		if ch.waves.size() > 1:
			BikeHUD._text(self, f, Vector2(size.x - 160.0, 60.0), hud.wave_text, 17, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, 148.0)
		BikeHUD._text(self, f, Vector2(12.0, 88.0), hud.td_text, 17, acc, HORIZONTAL_ALIGNMENT_LEFT, 240.0)


## "[Q] Đạp trái" / "[E] Đạp phải": dim in the cooldown, lit on the side kicking.
class Hints extends Control:
	var hud: BikeHUD

	func _draw() -> void:
		var ch: BikeChase = hud.chase
		if ch == null or ch.combat == null:
			return
		var c: PlayerBikeCombat = ch.combat
		var f: Font = CombatHUD.font()
		var acc: Color = CombatHUD.accent()
		var can: bool = c.kick_cd <= 0.0 and not c.knocked
		var half: float = size.x * 0.5 - 6.0
		for i: int in 2:
			var side: int = -1 if i == 0 else 1
			var r := Rect2(Vector2(float(i) * (half + 12.0), 0.0), Vector2(half, size.y))
			var lit: bool = c.kicking() and c.kick_side == side
			var a: float = 1.0 if (can or lit) else 0.35
			draw_rect(r, Color(acc, 0.85 * a) if lit else Color(0.03, 0.02, 0.08, 0.55 * a))
			draw_rect(r, Color(acc, 0.9 * a), false, 2.0)
			var t: String = BikeCombatData.T_KICK_L if side < 0 else BikeCombatData.T_KICK_R
			BikeHUD._text(self, f, Vector2(r.position.x, r.position.y + 27.0), t, 18, Color(1.0, 1.0, 1.0, a), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


## Edge warning while a biker on that side winds up: a pulsing red arrow pointing out and the side's name.
class Warn extends Control:
	var hud: BikeHUD
	var right: bool = false

	func _draw() -> void:
		var pulse: float = 0.7 + 0.3 * sin(float(Time.get_ticks_msec()) / 1000.0 * 20.0)
		var col := Color(CombatHUD.TELEGRAPH, pulse)
		var cy: float = size.y * 0.5
		var tip: float = size.x - 6.0 if right else 6.0
		var base: float = size.x - 46.0 if right else 46.0
		draw_colored_polygon(PackedVector2Array([Vector2(tip, cy), Vector2(base, cy - 24.0), Vector2(base, cy + 24.0)]), CombatHUD.INK)
		var tip2: float = tip - 4.0 if right else tip + 4.0
		var base2: float = base + 3.0 if right else base - 3.0
		draw_colored_polygon(PackedVector2Array([Vector2(tip2, cy), Vector2(base2, cy - 18.0), Vector2(base2, cy + 18.0)]), col)
		var t: String = BikeCombatData.T_WARN_R if right else BikeCombatData.T_WARN_L
		var x0: float = 0.0 if right else 52.0
		BikeHUD._text(self, CombatHUD.font(), Vector2(x0, cy + 8.0), t, 22, col.lightened(0.2), HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT, size.x - 56.0)
