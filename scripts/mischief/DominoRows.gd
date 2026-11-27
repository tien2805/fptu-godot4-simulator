# File: res://scripts/mischief/DominoRows.gd
# "Domino xe máy" (Wave 10 stream mischief2, spec 2026-11-17-waves-8-9-master-design.md 9.3, plan
# docs/superpowers/plans/2026-11-26-w10-mischief2.md T2): rows of BIKES parked scooters that fall one by one like
# dominoes. A child of MischiefBook, made by StreetDetectors.Domino; the book's advance(dt) drives it.
#   Sites: the two BE6 rows (BE6Site.raw("bike_row_1/2") moved BE6_BACK m toward the tower: every bike at least 1 m
#   off the carriageway of the real road table; home places no bikes there) and the Chợ Gò Công stop (SITES: a kerb
#   spot 11 m from the stop, beside its side road). The roam's find_free_spot only gives a row its ground height (y),
#   never moves it. No row lies in a baked stage box or a keep-clear circle; the rows hide on the frame a cut starts
#   (MischiefBook.scene_cut). tests/test_mischief_street.gd checks the road gap, the boxes and BE6Home.keepout.
#   Mesh: one MultiMesh for the paint and one for the rest of a row (the FPTUCampusBuilder.BIKE_PARTS scooter merged
#   into two vertex-coloured meshes, built once), no colliders. visibility_range_end VIS_M.
#   A topple (the street page open): the bike rides into an END bike of a row at HIT_KMH or more (the segment it
#   covered since the last 4 Hz tick enters HIT_BOX around bike 0 or bike BIKES - 1), or [E] "Đá đổ hàng xe" at an
#   end bike on foot (Interact). A ride along a road beside a row, or through its middle, topples nothing. The row
#   falls from the hit end, bike after bike every STEP_S, each clank a step higher; an owner runs out: "Xe tao!!!"; two
#   stars (WantedDirector, up to STAR_HEAT[1]). Signal toppled(row, how) (the Domino detector ticks the line on it).
#   A fallen row stands up again RESET_S later once the player is AWAY_M away.
# Work: a 4 Hz tick (TICK_S), per frame only while a row falls. Hidden while MischiefBook.cut_active() (a cinematic,
# a story mission); refused while MischiefBook.refused() (the room, mayhem_blocked, the bike's other refusals).
# No autoload identifiers (compiled before the autoloads in tests).
class_name DominoRows
extends Node3D

signal toppled(row: int, how: String)

const BIKES: int = 8
const GAP: float = 0.9
const HIT_KMH: float = 30.0
## The hit box around an end bike, in the row's frame: x along the row, y along the bike (nose and tail).
const HIT_BOX: Vector2 = Vector2(0.8, 1.35)
const HIT_STEP: float = 0.2
const KICK_R: float = 1.9
const STEP_S: float = 0.22
const FALL_S: float = 0.3
const LEAN: float = 1.12                # radians: leaning on the next bike
const LAST_LEAN: float = 1.48           # the last one lies flat
const RESET_S: float = 40.0
const AWAY_M: float = 35.0
const TICK_S: float = 0.25
const VIS_M: float = 90.0
## The BE6 rows sit this far toward the tower from BE6Site's bike_row points (their nose ends stay 1 m off the road;
## 2.4 m and more reach home's podium keepout).
const BE6_BACK: float = 2.2
const OWNER_LINE: String = "Xe tao!!!"
const KICK_LABEL: String = "Đá đổ hàng xe"
## Map sites outside BE6: [name, centre (map x, z), row axis (map x, z)]. Measured on the map (road kerb 1.26 m,
## building clearance, 45 m from every stage point); tests/test_mischief_street.gd checks them. (The FPTU gate row of
## the first build was dropped: its kerb lies under 45 m from the gate's stage points.)
const SITES: Array = [
	["cho_go_cong", Vector2(1954.51, -76.253), Vector2(0.63255, 0.774519)],
]
const PART_COLS: Dictionary = {
	"tire": Color("#15181C"), "steel": Color("#9AA3AD"), "dark": Color("#23262B"), "lamp": Color("#FFF4C2"),
	"tail": Color("#E74C3C"),
}

static var _mesh_paint: ArrayMesh = null
static var _mesh_body: ArrayMesh = null

