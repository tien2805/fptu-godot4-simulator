# File: res://tests/test_mischief_street.gd
# Headless test of the notebook's street page (Wave 10 stream mischief2, spec 9.3 "Trang đường phố";
# plan docs/superpowers/plans/2026-11-26-w10-mischief2.md). On the stand-in roam (tests/support/mischief_roam.gd), with a
# bare RoamTraffic (not in the tree: its vehicles are plain Vehicle records the test places) where a detector reads the
# traffic. Each detector fires from its real signal or its 2 Hz rule and not from a near miss of it; the room and
# mayhem_blocked() refuse every line. Progress points at a TmpUser file; everything is removed on every exit path.
# Run:  bash tools/gdtest.sh tests/test_mischief_street.gd
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")
const StubRoam: Script = preload("res://tests/support/mischief_roam.gd")
const MW: Script = preload("res://tests/support/mayhem_world.gd")
const WATCHDOG_FRAMES: int = 4000

var fails: Array[String] = []
var frames: int = 0
var step: int = 0
var roam: Node3D
var book: MischiefBook
var tpc: ThirdPersonController
var floor_body: StaticBody3D
var n_profile: int = 0
var sections: Array[Callable] = []
var weapons: WeaponDirector
var emotes: EmoteDirector
var wanted: WantedDirector
var traffic: RoamTraffic
var fbike: StubRoam.FakeBike
var peds: Array = []


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  FAIL ", msg)
	return ok


func _initialize() -> void:
	print("== test_mischief_street")
	for pair: Array in [["StageManager", "res://scripts/StageManager.gd"], ["GameFX", "res://scripts/GameFX.gd"]]:
		if not root.has_node(pair[0]):
			var n: Node = (load(pair[1]) as Script).new()
			n.name = pair[0]
			root.add_child(n)
	sections = _sections()


func _sections() -> Array[Callable]:
	return [_rows, _refuse, _vo, _ket, _sau, _anva, _satnut]


func _process(_d: float) -> bool:
	frames += 1
	if frames > WATCHDOG_FRAMES:
		fails.append("watchdog (step %d)" % step)
		_finish()
		return true
	if frames < 3:
		return false
	if step == 0:
		_world()
		step = 1
		return false
	var i: int = step - 1
	if i >= sections.size():
		_finish()
		return true
	_fresh()
	(sections[i] as Callable).call()
	step += 1
	return false


func _world() -> void:
	floor_body = MW.floor_box(root, 6000.0)
	floor_body.global_position = Vector3(2500.0, -0.5, 0.0)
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
	roam.player = tpc
	fbike = StubRoam.FakeBike.new()
	fbike.name = "Bike"
	roam.add_child(fbike)
	roam.bike = fbike
	weapons = WeaponDirector.new()
	roam.weapons = weapons
	emotes = EmoteDirector.new()
	roam.emotes = emotes
	wanted = WantedDirector.new()
	roam.wanted = wanted
	traffic = RoamTraffic.new()       # out of the tree: plain Vehicle records
	roam.traffic = traffic


## The street spot the sections play at (a road on the corridor, away from BE6 and the campus).
func _at() -> Vector3:
	return Vector3(2600.0, 0.0, 200.0)


func _fresh() -> void:
	if book and is_instance_valid(book):
		book.get_parent().remove_child(book)
		book.free()
	Progress.reset_for_test()
	n_profile += 1
	Progress.path = TmpUser.file("profile_street_%d.cfg" % n_profile)
	roam.mission = false
	roam.cine_player = null
	roam.mounted = false
	roam.blocked = false
	roam.tod_preset = "morning"
	if roam.has_meta(&"in_room"):
		roam.remove_meta(&"in_room")
	(roam.pedestrians as StubRoam.FakeSpawner).list.clear()
	for p: Variant in peds:
		if is_instance_valid(p):
			(p as Node).free()
	peds.clear()
	traffic.vehicles.clear()
	emotes.active = false
	emotes.emote_id = ""
	tpc.teleport(_at(), 0.0)
	fbike.global_position = _at()
	book = MischiefBook.attach(roam) as MischiefBook
	book.manual = true
	roam.add_child(book)


func _veh(at: Vector3, speed: float, by: String, dir: Vector2 = Vector2(0.0, -1.0), kind: int = RoamTraffic.Kind.MOTO) -> int:
	var c := RoamTraffic.Vehicle.new()
	c.idx = traffic.vehicles.size()
	c.active = true
	c.pos = Vector2(at.x, at.z)
	c.speed = speed
	c.blocked_by = by
	c.dir = dir
	c.kind = kind
	c.half_len = 0.95
	traffic.vehicles.append(c)
	return c.idx


func _ticks(n: int) -> void:
	for k: int in n:
		book.advance(MischiefBook.TICK_S)


func _done(id: String) -> bool:
	return Progress.done("prank", id)


