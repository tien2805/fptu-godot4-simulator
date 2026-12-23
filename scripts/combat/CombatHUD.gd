# File: res://scripts/combat/CombatHUD.gd
# Combat HUD of the Phase B unarmed combat (B-D1), owned by PlayerCombat (which shows it while a fight runs or the player's
# HP is below full, and hides it while blocked: bike, map, cinematic). Code-drawn, plain text (no emoji or decorative
# symbols; the key glyph only in the "[E] Hạ gục" control hint), vice and classic styles like WeaponHUD:
#   - top centre: the player's HP bar with "Máu" and the number (blinks below 25 %), the control hint under it during a
#     fight;
#   - over each enemy's head (world-anchored, within 30 m, in front of the camera): its label, an HP bar and a thinner
#     stagger bar; a small lock marker over the soft-lock target; a pulsing red ring during a telegraph (0.5 s before an
#     unblockable heavy); "[E] Hạ gục" over the dazed enemy the finisher would take; Wave 7: a thin amber ring on every
#     light attack on its way, and on combat.cue_enemy (the one a [Q] press would counter now) a thick gold ring with "[Q]"
#     beside it, clear of the player's head and of the other attackers (never drawn over the player). Both rings keep a
#     minimum screen size at range (LIGHT_RING_MIN, CUE_RING_MIN), the gold one always the bigger;
#   - an edge-of-screen marker (pointing out) for every attack on its way from an enemy behind the camera or off screen:
#     amber for a light wind-up / swing, red for a telegraphed heavy, gold with "[Q]" for the cue enemy (kind 3);
#   - centre popups (popup(text, colour)): "PHẢN ĐÒN", "HẠ GỤC", "PHÁ THẾ THỦ", a fight's start line, the force-unarmed line;
#   - top centre under the HP bar, while a fight runs, the boss bar (Phase C) for combat.boss: its label, a wide HP bar
#     and a tick at each of its boss_marks() (phase / howl thresholds); the boss gets no bar over its head (the bottom belongs to the hint line,
#     the stamina bar, the zone name and the story objective).
# State for tests (computed in _process, not in _draw): finisher_shown, telegraph_shown, edge_markers, popup_text,
# popup_left, boss_shown, cue_shown / cue_node, light_rings, cue_ring_r / cue_key_at, light_ring_r. The style (GameFX
# lookup) and the font are read once per frame.
class_name CombatHUD
extends CanvasLayer

const GameFXScript: Script = preload("res://scripts/GameFX.gd")
const INK := Color("#1B0F33")
const VICE_ACCENT := Color("#3FF2FF")
const CLASSIC_ACCENT := Color("#F37021")
const VICE_HP := Color("#FF3B7A")
const CLASSIC_HP := Color("#E74C3C")
const STAGGER_COL := Color("#FFC93C")
const GOLD := Color("#FFE14D")
const WARN := Color("#FF8A3D")
const TELEGRAPH := Color(1.0, 0.12, 0.1)
const BAR_SIZE := Vector2(440.0, 58.0)
const BAR_TOP: float = 18.0
const ENEMY_BAR_W: float = 70.0
const ENEMY_MAX_M: float = 30.0
const HEAD_Y: float = 2.05
const POPUP_S: float = 1.0
const LIGHT_WARN := Color("#FFB23C")
const EDGE_INSET: float = 46.0
const BOSS_SIZE := Vector2(620.0, 46.0)
const BOSS_TOP: float = 86.0             # under the player's HP bar (18 + 58 + 10)
## Wave 7 fix round (review item 13): the cue rings' radius in px is a world size (m, at RING_Y over the enemy's feet)
## seen from the camera, never under its minimum (readable at range) nor over RING_MAX_PX up close; the "[Q]" sits
## KEY_GAP px beside the gold ring, on the side away from the player's head on screen, and at least that far from it.
const RING_Y: float = 1.55
const LIGHT_RING_M: float = 0.28
const LIGHT_RING_MIN: float = 22.0
const CUE_RING_M: float = 0.36
const CUE_RING_MIN: float = 28.0
const RING_MAX_PX: float = 46.0
const KEY_GAP: float = 30.0
static var _vice_cache: bool = true
static var _vice_frame: int = -1
static var _vice_font: Font = null

