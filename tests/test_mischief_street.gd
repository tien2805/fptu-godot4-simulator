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
	return [_rows, _refuse, _vo, _ket, _sau, _anva, _satnut, _domino, _domino_hit, _domino_road, _domino_locked, _cuop, _bus, _bus_lost, _bus_locked]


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
	wanted.heat = 0.0
	wanted.stars = 0
	for id: String in ["loa_phuong", "coi_nua_dem", "siuuu_sanh"]:   # three BE6 lines: the street page is open
		Progress.mark("prank", id)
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
	_check(street.size() == 8 and pay == 850, "the street page: 8 lines, 850 CV (%d, %d)" % [street.size(), pay])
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


func _steps(secs: float, dt: float = 0.05) -> void:
	var n: int = int(ceil(secs / dt))
	for k: int in n:
		book.advance(dt)


func _cine_gap(q: Vector2) -> float:
	var best: float = INF
	for c: Vector2 in NightRoads.cine_clear_points():
		best = minf(best, c.distance_to(q))
	return best


## The baked stage box holding q (0.6 m margin), else "".
func _stage_box(q: Vector2) -> String:
	for key: Variant in CineStageBake.TABLE.keys():
		var e: Array = CineStageBake.TABLE[key]
		if e.is_empty():
			continue
		var parts: PackedStringArray = String(key).split("|")
		var sz: PackedStringArray = parts[3].split(",")
		var loc: Vector3 = CineStage.entry_xf(e).affine_inverse() * Vector3(q.x, 0.0, q.y)
		if absf(loc.x) < float(sz[0]) * 0.5 + 0.6 and absf(loc.z) < float(sz[1]) * 0.5 + 0.6:
			return parts[0]
	return ""


## The carriageway segments (roads with lanes) within r of c: [a, b, half width].
func _road_segs(c: Vector2, r: float) -> Array:
	var out: Array = []
	for rd: Dictionary in roam.md.roads():
		if int(rd.get("lanes", 0)) <= 0:
			continue
		var pts: PackedVector2Array = MapData.poly(rd.get("points", []))
		for i: int in range(pts.size() - 1):
			if Geometry2D.get_closest_point_to_segment(c, pts[i], pts[i + 1]).distance_to(c) < r:
				out.append([pts[i], pts[i + 1], float(rd.get("width", 6.0)) * 0.5])
	return out


## How far q is from the nearest carriageway edge (negative: on it).
func _road_gap(q: Vector2, segs: Array) -> float:
	var best: float = INF
	for sg: Array in segs:
		best = minf(best, Geometry2D.get_closest_point_to_segment(q, sg[0], sg[1]).distance_to(q) - float(sg[2]))
	return best


