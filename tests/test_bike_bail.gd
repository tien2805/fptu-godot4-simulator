# File: res://tests/test_bike_bail.gd
# Wave 11 stream move (spec 16.8): the wheelie and the bail, in the real FreeRoam (no crowd), on a platform
# high above the map and at the real canal banks.
#   A. the wheelie: [SPACE] with no steering above 5 m/s lifts the wheel after 0.15 s; steering at 40 %, +10 nitro a second;
#      down on release; a press that goes on into a steer is a drift; a drift that straightens stays no wheelie; none
#      below 5 m/s; on in a side race, off in the other activities, in a mission, in a substory and in a mission HUD hold;
#   B. the bail: head-on into a wall at 90+ km/h: the rider flies and flips on the foot camera, never inside the wall, no
#      damage, the bike lies on its side; 2 s after the landing he rides again, the bike upright; [F] does it at once;
#      over a low obstacle he flies on; at 60 km/h, along the wall, or in an activity / a mission hold it is today's
#      crash; a wheelie crash is a bail at any speed;
#   C. a cinematic or a mission that begins mid-bail ends it: the bike parked and upright, no remount;
#      the phone, the map, a shop panel, a card, a bus trip or the room's fade holds the remount and [F];
#   D. at the canal: 12 banks at full speed, the bank wall head-on: rider and bike stay out of the water.
# Run:  bash tools/gdtest.sh tests/test_bike_bail.gd
extends SceneTree

const World: Script = preload("res://tests/support/mayhem_world.gd")
const AT := Vector3(500.0, 80.0, 500.0)

var fails: Array[String] = []
var fr: Node3D
var bike: PlayerBike
var p: ThirdPersonController
var rf: RideFeel
var props: Array[Node] = []


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)
		print("FAIL: ", msg)
	else:
		print("ok: ", msg)


func _initialize() -> void:
	Engine.max_fps = 0
	print("--- TEST BIKE WHEELIE + BAIL ---")
	PlayerBike.sfx_dir = OS.get_cache_dir().replace("\\", "/").trim_suffix("/") + "/fptu_bail_no_sfx/"
	_run.call_deferred()


func ticks(n: int) -> void:
	for i: int in n:
		await physics_frame


func _release() -> void:
	for a: String in ["gas", "brake", "steer_left", "steer_right", "drift", "nitro"]:
		if InputMap.has_action(a):
			Input.action_release(a)


func box(c: Vector3, s: Vector3) -> StaticBody3D:
	var b: StaticBody3D = World.wall(fr, c, s)
	props.append(b)
	return b


## On the bike at `at` heading yaw, rolling at v m/s, nothing around.
func ride(v: float, at: Vector3 = AT, yaw: float = 0.0) -> void:
	_release()
	for b: Node in props:
		if is_instance_valid(b):
			b.free()
	props.clear()
	if rf.bail_state != "":
		rf.remount()
	if not bool(fr.get("mounted")):
		p.teleport(bike.global_position + Vector3.UP * 0.3, 0.0)
		fr.call("mount_bike")
	bike.global_position = at
	bike.rotation = Vector3(0.0, yaw, 0.0)
	bike.velocity = Vector3.ZERO
	bike.steer_input = 0.0
	bike.drift_boost_timer = 0.0
	bike.current_speed_ms = 0.0
	await ticks(6)
	bike.current_speed_ms = v
	await physics_frame


func _run() -> void:
	fr = (load("res://scenes/FreeRoam.tscn") as PackedScene).instantiate()
	fr.set("crowd_enabled", false)
	root.add_child(fr)
	await ticks(30)
	bike = fr.get("bike")
	p = fr.get("player")
	rf = fr.get_node_or_null(^"RideFeel") as RideFeel
	if rf == null:
		rf = fr.find_child("RideFeel", true, false) as RideFeel
	_check(rf != null and bike.bail_fn.is_valid() and bike.wheelie_fn.is_valid(), "RideFeel answers the bike in free roam")
	(fr.get("side_activities") as Node).set_process(false)   # its `current` is a stand-in below
	var fl: StaticBody3D = World.floor_box(fr, 900.0)
	fl.position = AT + Vector3(0.0, -0.5, 0.0)
	p.teleport(AT, 0.0)
	fr.call("mount_bike")
	await _wheelie()
	await _bail()
	await _interrupted()
	await _screens()
	await _canal()
	_release()
	print("SUCCESS" if fails.is_empty() else "FAIL: %d (%s)" % [fails.size(), ", ".join(fails)])
	fr.free()
	quit(0 if fails.is_empty() else 1)


