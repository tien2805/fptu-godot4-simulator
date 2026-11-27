# File: res://scripts/home/BE6Builder.gd
# BE6 from the outside (Wave 10 stream home, spec 2026-11-17-waves-8-9-master-design.md section 13.1): code-built
# geometry on the `be6_outer` footprint and the BE6Site frame, in front of the TowerKit shell (the shell is not touched).
#   build(root)  everything outside, as one merged mesh, one night glow mesh, a few labels and box colliders:
#     - the two-storey podium skin round the whole footprint (a code-drawn shopfront atlas, bays of about BAY_M, the lobby
#       in the middle of the front face between two plain piers), the ledge on top of it, the lobby canopy with its tie
#       rods and the "BE6" plaque, the lift annex (the two lift cars, the "Sức chứa 10 người" sticker on car 1);
#     - the notice board on the right pier (BE6Site.OFFSETS "notice_board": its [E] point is 0.3 m in front of it, the
#       text and the [E] are mischief2's);
#     - the guard booth just behind BE6Site.guard_booth() (the guard's spot stays free in front of it) with its barrier,
#       planters and benches along the face, the playground at BE6Site.playground() (two swings, a slide, a seesaw and the
#       bench at playground() - fwd * 4 facing +fwd);
#     - the lit crown on the roof parapet (night glow) and the red warning light (blinks day and night).
#   Returns {"mesh", "glow", "labels", "ms"}.
# Site frame: r = metres along BE6Site.right(), f = along BE6Site.fwd() (away from the tower), y up, origin BE6Site.door().
# The baked cinematic stages: four be6_door boxes cover r -3.5 to 7.7 from f 0.05 out; a visible mesh poking 0.16 to 2.5 m
# above their floor inside a box would move the stage. So on the front face every vertex in that band stays within
# SKIN_OUT / GLOW_OUT (<= 0.03 m) of the wall, the canopy hangs at CANOPY_Y (above the band) and the lift annex starts at
# r ANNEX_R0. tests/test_be6_home.gd checks every built vertex against the baked boxes.
# Forecourt geometry is one merged mesh wider than 30 m (FreeRoam's cinematic scan tests its vertices, not its box); the
# night glow is one additive mesh in group vice_neon (ViceStyle shows it at night only).
# No autoload identifiers (compiled before the autoloads in tests).
class_name BE6Builder
extends RefCounted

const PODIUM_H: float = 6.4          # two storeys of 3.2 m
const SKIN_OUT: float = 0.02         # the skin stands this far out of the tower wall
const GLOW_OUT: float = 0.03         # the night glow quads, just over the skin
const BAY_M: float = 4.8
const LOBBY_HALF: float = 2.4        # the lobby bay: r -2.4 to 2.4 on the front face
const PIER_R: float = 4.0            # plain piers from LOBBY_HALF to PIER_R on both sides (the notice board's wall)
const LEDGE_OUT: float = 0.45
const LEDGE_T: float = 0.3
const CANOPY_HALF: float = 5.0
const CANOPY_DEPTH: float = 4.2
const CANOPY_Y: float = 3.3          # underside; the fascia hangs to CANOPY_Y - 0.2 (still above the 2.5 m band)
const CANOPY_T: float = 0.25
const ANNEX_R0: float = 9.7
const ANNEX_R1: float = 14.6
const ANNEX_F: float = 2.8
const ANNEX_H: float = 3.4
## The two lift doors on the annex front, centres along r (car 1 = the LiftPanel prank, car 2 = the room).
const LIFT_DOORS: Array[float] = [10.4, 12.8]
const LIFT_DOOR_W: float = 1.1
const LIFT_DOOR_H: float = 2.2
## The guard booth (x along right, y up, z along fwd) and how far behind BE6Site.guard_booth() its centre stands.
const BOOTH_SIZE := Vector3(2.0, 2.5, 2.0)
const BOOTH_BACK: float = 2.0
## Planters and benches in a row FACE_ROW_F in front of the face, by r.
const FACE_ROW_F: float = 1.0
const PLANTERS: Array[float] = [-7.5, -12.5, -17.5, 16.5, 20.5]
const BENCHES: Array[float] = [-10.0, -15.0, 18.5]
## Playground pieces on the pad: (x along right, z along fwd) from BE6Site.playground(); the centre stays free.
const SWING := Vector2(-4.0, 1.5)
const SLIDE := Vector2(4.0, 0.0)
const SEESAW := Vector2(0.0, 3.0)
const ATLAS_W: int = 512
const ATLAS_H: int = 256

const CREAM := Color("#E9E2D2")
const STONE := Color("#CFC6B4")
const STEEL := Color("#9AA0A8")
const STEEL_DARK := Color("#5D636B")
const CANOPY_COL := Color("#F4F1EA")
const FASCIA_COL := Color("#2B2F3A")
const ANNEX_COL := Color("#E4DCCB")
const GLOW_WARM := Color(1.0, 0.78, 0.52)

static var _atlas: ImageTexture = null
## The roam of the build in progress (BE6Site spots are placed through its find_free_spot); null = the planned points.
static var _roam: Node = null


# ---------------------------------------------------------------------------
# Frame
# ---------------------------------------------------------------------------
## A point of the site frame: door + right * r + fwd * f + up * y.
static func site(r: float, f: float, y: float = 0.0) -> Vector3:
	return BE6Site.door() + BE6Site.right() * r + BE6Site.fwd() * f + Vector3(0.0, y, 0.0)


