# File: res://tests/test_community_service.gd
# Headless test of Phase W community service (spec W-D8, section 5, section 7): the chore puts the player in an orange
# vest, 8 rubbish bags 4-10 m around a bin and a supervising officer who says meme lines; walking onto a bag carries it,
# walking to the bin drops it; 8 drops complete it (vest gone); running out of the 120 s restarts it with 2 bags fewer, never
# fewer than 2 (no softlock); Esc cannot skip it; the street spot is a verge beside Nguyễn Xiển and the campus spot is the
# parking. Part B (FreeRoam, crowd off): busted on campus -> cutscene skipped -> chore at the campus parking with weapons and
# the bike locked -> 8 bags -> wanted level cleared, player beside his parked bike, weapons free again.
# w10-world2: N (arena) "Bản kiểm điểm" (ApologyNote): controls off, a supervising officer, the paper; TypingCore order,
# a wrong letter clears the word, Backspace, the keys through _input; out of time one line fewer, never fewer than one;
# done: completed, controls back. V (FreeRoam): the street chore at the nearest verge of the bust, clear of the stages.
# Counts physics frames (Engine.max_fps = 60).
# Run:  godot --headless --path . --script tests/test_community_service.gd
extends SceneTree

const World: Script = preload("res://tests/support/mayhem_world.gd")

var fails: Array[String] = []
var frames: int = 0
var phase: String = ""
var t0: int = 0
var started: bool = false
var arena: Node3D
var player: ThirdPersonController
var svc: CommunityService
var done_n: int = 0
var restarts: Array[int] = []
var step_i: int = 0
var roam: Node3D
var note: ApologyNote
var note_done: int = 0
var note_restarts: Array[int] = []
var note_words: int = 0


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)
		print("  ✗ ", msg)


func _initialize() -> void:
	Engine.max_fps = 60
	CharacterBuilder.ps2 = true
	CharacterBuilder.toon = false
	CharacterBuilder.head_scale_default = 1.0
	print("--- TEST COMMUNITY SERVICE ---")
	var md: MapData = MapData.load_default()
	var sc: Vector3 = CommunityService.street_center(md)
	_check(WeaponMath.flat(sc, Vector3(CommunityService.STREET_NEAR.x, 0.0, CommunityService.STREET_NEAR.y)) < 60.0, "the street chore is on the Nguyễn Xiển verge (%s)" % sc)
	var lm: Array = md.landmark("campus_parking_center")
	_check(CommunityService.campus_center(md).is_equal_approx(Vector3(float(lm[0]), 0.0, float(lm[1]))), "the campus chore is at the campus parking")
	physics_frame.connect(_on_physics)


func _next(p: String) -> void:
	phase = p
	t0 = frames


func _new_service() -> CommunityService:
	var s := CommunityService.new()
	s.name = "Service"
	arena.add_child(s)
	s.start(player, null, null, false, Vector3.ZERO)
	s.completed.connect(func() -> void: done_n += 1)
	s.restarted.connect(func(n: int) -> void: restarts.append(n))
	return s


## One bag per two frames: even frames step onto the next bag, odd frames walk it to the bin.
func _deliver(s: CommunityService, ply: ThirdPersonController) -> void:
	if step_i % 2 == 0:
		if not s.bags.is_empty():
			ply.teleport(s.bags[0].global_position, 0.0)
	else:
		ply.teleport(s.bin.global_position + Vector3(0.6, 0.0, 0.0), 0.0)
	step_i += 1