var combat: PlayerCombat
var bar: Control
var world: Control
var popup_label: Label
var popup_text: String = ""
var popup_left: float = 0.0
var finisher_shown: bool = false
var finisher_node: Node3D = null
## Q2 [E] prompts: "[E] Ném" under a grabbable enemy, "[E] Nhặt <tên>" over an improvised weapon in reach.
var throw_node: Node3D = null
var throw_shown: bool = false
var prop_node: ImprovisedWeapon = null
var prop_shown: bool = false
## Wave 10 fight2: what [E] does now (PlayerCombat.e_action kind: "flow", "env", "finisher", "throw", "ground", "prop" or
## "" when no prompt shows), on which node, its prompt (e_env: the environmental finisher's kind); the flow counter beside
## the HP bar ("x12", from FLOW_MIN, while a fight runs). Fix round: the counter is its own label ("CombatFlow", right of
## the HP panel), so the HUD overlap guard measures it like any other text.
const FLOW_MIN: int = 2
var e_kind: String = ""
var e_node: Node3D = null
var e_env: String = ""
var e_text: String = ""
## Wave 11: the brute's grab: the mash prompt with the presses left ("" = nobody holds the player).
var mash_text: String = ""
var _mash_n: int = 0
var flow_shown: bool = false
var flow_text: String = ""
var _flow_n: int = -1
var flow_label: Label
var _flow_look: Array = []
var telegraph_shown: int = 0
## Wave 7: the gold counter cue is shown (on cue_node), and how many other light attacks carry the amber ring.
var cue_shown: bool = false
var cue_node: Node3D = null
var light_rings: int = 0
## ... the gold ring's radius (px, without its pulse; 0 = not on screen), the centre of its "[Q]", and the smallest amber
## ring radius of this frame (px; 0 = none on screen).
var cue_ring_r: float = 0.0
var cue_key_at := Vector2.ZERO
var light_ring_r: float = 0.0
var _obst := PackedVector2Array()        # _key_spot: the other enemies' heads on screen (reused)
var popups: int = 0
var edge_markers: int = 0
var edge_pos := PackedVector2Array()
var edge_dir := PackedVector2Array()
var edge_kind := PackedInt32Array()
var boss_bar: Control
var boss_shown: bool = false
## Wave 7: the key line's rows (control_rows) and the height one extra row adds to the HP panel; fix round: 13 px text
## (it was 11 px, under the readable floor).
const CTL_FONT: int = 13
const CTL_ROW_H: float = 16.0
var _ctl_src: String = "<unset>"
var _ctl_rows: PackedStringArray = PackedStringArray()


func _ready() -> void:
	layer = 1
	var w := WorldLayer.new()
	w.name = "CombatWorld"
	w.hud = self
	w.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	w.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(w)
	world = w
	var b := HPBar.new()
	b.name = "CombatHP"
	b.hud = self
	b.custom_minimum_size = BAR_SIZE
	b.size = BAR_SIZE
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(b)
	bar = b
	HudSlots.claim(b, HudSlots.TOP_CENTER, 0)      # Wave 7: the top-centre stack: HP, boss bar, then the mission title
	flow_label = Label.new()
	flow_label.name = "CombatFlow"
	flow_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flow_label.add_theme_color_override("font_outline_color", INK)
	flow_label.add_theme_constant_override("outline_size", 4)
	flow_label.visible = false
	add_child(flow_label)
	var bb := BossBar.new()
	bb.name = "CombatBoss"
	bb.hud = self
	bb.custom_minimum_size = BOSS_SIZE
	bb.size = BOSS_SIZE
	bb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bb.visible = false
	add_child(bb)
	boss_bar = bb
	HudSlots.claim(bb, HudSlots.TOP_CENTER, 1)
	popup_label = Label.new()
	popup_label.name = "CombatPopup"
	popup_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	popup_label.offset_left = -360.0
	popup_label.offset_right = 360.0
	popup_label.offset_top = -190.0
	popup_label.offset_bottom = -130.0
	popup_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	popup_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	popup_label.add_theme_font_size_override("font_size", 40)
	popup_label.add_theme_color_override("font_outline_color", INK)
	popup_label.add_theme_constant_override("outline_size", 10)
	popup_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	popup_label.visible = false
	add_child(popup_label)
	visible = false


static func vice() -> bool:
	var f: int = Engine.get_process_frames()
	if f != _vice_frame:
		_vice_frame = f
		_vice_cache = ViceHUD.style_active()
	return _vice_cache


static func accent() -> Color:
	return VICE_ACCENT if vice() else CLASSIC_ACCENT


