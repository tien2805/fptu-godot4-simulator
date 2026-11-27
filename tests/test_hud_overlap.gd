# File: res://tests/test_hud_overlap.gd
# The permanent guard of Wave 7, stream hud: NO HUD ELEMENT COVERS ANOTHER, in story free roam and in every story mission.
# It stages the game exactly as the screenshot tool does (tools/shots/shot_ops.gd: the "story" rows of
# tools/shots/shot_table.gd, every other mission beat (MORE_ROAM, MORE_LAIR), the four kinds of side activity, a few
# free-roam states (Wave 10: with a roadside story's hook panel, then the "Bản kiểm điểm" sheet), in the vice style plus two classic states), forces the worst case of every HUD layer that is on screen (a
# long radio line, a long prompt, a long mission info line with its meter, a phone toast, a long objective, five stars, a
# long place name, the vehicle name, the stamina bar, the turn panel, a fight's full flow counter beside the HP panel), and
# then walks every visible CanvasLayer:
#   - every drawn unit (a panel, a button, a bar, a custom-drawn widget, a label by the tight rect of its text) must lie
#     inside the viewport, and no two units may intersect;
#   - HudSlots.problems() must be empty (the slot owner's own check);
#   - in a mission the free-roam layer is quiet: no clock / money column, no story column, no place name, no free-roam
#     key list, no 6 s objective bar.
# Each state is checked at 1280x720 and at 1280x800 (the design size of a 16:10 panel such as 1920x1200 under the
# "expand" aspect; with the "keep" aspect that panel shows the 720 layout with bars).
# Not units: full-screen layers (tints, the world-anchored layers of enemy tags and edge arrows), centre popups and the
# crosshair (transient, in the middle of the screen), and anything a modal card covers on purpose.
# Env: HUD_OVERLAP_ONLY=id1,id2 (only these states), HUD_OVERLAP_DUMP=1 (print every unit).
# Run:  godot --headless --path . --script tests/test_hud_overlap.gd      (about 5 minutes alone)
extends SceneTree

const Table: Script = preload("res://tools/shots/shot_table.gd")
const OpsScript: Script = preload("res://tools/shots/shot_ops.gd")
const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1280, 800)]
const LONG_RADIO: String = "Ok e, a ping vị trí Bầy Sói lên map r, cứ bám route ra cầu Rạch Hầm nhé, đừng để tụi nó cắt đuôi ở ngã tư."
const LONG_DICH: String = "Đuổi theo tụi nó tới cầu Rạch Hầm, đừng để mất dấu ở ngã tư."
const LONG_PROMPT: String = "Hắn sắp quay lại! NÚP [Ctrl] sau xe máy rồi giơ điện thoại [Q] chụp tiếp"
const LONG_INFO: String = "Húc hỏng xe Alexander khi nó SƠ HỞ hoặc giơ càng · còn 100% · Đợt 2/3"
const LONG_TOAST: String = "Số lạ: Thang máy BE6 nửa đêm có dừng ở tầng 13. Ghé thử đi, nhớ mang theo đèn pin."
const LONG_OBJECTIVE: String = "Alexander lái xe nâng quay lại! Ra giữa bãi: cột hồng cạnh container đỏ, bấm [E], rồi húc hỏng xe của hắn"
const LONG_AREA: String = "Cầu cạn Đường vành đai 3 Thành phố Hồ Chí Minh"
## Units that are not HUD slots: centre popups, the crosshair and hit marker, big centre prompts of a QTE.
const SKIP_NAMES: Array[String] = ["CombatPopup", "GunPopup", "BikePopup", "Crosshair", "HitMarker", "DamageMarks"]
## Extra states besides the "story" rows: story free roam on foot, on the bike, and a free-play roam.
const EXTRA: Array[Dictionary] = [
	{"id": "roam_story_foot", "scene": "story", "beat": "d4_canteen", "history": true, "steps": [["run", 30]], "roam": true},
	{"id": "roam_story_bike", "scene": "story", "beat": "d4_canteen", "history": true, "steps": [["mount"], ["run", 30]], "roam": true},
	{"id": "roam_free_play", "scene": "roam", "steps": [["run", 30]], "roam": true},
	{"id": "roam_story_side", "scene": "story", "beat": "d4_canteen", "history": true, "steps": [["run", 30]], "roam": true,
		"side": ["td_soi", "giao_com", "vo_hem", "dua_cau"]},
	# Wave 10 world2 (fix round S8): a roadside story's hook panel, then the "Bản kiểm điểm" sheet, over story free roam.
	{"id": "roam_story_w10", "scene": "story", "beat": "d4_canteen", "history": true, "steps": [["run", 30]], "roam": true, "w10": true},
	{"id": "roam_story_classic", "scene": "story", "beat": "d4_canteen", "history": true, "steps": [["run", 30]], "roam": true, "style": "classic"},
	{"id": "d2_duel_classic", "scene": "story", "beat": "d2_duel", "style": "classic",
		"steps": [["marker", "d2_duel"], ["until", "mission:*", 600], ["run", 240]]},
]