func _wheelie() -> void:
	await ride(14.0)
	Input.action_press("gas")
	Input.action_press("drift")
	await ticks(5)
	var early: bool = bike.wheelie
	await ticks(35)
	_check(not early and bike.wheelie and bike.wheelie_w > 0.99 and bike.visual_pivot.rotation.x > 0.4 and not bike.is_drifting,
		"[SPACE] straight on lifts the front wheel (%.0f deg)" % rad_to_deg(bike.visual_pivot.rotation.x))
	var rear: Vector3 = bike.global_transform.affine_inverse() * bike.rear_wheel.global_position
	_check(absf(rear.y - 0.32) < 0.12, "... about the back wheel, which stays on the road (%.2f m)" % rear.y)
	bike.drift_charge = 0.0
	await ticks(60)
	_check(absf(bike.drift_charge - 10.0) < 0.7, "+10 nitro charge a second (%.1f)" % bike.drift_charge)
	Input.action_press("steer_left")
	await ticks(30)
	var y0: float = bike.rotation.y
	await ticks(30)
	var up: float = absf(wrapf(bike.rotation.y - y0, -PI, PI))
	var v: float = bike.current_speed_ms
	_check(bike.wheelie, "steering later keeps the wheel up")
	Input.action_release("drift")
	await ticks(30)
	_check(not bike.wheelie and bike.wheelie_w == 0.0 and absf(bike.visual_pivot.rotation.x) < 0.001, "released: the wheel is down")
	bike.current_speed_ms = v
	y0 = bike.rotation.y
	await ticks(30)
	var down: float = absf(wrapf(bike.rotation.y - y0, -PI, PI))
	_check(absf(up / down - 0.4) < 0.06, "steering at 40 %% on the back wheel (%.2f)" % (up / down))
	await ride(14.0)
	Input.action_press("gas")
	Input.action_press("drift")
	await ticks(18)
	Input.action_press("steer_left")
	await ticks(20)
	_check(bike.is_drifting and not bike.wheelie, "[SPACE], then a steer: the drift it was meant to be")
	Input.action_release("steer_left")
	await ticks(60)
	_check(not bike.wheelie, "a drift that straightens with [SPACE] held is no wheelie")
	await ride(3.0)
	Input.action_press("drift")
	await ticks(30)
	_check(not bike.wheelie, "none below 5 m/s")
	# where it is allowed
	var sa: Node = fr.get("side_activities")
	var race := SideRace.new()
	var other := Node3D.new()
	_check(rf.wheelie_ok(), "free roam: allowed")
	sa.set("current", race)
	HudSlots.hold(race)
	_check(rf.wheelie_ok() and not rf.bail_ok(), "a side race: a wheelie, no bail")
	sa.set("current", other)
	_check(not rf.wheelie_ok() and not rf.bail_ok(), "another activity: neither")
	sa.set("current", null)
	_check(not rf.wheelie_ok() and not rf.bail_ok(), "a mission HUD hold: neither")
	HudSlots.drop(race)
	var ev: Node = fr.get_node_or_null(^"RoamEvents")
	if ev:
		ev.set("cur", 1)
		_check(not rf.wheelie_ok() and not rf.bail_ok(), "a substory: neither")
		ev.set("cur", -1)
	fr.set("dismount_refusal", "x")
	_check(not rf.bail_ok(), "a chase that forbids getting off: no bail")
	fr.set("dismount_refusal", "")
	var put := SideRace.new()                # as the sims put one in, without StorySideActivities
	fr.add_child(put)
	_check(rf.wheelie_ok() and not rf.bail_ok() and not p.call("_open_roam"), "a race put into the roam directly counts too")
	put.free()
	_check(rf.bail_ok(), "... until it is gone")
	race.free()
	other.free()


