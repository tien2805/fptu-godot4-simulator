# File: res://tests/test_be6_site.gd
# Headless test of BE6Site (Wave 8 step 0, spec 2.6) on the real FreeRoam world: the frame (fwd away from the tower,
# right clockwise, door 6 m behind the spawn, the door anchor is the spawn, the lift is the story's be6_lift formula, the
# room 19.2 m up over be6_center); every placed spot (plaza, lift, guard booth, playground, both bike rows and their 16
# slots, both stalls, the three intercoms) went through find_free_spot and stands on dry floor at ground level with room
# for a person, outside every building footprint and every keep-clear circle, within FREE_R of its planned point; the
# single spots are at least 3 m apart; the intercoms stand at the lobby doors (BE6: 4 m beside door(), outside the
# keep-clear circles; BE2 and BE7: just outside the wall nearest their door coordinates, 1.2 m clear of every wall) and were placed within 3 m of
# that point; the cache returns the same point. W10 home: the notice_board row of OFFSETS (raw only, not placed). Prints the table of planned and placed points.
# Run:  bash tools/gdtest.sh tests/test_be6_site.gd
extends SceneTree

const WATCHDOG_FRAMES: int = 3000

var fails: Array[String] = []
var frames: int = 0
var roam: Node3D


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  FAIL ", msg)
	return ok


func _initialize() -> void:
	print("== test_be6_site")


func _process(_d: float) -> bool:
	frames += 1
	if frames > WATCHDOG_FRAMES:
		fails.append("watchdog")
		_finish()
		return true
	if frames == 1:
		roam = (load("res://scenes/FreeRoam.tscn") as PackedScene).instantiate() as Node3D
		roam.set("crowd_enabled", false)
		root.add_child(roam)
		return false
	if frames < 6:
		return false
	_frame()
	_spots()
	_finish()
	return true


func _frame() -> void:
	var md: MapData = MapData.load_default()
	var sp: Transform3D = md.spawn_transform()
	var c: Array = md.landmark("be6_center")
	var to_tower := Vector3(float(c[0]) - sp.origin.x, 0.0, float(c[1]) - sp.origin.z)
	_check(BE6Site.fwd().dot(to_tower) < 0.0, "fwd faces away from the tower")
	_check(is_equal_approx(BE6Site.fwd().cross(BE6Site.right()).y, -1.0), "right is fwd turned clockwise seen from above (north to east)")
	_check(BE6Site.door().distance_to(sp.origin) > 5.99 and BE6Site.door().distance_to(sp.origin) < 6.01, "door = spawn - fwd * 6")
	_check(BE6Site.door_anchor() == sp.origin, "the door anchor is the spawn (story be6_door)")
	_check(BE6Site.raw("lift").is_equal_approx(sp.origin - BE6Site.fwd() + BE6Site.right() * 10.0), "the lift is the story's be6_lift point")
	_check(BE6Site.room_origin().is_equal_approx(Vector3(float(c[0]), 19.2, float(c[1]))), "the room is 19.2 m over be6_center")
	# W10 home: the notice board row (not a placed spot: the board hangs on the wall behind it)
	_check(BE6Site.OFFSETS.get("notice_board") == ["door", 0.3, 3.0], "OFFSETS has the notice_board row [door, 0.3, 3.0]")
	_check(BE6Site.raw("notice_board").is_equal_approx(BE6Site.door() + BE6Site.fwd() * 0.3 + BE6Site.right() * 3.0), "notice_board = door + fwd * 0.3 + right * 3")
	_check(not BE6Site.names().has("notice_board"), "notice_board is not a placed spot")
	var kc: Array = BE6Site.keep_clear()
	_check(kc.size() >= 3, "keep-clear circles near BE6 (%d)" % kc.size())
	_check(BE6Site.in_keep_clear(sp.origin), "the spawn's cinematic stage is kept clear")
	var free_door: Variant = roam.call("free_spot_at", BE6Site.door(), 0.0)
	print("  door %s on the tower face: %s" % [str(BE6Site.door()), "free floor" if free_door is Vector3 else "against the wall (not a placed spot)"])


