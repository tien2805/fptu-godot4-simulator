# File: res://tests/test_hide_spots.gd
# Headless test of HideSpots and ZoneRules (Wave 10 stream world2, spec 10.3 "Hide" and the zone rule "Dắt xe").
# U: the table: about 40 spots (8 BE6, 10 campus, the rest at the bus stops), unique ids, known kinds, every spot
#    NightRoads.CINE_CLEAR + 1 m from every baked stage, outside home's BE6 disc (60 m), the landmarks' keep-outs and the
#    carriageways; keepout() one disc per spot.
# H (a stub roam, WantedDirector ticked by hand): no [E] "Núp" without stars; hiding unseen (Interact.press): hidden, the
#    player off, the peek camera, the lose timer three times as fast (the star drops at a third of LOSE_S), "Ra khỏi chỗ
#    núp" and out at the exit point; hiding while a guard sees him: found after 2 s, "Ra đi em" from the guard; [E] leaves,
#    [F] is swallowed, mouse look; a mission start puts him out; refused on the bike.
# Z: the zone rule: 1.5 heat at once above 15 km/h within 25 m of the BE6 door, then every 3 s, the guard's line (the
#    hint without one), dat_xe and zone_heat; none at 10 km/h or on foot; off in a mission, a side activity, a cinematic,
#    in the room, in the shipper outfit and with a story marker in the zone; the campus courtyard, a new stay resets
#    zone_heat, leaving keeps it.
# F (the real FreeRoam, crowd off): HideSpots and ZoneRules attached, the shared meshes, the colliders, every exit
#    point free on the real map.
# Run:  bash tools/gdtest.sh tests/test_hide_spots.gd
extends SceneTree

const World: Script = preload("res://tests/support/mayhem_world.gd")

var fails: Array[String] = []
var frames: int = 0
var phase: String = ""
var t0: int = 0
var arena: Node3D
var player: ThirdPersonController
var wanted: WantedDirector
var stub: Node3D
var hs: HideSpots
var zr: ZoneRules
var bike: BikeStub
var roam: Node3D
var dat: Array = []


class BikeStub extends Node3D:
	var current_speed_ms: float = 0.0


class StoryStub extends Node:
	var marker_pos: Dictionary = {}


class SideStub extends Node:
	var current: Node = null


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)
		print("  ✗ ", msg)


func _initialize() -> void:
	Engine.max_fps = 60
	CharacterBuilder.ps2 = true
	CharacterBuilder.toon = false
	print("--- TEST HIDE SPOTS ---")
	_part_u()
	physics_frame.connect(_on_physics)


func _next(p: String) -> void:
	phase = p
	t0 = frames


func _on_physics() -> void:
	frames += 1
	if frames > 4000:
		_check(false, "watchdog (phase %s)" % phase)
		_finish()
		return
	var t: int = frames - t0
	match phase:
		"":
			_start_h()
			_next("h")
		"h":
			if t == 3:
				_part_h()
				_part_z()
				_start_f()
				_next("f")
		"f":
			if t == 60:
				_part_f()
				_finish()