## Three rows (both BE6 rows, Chợ Gò Công) of eight: every bike 1 m or more off the carriageway; in BE6 no bike in a stage
## box, a keep-clear circle or BE6Home.keepout; Chợ Gò Công 45 m from every stage point. [E] kicks an end bike: they
## fall one by one, two stars, the line; refused inside the room; a fallen row stands up again once the player is away.
func _domino() -> void:
	print("  domino")
	var d: StreetDetectors.Domino = book.detector("domino")
	var rows: DominoRows = d.rows if d else null
	if not _check(rows != null and rows.rows.size() == 3, "domino: three rows (%d)" % (rows.rows.size() if rows else -1)):
		return
	var bad: Array[String] = []
	for r: int in rows.rows.size():
		var c: Vector3 = rows.rows[r]["centre"]
		var nm: String = String(rows.rows[r]["name"])
		_check((rows.rows[r]["stand"] as Array).size() == DominoRows.BIKES, "domino: eight bikes in row %d" % r)
		var segs: Array = _road_segs(Vector2(c.x, c.z), 60.0)
		for k: int in DominoRows.BIKES:
			var bp: Vector3 = rows.bike_pos(r, k)
			var q := Vector2(bp.x, bp.z)
			var rg: float = _road_gap(q, segs)
			if rg < 1.0:
				bad.append("%s/%d road %.2f" % [nm, k, rg])
			if nm.begins_with("be6"):
				var box: String = _stage_box(q)
				if box != "" or BE6Site.in_keep_clear(bp):
					bad.append("%s/%d stage %s" % [nm, k, box])
				var i: int = 0
				for ko: Array in BE6Home.keepout(roam.md):
					if q.distance_to(ko[0]) < float(ko[1]):
						bad.append("%s/%d home disc %d" % [nm, k, i])
					i += 1
			elif _cine_gap(q) < 45.0:
				bad.append("%s/%d cine %.1f" % [nm, k, _cine_gap(q)])
	_check(bad.is_empty(), "domino: every bike off the road and clear of the stages and home: %s" % str(bad))
	var f: Vector3 = BE6Site.fwd()
	_check(MischiefBook.flat(rows.rows[0]["centre"], BE6Site.raw("bike_row_1") - f * DominoRows.BE6_BACK) < 0.01
		and MischiefBook.flat(rows.rows[1]["centre"], BE6Site.raw("bike_row_2") - f * DominoRows.BE6_BACK) < 0.01,
		"domino: the BE6 rows stand at BE6Site's bike rows, BE6_BACK toward the tower")
	_check(MischiefBook.flat(rows.rows[2]["centre"], Vector3(1962.7, 0.0, -83.0)) < 25.0, "domino: a row by the Chợ Gò Công stop")
	var dm: Vector3 = rows.rows[2]["centre"]
	var plan: Vector2 = DominoRows.SITES[0][1]
	_check(Vector2(dm.x, dm.z).distance_to(plan) < 0.001, "domino: the roam's free spot gives a row its height only (review M7)")
	var axis: Vector3 = rows.rows[2]["axis"]
	var end0: Vector3 = rows.bike_pos(2, 0)
	tpc.teleport(end0 - axis * 0.9, 0.0)
	roam.set_meta(&"in_room", true)
	_check(not Interact.press(tpc.global_position, false, roam) and rows.topples == 0, "domino: no kick inside the room")
	roam.remove_meta(&"in_room")
	roam.blocked = true
	_check(not Interact.press(tpc.global_position, false, roam) and rows.topples == 0, "domino: no kick under mayhem_blocked()")
	roam.blocked = false
	var b: Dictionary = Interact.best(tpc.global_position, false, roam)
	_check(String(b.get("label", "")) == DominoRows.KICK_LABEL, "domino: [E] offers the kick at the end bike (%s)" % String(b.get("label", "")))
	_check(Interact.press(tpc.global_position, false, roam), "domino: [E] kicks")
	_steps(0.3)
	var lean0: float = rows.bike_xform(2, 0).basis.y.y
	var lean7: float = rows.bike_xform(2, DominoRows.BIKES - 1).basis.y.y
	_check(lean0 < 0.95 and lean7 > 0.999, "domino: the kicked end falls first (%.2f, %.2f)" % [lean0, lean7])
	_steps(2.5)
	_check(rows.fallen(2), "domino: all eight down after 2.8 s")
	_check(rows.bike_xform(2, DominoRows.BIKES - 1).basis.y.y < 0.3, "domino: the last one lies on its side")
	_check(rows.bike_xform(2, 3).basis.y.dot(axis) > 0.5, "domino: they fall away from the kicker")
	_check(_done("domino"), "domino: the line is done")
	_check(wanted.stars >= 2, "domino: two stars (%d)" % wanted.stars)
	_check(String(Interact.best(tpc.global_position, false, roam).get("label", "")) != DominoRows.KICK_LABEL, "domino: a fallen row offers no kick")
	tpc.teleport(_at(), 0.0)
	_steps(DominoRows.RESET_S + 1.0, 0.25)
	_check(not rows.fallen(2) and rows.bike_xform(2, 0).basis.y.y > 0.999, "domino: the row stands up again with the player away")