## The story missions the screenshot table has no row for: every other mission beat, staged the same way (a roam
## mission from its marker, a lair task from its lair scene).
const MORE_ROAM: Array[String] = ["d1_chase", "d1_brawl", "d2_drift", "d2_bridge", "d3_crates", "d4_canteen"]
const MORE_LAIR: Array[String] = ["d5_gunfight", "d5_hack", "d6_backroom", "d7_servers", "d7_mannequins", "d7_boss2", "d7_typing"]

var sd: Node
var sm: Node
var fx: Node
var scene: Node = null
var places: Dictionary = {}
var free_cam: Camera3D = null
var holder: Node3D = null
var ops: RefCounted
var started: bool = false
var done: bool = false
var failures: Array[String] = []
var states: int = 0
var units_checked: int = 0
var flow_seen: int = 0              # states whose units held the full flow counter (CombatFlow)
var tmp: Array[String] = []
var dump: bool = false


func _initialize() -> void:
	sd = root.get_node_or_null("StoryDirector")
	sm = root.get_node_or_null("StageManager")
	fx = root.get_node_or_null("GameFX")
	var pid: int = OS.get_process_id()
	# per-process temp files (the owner's save, settings and unlocks are never read or written)
	tmp = ["user://test_hud_overlap_settings_%d.cfg" % pid, "user://test_hud_overlap_story_%d.cfg" % pid,
		"user://test_hud_overlap_unlocks_%d.cfg" % pid, "user://test_hud_overlap_chapters_%d.cfg" % pid,
		"user://test_hud_overlap_backup_%d.cfg" % pid]
	fx.set("settings_path", tmp[0])
	sd.set("save_path", tmp[1])
	sd.set("nav_enabled", false)
	StoryChapters.unlocks_path = tmp[2]
	StoryChapters.chapters_path = tmp[3]
	StoryChapters.backup_path = tmp[4]
	StoryRankCard.skip_all = true
	dump = OS.get_environment("HUD_OVERLAP_DUMP") == "1"
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	root.size = SIZES[0]
	print("--- TEST HUD OVERLAP ---")


func frames(n: int) -> void:
	for i: int in range(n):
		await process_frame


func free_camera(_on: bool) -> void:
	pass


func _process(_d: float) -> bool:
	if done:
		return true
	if not started:
		started = true
		_run()
	return false


func _rows() -> Array:
	var only: PackedStringArray = OS.get_environment("HUD_OVERLAP_ONLY").replace(" ", "").split(",", false)
	var out: Array = []
	for e: Dictionary in EXTRA:
		out.append(e.duplicate(true))
	for row: Dictionary in Table.SHOTS:
		if String(row["group"]) != "story" or not bool(row.get("hud", false)):
			continue
		if String(row.get("scene", "")) == "stage" or String(row.get("scene", "")) == "horror":
			continue   # the old study stages and the Night Building have their own HUD (not slot layers)
		var r: Dictionary = row.duplicate(true)
		if not r.has("steps") and String(r.get("scene", "")) == "story":   # a row that reuses the session of a HUD-off row
			r["steps"] = [["marker", String(r["beat"])], ["until", "mission:*", 600], ["run", 120]]
		out.append(r)
	for b: String in MORE_ROAM:
		out.append({"id": b, "scene": "story", "beat": b, "steps": [["marker", b], ["until", "mission:*", 600], ["run", 120]]})
	for b2: String in MORE_LAIR:
		out.append({"id": b2, "scene": "lair", "beat": b2, "steps": [["until", "mission:*", 600], ["run", 120]]})
	if not only.is_empty():
		out = out.filter(func(r: Dictionary) -> bool: return String(r["id"]) in only)
	return out