func _on_physics() -> void:
	frames += 1
	if not started:
		started = true
		arena = Node3D.new()
		root.add_child(arena)
		World.floor_box(arena)
		player = World.player(arena, Vector3(5.0, 0.0, 5.0), 0.0)
		svc = _new_service()
		_check(player.global_position.distance_to(Vector3.ZERO) < 0.2, "the player is moved to the chore spot")
		_check(player.model.find_child("ServiceVest", true, false) != null, "the player wears the orange vest")
		_check(svc.supervisor != null and svc.supervisor.state == Officer.State.SUPERVISE, "a supervising officer watches")
		_check(svc.bags.size() == CommunityService.BAGS and svc.total == 8 and is_equal_approx(svc.time_left, CommunityService.TIME_S), "8 bags, 120 s")
		var ring: bool = true
		for b: Node3D in svc.bags:
			var d: float = WeaponMath.flat(b.global_position, svc.center)
			ring = ring and d >= CommunityService.RING_MIN - 0.01 and d <= CommunityService.RING_MAX + 0.01
		_check(ring, "bags lie 4-10 m around the chore spot")
		_check(not svc.has_method("_input") and not svc.has_method("_unhandled_input"), "no input handler: Esc cannot skip the chore")
		svc.set("_line_t", 0.01)
		_next("lines")
		return
	var t: int = frames - t0
	match phase:
		"lines":
			if t == 3:
				_check(CommunityService.LINES.has(svc.supervisor.bubble.text) and svc.supervisor.bubble.visible, "the supervisor says a meme line")
				step_i = 0
				_next("deliver")
		"deliver":
			if done_n == 1:
				_check(step_i == 16, "8 bags in the bin complete the chore (%d steps)" % step_i)
				_next("after")
				return
			if step_i == 0:
				_check(svc.carrying == null, "test setup: empty hands")
			if step_i == 1:
				_check(svc.carrying != null and svc.carrying.get_parent() == player.model, "stepping onto a bag picks it up (carried in front)")
			_deliver(svc, player)
			if t == 60:
				_check(false, "the chore did not complete (%d / %d)" % [svc.delivered, svc.total])
				_next("after")
		"after":
			if t == 2:
				_check(player.model.find_child("ServiceVest", true, false) == null, "the vest comes off")
				svc = _new_service()
				svc.time_left = 0.05
			if t == 8:
				_check(restarts.size() == 1 and restarts[0] == 6 and svc.bags.size() == 6 and svc.delivered == 0, "time out: restarts with 6 bags (%s)" % str(restarts))
				svc.time_left = 0.05
			if t == 14:
				svc.time_left = 0.05
			if t == 20:
				svc.time_left = 0.05
			if t == 26:
				_check(restarts.size() == 4 and restarts[1] == 4 and restarts[2] == 2 and restarts[3] == 2, "... then 4, 2 and never fewer than 2 (%s)" % str(restarts))
				svc.finish()
				_start_note()
				_next("note")
		"note":
			_part_note(t)
		"b":
			_part_b(t)


func _start_note() -> void:
	player.teleport(Vector3(2.0, 0.0, 2.0), 0.0)
	note = ApologyNote.new()
	note.name = "Note"
	arena.add_child(note)
	note.completed.connect(func() -> void: note_done += 1)
	note.restarted.connect(func(n: int) -> void: note_restarts.append(n))
	note.word_done.connect(func(_w: String) -> void: note_words += 1)
	note.start(player, null, "police")
	_check(not player.controls_enabled and note.supervisor != null and note.supervisor.state == Officer.State.SUPERVISE, "the note: controls off, a supervising officer")
	_check(note.paper != null and note.title_label.text == ApologyNote.TITLE and note.lines_total == 3 and is_equal_approx(note.time_left, ApologyNote.TIME_S),
		"the paper \"%s\", 3 lines, 45 s" % ApologyNote.TITLE)
	_check(String(note.next_word().get("word", "")) == "em", "the first word first")
	_check(not note.type_char("x") and note.mistakes == 1 and note.typed == "", "a wrong letter: a mistake, the word starts again")
	note.type_char("e")
	note.backspace()
	_check(note.typed == "", "Backspace")
	var ev := InputEventKey.new()
	ev.keycode = KEY_E
	ev.unicode = 101
	ev.pressed = true
	note._input(ev)
	_check(note.typed == "e", "a letter key through _input")
	note.type_text("m" + ApologyNote.LINES[0].substr(2))
	_check(note.line_i == 1 and note_words == ApologyNote.LINES[0].split(" ", false).size(), "line 1 typed word by word (TypingCore order)")
	_check(note.line_bbcode().begins_with("[u][b]"), "the next word underlined")
	note.time_left = 0.05


func _part_note(t: int) -> void:
	if t == 6:
		_check(note_restarts.size() == 1 and note_restarts[0] == 2 and note.line_i == 0 and note.lines_total == 2, "out of time: again with 2 lines (%s)" % str(note_restarts))
		note.time_left = 0.05
	if t == 12:
		note.time_left = 0.05
	if t == 18:
		_check(note_restarts.size() == 3 and note_restarts[1] == 1 and note_restarts[2] == 1, "... then 1, never fewer (%s)" % str(note_restarts))
		note.type_text(ApologyNote.LINES[0])
		_check(note_done == 1 and note.done and player.controls_enabled, "the last line typed: completed, controls back")
	if t == 20:
		_check(not is_instance_valid(note), "the note frees itself")
		_start_b()