func _in_box(b: StaticBody3D) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var c := CapsuleShape3D.new()
	c.radius = 0.34
	c.height = 1.5
	q.shape = c
	q.exclude = [p.get_rid(), bike.get_rid()]
	q.transform = Transform3D(Basis.IDENTITY, p.global_position + Vector3(0.0, 0.85, 0.0))
	for h: Dictionary in p.get_world_3d().direct_space_state.intersect_shape(q, 8):
		if h["collider"] == b:
			return true
	return false


func _bail() -> void:
	var hp0: float = float((fr.get("combat") as Object).get("hp"))
	await ride(27.0)
	var w: StaticBody3D = box(AT + Vector3(0.0, 5.0, -16.0), Vector3(30.0, 10.0, 2.0))
	var g: int = 0
	while rf.bail_state == "" and g < 90:
		g += 1
		await physics_frame
	_check(rf.bail_state == "fly" and not bool(fr.get("mounted")) and p.move_state == "FLY" and p.visible and p.camera.current,
		"head-on at 97 km/h: the rider flies (%s)" % p.move_state)
	var top: float = 0.0
	var flip: float = 0.0
	var bad: bool = false
	var fly: int = 0
	var head: float = INF                    # the head's nearest to the wall's face
	var cam_d: float = INF
	while rf.bail_state == "fly" and fly < 200:
		fly += 1
		await physics_frame
		top = maxf(top, p.global_position.y - AT.y)
		flip = minf(flip, p.model.rotation.x)
		bad = bad or _in_box(w)
		if bool(p.cam_rig.call("_resolve_bones")):
			head = minf(head, (p.cam_rig.call("_bone_point", 0) as Vector3).z - (AT.z - 15.0))
		if fly > 5:
			cam_d = minf(cam_d, p.cam_rig.dist)
	_check(head > -0.05 and cam_d > 1.5, "he bounces off it: his head stays out of the wall (%.2f m), the camera back (%.1f m)" % [head, cam_d])
	_check(top > 1.4 and flip < -5.5 and not bad and p.move_state == "SPLAT" and p.model.position == Vector3.ZERO,
		"an arc with a flip into the splat (%.1f m, %.1f rad, %d ticks), never inside the wall" % [top, flip, fly])
	await ticks(30)
	_check(bike.bailing and bike.visual_pivot.rotation.z > 1.2 and bike.global_position.z > AT.z - 15.0, "the bike lies on its side")
	_check(is_equal_approx(float((fr.get("combat") as Object).get("hp")), hp0), "no damage")
	var down: int = 30
	while rf.bail_state != "" and down < 300:
		down += 1
		await physics_frame
	_check(absf(down / 60.0 - RideFeel.BAIL_BACK_S) < 0.1, "back on the bike 2 s after the landing (%.2f s)" % (down / 60.0))
	await ticks(3)
	_check(bool(fr.get("mounted")) and bike.chase_cam.current and not bike.bailing and absf(bike.visual_pivot.rotation.z) < 0.1 and not p.visible
		and bike.can_process(), "... upright, riding, the chase camera on")
	Input.action_press("gas")
	await ticks(60)
	_check(bike.current_speed_ms > 4.0 or bike.global_position.z < AT.z - 10.0, "... and it goes")
	# [F]
	await ride(27.0)
	box(AT + Vector3(0.0, 5.0, -16.0), Vector3(30.0, 10.0, 2.0))
	g = 0
	while rf.bail_state == "" and g < 90:
		g += 1
		await physics_frame
	await ticks(10)
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_F
	ev.keycode = KEY_F
	ev.pressed = true
	root.push_input(ev)
	await ticks(2)
	_check(rf.bail_state == "" and bool(fr.get("mounted")) and not bike.bailing, "[F] puts him back at once")
	# over a low obstacle (a parked car's height)
	await ride(27.0)
	var car: StaticBody3D = box(AT + Vector3(0.0, 0.7, -16.0), Vector3(4.0, 1.4, 2.0))
	bad = false
	for i: int in 110:
		await physics_frame
		bad = bad or (rf.bail_state != "" and _in_box(car))
	_check(rf.bails == 3 and p.global_position.z < AT.z - 17.5 and not bad, "he flies over a car (z %.1f, y %.1f)" % [p.global_position.z - AT.z, p.global_position.y - AT.y])
	# no bail
	await ride(16.0)
	box(AT + Vector3(0.0, 5.0, -16.0), Vector3(30.0, 10.0, 2.0))
	await ticks(90)
	_check(rf.bails == 3 and bool(fr.get("mounted")), "58 km/h into the wall: no bail")
	await ride(27.0, AT, 0.35)
	box(AT + Vector3(-6.0, 5.0, -16.0), Vector3(2.0, 10.0, 60.0))
	await ticks(90)
	_check(rf.bails == 3 and bool(fr.get("mounted")), "along a wall: no bail")
	var act := Node3D.new()
	fr.get("side_activities").set("current", act)
	await ride(27.0)
	box(AT + Vector3(0.0, 5.0, -16.0), Vector3(30.0, 10.0, 2.0))
	await ticks(90)
	_check(rf.bails == 3 and bool(fr.get("mounted")), "a side activity: no bail")
	fr.get("side_activities").set("current", null)
	act.free()
	var sr := StoryRoam.new()
	var sm := StoryMission.new()
	sr.mission_node = sm
	fr.set("story_roam", sr)
	await ride(27.0)
	box(AT + Vector3(0.0, 5.0, -16.0), Vector3(30.0, 10.0, 2.0))
	Input.action_press("drift")
	await ticks(20)
	var wh: bool = bike.wheelie
	await ticks(70)
	_check(rf.bails == 3 and bool(fr.get("mounted")) and not wh, "a story mission: no wheelie, no bail")
	fr.set("story_roam", null)
	sr.free()
	sm.free()
	# a wheelie crash
	await ride(11.0)
	box(AT + Vector3(0.0, 5.0, -16.0), Vector3(30.0, 10.0, 2.0))
	Input.action_press("gas")
	Input.action_press("drift")
	g = 0
	while rf.bail_state == "" and g < 150:
		g += 1
		await physics_frame
	_check(rf.bails == 4 and rf.bail_state == "fly", "a wheelie into a wall at 40 km/h is a bail")