# ---------------------------------------------------------------------------
func _part_u() -> void:
	var n: int = HideSpots.SPOTS.size()
	_check(n >= 38 and n <= 42, "about 40 spots (%d)" % n)
	var ids: Dictionary = {}
	var be6: int = 0
	var cam: int = 0
	var kinds_ok: bool = true
	for row: Array in HideSpots.SPOTS:
		ids[String(row[0])] = true
		be6 += 1 if String(row[0]).begins_with("be6_") else 0
		cam += 1 if String(row[0]).begins_with("campus_") else 0
		kinds_ok = kinds_ok and String(row[1]) in HideSpots.KINDS and row[2] is Vector2
	_check(ids.size() == n and kinds_ok, "unique ids, known kinds")
	_check(be6 == 8 and cam == 10, "8 at BE6, 10 on campus, the rest at the bus stops (%d, %d)" % [be6, cam])
	var cine: PackedVector2Array = NightRoads.cine_clear_points()
	var c6: Vector3 = BE6Site.center()
	var md: MapData = MapData.load_default()
	var ko: Array = Landmarks.keepout(md)
	var worst_cine: float = INF
	var worst_be6: float = INF
	var in_ko: Array[String] = []
	var on_road: Array[String] = []
	for row2: Array in HideSpots.SPOTS:
		var q: Vector2 = row2[2]
		for c: Vector2 in cine:
			worst_cine = minf(worst_cine, q.distance_to(c))
		worst_be6 = minf(worst_be6, q.distance_to(Vector2(c6.x, c6.z)))
		for d: Array in ko:
			if q.distance_to(d[0]) < float(d[1]):
				in_ko.append(String(row2[0]))
		for rd: Dictionary in md.roads():
			if int(rd.get("lanes", 0)) <= 0:
				continue
			var pts: PackedVector2Array = MapData.poly(rd.get("points", []))
			var half: float = float(rd.get("width", 4.0)) * 0.5
			for i: int in range(pts.size() - 1):
				if q.distance_to(Geometry2D.get_closest_point_to_segment(q, pts[i], pts[i + 1])) < half + 1.0:
					on_road.append(String(row2[0]))
					break
	_check(worst_cine >= NightRoads.CINE_CLEAR + 1.0, "every spot %.0f m clear of every baked stage (closest %.1f m)" % [NightRoads.CINE_CLEAR + 1.0, worst_cine])
	_check(worst_be6 >= 60.0, "outside home's BE6 disc (closest %.1f m from BE6Site.center())" % worst_be6)
	_check(in_ko.is_empty(), "outside the landmarks' keep-outs %s" % [in_ko])
	_check(on_road.is_empty(), "off the carriageways %s" % [on_road])
	var disc: Array = HideSpots.keepout(md)
	_check(disc.size() == n and (disc[0] as Array)[0] == HideSpots.SPOTS[0][2] and float((disc[0] as Array)[1]) == HideSpots.KEEP_R,
		"keepout(): one [centre, %.1f m] disc per spot" % HideSpots.KEEP_R)


# ---------------------------------------------------------------------------
func _start_h() -> void:
	arena = Node3D.new()
	root.add_child(arena)
	World.floor_box(arena)
	player = World.player(arena, Vector3.ZERO, 0.0)
	wanted = WantedDirector.new()
	wanted.name = "Wanted"
	arena.add_child(wanted)
	wanted.setup({"player": player, "is_campus_fn": func(_p: Vector3) -> bool: return true})
	wanted.spawning = false
	wanted.set_physics_process(false)
	stub = (load("res://tests/support/wanted_roam.gd") as Script).new()
	arena.add_child(stub)
	stub.set("player", player)
	stub.set("wanted", wanted)
	wanted.roam = stub
	bike = BikeStub.new()
	bike.name = "Bike"
	arena.add_child(bike)
	stub.set("bike", bike)
	var before: int = Interact.count()
	hs = HideSpots.attach(stub) as HideSpots
	_check(hs != null and hs.get_parent() == stub and hs.spots.size() == HideSpots.SPOTS.size(), "attach: the spots under the roam")
	_check(hs == null or Interact.count() == before + 1, "one Interact entry that follows the nearest spot (%d)" % (Interact.count() - before))
	if hs:
		hs.set_process(false)
		zr = ZoneRules.of(stub)
	_check(zr != null and zr.get_parent() == hs, "ZoneRules.of(roam): the child of HideSpots")
	_check(HideSpots.attach(Node3D.new()) == null, "no attach without a player and a WantedDirector")