static func hp_color() -> Color:
	return VICE_HP if vice() else CLASSIC_HP


static func font() -> Font:
	if not vice():
		return ThemeDB.fallback_font
	if _vice_font == null:
		_vice_font = GameFXScript.vice_font(0.6, 0.22)
	return _vice_font


## The key line as one row, or two when it does not fit the HP panel at CTL_FONT px (split at the " · " nearest the middle).
## Cached: the text changes only when the fight's control set does.
func control_rows(text: String) -> PackedStringArray:
	if text == _ctl_src:
		return _ctl_rows
	_ctl_src = text
	_ctl_rows = PackedStringArray([text])
	var f: Font = ThemeDB.fallback_font
	if f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, CTL_FONT).x > BAR_SIZE.x - 24.0:
		var parts: PackedStringArray = text.split(" · ")
		var best: int = -1
		var best_d: float = INF
		var acc: int = 0
		for i: int in range(parts.size() - 1):
			acc += parts[i].length() + 3
			var d: float = absf(float(acc) - float(text.length()) * 0.5)
			if d < best_d:
				best_d = d
				best = i
		if best >= 0:
			_ctl_rows = PackedStringArray([" · ".join(parts.slice(0, best + 1)), " · ".join(parts.slice(best + 1))])
	return _ctl_rows


## The flow counter's label: right of the HP panel, its baseline where the panel's text sits; gold and bigger once full.
func _place_flow() -> void:
	flow_label.visible = flow_shown and bar.visible
	if not flow_label.visible:
		return
	var full: bool = combat.flow.full()
	var f: Font = font()
	var sz: int = 34 if full else 28
	var look: Array = [f, sz]
	if look != _flow_look:
		_flow_look = look
		flow_label.add_theme_font_override("font", f)
		flow_label.add_theme_font_size_override("font_size", sz)
		flow_label.add_theme_color_override("font_color", GOLD if full else Color.WHITE)
	flow_label.text = flow_text
	flow_label.size = Vector2.ZERO
	flow_label.position = bar.position + Vector2(bar.size.x + 12.0, 36.0 - f.get_ascent(sz))


## A short centre popup (default colour: the style accent).
func popup(text: String, col: Color = Color(0.0, 0.0, 0.0, 0.0)) -> void:
	popup_text = text
	popup_left = POPUP_S
	popups += 1
	popup_label.text = text
	popup_label.add_theme_font_override("font", font())
	popup_label.add_theme_color_override("font_color", col if col.a > 0.0 else accent())
	popup_label.visible = true
	popup_label.modulate.a = 1.0
	popup_label.scale = Vector2.ONE


