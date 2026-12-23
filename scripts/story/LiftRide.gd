# File: res://scripts/story/LiftRide.gd
# Wave 11 stream story2 (spec 2026-11-17-waves-8-9-master-design.md 17.7): the lift ride between two floors of Lọ Academy
# (Day 7). StoryTower starts one when a floor was just won in this scene and the next task is on another floor (needed()):
# a goods lift with a glass back wall, the shaft's lamps running past it, LEN seconds of rest between two fights:
#   - the hero walks around, emotes ([B], the same wheel as free roam) and gets the health back (HEAL_S to full);
#   - Anh Duy and Lọ bicker over the intercom (LINES, typed with StoryRadio in a panel of the bottom-left column);
#   - the floor number ticks up (FLOOR_NO; down to the exam room at the end), on the cabin's display and on the HUD;
#   - the next floor's control card shows here (StoryTower._control_card), not over the floor's first seconds;
#   - the 08:00 clock stands still (StoryTower only ticks it with a running mission);
#   - the owner's music slot d7_lift; without the file only the hum of the ride and the "ding" at the top;
#   - [Enter] skips to the top (skip(): the health is given in full as well).
# done(skipped) fires once; the host frees it. manual: advance(dt) by hand (tests).
class_name LiftRide
extends Node3D

signal done(skipped: bool)

const LEN: float = 13.6
const HEAL_S: float = 8.0
const DOORS_S: float = 0.9                  # the doors open over the last DOORS_S seconds
const ARM_S: float = 0.5                    # [Enter] is not read before (the rank card was closed with it)
const MUSIC: String = "d7_lift"
const W: float = 4.4
const D: float = 4.4
const H: float = 3.2
const AT := Vector3(-160.0, 0.0, 0.0)       # beside LairTower's cells (one every CELL_X from x = 0)
const LAMPS: int = 5
const LAMP_GAP: float = 2.4
const LAMP_V: float = 5.5                   # m/s the shaft runs past the glass
const T_HINT: String = "[Enter] tới luôn · [B] quẩy một cái cho đỡ căng"
const T_FLOOR: String = "TẦNG %d"
const T_ROOF: String = "SÂN THƯỢNG"
const PANEL_W: float = 400.0
const INK := Color("#FFF1D6")
const GOLD := Color("#D4AF37")
## The number each floor of LairTower reads on the display (the deck's ramp ends at 13).
const FLOOR_NO: Dictionary = {"parking": 13, "warehouse": 18, "servers": 24, "mannequins": 31, "gallery": 40, "penthouse": 49,
	"roof": 50}