func _start_b() -> void:
	for pair: Array in [["StageManager", "res://scripts/StageManager.gd"], ["GameFX", "res://scripts/GameFX.gd"]]:
		if not root.has_node(pair[0]):
			var n: Node = (load(pair[1]) as Script).new()
			n.name = pair[0]
			root.add_child(n)
	arena.queue_free()
	roam = (load("res://scenes/FreeRoam.tscn") as PackedScene).instantiate()
	roam.set("crowd_enabled", false)
	root.add_child(roam)
	_next("b")


func _part_b(t: int) -> void:
	var w: WantedDirector = roam.get("wanted")
	var pl: ThirdPersonController = roam.get("player")
	var bike: Node3D = roam.get("bike")
	if t == 60:
		roam.call("mount_bike")
	if t == 64:
		roam.call("dismount_bike")
		_check(bool(roam.get("bike_parked")), "test setup: the bike is parked near BE6")
		w.cine_opts = {"manual": true, "music": false}
		w.stamp_manual = true
		(roam.get("weapons") as WeaponDirector).equip(WeaponData.Slot.PISTOL)
		var cc: Vector2 = FPTUCampusBuilder.ring_courtyard_rect().get_center()
		var c3: Vector3 = FPTUCampusBuilder.real_plot_transform() * Vector3(cc.x, 0.0, cc.y)
		var spot: Variant = roam.call("find_free_spot", c3, 0.0, 8)
		pl.teleport((spot if spot is Vector3 else c3) + Vector3(0.0, 0.05, 0.0), 0.0)
	if t == 70:
		w.add_heat(4.0)
		var near: Variant = roam.call("find_free_spot", pl.global_position + Vector3(1.0, 0.0, 0.0), pl.global_position.y, 2)
		w.spawn_officer("guard", near if near is Vector3 else pl.global_position + Vector3(1.0, 0.0, 0.0))
	if t > 70 and w.busts == 1 and w.state == "stamp":
		w.stamp.step_real(1.1)
		var cp: CinePlayer = roam.get("cine_player")
		if cp:
			cp.force_skip_hold = true
			var n: int = 0
			while roam.get("cine_player") != null and n < 200:
				cp.step(1.0 / 60.0)
				n += 1
		var s: CommunityService = w.service
		_check(w.state == "service" and s != null and s.on_campus, "busted on campus -> community service on campus")
		_check(s != null and WeaponMath.flat(pl.global_position, CommunityService.campus_center(roam.get("md"))) < 15.0, "the chore is at the campus parking")
		_check(pl.model.find_child("ServiceVest", true, false) != null, "orange vest on")
		var ww: WeaponWheel = roam.get("weapon_wheel")
		ww.manual = true
		ww.press()
		ww.step_real(0.2)
		_check(not ww.is_open(), "weapons are locked during the chore")
		roam.call("toggle_bike")
		_check(not bool(roam.get("mounted")), "the bike is locked during the chore")
		var vh: ViceHUD = roam.get("vice_hud")
		_check(vh == null or not vh.stars.visible, "no wanted stars on the HUD during the chore")
		set_meta("svc_t", t)
		step_i = 0
		set_meta("svc_t", t)
	if has_meta("svc_t") and w.state == "service":
		if t == int(get_meta("svc_t")) + 1:
			var wd: WeaponDirector = roam.get("weapons")
			_check(wd.held != null and not wd.held.visible, "the locked pistol is not shown in the hand during the chore (R5-M3)")
		_deliver(w.service, pl)
	if has_meta("svc_t") and w.state == "free" and not has_meta("done_b"):
		set_meta("done_b", true)
		_check(w.stars == 0 and w.heat == 0.0, "finishing clears the wanted level")
		_check(WeaponMath.flat(pl.global_position, bike.global_position) < 3.0, "the player is put beside his bike (%.1f m)" % WeaponMath.flat(pl.global_position, bike.global_position))
		set_meta("free_t", t)
	if has_meta("free_t") and t == int(get_meta("free_t")) + 3:
		_check(pl.model.find_child("ServiceVest", true, false) == null, "the vest is gone")
		var ww2: WeaponWheel = roam.get("weapon_wheel")
		ww2.press()
		ww2.step_real(0.2)
		_check(ww2.is_open(), "the weapons are free again")
		ww2.cancel()
		ww2.step_real(0.2)
		var wd2: WeaponDirector = roam.get("weapons")
		_check(wd2.held != null and wd2.held.visible, "the pistol is back in the hand")
		_street_bags()
		_verge_bags()
		_finish()
	if t == 600 and not has_meta("done_b"):
		_check(false, "the FreeRoam service flow did not finish (state %s)" % w.state)
		_finish()