var book: MischiefBook = null
## One per row: {"name", "centre": Vector3, "axis": Vector3, "basis": Basis, "stand": Array[Transform3D] (local to the
## row node), "now": Array[Transform3D], "state": "stand" | "fall" | "down", "t0", "dir" (+1: falls toward +axis),
## "down_t", "node": Node3D, "paint": MultiMesh, "body": MultiMesh}.
var rows: Array[Dictionary] = []
var topples: int = 0                    # tests
var _acc: float = 0.0
var _clock: float = 0.0
var _prev_bike: Vector3 = Vector3.INF
var _entries: Array[int] = []
var _hidden: bool = false


## The planned row centres and axes without a roam (keepout, tests): [[name, Vector3 centre, Vector3 axis]].
static func planned() -> Array:
	var out: Array = []
	var f: Vector3 = BE6Site.fwd()
	for k: int in [1, 2]:
		out.append(["be6_%d" % k, BE6Site.raw("bike_row_%d" % k) - f * BE6_BACK, f])
	for s: Array in SITES:
		var c: Vector2 = s[1]
		var a: Vector2 = s[2]
		out.append([String(s[0]), Vector3(c.x, 0.0, c.y), Vector3(a.x, 0.0, a.y).normalized()])
	return out


func _ready() -> void:
	name = "DominoRows"
	_build_meshes()
	var roam: Node = book.roam if book else null
	var plan: Array = planned()
	for i: int in plan.size():
		var centre: Vector3 = plan[i][1]
		if roam != null and roam.has_method("find_free_spot"):
			var s: Variant = roam.call("find_free_spot", centre, 0.0, 3)
			if s is Vector3:
				centre.y = (s as Vector3).y          # the ground height only: the measured spot stays
		_add_row(String(plan[i][0]), centre, plan[i][2], i)
	if book:
		book.scene_cut.connect(_on_cut)


func _exit_tree() -> void:
	for id: int in _entries:
		Interact.remove(id)
	_entries.clear()


func _add_row(nm: String, centre: Vector3, axis: Vector3, idx: int) -> void:
	var x: Vector3 = Vector3(axis.x, 0.0, axis.z).normalized()
	var bs := Basis(x, Vector3.UP, x.cross(Vector3.UP))
	var node := Node3D.new()
	node.name = "Row_" + nm
	add_child(node)
	node.global_transform = Transform3D(bs, centre)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7300 + idx * 31
	var stand: Array[Transform3D] = []
	var cols: Array[Color] = []
	for k: int in BIKES:
		var along: float = (float(k) - float(BIKES - 1) * 0.5) * GAP
		var yaw: float = rng.randf_range(-0.1, 0.1)
		stand.append(Transform3D(Basis(Vector3.UP, yaw), Vector3(along, 0.0, rng.randf_range(-0.08, 0.08))))
		cols.append(FPTUCampusBuilder.BIKE_PAINTS[rng.randi() % FPTUCampusBuilder.BIKE_PAINTS.size()])
	var mm_p: MultiMesh = _multimesh(node, "Paint", _mesh_paint, stand, cols)
	var mm_b: MultiMesh = _multimesh(node, "Body", _mesh_body, stand, [])
	rows.append({"name": nm, "centre": centre, "axis": x, "basis": bs, "stand": stand, "now": stand.duplicate(),
		"state": "stand", "t0": 0.0, "dir": 1, "down_t": 0.0, "node": node, "paint": mm_p, "body": mm_b})
	var r: int = rows.size() - 1
	for end: int in [0, BIKES - 1]:
		var at: Vector3 = bike_pos(r, end)
		_entries.append(Interact.add(self, func() -> Vector3: return at + Vector3(0.0, 0.6, 0.0), KICK_R,
			func() -> String: return KICK_LABEL if can_topple(r) else "", kick.bind(r, end), {"priority": 1}))


func _multimesh(parent: Node3D, nm: String, mesh: Mesh, xfs: Array[Transform3D], cols: Array[Color]) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not cols.is_empty()
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for k: int in xfs.size():
		mm.set_instance_transform(k, xfs[k])
		if mm.use_colors:
			mm.set_instance_color(k, cols[k])
	mm.set_meta("cine_xforms", xfs.duplicate())   # FreeRoam's cinematic clutter check (headless RenderingServer returns none)
	var mmi := MultiMeshInstance3D.new()
	mmi.name = nm
	mmi.multimesh = mm
	mmi.visibility_range_end = VIS_M
	mmi.visibility_range_end_margin = 6.0
	mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	parent.add_child(mmi)
	return mm