## The intercom, by the floor the lift goes to: [t, speaker, line].
const LINES: Dictionary = {
	"warehouse": [
		[0.8, "anh_duy", "Nghỉ xíu đi e, a hack cái thang máy r."],
		[4.0, "van_lo", "Thang này của thầy. Ai cho hack?"],
		[7.2, "anh_duy", "Pass thang là sinh nhật thầy, in bự trên banner á."],
		[10.4, "van_lo", "Im. Mai thầy đổi ngày sinh."]],
	"servers": [
		[0.8, "van_lo", "Đi thang nhớ quẹt thẻ nha em, một lượt 5k."],
		[4.0, "anh_duy", "Trừ lương Alexander đi thầy, nó đang nằm dưới kho."],
		[7.2, "van_lo", "Alexander nghỉ không lương từ phút này."],
		[10.4, "anh_duy", "Tầng sau lạnh teo á e. Có mang áo khoác không?"]],
	"mannequins": [
		[0.8, "van_lo", "Thầy đang bận, gọi lại trong giờ hành chính."],
		[4.0, "anh_duy", "Gần 8 giờ sáng r, giờ hành chính luôn đó thầy."],
		[7.2, "van_lo", "Vậy hôm nay thầy nghỉ phép."],
		[10.4, "anh_duy", "Tầng tới toàn ma-nơ-canh. Con nào chớp mắt là né."]],
	"gallery": [
		[0.8, "van_lo", "Laser tầng này thầy mua trả góp, đi nhẹ thôi."],
		[4.0, "anh_duy", "Tiền điện tháng này 90 triệu, ghê vậy thầy."],
		[7.2, "van_lo", "Sao em có hoá đơn của thầy?"],
		[10.4, "anh_duy", "Thầy để trong thư mục tên TUYỆT MẬT chứ đâu."]],
	"roof": [
		[0.8, "van_lo", "Thầy lên sân thượng hóng gió, không phải chạy."],
		[4.0, "anh_duy", "Cam thấy thầy đang gọi trực thăng kìa."],
		[7.2, "van_lo", "Lỡ đặt cọc rồi, huỷ là mất tiền."],
		[10.4, "anh_duy", "Trên đó mưa trơn lắm. Đừng có siuuu nha e."]],
	"penthouse": [
		[0.8, "van_lo", "Cảm ơn quý khách đã đi thang của Lọ Academy."],
		[4.0, "anh_duy", "Ủa, thầy nằm trên sân thượng r mà? Ai nói vậy?"],
		[7.2, "van_lo", "Quý khách vui lòng học thật, đậu thật."],
		[10.4, "anh_duy", "Thu âm sẵn luôn, chịu. Vô phòng thi lẹ đi e!"]],
}

static var _ding: AudioStream = null
static var _hum: AudioStream = null

var host: Node = null                        # StoryTower: player, combat, weapons, weapon_wheel, ui
var from_floor: String = ""
var to_floor: String = ""
var t: float = 0.0
var manual: bool = false
var over: bool = false
var skipped: bool = false
var dings: int = 0
var said: int = 0
var emotes: EmoteDirector = null
var wheel: EmoteWheel = null
var typer: StoryRadio = null
var panel: PanelContainer
var line_label: Label
var floor_panel: PanelContainer
var floor_label: Label
var hint: Label
var display: Label3D
var doors: Array[Node3D] = []
var lamps: Array[Node3D] = []
var hum_player: AudioStreamPlayer
var _line_t: float = 0.0
var _no: int = -99
var _hp0: float = 0.0


## true when the task after `last` ("" = nothing won in this scene yet) is on another floor.
static func needed(last: String, task: String) -> bool:
	return last != "" and LairTower.TASK_FLOOR.has(task) and LairTower.floor_of(last) != LairTower.floor_of(task)


static func floor_text(id: String, no: int) -> String:
	return T_ROOF if id == "roof" and no == int(FLOOR_NO["roof"]) else T_FLOOR % no


func setup(h: Node, last: String, task: String) -> void:
	name = "LiftRide"
	host = h
	from_floor = LairTower.floor_of(last)
	to_floor = LairTower.floor_of(task)


## Builds the cabin, puts the hero in it and starts the ride (the node is in the tree).
func begin() -> void:
	global_position = AT
	_build_cabin()
	_build_hud()
	typer = StoryRadio.new()
	add_child(typer)
	hum_player = _player(_hum_stream(), -20.0)
	hum_player.play()
	var p: ThirdPersonController = _hero()
	if p:
		p.teleport(global_position + Vector3(0.0, 0.05, 0.6), 0.0)
		p.visible = true
		p.controls_enabled = true
		if p.camera:
			p.camera.make_current()
		_build_emotes(p)
	var c: PlayerCombat = _combat()
	if c:
		c.refresh_max_hp()
		if c.is_down():
			c.revive(1.0)
		_hp0 = c.hp
	_apply(0.0)


func _hero() -> ThirdPersonController:
	var p: Variant = host.get("player") if host and is_instance_valid(host) else null
	return p if p is ThirdPersonController and is_instance_valid(p) else null