func _part_h() -> void:
	if hs == null:
		return
	# spot 0 moved beside the arena origin (the table's real places are checked in U and F)
	hs.spots[0]["pos"] = Vector3(3.0, 0.0, 0.0)
	hs.spots[0]["yaw"] = 0.0
	hs.spots[1]["pos"] = Vector3(-3.0, 0.0, 4.0)
	hs.spots[1]["yaw"] = PI * 0.5
	player.teleport(Vector3(3.0, 0.0, 0.8), 0.0)
	hs.tick()
	_check(hs.near_i == -1, "no stars: no spot offered")
	var e0: Dictionary = Interact.best(Vector3(3.0, 0.0, 0.8), false, stub)
	_check(e0.is_empty() or String(e0.get("label", "")) != HideSpots.T_HIDE, "no stars: no [E] \"Núp\"")
	_check(not hs.hide_in(0), "no stars: hide_in refused")
	wanted.add_heat(4.0)
	wanted.tick(0.25)
	_check(wanted.stars == 1 and not wanted.seen_within(HideSpots.SEEN_R), "1 star, nobody sees him")
	stub.set("mounted", true)
	_check(not hs.hide_in(0), "refused on the bike")
	stub.set("mounted", false)
	hs.tick()
	_check(hs.near_i == 0, "the nearest spot within %.0f m is offered" % HideSpots.NEAR_R)
	var e1: Dictionary = Interact.best(player.global_position, false, stub)
	_check(String(e1.get("label", "")) == HideSpots.T_HIDE, "[E] \"%s\" at the spot (%s)" % [HideSpots.T_HIDE, e1.get("label", "")])
	Interact.press(player.global_position, false, stub)
	var vp_cam: Camera3D = player.get_viewport().get_camera_3d()
	_check(hs.is_hidden() and hs.hidden_i == 0 and wanted.hidden and is_equal_approx(wanted.hide_k, HideSpots.UNSEEN_K),
		"hidden unseen: the lose timer runs %.0f times as fast" % HideSpots.UNSEEN_K)
	_check(not player.visible and player.process_mode == Node.PROCESS_MODE_DISABLED and vp_cam == hs.peek.peek_cam, "the player off, the peek camera on")
	_check(is_equal_approx(wanted.lose_k(), HideSpots.UNSEEN_K), "lose_k() %.1f" % wanted.lose_k())
	_check(String(Interact.best(player.global_position, false, stub).get("label", "")) == HideSpots.T_LEAVE, "[E] \"%s\" while hidden" % HideSpots.T_LEAVE)
	var need: float = wanted.lose_s() / HideSpots.UNSEEN_K
	var secs: float = 0.0
	while wanted.stars > 0 and secs < 30.0:
		wanted.tick(0.25)
		secs += 0.25
	_check(wanted.stars == 0 and absf(secs - need) <= 0.3, "the star drops after %.2f s (LOSE_S / 3 = %.2f s)" % [secs, need])
	# mouse look and the keys
	var mm := InputEventMouseMotion.new()
	mm.relative = Vector2(-200.0, 0.0)
	hs._unhandled_input(mm)
	_check(absf(hs.peek.peek_cam.rotation.y) > 0.1, "mouse look turns the peek camera")
	hs._unhandled_input(_key(KEY_F))
	_check(hs.is_hidden(), "[F] is swallowed while hidden")
	hs._unhandled_input(_key(KEY_E))
	_check(not hs.is_hidden() and player.visible and player.process_mode == Node.PROCESS_MODE_INHERIT and not wanted.hidden, "[E] leaves")
	var out: Vector3 = Vector3(3.0, 0.0, 0.0) + Vector3(0.0, 0.0, -1.2)
	_check(WeaponMath.flat(player.global_position, out) < 0.05 and player.get_viewport().get_camera_3d() == player.camera,
		"out at the exit point in front, the player camera back")
	# hiding while a guard sees him: found after 2 s
	wanted.catch_enabled = false
	wanted.add_heat(4.0)
	var g: Officer = wanted.spawn_officer("guard", Vector3(12.0, 0.0, -1.2))
	for i: int in 6:
		wanted.tick(0.25)
	_check(wanted.seen and wanted.seen_within(HideSpots.SEEN_R) and not wanted.seen_within(5.0), "a guard 9 m away sees him (seen_within)")
	player.teleport(Vector3(3.0, 0.0, 0.8), 0.0)
	_check(hs.hide_in(0) and is_equal_approx(wanted.hide_k, 1.0), "hiding while seen: the lose timer at its normal speed")
	wanted.tick(0.25)
	_check(not wanted.seen and g != null and not g.sees_player, "hidden: nobody sees him, the guard lost sight")
	var t: float = 0.0
	while hs.is_hidden() and t < 5.0:
		hs._process(0.25)
		t += 0.25
	_check(not hs.is_hidden() and absf(t - HideSpots.FOUND_S) < 0.01 and hs.found_n == 1, "found after %.2f s" % t)
	_check(g != null and g.bubble.visible and g.bubble.text == HideSpots.T_FOUND, "the guard: \"%s\"" % HideSpots.T_FOUND)
	_check(player.visible and wanted.stars == 1, "out, still wanted")
	# a mission puts him out; busy refuses
	wanted.clear()
	if g != null and is_instance_valid(g):
		g.queue_free()
	wanted.add_heat(4.0)
	player.teleport(Vector3(-3.0, 0.0, 4.0), 0.0)
	hs.tick()
	_check(hs.near_i == 1, "the offered spot follows him")
	_check(hs.hide_in(1), "spot 1: hidden")
	stub.set("mission", true)
	hs.tick()
	_check(not hs.is_hidden() and player.visible, "a mission start puts him out")
	_check(not hs.hide_in(1), "refused in a mission")
	stub.set("mission", false)
	wanted.clear()
	wanted.catch_enabled = true


