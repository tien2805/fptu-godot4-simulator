# File: res://tests/test_prank_wheel.gd
# Headless test of the prank wheel and its tools (Wave 8 stream mischief, spec 9.4; plan
# docs/superpowers/plans/2026-11-17-w8-mischief.md task 10), on the stand-in roam (tests/support/mischief_roam.gd) with a
# real player, a real WantedDirector (its officers) and real Pedestrians:
#   wheel    G opens the third wheel (V when the weapon wheel uses G); a tool not owned is greyed with how to get it; a tap
#            uses the chosen tool, a hold opens the wheel and choosing does not use it; refused in a mission, on the bike
#            and while another wheel is open.
#   banana   a peel at the feet, at most three, a 2 s cooldown; a pedestrian on it falls (knocked out 2 s, gets up), an
#            officer is stunned 3 s and the officer nearby makes it 1 heat; the peel is used up; it rots after 60 s.
#   confetti people within 8 m clap, nobody 12 m away; a 6 s cooldown.
# Progress points at a TmpUser file (never the owner's user://).
# Run:  bash tools/gdtest.sh tests/test_prank_wheel.gd
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")
const StubRoam: Script = preload("res://tests/support/mischief_roam.gd")
const MW: Script = preload("res://tests/support/mayhem_world.gd")

var fails: Array[String] = []
var frames: int = 0
var roam: Node3D
var tpc: ThirdPersonController
var book: MischiefBook
var pw: PrankWheel
var wanted: WantedDirector
var floor_body: StaticBody3D
var peds: Array = []
var key0: Key = KEY_TAB


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  FAIL ", msg)
	return ok


func _initialize() -> void:
	print("== test_prank_wheel")
	for pair: Array in [["StageManager", "res://scripts/StageManager.gd"], ["GameFX", "res://scripts/GameFX.gd"]]:
		if not root.has_node(pair[0]):
			var n: Node = (load(pair[1]) as Script).new()
			n.name = pair[0]
			root.add_child(n)
	key0 = UserPrefs.wheel_key


func _process(_d: float) -> bool:
	frames += 1
	if frames == 3:
		_world()
	elif frames == 6:
		_wheel()
		_banana()
		_confetti()
		_finish()
		return true
	return false


func _world() -> void:
	Progress.reset_for_test()
	Progress.path = TmpUser.file("profile_wheel.cfg")
	floor_body = StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(600.0, 1.0, 600.0)
	cs.shape = bs
	floor_body.add_child(cs)
	root.add_child(floor_body)
	floor_body.global_position = BE6Site.plaza() + Vector3(0.0, -0.5, 0.0)
	roam = StubRoam.new()
	roam.name = "FreeRoam"
	roam.md = MapData.load_default()
	roam.pedestrians = StubRoam.FakeSpawner.new()
	roam.add_child(roam.pedestrians)
	root.add_child(roam)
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
	roam.wanted = wanted
	book = MischiefBook.attach(roam) as MischiefBook
	book.manual = true
	roam.add_child(book)
	pw = PrankWheel.attach(roam) as PrankWheel
	pw.manual = true
	roam.add_child(pw)


func _ped(at: Vector3, seed_v: int) -> Pedestrian:
	var ped: Pedestrian = MW.ped(roam, at, seed_v, tpc)
	peds.append(ped)
	(roam.pedestrians as StubRoam.FakeSpawner).list.append(ped)
	return ped


# ---------------------------------------------------------------------------
func _wheel() -> void:
	print("  wheel")
	UserPrefs.wheel_key = KEY_TAB
	_check(PrankWheel.key() == KEY_G, "the prank wheel answers G")
	UserPrefs.wheel_key = KEY_G
	_check(PrankWheel.key() == KEY_V, "with the weapon wheel on G it answers V")
	UserPrefs.wheel_key = key0
	pw.refresh_slots()
	_check(pw.wheel.slots.size() == 8 and not pw.wheel.is_enabled(0) and String(pw.wheel.slots[0]["off_text"]) == "Làm 1 trò để có",
		"not owned: Vỏ chuối greyed with how to get it")
	pw.key_down()
	_check(not pw.key_up(), "a tool not owned does nothing")
	Progress.unlock("toy.banana", true)
	Progress.unlock("toy.confetti", true)
	pw.key_down()
	_check(pw.wheel.is_enabled(0) and pw.wheel.is_enabled(1) and not pw.wheel.is_enabled(2), "owned tools light up, slot 3 stays Sắp có")
	_check(pw.key_up() and pw.tools.peels.size() == 1, "a tap drops a peel")
	pw.key_down()
	_check(not pw.key_up(), "the banana cools down 2 s")
	# a hold opens the wheel; choosing Pháo giấy does not use it
	pw.key_down()
	pw.wheel.step_real(0.2)
	_check(pw.wheel.is_open(), "a hold opens the wheel")
	pw.wheel.feed_mouse(Vector2(110.0, -110.0))          # up and right: slot 1
	var used: bool = pw.key_up()
	_check(not used and pw.tool_id == "toy.confetti" and pw.tools.bursts == 0, "choosing Pháo giấy selects it without using it")
	pw.wheel.step_real(0.2)                                # the slow motion eases back
	_check(is_equal_approx(Engine.time_scale, 1.0), "time scale back to 1 (%.2f)" % Engine.time_scale)
	pw.tool_id = "toy.banana"
	# refusals
	roam.mission = true
	pw.key_down()
	_check(not pw.key_up(), "no tool in a story mission")
	roam.mission = false
	roam.mounted = true
	pw.key_down()
	_check(not pw.key_up(), "no tool on the bike")
	roam.mounted = false
	var other := RadialWheel.new()
	other.set("_open", true)
	roam.weapon_wheel = other
	pw.key_down()
	_check(not pw.key_up(), "no tool while the weapon wheel is open")
	roam.weapon_wheel = null
	other.free()