func _symbols(text: String) -> String:
	var bad: String = ""
	for i: int in range(text.length()):
		var c: int = text.unicode_at(i)
		if c >= 0x1F000 or (c >= 0x2600 and c <= 0x27BF) or (c >= 0x2B00 and c <= 0x2BFF) or (c >= 0x2300 and c <= 0x23FF) \
				or c == 0x2423 or c == 0xFE0F or c == 0x2026:
			bad += char(c)
	return bad


# ---------------------------------------------------------------------------
func _rows() -> void:
	print("  rows")
	var street: Array[Dictionary] = MischiefBook.page_pranks("street")
	var pay: int = 0
	var bad: String = ""
	for p: Dictionary in street:
		pay += int(p["pay"])
		bad += _symbols(String(p["title"])) + _symbols(String(p["line"]))
		_check(book.detector(String(p["id"])) != null, "a detector for %s" % String(p["id"]))
	_check(street.size() == 5 and pay == 480, "the street page so far: 5 lines, 480 CV (%d, %d)" % [street.size(), pay])
	_check(bad == "", "no emoji in the street lines: %s" % bad)
	_check(book.detectors.size() == MischiefBook.PRANKS.size(), "a detector per line (%d of %d)" % [book.detectors.size(), MischiefBook.PRANKS.size()])


## The room and mayhem_blocked() refuse every line (on foot); on the bike the other refusals still hold.
func _refuse() -> void:
	print("  refusals")
	roam.set_meta(&"in_room", true)
	_check(book.refused() and not book.tick_off("vo_chuoi"), "inside Phòng 0611 nothing ticks")
	roam.remove_meta(&"in_room")
	roam.blocked = true
	_check(book.refused() and not book.tick_off("vo_chuoi"), "under mayhem_blocked() nothing ticks")
	roam.blocked = false
	roam.mounted = true
	_check(not book.refused(), "riding is not a refusal by itself")
	roam.mission = true
	_check(book.refused() and not book.tick_off("sat_nut_10"), "riding in a story mission is refused")
	roam.mission = false
	roam.mounted = false
	_check(book.tick_off("vo_chuoi"), "free again: a line ticks")


func _vo() -> void:
	print("  vo_chuoi")
	var p: Vector3 = tpc.global_position
	book.slipped.emit("ped", p, null)
	book.slipped.emit("vehicle", p, null)
	book.slipped.emit("ped", p, null)
	_check(not _done("vo_chuoi"), "vo_chuoi: two people and a scooter are not three people")
	book.slipped.emit("ped", p, null)
	_check(not _done("vo_chuoi"), "vo_chuoi: three people but no pursuer")
	book.slipped.emit("officer", p, null)
	_check(_done("vo_chuoi"), "vo_chuoi: an officer slips too: done")
	# the real path: PrankTools' slip emits on the book
	_fresh()
	var tools := PrankTools.new()
	tools.book = book
	var n: Array = [0]
	book.slipped.connect(func(_w: String, _a: Vector3, _o: Node3D) -> void: n[0] += 1)
	tools._slipped("ped", p, null)
	_check(n[0] == 1, "vo_chuoi: PrankTools._slipped emits the book's slipped")


func _ket() -> void:
	print("  ket_xe")
	var p: Vector3 = tpc.global_position
	_veh(p + Vector3(0.0, 0.0, 3.0), 0.0, "player")
	for k: int in 4:
		_veh(p + Vector3(0.0, 0.0, 6.0 + 4.0 * float(k)), 0.0, "car")
	_ticks(24)
	_check(not _done("ket_xe"), "ket_xe: five in the queue never do")
	_veh(p + Vector3(0.0, 0.0, 22.0), 0.0, "car")
	_veh(p + Vector3(0.0, 0.0, 60.0), 0.0, "car")        # out of the 40 m
	_ticks(19)
	_check(not _done("ket_xe"), "ket_xe: six for 9.5 s are not yet 10 s")
	(traffic.vehicles[2] as RoamTraffic.Vehicle).speed = 3.0  # one rolls on: the count starts again
	_ticks(1)
	(traffic.vehicles[2] as RoamTraffic.Vehicle).speed = 0.0
	_ticks(19)
	_check(not _done("ket_xe"), "ket_xe: a break in the queue restarts the 10 s")
	_ticks(2)
	_check(_done("ket_xe"), "ket_xe: six held for 10 s: done")
	# a queue the player does not hold (a jam of their own) never counts
	_fresh()
	for k: int in 7:
		_veh(p + Vector3(0.0, 0.0, 4.0 + 4.0 * float(k)), 0.0, "car")
	_ticks(30)
	_check(not _done("ket_xe"), "ket_xe: a jam the player does not hold is not his")


