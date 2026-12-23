# File: res://tests/test_mantle_slide.gd
# Wave 11 stream move (spec 16.8): the climb and the slide of ThirdPersonController.
#   A. ledges: 0.6 / 1.2 / 1.9 m boxes are climbed in MANTLE_S and he stands on top; a 0.35 m step, a 2.4 m box, a thin
#      wall (no 0.6 m of floor), a top with a wall right behind it or a slab over it, a moving body, a person and the
#      invisible bank wall are not (an ordinary jump instead); standing still or without a roam nothing is climbed;
#   B. the slide: 0.7 s at the speed held, under a 1.1 m slab, up again; under a long low roof he crawls and never stands
#      inside it; a pedestrian in the way falls over (the "sprint" hit, no other kind); not from a jog; stamina drains;
#   C. the gate, on a stub roam: off in a mission, an activity, a substory, a cinematic, a mission HUD hold, a fight,
#      while held, in Phòng 0611, when busted, with the map or the phone open; a climb or a slide that runs when a
#      mission begins ends on free ground;
#   D. a mission arena: 1.9 m crates along its border, a mission running: 40 jumps into them, he never leaves the arena;
#   E. the free-roam sprint: 10 s, running again above 15 %; the same bar is 6 s and 25 % once an activity runs;
#   F. fuzz: random boxes, slabs and walls, 60 runs of jumping and sliding: never inside anything, never through the floor.
# Run:  bash tools/gdtest.sh tests/test_mantle_slide.gd
extends SceneTree

const World: Script = preload("res://tests/support/mayhem_world.gd")


class Roam extends Node3D:
	class Thing extends Node:
		var fight_active: bool = false
		var held_by: Node = null
		var state: String = "free"
		var current: Node = null
		var cur: int = -1
	var mission: bool = false
	var phone_up: bool = false
	var cine_player: Node = null
	var side_activities: Thing = Thing.new()
	var combat: Thing = Thing.new()
	var wanted: Thing = Thing.new()
	var events: Thing = Thing.new()
	var map_overlay: Control = Control.new()
	var bank_walls: StaticBody3D = null
	var water_floor: StaticBody3D = null
	var md: MapData = null

	func _init() -> void:
		map_overlay.visible = false
		events.name = "RoamEvents"
		for n: Node in [side_activities, combat, wanted, events, map_overlay]:
			add_child(n)

	func story_mission_active() -> bool:
		return mission

	func phone_open() -> bool:
		return phone_up


var fails: Array[String] = []
var roam: Roam
var p: ThirdPersonController
var solids: Array[Node] = []
var checks: int = 0
var floor_rid := RID()             # set: inside() ignores the floor (the fuzz checks the feet's height itself)


func _check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		fails.append(msg)
		print("FAIL: ", msg)
	else:
		print("ok: ", msg)


func _initialize() -> void:
	Engine.max_fps = 0
	print("--- TEST MANTLE + SLIDE ---")
	_run()


func ticks(n: int) -> void:
	for i: int in n:
		await physics_frame


func box(c: Vector3, s: Vector3) -> StaticBody3D:
	var b: StaticBody3D = World.wall(roam, c, s)
	solids.append(b)
	return b


func clear() -> void:
	for b: Node in solids:
		b.free()
	solids.clear()
	p.input_override = null
	p.sprint_override = false
	p.teleport(Vector3(0.0, 0.02, 0.0), 0.0)
	await ticks(3)


func inside() -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var c := CapsuleShape3D.new()
	c.radius = 0.34
	c.height = (ThirdPersonController.SLIDE_H if p.is_low() else ThirdPersonController.BODY_H) - 0.14
	q.shape = c
	q.exclude = [p.get_rid(), floor_rid] if floor_rid.is_valid() else [p.get_rid()]
	q.transform = Transform3D(Basis.IDENTITY, p.global_position + Vector3(0.0, c.height * 0.5 + 0.07, 0.0))
	return not p.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## Walk forward (-Z) into what stands there and press jump; the highest feet, the state after and the ticks climbing.
func climb() -> Dictionary:
	p.input_override = Vector2(0.0, -1.0)
	await ticks(22)
	var m0: int = p.mantles
	p.jump_override = true
	var n: int = 0
	var bad: bool = false
	for i: int in 45:
		await physics_frame
		if p.move_state == "MANTLE":
			n += 1
			p.input_override = Vector2.ZERO
		bad = bad or inside()
	p.input_override = null
	await ticks(20)
	return {"climbed": p.mantles > m0, "ticks": n, "y": p.global_position.y, "state": p.move_state, "bad": bad or inside()}