## The site frame's basis at a point (x = right, z = -fwd, like the spawn).
static func site_xf(r: float, f: float, y: float = 0.0) -> Transform3D:
	return Transform3D(BE6Site.spawn().basis, site(r, f, y))


## The be6_outer footprint as an open ring (map x, z).
static func footprint() -> PackedVector2Array:
	var md: MapData = MapData.load_default()
	if md == null or not (md.landmark("be6_outer") is Array):
		return PackedVector2Array()
	return MapBuilder._open(MapData.poly(md.landmark("be6_outer")))


## The footprint's walls: [{"a", "c" (Vector2), "out" (outward unit normal), "len", "front" (the lobby face)}].
static func edges() -> Array:
	var fp: PackedVector2Array = footprint()
	var out: Array = []
	var door := Vector2(BE6Site.door().x, BE6Site.door().z)
	var best_i: int = -1
	var best_d: float = INF
	for i: int in fp.size():
		var a: Vector2 = fp[i]
		var c: Vector2 = fp[(i + 1) % fp.size()]
		var ln: float = a.distance_to(c)
		if ln < 0.05:
			continue
		var d: Vector2 = (c - a) / ln
		var n := Vector2(d.y, -d.x)
		if Geometry2D.is_point_in_polygon(a.lerp(c, 0.5) + n * 0.1, fp):
			n = -n
		var dd: float = door.distance_to(Geometry2D.get_closest_point_to_segment(door, a, c))
		if dd < best_d:
			best_d = dd
			best_i = out.size()
		out.append({"a": a, "c": c, "out": n, "len": ln, "front": false})
	if best_i >= 0:
		out[best_i]["front"] = true
	return out


# ---------------------------------------------------------------------------
# The podium
# ---------------------------------------------------------------------------
static func build(root: Node3D, roam: Node = null) -> Dictionary:
	var t0: int = Time.get_ticks_usec()
	_roam = roam
	var skin := MapBuilder.Batch.new()
	var solid := MapBuilder.Batch.new()
	solid.col_on = true
	var glow := MapBuilder.Batch.new()
	glow.col_on = true
	glow.col = GLOW_WARM
	var r_axis: Vector3 = BE6Site.right()
	var door: Vector3 = BE6Site.door()
	for e: Dictionary in edges():
		var a: Vector2 = e["a"]
		var c: Vector2 = e["c"]
		var n: Vector2 = e["out"]
		if bool(e["front"]):
			# the front face: shop bays, the lobby bay in the middle, shop bays; pieces by r along the face
			var ra: float = (Vector3(a.x, 0.0, a.y) - door).dot(r_axis)
			var rc: float = (Vector3(c.x, 0.0, c.y) - door).dot(r_axis)
			var lo: float = minf(ra, rc)
			var hi: float = maxf(ra, rc)
			_bays(skin, glow, _face_pt(lo), _face_pt(-PIER_R), n)
			_pier(skin, _face_pt(-PIER_R), _face_pt(-LOBBY_HALF), n)
			_lobby(skin, glow, _face_pt(-LOBBY_HALF), _face_pt(LOBBY_HALF), n)
			_pier(skin, _face_pt(LOBBY_HALF), _face_pt(PIER_R), n)
			_bays(skin, glow, _face_pt(PIER_R), _face_pt(hi), n)
		else:
			_bays(skin, glow, a, c, n)
	_ledge(solid)
	_canopy(solid, glow)
	_annex(solid)
	_notice_board(solid)
	_booth(solid, glow)
	_planters(solid)
	_playground(solid)
	_crown(glow)
	var mesh := ArrayMesh.new()
	skin.st.commit(mesh)
	mesh.surface_set_material(mesh.get_surface_count() - 1, _skin_mat())
	mesh.surface_set_name(mesh.get_surface_count() - 1, "podium")
	solid.st.commit(mesh)
	mesh.surface_set_material(mesh.get_surface_count() - 1, _solid_mat())
	mesh.surface_set_name(mesh.get_surface_count() - 1, "solid")
	var mi := MeshInstance3D.new()
	mi.name = "BE6Podium"
	mi.mesh = mesh
	root.add_child(mi)
	var gm := ArrayMesh.new()
	glow.st.commit(gm)
	var gi := MeshInstance3D.new()
	gi.name = "BE6Glow"
	gi.mesh = gm
	gi.material_override = _glow_mat()
	gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi.visible = false   # ViceStyle shows the vice_neon group at night only
	gi.add_to_group(&"vice_neon")
	root.add_child(gi)
	var labels: Array[Label3D] = _labels(root)
	_bodies(root)
	_red_light(root)
	_roam = null
	return {"mesh": mi, "glow": gi, "labels": labels, "ms": float(Time.get_ticks_usec() - t0) / 1000.0}


## The front face's wall point at r (map x, z).
static func _face_pt(r: float) -> Vector2:
	var p: Vector3 = site(r, 0.0)
	return Vector2(p.x, p.z)