func _combat() -> PlayerCombat:
	var c: Variant = host.get("combat") if host and is_instance_valid(host) else null
	return c if c is PlayerCombat and is_instance_valid(c) else null


func _process(delta: float) -> void:
	if not manual:
		advance(delta)


func advance(dt: float) -> void:
	if over:
		return
	t += dt
	typer.step(dt)
	if _line_t > 0.0:
		_line_t -= dt
		if _line_t <= 0.0:
			panel.visible = false
	var rows: Array = LINES.get(to_floor, [])
	if said < rows.size() and t >= float(rows[said][0]):
		var r: Array = rows[said]
		said += 1
		typer.say(line_label, String(r[1]), String(r[2]))
		panel.visible = true
		_line_t = typer.min_secs() + 0.6
	_apply(dt)
	if t >= LEN - DOORS_S and dings == 0:
		_arrive()
	if t >= LEN:
		_finish(false)


## The health, the number, the doors and the shaft at time t.
func _apply(dt: float) -> void:
	var c: PlayerCombat = _combat()
	if c and dt > 0.0 and c.hp < c.max_hp:
		c.hp = minf(c.max_hp, maxf(c.hp, lerpf(_hp0, c.max_hp, clampf(t / HEAL_S, 0.0, 1.0))))
		c.hp_changed.emit(c.hp)
	var no: int = number_at(t)
	if no != _no:
		_no = no
		floor_label.text = floor_text(to_floor, no)
		display.text = "ST" if to_floor == "roof" and no == int(FLOOR_NO["roof"]) else str(no)
	var open: float = smoothstep(LEN - DOORS_S, LEN, t)
	for i: int in doors.size():
		doors[i].position.x = (-1.0 if i == 0 else 1.0) * (W * 0.25 + open * W * 0.44)
	var up: float = 1.0 if int(FLOOR_NO[to_floor]) >= int(FLOOR_NO[from_floor]) else -1.0
	var v: float = LAMP_V * smoothstep(0.0, 1.2, t) * (1.0 - smoothstep(LEN - DOORS_S - 1.0, LEN - DOORS_S, t))
	var span: float = LAMP_GAP * float(LAMPS)
	for l: Node3D in lamps:
		l.position.y -= up * v * dt
		l.position.y = fposmod(l.position.y + LAMP_GAP, span) - LAMP_GAP


## The floor number at time s: from the floor left to the floor ahead, there when the doors open.
func number_at(s: float) -> int:
	var a: int = int(FLOOR_NO.get(from_floor, 1))
	var b: int = int(FLOOR_NO.get(to_floor, 1))
	return a + int(round(float(b - a) * clampf((s - 0.6) / (LEN - DOORS_S - 0.6), 0.0, 1.0)))


func _arrive() -> void:
	dings += 1
	hum_player.stop()
	_player(_ding_stream(), -6.0).play()


## [Enter]: straight to the top, with the health a full ride gives.
func skip() -> void:
	if over:
		return
	var c: PlayerCombat = _combat()
	if c:
		c.hp = c.max_hp
		c.hp_changed.emit(c.hp)
	if dings == 0:
		_arrive()
	_finish(true)


func _finish(skip_on: bool) -> void:
	over = true
	skipped = skip_on
	_stop_emotes()
	done.emit(skip_on)


func _unhandled_input(event: InputEvent) -> void:
	if over or t < ARM_S or not (event is InputEventKey):
		return
	var k: InputEventKey = event
	if k.pressed and not k.echo and (k.physical_keycode == KEY_ENTER or k.physical_keycode == KEY_KP_ENTER):
		get_viewport().set_input_as_handled()
		skip()


## Nothing of the emote outlives the ride (its pose on the hero, the wheel's slow motion).
func _stop_emotes() -> void:
	if wheel and is_instance_valid(wheel) and wheel.is_open():
		wheel.close(false)
	if emotes and is_instance_valid(emotes) and emotes.active:
		emotes.call("_end", true)