func _key(s: Dictionary) -> String:
	return "%s|%s|%s|%s" % [String(s.get("scene", "roam")), String(s.get("beat", "")), String(s.get("session", "")), String(s.get("style", "vice"))]


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ops = OpsScript.new()
	ops.set("t", self)
	await frames(2)
	if String(fx.get("art_style")) != "vice":
		fx.call("set_art_style", "vice", false)
	var key: String = ""
	for s: Dictionary in _rows():
		var id: String = String(s["id"])
		var k: String = _key(s)
		if k != key or bool(s.get("roam", false)):
			await _close()
			if String(fx.get("art_style")) != String(s.get("style", "vice")):
				fx.call("set_art_style", String(s.get("style", "vice")), false)   # in memory only
			var ok: bool = await ops.call("open_session", s)
			if not ok:
				failures.append("%s: the session did not open" % id)
				key = ""
				continue
			key = k
		ops.call("show_hud")
		await ops.call("pre_steps", s)
		if not await _steps(s, s.get("steps", [])):
			failures.append("%s: staging failed" % id)
			await _close()
			key = ""
			continue
		var mission: Node = ops.call("_mission")
		var in_mission: bool = mission != null and is_instance_valid(mission)
		if not bool(s.get("roam", false)) and not in_mission:
			failures.append("%s: no mission is running after the steps" % id)
		if s.has("side"):
			await _check_side(s["side"])
			continue
		if s.has("w10"):
			await _check_w10(id)
			continue
		await _check_state(id, in_mission)
		if in_mission and ops.get("sr") != null:
			await _check_fail_card(id)
	await _close()
	fx.call("set_art_style", "vice", false)
	for p: String in tmp:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	print("  %d states, %d units checked, the flow counter in %d" % [states, units_checked, flow_seen])
	if flow_seen == 0 and OS.get_environment("HUD_OVERLAP_ONLY") == "":
		failures.append("no state showed the fight's flow counter (CombatFlow): the guard did not measure it")
	if failures.is_empty():
		print("✅ SUCCESS: NO HUD ELEMENT COVERS ANOTHER IN STORY FREE ROAM OR IN ANY STORY MISSION (1280x720 and 1280x800)")
		_finish(0)
	else:
		for f: String in failures:
			print("  ✗ ", f)
		print("❌ FAILED: %d HUD overlaps / layout problems" % failures.size())
		_finish(1)


func _finish(code: int) -> void:
	done = true
	Engine.time_scale = 1.0
	paused = false
	quit(code)


func _close() -> void:
	if scene != null and is_instance_valid(scene):
		await ops.call("close_session")
	scene = null
	places.clear()
	Engine.time_scale = 1.0
	paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await frames(3)


func _steps(s: Dictionary, list: Array) -> bool:
	for st: Variant in list:
		var step: Array = st
		var name: String = "op_" + String(step[0])
		if not ops.has_method(name):
			return false
		var r: Variant = await ops.callv(name, [s] + step.slice(1))
		if r is bool and not bool(r):
			print("  op %s failed" % str(step).substr(0, 120))
			return false
	return true


# ---------------------------------------------------------------------------------------------------------------
# Worst case
# ---------------------------------------------------------------------------------------------------------------
func _force(in_mission: bool) -> void:
	var mission: Node = ops.call("_mission")
	if in_mission and mission is StoryMission:
		var m: StoryMission = mission
		m.radio_as("anh_duy", LONG_RADIO, LONG_DICH, 30.0)
		if m.radio_typer != null:
			m.radio_typer.step(30.0)
		if m.hud_prompt != null and not m.hud_prompt.visible:
			m.set_prompt(LONG_PROMPT)
		var top: Node = m.hud.get_node_or_null("Top") if m.hud else null
		if top is CanvasItem and (top as CanvasItem).visible:
			m.set_info(LONG_INFO)
			m.set_meter(60.0)
	var sr: Node = ops.get("sr")
	if sr != null and is_instance_valid(sr):
		sr.call("toast", LONG_TOAST, "")
		(sr.get("toast_typer") as StoryRadio).step(30.0)
		sr.call("show_objective", LONG_OBJECTIVE)
	var roam: Node = ops.get("roam")
	if roam != null and is_instance_valid(roam):
		var vh: ViceHUD = roam.get("vice_hud")
		if vh:
			vh.set_stars(3, "CÔNG AN ĐỂ Ý")
			vh.set_objective(LONG_OBJECTIVE + " · 1 250 m")
			vh.reset_area()
			vh.show_area(LONG_AREA)
			vh.show_vehicle("Xe máy")
		var pl: Node = roam.get("player")
		if pl:
			pl.set("stamina", 0.5)
	for n: Node in root.find_children("*", "RouteGuide", true, false):
		var g: RouteGuide = n as RouteGuide
		if g.hud != null and g.hud.visible and g.turn_slot != null:
			g.turn_visible = true
			g.turn_text = RouteGuide.T_SHARP_RIGHT
			g.turn_dist_text = "120 m"
			g.turn_slot.visible = true
	if scene != null and is_instance_valid(scene) and "objective_label" in scene and scene.get("objective_label") is Label:
		(scene.get("objective_label") as Label).text = LONG_OBJECTIVE   # a lair scene's objective
	_force_flow()