func _run() -> void:
	await physics_frame
	roam = Roam.new()
	root.add_child(roam)
	World.floor_box(roam)
	p = World.player(roam, Vector3(0.0, 0.02, 0.0))
	await ticks(5)
	await _ledges()
	await _slides()
	await _gates()
	await _arena()
	await _sprint()
	await _fuzz()
	print("checks %d, fails %d" % [checks, fails.size()])
	print("SUCCESS" if fails.is_empty() else "FAIL: %d (%s)" % [fails.size(), ", ".join(fails)])
	quit(0 if fails.is_empty() else 1)


func _ledges() -> void:
	for h: float in [0.6, 1.2, 1.9]:
		box(Vector3(0.0, h * 0.5, -3.0), Vector3(4.0, h, 3.0))
		var r: Dictionary = await climb()
		_check(bool(r["climbed"]) and absf(float(r["y"]) - h) < 0.06 and r["state"] == "GROUND" and not bool(r["bad"]),
			"a %.1f m box is climbed (%s)" % [h, r])
		_check(absf(int(r["ticks"]) / 60.0 - ThirdPersonController.MANTLE_S) < 0.05, "the climb takes %.2f s" % (int(r["ticks"]) / 60.0))
		await clear()
	var no: Array = [["a 0.35 m step", [[Vector3(0, 0.175, -3), Vector3(4, 0.35, 3)]]],
		["a 2.4 m box", [[Vector3(0, 1.2, -3), Vector3(4, 2.4, 3)]]],
		["a thin 1.2 m wall", [[Vector3(0, 0.6, -2), Vector3(4, 1.2, 0.2)]]],
		["a top with a wall behind it", [[Vector3(0, 0.6, -3), Vector3(4, 1.2, 3)], [Vector3(0, 2.0, -2.2), Vector3(4, 4, 0.6)]]],
		["a top under a slab", [[Vector3(0, 0.6, -3), Vector3(4, 1.2, 3)], [Vector3(0, 2.4, -3), Vector3(4, 0.3, 3)]]]]
	for row: Array in no:
		for b: Array in row[1]:
			box(b[0], b[1])
		var r: Dictionary = await climb()
		_check(not bool(r["climbed"]) and not bool(r["bad"]), "%s is not climbed (%s)" % [row[0], r])
		await clear()
	var mover := AnimatableBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(4.0, 1.2, 3.0)
	cs.shape = bs
	mover.add_child(cs)
	mover.position = Vector3(0.0, 0.6, -3.0)
	roam.add_child(mover)
	solids.append(mover)
	var rm: Dictionary = await climb()
	_check(not bool(rm["climbed"]), "a moving body (a vehicle) is not climbed")
	await clear()
	roam.bank_walls = box(Vector3(0.0, 0.8, -3.0), Vector3(4.0, 1.6, 3.0))
	rm = await climb()
	_check(not bool(rm["climbed"]), "the bank wall is not climbed")
	roam.bank_walls = null
	await clear()
	# water behind the ledge: too near to be climbed; far enough it is
	var md := MapData.new()
	md.data = {"water": [{"id": 1, "kind": "canal", "outer": [[-20.0, -8.0], [20.0, -8.0], [20.0, -30.0], [-20.0, -30.0]]}]}
	roam.md = md
	var wet: int = MapBuilder._water_polygons(md).size()
	box(Vector3(0.0, 0.6, -3.0), Vector3(4.0, 1.2, 3.0))
	rm = await climb()
	_check(wet == 1 and not bool(rm["climbed"]), "a ledge 6 m from the water is not climbed (%d water)" % wet)
	roam.md = null
	await clear()
	# no input: a jump on the spot; no roam: never
	box(Vector3(0.0, 0.6, -2.0), Vector3(4.0, 1.2, 3.0))
	var m0: int = p.mantles
	p.jump_override = true
	await ticks(3)
	_check(p.mantles == m0 and p.move_state in ["JUMP", "AIR"], "standing still a jump is a jump")
	await ticks(60)
	var alone: ThirdPersonController = World.player(root, Vector3(0.0, 0.02, 0.0))
	_check(not alone.free_moves() and alone.stamina_max_s() == ThirdPersonController.STAMINA_MAX_S, "without a roam: no moves, 6 s of sprint")
	await ticks(2)                       # (GameFX themes new nodes deferred)
	alone.free()
	p.camera.make_current()
	await clear()