func _interrupted() -> void:
	await ride(27.0)
	box(AT + Vector3(0.0, 5.0, -16.0), Vector3(30.0, 10.0, 2.0))
	var n0: int = rf.bails
	while rf.bails == n0:
		await physics_frame
	await ticks(8)
	var cp := CinePlayer.new()
	fr.set("cine_player", cp)
	await ticks(3)
	_check(rf.bail_state == "" and not bike.bailing and not bool(fr.get("mounted")) and absf(bike.visual_pivot.rotation.z) < 0.01 and not bike.can_process(),
		"a cinematic mid-bail: the bike stands parked")
	fr.set("cine_player", null)
	cp.free()
	await ticks(280)
	_check(not bool(fr.get("mounted")) and p.move_state == "GROUND", "... and nobody mounts it by itself (%s)" % p.move_state)
	await ride(27.0)
	box(AT + Vector3(0.0, 5.0, -16.0), Vector3(30.0, 10.0, 2.0))
	n0 = rf.bails
	while rf.bails == n0:
		await physics_frame
	await ticks(8)
	p.teleport(AT + Vector3(50.0, 0.05, 50.0), 0.0)
	await ticks(3)
	_check(rf.bail_state == "" and p.move_state == "GROUND" and p.global_position.distance_to(AT + Vector3(50.0, 0.0, 50.0)) < 1.0
		and not bool(fr.get("mounted")), "a trip mid-bail: he stays where it put him")