func _key(k: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = true
	return e


# ---------------------------------------------------------------------------
func _part_z() -> void:
	if zr == null:
		return
	zr.outfit_fn = func() -> String: return ""
	zr.dat_xe.connect(func(z: String, h: float) -> void: dat.append([z, h]))
	var door: Vector3 = BE6Site.door()
	_check(zr.zone_at(door) == "be6" and zr.zone_at(door + Vector3(24.0, 0.0, 0.0)) == "be6", "within 25 m of the BE6 door: \"be6\"")
	_check(zr.zone_at(door + Vector3(26.0, 0.0, 0.0)) != "be6", "26 m away: not \"be6\"")
	var rc: Rect2 = FPTUCampusBuilder.ring_courtyard_rect()
	var court: Vector3 = FPTUCampusBuilder.real_plot_transform() * Vector3(rc.get_center().x, 0.0, rc.get_center().y)
	_check(zr.zone_at(court) == "campus", "the campus courtyard: \"campus\"")
	var gate: Vector3 = FPTUCampusBuilder.real_plot_transform() * FPTUCampusBuilder.main_gate_local()
	_check(zr.zone_at(gate) == "", "the main gate is outside the courtyard")
	bike.position = door
	stub.set("mounted", true)
	bike.current_speed_ms = 20.0 / 3.6
	wanted.clear()
	var h0: float = wanted.heat
	zr.tick()
	_check(is_equal_approx(wanted.heat - h0, ZoneRules.HEAT) and zr.warnings == 1 and is_equal_approx(float(zr.zone_heat["be6"]), 1.5),
		"20 km/h at the BE6 door: 1.5 heat at once (zone_heat %.1f)" % float(zr.zone_heat["be6"]))
	_check(dat.size() == 1 and dat[0][0] == "be6" and is_equal_approx(float(dat[0][1]), 1.5) and wanted.last_cause == ZoneRules.CAUSE, "dat_xe(\"be6\", 1.5), the cause \"dat_xe\"")
	_check((stub.get("flashes") as Array).has(ZoneRules.T_HINT), "no guard near: the hint \"%s\"" % ZoneRules.T_HINT)
	for i: int in 11:
		zr.tick()
	_check(zr.warnings == 1, "nothing more within 3 s")
	zr.tick()
	_check(zr.warnings == 2 and is_equal_approx(float(zr.zone_heat["be6"]), 3.0), "again after 3 s (zone_heat %.1f)" % float(zr.zone_heat["be6"]))
	var g2: Officer = wanted.spawn_officer("guard", door + Vector3(6.0, 0.0, 0.0))
	for i: int in 12:
		zr.tick()
	_check(zr.warnings == 3 and g2 != null and g2.bubble.visible and g2.bubble.text == ZoneRules.T_LINE, "a guard near says \"%s\"" % ZoneRules.T_LINE)
	if g2 != null:
		wanted.clear()
		g2.free()
	# no heat: slow, on foot, and the gates
	var w0: int = zr.warnings
	bike.current_speed_ms = 10.0 / 3.6
	for i: int in 13:
		zr.tick()
	_check(zr.warnings == w0, "10 km/h: nothing")
	bike.current_speed_ms = 20.0 / 3.6
	stub.set("mounted", false)
	for i: int in 13:
		zr.tick()
	_check(zr.warnings == w0, "on foot: nothing")
	stub.set("mounted", true)
	var gates: Array = [
		["a mission", func(on: bool) -> void: stub.set("mission", on)],
		["a cinematic", func(on: bool) -> void: stub.set("cine_player", Node.new() if on else null)],
		["the room", func(on: bool) -> void: wanted.in_room_decay(on)],
		["the shipper outfit", func(on: bool) -> void: zr.outfit_fn = (func() -> String: return ZoneRules.SHIPPER) if on else (func() -> String: return "")],
		["a story marker in the zone", func(on: bool) -> void: _marker(Vector2(door.x + 5.0, door.z) if on else null)],
		["a side activity", func(on: bool) -> void: _side(on)],
	]
	for gt: Array in gates:
		(gt[1] as Callable).call(true)
		var w1: int = zr.warnings
		for i: int in 13:
			zr.tick()
		_check(zr.warnings == w1, "off with %s" % String(gt[0]))
		(gt[1] as Callable).call(false)
	_marker(Vector2(court.x, court.z))
	for i: int in 13:
		zr.tick()
	_check(zr.warnings > w0, "a story marker elsewhere does not turn the BE6 rule off")
	_marker(null)
	# the courtyard: a new stay resets zone_heat, leaving keeps it
	bike.position = court
	zr.tick()
	for i: int in 12:
		zr.tick()
	var ch: float = float(zr.zone_heat["campus"])
	_check(zr.zone == "campus" and is_equal_approx(ch, 3.0), "the courtyard: 1.5 heat every 3 s (%.1f)" % ch)
	bike.position = gate
	zr.tick()
	_check(zr.zone == "" and is_equal_approx(float(zr.zone_heat["campus"]), ch), "out at the gate: zone_heat kept for mischief2")
	bike.position = court
	for i: int in 12:
		zr.tick()
	_check(is_equal_approx(float(zr.zone_heat["campus"]), 1.5), "a new stay starts again from 0 (%.1f)" % float(zr.zone_heat["campus"]))
	stub.set("mounted", false)
	wanted.clear()


func _marker(at: Variant) -> void:
	var sr: Node = stub.get("story_roam")
	if sr == null:
		sr = StoryStub.new()
		stub.add_child(sr)
		stub.set("story_roam", sr)
	(sr as StoryStub).marker_pos = {"m": at} if at is Vector2 else {}


func _side(on: bool) -> void:
	var sa: Node = stub.get("side_activities")
	if sa == null:
		sa = SideStub.new()
		stub.add_child(sa)
		stub.set("side_activities", sa)
	var cur: Node = (sa as SideStub).current
	if cur != null:
		cur.free()
	(sa as SideStub).current = Node.new() if on else null


# ---------------------------------------------------------------------------
func _start_f() -> void:
	arena.queue_free()
	for pair: Array in [["StageManager", "res://scripts/StageManager.gd"], ["GameFX", "res://scripts/GameFX.gd"]]:
		if not root.has_node(pair[0]):
			var n: Node = (load(pair[1]) as Script).new()
			n.name = pair[0]
			root.add_child(n)
	roam = (load("res://scenes/FreeRoam.tscn") as PackedScene).instantiate() as Node3D
	roam.set("crowd_enabled", false)
	root.add_child(roam)


func _part_f() -> void:
	var h: HideSpots = HideSpots.of(roam)
	_check(h != null and ZoneRules.of(roam) != null, "FreeRoam: HideSpots and ZoneRules attached")
	if h == null:
		return
	var mmi: int = 0
	var bodies: int = 0
	for c: Node in h.get_children():
		mmi += 1 if c is MultiMeshInstance3D else 0
		bodies += 1 if c is StaticBody3D else 0
	var want_b: int = 0
	for s: Dictionary in h.spots:
		want_b += 0 if String(s["kind"]) == "bush" else 1
	_check(mmi <= 14 and bodies == want_b, "one MultiMesh per kind and part (%d draws), colliders for the bins and tables (%d)" % [mmi, bodies])
	var blocked: Array[String] = []
	var high: Array[String] = []
	var ex: Array[RID] = []
	var tr: Variant = roam.get("traffic")
	if tr is RoamTraffic:
		for b: Variant in (tr as RoamTraffic).bodies():
			ex.append((b as CollisionObject3D).get_rid())   # the passing cars are not the map
	for c2: Node in h.get_children():
		if c2 is StaticBody3D:
			ex.append((c2 as StaticBody3D).get_rid())     # nor are the spots' own bins and tables
	var space: PhysicsDirectSpaceState3D = roam.get_world_3d().direct_space_state
	for s2: Dictionary in h.spots:
		var p: Vector3 = s2["pos"]
		var rq := PhysicsRayQueryParameters3D.create(p + Vector3(0.0, 0.45, 0.0), p - Vector3(0.0, 1.0, 0.0))
		rq.exclude = ex
		var hit: Dictionary = space.intersect_ray(rq)
		if hit.is_empty() or absf((hit["position"] as Vector3).y - p.y) > 0.2:
			high.append("%s (floor %s)" % [String(s2["id"]), str(hit.get("position", "none"))])
		var yaw: float = float(s2["yaw"])
		var e: Vector3 = p + Vector3(-sin(yaw), 0.0, -cos(yaw)) * 1.2
		if not (roam.call("free_spot_at", e, p.y, ex) is Vector3):
			blocked.append("%s (%s)" % [String(s2["id"]), _blockers(e, ex)])
	var w: WantedDirector = roam.get("wanted")
	if w != null:
		w.add_heat(4.0)                       # the near-spot search runs only while wanted
	var t0u: int = Time.get_ticks_usec()
	for i: int in 400:
		h.tick()
	var us: float = float(Time.get_ticks_usec() - t0u) / 400.0
	print("  HideSpots.tick (the near spot and the zone rule): %.1f us at 4 Hz = %.2f us per 60 Hz frame" % [us, us * 4.0 / 60.0])
	if w != null:
		w.clear()
	_check(high.is_empty(), "every spot on its baked floor %s" % [high])
	_check(blocked.is_empty(), "every exit point free on the real map %s" % [blocked])


## The names of what stands at e (a failure message).
func _blockers(e: Vector3, ex: Array[RID]) -> String:
	var q := PhysicsShapeQueryParameters3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.45
	q.shape = sph
	q.transform = Transform3D(Basis.IDENTITY, e + Vector3(0.0, 0.9, 0.0))
	q.exclude = ex
	var names: PackedStringArray = []
	for hit: Dictionary in roam.get_world_3d().direct_space_state.intersect_shape(q, 4):
		var c: Object = hit.get("collider")
		names.append(String((c as Node).get_path()) if c is Node else str(c))
	return ", ".join(names)


func _finish() -> void:
	if fails.is_empty():
		print("✅ SUCCESS: HIDE SPOTS (%d spots, hide unseen / seen, the keys, the zone rule and its gates, FreeRoam placement)" % HideSpots.SPOTS.size())
		quit(0)
	else:
		print("❌ FAIL: %d checks" % fails.size())
		quit(1)