## The bike through an end bike at 30 km/h or more topples the row; slower does not; through its middle, or past it 1.2 m
## beyond the end bike, it does not.
func _domino_hit() -> void:
	print("  domino (hit)")
	var rows: DominoRows = (book.detector("domino") as StreetDetectors.Domino).rows
	var bs: Basis = rows.rows[2]["basis"]
	var end0: Vector3 = rows.bike_pos(2, 0)
	var mid: Vector3 = (rows.bike_pos(2, 3) + rows.bike_pos(2, 4)) * 0.5
	roam.mounted = true
	fbike.current_speed_ms = 50.0 / 3.6
	for path: Array in [[mid + bs.z * 4.0, mid - bs.z * 4.0], [end0 - bs.x * 1.2 + bs.z * 4.0, end0 - bs.x * 1.2 - bs.z * 4.0]]:
		roam.mounted = false
		_steps(0.3)
		roam.mounted = true
		fbike.global_position = path[0]
		_steps(0.3)
		fbike.global_position = path[1]
		_steps(0.3)
	_check(rows.topples == 0, "domino: 50 km/h through the middle of a row, or 1.2 m past its end bike, topples nothing")
	roam.mounted = false
	_steps(0.3)
	roam.mounted = true
	fbike.global_position = end0 + bs.z * 4.0
	fbike.current_speed_ms = 20.0 / 3.6
	_steps(0.3)
	fbike.global_position = end0 - bs.z * 4.0
	_steps(0.3)
	_check(rows.topples == 0, "domino: 20 km/h through the row is not a hit")
	fbike.global_position = end0 + bs.z * 4.0
	fbike.current_speed_ms = 35.0 / 3.6
	_steps(0.3)
	fbike.global_position = end0 - bs.z * 4.0
	_steps(0.3)
	_check(rows.topples == 1 and String(rows.rows[2]["state"]) != "stand", "domino: 35 km/h through the end bike topples the row")
	_steps(3.0)
	_check(_done("domino") and rows.fallen(2), "domino: the hit row falls, the line is done")
	roam.mounted = false
	fbike.current_speed_ms = 0.0


## Review B2: riding out of the spawn on the spawn road (every lane of every carriageway near BE6, kerb to kerb, both
## ways, at 60 km/h) never topples a BE6 row.
func _domino_road() -> void:
	print("  domino (spawn road)")
	var rows: DominoRows = (book.detector("domino") as StreetDetectors.Domino).rows
	var sp: Vector3 = BE6Site.spawn().origin
	var segs: Array = _road_segs(Vector2(sp.x, sp.z), 90.0)
	_check(not segs.is_empty(), "domino: a carriageway by the spawn")
	fbike.current_speed_ms = 60.0 / 3.6
	var rides: int = 0
	for sg: Array in segs:
		var a: Vector2 = sg[0]
		var b: Vector2 = sg[1]
		var dir: Vector2 = (b - a).normalized()
		var nrm := Vector2(-dir.y, dir.x)
		for off: float in [-float(sg[2]) + 0.3, -float(sg[2]) * 0.5, 0.0, float(sg[2]) * 0.5, float(sg[2]) - 0.3]:
			for way: int in [1, -1]:
				var p0: Vector2 = (a if way > 0 else b) + nrm * off
				var p1: Vector2 = (b if way > 0 else a) + nrm * off
				roam.mounted = false
				_steps(0.3)
				roam.mounted = true
				var n: int = maxi(1, int(ceil(p0.distance_to(p1) / (60.0 / 3.6 * 0.25))))
				for i: int in n + 1:
					var q: Vector2 = p0.lerp(p1, float(i) / float(n))
					fbike.global_position = Vector3(q.x, 0.0, q.y)
					_steps(0.25, 0.25)
				rides += 1
	roam.mounted = false
	fbike.current_speed_ms = 0.0
	print("  spawn road: %d carriageway segments, %d rides, %d topples" % [segs.size(), rides, rows.topples])
	_check(rides > 0 and rows.topples == 0, "domino: %d rides along the spawn road topple nothing (%d)" % [rides, rows.topples])