func _process(delta: float) -> void:
	if popup_left > 0.0:
		popup_left -= delta
		var u: float = clampf(1.0 - popup_left / POPUP_S, 0.0, 1.0)
		popup_label.modulate.a = clampf(popup_left / 0.3, 0.0, 1.0)
		popup_label.pivot_offset = popup_label.size * 0.5
		popup_label.scale = Vector2.ONE * (1.0 + 0.25 * maxf(0.0, 1.0 - u * 6.0))
		if popup_left <= 0.0:
			popup_label.visible = false
	if combat == null:
		return
	# Wave 10 fight2: one [E] answer (PlayerCombat.e_action) gives the one prompt: a takedown's over its foe (hidden only
	# while a takedown runs), a throw's under the foe and a pickup's over the weapon (both only while the player is free)
	e_kind = ""
	e_node = null
	e_env = ""
	if visible:
		var act: Dictionary = combat.e_action()
		e_kind = String(act.get("kind", ""))
		e_node = act.get("target") as Node3D
		e_env = String(act.get("env", ""))
	var free: bool = visible and (combat.state == PlayerCombat.St.IDLE or combat.state == PlayerCombat.St.LIGHT or combat.state == PlayerCombat.St.HEAVY)
	var takedown_k: bool = e_kind == "flow" or e_kind == "finisher" or e_kind == "env" or e_kind == "ground"
	if (takedown_k and combat.state == PlayerCombat.St.FINISHER) or (not takedown_k and not free):
		e_kind = ""
		e_node = null
	finisher_node = e_node if e_kind == "finisher" or e_kind == "env" else null
	finisher_shown = finisher_node != null
	throw_node = e_node if e_kind == "throw" else null
	throw_shown = throw_node != null
	prop_node = e_node as ImprovisedWeapon if e_kind == "prop" else null
	prop_shown = prop_node != null
	e_text = prompt_of(e_kind, e_env)
	var mn: int = combat.mash_left if visible and combat.held_by != null else 0
	if mn != _mash_n:
		_mash_n = mn
		mash_text = CombatData.T_GRAB_MASH % mn if mn > 0 else ""
	var fc: int = combat.flow.count
	flow_shown = visible and combat.fight_active and fc >= FLOW_MIN
	if fc != _flow_n:
		_flow_n = fc
		flow_text = CombatData.T_FLOW_COUNT % fc
	_place_flow()
	telegraph_shown = 0
	cue_node = combat.cue_enemy if visible and combat.cue_enemy != null and is_instance_valid(combat.cue_enemy) else null
	cue_shown = cue_node != null
	light_rings = 0
	cue_ring_r = 0.0
	light_ring_r = 0.0
	var vp: Viewport = get_viewport() if visible else null
	var cam: Camera3D = vp.get_camera_3d() if vp else null
	if cam != null and cue_shown and cue_node.is_inside_tree():
		var at3: Vector3 = cue_node.global_position + Vector3(0.0, RING_Y, 0.0)
		if not cam.is_position_behind(at3):
			var at: Vector2 = cam.unproject_position(at3)
			cue_ring_r = ring_px(cam, at3, at, CUE_RING_M, CUE_RING_MIN)
			cue_key_at = _key_spot(cam, at, cue_ring_r, vp.get_visible_rect().size)
	for e: Variant in combat.enemies:
		if not is_instance_valid(e):
			continue
		if bool((e as Object).get("flash_on")):
			telegraph_shown += 1
		elif visible and e != cue_node and int((e as Object).call("incoming")) == 1:
			light_rings += 1
			if cam != null and (e as Node3D).is_inside_tree():
				var a3: Vector3 = (e as Node3D).global_position + Vector3(0.0, RING_Y, 0.0)
				if not cam.is_position_behind(a3):
					var lr: float = ring_px(cam, a3, cam.unproject_position(a3), LIGHT_RING_M, LIGHT_RING_MIN)
					light_ring_r = lr if light_ring_r <= 0.0 else minf(light_ring_r, lr)
	_edge_markers()
	var bs: Node3D = combat.boss
	boss_shown = visible and combat.fight_active and bs != null and is_instance_valid(bs) and bs.is_inside_tree() and bs.visible
	if boss_bar.visible != boss_shown:
		boss_bar.visible = boss_shown
	if visible:
		# the HP panel is one key row taller while a fight shows a two-row key line (HudSlots moves what is under it)
		var want_h: float = BAR_SIZE.y + (CTL_ROW_H if combat.fight_active and control_rows(combat.controls_text).size() > 1 else 0.0)
		if bar.custom_minimum_size.y != want_h:
			bar.custom_minimum_size.y = want_h
			bar.size.y = want_h
		bar.queue_redraw()
		world.queue_redraw()
		if boss_shown:
			boss_bar.queue_redraw()


## Wave 10 fight2: the [E] prompt of an e_action() kind ("" = none); env = the environmental finisher's kind.
func prompt_of(kind: String, env: String = "") -> String:
	match kind:
		"flow":
			return CombatData.T_FLOW_PROMPT
		"finisher":
			return CombatData.T_FINISHER_PROMPT
		"env":
			return String(CombatData.T_ENV_PROMPT.get(env, CombatData.T_FINISHER_PROMPT))
		"ground":
			return CombatData.T_GROUND_PROMPT
		"throw":
			return CombatData.T_THROW_PROMPT
		"prop":
			return CombatData.T_PICKUP % prop_node.display_name() if prop_node != null else ""
	return ""


## A cue ring's radius in px: m metres at at3 (screen point at) seen from cam, clamped to [mn, RING_MAX_PX].
static func ring_px(cam: Camera3D, at3: Vector3, at: Vector2, m: float, mn: float) -> float:
	var r: float = (cam.unproject_position(at3 + cam.global_transform.basis.x * m) - at).length()
	return clampf(r, mn, RING_MAX_PX)


