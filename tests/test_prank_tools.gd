# File: res://tests/test_prank_tools.gd
# Headless test of the four toys of "Sạp Đồ Chơi Ba Trợn" (Wave 11 stream shops2, spec 9.4 and 12.5) on the stand-in roam
# (tests/support/mischief_roam.gd) with a real player, WantedDirector, officers and pedestrians, each tool on a pedestrian
# and on an officer:
#   buying   the price once, a short wallet, a failed write; the stall's rows;
#   water    a person in the jet is soaked: "Ướt hết rồi!", 30 % slower for 5 s, then his own pace; not beside the jet, not
#            past 6 m, not behind a wall; 1 heat per 3 people; no cooldown;
#   duster   the nearest person in front laughs 3 s (no knockout), 0.5 heat, 1 s cooldown; a whiff costs no heat;
#   itch     the pouch lands 8 m ahead (at the wall when there is one); people within 2.5 m scratch 5 s, the officer drops
#            the chase; 2 heat, 8 s cooldown;
#   blower   people in the cone are pushed back, hats fly off and come back later, 1 heat per 3 s, no cooldown;
#   the jets stop when he rides or in a mission hold, clear() leaves nothing behind.
# Run:  bash tools/gdtest.sh tests/test_prank_tools.gd
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")
const StubRoam: Script = preload("res://tests/support/mischief_roam.gd")
const MW: Script = preload("res://tests/support/mayhem_world.gd")

var fails: Array[String] = []
var roam: Node3D
var tpc: ThirdPersonController
var book: MischiefBook
var tools: PrankTools
var wanted: WantedDirector
var peds: Array = []
var p0: Vector3
var fwd: Vector3
var side: Vector3


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  FAIL ", msg)
	else:
		print("  ok   ", msg)
	return ok


func _initialize() -> void:
	print("== test_prank_tools")
	for pair: Array in [["StageManager", "res://scripts/StageManager.gd"], ["GameFX", "res://scripts/GameFX.gd"]]:
		if not root.has_node(pair[0]):
			var n: Node = (load(pair[1]) as Script).new()
			n.name = pair[0]
			root.add_child(n)
	Progress.path = TmpUser.file("toys_profile.cfg")
	Progress.reset_for_test()
	call_deferred("_run")


func _run() -> void:
	_world()
	for i: int in 4:
		await physics_frame
	p0 = tpc.global_position
	fwd = EmoteEffects.facing(tpc)
	side = Vector3(-fwd.z, 0.0, fwd.x)
	_buying()
	await _water()
	_duster()
	await _itch()
	await _blower()
	await _stops()
	_finish()


