# File: res://scripts/roam/BE6Site.gd
# The site plan of home, BE6 (Wave 8 step 0, spec 2026-11-17-waves-8-9-master-design.md section 2.6): constants and
# static functions only, computed from MapData's landmarks "be6_outer", "be6_center" (3910.58, -409.06) and "spawn"
# (3893.22, -424.2, yaw 21.22 degrees, 6 m outside the lobby door, facing away from the tower).
# The frame: fwd = the spawn's facing (away from the tower), right = fwd turned 90 degrees clockwise seen from above
# (the spawn basis x), door = spawn - fwd * 6. Map metres, x east, z south, y up.
#
#   door()            the lobby door, door = spawn - fwd * 6: the frame's origin, on the tower's face (not moved)
#   door_anchor()     the existing story anchor "be6_door" (the spawn point): cinematics stand here (do not move)
#   plaza()           spawn + fwd * 7 + right * 3 (the Màn 1 hotspot spot): race hotspot, karaoke table
#   lift()            the existing anchor "be6_lift" (spawn - fwd * 1 + right * 10): lift panel prank, room entry
#   guard_booth()     door + fwd * 9 - right * 11: the guard, the "dắt xe" rule, a barrier
#   playground()      door + fwd * 6 - right * 30, the centre of a PLAYGROUND_SIZE pad (playground_basis() orients it):
#                     the open forecourt west of the tower (Wave 10 home moved it off the carriageway; spec 2.6 had
#                     door + fwd * 16 + right * 18, which lies on the road in front of BE6)
#   notice_board      (OFFSETS only, raw("notice_board"), not placed): door + fwd * 0.3 + right * 3, the [E] point of the
#                     lobby notice board (BE6Builder builds the board on the wall behind it)
#   bike_rows()       two row centres, door + fwd * 12 - right * 16 and - right * 20; bike_slots(): 8 bikes per row
#   stall_banh_mi()   door + fwd * 14 + right * 8
#   stall_tra_da()    door + fwd * 13 - right * 6
#   intercoms()       at the lobby doors (spec 2.6). BE6: beside door(), INTERCOM_SIDE_M m along right and
#                     INTERCOM_OUT m out along fwd; when that is in a keep-clear circle (it is: the spawn's stage
#                     points), the first of -right 4 m, +right 4.5 m, -right 4.5 m ... that is not (today -right 4 m).
#                     BE2 (3963.8, -351.7) and BE7 (4014.9, -431.1): the footprint wall point nearest the door
#                     coordinate, INTERCOM_OUT m out along that wall's outward normal (BE2's coordinate lies inside its
#                     footprint, about 6 m from the wall)
#   room_origin()     be6_center at y = 6 * 3.2 = 19.2 m, inside the tower shell (not moved)
#   keep_clear()      [[Vector2 centre, radius]]: every baked cinematic stage point (NightRoads.cine_clear_points)
#                     within KEEP_WITHIN m of BE6, radius KEEP_RADIUS m; nothing may be placed inside
#
# Each point function takes an optional roam (FreeRoam). Without it: the planned point at y = 0. With it: the point
# passed through roam.find_free_spot(point, 0.0, FREE_R) at build time (dry floor, room for a person), and kept out of
# the keep-clear circles; the result is cached per roam. tests/test_be6_site.gd checks every placed point.
# Offsets are changed in this file only (spec 2.6). No autoload identifiers (compiled before the autoloads in tests).
class_name BE6Site
extends RefCounted