## Where the gold ring's "[Q]" goes (its centre): of four spots beside the ring at `at` (radius r: right, left, and the
## two below them), the one farthest from the player's head and from the other enemies' heads on screen (ties: the side
## away from the player), then pushed at least KEY_GAP clear of the player's head, so it is never drawn over the player
## standing between the camera and the attacker nor over another attacker's ring; kept on the screen. Once per frame
## while the cue shows; no allocation (_obst is reused).
func _key_spot(cam: Camera3D, at: Vector2, r: float, vs: Vector2) -> Vector2:
	var ph := Vector2(-1e5, -1e5)
	var pr: float = 0.0
	var p: Node3D = combat.player
	if p != null and is_instance_valid(p) and p.is_inside_tree():
		var h3: Vector3 = p.global_position + Vector3(0.0, RING_Y, 0.0)
		if not cam.is_position_behind(h3):
			ph = cam.unproject_position(h3)
			pr = (cam.unproject_position(h3 + cam.global_transform.basis.x * 0.3) - ph).length()
	_obst.clear()
	for v: Variant in combat.enemies:
		if v == cue_node or not is_instance_valid(v) or not (v as Node3D).is_inside_tree() or not (v as Node3D).visible:
			continue
		var o3: Vector3 = (v as Node3D).global_position + Vector3(0.0, RING_Y, 0.0)
		if not cam.is_position_behind(o3):
			_obst.append(cam.unproject_position(o3))
	var first: float = 1.0 if at.x >= ph.x else -1.0
	var d: float = r + KEY_GAP
	var best := Vector2(clampf(at.x + first * d, KEY_GAP, vs.x - KEY_GAP), at.y)
	var best_s: float = -INF
	for i: int in 4:
		var sx: float = first if i % 2 == 0 else -first
		var c := Vector2(at.x + sx * d, at.y) if i < 2 else Vector2(at.x + sx * d * 0.8, at.y + d * 0.8)
		if c.x < KEY_GAP or c.x > vs.x - KEY_GAP or c.y > vs.y - KEY_GAP:
			continue
		var sc: float = (c - ph).length() - pr
		for o: Vector2 in _obst:
			sc = minf(sc, (c - o).length() - LIGHT_RING_MIN)
		if sc > best_s + 0.5:
			best_s = sc
			best = c
	var off: Vector2 = best - ph
	if off.length() < pr + KEY_GAP:
		best = ph + (off / off.length() if off.length() > 0.01 else Vector2(first, 0.0)) * (pr + KEY_GAP)
	return Vector2(clampf(best.x, KEY_GAP, vs.x - KEY_GAP), clampf(best.y, KEY_GAP, vs.y - KEY_GAP))


## Attacks on their way (MeleeEnemy.incoming) from enemies behind the camera or off screen: a point on the screen border
## (EDGE_INSET in) in the enemy's direction. Camera-space x / y give the side for points behind the camera.
func _edge_markers() -> void:
	edge_pos.clear()
	edge_dir.clear()
	edge_kind.clear()
	edge_markers = 0
	if not visible or combat.enemies.is_empty():
		return
	var vp: Viewport = get_viewport()
	var cam: Camera3D = vp.get_camera_3d() if vp else null
	if cam == null:
		return
	var vs: Vector2 = vp.get_visible_rect().size
	var c: Vector2 = vs * 0.5
	var screen := Rect2(Vector2.ZERO, vs).grow(-24.0)
	var inv: Transform3D = cam.global_transform.affine_inverse()
	for v: Variant in combat.enemies:
		if not is_instance_valid(v) or not (v as Node3D).is_inside_tree() or not (v as Node3D).visible:
			continue
		var k: int = int((v as Object).call("incoming"))
		if k == 0:
			continue
		var pos: Vector3 = (v as Node3D).global_position + Vector3(0.0, 1.4, 0.0)
		var d: Vector2
		if cam.is_position_behind(pos):
			var lp: Vector3 = inv * pos
			d = Vector2(lp.x, -lp.y)
			if d.length_squared() < 1e-4:
				d = Vector2(0.0, 1.0)
		else:
			var sp: Vector2 = cam.unproject_position(pos)
			if screen.has_point(sp):
				continue                     # on screen: the wind-up pose / the red ring tell it
			d = sp - c
		d = d.normalized()
		var half: Vector2 = c - Vector2(EDGE_INSET, EDGE_INSET)
		var t: float = minf(half.x / maxf(absf(d.x), 1e-4), half.y / maxf(absf(d.y), 1e-4))
		edge_pos.append(c + d * t)
		edge_dir.append(d)
		edge_kind.append(3 if v == cue_node else k)   # 3 = the counter cue: gold, with "[Q]"
	edge_markers = edge_pos.size()