func _spots() -> void:
	var md: MapData = MapData.load_default()
	var polys: Array[PackedVector2Array] = []
	var s: Vector3 = BE6Site.spawn().origin
	for b: Dictionary in md.buildings():
		var poly: PackedVector2Array = MapData.poly(b.get("outer", []))
		if poly.size() >= 3 and poly[0].distance_to(Vector2(s.x, s.z)) < 400.0:
			polys.append(poly)
	var singles: Array[Vector3] = []
	print("  spot                planned (x, z)          placed (x, y, z)              moved")
	for n: String in BE6Site.names():
		var p0: Vector3 = BE6Site.raw(n)
		var p: Vector3 = BE6Site.spot(n, roam)
		var moved: float = Vector2(p.x - p0.x, p.z - p0.z).length()
		print("  %-18s  (%8.2f, %8.2f)  (%8.2f, %5.2f, %8.2f)  %.2f m" % [n, p0.x, p0.z, p.x, p.y, p.z, moved])
		_check(roam.call("free_spot_at", p, p.y) is Vector3, "%s stands on dry floor with room for a person" % n)
		_check(absf(p.y) < 1.0, "%s is at ground level (y %.2f)" % [n, p.y])
		_check(moved <= float(BE6Site.FREE_R) + 0.5, "%s moved at most %d m (%.2f)" % [n, BE6Site.FREE_R, moved])
		_check(not BE6Site.in_keep_clear(p), "%s is outside every keep-clear circle" % n)
		var inside: bool = false
		for poly: PackedVector2Array in polys:
			if Geometry2D.is_point_in_polygon(Vector2(p.x, p.z), poly):
				inside = true
		_check(not inside, "%s is outside every building footprint" % n)
		_check(BE6Site.spot(n, roam) == p, "%s: the cache returns the same point" % n)
		if not n.begins_with("bike_slot_") and not n.begins_with("bike_row_"):
			singles.append(p)
	for i: int in singles.size():
		for j: int in range(i + 1, singles.size()):
			_check(singles[i].distance_to(singles[j]) >= 3.0, "single spots %d and %d are 3 m apart (%.1f)" % [i, j, singles[i].distance_to(singles[j])])
	var ic: Array[Vector3] = BE6Site.intercoms(roam)
	_check(ic.size() == 3, "three intercoms")
	for k: int in mini(ic.size(), 3):
		var r0: Vector3 = BE6Site.raw("intercom_%d" % k)
		var moved: float = Vector2(ic[k].x - r0.x, ic[k].z - r0.z).length()
		_check(moved <= 3.0, "intercom %d placed within 3 m of its door point (%.2f m)" % [k, moved])
	var dr: Vector3 = BE6Site.door()
	var i0: Vector3 = BE6Site.raw("intercom_0")
	var side: float = (i0 - dr).dot(BE6Site.right())
	_check(absf(absf(side) - BE6Site.INTERCOM_SIDE_M) < 0.01 and absf((i0 - dr).dot(BE6Site.fwd()) - BE6Site.INTERCOM_OUT) < 0.01,
			"BE6's intercom beside the door: %.1f m along right, %.1f m out" % [side, (i0 - dr).dot(BE6Site.fwd())])
	_check(not BE6Site.in_keep_clear(i0), "BE6's intercom planned outside the spawn's keep-clear circles")
	for k: int in [1, 2]:
		var hint: Vector2 = [BE6Site.BE2_DOOR_HINT, BE6Site.BE7_DOOR_HINT][k - 1]
		var r: Vector3 = BE6Site.raw("intercom_%d" % k)
		var q := Vector2(r.x, r.z)
		var fp: PackedVector2Array = BE6Site._footprint_at(md, hint)
		var wall: float = BE6Site._wall_clearance(fp, q)
		_check(fp.size() >= 3 and not Geometry2D.is_point_in_polygon(q, fp) and absf(wall - BE6Site.INTERCOM_OUT) < 0.15,
				"intercom %d planned %.1f m clear of its own building's walls (%.2f m)" % [k, BE6Site.INTERCOM_OUT, wall])
		_check(q.distance_to(hint) < 10.0, "intercom %d at its lobby door coordinate (%.1f m)" % [k, q.distance_to(hint)])
	_check(BE6Site.plaza() == BE6Site.raw("plaza"), "without a roam: the planned point")


func _finish() -> void:
	if roam and is_instance_valid(roam):
		roam.queue_free()
	if fails.is_empty():
		print("SUCCESS: BE6 SITE (frame, every spot on dry reachable floor, keep-clear, intercoms)")
		quit(0)
	else:
		print("FAILED: %d issues" % fails.size())
		quit(1)