## The two shared meshes: the paint parts (white, tinted by the instance colour) and the rest (vertex colours).
static func _build_meshes() -> void:
	if _mesh_paint != null:
		return
	_mesh_paint = _merge(true)
	_mesh_body = _merge(false)


static func _merge(paint: bool) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var colors := PackedColorArray()
	var idx := PackedInt32Array()
	for part: Dictionary in FPTUCampusBuilder.BIKE_PARTS:
		var is_paint: bool = String(part["mat"]) == "paint"
		if is_paint != paint:
			continue
		var col: Color = Color.WHITE if is_paint else PART_COLS.get(String(part["mat"]), Color("#555A60"))
		var a: Array = FPTUCampusBuilder._bike_part_mesh(part).get_mesh_arrays()
		var xf: Transform3D = FPTUCampusBuilder._bike_part_xform(part)
		var base: int = verts.size()
		var pv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var pn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		for i: int in pv.size():
			verts.append(xf * pv[i])
			norms.append((xf.basis * pn[i]).normalized())
			colors.append(col)
		var pi: Variant = a[Mesh.ARRAY_INDEX]
		if pi is PackedInt32Array and not (pi as PackedInt32Array).is_empty():
			for j: int in (pi as PackedInt32Array):
				idx.append(base + j)
		else:
			for j: int in pv.size():
				idx.append(base + j)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.35 if paint else 0.8
	mat.metallic = 0.25 if paint else 0.1
	m.surface_set_material(0, mat)
	return m


# ---------------------------------------------------------------------------
# Topples
# ---------------------------------------------------------------------------
func can_topple(r: int) -> bool:
	return r >= 0 and r < rows.size() and String(rows[r]["state"]) == "stand" and not _hidden and book != null \
		and is_instance_valid(book) and book.armed() and not book.refused() and MischiefBook.page_open("street")


## [E] at an end bike (on foot): the row falls away from the kicker.
func kick(r: int, end: int) -> bool:
	if book.mounted() or not can_topple(r):
		return false
	return topple(r, 1 if end == 0 else -1, "kick")


## The row falls, starting at its -axis end (dir +1) or its +axis end (dir -1).
func topple(r: int, dir: int, how: String) -> bool:
	if not can_topple(r):
		return false
	var row: Dictionary = rows[r]
	row["state"] = "fall"
	row["t0"] = _clock
	row["dir"] = dir
	topples += 1
	var at: Vector3 = row["centre"]
	for k: int in BIKES:
		var pitch: float = 0.8 + 0.07 * float(k)
		book.later(STEP_S * float(k) + FALL_S * 0.8, func() -> void: book.sound("clank", at, -1.0, pitch))
	_two_stars(at)
	_owner(row)
	toppled.emit(r, how)
	return true


func _two_stars(at: Vector3) -> void:
	var w: WantedDirector = book.wanted()
	if w and w.stars < 2:
		w.add_heat(maxf(WantedDirector.STAR_HEAT[1] - w.heat, 0.01), at, "domino")


## An owner runs out from the far side and shouts at the row.
func _owner(row: Dictionary) -> void:
	var bs: Basis = row["basis"]
	var c: Vector3 = row["centre"]
	var nose: Vector3 = -bs.z
	var start: Vector3 = c + nose * 9.0 + bs.x * 2.0
	var stop: Vector3 = c + nose * 1.8
	book.later(1.0, func() -> void:
		var o: Node3D = book.spawn_actor("rider", start, stop, 12.0)
		book.walk_to(o, stop, 4.5, func() -> void:
			if is_instance_valid(o):
				book.play_clip(o, "facepalm", 2.0)
				book.say(o, OWNER_LINE, 2.6)))


func fallen(r: int) -> bool:
	return String(rows[r]["state"]) == "down"


## The transform of bike k of row r now (local to the row node; tests).
func bike_xform(r: int, k: int) -> Transform3D:
	return (rows[r]["now"] as Array)[k]


## World position of bike k of row r standing.
func bike_pos(r: int, k: int) -> Vector3:
	var row: Dictionary = rows[r]
	return Transform3D(row["basis"], row["centre"]) * ((row["stand"] as Array)[k] as Transform3D).origin