## The player's HP bar: "Máu", the bar, the number.
class HPBar extends Control:
	var hud: CombatHUD

	func _draw() -> void:
		var c: PlayerCombat = hud.combat
		if c == null:
			return
		var f: Font = CombatHUD.font()
		var acc: Color = CombatHUD.accent()
		var k: float = clampf(c.hp / maxf(c.max_hp, 1.0), 0.0, 1.0)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.02, 0.08, 0.55))
		draw_rect(Rect2(Vector2.ZERO, size), Color(acc, 0.8), false, 2.0)
		_text(f, Vector2(12.0, 29.0), CombatData.T_HP, 18, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, 60.0)
		var r := Rect2(Vector2(70.0, 14.0), Vector2(size.x - 70.0 - 58.0, 16.0))
		draw_rect(r, Color(0.0, 0.0, 0.0, 0.6))
		var col: Color = CombatHUD.hp_color()
		if k < 0.25 and fmod(float(Time.get_ticks_msec()) / 1000.0, 0.5) < 0.25:
			col = col.lightened(0.45)
		draw_rect(Rect2(r.position, Vector2(r.size.x * k, r.size.y)), col)
		draw_rect(r, Color(1.0, 1.0, 1.0, 0.5), false, 1.0)
		_text(f, Vector2(size.x - 52.0, 29.0), "%d" % int(ceil(c.hp)), 18, acc, HORIZONTAL_ALIGNMENT_RIGHT, 44.0)
		if c.fight_active:
			# Wave 7: a key line too long for the panel goes on two rows (the unarmed line was cut off after "ném,")
			var rows: PackedStringArray = hud.control_rows(c.controls_text)
			for i: int in rows.size():
				_text(ThemeDB.fallback_font, Vector2(12.0, 50.0 + CombatHUD.CTL_ROW_H * float(i)), rows[i], CombatHUD.CTL_FONT, Color(0.85, 0.85, 0.9), HORIZONTAL_ALIGNMENT_CENTER, size.x - 24.0)

	func _text(f: Font, pos: Vector2, s: String, sz: int, col: Color, align: HorizontalAlignment, w: float) -> void:
		draw_string_outline(f, pos, s, align, w, sz, 4, CombatHUD.INK)
		draw_string(f, pos, s, align, w, sz, col)


## The boss bar (top centre, under the HP bar): the boss's label, its HP over a dark track, a tick at each boss_marks()
## fraction.
class BossBar extends Control:
	var hud: CombatHUD

	func _draw() -> void:
		var b: Node3D = hud.combat.boss if hud.combat else null
		if b == null or not is_instance_valid(b):
			return
		var f: Font = CombatHUD.font()
		var acc: Color = CombatHUD.accent()
		var k: float = clampf(float(b.get("hp")) / maxf(float(b.get("max_hp")), 1.0), 0.0, 1.0)
		var lbl: String = String(b.get("label"))
		draw_string_outline(f, Vector2(0.0, 14.0), lbl, HORIZONTAL_ALIGNMENT_CENTER, size.x, 18, 5, CombatHUD.INK)
		draw_string(f, Vector2(0.0, 14.0), lbl, HORIZONTAL_ALIGNMENT_CENTER, size.x, 18, Color.WHITE)
		var r := Rect2(Vector2(0.0, 22.0), Vector2(size.x, 16.0))
		draw_rect(r.grow(3.0), CombatHUD.INK)
		draw_rect(r, Color(0.0, 0.0, 0.0, 0.6))
		draw_rect(Rect2(r.position, Vector2(r.size.x * k, r.size.y)), CombatHUD.hp_color())
		if b.has_method("boss_marks"):
			for m: float in b.call("boss_marks"):
				var x: float = r.position.x + r.size.x * m
				draw_line(Vector2(x, r.position.y - 3.0), Vector2(x, r.end.y + 3.0), CombatHUD.INK, 3.0)
				draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), Color(acc, 0.9), 1.0)
		draw_rect(r, Color(acc, 0.8), false, 2.0)