## Sprint along -Z for `n` ticks and press [Ctrl].
func sprint_slide(n: int = 70) -> void:
	p.input_override = Vector2(0.0, -1.0)
	p.sprint_override = true
	await ticks(n)
	p.slide_override = true
	await physics_frame


func _slides() -> void:
	await sprint_slide()
	_check(p.move_state == "SLIDE" and p.is_low(), "[Ctrl] at a sprint slides (%s, %.1f m/s)" % [p.move_state, p.horizontal_speed])
	var v0: float = p.horizontal_speed
	var st0: float = p.stamina
	var n: int = 1
	var slow: float = INF
	while p.move_state == "SLIDE" and n < 120:
		slow = minf(slow, p.horizontal_speed)
		n += 1
		await physics_frame
	_check(absf(n / 60.0 - ThirdPersonController.SLIDE_S) < 0.06 and slow > v0 - 0.3, "it lasts 0.7 s with the speed held (%.2f s, %.1f of %.1f m/s)" % [n / 60.0, slow, v0])
	_check(p.stamina < st0 and not p.is_low() and p.move_state == "GROUND", "it costs stamina and he is up again")
	await clear()
	p.input_override = Vector2(0.0, -1.0)
	await ticks(40)
	p.slide_override = true
	await ticks(2)
	_check(p.move_state == "GROUND", "no slide from a jog")
	await clear()
	for a: String in ["slide", "walk"]:      # the two keys: [X], [Ctrl]
		p.input_override = Vector2(0.0, -1.0)
		p.sprint_override = true
		await ticks(70)
		var on: bool = p.controls_enabled
		p.controls_enabled = true
		Input.action_press(a)
		await ticks(2)
		_check(p.move_state == "SLIDE", "the \"%s\" key slides at a sprint (%s)" % [a, p.move_state])
		Input.action_release(a)
		p.controls_enabled = on
		await ticks(60)
		await clear()
	var x: InputEventKey = InputMap.action_get_events("slide")[0] as InputEventKey
	_check(x.physical_keycode == KEY_X, "[X] is the slide's own key")
	# a slab with 1.1 m under it, 2 m deep
	box(Vector3(0.0, 1.6, -11.0), Vector3(8.0, 1.0, 2.0))
	p.input_override = Vector2(0.0, -1.0)
	p.sprint_override = true
	var guard: int = 0
	while p.global_position.z > -8.6 and guard < 300:
		guard += 1
		await physics_frame
	p.slide_override = true
	var bad: bool = false
	for i: int in 60:
		await physics_frame
		bad = bad or inside()
	_check(p.global_position.z < -12.5 and not bad, "a slide passes under 1.1 m (z %.1f)" % p.global_position.z)
	await clear()
	# a long low roof: he crawls, never stands inside it, and gets out
	box(Vector3(0.0, 1.6, -16.0), Vector3(8.0, 1.0, 12.0))
	p.input_override = Vector2(0.0, -1.0)
	p.sprint_override = true
	guard = 0
	while p.global_position.z > -8.6 and guard < 300:
		guard += 1
		await physics_frame
	p.slide_override = true
	bad = false
	var crawl: float = 0.0
	for i: int in 420:
		await physics_frame
		bad = bad or inside()
		if i == 90:
			crawl = p.horizontal_speed
	_check(not bad and p.global_position.z < -21.9 and not p.is_low() and absf(crawl - ThirdPersonController.CRAWL_SPEED) < 0.2,
		"under a long low roof he crawls on and stands up behind it (%.1f m/s, z %.1f)" % [crawl, p.global_position.z])
	await clear()
	p.input_override = Vector2(0.0, -1.0)
	p.sprint_override = true
	guard = 0
	while p.global_position.z > -8.6 and guard < 300:
		guard += 1
		await physics_frame
	var sl: StaticBody3D = box(Vector3(0.0, 1.6, -16.0), Vector3(8.0, 1.0, 12.0))
	p.slide_override = true
	await ticks(35)
	p.knock_down(Vector3(1.0, 0.0, 0.0), 1.0)
	bad = false
	for i: int in 200:
		await physics_frame
		bad = bad or inside()
	_check(not bad and p.is_low() and p.move_state == "SLIDE", "knocked down under the roof he stays low (%s)" % p.move_state)
	p.teleport(Vector3(30.0, 0.02, 0.0), 0.0)
	_check(not p.is_low() and sl != null, "a teleport stands him up")
	await clear()
	# a pedestrian in the way
	var ped: Pedestrian = World.ped(roam, Vector3(0.0, 0.0, -11.0), 3, p)
	solids.append(ped)
	var kinds: Array[String] = []
	ped.hit.connect(func(_q: Pedestrian, k: String) -> void: kinds.append(k))
	p.input_override = Vector2(0.0, -1.0)
	p.sprint_override = true
	guard = 0
	while p.global_position.z > -8.0 and guard < 300:
		guard += 1
		await physics_frame
	p.slide_override = true
	await ticks(40)
	_check(kinds == ["sprint"] and ped.state == Pedestrian.State.KNOCKDOWN, "a slide knocks a pedestrian over through the sprint hit (%s)" % str(kinds))
	await clear()