## Review B2 / S6: on a closed street page no kick, no hit.
func _domino_locked() -> void:
	print("  domino (closed page)")
	Progress.reset_for_test()
	Progress.path = TmpUser.file("profile_street_locked_%d.cfg" % n_profile)
	var rows: DominoRows = (book.detector("domino") as StreetDetectors.Domino).rows
	_check(not MischiefBook.page_open("street") and not rows.can_topple(2), "domino: a closed page, no topple")
	var end0: Vector3 = rows.bike_pos(2, 0)
	tpc.teleport(end0 - (rows.rows[2]["axis"] as Vector3) * 0.9, 0.0)
	_check(String(Interact.best(tpc.global_position, false, roam).get("label", "")) != DominoRows.KICK_LABEL, "domino: a closed page offers no kick")
	var bs: Basis = rows.rows[2]["basis"]
	roam.mounted = true
	fbike.current_speed_ms = 40.0 / 3.6
	fbike.global_position = end0 + bs.z * 4.0
	_steps(0.3)
	fbike.global_position = end0 - bs.z * 4.0
	_steps(0.3)
	_check(rows.topples == 0, "domino: a closed page, a hit topples nothing")
	roam.mounted = false
	fbike.current_speed_ms = 0.0


## The sweeping aunty: built near her spot, [E] takes the broom (gold rim), she chases; the canal ticks the line; being
## caught or riding off does not.
func _cuop() -> void:
	print("  cuop_choi")
	var d: StreetDetectors.CuopChoi = book.detector("cuop_choi")
	var home: Vector3 = d.aunts[0]["home"]
	_ticks(1)
	_check(d.aunts[0]["node"] == null, "cuop_choi: nobody sweeps while the player is far")
	tpc.teleport(home + Vector3(1.0, 0.0, 0.0), 0.0)
	_ticks(1)
	if not _check(is_instance_valid(d.aunts[0]["node"]) and is_instance_valid(d.aunts[0]["broom"]), "cuop_choi: the aunty sweeps with her broom"):
		return
	_check(String(Interact.best(tpc.global_position, false, roam).get("label", "")) == d.LABEL, "cuop_choi: [E] Giật chổi")
	_check(Interact.press(tpc.global_position, false, roam) and d.chasing == 0 and is_instance_valid(d.held), "cuop_choi: [E] takes the broom, she chases")
	_check(d.held != null and d.held.get_parent() == tpc, "cuop_choi: the player holds the broom")
	if not _check(not (d.segs[0] as Array).is_empty(), "cuop_choi: a canal near her spot"):
		return
	var w: Vector2 = StreetDetectors.seg_nearest(d.segs[0], Vector2(home.x, home.z))
	var dir: Vector2 = (Vector2(home.x, home.z) - w).normalized()
	var run: float = StreetDetectors.seg_dist(d.segs[0], Vector2(home.x, home.z))
	_check(run > d.WATER_M + 20.0, "cuop_choi: her spot is a run from the canal (%.0f m)" % run)
	var far: Vector2 = w + dir * 25.0
	tpc.teleport(Vector3(far.x, 0.0, far.y), 0.0)
	_ticks(1)
	_check(not _done("cuop_choi") and d.chasing == 0, "cuop_choi: 25 m from the canal is not there yet")
	var near: Vector2 = w + dir * 6.0
	tpc.teleport(Vector3(near.x, 0.0, near.y), 0.0)
	_ticks(1)
	_check(_done("cuop_choi") and d.chasing < 0, "cuop_choi: at the canal before she catches you: done")
	_check(not is_instance_valid(d.held), "cuop_choi: the broom floats away")
	# caught: standing still, she reaches him
	_fresh()
	d = book.detector("cuop_choi")
	home = d.aunts[0]["home"]
	tpc.teleport(home + Vector3(1.5, 0.0, 0.0), 0.0)
	_ticks(1)
	Interact.press(tpc.global_position, false, roam)
	_steps(1.5)
	_check(d.chasing < 0 and not _done("cuop_choi"), "cuop_choi: caught, the line is not done")
	# riding off ends it
	_fresh()
	d = book.detector("cuop_choi")
	home = d.aunts[0]["home"]
	tpc.teleport(home + Vector3(1.0, 0.0, 0.0), 0.0)
	_ticks(1)
	Interact.press(tpc.global_position, false, roam)
	roam.mounted = true
	fbike.global_position = home + Vector3(30.0, 0.0, 0.0)
	_ticks(1)
	_check(d.chasing < 0 and not _done("cuop_choi"), "cuop_choi: riding off ends the chase")
	roam.mounted = false
	tpc.teleport(_at(), 0.0)
	_ticks(1)
	_check(d.aunts[0]["node"] == null, "cuop_choi: she is gone once the player is far")