## Wave 10 fight2: in a running fight the flow counter at its widest (full: gold, 34 px, "x12" on Thường) beside the HP panel.
func _force_flow() -> void:
	for n: Node in root.find_children("*", "CombatHUD", true, false):
		var h: CombatHUD = n as CombatHUD
		if h.visible and h.combat != null and h.combat.fight_active and h.combat.flow.enabled:
			h.combat.flow.add(maxi(h.combat.flow.threshold - h.combat.flow.count, 1))


## A villain intro card (it pauses the tree) or a chase's letterboxed cameo is a short cinematic moment over a frozen
## HUD: the state is checked once it is over.
func _wait_cards() -> void:
	for i: int in range(60):
		var busy: bool = not root.find_children("*", "StoryVillainCard", true, false).is_empty()
		for n: Node in root.find_children("*", "BikeHUD", true, false):
			if (n as BikeHUD).letterboxed:
				busy = true
		if not busy:
			return
		await create_timer(0.25).timeout


func _check_state(id: String, in_mission: bool) -> void:
	await _wait_cards()
	_force(in_mission)
	for sz: Vector2i in SIZES:
		root.size = sz
		await frames(4)
		_force(in_mission)      # the layers refresh their own text every few frames: force again, then lay out
		await create_timer(0.45).timeout          # the place name fades in over 0.3 s
		_force_flow()                             # a hit in the wait empties the flow
		await frames(2)
		HudSlots.layout_now()
		_check_now("%s @%dx%d" % [id, sz.x, sz.y], in_mission)
	root.size = SIZES[0]
	await frames(2)


## The free-roam side activities (a bike takedown, a delivery, a Vovinam street fight, a night race): each started from
## the story's side-activity manager, checked like a mission (the free-roam layer quiet), then ended.
func _check_side(ids: Array) -> void:
	var sr: Node = ops.get("sr")
	var roam: Node = ops.get("roam")
	var sa: Node = sr.get("side_activities") if sr else null
	if sa == null:
		failures.append("side activities: no manager in story free roam")
		return
	for id: String in ids:
		if bool(StorySideActivities.spot(id).get("night", false)):
			roam.call("set_time_of_day", "night")
		if not bool(sa.call("start", id)):
			failures.append("side %s: did not start" % id)
			continue
		await frames(30)
		await create_timer(0.5).timeout
		await _check_state("side_" + id, true)
		sa.call("_end_current")
		await frames(10)


## Wave 10 world2: the roadside story hook (RoamEvents' bottom-centre panel, both lines typed out) and then the
## "Bản kiểm điểm" sheet (ApologyNote, the second punishment), each over story free roam with its key hints and
## stamina bar: both are HudSlots claims, so neither may cover the hint, the stamina bar or anything else.
func _check_w10(id: String) -> void:
	var roam: Node = ops.get("roam")
	var ev: RoamEvents = RoamEvents.of(roam)
	if ev == null:
		failures.append("%s: no RoamEvents in story free roam" % id)
	else:
		var was: bool = ev.manual
		ev.manual = true                          # no 4 Hz tick: it would hide a hook the player is not standing at
		ev._show_hook(0)
		if not ev.hook_panel.visible or ev.hook_a.visible_ratio < 1.0:
			failures.append("%s: the story hook did not show" % id)
		await _check_state(id + "_hook", false)
		_clear_of_strip(id + "_hook", ev.hook_panel)
		if not _claimed(ev.hook_panel):
			failures.append("%s: the story hook panel is not a HudSlots claim" % id)
		ev._hide_hook()
		ev.manual = was
	var pl: Node = roam.get("player") if roam else null
	if not (pl is ThirdPersonController):
		failures.append("%s: no player for the apology note" % id)
		return
	var note := ApologyNote.new()
	note.name = "ApologyNote"
	roam.add_child(note)
	note.start(pl as ThirdPersonController, roam)
	await frames(4)
	await _check_state(id + "_note", false)
	_clear_of_strip(id + "_note", note.paper)
	if not _claimed(note.paper):
		failures.append("%s: the apology sheet is not a HudSlots claim" % id)
	note.finish()
	await frames(4)