func _banana() -> void:
	print("  banana")
	pw.tools.clear()
	book.advance(2.1)
	for k: int in 4:
		_check(pw.tools.use("toy.banana"), "peel %d drops" % (k + 1))
		book.advance(2.1)
	_check(pw.tools.peels.size() == 3, "at most three peels (%d)" % pw.tools.peels.size())
	pw.tools.clear()
	# a pedestrian on the peel
	pw.tools.use("toy.banana")
	var peel: Node3D = pw.tools.peels[0][0]
	var at: Vector3 = peel.global_position
	var ped: Pedestrian = _ped(at + Vector3(0.4, 0.0, 0.0), 700)
	var far: Pedestrian = _ped(at + Vector3(5.0, 0.0, 0.0), 701)
	pw.tools.tick()
	_check(ped.state == Pedestrian.State.KNOCKED_OUT and far.state != Pedestrian.State.KNOCKED_OUT, "a pedestrian on the peel falls, one 5 m away does not")
	_check(ped.ko_left <= PrankTools.PED_KO_S + 0.01 and int(pw.tools.slips["ped"]) == 1, "for 2 s (ko %.2f)" % ped.ko_left)
	_check(pw.tools.peels.is_empty(), "the peel is used up")
	_check(wanted.heat == 0.0, "no officer around: no heat")
	# an officer on the peel
	book.advance(2.1)
	pw.tools.use("toy.banana")
	at = (pw.tools.peels[0][0] as Node3D).global_position
	var o: Officer = wanted.spawn_officer("guard", at + Vector3(0.3, 0.0, 0.0))
	_check(o != null, "an officer is there")
	if o:
		o.global_position = at + Vector3(0.3, 0.05, 0.0)
		pw.tools.tick()
		_check(o.state == Officer.State.STUNNED and is_equal_approx(o.ko_left, PrankTools.OFFICER_STUN_S), "the officer is stunned 3 s (%s, %.2f)" % [str(o.state), o.ko_left])
		_check(int(pw.tools.slips["officer"]) == 1 and wanted.heat >= 1.0, "seen by an officer: 1 heat (%.1f)" % wanted.heat)
	# a peel rots after 60 s
	book.advance(2.1)
	pw.tools.use("toy.banana")
	book.advance(61.0)
	pw.tools.tick()
	_check(pw.tools.peels.is_empty(), "a peel rots after 60 s")


func _confetti() -> void:
	print("  confetti")
	var near: Pedestrian = _ped(tpc.global_position + Vector3(4.0, 0.0, 3.0), 710)
	var away: Pedestrian = _ped(tpc.global_position + Vector3(12.0, 0.0, 0.0), 711)
	_check(pw.tools.use("toy.confetti"), "confetti pops")
	_check(near.react_kind == "clap" and away.react_kind != "clap", "people within 8 m clap, 12 m away do not (%s / %s)" % [near.react_kind, away.react_kind])
	_check(not pw.tools.use("toy.confetti"), "the confetti cools down 6 s")
	book.advance(6.1)
	_check(pw.tools.use("toy.confetti") and pw.tools.bursts == 2, "and pops again after it")


func _finish() -> void:
	UserPrefs.wheel_key = key0
	if pw and is_instance_valid(pw):
		pw.free()
	if book and is_instance_valid(book):
		book.free()
	for p: Variant in peds:
		if is_instance_valid(p):
			(p as Node).free()
	if roam and is_instance_valid(roam):
		roam.free()
	if floor_body and is_instance_valid(floor_body):
		floor_body.free()
	Engine.time_scale = 1.0
	Progress.reset_for_test()
	Progress.path = Progress.PATH
	TmpUser.cleanup()
	if fails.is_empty():
		print("SUCCESS: test_prank_wheel")
		quit(0)
	else:
		print("FAIL: test_prank_wheel (%d)" % fails.size())
		for f: String in fails:
			print("  - ", f)
		quit(1)
