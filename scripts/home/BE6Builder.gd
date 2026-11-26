# File: res://scripts/home/BE6Builder.gd
# BE6 from the outside (Wave 10 stream home, spec 2026-11-17-waves-8-9-master-design.md section 13.1): code-built
# geometry on the `be6_outer` footprint and the BE6Site frame, in front of the TowerKit shell (the shell is not touched).
#   build_podium(root)  the two-storey podium skin round the whole footprint (a code-drawn shopfront atlas, bays of about
#                       BAY_M, the lobby in the middle of the front face), the ledge on top of it, the lobby canopy with its
#                       tie rods, and the lift annex (the two lift cars, with a collider). Returns {"mesh", "glow", "ms"}.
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
const LOBBY_HALF: float = 3.2        # the lobby bay: r -3.2 to 3.2 on the front face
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
static func build_podium(root: Node3D) -> Dictionary:
	var t0: int = Time.get_ticks_usec()
	var skin := MapBuilder.Batch.new()
	var solid := MapBuilder.Batch.new()
	solid.col_on = true
	var glow := MapBuilder.Batch.new()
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
			_bays(skin, glow, _face_pt(lo), _face_pt(-LOBBY_HALF), n)
			_lobby(skin, glow, _face_pt(-LOBBY_HALF), _face_pt(LOBBY_HALF), n)
			_bays(skin, glow, _face_pt(LOBBY_HALF), _face_pt(hi), n)
		else:
			_bays(skin, glow, a, c, n)
	_ledge(solid)
	_canopy(solid, glow)
	_annex(solid)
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
	_annex_body(root)
	return {"mesh": mi, "glow": gi, "ms": float(Time.get_ticks_usec() - t0) / 1000.0}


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


static func _annex_body(root: Node3D) -> void:
	var body := StaticBody3D.new()
	body.name = "BE6AnnexBody"
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(ANNEX_R1 - ANNEX_R0, ANNEX_H, ANNEX_F + 0.3)
	cs.shape = bx
	body.add_child(cs)
	root.add_child(body)
	body.global_transform = site_xf((ANNEX_R0 + ANNEX_R1) * 0.5, (ANNEX_F - 0.3) * 0.5, ANNEX_H * 0.5)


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
	m.albedo_color = Color(GLOW_WARM.r, GLOW_WARM.g, GLOW_WARM.b, 0.55)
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