## The explicit pair check (besides the general one): `c` is on screen and clear of the free-roam key hints and the
## stamina bar, and both of those are on screen too (else the state did not measure what it is for).
func _clear_of_strip(tag: String, c: Control) -> void:
	var roam: Node = ops.get("roam")
	if c == null or not c.is_visible_in_tree():
		failures.append("%s: the panel is not on screen" % tag)
		return
	for m: String in ["hint_holder", "stamina_bar"]:
		var o: Control = roam.get(m) as Control
		if o == null or not o.is_visible_in_tree():
			failures.append("%s: %s is not on screen: the state does not measure the bottom strip" % [tag, m])
		elif _inner(c.get_global_rect()).intersects(_inner(o.get_global_rect())):
			failures.append("%s: %s %s covers %s %s" % [tag, c.name, c.get_global_rect(), m, o.get_global_rect()])


func _claimed(c: Control) -> bool:
	var m: HudSlots = HudSlots.instance()
	if m == null:
		return false
	for k: Variant in m.claims:
		if k.c == c:
			return true
	return false


## THỬ LẠI card over a failed roam mission: the card and its buttons are inside the screen; nothing is checked under it.
func _check_fail_card(id: String) -> void:
	var m: Node = ops.call("_mission")
	if not (m is StoryMission) or (m as StoryMission).state != "running":
		return
	(m as StoryMission).fail("Trúng đạn gục rồi! Lý do thua dài để thẻ xuống dòng: bảo vệ rọi đèn pin đúng lúc bạn thò đầu ra.")
	await frames(6)
	var sr: Node = ops.get("sr")
	var card: CanvasLayer = sr.get("fail_ui") if sr else null
	if card == null or not card.visible:
		failures.append("%s: the fail card did not show" % id)
		return
	var vp := Rect2(Vector2.ZERO, root.get_visible_rect().size)
	for c: Node in card.find_children("*", "Control", true, false):
		var ctl: Control = c
		if ctl.is_visible_in_tree() and (ctl is Button or ctl is PanelContainer or (ctl is Label and (ctl as Label).text != "")):
			if not vp.grow(1.0).encloses(ctl.get_global_rect()):
				failures.append("%s fail card: %s %s leaves the screen" % [id, ctl.name, ctl.get_global_rect()])
	states += 1


# ---------------------------------------------------------------------------------------------------------------
# Units
# ---------------------------------------------------------------------------------------------------------------
func _units() -> Array:
	var out: Array = []
	var vp: Vector2 = root.get_visible_rect().size
	for n: Node in root.find_children("*", "CanvasLayer", true, false):
		var cl: CanvasLayer = n
		if not cl.visible or _hidden_above(cl):
			continue
		for ch: Node in cl.get_children():
			_collect(ch, vp, out)
	return out


func _hidden_above(n: Node) -> bool:
	var p: Node = n.get_parent()
	while p != null:
		if p is CanvasLayer and not (p as CanvasLayer).visible:
			return true
		if p is CanvasItem and not (p as CanvasItem).visible:
			return true
		p = p.get_parent()
	return false


func _collect(n: Node, vp: Vector2, out: Array) -> void:
	if n is CanvasLayer:
		return                                    # a nested layer is walked by _units itself
	if not (n is Control):
		for ch: Node in n.get_children():
			_collect(ch, vp, out)
		return
	var c: Control = n
	if not c.visible or c.modulate.a < 0.05 or String(c.name) in SKIP_NAMES:
		return
	var r: Rect2 = c.get_global_rect()
	var full: bool = r.size.x >= vp.x * 0.7 and r.size.y >= vp.y * 0.6
	var is_unit: bool = false
	if c is Label:
		if (c as Label).text.strip_edges() != "":
			out.append([c, _label_rect(c as Label)])
		return
	if c is PanelContainer or c is Button or c is ProgressBar or c is TextureRect or c is Panel:
		is_unit = true
	elif c is ColorRect:
		is_unit = (c as ColorRect).color.a > 0.05
	elif not (c is Container) and c.get_script() != null and c.get_child_count() == 0:
		is_unit = true                            # a custom-drawn widget (HP panel, weapon box, radar, stars)
	elif not (c is Container) and c.get_script() != null and c.get_child_count() > 0 and not full:
		is_unit = true                            # a custom-drawn panel with labels inside (the race panel)
	if is_unit:
		if not full and r.size.x > 2.0 and r.size.y > 2.0:
			out.append([c, r])
		return
	for ch: Node in c.get_children():
		_collect(ch, vp, out)