func _exit_tree() -> void:
	_stop_emotes()


# ---------------------------------------------------------------------------
# Build
# ---------------------------------------------------------------------------
func _build_emotes(p: ThirdPersonController) -> void:
	wheel = EmoteWheel.new()
	wheel.name = "EmoteWheel"
	add_child(wheel)
	emotes = EmoteDirector.new()
	emotes.name = "Emotes"
	add_child(emotes)
	var w: Variant = host.get("weapons")
	emotes.setup({"player": p, "weapons": w, "wheel": wheel, "weapon_wheel": host.get("weapon_wheel"),
		"targets_fn": func() -> Array: return [], "fx": w.get("fx") if w is Object else null,
		"blocked_fn": func() -> bool: return over or get_tree().paused})


func _solid(size: Vector3, at: Vector3, mat: Material = null) -> void:
	if mat:
		CineFX._box(self, "Wall", size, at, mat)
	var body := StaticBody3D.new()
	body.position = at
	add_child(body)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)


func _build_cabin() -> void:
	var steel: Material = CineFX._mat(Color("#5A554C"), 0.45)
	var dark: Material = CineFX._mat(Color("#1C1A18"), 0.8)
	var gold: Material = CineFX._mat(GOLD, 0.35)
	_solid(Vector3(W, 0.2, D), Vector3(0.0, -0.1, 0.0), dark)
	_solid(Vector3(W, 0.2, D), Vector3(0.0, H + 0.1, 0.0), dark)
	for sx: float in [-1.0, 1.0]:
		_solid(Vector3(0.12, H, D), Vector3(sx * (W * 0.5 + 0.06), H * 0.5, 0.0), steel)
		CineFX._box(self, "Rail", Vector3(0.06, 0.07, D - 0.5), Vector3(sx * (W * 0.5 - 0.09), 1.0, 0.0), gold)
		CineFX._box(self, "Skirt", Vector3(0.04, 0.22, D), Vector3(sx * (W * 0.5 - 0.02), 0.11, 0.0), gold)
	# the door side (-Z, where the hero looks): the two leaves and the header with the display
	_solid(Vector3(W, H, 0.12), Vector3(0.0, H * 0.5, -D * 0.5 - 0.1))
	CineFX._box(self, "Header", Vector3(W, 0.6, 0.14), Vector3(0.0, H - 0.3, -D * 0.5 - 0.02), dark)
	CineFX._box(self, "Beyond", Vector3(W, H, 0.05), Vector3(0.0, H * 0.5, -D * 0.5 - 0.35), CineFX._glow_mat(Color("#FFE9B8"), 1.2))
	for i: int in 2:
		var leaf := Node3D.new()
		leaf.name = "Door%d" % i
		add_child(leaf)
		leaf.position = Vector3((-1.0 if i == 0 else 1.0) * W * 0.25, 0.0, -D * 0.5 - 0.06)
		CineFX._box(leaf, "Leaf", Vector3(W * 0.5 - 0.02, H - 0.6, 0.06), Vector3(0.0, (H - 0.6) * 0.5, 0.0), steel)
		CineFX._box(leaf, "Trim", Vector3(0.05, H - 0.6, 0.08), Vector3((1.0 if i == 0 else -1.0) * (W * 0.25 - 0.05), (H - 0.6) * 0.5, 0.0), gold)
		doors.append(leaf)
	display = Label3D.new()
	display.name = "Display"
	display.font_size = 96
	display.pixel_size = 0.0042
	display.modulate = Color("#FF5A3C")
	display.outline_size = 0
	display.position = Vector3(0.0, H - 0.3, -D * 0.5 + 0.07)
	add_child(display)
	# the glass back (+Z) and the shaft lamps behind it
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.6, 0.85, 1.0, 0.12)
	glass.roughness = 0.1
	_solid(Vector3(W, H, 0.08), Vector3(0.0, H * 0.5, D * 0.5 + 0.04), glass)
	CineFX._box(self, "Shaft", Vector3(W + 2.0, H + 8.0, 0.1), Vector3(0.0, H * 0.5, D * 0.5 + 1.6), CineFX._mat(Color("#25211D"), 0.95))
	for i2: int in LAMPS:
		var lamp := Node3D.new()
		lamp.name = "Lamp%d" % i2
		add_child(lamp)
		lamp.position = Vector3(0.0, LAMP_GAP * float(i2 - 1), D * 0.5 + 1.5)
		CineFX._box(lamp, "Tube", Vector3(1.6, 0.09, 0.08), Vector3.ZERO, CineFX._glow_mat(Color("#FFD9A0"), 3.0))
		CineFX._box(lamp, "Beam", Vector3(W + 1.6, 0.2, 0.06), Vector3(0.0, -0.9, 0.04), steel)
		lamps.append(lamp)
	var li := OmniLight3D.new()
	li.name = "Light"
	li.light_color = Color("#FFE3B8")
	li.light_energy = 1.6
	li.omni_range = 7.0
	li.position = Vector3(0.0, H - 0.4, 0.2)
	add_child(li)