static func _v3(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


## Shop bays from a to c on a wall with outward normal n: one atlas cell (u 0 to 0.5) per bay, a glow quad over the
## shop glass of each.
static func _bays(skin: MapBuilder.Batch, glow: MapBuilder.Batch, a: Vector2, c: Vector2, n: Vector2) -> void:
	var ln: float = a.distance_to(c)
	if ln < 0.3:
		return
	var nb: int = maxi(1, roundi(ln / BAY_M))
	var o: Vector2 = n * SKIN_OUT
	var og: Vector2 = n * GLOW_OUT
	var want := Vector3(n.x, 0.0, n.y)
	for k: int in nb:
		var p0: Vector2 = a.lerp(c, float(k) / float(nb))
		var p1: Vector2 = a.lerp(c, float(k + 1) / float(nb))
		MapBuilder._quad(skin, _v3(p0 + o, 0.0), _v3(p1 + o, 0.0), _v3(p1 + o, PODIUM_H), _v3(p0 + o, PODIUM_H),
			Vector2(0.0, 1.0), Vector2(0.5, 1.0), Vector2(0.5, 0.0), Vector2(0.0, 0.0), want)
		# the lit shop glass (atlas px 12 to 244 across, 150 to 250 down: 0.24 to 2.72 m up)
		var g0: Vector2 = p0.lerp(p1, 12.0 / 256.0) + og
		var g1: Vector2 = p0.lerp(p1, 244.0 / 256.0) + og
		var y0: float = PODIUM_H * (1.0 - 250.0 / 256.0)
		var y1: float = PODIUM_H * (1.0 - 150.0 / 256.0)
		MapBuilder._quad(glow, _v3(g0, y0), _v3(g1, y0), _v3(g1, y1), _v3(g0, y1),
			Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, want)


## The lobby bay (atlas u 0.5 to 1): double-height glass, the doors in the middle.
static func _lobby(skin: MapBuilder.Batch, glow: MapBuilder.Batch, a: Vector2, c: Vector2, n: Vector2) -> void:
	var o: Vector2 = n * SKIN_OUT
	var og: Vector2 = n * GLOW_OUT
	var want := Vector3(n.x, 0.0, n.y)
	MapBuilder._quad(skin, _v3(a + o, 0.0), _v3(c + o, 0.0), _v3(c + o, PODIUM_H), _v3(a + o, PODIUM_H),
		Vector2(0.5, 1.0), Vector2(1.0, 1.0), Vector2(1.0, 0.0), Vector2(0.5, 0.0), want)
	var g0: Vector2 = a.lerp(c, 10.0 / 256.0) + og
	var g1: Vector2 = a.lerp(c, 246.0 / 256.0) + og
	MapBuilder._quad(glow, _v3(g0, 0.1), _v3(g1, 0.1), _v3(g1, PODIUM_H * (1.0 - 20.0 / 256.0)), _v3(g0, PODIUM_H * (1.0 - 20.0 / 256.0)),
		Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, want)


## The ledge on top of the podium: a LEDGE_OUT slab round the footprint at PODIUM_H.
static func _ledge(b: MapBuilder.Batch) -> void:
	var fp: PackedVector2Array = footprint()
	if fp.size() < 3:
		return
	var grown: Array = Geometry2D.offset_polygon(fp, LEDGE_OUT, Geometry2D.JOIN_MITER)
	if grown.is_empty():
		return
	var outer: PackedVector2Array = grown[0]
	b.col = STONE
	for piece: PackedVector2Array in MapBuilder._subtract([outer], [fp]):
		MapBuilder._emit_polygon(b, piece, PODIUM_H + LEDGE_T, Vector3.UP, 0.25)
		MapBuilder._emit_polygon(b, piece, PODIUM_H, Vector3.DOWN, 0.25)
	for i: int in outer.size():
		var p0: Vector2 = outer[i]
		var p1: Vector2 = outer[(i + 1) % outer.size()]
		if p0.distance_to(p1) < 0.01:
			continue
		var d: Vector2 = (p1 - p0).normalized()
		var nn := Vector2(d.y, -d.x)
		if Geometry2D.is_point_in_polygon(p0.lerp(p1, 0.5) + nn * 0.05, outer):
			nn = -nn
		MapBuilder._quad(b, _v3(p0, PODIUM_H), _v3(p1, PODIUM_H), _v3(p1, PODIUM_H + LEDGE_T), _v3(p0, PODIUM_H + LEDGE_T),
			Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector3(nn.x, 0.0, nn.y))


## The lobby canopy: a slab at CANOPY_Y, a dark fascia (the plaque's ground) and two tie rods up to the wall; a warm
## glow strip on its underside at night.
static func _canopy(b: MapBuilder.Batch, glow: MapBuilder.Batch) -> void:
	b.col = CANOPY_COL
	obox(b, site_xf(0.0, CANOPY_DEPTH * 0.5, CANOPY_Y + CANOPY_T * 0.5), Vector3(CANOPY_HALF * 2.0, CANOPY_T, CANOPY_DEPTH))
	b.col = FASCIA_COL
	obox(b, site_xf(0.0, CANOPY_DEPTH - 0.1, CANOPY_Y + 0.1), Vector3(CANOPY_HALF * 2.0 + 0.1, 0.6, 0.2))
	b.col = STEEL_DARK
	for s: float in [-1.0, 1.0]:
		beam(b, site(s * (CANOPY_HALF - 0.4), SKIN_OUT, CANOPY_Y + 2.9), site(s * (CANOPY_HALF - 0.4), CANOPY_DEPTH - 0.4, CANOPY_Y + CANOPY_T), 0.08)
	var d: Vector3 = Vector3.DOWN
	MapBuilder._quad(glow, site(-CANOPY_HALF + 0.6, 0.5, CANOPY_Y - 0.01), site(CANOPY_HALF - 0.6, 0.5, CANOPY_Y - 0.01),
		site(CANOPY_HALF - 0.6, CANOPY_DEPTH - 0.6, CANOPY_Y - 0.01), site(-CANOPY_HALF + 0.6, CANOPY_DEPTH - 0.6, CANOPY_Y - 0.01),
		Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, d)


## The lift annex: a box out of the front face (r ANNEX_R0 to ANNEX_R1, f 0 to ANNEX_F), a roof cap, the two steel lift
## doors with their seams and a floor plate over each.
static func _annex(b: MapBuilder.Batch) -> void:
	var rm: float = (ANNEX_R0 + ANNEX_R1) * 0.5
	var w: float = ANNEX_R1 - ANNEX_R0
	b.col = ANNEX_COL
	obox(b, site_xf(rm, (ANNEX_F - 0.3) * 0.5, ANNEX_H * 0.5), Vector3(w, ANNEX_H, ANNEX_F + 0.3))
	b.col = STONE
	obox(b, site_xf(rm, (ANNEX_F - 0.3) * 0.5 + 0.1, ANNEX_H + 0.1), Vector3(w + 0.3, 0.2, ANNEX_F + 0.5))
	for k: int in LIFT_DOORS.size():
		var r: float = LIFT_DOORS[k]
		b.col = STEEL_DARK
		obox(b, site_xf(r, ANNEX_F + 0.02, LIFT_DOOR_H * 0.5 + 0.05), Vector3(LIFT_DOOR_W + 0.24, LIFT_DOOR_H + 0.18, 0.04))
		b.col = STEEL
		obox(b, site_xf(r, ANNEX_F + 0.05, LIFT_DOOR_H * 0.5), Vector3(LIFT_DOOR_W, LIFT_DOOR_H, 0.03))
		b.col = STEEL_DARK
		obox(b, site_xf(r, ANNEX_F + 0.07, LIFT_DOOR_H * 0.5), Vector3(0.02, LIFT_DOOR_H, 0.01))
		b.col = FASCIA_COL
		obox(b, site_xf(r, ANNEX_F + 0.04, LIFT_DOOR_H + 0.4), Vector3(0.5, 0.22, 0.04))


## The plain pier beside the lobby (a cream patch of the atlas).
static func _pier(skin: MapBuilder.Batch, a: Vector2, c: Vector2, n: Vector2) -> void:
	var o: Vector2 = n * SKIN_OUT
	var u0 := Vector2(0.002, 0.012)
	var u1 := Vector2(0.008, 0.06)
	MapBuilder._quad(skin, _v3(a + o, 0.0), _v3(c + o, 0.0), _v3(c + o, PODIUM_H), _v3(a + o, PODIUM_H),
		Vector2(u0.x, u1.y), Vector2(u1.x, u1.y), Vector2(u1.x, u0.y), u0, Vector3(n.x, 0.0, n.y))


## The notice board on the right pier, flat on the wall (f 0 to 0.035: inside no stage box). Its [E] point is
## BE6Site.raw("notice_board"), 0.3 m in front of it.
static func _notice_board(b: MapBuilder.Batch) -> void:
	var r: float = notice_r()
	b.col = Color("#6E4A30")
	obox(b, site_xf(r, 0.012, 1.45), Vector3(1.0, 1.1, 0.024))
	b.col = Color("#C9A46A")
	obox(b, site_xf(r, 0.026, 1.43), Vector3(0.9, 0.98, 0.004))
	var papers: Array = [[-0.25, 1.65, 0.3, 0.38, Color("#FFFFFF")], [0.15, 1.7, 0.36, 0.28, Color("#FFF3B0")],
		[-0.18, 1.18, 0.34, 0.36, Color("#F4F1EA")], [0.22, 1.2, 0.3, 0.4, Color("#FFD6E7")]]
	for pp: Array in papers:
		b.col = pp[4]
		obox(b, site_xf(r + float(pp[0]), 0.031, float(pp[1])), Vector3(float(pp[2]), float(pp[3]), 0.004))


## The notice board's r along the front face (the BE6Site row "notice_board": [base, f, r]).
static func notice_r() -> float:
	var row: Array = BE6Site.OFFSETS.get("notice_board", ["door", 0.3, 3.0])
	return float(row[2])


## The guard booth: centre BOOTH_BACK m behind BE6Site.guard_booth() (the guard's spot is in front of its door), a
## window band, a roof, and the barrier with its arm raised beside it.
static func booth_centre(roam: Node = null) -> Vector3:
	return BE6Site.guard_booth(roam) - BE6Site.fwd() * BOOTH_BACK


static func _booth(b: MapBuilder.Batch, glow: MapBuilder.Batch) -> void:
	var c: Vector3 = booth_centre(_roam)
	var xf := Transform3D(BE6Site.spawn().basis, c)
	var rt: Vector3 = BE6Site.right()
	var fw: Vector3 = BE6Site.fwd()
	b.col = Color("#F2EEE6")
	obox(b, xf.translated(Vector3(0.0, BOOTH_SIZE.y * 0.5, 0.0)), BOOTH_SIZE)
	b.col = Color("#2E6FA8")
	obox(b, xf.translated(Vector3(0.0, BOOTH_SIZE.y + 0.08, 0.0)), Vector3(BOOTH_SIZE.x + 0.5, 0.16, BOOTH_SIZE.z + 0.5))
	b.col = Color("#22343F")
	obox(b, xf.translated(Vector3(0.0, 1.55, 0.0)), Vector3(BOOTH_SIZE.x + 0.02, 0.8, BOOTH_SIZE.z - 0.3))
	obox(b, xf.translated(Vector3(0.0, 1.55, 0.0)), Vector3(BOOTH_SIZE.x - 0.3, 0.8, BOOTH_SIZE.z + 0.02))
	b.col = Color("#8A6A4C")
	obox(b, Transform3D(xf.basis, c + fw * (BOOTH_SIZE.z * 0.5 + 0.01) + rt * 0.45 + Vector3(0.0, 1.0, 0.0)), Vector3(0.75, 2.0, 0.02))
	glow.col = GLOW_WARM
	for s: float in [-1.0, 1.0]:
		var p: Vector3 = c + fw * s * (BOOTH_SIZE.z * 0.5 + 0.02)
		MapBuilder._quad(glow, p - rt * 0.8 + Vector3(0, 1.2, 0), p + rt * 0.8 + Vector3(0, 1.2, 0), p + rt * 0.8 + Vector3(0, 1.9, 0),
			p - rt * 0.8 + Vector3(0, 1.9, 0), Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, fw * s)
	# the barrier: a post and the arm raised at 75 degrees, red and white
	var post: Vector3 = barrier_post()
	b.col = Color("#3A3F47")
	obox(b, Transform3D(xf.basis, post + Vector3(0.0, 0.5, 0.0)), Vector3(0.28, 1.0, 0.28))
	var top: Vector3 = post + Vector3(0.0, 1.0, 0.0)
	var dir: Vector3 = (-rt * cos(deg_to_rad(75.0)) + Vector3.UP * sin(deg_to_rad(75.0))).normalized()
	for k: int in 6:
		b.col = Color("#D63A3A") if k % 2 == 0 else Color("#F4F1EA")
		beam(b, top + dir * (0.6 * float(k)), top + dir * (0.6 * float(k + 1)), 0.09)


static func barrier_post() -> Vector3:
	return booth_centre(_roam) - BE6Site.right() * (BOOTH_SIZE.x * 0.5 + 0.6) + BE6Site.fwd() * (BOOTH_SIZE.z * 0.5 - 0.2)


## Planters and benches along the front face (none within 3 m of the intercom, none in a stage box or the annex).
static func _planters(b: MapBuilder.Batch) -> void:
	for r: float in PLANTERS:
		b.col = Color("#B9B2A2")
		obox(b, site_xf(r, FACE_ROW_F, 0.275), Vector3(1.6, 0.55, 0.6))
		b.col = Color("#4E3A2A")
		obox(b, site_xf(r, FACE_ROW_F, 0.56), Vector3(1.5, 0.03, 0.5))
		for k: int in 3:
			b.col = Color("#3E8E4A").lerp(Color("#5DAA4F"), float(k) * 0.4)
			obox(b, site_xf(r - 0.5 + 0.5 * float(k), FACE_ROW_F, 0.85 + 0.08 * float(k % 2)), Vector3(0.55, 0.6, 0.5))
	for r2: float in BENCHES:
		_bench(b, site_xf(r2, FACE_ROW_F, 0.0))


## A bench at xf (origin on the ground): the seat faces xf's -Z, the backrest is on its +Z side.
static func _bench(b: MapBuilder.Batch, xf: Transform3D) -> void:
	b.col = Color("#9C6B45")
	obox(b, xf.translated_local(Vector3(0.0, 0.45, 0.0)), Vector3(1.6, 0.06, 0.45))
	obox(b, xf.translated_local(Vector3(0.0, 0.75, 0.2)), Vector3(1.6, 0.3, 0.05))
	b.col = Color("#3A3F47")
	for s: float in [-0.7, 0.7]:
		obox(b, xf.translated_local(Vector3(s, 0.22, 0.0)), Vector3(0.06, 0.44, 0.4))


## A point of the playground pad: x along right, z along fwd from BE6Site.playground().
static func pg(x: float, z: float, y: float = 0.0) -> Vector3:
	return BE6Site.playground(_roam) + BE6Site.right() * x + BE6Site.fwd() * z + Vector3(0.0, y, 0.0)


static func _playground(b: MapBuilder.Batch) -> void:
	var bas: Basis = BE6Site.playground_basis()
	var sz: Vector2 = BE6Site.PLAYGROUND_SIZE
	b.col = Color("#3E8E5A")
	obox(b, Transform3D(bas, pg(0.0, 0.0, 0.02)), Vector3(sz.x, 0.04, sz.y))
	b.col = Color("#E0B23A")
	for s: float in [-1.0, 1.0]:
		obox(b, Transform3D(bas, pg(s * sz.x * 0.5, 0.0, 0.06)), Vector3(0.15, 0.12, sz.y))
		obox(b, Transform3D(bas, pg(0.0, s * sz.y * 0.5, 0.06)), Vector3(sz.x, 0.12, 0.15))
	# two swings
	var sw: Vector3 = pg(SWING.x, SWING.y)
	var rt: Vector3 = BE6Site.right()
	var fw: Vector3 = BE6Site.fwd()
	b.col = Color("#2E6FA8")
	for s2: float in [-1.4, 1.4]:
		for t: float in [-0.8, 0.8]:
			beam(b, sw + rt * s2 + fw * t, sw + rt * s2 + Vector3(0.0, 2.3, 0.0), 0.08)
	beam(b, sw - rt * 1.5 + Vector3(0.0, 2.3, 0.0), sw + rt * 1.5 + Vector3(0.0, 2.3, 0.0), 0.1)
	for s3: float in [-0.6, 0.6]:
		b.col = Color("#A7ADB5")
		for t2: float in [-0.18, 0.18]:
			beam(b, sw + rt * (s3 + t2) + Vector3(0.0, 2.28, 0.0), sw + rt * (s3 + t2) + Vector3(0.0, 0.5, 0.0), 0.02)
		b.col = Color("#D63A3A")
		obox(b, Transform3D(bas, sw + rt * s3 + Vector3(0.0, 0.48, 0.0)), Vector3(0.48, 0.04, 0.22))
	# the slide: a platform on four posts, a ladder, the chute down along +fwd
	var sl: Vector3 = pg(SLIDE.x, SLIDE.y)
	b.col = Color("#F2C200")
	for p: Vector2 in [Vector2(-0.45, -0.45), Vector2(0.45, -0.45), Vector2(-0.45, 0.45), Vector2(0.45, 0.45)]:
		obox(b, Transform3D(bas, sl + rt * p.x + fw * p.y + Vector3(0.0, 0.65, 0.0)), Vector3(0.08, 1.3, 0.08))
	b.col = Color("#D63A3A")
	obox(b, Transform3D(bas, sl + Vector3(0.0, 1.2, 0.0)), Vector3(1.0, 0.08, 1.0))
	b.col = Color("#A7ADB5")
	for k: int in 4:
		obox(b, Transform3D(bas, sl - fw * 0.55 + Vector3(0.0, 0.3 * float(k + 1), 0.0)), Vector3(0.6, 0.04, 0.05))
	b.col = Color("#3FB8AF")
	var c0: Vector3 = sl + fw * 0.5 + Vector3(0.0, 1.2, 0.0)
	var c1: Vector3 = sl + fw * 3.0 + Vector3(0.0, 0.25, 0.0)
	var cd: Vector3 = c1 - c0
	var cy: Vector3 = cd.normalized()
	var cz: Vector3 = rt.cross(cy).normalized()
	obox(b, Transform3D(Basis(rt, cy, cz), (c0 + c1) * 0.5), Vector3(0.7, cd.length(), 0.05))
	for s4: float in [-0.37, 0.37]:
		obox(b, Transform3D(Basis(rt, cy, cz), (c0 + c1) * 0.5 + rt * s4 + cz * 0.08), Vector3(0.05, cd.length(), 0.2))
	# the seesaw
	var ss: Vector3 = pg(SEESAW.x, SEESAW.y)
	var tilt: Basis = bas.rotated(fw, deg_to_rad(9.0))
	b.col = Color("#3A3F47")
	obox(b, Transform3D(bas, ss + Vector3(0.0, 0.22, 0.0)), Vector3(0.3, 0.44, 0.3))
	b.col = Color("#FF4FA3")
	obox(b, Transform3D(tilt, ss + Vector3(0.0, 0.48, 0.0)), Vector3(3.0, 0.07, 0.3))
	b.col = Color("#F4F1EA")
	for s5: float in [-1.2, 1.2]:
		obox(b, Transform3D(tilt, ss + Vector3(0.0, 0.48, 0.0) + tilt.x * s5 + Vector3(0.0, 0.18, 0.0)), Vector3(0.05, 0.3, 0.05))
	# the bench at playground() - fwd * 4, facing +fwd (its back on the -fwd side)
	_bench(b, playground_bench_xf())


## The playground bench: origin on the ground at BE6Site.playground() - fwd * 4; its seat faces +fwd (-Z = fwd).
static func playground_bench_xf() -> Transform3D:
	return Transform3D(BE6Site.playground_basis(), BE6Site.playground(_roam) - BE6Site.fwd() * 4.0)


## The crown: a pink glow band round the roof parapet (night only).
static func _crown(glow: MapBuilder.Batch) -> void:
	var fp: PackedVector2Array = footprint()
	if fp.size() < 3:
		return
	var grown: Array = Geometry2D.offset_polygon(fp, 0.35, Geometry2D.JOIN_MITER)
	if grown.is_empty():
		return
	var ring: PackedVector2Array = grown[0]
	var h: float = tower_height()
	glow.col = Color("#FF4FA3")
	for i: int in ring.size():
		var p0: Vector2 = ring[i]
		var p1: Vector2 = ring[(i + 1) % ring.size()]
		if p0.distance_to(p1) < 0.01:
			continue
		var d: Vector2 = (p1 - p0).normalized()
		var nn := Vector2(d.y, -d.x)
		if Geometry2D.is_point_in_polygon(p0.lerp(p1, 0.5) + nn * 0.05, ring):
			nn = -nn
		MapBuilder._quad(glow, _v3(p0, h + 0.2), _v3(p1, h + 0.2), _v3(p1, h + 1.3), _v3(p0, h + 1.3),
			Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector3(nn.x, 0.0, nn.y))
	glow.col = GLOW_WARM


static func tower_height() -> float:
	var md: MapData = MapData.load_default()
	if md != null:
		for bd: Dictionary in md.buildings():
			if int(bd.get("id", 0)) == TowerKit.BE6_ID:
				return MapBuilder._building_height(bd)
	return 96.0


## The red warning light on the roof corner nearest the door: blinks day and night (a shader, no script).
static func _red_light(root: Node3D) -> void:
	var fp: PackedVector2Array = footprint()
	if fp.size() < 3:
		return
	var door := Vector2(BE6Site.door().x, BE6Site.door().z)
	var best: Vector2 = fp[0]
	for p: Vector2 in fp:
		if p.distance_to(door) < best.distance_to(door):
			best = p
	var c: Vector2 = MapBuilder._centroid(fp)
	var at: Vector2 = best + (c - best).normalized() * 0.8
	var mi := MeshInstance3D.new()
	mi.name = "BE6RedLight"
	var sm := SphereMesh.new()
	sm.radius = 0.35
	sm.height = 0.7
	sm.radial_segments = 10
	sm.rings = 5
	mi.mesh = sm
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = RED_LIGHT_SHADER
	mat.shader = sh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	mi.global_position = Vector3(at.x, tower_height() + 2.0, at.y)


const RED_LIGHT_SHADER: String = "shader_type spatial;\nrender_mode unshaded, cull_back;\nvoid fragment() {\n\tfloat on = step(0.45, fract(TIME * 0.6));\n\tALBEDO = vec3(1.0, 0.08, 0.05) * mix(0.25, 2.2, on);\n}\n"


## The labels: the BE6 plaque on the canopy fascia, the board's head, the lift's "THANG MÁY" and its sticker, the booth.
static func _labels(root: Node3D) -> Array[Label3D]:
	var out: Array[Label3D] = []
	var face: Basis = BE6Site.spawn().basis.rotated(Vector3.UP, PI)   # +Z along fwd: read from the forecourt
	out.append(_label(root, "BE6Plaque", "BE6", 120, 0.006, Color("#E3C27A"), Transform3D(face, site(0.0, CANOPY_DEPTH + 0.03, CANOPY_Y + 0.12))))
	out.append(_label(root, "NoticeHead", "BẢNG TIN", 40, 0.004, Color("#F4F1EA"), Transform3D(face, site(notice_r(), 0.04, 2.12))))
	out.append(_label(root, "LiftSign", "THANG MÁY", 48, 0.005, Color("#2B2F3A"), Transform3D(face, site((ANNEX_R0 + ANNEX_R1) * 0.5, ANNEX_F + 0.05, ANNEX_H - 0.35))))
	out.append(_label(root, "LiftSticker", "Sức chứa 10 người\nTối đa 680 kg", 22, 0.0035, Color("#2B2F3A"), Transform3D(face, site(LIFT_DOORS[0], ANNEX_F + 0.09, 1.45))))
	var bc: Vector3 = booth_centre(_roam)
	out.append(_label(root, "BoothSign", "BẢO VỆ", 40, 0.005, Color("#2E6FA8"), Transform3D(face, bc + BE6Site.fwd() * (BOOTH_SIZE.z * 0.5 + 0.03) + Vector3(0.0, 2.2, 0.0))))
	return out


static func _label(root: Node3D, n: String, text: String, size: int, px: float, col: Color, xf: Transform3D) -> Label3D:
	var l := Label3D.new()
	l.name = n
	l.text = text
	l.font_size = size
	l.pixel_size = px
	l.modulate = col
	l.outline_size = 4
	l.outline_modulate = Color(0.08, 0.08, 0.1, 0.6)
	l.double_sided = false
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	l.visibility_range_end = 45.0
	l.visibility_range_end_margin = 6.0
	l.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	root.add_child(l)
	l.global_transform = xf
	return l


## Box colliders: the annex, the booth, the barrier post, planters, benches, the playground pieces.
static func _bodies(root: Node3D) -> void:
	var body := StaticBody3D.new()
	body.name = "BE6SiteBody"
	root.add_child(body)
	var bas: Basis = BE6Site.spawn().basis
	var boxes: Array = [
		[Transform3D(bas, site((ANNEX_R0 + ANNEX_R1) * 0.5, (ANNEX_F - 0.3) * 0.5, ANNEX_H * 0.5)), Vector3(ANNEX_R1 - ANNEX_R0, ANNEX_H, ANNEX_F + 0.3)],
		[Transform3D(bas, booth_centre(_roam) + Vector3(0.0, BOOTH_SIZE.y * 0.5, 0.0)), BOOTH_SIZE],
		[Transform3D(bas, barrier_post() + Vector3(0.0, 0.5, 0.0)), Vector3(0.28, 1.0, 0.28)],
		[Transform3D(bas, pg(SWING.x - 1.4, SWING.y, 1.15)), Vector3(0.2, 2.3, 1.7)],
		[Transform3D(bas, pg(SWING.x + 1.4, SWING.y, 1.15)), Vector3(0.2, 2.3, 1.7)],
		[Transform3D(bas, pg(SLIDE.x, SLIDE.y, 0.62)), Vector3(1.0, 1.25, 1.0)],
		[Transform3D(bas, pg(SEESAW.x, SEESAW.y, 0.3)), Vector3(3.0, 0.6, 0.3)],
		[playground_bench_xf().translated_local(Vector3(0.0, 0.45, 0.05)), Vector3(1.6, 0.9, 0.5)],
	]
	for r: float in PLANTERS:
		boxes.append([site_xf(r, FACE_ROW_F, 0.5), Vector3(1.6, 1.0, 0.6)])
	for r2: float in BENCHES:
		boxes.append([site_xf(r2, FACE_ROW_F, 0.45), Vector3(1.6, 0.9, 0.5)])
	for bx: Array in boxes:
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = bx[1]
		cs.shape = sh
		body.add_child(cs)
		cs.global_transform = bx[0]


# ---------------------------------------------------------------------------
# Geometry helpers (vertex colour from b.col)
# ---------------------------------------------------------------------------
## An oriented box: xf's origin is its centre, its basis the box axes (size along x, y, z).
static func obox(b: MapBuilder.Batch, xf: Transform3D, size: Vector3) -> void:
	var h: Vector3 = size * 0.5
	var bx: Vector3 = xf.basis.x.normalized()
	var by: Vector3 = xf.basis.y.normalized()
	var bz: Vector3 = xf.basis.z.normalized()
	var c: Vector3 = xf.origin
	var p: Array[Vector3] = []
	for k: int in 8:
		p.append(c + bx * (h.x if k & 1 else -h.x) + by * (h.y if k & 2 else -h.y) + bz * (h.z if k & 4 else -h.z))
	var z := Vector2.ZERO
	MapBuilder._quad(b, p[2], p[3], p[7], p[6], z, z, z, z, by)
	MapBuilder._quad(b, p[0], p[1], p[5], p[4], z, z, z, z, -by)
	MapBuilder._quad(b, p[4], p[5], p[7], p[6], z, z, z, z, bz)
	MapBuilder._quad(b, p[0], p[1], p[3], p[2], z, z, z, z, -bz)
	MapBuilder._quad(b, p[1], p[5], p[7], p[3], z, z, z, z, bx)
	MapBuilder._quad(b, p[0], p[4], p[6], p[2], z, z, z, z, -bx)


## A square beam of width w from p to q.
static func beam(b: MapBuilder.Batch, p: Vector3, q: Vector3, w: float) -> void:
	var d: Vector3 = q - p
	var ln: float = d.length()
	if ln < 0.001:
		return
	var y: Vector3 = d / ln
	var x: Vector3 = y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
	var z: Vector3 = x.cross(y).normalized()
	obox(b, Transform3D(Basis(x, y, z), (p + q) * 0.5), Vector3(w, ln, w))


# ---------------------------------------------------------------------------
# Materials and the code-drawn atlas
# ---------------------------------------------------------------------------
static func _skin_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = atlas()
	m.roughness = 0.85
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


static func _solid_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.8
	return m


static func _glow_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(1.0, 1.0, 1.0, 0.55)
	m.no_depth_test = false
	return m


## The podium atlas (ATLAS_W x ATLAS_H): u 0 to 0.5 one shop bay of two storeys, u 0.5 to 1 the lobby bay. v 0 is the top
## of the podium (6.4 m), 40 px per metre up.
static func atlas() -> ImageTexture:
	if _atlas != null:
		return _atlas
	var img := Image.create(ATLAS_W, ATLAS_H, false, Image.FORMAT_RGBA8)
	img.fill(CREAM)
	# --- shop bay (x 0 to 255)
	img.fill_rect(Rect2i(0, 124, 256, 8), STONE)                         # the slab line between the storeys
	img.fill_rect(Rect2i(0, 128, 256, 22), Color("#20242E"))             # the sign band
	for k: int in 5:
		img.fill_rect(Rect2i(30 + k * 40, 135, 26, 8), Color("#F4F1EA") if k % 2 == 0 else Color("#FF4FA3"))
	img.fill_rect(Rect2i(8, 148, 240, 104), Color("#D9D2C2"))            # the shopfront frame
	img.fill_rect(Rect2i(12, 150, 232, 100), Color("#2B4A5A"))           # the shop glass
	for k2: int in 64:
		var x: int = 20 + k2 * 2
		if x + 40 < 244:
			img.fill_rect(Rect2i(x + 40, 150 + k2, 6, 2), Color("#4E7486"))   # a reflection streak
	for xm: int in [70, 128, 186]:
		img.fill_rect(Rect2i(xm - 2, 150, 4, 100), Color("#B9B2A2"))     # mullions
	img.fill_rect(Rect2i(0, 250, 256, 6), Color("#8E8A80"))              # the plinth
	for wx: int in [28, 140]:                                             # upper storey: two windows
		img.fill_rect(Rect2i(wx - 4, 26, 96, 80), Color("#F4F1EA"))
		img.fill_rect(Rect2i(wx, 30, 88, 72), Color("#3A5566"))
		img.fill_rect(Rect2i(wx + 42, 30, 4, 72), Color("#F4F1EA"))
		img.fill_rect(Rect2i(wx - 6, 104, 100, 6), STONE)                 # sill
	# --- lobby bay (x 256 to 511)
	img.fill_rect(Rect2i(256, 0, 256, 20), STONE)
	img.fill_rect(Rect2i(266, 20, 236, 232), Color("#D9D2C2"))
	img.fill_rect(Rect2i(270, 24, 228, 228), Color("#29434F"))           # double-height glass
	for xl: int in [314, 360, 408, 454]:
		img.fill_rect(Rect2i(xl - 2, 24, 4, 228), Color("#B9B2A2"))
	img.fill_rect(Rect2i(270, 118, 228, 5), Color("#B9B2A2"))            # the transom between the storeys
	img.fill_rect(Rect2i(344, 152, 80, 100), Color("#1C2C34"))           # the doors
	img.fill_rect(Rect2i(382, 152, 4, 100), Color("#B9B2A2"))
	img.fill_rect(Rect2i(372, 196, 3, 22), Color("#E6E9ED"))             # handles
	img.fill_rect(Rect2i(393, 196, 3, 22), Color("#E6E9ED"))
	img.fill_rect(Rect2i(256, 250, 256, 6), Color("#8E8A80"))
	img.generate_mipmaps()
	_atlas = ImageTexture.create_from_image(img)
	return _atlas