func _gates() -> void:
	_check(p.free_moves(), "free roam: the moves are on")
	var n := Node.new()
	roam.add_child(n)
	var rows: Array = [
		["a mission", func() -> void: roam.mission = true, func() -> void: roam.mission = false],
		["a side activity", func() -> void: roam.side_activities.current = n, func() -> void: roam.side_activities.current = null],
		["a substory", func() -> void: roam.events.cur = 2, func() -> void: roam.events.cur = -1],
		["a cinematic", func() -> void: roam.cine_player = n, func() -> void: roam.cine_player = null],
		["a mission HUD hold", func() -> void: HudSlots.hold(n), func() -> void: HudSlots.drop(n)],
		["a fight", func() -> void: roam.combat.fight_active = true, func() -> void: roam.combat.fight_active = false],
		["being held", func() -> void: roam.combat.held_by = n, func() -> void: roam.combat.held_by = null],
		["Phòng 0611", func() -> void: roam.set_meta(&"mayhem_off", true), func() -> void: roam.set_meta(&"mayhem_off", false)],
		["being busted", func() -> void: roam.wanted.state = "busted", func() -> void: roam.wanted.state = "free"],
		["the open map", func() -> void: roam.map_overlay.visible = true, func() -> void: roam.map_overlay.visible = false],
		["the open phone", func() -> void: roam.phone_up = true, func() -> void: roam.phone_up = false]]
	for row: Array in rows:
		(row[1] as Callable).call()
		var off: bool = not p.free_moves()
		(row[2] as Callable).call()
		_check(off and p.free_moves(), "%s turns them off" % row[0])
	roam.mission = true
	await sprint_slide()
	_check(p.move_state == "GROUND", "[Ctrl] in a mission is only a walk")
	_check(p.stamina_max_s() == ThirdPersonController.STAMINA_MAX_S, "a mission keeps the 6 s sprint")
	roam.mission = false
	await clear()
	# a mission begins in the middle of a climb / a slide
	box(Vector3(0.0, 0.95, -3.0), Vector3(4.0, 1.9, 3.0))
	p.input_override = Vector2(0.0, -1.0)
	await ticks(22)
	p.jump_override = true
	await ticks(10)
	var was: String = p.move_state
	roam.mission = true
	var bad: bool = false
	for i: int in 60:
		await physics_frame
		bad = bad or inside()
	_check(was == "MANTLE" and not bad and p.move_state == "GROUND" and p.global_position.y < 0.1, "a mission that begins mid-climb: he drops back to the floor (%s)" % p.move_state)
	roam.mission = false
	await clear()
	await sprint_slide()
	await ticks(8)
	roam.mission = true
	await ticks(4)
	_check(p.move_state != "SLIDE" and not p.is_low(), "a mission that begins mid-slide: he is up (%s)" % p.move_state)
	roam.mission = false
	n.free()
	await clear()


func _arena() -> void:
	for k: int in 4:
		var a: float = PI * 0.5 * k
		var c := Vector3(sin(a), 0.0, cos(a)) * 6.0
		box(c + Vector3(0.0, 0.95, 0.0), Vector3(15.0, 1.9, 2.0) if k % 2 == 0 else Vector3(2.0, 1.9, 15.0))
	roam.mission = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var out: bool = false
	for i: int in 40:
		p.yaw = rng.randf_range(-PI, PI)
		p.input_override = Vector2(0.0, -1.0)
		p.sprint_override = i % 2 == 0
		await ticks(18)
		p.jump_override = true
		p.slide_override = i % 3 == 0
		await ticks(18)
		out = out or absf(p.global_position.x) > 5.0 or absf(p.global_position.z) > 5.0 or p.global_position.y > 1.5
	_check(not out, "in a mission the 1.9 m border of the arena holds (40 jumps)")
	roam.mission = false
	await clear()