func _box_style(border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.03, 0.1, 0.85)
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 14.0
	sb.content_margin_right = 14.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 8.0
	return sb


func _label(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.06, 0.02, 0.1, 0.95))
	l.add_theme_constant_override("outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "LiftHUD"
	layer.layer = 3
	add_child(layer)
	floor_panel = PanelContainer.new()
	floor_panel.name = "FloorNo"
	floor_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	floor_panel.add_theme_stylebox_override("panel", _box_style(GOLD))
	layer.add_child(floor_panel)
	floor_label = _label("", 26, Color("#FFD98A"))
	floor_label.custom_minimum_size = Vector2(180.0, 0.0)
	floor_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	floor_panel.add_child(floor_label)
	HudSlots.claim(floor_panel, HudSlots.TOP_CENTER, 1, {"fit": true})
	panel = PanelContainer.new()
	panel.name = "Intercom"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.custom_minimum_size = Vector2(PANEL_W, 0.0)
	panel.add_theme_stylebox_override("panel", _box_style(Color("#3FF2FF")))
	panel.visible = false
	layer.add_child(panel)
	line_label = _label("", 16, INK)
	line_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(line_label)
	HudSlots.claim(panel, HudSlots.BOTTOM_LEFT, 1, {"fit": true})
	hint = _label(T_HINT, 16, Color("#FFE66D"))
	hint.name = "SkipHint"
	layer.add_child(hint)
	HudSlots.claim(hint, HudSlots.BOTTOM_CENTER, 3, {"fit": true})


func _player(st: AudioStream, db: float) -> AudioStreamPlayer:
	var sp := AudioStreamPlayer.new()
	sp.bus = CinePlayer._bus("SFX")
	sp.stream = st
	sp.volume_db = db
	add_child(sp)
	return sp


## Two bell tones, the second lower: a lift that has arrived.
static func _ding_stream() -> AudioStream:
	if _ding == null:
		var buf := PackedFloat32Array()
		for hz: float in [1318.5, 1046.5]:
			buf.append_array(CineAudio._mix([CineAudio._tone(0.42, hz, hz, 0.3, 6.0), CineAudio._tone(0.42, hz * 2.76, hz * 2.76, 0.06, 12.0)]))
		_ding = CineAudio._to_wav(buf)
	return _ding


## The motor: a low steady tone of LEN seconds with a slow swell (no loop point to click on).
static func _hum_stream() -> AudioStream:
	if _hum == null:
		_hum = CineAudio._to_wav(CineAudio._mix([CineAudio._tone(LEN, 62.0, 66.0, 0.3, 0.02), CineAudio._tone(LEN, 124.5, 131.0, 0.12, 0.02)]))
	return _hum