# ---------------------------------------------------------------------------
# Time
# ---------------------------------------------------------------------------
## The book's advance: the 4 Hz tick, and the falling rows every frame.
func advance(dt: float) -> void:
	_clock += dt
	_acc += dt
	if _acc >= TICK_S:
		_acc = fmod(_acc, TICK_S)
		_tick()
	for r: int in rows.size():
		if String(rows[r]["state"]) == "fall":
			_animate(r)


func _tick() -> void:
	var cut: bool = book.cut_active()
	if cut != _hidden:
		_hidden = cut
		visible = not cut
	var bike: Node3D = book.bike()
	var p1: Vector3 = bike.global_position if bike and book.mounted() else Vector3.INF
	if p1 != Vector3.INF and _prev_bike != Vector3.INF:
		var v: float = float(bike.get("current_speed_ms")) if "current_speed_ms" in bike else _prev_bike.distance_to(p1) / TICK_S
		if absf(v) >= HIT_KMH / 3.6:
			_check_hit(_prev_bike, p1)
	_prev_bike = p1
	var pp: Vector3 = book.ppos()
	for r: int in rows.size():
		var row: Dictionary = rows[r]
		if String(row["state"]) == "down" and _clock - float(row["down_t"]) >= RESET_S \
				and MischiefBook.flat(pp, row["centre"]) > AWAY_M:
			_stand_up(r)


## The bike's path since the last tick hits a row when a point of it (sampled every HIT_STEP m) lies in the box of an
## end bike: HIT_BOX.x along the row (the bike's half width and a rider), HIT_BOX.y along the bike (its half length and
## a rider). A ride along a road beside the row, or through its middle, hits nothing.
func _check_hit(p0: Vector3, p1: Vector3) -> void:
	var n: int = maxi(1, int(ceil(MischiefBook.flat(p0, p1) / HIT_STEP)))
	for r: int in rows.size():
		if String(rows[r]["state"]) != "stand":
			continue
		var c: Vector3 = rows[r]["centre"]
		var a := Vector2(p0.x, p0.z)
		var b := Vector2(p1.x, p1.z)
		var reach: float = GAP * BIKES * 0.5 + HIT_BOX.length()
		if Geometry2D.get_closest_point_to_segment(Vector2(c.x, c.z), a, b).distance_to(Vector2(c.x, c.z)) > reach:
			continue
		var inv: Transform3D = Transform3D(rows[r]["basis"], c).affine_inverse()
		for k: int in [0, BIKES - 1]:                  # only an end bike starts the fall
			var e: Vector3 = ((rows[r]["stand"] as Array)[k] as Transform3D).origin
			var hit: bool = false
			for i: int in n + 1:
				var q: Vector3 = inv * p0.lerp(p1, float(i) / float(n))
				if absf(q.x - e.x) <= HIT_BOX.x and absf(q.z - e.z) <= HIT_BOX.y:
					hit = true
					break
			if hit:
				topple(r, 1 if k == 0 else -1, "hit")
				break


func _animate(r: int) -> void:
	var row: Dictionary = rows[r]
	var t: float = _clock - float(row["t0"])
	var dir: int = int(row["dir"])
	var stand: Array = row["stand"]
	var now: Array = row["now"]
	var mp: MultiMesh = row["paint"]
	var mb: MultiMesh = row["body"]
	for n: int in BIKES:
		var k: int = n if dir > 0 else BIKES - 1 - n
		var u: float = clampf((t - STEP_S * float(n)) / FALL_S, 0.0, 1.0)
		var lean: float = (LAST_LEAN if n == BIKES - 1 else LEAN) * u * u
		var xf: Transform3D = (stand[k] as Transform3D) * Transform3D(Basis(Vector3(0.0, 0.0, 1.0), -float(dir) * lean), Vector3.ZERO)
		now[k] = xf
		mp.set_instance_transform(k, xf)
		mb.set_instance_transform(k, xf)
	if t >= STEP_S * float(BIKES - 1) + FALL_S:
		row["state"] = "down"
		row["down_t"] = _clock


func _stand_up(r: int) -> void:
	var row: Dictionary = rows[r]
	var stand: Array = row["stand"]
	for k: int in BIKES:
		(row["paint"] as MultiMesh).set_instance_transform(k, stand[k])
		(row["body"] as MultiMesh).set_instance_transform(k, stand[k])
	row["now"] = stand.duplicate()
	row["state"] = "stand"


func _on_cut() -> void:
	_hidden = true
	visible = false