## The rect the text really covers (a centred label is often much wider than its text).
func _label_rect(l: Label) -> Rect2:
	var r: Rect2 = l.get_global_rect()
	if l.autowrap_mode != TextServer.AUTOWRAP_OFF:
		return r
	var f: Font = l.get_theme_font("font")
	if f == null:
		return r
	var ts: Vector2 = f.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size"))
	var w: float = minf(ts.x, r.size.x) if r.size.x > 2.0 else ts.x
	var x: float = r.position.x
	match l.horizontal_alignment:
		HORIZONTAL_ALIGNMENT_CENTER:
			x = r.position.x + (r.size.x - w) * 0.5
		HORIZONTAL_ALIGNMENT_RIGHT:
			x = r.end.x - w
	var h: float = minf(ts.y, r.size.y) if r.size.y > 2.0 else ts.y
	var y: float = r.position.y
	match l.vertical_alignment:
		VERTICAL_ALIGNMENT_CENTER:
			y = r.position.y + (r.size.y - h) * 0.5
		VERTICAL_ALIGNMENT_BOTTOM:
			y = r.end.y - h
	return Rect2(x, y, w, h)


func _check_now(tag: String, in_mission: bool) -> void:
	states += 1
	var vp := Rect2(Vector2.ZERO, root.get_visible_rect().size)
	var units: Array = _units()
	units_checked += units.size()
	for u: Array in units:
		if String((u[0] as Node).name) == "CombatFlow":
			flow_seen += 1
			break
	if dump:
		print("  [%s] %d units" % [tag, units.size()])
		for u: Array in units:
			print("      %s %s" % [str((u[0] as Node).get_path()).right(70), u[1]])
	for p: String in HudSlots.problems():
		failures.append("%s: HudSlots: %s" % [tag, p])
	for i: int in units.size():
		var a: Rect2 = units[i][1]
		var an: Control = units[i][0]
		if not vp.grow(1.0).encloses(a):
			failures.append("%s: %s %s leaves the screen" % [tag, _short(an), a])
		for j: int in range(i + 1, units.size()):
			var bn: Control = units[j][0]
			if an.is_ancestor_of(bn) or bn.is_ancestor_of(an):
				continue
			if an.get_parent() == bn.get_parent() and an.get_parent() is Container:
				continue                          # siblings of one container: it lays them out (tight line spacing)
			if _inner(a).intersects(_inner(units[j][1])):
				failures.append("%s: %s %s covers %s %s" % [tag, _short(an), a, _short(bn), units[j][1]])
	if in_mission:
		var roam: Node = ops.get("roam")
		var sr: Node = ops.get("sr")
		if roam != null and is_instance_valid(roam):
			var vh: ViceHUD = roam.get("vice_hud")
			if vh and (vh.top_column.is_visible_in_tree() or vh.story_column.is_visible_in_tree() or vh.area_column.is_visible_in_tree()):
				failures.append("%s: the free-roam columns (clock / money, day chip / objective, place name) show during a mission" % tag)
			if sr != null and is_instance_valid(sr) and (sr.get("objective_line") as Control).is_visible_in_tree():
				failures.append("%s: the classic free-roam objective shows during a mission" % tag)
			var hint: Label = roam.get("hint_label")
			if hint and hint.is_visible_in_tree() and hint.text.begins_with("[WASD]"):
				failures.append("%s: the free-roam key list shows during a mission: %s" % [tag, hint.text])
		if sr != null and is_instance_valid(sr) and (sr.get("objective_panel") as Control).is_visible_in_tree():
			failures.append("%s: the 6 s free-roam objective bar shows under the mission HUD" % tag)


## The rect 1 px in on every side (a thin rule keeps a zero size: Rect2.grow(-1) would make it negative).
static func _inner(r: Rect2) -> Rect2:
	return Rect2(r.position + Vector2.ONE, Vector2(maxf(r.size.x - 2.0, 0.0), maxf(r.size.y - 2.0, 0.0)))


func _short(c: Node) -> String:
	var p: String = str(c.get_path())
	var parts: PackedStringArray = p.split("/")
	return "/".join(parts.slice(maxi(0, parts.size() - 3)))