## Stands the player by the stop Trạm Tòa nhà S6.01 until the scripted bus pulls in.
func _bus_start(d: StreetDetectors.DuaXeBuyt) -> bool:
	for s: Dictionary in d.stops:
		if String(s["id"]) == "s16":
			var q: Vector2 = s["pos"]
			tpc.teleport(Vector3(q.x + 3.0, 0.0, q.y), 0.0)
			_ticks(3)
			return d.state == "wait"
	return false


func _bus() -> void:
	print("  dua_xe_buyt")
	var d: StreetDetectors.DuaXeBuyt = book.detector("dua_xe_buyt")
	var n_traffic: int = traffic.vehicles.size()
	_check(d.stops.size() >= 20, "dua_xe_buyt: stops away from the stages (%d)" % d.stops.size())
	if not _check(_bus_start(d) and is_instance_valid(d.bus), "dua_xe_buyt: by a stop, a bus pulls in"):
		return
	_check(traffic.vehicles.size() == n_traffic, "dua_xe_buyt: its own bus, not a RoamTraffic vehicle")
	var tq: Vector2 = d.target["pos"]
	var gap: float = tq.distance_to(d.from_stop["pos"])
	_check(gap >= d.TARGET_MIN and gap <= d.TARGET_MAX and d.route_len >= gap * 0.9, "dua_xe_buyt: the next stop %.0f m on, %.0f m of road" % [gap, d.route_len])
	_check(is_instance_valid(d.marker) and d.marker.text.contains(String(d.target["name"])), "dua_xe_buyt: the goal is marked")
	_check(_symbols(d.marker.text) == "", "dua_xe_buyt: no emoji on the goal")
	_steps(d.DOOR_S + 0.6)
	_check(d.state == "race", "dua_xe_buyt: the bus leaves, the race is on")
	var b0: Vector3 = d.bus.global_position
	_steps(1.0)
	_check(MischiefBook.flat(b0, d.bus.global_position) > 8.0, "dua_xe_buyt: the bus drives (%.1f m in 1 s)" % MischiefBook.flat(b0, d.bus.global_position))
	tpc.teleport(Vector3(tq.x + 5.0, 0.0, tq.y), 0.0)
	_ticks(1)
	_check(_done("dua_xe_buyt") and d.result == "won", "dua_xe_buyt: at the next stop first: done")
	_steps(d.route_len / d.BUS_V + d.AFTER_S + 1.0, 0.25)
	_check(d.state == "idle" and d.bus == null, "dua_xe_buyt: the bus is gone after the race")


func _bus_lost() -> void:
	print("  dua_xe_buyt (lost, cut)")
	var d: StreetDetectors.DuaXeBuyt = book.detector("dua_xe_buyt")
	if not _check(_bus_start(d), "dua_xe_buyt: a second bus pulls in"):
		return
	_steps(d.DOOR_S + d.route_len / d.BUS_V + 1.0, 0.25)
	_check(d.result == "lost" and not _done("dua_xe_buyt"), "dua_xe_buyt: the bus there first: lost (%s)" % d.result)
	_steps(d.AFTER_S + 1.0, 0.25)
	_check(d.state == "idle" and d.bus == null, "dua_xe_buyt: the lost bus is gone")
	_ticks(4)
	_check(d.state == "idle", "dua_xe_buyt: no new bus inside the cool-down")
	_fresh()
	d = book.detector("dua_xe_buyt")
	_bus_start(d)
	roam.cine_player = Node.new()
	_ticks(1)
	_check(d.state == "idle" and d.bus == null, "dua_xe_buyt: a cinematic takes the bus away")
	(roam.cine_player as Node).free()
	roam.cine_player = null


## Review S6: on a closed street page no bus pulls in, no hint.
func _bus_locked() -> void:
	print("  dua_xe_buyt (closed page)")
	Progress.reset_for_test()
	Progress.path = TmpUser.file("profile_street_bus_locked_%d.cfg" % n_profile)
	var d: StreetDetectors.DuaXeBuyt = book.detector("dua_xe_buyt")
	_check(not _bus_start(d) and d.bus == null and d.state == "idle", "dua_xe_buyt: a closed page, no bus")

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