func _box(at: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	b.add_child(cs)
	roam.add_child(b)
	b.global_position = at
	return b


func _world() -> void:
	roam = StubRoam.new()
	roam.name = "FreeRoam"
	roam.md = MapData.load_default()
	roam.pedestrians = StubRoam.FakeSpawner.new()
	roam.add_child(roam.pedestrians)
	root.add_child(roam)
	_box(BE6Site.plaza() + Vector3(0.0, -0.5, 0.0), Vector3(600.0, 1.0, 600.0))
	tpc = ThirdPersonController.new()
	tpc.name = "Player"
	tpc.capture_on_click = false
	roam.add_child(tpc)
	tpc.teleport(BE6Site.plaza(), 0.0)
	roam.player = tpc
	wanted = WantedDirector.new()
	wanted.name = "Wanted"
	wanted.spawning = false
	wanted.catch_enabled = false
	roam.add_child(wanted)
	wanted.setup({"player": tpc, "roam": roam})
	wanted.set_physics_process(false)
	roam.wanted = wanted
	roam.add_child(FxPool.new())
	book = MischiefBook.attach(roam) as MischiefBook
	book.manual = true
	roam.add_child(book)
	tools = PrankTools.new()
	tools.book = book


func _tris(m: Mesh) -> int:
	return 0 if m == null else m.get_faces().size() / 3


## A pedestrian; `preset` "" = the plain student of mayhem_world, else dressed as that preset (the pool's own way).
func _ped(at: Vector3, seed_v: int, preset: String = "") -> Pedestrian:
	var ped: Pedestrian = MW.ped(roam, at, seed_v, tpc)
	if preset != "":
		ped.setup(ped.graph, 0, {"preset": preset, "seed": seed_v})
		ped.position = at + Vector3(0.0, 0.05, 0.0)
		ped.state = Pedestrian.State.IDLE
		ped.set("_idle_left", 999.0)
	peds.append(ped)
	(roam.pedestrians as StubRoam.FakeSpawner).list.append(ped)
	return ped


func _officer(at: Vector3) -> Officer:
	var o: Officer = wanted.spawn_officer("guard", at)
	o.global_position = at + Vector3(0.0, 0.05, 0.0)
	o.set_physics_process(false)
	return o


func _clear() -> void:
	tools.clear()
	for v: Variant in peds:
		if is_instance_valid(v):
			(v as Node).free()
	peds.clear()
	(roam.pedestrians as StubRoam.FakeSpawner).list.clear()
	for o: Officer in wanted.officers():
		o.free()
	wanted.clear()
	wanted.heat = 0.0


## `secs` of game time for the book and the tools (the bodies stay where they are).
func _go(secs: float) -> void:
	for i: int in int(round(secs / 0.05)):
		book.advance(0.05)
		tools.step(0.05)


func _buying() -> void:
	print("-- buying")
	var sm: Node = root.get_node("StageManager")
	sm.set("wallet", 499)
	_check(PrankTools.buy("toy.water") == ShopUI.T_SHORT and not Progress.has("toy.water"), "a short wallet buys nothing")
	_check(not tools.use("toy.water"), "a toy not owned does nothing")
	sm.set("wallet", 3000)
	ShopUI.assume_writable = true
	Progress.fail_writes = true
	_check(PrankTools.buy("toy.water") == ShopUI.T_NOSAVE and Progress.wallet() == 3000, "a failed write costs nothing")
	Progress.fail_writes = false
	ShopUI.assume_writable = false
	_check(PrankTools.shop_rows().size() == 4, "four toys at the stall")
	var ok: bool = true
	for t: Array in [["toy.water", 500], ["toy.duster", 600], ["toy.itch", 700], ["toy.blower", 900]]:
		var w: int = Progress.wallet()
		ok = ok and PrankTools.buy(t[0]) == "" and Progress.has(t[0]) and w - Progress.wallet() == int(t[1])
	_check(ok and Progress.wallet() == 300, "each toy once at its price, 2 700 together")
	_check(PrankTools.buy("toy.water") != "" and Progress.wallet() == 300 and (PrankTools.shop_rows()[0]["actions"] as Array).is_empty(), "an owned toy is not sold again")
	_check(PrankTools.buy("toy.banana") != "", "the earned tools are not sold")
	_check(MischiefBook.TOYS.size() == 6 and MischiefBook.toys_owned() == 4, "the completion page counts six toys")


func _water() -> void:
	print("-- water")
	var a: Pedestrian = _ped(p0 + fwd * 4.0, 1)
	var b: Pedestrian = _ped(p0 + fwd * 4.0 + side * 2.0, 2)
	var far: Pedestrian = _ped(p0 + fwd * 7.0, 3)
	var o: Officer = _officer(p0 + fwd * 5.2 + side * 0.3)
	await physics_frame
	var v0: float = a.walk_speed
	_check(tools.use("toy.water") and tools.active() and tools.jet == "toy.water", "a tap starts the jet")
	_go(0.3)
	_check(tools.wet.size() == 2 and is_equal_approx(a.walk_speed, v0 * 0.7) and a.react_kind == "shout", "the pedestrian in the jet is soaked: 30 %% slower (%.2f -> %.2f)" % [v0, a.walk_speed])
	_check(tools.wet.has(o.get_instance_id()) and o.bubble.visible and o.bubble.text == "Ướt hết rồi!", "the officer behind him too, he says so")
	_check(not tools.wet.has(b.get_instance_id()) and not tools.wet.has(far.get_instance_id()), "nobody beside the jet or past 6 m")
	_check(wanted.heat == 0.0, "two people: no heat yet")
	o.state = Officer.State.CHASE
	o.velocity = fwd * 5.0
	_go(0.1)
	_check(o._push_v.dot(fwd) < -1.0, "the wet officer is held back (%.1f m/s)" % o._push_v.dot(fwd))
	_check(tools.use("toy.water"), "no cooldown: a tap sprays on")
	b.global_position = p0 + fwd * 3.0
	_go(0.2)
	_check(tools.soaked == 3 and is_equal_approx(wanted.heat, 1.0), "the third person: 1 heat (%.1f)" % wanted.heat)
	_go(1.6)
	_check(tools.jet == "", "the jet ends by itself")
	tools.use("toy.water")
	_check(tools.jet == "toy.water", "it runs again")
	book.roam.set_meta(&"mayhem_off", true)
	_go(0.1)
	_check(tools.jet == "", "the photo camera or the room: the jet stops at once")
	book.roam.remove_meta(&"mayhem_off")
	_go(5.1)
	_check(tools.wet.is_empty() and is_equal_approx(a.walk_speed, Pedestrian.speed_for(String(a.identity.get("profile", "walk")), int(a.identity.get("wseed", 0))))
		and not tools.active(), "dry after 5 s: his own pace, nothing left to step")
	_clear()
	var c: Pedestrian = _ped(p0 + fwd * 4.0, 4)
	var wall: StaticBody3D = _box(p0 + fwd * 2.0 + Vector3(0.0, 1.0, 0.0), Vector3(1.0, 3.0, 1.0))
	await physics_frame
	await physics_frame
	tools.use("toy.water")
	_go(0.3)
	_check(not tools.wet.has(c.get_instance_id()), "nobody behind a wall gets wet")
	wall.free()
	_clear()


func _duster() -> void:
	print("-- duster")
	_check(tools.use("toy.duster") and tools.tickled == 0 and wanted.heat == 0.0, "a whiff: no heat")
	_check(not tools.use("toy.duster"), "1 s cooldown")
	_go(1.05)
	var a: Pedestrian = _ped(p0 + fwd * 1.2, 11)
	var back: Pedestrian = _ped(p0 - fwd * 1.0, 12)
	a.flee_from(p0, 5.0)
	_check(tools.use("toy.duster") and a.state == Pedestrian.State.REACT and is_equal_approx(a.react_left, 3.0), "the person in front laughs for 3 s, even when he was running")
	_check(CharacterBuilder.get_animator(a.model).get("clip") == "laugh" and not a.is_down(), "with the laugh clip, not knocked out")
	_check(back.state != Pedestrian.State.REACT and is_equal_approx(wanted.heat, 0.5), "not the one behind; 0.5 heat")
	_go(1.05)
	a.global_position = p0 + fwd * 6.0
	var o: Officer = _officer(p0 + fwd * 1.3)
	_check(tools.use("toy.duster") and o.state == Officer.State.STUNNED and is_equal_approx(o.ko_left, 3.0) and not o.is_down(), "an officer laughs too (stunned 3 s)")
	_clear()
	_go(1.05)


func _itch() -> void:
	print("-- itch")
	var land: Vector3 = p0 + fwd * 8.0
	var a: Pedestrian = _ped(land + side * 1.5, 21)
	var far: Pedestrian = _ped(land + side * 4.0, 22)
	var o: Officer = _officer(land - side * 2.0)
	o.state = Officer.State.CHASE
	o.sees_player = true
	await physics_frame
	_check(tools.use("toy.itch") and tools.active(), "the pouch flies")
	_go(0.5)
	_check(a.state != Pedestrian.State.REACT, "nothing before it lands")
	_go(0.4)
	_check(a.state == Pedestrian.State.REACT and a.react_left >= 4.9 and CharacterBuilder.get_animator(a.model).get("clip") == "scratch", "it lands 8 m ahead: the pedestrian 1.5 m away scratches 5 s")
	_check(CharacterBuilder.get_animator(far.model).get("clip") != "scratch" and tools.itched == 2, "not the one 4 m away (he may tell him off for it: %s)" % far.react_kind)
	_check(o.state == Officer.State.STUNNED and is_equal_approx(o.ko_left, 5.0) and not o.sees_player and not o.can_catch(), "the officer scratches and drops the chase")
	o.sees_player = true
	_go(0.2)
	_check(not o.sees_player, "... and does not see him while he scratches")
	_check(is_equal_approx(wanted.heat, 2.0), "2 heat (%.1f)" % wanted.heat)
	_check(not tools.use("toy.itch"), "8 s cooldown")
	_go(8.0)
	_clear()
	var wall: StaticBody3D = _box(p0 + fwd * 4.0 + Vector3(0.0, 1.5, 0.0), Vector3(1.0, 3.0, 1.0))
	await physics_frame
	await physics_frame
	var near: Pedestrian = _ped(p0 + fwd * 2.4 + side * 0.5, 23)
	tools.use("toy.itch")
	_go(1.0)
	_check(near.state == Pedestrian.State.REACT and is_equal_approx(wanted.heat, 2.0), "a wall stops the pouch")
	wall.free()
	_clear()
	_go(8.0)


func _blower() -> void:
	print("-- blower")
	var a: Pedestrian = _ped(p0 + fwd * 3.0, 31)
	var off_side: Pedestrian = _ped(p0 + side * 3.0, 32)
	var o: Officer = _officer(p0 + fwd * 4.0 + side * 0.8)
	o.state = Officer.State.CHASE
	# the crowd's own bodies, their hats merged into the head's one mesh (review S1): a helmet, a nón lá, and no hat
	var hatted: Array[Pedestrian] = [_ped(p0 + fwd * 3.4 - side * 0.9, 33, "shipper"), _ped(p0 + fwd * 5.0 - side * 0.6, 34, "co_do_bo")]
	var heads: Array[MeshInstance3D] = []
	var full: Array[Mesh] = []
	for h: Pedestrian in hatted:
		heads.append(((h.model.get_meta("rig") as Dictionary)["head"] as Node3D).get_node_or_null(^"Props") as MeshInstance3D)
		full.append(heads[-1].mesh)
	var hat: Node3D = ((o.model.get_meta("rig") as Dictionary)["head"] as Node3D).get_node_or_null(^"HatFit") as Node3D
	await physics_frame
	_check(tools.use("toy.blower"), "a tap starts the blower")
	_go(0.2)
	_check(a.state == Pedestrian.State.FLEE and a._push_v.dot(fwd) > 3.0, "the pedestrian is pushed back (%.1f m/s)" % a._push_v.dot(fwd))
	_check(o._push_v.dot(fwd) > 3.0 and o.state == Officer.State.CHASE, "the officer too (%.1f m/s)" % o._push_v.dot(fwd))
	_check(off_side._push_v == Vector3.ZERO, "nobody beside the cone")
	_check(hat != null and not hat.visible and tools.blown == 3 and book.find_child("BlownHat", true, false) != null, "the guard's cap flies off, and two hats of the crowd (%d)" % tools.blown)
	for i: int in 2:
		var loose: Array = full[i].get_meta(&"hat_split", [null, null])
		_check(heads[i].mesh != full[i] and heads[i].mesh == loose[0] and _tris(loose[0]) + _tris(loose[1]) == _tris(full[i]) and _tris(loose[1]) > 0,
			"%s: bare-headed, the hat's triangles are what is gone" % hatted[i].identity["preset"])
	var twin: Pedestrian = _ped(p0 - fwd * 6.0, 33, "shipper")
	_check((((twin.model.get_meta("rig") as Dictionary)["head"] as Node3D).get_node(^"Props") as MeshInstance3D).mesh == full[0], "another walker of the same look keeps his")
	_check(is_equal_approx(wanted.heat, 0.0), "no heat in the first seconds")
	_go(2.9)
	_check(tools.jet == "", "a tap blows 3 s")
	tools.use("toy.blower")
	_check(tools.jet == "toy.blower", "no cooldown")
	_go(0.3)
	_check(is_equal_approx(wanted.heat, 1.0), "1 heat per 3 s of blowing at somebody (%.1f)" % wanted.heat)
	_go(2.0)
	_check(is_equal_approx(wanted.heat, 1.0), "then not before the next 3 s")
	_go(1.0)
	for i: int in 10:
		await process_frame
	_go(46.0)
	_check(hat.visible and heads[0].mesh == full[0] and heads[1].mesh == full[1], "the hats are back 45 s later (pooled bodies keep theirs)")
	await process_frame
	_check(book.find_child("BlownHat", true, false) == null, "the blown hat is gone")
	_clear()


func _stops() -> void:
	print("-- stops")
	tools.use("toy.blower")
	_go(0.1)
	_check((tpc.model as Node3D).get_node_or_null(^"ToyProp") != null, "the blower is in his hands")
	tpc.visible = false
	_go(0.2)
	_check(tools.jet == "", "on the bike the jet stops")
	tpc.visible = true
	tools.use("toy.water")
	var holder := Node.new()
	roam.add_child(holder)
	HudSlots.hold(holder)
	_go(0.1)
	_check(tools.jet == "", "a mission hold stops it")
	HudSlots.drop(holder)
	holder.free()
	var a: Pedestrian = _ped(p0 + fwd * 3.0, 41)
	var v0: float = a.walk_speed
	tools.use("toy.water")
	_go(0.2)
	_check(a.walk_speed < v0, "soaked again")
	tools.clear()
	_check(is_equal_approx(a.walk_speed, v0) and not tools.active(), "clear() dries everybody")
	_clear()
	await _cut()


## Review S2: a cut (clear_scene drops the book's timers, then scene_cut clears the tools) right after a toy.
func _cut() -> void:
	print("-- a cut right after a toy")
	book.scene_cut.connect(tools.clear)
	var wd: WeaponDirector = MW.director(roam, tpc, [])
	roam.set("weapons", wd)
	_go(1.05)
	var a: Pedestrian = _ped(p0 + fwd * 1.2, 51)
	_check(tools.use("toy.duster") and wd.held_hide.has("toy") and (tpc.model as Node3D).get_node_or_null(^"ToyProp") != null, "the duster is in his hand, the weapon hidden")
	var face: StandardMaterial3D = (CharacterBuilder.get_pivot(a.model, "face_mesh") as MeshInstance3D).material_override
	var laughing: Vector3 = face.uv1_offset
	book.clear_scene()
	await process_frame
	await process_frame
	_check((tpc.model as Node3D).get_node_or_null(^"ToyProp") == null and not wd.held_hide.has("toy"), "cut: the duster is gone, the weapon back")
	_check(face.uv1_offset != laughing, "... and the laughing face too")
	_clear()
	var o: Officer = _officer(p0 + fwd * 4.0)
	var hat: Node3D = ((o.model.get_meta("rig") as Dictionary)["head"] as Node3D).get_node(^"HatFit") as Node3D
	var w: Pedestrian = _ped(p0 + fwd * 3.4 - side * 0.9, 33, "shipper")
	var props: MeshInstance3D = ((w.model.get_meta("rig") as Dictionary)["head"] as Node3D).get_node(^"Props") as MeshInstance3D
	var full: Mesh = props.mesh
	await physics_frame
	tools.use("toy.blower")
	_go(0.2)
	tools._send_flying(PrankTools.stool_prop(0), Transform3D(Basis(), p0 + fwd), p0 + fwd * 4.0, 1.0)
	_check(not hat.visible and props.mesh != full and book.find_child("BlownStool", true, false) != null, "two hats and a stool in the air")
	book.clear_scene()
	await process_frame
	await process_frame
	_check(hat.visible and props.mesh == full, "cut: both have their hats")
	_check(book.find_children("Blown*", "", true, false).is_empty() and tools._undo.is_empty(), "nothing lies in the street")
	_clear()
	roam.set("weapons", null)
	wd.free()


func _finish() -> void:
	tools.clear()
	roam.free()
	Engine.time_scale = 1.0
	TmpUser.cleanup()
	if fails.is_empty():
		print("SUCCESS test_prank_tools")
		quit(0)
	else:
		print("FAIL test_prank_tools: %d" % fails.size())
		for f: String in fails:
			print("  - ", f)
		quit(1)