const BE2_DOOR_HINT := Vector2(3963.8, -351.7)
const BE7_DOOR_HINT := Vector2(4014.9, -431.1)
const DOOR_BACK_M: float = 6.0
const INTERCOM_OUT: float = 1.2
const INTERCOM_SIDE_M: float = 4.0
const INTERCOM_SIDE_MAX_M: float = 12.0
const ROOM_FLOOR: int = 6
const FLOOR_H: float = 3.2
const KEEP_RADIUS: float = 6.0
const KEEP_WITHIN: float = 60.0
const FREE_R: int = 6
const PLAYGROUND_SIZE := Vector2(14.0, 10.0)   # along right x along fwd
const BIKES_PER_ROW: int = 8
const BIKE_GAP: float = 0.9                    # along fwd, between two parked bikes
## Point name -> [base ("spawn" | "door"), metres along fwd, metres along right].
const OFFSETS: Dictionary = {
	"plaza": ["spawn", 7.0, 3.0],
	"lift": ["spawn", -1.0, 10.0],
	"guard_booth": ["door", 9.0, -11.0],
	"playground": ["door", 6.0, -30.0],   # W10 home: was fwd 16, right 18, on the carriageway (y 0.05)
	"bike_row_1": ["door", 12.0, -16.0],
	"bike_row_2": ["door", 12.0, -20.0],
	"stall_banh_mi": ["door", 14.0, 8.0],
	"stall_tra_da": ["door", 13.0, -6.0],
	"notice_board": ["door", 0.3, 3.0],   # W10 home: the lobby notice board's [E] point (its mesh is on the wall behind)
}

static var _placed: Dictionary = {}   # name -> Vector3, for the roam of _placed_for
static var _placed_for: int = 0
static var _intercoms_raw: Array[Vector3] = []


static func _md() -> MapData:
	return MapData.load_default()


## The spawn transform (origin on the ground, -Z = fwd).
static func spawn() -> Transform3D:
	var md: MapData = _md()
	return md.spawn_transform() if md != null else Transform3D.IDENTITY


static func fwd() -> Vector3:
	return -spawn().basis.z


static func right() -> Vector3:
	return spawn().basis.x


## The site frame: origin = door(), basis x = right, z = -fwd (so -Z faces away from the tower, like the spawn).
static func frame() -> Transform3D:
	var sp: Transform3D = spawn()
	return Transform3D(sp.basis, door())


static func door() -> Vector3:
	return spawn().origin - fwd() * DOOR_BACK_M


static func door_anchor() -> Vector3:
	return spawn().origin


static func center() -> Vector3:
	var md: MapData = _md()
	var c: Variant = md.landmark("be6_center") if md != null else null
	return Vector3(float(c[0]), 0.0, float(c[1])) if c is Array and (c as Array).size() >= 2 else spawn().origin


static func room_origin() -> Vector3:
	var c: Vector3 = center()
	return Vector3(c.x, float(ROOM_FLOOR) * FLOOR_H, c.z)


## The planned point of a named spot (OFFSETS, or "bike_slot_<row 1..2>_<i 0..7>", "intercom_<0..2>"), y = 0.
static func raw(name: String) -> Vector3:
	if OFFSETS.has(name):
		var o: Array = OFFSETS[name]
		var base: Vector3 = spawn().origin if String(o[0]) == "spawn" else door()
		return base + fwd() * float(o[1]) + right() * float(o[2])
	if name.begins_with("bike_slot_"):
		var parts: PackedStringArray = name.trim_prefix("bike_slot_").split("_")
		var row: Vector3 = raw("bike_row_%s" % parts[0])
		var i: int = int(parts[1]) if parts.size() > 1 else 0
		return row + fwd() * ((float(i) - float(BIKES_PER_ROW - 1) * 0.5) * BIKE_GAP)
	if name.begins_with("intercom_"):
		var all_i: Array[Vector3] = _intercom_points()
		var k: int = int(name.trim_prefix("intercom_"))
		return all_i[k] if k >= 0 and k < all_i.size() else Vector3.ZERO
	return Vector3.ZERO


## Every single spot name placed through find_free_spot, in a fixed order (the test walks it).
static func names() -> PackedStringArray:
	var out := PackedStringArray(["plaza", "lift", "guard_booth", "playground", "bike_row_1", "bike_row_2", "stall_banh_mi", "stall_tra_da"])
	for r: int in [1, 2]:
		for i: int in BIKES_PER_ROW:
			out.append("bike_slot_%d_%d" % [r, i])
	for k: int in 3:
		out.append("intercom_%d" % k)
	return out