## Fix round S2: nobody rides while something else has the screen.
func _screens() -> void:
	var host: ShopHost = fr.get_node_or_null(^"ShopHost") as ShopHost
	var room: Node = fr.get_node_or_null(^"BE6Home/HomeRoom")
	_check(host != null and room != null, "the shops and the room are there")
	if host == null or room == null:
		return
	var hud: CanvasLayer = fr.get("hud")
	var cases: Array = [
		["the phone", func() -> void: fr.call("toggle_free_phone"), func() -> void: fr.call("active_phone").call("close"), func() -> bool: return bool(fr.call("phone_open"))],
		["the map", func() -> void: fr.call("toggle_map"), func() -> void: fr.call("toggle_map"), func() -> bool: return (fr.get("map_overlay") as Control).visible],
		["a shop panel", func() -> void: host.ui().open(fr, "Test", "", func() -> Array: return []), func() -> void: host.ui().close(), func() -> bool: return host.ui().is_open()],
		["a card", func() -> void: hud.offset = HudSlots.CURTAIN_SHIFT, func() -> void: hud.offset = Vector2.ZERO, func() -> bool: return true],
		["a bus trip", func() -> void: host.bus.set("riding", true), func() -> void: host.bus.set("riding", false), func() -> bool: return true],
		["the room's fade", func() -> void: room.set("busy", true), func() -> void: room.set("busy", false), func() -> bool: return true]]
	host.set_process(false)
	host.bus.set_process(false)
	for c: Array in cases:
		await ride(27.0)
		box(AT + Vector3(0.0, 5.0, -16.0), Vector3(30.0, 10.0, 2.0))
		var n0: int = rf.bails
		while rf.bails == n0:
			await physics_frame
		await ticks(20)
		(c[1] as Callable).call()
		await ticks(3)
		var on: bool = bool((c[3] as Callable).call())
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_F
		ev.pressed = true
		rf._unhandled_input(ev)
		var rode: bool = false
		for i: int in 240:
			await physics_frame
			rode = rode or bool(fr.get("mounted"))
		(c[2] as Callable).call()
		await ticks(60)
		_check(on and not rode and not bool(fr.get("mounted")) and rf.bail_state == "" and not bike.bailing and p.move_state == "GROUND",
			"%s up mid-bail: no remount, the bike parked by him (open %s, rode %s, %s)" % [c[0], on, rode, p.move_state])
	host.set_process(true)
	host.bus.set_process(true)


func _in_water(q: Vector2, water: Array) -> bool:
	for poly: PackedVector2Array in water:
		if Geometry2D.is_point_in_polygon(q, poly):
			return true
	return false


func _canal() -> void:
	var md: MapData = fr.get("md")
	var water: Array = MapBuilder._water_polygons(md)
	var tried: int = 0
	var wet: int = 0
	var flew: int = 0
	var top: float = 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for k: int in 400:
		if tried >= 12:
			break
		var ring: PackedVector2Array = MapBuilder._open(water[rng.randi() % water.size()])
		var i: int = rng.randi() % ring.size()
		var a: Vector2 = ring[i]
		var b: Vector2 = ring[(i + 1) % ring.size()]
		if a.distance_to(b) < 6.0:
			continue
		var mid: Vector2 = (a + b) * 0.5
		var n: Vector2 = (b - a).normalized().orthogonal()
		if _in_water(mid + n * 0.5, water):
			n = -n
		var clear_run: bool = true
		for d: float in [1.5, 4.0, 7.0, 10.0]:
			var q: Vector2 = mid + n * d
			if fr.call("free_spot_at", Vector3(q.x, 0.0, q.y), 0.0) == null:
				clear_run = false
		if not clear_run:
			continue
		tried += 1
		var s: Vector2 = mid + n * 10.0
		await ride(0.0, Vector3(s.x, 0.02, s.y), atan2(n.x, n.y))
		bike.current_speed_ms = 32.0
		var n0: int = rf.bails
		for t: int in 170:
			await physics_frame
			if rf.bails > n0 and p.visible:
				top = maxf(top, p.global_position.y)
			if _in_water(Vector2(p.global_position.x, p.global_position.z), water) and p.visible \
					or _in_water(Vector2(bike.global_position.x, bike.global_position.z), water):
				wet += 1
				print("  wet at bank %s: rider %s bike %s" % [mid, p.global_position, bike.global_position])
				break
		flew += int(rf.bails > n0)
	_check(tried >= 10 and flew >= 8 and wet == 0, "%d canal banks at 115 km/h: %d bails, nobody in the water (highest feet %.2f m)" % [tried, flew, top])