## Seconds of sprint in a full bar and seconds until he can sprint again (both keys held all along).
func _empty_bar() -> Array[float]:
	p.teleport(Vector3(0.0, 0.02, 150.0), 0.0)
	p.stamina = 1.0
	p.input_override = Vector2(0.0, -1.0)
	p.sprint_override = true
	await ticks(20)
	var n: int = 20
	while p.is_sprinting and n < 900:
		n += 1
		await physics_frame
	var m: int = 0
	while not p.is_sprinting and m < 600:
		m += 1
		await physics_frame
	return [n / 60.0, m / 60.0]   # (the first half second runs up: the bar drains above 5 m/s)


func _sprint() -> void:
	var a: Array[float] = await _empty_bar()
	_check(absf(a[0] - 10.5) < 0.4 and absf(a[1] - (1.0 + 1.5 / 0.8)) < 0.2, "free roam: 10 s of sprint, again after %.2f s (%.2f s)" % [a[1], a[0]])
	var n := Node.new()
	roam.add_child(n)
	roam.side_activities.current = n
	a = await _empty_bar()
	_check(absf(a[0] - 6.5) < 0.4 and absf(a[1] - (1.0 + 1.5 / 0.8)) < 0.2, "a side activity: 6 s, again after %.2f s (%.2f s)" % [a[1], a[0]])
	roam.side_activities.current = null
	n.free()
	await clear()


func _fuzz() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2805
	for i: int in 70:
		var s := Vector3(rng.randf_range(0.3, 4.0), rng.randf_range(0.3, 2.6), rng.randf_range(0.3, 4.0))
		var at := Vector3(rng.randf_range(-14.0, 14.0), s.y * 0.5, rng.randf_range(-14.0, 14.0))
		if i % 5 == 0:
			at.y += rng.randf_range(0.9, 1.4)     # a slab in the air
		if Vector2(at.x, at.z).length() < 4.0:
			continue
		box(at, s).rotation.y = rng.randf_range(0.0, PI) if i % 3 == 0 else 0.0
	var fl: PhysicsBody3D = roam.get_node(^"Floor")
	floor_rid = fl.get_rid()                     # a landing sinks a few cm into the floor for a tick, moves or not
	var m0: int = p.mantles
	var s0: int = p.slides
	var with: Array = await _fuzz_run()
	print("fuzz: %d climbs, %d slides, %d ticks inside something, lowest feet %.3f" % [p.mantles - m0, p.slides - s0, with[0], with[1]])
	_check(p.mantles - m0 >= 8 and p.slides - s0 >= 8, "the fuzz climbs and slides")
	p.free_moves_override = false
	var bare: Array = await _fuzz_run()
	p.free_moves_override = null
	print("fuzz with the moves off: %d ticks inside, lowest feet %.3f" % [bare[0], bare[1]])
	_check(int(with[0]) == 0, "never inside anything (%d ticks)" % with[0])
	_check(float(with[1]) > minf(float(bare[1]), -0.1) - 0.03, "never deeper in the floor than walking and jumping (%.3f, %.3f)" % [with[1], bare[1]])
	floor_rid = RID()
	await clear()


## 60 random runs among the boxes: [ticks inside a box, lowest feet].
func _fuzz_run() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var bad: int = 0
	var low: float = INF
	for i: int in 60:
		p.teleport(Vector3(rng.randf_range(-1.5, 1.5), 0.02, rng.randf_range(-1.5, 1.5)), rng.randf_range(-PI, PI))
		p.input_override = Vector2(rng.randf_range(-0.4, 0.4), -1.0)
		p.sprint_override = i % 3 != 0
		p.stamina = 1.0
		for k: int in 150:
			if k % 9 == 0 and rng.randf() < (0.8 if i % 2 == 0 else 0.15):
				p.jump_override = true
			if k % 25 == 20 or (i % 2 == 1 and k == 48):
				p.slide_override = true
			if k % 50 == 49:
				p.yaw += rng.randf_range(-1.5, 1.5)
			await physics_frame
			if inside():
				bad += 1
				if bad <= 12:
					print("  inside: run %d tick %d %s at %s, low %s, floor %s" % [i, k, p.move_state, p.global_position, p.is_low(), p.is_on_floor()])
			low = minf(low, p.global_position.y)
	return [bad, low]