## R5-M4: the street chore (Nguyễn Xiển verge) in the real FreeRoam: every bag on dry free ground, none on the carriageway.
func _street_bags() -> void:
	var md: MapData = roam.get("md")
	var s2 := CommunityService.new()
	s2.name = "StreetService"
	roam.add_child(s2)
	s2.start(roam.get("player"), roam, md, false)
	var fr: Dictionary = CommunityService.street_frame(md)
	var pts: PackedVector2Array = fr["points"]
	var half_w: float = float(fr["half_w"])
	var all_free: bool = true
	var off_road: bool = true
	var worst: float = INF
	for b: Node3D in s2.bags:
		var p: Vector3 = b.global_position
		all_free = all_free and roam.call("free_spot_at", p, p.y) != null
		var d: float = INF
		for i: int in range(pts.size() - 1):
			d = minf(d, Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), pts[i], pts[i + 1]).distance_to(Vector2(p.x, p.z)))
		worst = minf(worst, d - half_w)
		off_road = off_road and d >= half_w + 0.3
	_check(s2.bags.size() == CommunityService.BAGS and all_free, "street chore: every bag on dry, free ground")
	_check(off_road, "street chore: no bag on the Nguyễn Xiển carriageway (closest %.1f m past the edge)" % worst)
	s2.queue_free()


## w10-world2: busted away from Nguyễn Xiển, the chore is on the verge of the nearest rideable road, clear of the stages.
func _verge_bags() -> void:
	var md: MapData = roam.get("md")
	var cine: PackedVector2Array = NightRoads.cine_clear_points()
	for near: Vector3 in [Vector3(3000.0, 0.0, -60.0), Vector3(2140.0, 0.0, 150.0)]:
		var s3 := CommunityService.new()
		s3.name = "VergeService"
		roam.add_child(s3)
		s3.start(roam.get("player"), roam, md, false, null, near)
		var c: Vector3 = s3.center
		var gap: float = INF
		for q: Vector2 in cine:
			gap = minf(gap, q.distance_to(Vector2(c.x, c.z)))
		var pts: PackedVector2Array = s3.frame.get("points", PackedVector2Array())
		var half_w: float = float(s3.frame.get("half_w", 4.0))
		var free_ok: bool = true
		var off_road: bool = true
		for b: Node3D in s3.bags:
			var p: Vector3 = b.global_position
			gap = minf(gap, CommunityService.cine_gap(p))
			free_ok = free_ok and roam.call("free_spot_at", p, p.y) != null
			var d: float = INF
			for i: int in range(pts.size() - 1):
				d = minf(d, Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), pts[i], pts[i + 1]).distance_to(Vector2(p.x, p.z)))
			off_road = off_road and d >= half_w + 0.3
		var far_ns: bool = WeaponMath.flat(c, CommunityService.street_center(md)) > 100.0
		_check(far_ns and WeaponMath.flat(c, near) < 160.0, "busted at %s: the chore on the nearest verge (%.0f m away), not Nguyễn Xiển" % [near, WeaponMath.flat(c, near)])
		_check(gap >= NightRoads.CINE_CLEAR + 1.0, "busted at %s: the chore and its bags %.0f m clear of the stages (%.1f)" % [near, NightRoads.CINE_CLEAR + 1.0, gap])
		_check(free_ok and off_road and s3.bags.size() == CommunityService.BAGS, "busted at %s: the bags on free ground off that road" % near)
		s3.finish()


func _finish() -> void:
	Engine.time_scale = 1.0
	if fails.is_empty():
		print("✅ SUCCESS: COMMUNITY SERVICE (vest, bags, bin, supervisor lines, completion, restart with fewer bags, spots, FreeRoam flow with locks and bike placement)")
		quit(0)
	else:
		print("❌ FAILED: %d issues" % fails.size())
		quit(1)