## A named spot; with roam, passed through find_free_spot and kept out of the keep-clear circles (cached per roam).
static func spot(name: String, roam: Node = null) -> Vector3:
	var p: Vector3 = raw(name)
	if roam == null or not is_instance_valid(roam) or not roam.has_method("find_free_spot"):
		return p
	if _placed_for != roam.get_instance_id():
		_placed.clear()
		_placed_for = roam.get_instance_id()
	if _placed.has(name):
		return _placed[name]
	var q: Vector3 = place(p, roam)
	_placed[name] = q
	return q


## find_free_spot(p, 0, FREE_R); a result inside a keep-clear circle is replaced by the nearest free ring point outside
## every circle. p itself (y = 0) when nothing is free (the test reports it).
static func place(p: Vector3, roam: Node) -> Vector3:
	var s: Variant = roam.call("find_free_spot", p, 0.0, FREE_R)
	if s is Vector3 and not in_keep_clear(s):
		return s
	for r: int in range(0, FREE_R + 1):
		var n: int = maxi(1, int(ceil(TAU * float(r))))
		for k: int in n:
			var ang: float = TAU * float(k) / float(n)
			var c: Vector3 = p + Vector3(cos(ang) * float(r), 0.0, sin(ang) * float(r))
			if in_keep_clear(c):
				continue
			var f: Variant = roam.call("free_spot_at", c, 0.0)
			if f is Vector3:
				return f
	return p


static func plaza(roam: Node = null) -> Vector3:
	return spot("plaza", roam)


static func lift(roam: Node = null) -> Vector3:
	return spot("lift", roam)


static func guard_booth(roam: Node = null) -> Vector3:
	return spot("guard_booth", roam)


static func playground(roam: Node = null) -> Vector3:
	return spot("playground", roam)


## The pad's orientation: x along right (PLAYGROUND_SIZE.x), z along fwd (PLAYGROUND_SIZE.y).
static func playground_basis() -> Basis:
	return spawn().basis


## The two row centres; each row runs along fwd.
static func bike_rows(roam: Node = null) -> Array[Vector3]:
	return [spot("bike_row_1", roam), spot("bike_row_2", roam)]


## The 16 bike spots: row 1 then row 2, BIKE_GAP apart along fwd.
static func bike_slots(roam: Node = null) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for r: int in [1, 2]:
		for i: int in BIKES_PER_ROW:
			out.append(spot("bike_slot_%d_%d" % [r, i], roam))
	return out


static func stall_banh_mi(roam: Node = null) -> Vector3:
	return spot("stall_banh_mi", roam)


static func stall_tra_da(roam: Node = null) -> Vector3:
	return spot("stall_tra_da", roam)


## The intercoms of BE6, BE2 and BE7, in that order.
static func intercoms(roam: Node = null) -> Array[Vector3]:
	return [spot("intercom_0", roam), spot("intercom_1", roam), spot("intercom_2", roam)]


## [[Vector2 centre (map x, z), float radius]]: the baked cinematic stage points near BE6.
static func keep_clear() -> Array:
	var out: Array = []
	var c: Vector3 = center()
	var s: Vector3 = spawn().origin
	var seen: Dictionary = {}
	for q: Vector2 in NightRoads.cine_clear_points():
		if q.distance_to(Vector2(c.x, c.z)) > KEEP_WITHIN and q.distance_to(Vector2(s.x, s.z)) > KEEP_WITHIN:
			continue
		var key: String = "%.1f,%.1f" % [q.x, q.y]
		if seen.has(key):
			continue
		seen[key] = true
		out.append([q, KEEP_RADIUS])
	return out


static func in_keep_clear(p: Vector3) -> bool:
	for k: Array in keep_clear():
		if Vector2(p.x, p.z).distance_to(k[0]) < float(k[1]):
			return true
	return false


# ---------------------------------------------------------------------------
# Intercoms: at the lobby doors
# ---------------------------------------------------------------------------
static func _intercom_points() -> Array[Vector3]:
	if not _intercoms_raw.is_empty():
		return _intercoms_raw
	var md: MapData = _md()
	_intercoms_raw.append(_be6_intercom(md))
	for h: Vector2 in [BE2_DOOR_HINT, BE7_DOOR_HINT]:
		_intercoms_raw.append(_wall_point(_footprint_at(md, h), h))
	return _intercoms_raw