## World-anchored enemy widgets (bars, label, lock marker, telegraph ring, finisher prompt).
class WorldLayer extends Control:
	var hud: CombatHUD

	func _draw() -> void:
		var c: PlayerCombat = hud.combat
		if c == null:
			return
		var vp: Viewport = get_viewport()
		var cam: Camera3D = vp.get_camera_3d() if vp else null
		if hud.prop_shown and cam != null and is_instance_valid(hud.prop_node):
			var pp: Vector3 = hud.prop_node.global_position + Vector3(0.0, 0.9, 0.0)
			if not cam.is_position_behind(pp):
				var at: Vector2 = cam.unproject_position(pp) - Vector2(110.0, 0.0)
				draw_string_outline(CombatHUD.font(), at, hud.e_text, HORIZONTAL_ALIGNMENT_CENTER, 220.0, 18, 5, CombatHUD.INK)
				draw_string(CombatHUD.font(), at, hud.e_text, HORIZONTAL_ALIGNMENT_CENTER, 220.0, 18, CombatHUD.GOLD)
		if c.enemies.is_empty():
			return
		_draw_edges()
		if cam == null:
			return
		var f: Font = CombatHUD.font()
		var acc: Color = CombatHUD.accent()
		var t: float = float(Time.get_ticks_msec()) / 1000.0
		if hud.mash_text != "":
			_draw_mash(f)
		for v: Variant in c.enemies:
			if not is_instance_valid(v):
				continue
			var e: Node3D = v
			if not e.is_inside_tree() or not e.visible:
				continue
			var head: Vector3 = e.global_position + Vector3(0.0, CombatHUD.HEAD_Y, 0.0)
			if cam.is_position_behind(head) or cam.global_position.distance_to(head) > CombatHUD.ENEMY_MAX_M:
				continue
			var sp: Vector2 = cam.unproject_position(head)
			var hostile: bool = bool(e.call("is_hostile"))
			var ring_at3: Vector3 = e.global_position + Vector3(0.0, CombatHUD.RING_Y, 0.0)
			var ring_at: Vector2 = cam.unproject_position(ring_at3)
			if bool(e.get("flash_on")):
				var r: float = 22.0 + 6.0 * sin(t * 30.0)
				draw_arc(ring_at, r + 2.0, 0.0, TAU, 32, CombatHUD.INK, 6.0, true)
				draw_arc(ring_at, r, 0.0, TAU, 32, CombatHUD.TELEGRAPH, 4.0, true)
			elif e == hud.cue_node and hud.cue_shown:      # Wave 7: gold = a [Q] press now is the counter
				var rg: float = maxf(hud.cue_ring_r, CombatHUD.CUE_RING_MIN) + 3.0 * sin(t * 36.0)
				draw_arc(ring_at, rg + 2.5, 0.0, TAU, 32, CombatHUD.INK, 8.0, true)
				draw_arc(ring_at, rg, 0.0, TAU, 32, CombatHUD.GOLD, 5.0, true)
				var kp := Vector2(hud.cue_key_at.x - 40.0, hud.cue_key_at.y + 9.0)   # beside the ring, clear of the player and the others
				draw_string_outline(f, kp, CombatData.T_COUNTER_KEY, HORIZONTAL_ALIGNMENT_CENTER, 80.0, 24, 7, CombatHUD.INK)
				draw_string(f, kp, CombatData.T_COUNTER_KEY, HORIZONTAL_ALIGNMENT_CENTER, 80.0, 24, CombatHUD.GOLD)
			elif hostile and int(e.call("incoming")) == 1:   # any other light attack on its way: an amber ring
				var ra: float = CombatHUD.ring_px(cam, ring_at3, ring_at, CombatHUD.LIGHT_RING_M, CombatHUD.LIGHT_RING_MIN)
				draw_arc(ring_at, ra + 2.0, 0.0, TAU, 28, CombatHUD.INK, 6.0, true)
				draw_arc(ring_at, ra, 0.0, TAU, 28, CombatHUD.LIGHT_WARN, 3.0, true)
			if hostile:
				var w: float = CombatHUD.ENEMY_BAR_W
				var x0: float = sp.x - w * 0.5
				var is_boss: bool = e == c.boss        # the boss bar shows its HP and name
				if not is_boss:
					var hp_k: float = clampf(float(e.get("hp")) / maxf(float(e.get("max_hp")), 1.0), 0.0, 1.0)
					draw_rect(Rect2(x0 - 1.0, sp.y - 1.0, w + 2.0, 11.0), CombatHUD.INK)
					draw_rect(Rect2(x0, sp.y, w * hp_k, 6.0), CombatHUD.hp_color())
				var st_k: float = clampf(float(e.get("stagger")) / maxf(float(e.get("stagger_max")), 1.0), 0.0, 1.0)
				if is_boss:
					draw_rect(Rect2(x0 - 1.0, sp.y + 6.0, w + 2.0, 5.0), CombatHUD.INK)
				draw_rect(Rect2(x0, sp.y + 7.0, w * st_k, 3.0), CombatHUD.STAGGER_COL)
				var lbl: String = "" if is_boss else String(e.get("label"))
				if lbl != "":
					draw_string_outline(f, Vector2(x0 - 40.0, sp.y - 6.0), lbl, HORIZONTAL_ALIGNMENT_CENTER, w + 80.0, 14, 4, CombatHUD.INK)
					draw_string(f, Vector2(x0 - 40.0, sp.y - 6.0), lbl, HORIZONTAL_ALIGNMENT_CENTER, w + 80.0, 14, Color.WHITE)
				if e == c.lock:
					var y: float = sp.y - (24.0 if lbl != "" else 8.0)
					var tri := PackedVector2Array([Vector2(sp.x - 7.0, y - 9.0), Vector2(sp.x + 7.0, y - 9.0), Vector2(sp.x, y)])
					draw_colored_polygon(tri, acc)
			if e == hud.e_node and hud.e_kind != "" and hud.e_kind != "prop":   # Wave 10: the one [E] prompt (e_action)
				var p: Vector2 = Vector2(sp.x - 120.0, sp.y + 30.0)
				draw_string_outline(f, p, hud.e_text, HORIZONTAL_ALIGNMENT_CENTER, 240.0, 18, 5, CombatHUD.INK)
				draw_string(f, p, hud.e_text, HORIZONTAL_ALIGNMENT_CENTER, 240.0, 18, CombatHUD.GOLD)

	## Wave 11: the mash prompt under the screen's middle, clear of the two bodies, with a bar that fills press by press.
	func _draw_mash(f: Font) -> void:
		var c: Vector2 = Vector2(size.x * 0.5, size.y * 0.68)
		draw_string_outline(f, c - Vector2(300.0, 0.0), hud.mash_text, HORIZONTAL_ALIGNMENT_CENTER, 600.0, 26, 7, CombatHUD.INK)
		draw_string(f, c - Vector2(300.0, 0.0), hud.mash_text, HORIZONTAL_ALIGNMENT_CENTER, 600.0, 26, CombatHUD.GOLD)
		var k: float = 1.0 - float(hud.combat.mash_left) / float(maxi(CombatData.grab_presses(), 1))
		var r := Rect2(c + Vector2(-90.0, 12.0), Vector2(180.0, 10.0))
		draw_rect(r.grow(3.0), CombatHUD.INK)
		draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(k, 0.0, 1.0), r.size.y)), CombatHUD.GOLD)

	## Edge markers: an outward arrow head and a pulsing arc, amber (light), red (heavy) or gold with "[Q]" (the counter cue).
	func _draw_edges() -> void:
		var pulse: float = 0.75 + 0.25 * sin(float(Time.get_ticks_msec()) / 1000.0 * 18.0)
		for i: int in hud.edge_pos.size():
			var p: Vector2 = hud.edge_pos[i]
			var d: Vector2 = hud.edge_dir[i]
			var n := Vector2(-d.y, d.x)
			var col: Color = CombatHUD.TELEGRAPH if hud.edge_kind[i] == 2 else (CombatHUD.GOLD if hud.edge_kind[i] == 3 else CombatHUD.LIGHT_WARN)
			if hud.edge_kind[i] == 3:
				var kp: Vector2 = p - d * 44.0 + Vector2(-40.0, 8.0)
				draw_string_outline(CombatHUD.font(), kp, CombatData.T_COUNTER_KEY, HORIZONTAL_ALIGNMENT_CENTER, 80.0, 22, 6, CombatHUD.INK)
				draw_string(CombatHUD.font(), kp, CombatData.T_COUNTER_KEY, HORIZONTAL_ALIGNMENT_CENTER, 80.0, 22, CombatHUD.GOLD)
			var tri := PackedVector2Array([p + d * 18.0, p - d * 6.0 + n * 14.0, p - d * 6.0 - n * 14.0])
			draw_colored_polygon(tri, CombatHUD.INK)
			var tri2 := PackedVector2Array([p + d * 14.0, p - d * 3.0 + n * 10.0, p - d * 3.0 - n * 10.0])
			draw_colored_polygon(tri2, Color(col, pulse))
			var a: float = d.angle()
			draw_arc(p - d * 4.0, 24.0, a - 0.9, a + 0.9, 12, Color(col, pulse), 3.0, true)