func _sau() -> void:
	print("  sau_rieng")
	var p: Vector3 = tpc.global_position + Vector3(0.0, 0.0, -10.0)
	weapons.mayhem.emit(2.0, p, "durian")
	for k: int in 4:
		_veh(p + Vector3(float(k) - 1.5, 0.0, 1.0), 0.0, "")
	_ticks(2)
	_check(not _done("sau_rieng"), "sau_rieng: four vehicles in the cloud are not five")
	_veh(p + Vector3(0.0, 0.0, -2.0), 4.0, "")          # moving: not held
	_veh(p + Vector3(0.0, 0.0, 12.0), 0.0, "")          # stopped, but out of the cloud
	_ticks(2)
	_check(not _done("sau_rieng"), "sau_rieng: a moving one and one outside do not count")
	(traffic.vehicles[4] as RoamTraffic.Vehicle).speed = 0.0
	_ticks(1)
	_check(_done("sau_rieng"), "sau_rieng: five stopped in one cloud: done")
	_fresh()
	weapons.mayhem.emit(2.0, p, "durian")
	_ticks(14)                                            # 7 s: the cloud is gone
	for k: int in 6:
		_veh(p + Vector3(float(k) - 2.5, 0.0, 0.0), 0.0, "")
	_ticks(2)
	_check(not _done("sau_rieng"), "sau_rieng: a cloud that is gone holds nobody")
	weapons.mayhem.emit(1.0, p, "dep")
	_ticks(2)
	_check(not _done("sau_rieng"), "sau_rieng: a slipper is not a durian")


func _film(n: int) -> void:
	var p: Vector3 = tpc.global_position
	for k: int in n:
		var a: float = TAU * float(k) / float(n)
		var ped: Pedestrian = MW.ped(roam, p + Vector3(cos(a) * 4.0, 0.0, sin(a) * 4.0), 500 + k, tpc)
		peds.append(ped)
		(roam.pedestrians as StubRoam.FakeSpawner).list.append(ped)
		ped.react_emote("film", p, 30.0)


func _anva() -> void:
	print("  an_va")
	var p: Vector3 = tpc.global_position
	emotes.active = true
	emotes.emote_id = "an_va"
	_veh(p + Vector3(0.0, 0.0, 4.0), 2.0, "player", Vector2(0.0, -1.0))   # 4 m south, heading north at him, 7 km/h
	_film(4)
	_ticks(2)
	_check(not _done("an_va"), "an_va: four filming are not five")
	_film(1)
	(traffic.vehicles[0] as RoamTraffic.Vehicle).dir = Vector2(0.0, 1.0)  # heading away
	_ticks(2)
	_check(not _done("an_va"), "an_va: a vehicle heading away is not in front")
	(traffic.vehicles[0] as RoamTraffic.Vehicle).dir = Vector2(0.0, -1.0)
	(traffic.vehicles[0] as RoamTraffic.Vehicle).speed = 20.0 / 3.6
	_ticks(2)
	_check(not _done("an_va"), "an_va: 20 km/h is not slow")
	(traffic.vehicles[0] as RoamTraffic.Vehicle).speed = 2.0
	emotes.emote_id = "ngu_gat"
	_ticks(2)
	_check(not _done("an_va"), "an_va: another emote does not count")
	emotes.emote_id = "an_va"
	var likes0: float = Progress.stat("clip_likes")
	_ticks(1)
	_check(_done("an_va"), "an_va: lying in front of a slow scooter, five filming: done")
	_check(Progress.stat("clip_likes") >= likes0 + 5000.0, "an_va: the clip's 5k hearts go to the stat clip_likes")
	emotes.active = false


func _satnut() -> void:
	print("  sat_nut_10")
	roam.mounted = true
	fbike.near_miss.emit(9)
	_check(not _done("sat_nut_10"), "sat_nut_10: a chain of 9 is not 10")
	roam.mission = true
	fbike.near_miss.emit(10)
	_check(not _done("sat_nut_10"), "sat_nut_10: not inside a story mission")
	roam.mission = false
	fbike.near_miss.emit(10)
	_check(_done("sat_nut_10"), "sat_nut_10: a chain of 10 on the street: done")
	_check(String(book.cards[-1]["headline"]) == "TAY LÁI LỤA", "sat_nut_10: the card's headline is TAY LÁI LỤA")
	roam.mounted = false


# ---------------------------------------------------------------------------
func _finish() -> void:
	if book and is_instance_valid(book):
		book.free()
	for p: Variant in peds:
		if is_instance_valid(p):
			(p as Node).free()
	for o: Variant in [weapons, emotes, wanted, traffic]:
		if is_instance_valid(o):
			(o as Node).free()
	if roam and is_instance_valid(roam):
		roam.free()
	Perks.release("prank.xin_via")
	Progress.reset_for_test()
	Progress.path = Progress.PATH
	TmpUser.cleanup()
	if fails.is_empty():
		print("SUCCESS: test_mischief_street")
		quit(0)
	else:
		print("FAIL: test_mischief_street (%d)" % fails.size())
		for f: String in fails:
			print("  - ", f)
		quit(1)