## Beside BE6's door: INTERCOM_OUT m out from the tower face, INTERCOM_SIDE_M m to the side, the side and then the
## distance widened in 0.5 m steps until the point is outside every keep-clear circle and the tower footprint.
static func _be6_intercom(md: MapData) -> Vector3:
	var be6 := PackedVector2Array()
	if md != null and md.landmark("be6_outer") is Array:
		be6 = MapData.poly(md.landmark("be6_outer"))
	var base: Vector3 = door() + fwd() * INTERCOM_OUT
	var k: float = INTERCOM_SIDE_M
	while k <= INTERCOM_SIDE_MAX_M:
		for side: float in [1.0, -1.0]:
			var c: Vector3 = base + right() * (k * side)
			if in_keep_clear(c):
				continue
			if be6.size() >= 3 and Geometry2D.is_point_in_polygon(Vector2(c.x, c.z), be6):
				continue
			return Vector3(c.x, 0.0, c.z)
		k += 0.5
	return Vector3(base.x, 0.0, base.z)


## The footprint polygon containing p ("be6_outer" first), else the one nearest to p.
static func _footprint_at(md: MapData, p: Vector2) -> PackedVector2Array:
	if md == null:
		return PackedVector2Array()
	var be6: Variant = md.landmark("be6_outer")
	if be6 is Array and Geometry2D.is_point_in_polygon(p, MapData.poly(be6)):
		return MapData.poly(be6)
	var best := PackedVector2Array()
	var best_d: float = INF
	for b: Dictionary in md.buildings():
		var poly: PackedVector2Array = MapData.poly(b.get("outer", []))
		if poly.size() < 3 or poly[0].distance_to(p) > 300.0:
			continue
		if Geometry2D.is_point_in_polygon(p, poly):
			return poly
		for i: int in poly.size():
			var d: float = p.distance_to(Geometry2D.get_closest_point_to_segment(p, poly[i], poly[(i + 1) % poly.size()]))
			if d < best_d:
				best_d = d
				best = poly
	return best


## The wall point of poly nearest the door coordinate, then the nearest point around it (rings 0.1 m apart, 10 degree
## steps, the one nearest the coordinate on the first ring that has one) that is outside and INTERCOM_OUT m clear of
## every wall. BE2's and BE7's nearest points sit in inner corners: a push along one wall's normal would end up
## against the other wall.
static func _wall_point(poly: PackedVector2Array, hint: Vector2) -> Vector3:
	if poly.size() < 3:
		return Vector3(hint.x, 0.0, hint.y)
	var best_d: float = INF
	var foot: Vector2 = hint
	var edge := Vector2.RIGHT
	for i: int in poly.size():
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % poly.size()]
		if a.distance_to(b) < 0.01:
			continue
		var q: Vector2 = Geometry2D.get_closest_point_to_segment(hint, a, b)
		var d: float = q.distance_to(hint)
		if d < best_d:
			best_d = d
			foot = q
			edge = (b - a).normalized()
	var n := Vector2(-edge.y, edge.x)
	if Geometry2D.is_point_in_polygon(foot + n * 0.1, poly):
		n = -n
	var t: float = INTERCOM_OUT
	while t <= INTERCOM_OUT + 4.0:
		var got: bool = false
		var pick := Vector2.ZERO
		for k: int in 36:
			var c: Vector2 = foot + Vector2.from_angle(TAU * float(k) / 36.0) * t
			if Geometry2D.is_point_in_polygon(c, poly) or _wall_clearance(poly, c) < INTERCOM_OUT - 0.01:
				continue
			if not got or c.distance_to(hint) < pick.distance_to(hint):
				pick = c
				got = true
		if got:
			return Vector3(pick.x, 0.0, pick.y)
		t += 0.1
	var out: Vector2 = foot + n * INTERCOM_OUT
	return Vector3(out.x, 0.0, out.y)


## The distance from p to the nearest wall of poly.
static func _wall_clearance(poly: PackedVector2Array, p: Vector2) -> float:
	var d: float = INF
	for i: int in poly.size():
		d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, poly[i], poly[(i + 1) % poly.size()])))
	return d

