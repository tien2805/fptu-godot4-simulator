# File: res://scripts/city/TowerKit.gd
# One kit for every skinned building of the wave "phố thật" (brief 2026-11-19-real-streets-brief.md, stream towers;
# plan docs/superpowers/plans/2026-11-19-rs-towers.md). MapBuilder.build_building delegates here (its first three
# lines) for a building whose data has a "skin" (TowerSkins.SKINS) at lod 0 or 1; lod 2 keeps the plain boxes of
# MapBuilder._build_buildings. Microsoft footprints are never skinned. Static only, no autoload names.
#
# ATLAS CONTRACT (assets/textures/city_skin_<skin>.png, 512 x 768, drawn by generate_city_textures.py; enforced by
#   tests/test_tower_kit.gd and tests/test_city_textures.py):
#   - nine rows of 85.3 px, one storey each: row 0 the crown storey, rows 1-6 body storeys, rows 7-8 the podium.
#     The storey -> row rule is TowerSkins.row_for (podium rows, the skin's "low" rows, its body "cycle", its "top"
#     rows); short faces and east faces may take the skin's "short_row" / "east_row"; extra geometry (mall pleats, the
#     Opus frame, the Ginza cornice and dormers) samples the skin's "swatch" row. v of row r = [r / 9, (r + 1) / 9]
#     inset half a texel.
#   - rows 0-6: u = metres along the facade / TowerSkins.TILE_M (18 m, six 3 m bays), growing to the viewer's right,
#     0 at the viewer's left end of every run (a run = the wall between two sharp corners: every edge of a plain ring,
#     the straight edges plus the arcs between them round a rounded corner, so the facade is continuous round it).
#     Beverly's white corner frames (SV1): its rounded arcs, and on BE6 (sharp corners; its runs start at the main
#     corners) the first and last BEVERLY_STRIP_M of every run, sample the white band at the top of row 0 (UV2 on the
#     dark top cell row), so they sit on the corners and nowhere else.
#   - rows 7-8: eight shopfront cells of one bay and two storeys: row 8 the ground storey, row 7 the storey above (the
#     sign above the 4.0 m canopy). On a FRONT edge (a carriageway within FRONT_REACH_M in front of it) each bay shows the
#     cell PodiumPlan.cell_for(id, edge, bay) on both storeys, never mirrored, with PodiumPlan's counting (the edges and
#     bays of the data `outer` ring, looked up by id, whatever outline is drawn); a podium of one storey shows rows 7-8 squashed
#     into it. Every other podium wall shows row 8 of a hashed cell on every podium storey (no sign on back walls).
#     Ginza ("arcade_m"): its tall ground storey (TowerSkins "ground_h") shows rows 7-8 as one continuous arcade strip,
#     u = metres / arcade_m.
#   - UV2 (the night emission map city_skin_<skin>_e.png, 256 x 256, an 8 x 8 grid of one-bay one-storey cells):
#     x = (bay + building shift + edge shift) / 8, y = the cell row of the storey kind: 0 the top storey (dark but the
#     lumiere LED and the mall pleat lines), 1-6 the other storeys ((storey + shifts) mod 6 + 1), 7 the front podium (the
#     shop cell's column, both podium storeys stretched over the row). Lumière keeps both x shifts at 0 so column 0 (the
#     LED corner line) is always the left end of a run. ViceStyle lights it at sign_energy (TowerSkins.material carries
#     meta facade_style "skin_<skin>").
#   - three surfaces per building, in this order: "walls" (TowerSkins.material(skin)), "roof" (MapBuilder roof),
#     "parapet" (TowerSkins.trim_material(): vertex colours; parapets, crowns, canopies, the plant room, entrances,
#     hoarding). Collider: the plain footprint prism (every ring's walls up to the parapet top, the roof) as one
#     trimesh, as an unskinned building has, plus the roof's plant room box; every other shape of the kit is visual only. Node name and meta building_id as
#     MapBuilder (+ meta "skin"); the floating name label as MapBuilder, never on a "skyline" building or the mall
#     (landmarks letters its canopy).
# BE6 is skinned but keeps its footprint: no podium (data podium 0), no canopy, no rounded corners (its podium, lobby
# and site are Wave 10's; the baked BE6 cinematic stages must not change).
# Màn 1 (RoadManager's detail pass: lod 0 without colliders, over its lod-2 boxes) gets the skins only: an Opus tower
# is closed to the top there (no open frame, no cranes, no hoarding).
class_name TowerKit
extends RefCounted

static var _opus_first: int = -1
static var _section_mesh: ArrayMesh = null
static var _crane_mat: StandardMaterial3D = null
static var _by_id_md: MapData = null
static var _by_id: Dictionary = {}

## A "front" edge has a carriageway within FRONT_REACH_M in front of it: 30 m against the brief's 25 m, because the
## Oasis and Solari towers stand 20-28 m back from their roads (setbacks measured on the data).
const FRONT_REACH_M: float = 30.0
const FRONT_MIN_M: float = 4.0
const CANOPY_Y: float = 4.0
const CANOPY_DEPTH: float = 1.6
const CANOPY_T: float = 0.2
const CANOPY_MIN_M: float = 0.6
## canopies, entrance slabs and posts keep this far off a carriageway edge (and never over it)
const CANOPY_CLEAR_M: float = 0.5
const ENTRANCE_DEPTH_M: float = 6.0
const ENTRANCE_MIN_M: float = 2.5
const ENTRANCE_CODES: Array[String] = ["BE1", "BE2", "BE3", "BE5", "BE7"]
const BE6_ID: int = 1308943355
const PARAPET_H: Dictionary = {"beverly": 1.5, "glory": 2.0, "mall": 2.0, "ginza": 0.6, "opus": 0.3}
const PARAPET_DEFAULT: float = 1.0
const PARAPET_T: float = 0.3
const DOOR_GLASS: Color = Color("#2A333C")
const PLANT_ROOM: Color = Color("#C9C6BF")
const PLANT_ROOM_SIZE := Vector3(6.0, 2.6, 4.0)
## Beverly rounded corners (spec 13.1, R1.1): convex corners of 90 +- CORNER_TOL_DEG degrees whose two edges are at least
## CORNER_MIN_EDGE_M long, radius CORNER_R in CORNER_SEGS flat segments (only exact data vertices: the dilated outlines of
## Màn 1 have square joins, so their chamfered corners stay sharp).
const CORNER_R: float = 3.0
const CORNER_SEGS: int = 3
## Beverly's white corner frame: the white band at the top of atlas row 0 (generate_city_textures.py, v 0..0.32 of the
## row), inset; BE6's straight strips are BEVERLY_STRIP_M wide on each face of a corner
const WHITE_V0: float = 0.04 / 9.0
const WHITE_V1: float = 0.28 / 9.0
const BEVERLY_STRIP_M: float = 0.5
const CORNER_MIN_EDGE_M: float = 8.0
const CORNER_TOL_DEG: float = 20.0
## Lumière LED corner line: the first LUMI_CORNER_M of a run from a main corner use emission column 0, the rest
## LUMI_CHUNK_M chunks over columns 1-7
const LUMI_CORNER_M: float = 3.0
const LUMI_CHUNK_M: float = 21.0
## Origami "step3": the two longest faces step back STEP_M, 2 x STEP_M, 3 x STEP_M every two storeys over the top
## STEP_STOREYS storeys (terraces with a low rail in front of every step).
const STEP_STOREYS: int = 6
const STEP_M: float = 2.5
## Ginza: a cornice band CORNICE_OUT out and CORNICE_H tall under the roof line, half-round dormers of DORMER_R every
## DORMER_EVERY_M on the faces of FRONT_MIN_M or more, all on the skin's swatch row.
const CORNICE_OUT: float = 0.6
const CORNICE_H: float = 0.7
const DORMER_R: float = 1.2
const DORMER_EVERY_M: float = 5.0
## Opus One (R4, spec 13.3): the top SITE_OPEN_STOREYS storeys an open frame (slabs SLAB_T thick, columns COLUMN_W wide
## every COLUMN_EVERY_M round the outline, on the swatch row); two tower cranes (mast sections CRANE_SECTION_M tall,
## CRANE_W wide, jib CRANE_JIB_M over the tower, counter-jib CRANE_COUNTER_M, the mast top CRANE_ABOVE_M over the roof),
## the lattice one MultiMesh, a BoxShape3D per mast; the blue hoarding HOARDING_H tall on the site edges by a road.
const SITE_OPEN_STOREYS: int = 8
const SLAB_T: float = 0.35
const COLUMN_W: float = 0.6
const COLUMN_EVERY_M: float = 6.0
const CRANE_SECTION_M: float = 4.0
const CRANE_W: float = 1.6
const CRANE_JIB_M: float = 50.0
const CRANE_COUNTER_M: float = 15.0
const CRANE_ABOVE_M: float = 15.0
const CRANE_COLOR: Color = Color("#F2C200")
const COUNTERWEIGHT: Color = Color("#8C8C88")
const HOARDING: Color = Color("#2E7DBA")
const HOARDING_H: float = 2.4
const CINE_CLEAR_M: float = 45.0
## VinMall pleats and the raised parapet (see _emit_mall).
const PLEAT_M: float = 3.0
const PLEAT_OUT: float = 0.8
const PLEAT_SECTION_M: float = 20.0
const PLEAT_CLEAR_M: float = 1.0
const MALL_RAISED_H: float = 4.0

## Wall vertices of one building, indexed (walls need their own UV2, so they skip MapBuilder.Batch; a wall quad is
## 4 vertices + 6 indices written in one call: the kit's build time is mostly these quads).
class Walls:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var idx := PackedInt32Array()

	## One vertical wall quad a -> c from y0 to y1 facing `out`: atlas u ua (at a) .. uc, v vt (top) .. vb (bottom);
	## UV2 x xa .. xc, y e0 (top) .. e1. Wound clockwise seen from `out` (Godot front faces, as MapBuilder._tri).
	func wall(a: Vector2, c: Vector2, y0: float, y1: float, ua: float, uc: float, vt: float, vb: float, xa: float, xc: float, e0: float, e1: float, out: Vector2) -> void:
		var n0: int = verts.size()
		verts.append(Vector3(a.x, y0, a.y))
		verts.append(Vector3(c.x, y0, c.y))
		verts.append(Vector3(c.x, y1, c.y))
		verts.append(Vector3(a.x, y1, a.y))
		var nn := Vector3(out.x, 0.0, out.y)
		norms.append(nn)
		norms.append(nn)
		norms.append(nn)
		norms.append(nn)
		uvs.append(Vector2(ua, vb))
		uvs.append(Vector2(uc, vb))
		uvs.append(Vector2(uc, vt))
		uvs.append(Vector2(ua, vt))
		uv2s.append(Vector2(xa, e1))
		uv2s.append(Vector2(xc, e1))
		uv2s.append(Vector2(xc, e0))
		uv2s.append(Vector2(xa, e0))
		# (c0 - a0) x (c1 - a0) = (-dz, 0, dx) * h: along `out` -> swap the order (MapBuilder._tri)
		if (c.x - a.x) * out.y - (c.y - a.y) * out.x > 0.0:
			idx.append_array([n0, n0 + 2, n0 + 1, n0, n0 + 3, n0 + 2])
		else:
			idx.append_array([n0, n0 + 1, n0 + 2, n0, n0 + 2, n0 + 3])

	## One triangle whose front faces `want` (flat normal), for the shapes that are not wall quads.
	func tri(p0: Vector3, p1: Vector3, p2: Vector3, t0: Vector2, t1: Vector2, t2: Vector2, s0: Vector2, s1: Vector2, s2: Vector2, want: Vector3) -> void:
		var nrm: Vector3 = (p1 - p0).cross(p2 - p0)
		var l2: float = nrm.length_squared()
		if l2 < 1e-10:
			return
		var n0: int = verts.size()
		nrm = nrm / sqrt(l2)
		if nrm.dot(want) < 0.0:
			nrm = -nrm
			idx.append_array([n0, n0 + 1, n0 + 2])
		else:
			idx.append_array([n0, n0 + 2, n0 + 1])
		verts.append_array([p0, p1, p2])
		norms.append_array([nrm, nrm, nrm])
		uvs.append_array([t0, t1, t2])
		uv2s.append_array([s0, s1, s2])

	func arrays() -> Array:
		var a: Array = []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = verts
		a[Mesh.ARRAY_NORMAL] = norms
		a[Mesh.ARRAY_TEX_UV] = uvs
		a[Mesh.ARRAY_TEX_UV2] = uv2s
		a[Mesh.ARRAY_INDEX] = idx
		return a


# ===========================================================================
# PUBLIC API
# ===========================================================================

## True when the kit builds `b`: a known skin, not a Microsoft footprint, at lod 0 or 1.
static func handles(b: Dictionary, o: Dictionary) -> bool:
	if not b.has("skin") or not TowerSkins.has(str(b["skin"])):
		return false
	if MapBuilder.is_msft(b):
		return false
	return int(o.get("lod", 0)) < 2


## Builds one skinned building under `parent` (header). Returns the MeshInstance3D (null for a broken outline).
static func build(parent: Node3D, b: Dictionary, opts: Dictionary = {}) -> Node3D:
	var o: Dictionary = MapBuilder._defaults(opts)
	var skin: String = str(b["skin"])
	var s: Dictionary = TowerSkins.SKINS[skin]
	var bid: int = int(b.get("id", 0))
	var levels: int = MapBuilder._building_levels(b)
	var height: float = MapBuilder._building_height(b)
	var outer: PackedVector2Array = MapBuilder._open(MapData.poly(b.get("outer", [])))
	if outer.size() < 3:
		return null
	var inners: Array = []
	for ring: Variant in b.get("inner", []):
		var r: PackedVector2Array = MapBuilder._open(MapData.poly(ring))
		if r.size() >= 3:
			inners.append(r)
	var name: String = MapBuilder.building_node_name(b)
	var podium: int = clampi(int(b.get("podium", 0)), 0, maxi(0, levels - 1))
	if bid == BE6_ID:
		podium = 0
	var ctx: Dictionary = {"skin": skin, "s": s, "bid": bid, "levels": levels, "height": height, "podium": podium,
		"crown": str(b.get("crown", "flat")), "name": name, "ys": _storey_ys(s, levels, height),
		"xs": 0 if skin == "lumiere" else int(MapBuilder._hash01(bid, 7) * 8.0) % 8,
		"ys_shift": int(MapBuilder._hash01(bid, 8) * 6.0) % 6, "b": b}
	var W := Walls.new()
	var rb := MapBuilder.Batch.new()
	var pb := MapBuilder.Batch.new()
	pb.col_on = true
	var sharp := PackedByteArray()
	var arc := PackedByteArray()
	if skin == "beverly" and bid != BE6_ID:
		var rr: Array = _round_corners(outer)
		outer = rr[0]
		sharp = rr[1]
		arc = rr[2]
	elif skin == "beverly":
		# BE6: runs from main corner to main corner, a white strip at both ends of each (_emit_ring)
		sharp = _corner_flags(outer)
		ctx["corner_strips"] = true
	elif skin == "lumiere":
		# the LED corner lines: runs start only at the main corners (UV2 column 0 there, _emit_ring)
		sharp = _corner_flags(outer)
		ctx["lumi_corners"] = sharp.count(1) > 0
	var base: Dictionary = _ring_data(outer, false, sharp)
	if arc.size() == outer.size():
		for sg: Dictionary in base["segs"]:
			sg["white"] = arc[int(sg["i"])] == 1
	var longest: float = 0.0
	for sg: Dictionary in base["segs"]:
		longest = maxf(longest, float(sg["len"]))
	ctx["longest"] = longest
	var rings: Array = [base]
	for ri: int in range(inners.size()):
		var rd: Dictionary = _ring_data(inners[ri], true)
		for sg: Dictionary in rd["segs"]:
			sg["edge"] = int(sg["edge"]) + 64 * (ri + 1)
			sg["front"] = false
		rings.append(rd)
	# Origami "step3": the two longest faces step back over the top six storeys
	var steps: Array = []
	if str(ctx["crown"]) == "step3" and inners.is_empty() and levels - STEP_STOREYS > podium:
		steps = _step_rings(outer, levels)
	# Opus One "site": the top SITE_OPEN_STOREYS storeys are an open concrete frame
	# (not in Màn 1's detail pass, the one lod-0 build without colliders: its lod-2 box would show through the frame)
	var site: bool = str(ctx["crown"]) == "site" and levels - SITE_OPEN_STOREYS > podium and bool(o["colliders"])
	# walls, storey by storey
	var k_split: int = levels - STEP_STOREYS if not steps.is_empty() else levels
	if site:
		k_split = levels - SITE_OPEN_STOREYS
		_emit_frame(W, ctx, base, k_split)
	_emit_ring(W, ctx, base, 0, k_split)
	for ri: int in range(1, rings.size()):
		_emit_ring(W, ctx, rings[ri], 0, levels)
	var top_ring: PackedVector2Array = base["ring"]
	for st: Array in steps:
		_emit_ring(W, ctx, st[0], st[1], st[2])
		# the terrace in front of the step, with a low rail
		var y_t: float = (ctx["ys"] as PackedFloat32Array)[int(st[1])]
		for piece: PackedVector2Array in MapBuilder._subtract([top_ring], [st[0]["ring"]]):
			MapBuilder._emit_polygon(rb, piece, y_t, Vector3.UP, 1.0 / MapBuilder.ROOF_TILE_M)
		pb.col = TowerSkins.color(skin, "crown")
		MapBuilder._emit_parapet(pb, top_ring, y_t, 1.1, 0.2, false)
		top_ring = st[0]["ring"]
	if skin == "ginza":
		_emit_ginza(W, ctx, base)
	if skin == "mall":
		_emit_mall(W, pb, ctx, base)
	# roof, parapet, plant room
	var n0: int = rb.n
	for piece: PackedVector2Array in MapBuilder._subtract([top_ring], inners):
		MapBuilder._emit_polygon(rb, piece, height, Vector3.UP, 1.0 / MapBuilder.ROOF_TILE_M)
	if rb.n == n0:
		MapBuilder._emit_polygon(rb, top_ring, height, Vector3.UP, 1.0 / MapBuilder.ROOF_TILE_M)
	var ph: float = 0.0 if site else float(PARAPET_H.get(skin, PARAPET_DEFAULT))
	pb.col = TowerSkins.color(skin, "crown")
	if site:
		# the green safety net round the open top slab
		pb.col = TowerSkins.color(skin, "accent")
		MapBuilder._emit_parapet(pb, top_ring, height, 1.1, 0.1, false)
	if ph > 0.0:
		MapBuilder._emit_parapet(pb, top_ring, height, ph, PARAPET_T, false)
		for r: PackedVector2Array in inners:
			MapBuilder._emit_parapet(pb, r, height, ph, PARAPET_T, true)
	var plant: Array = []
	if levels >= 10 and inners.is_empty() and not site:
		var c: Vector2 = MapBuilder._centroid(top_ring)
		if Geometry2D.is_point_in_polygon(c, top_ring):
			pb.col = PLANT_ROOM
			plant = [Vector3(c.x, height + 1.3, c.y), PLANT_ROOM_SIZE]
			MapBuilder._emit_box(pb, plant[0], plant[1])
			if MapBuilder._roof_lights != null:
				(MapBuilder._roof_lights as Array).append(Vector3(c.x + 2.6, height + 2.6 + MapBuilder.ROOF_LIGHT_SIZE * 0.5, c.y + 1.6))
	# podium canopies and the BE entrance
	_emit_canopies(pb, ctx, base)
	var entrance: Dictionary = {}
	if name in ENTRANCE_CODES and podium > 0:
		entrance = _emit_entrance(pb, ctx, base)
	# the Opus site: the two cranes (their cab and counterweights here, the lattice a MultiMesh) and the hoarding, with the
	# first Opus tower
	var cranes: Array = []
	if skin == "opus" and bid == _first_opus_id() and bool(o["colliders"]):
		cranes = _crane_plan()
		_emit_crane_blocks(pb, cranes)
		_emit_hoarding(pb)
	# the mesh: walls, roof, parapet (header)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, W.arrays())
	mesh.surface_set_name(0, "walls")
	mesh.surface_set_material(0, TowerSkins.material(skin))
	rb.st.commit(mesh)
	mesh.surface_set_name(1, "roof")
	mesh.surface_set_material(1, MapBuilder.materials()["roof"])
	pb.st.commit(mesh)
	mesh.surface_set_name(2, "parapet")
	mesh.surface_set_material(2, TowerSkins.trim_material())
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.name = name
	mi.set_meta("building_id", bid)
	mi.set_meta("skin", skin)
	parent.add_child(mi)
	if bool(o["colliders"]):
		_add_footprint_collider(mi, rings, height + ph, plant)
	if not cranes.is_empty():
		_add_cranes(parent, cranes, bool(o["colliders"]))
	if bool(o["labels"]) and int(o["lod"]) == 0:
		if not entrance.is_empty():
			_add_plaque(mi, name, entrance)
		if not bool(b.get("skyline", false)) and skin != "mall":  # the mall's name is landmarks' canopy letters
			_add_name_label(mi, b, outer, height + ph)
	return mi


# ===========================================================================
# WALLS
# ===========================================================================

## Bottom y of every storey (and the roof at the end): even storeys, or a tall ground storey (TowerSkins "ground_h").
static func _storey_ys(s: Dictionary, levels: int, height: float) -> PackedFloat32Array:
	var ys := PackedFloat32Array()
	var gh: float = float(s.get("ground_h", 0.0))
	if gh > 0.0 and levels > 1 and gh < height * 0.6:
		ys.append(0.0)
		var rest: float = (height - gh) / float(levels - 1)
		for k: int in range(1, levels + 1):
			ys.append(gh + rest * float(k - 1))
	else:
		for k: int in range(levels + 1):
			ys.append(height * float(k) / float(levels))
	return ys


## A ring with its wall segments: [{a, c, len, out (outward), ua, uc (atlas u at a and c), edge}], u per run (header).
## `sharp` flags the vertices where a run starts (null = every vertex), `src` the source edge of every segment.
static func _ring_data(ring: PackedVector2Array, inward: bool, sharp: PackedByteArray = PackedByteArray(), src: PackedInt32Array = PackedInt32Array()) -> Dictionary:
	var n: int = ring.size()
	var sgn: float = 1.0 if MapBuilder._signed_area(ring) > 0.0 else -1.0
	var segs: Array = []
	for i: int in range(n):
		var a: Vector2 = ring[i]
		var c: Vector2 = ring[(i + 1) % n]
		var d: Vector2 = c - a
		var len: float = d.length()
		if len < 0.01:
			continue
		var outward: Vector2 = -Vector2(-d.y, d.x) / len * sgn
		if inward:
			outward = -outward
		segs.append({"a": a, "c": c, "len": len, "out": outward, "i": i, "edge": src[i] if src.size() == n else i,
			"flip": d.dot(Vector2(outward.y, -outward.x)) < 0.0})
	# runs: from a sharp vertex to the next one (every vertex sharp without flags; vertex 0 if none is)
	var m: int = segs.size()
	if m == 0:
		return {"ring": ring, "segs": segs}
	var starts: Array = []
	for j: int in range(m):
		var vi: int = int(segs[j]["i"])
		if sharp.size() != n or sharp[vi] != 0:
			starts.append(j)
	if starts.is_empty():
		starts.append(0)
	for si: int in range(starts.size()):
		var j0: int = starts[si]
		var j1: int = starts[(si + 1) % starts.size()]
		var run: Array = []
		var j: int = j0
		while true:
			run.append(j)
			j = (j + 1) % m
			if j == j1:
				break
		var total: float = 0.0
		for jj: int in run:
			total += float(segs[jj]["len"])
		var acc: float = 0.0
		for jj: int in run:
			var sg: Dictionary = segs[jj]
			sg["run_len"] = total
			var l: float = float(sg["len"])
			if bool(sg["flip"]):
				sg["ua"] = (total - acc) / TowerSkins.TILE_M
				sg["uc"] = (total - acc - l) / TowerSkins.TILE_M
			else:
				sg["ua"] = acc / TowerSkins.TILE_M
				sg["uc"] = (acc + l) / TowerSkins.TILE_M
			acc += l
	return {"ring": ring, "segs": segs}


## The walls of storeys k_from .. k_to - 1 on every segment of a ring (segment by segment: the hot loop of the kit, so everything
## per segment and per storey is looked up once).
static func _emit_ring(W: Walls, ctx: Dictionary, rd: Dictionary, k_from: int, k_to: int) -> void:
	var skin: String = ctx["skin"]
	var s: Dictionary = ctx["s"]
	var levels: int = ctx["levels"]
	var podium: int = ctx["podium"]
	var ys: PackedFloat32Array = ctx["ys"]
	var xs: float = float(ctx["xs"])
	var ys_shift: int = ctx["ys_shift"]
	var arcade: bool = float(s["arcade_m"]) > 0.0
	var east_row: int = int(s["east_row"])
	var short_row: int = int(s["short_row"])
	var short_len: float = minf(20.0, float(ctx["longest"]) * 0.5)
	var lumi: bool = skin == "lumiere"
	var rows := PackedInt32Array()
	var shifts := PackedFloat32Array()
	for k: int in range(levels):
		rows.append(TowerSkins.row_for(skin, k, levels, podium))
		shifts.append(TowerSkins.u_shift(skin, k, podium, levels))
	var rv0 := PackedFloat32Array()
	var rv1 := PackedFloat32Array()
	for r: int in range(TowerSkins.ROWS):
		rv0.append(_row_v0(r))
		rv1.append(_row_v1(r))
	var ev0 := PackedFloat32Array()
	var ev1 := PackedFloat32Array()
	for r: int in range(8):
		ev0.append(_erow_v0(r))
		ev1.append(_erow_v1(r))
	for sg: Dictionary in rd["segs"]:
		var edge: int = int(sg["edge"])
		var es_x: int = 0 if lumi else (edge * 3) % 8
		var es_y: int = (edge * 5) % 6
		var a: Vector2 = sg["a"]
		var c: Vector2 = sg["c"]
		var out: Vector2 = sg["out"]
		var ua0: float = sg["ua"]
		var uc0: float = sg["uc"]
		var east: bool = east_row >= 0 and out.x > 0.7
		var short: bool = short_row >= 0 and float(sg["len"]) < short_len
		var xa: float = (ua0 * 6.0 + xs + float(es_x)) / 8.0
		var xc: float = (uc0 * 6.0 + xs + float(es_x)) / 8.0
		var pieces: Array = _lumi_pieces(sg, bool(ctx.get("lumi_corners", false))) if lumi else []
		var white: bool = bool(sg.get("white", false))
		var strips: Array = _strip_pieces(sg) if ctx.has("corner_strips") else []
		for k: int in range(k_from, k_to):
			var erow: int = 0 if k == levels - 1 else 1 + (k + ys_shift + es_y) % 6
			if k < podium:
				_emit_podium_storey(W, ctx, sg, k, ys[k], ys[k + 1], erow)
				continue
			if k == 0 and arcade:
				_emit_arcade(W, ctx, sg, ys[k], ys[k + 1])
				continue
			var row: int = rows[k]
			if east and k > 0:
				row = east_row
			elif short and row != 0:
				row = short_row
			var sh: float = shifts[k]
			if lumi:
				_lumi_wall(W, sg, pieces, ys[k], ys[k + 1], rv0[row], rv1[row], ev0[erow], ev1[erow])
				continue
			if white:
				W.wall(a, c, ys[k], ys[k + 1], ua0, uc0, WHITE_V0, WHITE_V1, 0.02, 0.1, ev0[0], ev1[0], out)
				continue
			if not strips.is_empty():
				for pc: Array in strips:
					if bool(pc[4]):
						W.wall(pc[0], pc[1], ys[k], ys[k + 1], pc[2], pc[3], WHITE_V0, WHITE_V1, 0.02, 0.1, ev0[0], ev1[0], out)
					else:
						W.wall(pc[0], pc[1], ys[k], ys[k + 1], float(pc[2]) + sh, float(pc[3]) + sh, rv0[row], rv1[row], (float(pc[2]) * 6.0 + xs + float(es_x)) / 8.0, (float(pc[3]) * 6.0 + xs + float(es_x)) / 8.0, ev0[erow], ev1[erow], out)
				continue
			W.wall(a, c, ys[k], ys[k + 1], ua0 + sh, uc0 + sh, rv0[row], rv1[row], xa, xc, ev0[erow], ev1[erow], out)


## Lumière (R1.3): the LED corner line is the left edge of emission column 0, so UV2 x is laid per run in metres from
## its start (u = 0, a main corner): the first LUMI_CORNER_M in column 0, then chunks of 7 bays (21 m) over columns 1-7.
## Without a main corner the run starts in column 1. Returns [a, c, ua, uc, xa, xc] pieces of the segment.
static func _lumi_pieces(sg: Dictionary, corners: bool) -> Array:
	var ma: float = float(sg["ua"]) * TowerSkins.TILE_M
	var mc: float = float(sg["uc"]) * TowerSkins.TILE_M
	var off: float = 0.0 if corners else LUMI_CORNER_M
	var lo: float = minf(ma, mc) + off
	var hi: float = maxf(ma, mc) + off
	var cuts: Array = [lo]
	var b: float = LUMI_CORNER_M
	while b < hi - 0.01:
		if b > lo + 0.01:
			cuts.append(b)
		b += LUMI_CHUNK_M
	cuts.append(hi)
	var res: Array = []
	var a: Vector2 = sg["a"]
	var c: Vector2 = sg["c"]
	for i: int in range(cuts.size() - 1):
		var m0: float = cuts[i]
		var m1: float = cuts[i + 1]
		var mid: float = (m0 + m1) * 0.5
		var x0: float
		var x1: float
		if mid < LUMI_CORNER_M:
			x0 = m0 / LUMI_CORNER_M / 8.0
			x1 = m1 / LUMI_CORNER_M / 8.0
		else:
			var base: float = LUMI_CORNER_M + floorf((mid - LUMI_CORNER_M) / LUMI_CHUNK_M) * LUMI_CHUNK_M
			x0 = (1.0 + (m0 - base) / 3.0) / 8.0
			x1 = (1.0 + (m1 - base) / 3.0) / 8.0
		# back from run metres to the segment (ua may run down the segment on a flipped ring)
		var t0: float = (m0 - off - ma) / (mc - ma)
		var t1: float = (m1 - off - ma) / (mc - ma)
		res.append([a.lerp(c, t0), a.lerp(c, t1), (m0 - off) / TowerSkins.TILE_M, (m1 - off) / TowerSkins.TILE_M, x0, x1])
	return res


## BE6's corner strips: the segment cut BEVERLY_STRIP_M from both ends of its run; [a, c, ua, uc, white] pieces.
static func _strip_pieces(sg: Dictionary) -> Array:
	var ma: float = float(sg["ua"]) * TowerSkins.TILE_M
	var mc: float = float(sg["uc"]) * TowerSkins.TILE_M
	var total: float = float(sg.get("run_len", 0.0))
	var lo: float = minf(ma, mc)
	var hi: float = maxf(ma, mc)
	var cuts: Array = [lo]
	for b: float in [BEVERLY_STRIP_M, total - BEVERLY_STRIP_M]:
		if b > lo + 0.01 and b < hi - 0.01:
			cuts.append(b)
	cuts.append(hi)
	cuts.sort()
	var res: Array = []
	var a: Vector2 = sg["a"]
	var c: Vector2 = sg["c"]
	for i: int in range(cuts.size() - 1):
		var m0: float = cuts[i]
		var m1: float = cuts[i + 1]
		var mid: float = (m0 + m1) * 0.5
		res.append([a.lerp(c, (m0 - ma) / (mc - ma)), a.lerp(c, (m1 - ma) / (mc - ma)), m0 / TowerSkins.TILE_M, m1 / TowerSkins.TILE_M,
			mid < BEVERLY_STRIP_M or mid > total - BEVERLY_STRIP_M])
	return res


static func _lumi_wall(W: Walls, sg: Dictionary, pieces: Array, y0: float, y1: float, v0: float, v1: float, e0: float, e1: float) -> void:
	for pc: Array in pieces:
		W.wall(pc[0], pc[1], y0, y1, pc[2], pc[3], v0, v1, pc[4], pc[5], e0, e1, sg["out"])


static func _row_v0(row: int) -> float:
	return float(row) / float(TowerSkins.ROWS) + 0.5 / TowerSkins.ATLAS_PX.y


static func _row_v1(row: int) -> float:
	return float(row + 1) / float(TowerSkins.ROWS) - 0.5 / TowerSkins.ATLAS_PX.y


static func _erow_v0(row: int) -> float:
	return float(row) / 8.0 + 0.5 / 256.0


static func _erow_v1(row: int) -> float:
	return float(row + 1) / 8.0 - 0.5 / 256.0


## A podium storey on one segment (header rows 7-8): a front segment bay by bay (the PodiumPlan cell of every bay,
## cached on the segment for both storeys); any other podium wall as one quad of row 8 with u = metres / 24 (the eight
## shopfronts in a row, shifted per edge) and the body emission cells.
static func _emit_podium_storey(W: Walls, ctx: Dictionary, sg: Dictionary, k: int, y0: float, y1: float, erow: int) -> void:
	var podium: int = ctx["podium"]
	var out: Vector2 = sg["out"]
	var edge: int = sg["edge"]
	if not _is_front(sg) or _data_edge(ctx, sg).is_empty():
		var ks: float = TowerSkins.TILE_M / (TowerSkins.BAY_M * float(TowerSkins.PODIUM_CELLS))
		var off: float = float(PodiumPlan.mix(int(ctx["bid"]), edge + 101, 0) % TowerSkins.PODIUM_CELLS) / 8.0
		var ua: float = float(sg["ua"])
		var uc: float = float(sg["uc"])
		var xo: float = float((edge * 3 + int(ctx["xs"])) % 8)
		W.wall(sg["a"], sg["c"], y0, y1, ua * ks + off, uc * ks + off, _row_v0(8), _row_v1(8),
			(ua * 6.0 + xo) / 8.0, (uc * 6.0 + xo) / 8.0, _erow_v0(erow), _erow_v1(erow), out)
		return
	var de: Dictionary = _data_edge(ctx, sg)
	var iu: float = 0.5 / TowerSkins.ATLAS_PX.x
	var vt: float
	var vb: float
	if podium == 1:
		vt = _row_v0(7)
		vb = _row_v1(8)
	else:
		vt = _row_v0(8 if k == 0 else 7)
		vb = _row_v1(8 if k == 0 else 7)
	# both podium storeys stretched over emission row 7, the top storey on the upper part
	var e0: float = 7.0 / 8.0 + float(podium - 1 - k) / float(podium) / 8.0 + 0.5 / 256.0
	var e1: float = 7.0 / 8.0 + float(podium - k) / float(podium) / 8.0 - 0.5 / 256.0
	# PodiumPlan counting: bays of the data edge (from its first point), this segment covers [t_lo, t_hi] of it
	var da: Vector2 = de["a"]
	var dd: Vector2 = de["d"]
	var w: float = de["width"]
	var cells: PackedInt32Array = de["cells"]
	var t_lo: float = de["t_lo"]
	var t_hi: float = de["t_hi"]
	# u grows to the viewer's right: along the data edge when it runs to the viewer's right
	var right: bool = dd.dot(Vector2(out.y, -out.x)) >= 0.0
	for j: int in range(maxi(0, floori(t_lo / w)), mini(cells.size(), ceili(t_hi / w))):
		var b0: float = maxf(t_lo, float(j) * w)
		var b1: float = minf(t_hi, float(j + 1) * w)
		if b1 - b0 < 0.01:
			continue
		var f0: float = (b0 - float(j) * w) / w
		var f1: float = (b1 - float(j) * w) / w
		if not right:
			f0 = 1.0 - f0
			f1 = 1.0 - f1
		var cell: float = float(cells[j])
		var cw: float = 1.0 / 8.0 - 2.0 * iu
		W.wall(da + dd * b0, da + dd * b1, y0, y1, cell / 8.0 + iu + f0 * cw, cell / 8.0 + iu + f1 * cw, vt, vb,
			(cell + f0) / 8.0, (cell + f1) / 8.0, e0, e1, out)


## The data edge under a front segment (PodiumPlan counting, review rs-data S6: the edges and bays of the building's
## `outer` ring as stored in mapdata.json, looked up by id, so a rounded, inset or dilated outline shows the same shop in
## the same bay as stream street's café sets): {a, d (unit), width, cells, t_lo, t_hi (the segment's span along it)}.
## Empty when the segment lies on no data edge with bays (an arc, a chamfer): the segment is then a back wall. Cached.
static func _data_edge(ctx: Dictionary, sg: Dictionary) -> Dictionary:
	if sg.has("data_edge"):
		return sg["data_edge"]
	var res: Dictionary = {}
	var a: Vector2 = sg["a"]
	var c: Vector2 = sg["c"]
	var sd: Vector2 = (c - a) / float(sg["len"])
	var mid: Vector2 = a.lerp(c, 0.5)
	for e: Dictionary in _data_bays(ctx):
		var n: int = e["count"]
		if n <= 0:
			continue
		var ea: Vector2 = e["a"]
		var eb: Vector2 = e["b"]
		var len: float = ea.distance_to(eb)
		var d: Vector2 = (eb - ea) / len
		if absf(d.cross(sd)) > 0.05 or absf(d.cross(mid - ea)) > 0.3:
			continue
		var ta: float = clampf(d.dot(a - ea), 0.0, len)
		var tc: float = clampf(d.dot(c - ea), 0.0, len)
		if absf(tc - ta) < 0.5:
			continue
		var cells := PackedInt32Array()
		for j: int in range(n):
			cells.append(PodiumPlan.cell_for(int(ctx["bid"]), int(e["edge"]), j))
		res = {"a": ea, "d": d, "width": float(e["width"]), "cells": cells, "t_lo": minf(ta, tc), "t_hi": maxf(ta, tc)}
		break
	sg["data_edge"] = res
	return res


## PodiumPlan.bays of the building as stored in the map data (by id; the given dictionary when it is not there).
static func _data_bays(ctx: Dictionary) -> Array:
	if ctx.has("data_bays"):
		return ctx["data_bays"]
	var md: MapData = MapData.load_default()
	var src: Dictionary = ctx["b"]
	if md != null:
		if _by_id_md != md:
			_by_id_md = md
			_by_id = {}
			for x: Dictionary in md.buildings():
				_by_id[int(x.get("id", 0))] = x
		src = _by_id.get(int(ctx["bid"]), src)
	ctx["data_bays"] = PodiumPlan.bays(src)
	return ctx["data_bays"]


## Ginza's tall ground storey: rows 7-8 as one arcade strip, u = metres / arcade_m (header).
static func _emit_arcade(W: Walls, ctx: Dictionary, sg: Dictionary, y0: float, y1: float) -> void:
	var s: Dictionary = ctx["s"]
	var k_m: float = TowerSkins.TILE_M / float(s["arcade_m"])
	var ua: float = float(sg["ua"]) * k_m
	var uc: float = float(sg["uc"]) * k_m
	var xa: float = float(sg["ua"]) * 6.0 / 8.0
	var xc: float = float(sg["uc"]) * 6.0 / 8.0
	W.wall(sg["a"], sg["c"], y0, y1, ua, uc, _row_v0(7), _row_v1(8), xa, xc, _erow_v0(7), _erow_v1(7), sg["out"])


## Front edge: a carriageway within about FRONT_REACH_M in front of the middle (and the quarters of long edges). Without a
## road index every edge of FRONT_MIN_M or more is a front. Cached on the segment.
static func _is_front(sg: Dictionary) -> bool:
	if sg.has("front"):
		return bool(sg["front"])
	var len: float = sg["len"]
	var res: bool = false
	if len >= FRONT_MIN_M:
		if MapBuilder._carriageways.is_empty():
			res = true
		else:
			var a: Vector2 = sg["a"]
			var c: Vector2 = sg["c"]
			var out: Vector2 = sg["out"]
			# one probe 16 m out with a 14 m margin: a carriageway edge 2..30 m in front (the road index query is the
			# expensive part of the kit, so the quarters of long edges are asked only when the middle finds none)
			for t: float in ([0.5] if len < 24.0 else [0.5, 0.25, 0.75]):
				if MapBuilder._near_carriageway(a.lerp(c, t) + out * 16.0, FRONT_REACH_M - 16.0):
					res = true
					break
	sg["front"] = res
	return res


## Distance class of the nearest carriageway in front of a segment's middle (smaller = nearer), INF if none.
static func _front_distance(sg: Dictionary) -> float:
	var mid: Vector2 = (sg["a"] as Vector2).lerp(sg["c"], 0.5)
	var out: Vector2 = sg["out"]
	for d: float in [3.0, 6.0, 9.0, 12.0, 15.0, 18.0, 21.0, 24.0]:
		if MapBuilder._near_carriageway(mid + out * d, 1.5):
			return d
	return INF


# ===========================================================================
# SHAPES (Beverly corners, Origami steps, Ginza cornice and dormers)
# ===========================================================================

## VinMall (R3, spec 13.4, SV4): pleat pyramids (PLEAT_M base, PLEAT_OUT deep) over the two corner sections facing
## south and west: from the outline vertex where a south face meets a west face (the largest z - x), PLEAT_SECTION_M
## along each of the two faces (above the ground storey), stopping PLEAT_CLEAR_M short of the landmarks entrance canopy
## (MapData landmark "mall_plaza" [x, z, yaw, width, depth]). On the swatch row with UV2 into an emission row 0 cell
## (base corners to the cell corners, apex to its middle: the cyan night lines); the raised parapet over the middle
## third of the longest face (trim surface).
static func _emit_mall(W: Walls, pb: MapBuilder.Batch, ctx: Dictionary, rd: Dictionary) -> void:
	var s: Dictionary = ctx["s"]
	var row: int = int(s["swatch"])
	var v0: float = _row_v0(row)
	var v1: float = _row_v1(row)
	var vm: float = (v0 + v1) * 0.5
	var ys: PackedFloat32Array = ctx["ys"]
	var h: float = ctx["height"]
	var y_lo: float = ys[1] if ys.size() > 2 else 0.0
	var rows_n: int = floori((h - y_lo) / PLEAT_M)
	var segs: Array = rd["segs"]
	var longest: Dictionary = {}
	for sg: Dictionary in segs:
		if longest.is_empty() or float(sg["len"]) > float(longest["len"]):
			longest = sg
	# the south-west corner: a south face meeting a west face, the largest z - x
	var corner: Vector2 = Vector2.ZERO
	var pair: Array = []
	var best: float = -INF
	for j: int in range(segs.size()):
		var s0: Dictionary = segs[j]
		var s1: Dictionary = segs[(j + 1) % segs.size()]
		if (s0["c"] as Vector2).distance_to(s1["a"]) > 0.01:
			continue
		var so: Array = [_faces_south(s0), _faces_south(s1)]
		var we: Array = [_faces_west(s0), _faces_west(s1)]
		if not ((so[0] and we[1]) or (we[0] and so[1])):
			continue
		var v: Vector2 = s0["c"]
		if v.y - v.x > best:
			best = v.y - v.x
			corner = v
			pair = [s0, s1]
	var canopy: Array = _mall_canopy()
	for sg: Dictionary in pair:
		var out: Vector2 = sg["out"]
		var a: Vector2 = sg["a"]
		var c: Vector2 = sg["c"]
		var from_a: bool = a.distance_to(corner) < 0.01
		var start: Vector2 = a if from_a else c
		var step: Vector2 = ((c - a) if from_a else (a - c)) / float(sg["len"])
		var cols: int = mini(floori(PLEAT_SECTION_M / PLEAT_M), floori(float(sg["len"]) / PLEAT_M))
		for i: int in range(cols):
			var e0: Vector2 = start + step * (float(i) * PLEAT_M)
			var e1: Vector2 = start + step * (float(i + 1) * PLEAT_M)
			if _near_canopy(canopy, [e0, e1, e0 + out * PLEAT_OUT, e1 + out * PLEAT_OUT]):
				cols = i
				break
		var o3 := Vector3(out.x, 0.0, out.y)
		for i: int in range(cols):
			for j: int in range(rows_n):
				var p0: Vector2 = start + step * (float(i) * PLEAT_M)
				var p1: Vector2 = start + step * (float(i + 1) * PLEAT_M)
				var y0: float = y_lo + float(j) * PLEAT_M
				var y1: float = y0 + PLEAT_M
				var q0 := Vector3(p0.x, y0, p0.y)
				var q1 := Vector3(p1.x, y0, p1.y)
				var q2 := Vector3(p1.x, y1, p1.y)
				var q3 := Vector3(p0.x, y1, p0.y)
				var mid: Vector2 = p0.lerp(p1, 0.5) + out * PLEAT_OUT
				var apex := Vector3(mid.x, (y0 + y1) * 0.5, mid.y)
				var cx: float = float((i + j) % 8) / 8.0
				var c0 := Vector2(cx, 0.0)
				var c1 := Vector2(cx + 0.125, 0.0)
				var c2 := Vector2(cx + 0.125, 0.125)
				var c3 := Vector2(cx, 0.125)
				var cm := Vector2(cx + 0.0625, 0.0625)
				var u0: float = float(i) / 6.0
				var u1: float = float(i + 1) / 6.0
				var um: float = (u0 + u1) * 0.5
				var side := Vector3(step.x, 0.0, step.y)
				# bottom, right, top, left faces of the pyramid (wound to face out and toward their side)
				W.tri(q0, q1, apex, Vector2(u0, v1), Vector2(u1, v1), Vector2(um, vm), c3, c2, cm, o3 + Vector3.DOWN)
				W.tri(q1, q2, apex, Vector2(u1, v1), Vector2(u1, v0), Vector2(um, vm), c2, c1, cm, o3 + side)
				W.tri(q2, q3, apex, Vector2(u1, v0), Vector2(u0, v0), Vector2(um, vm), c1, c0, cm, o3 + Vector3.UP)
				W.tri(q3, q0, apex, Vector2(u0, v0), Vector2(u0, v1), Vector2(um, vm), c0, c3, cm, o3 - side)
	if not longest.is_empty():
		var a: Vector2 = longest["a"]
		var c: Vector2 = longest["c"]
		pb.col = TowerSkins.color(ctx["skin"], "crown")
		_slab(pb, a.lerp(c, 1.0 / 3.0), a.lerp(c, 2.0 / 3.0), longest["out"], -PARAPET_T, PARAPET_T, h, h + MALL_RAISED_H)


static func _faces_south(sg: Dictionary) -> bool:
	return (sg["out"] as Vector2).y > 0.7 and float(sg["len"]) >= PLEAT_M * 2.0


static func _faces_west(sg: Dictionary) -> bool:
	return (sg["out"] as Vector2).x < -0.7 and float(sg["len"]) >= PLEAT_M * 2.0


## The landmarks entrance canopy [centre, x axis, z axis, half width, half depth] from "mall_plaza", [] without it.
static func _mall_canopy() -> Array:
	var md: MapData = MapData.load_default()
	var lm: Variant = md.landmark("mall_plaza") if md != null else null
	if not (lm is Array) or (lm as Array).size() < 5:
		return []
	var yaw: float = deg_to_rad(float(lm[2]))
	return [Vector2(float(lm[0]), float(lm[1])), Vector2(cos(yaw), -sin(yaw)), Vector2(sin(yaw), cos(yaw)), float(lm[3]) * 0.5, float(lm[4]) * 0.5]


## Any of the points within PLEAT_CLEAR_M of the canopy rectangle.
static func _near_canopy(canopy: Array, pts: Array) -> bool:
	if canopy.is_empty():
		return false
	for p: Vector2 in pts:
		var r: Vector2 = p - (canopy[0] as Vector2)
		if absf(r.dot(canopy[1])) <= float(canopy[3]) + PLEAT_CLEAR_M and absf(r.dot(canopy[2])) <= float(canopy[4]) + PLEAT_CLEAR_M:
			return true
	return false


## Opus One: the open frame of storeys k_from .. levels - 1: a slab under every storey (its edge faces, top and soffit)
## and columns every COLUMN_EVERY_M round the outline, all on the swatch row (walls surface). The roof slab is the roof.
static func _emit_frame(W: Walls, ctx: Dictionary, rd: Dictionary, k_from: int) -> void:
	var s: Dictionary = ctx["s"]
	var row: int = int(s["swatch"])
	var v0: float = _row_v0(row)
	var v1: float = _row_v1(row)
	var vm: float = (v0 + v1) * 0.5
	var ys: PackedFloat32Array = ctx["ys"]
	var levels: int = ctx["levels"]
	var ring: PackedVector2Array = rd["ring"]
	var idx: PackedInt32Array = MapBuilder._triangulate(ring)
	var z := Vector2.ZERO
	for k: int in range(k_from, levels):
		var y1: float = ys[k]
		var y0: float = y1 - SLAB_T
		for sg: Dictionary in rd["segs"]:
			W.wall(sg["a"], sg["c"], y0, y1, sg["ua"], sg["uc"], v0, v1, 0.0, 0.0, z.y, z.y, sg["out"])
		for t: int in range(0, idx.size(), 3):
			var pa: Vector2 = ring[idx[t]]
			var pb: Vector2 = ring[idx[t + 1]]
			var pc: Vector2 = ring[idx[t + 2]]
			var ta := Vector2(pa.x / TowerSkins.TILE_M, vm)
			var tb := Vector2(pb.x / TowerSkins.TILE_M, vm)
			var tc := Vector2(pc.x / TowerSkins.TILE_M, vm)
			if k > k_from:
				W.tri(Vector3(pa.x, y1, pa.y), Vector3(pb.x, y1, pb.y), Vector3(pc.x, y1, pc.y), ta, tb, tc, z, z, z, Vector3.UP)
			W.tri(Vector3(pa.x, y0, pa.y), Vector3(pb.x, y0, pb.y), Vector3(pc.x, y0, pc.y), ta, tb, tc, z, z, z, Vector3.DOWN)
		# columns up to the next slab (the roof slab over the top storey)
		var top: float = ys[k + 1] - (SLAB_T if k + 1 < levels else 0.0)
		for sg: Dictionary in rd["segs"]:
			var a: Vector2 = sg["a"]
			var c: Vector2 = sg["c"]
			var len: float = sg["len"]
			var n: int = maxi(1, roundi(len / COLUMN_EVERY_M))
			var inward: Vector2 = -(sg["out"] as Vector2)
			for j: int in range(n):
				var p: Vector2 = a.lerp(c, float(j) / float(n)) + inward * (COLUMN_W * 0.5 + 0.05)
				_column(W, p, COLUMN_W * 0.5, y1, top, Vector2(float(j) * 0.1, v0), Vector2(float(j) * 0.1 + 0.03, v1))


## A square column (four wall quads, no top or bottom) at `p`, half width `hw`, from y0 to y1, on atlas rect t0 .. t1.
static func _column(W: Walls, p: Vector2, hw: float, y0: float, y1: float, t0: Vector2, t1: Vector2) -> void:
	var c0 := Vector2(p.x - hw, p.y - hw)
	var c1 := Vector2(p.x + hw, p.y - hw)
	var c2 := Vector2(p.x + hw, p.y + hw)
	var c3 := Vector2(p.x - hw, p.y + hw)
	W.wall(c0, c1, y0, y1, t0.x, t1.x, t0.y, t1.y, 0.0, 0.0, 0.0, 0.0, Vector2(0.0, -1.0))
	W.wall(c1, c2, y0, y1, t0.x, t1.x, t0.y, t1.y, 0.0, 0.0, 0.0, 0.0, Vector2(1.0, 0.0))
	W.wall(c2, c3, y0, y1, t0.x, t1.x, t0.y, t1.y, 0.0, 0.0, 0.0, 0.0, Vector2(0.0, 1.0))
	W.wall(c3, c0, y0, y1, t0.x, t1.x, t0.y, t1.y, 0.0, 0.0, 0.0, 0.0, Vector2(-1.0, 0.0))


## The Opus towers of the map data, by id (cached id of the first: it carries the cranes and the hoarding).
static func _opus_buildings() -> Array:
	var md: MapData = MapData.load_default()
	var out: Array = []
	if md == null:
		return out
	for b: Dictionary in md.buildings():
		if str(b.get("skin", "")) == "opus" and not MapBuilder.is_msft(b):
			out.append(b)
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(x["id"]) < int(y["id"]))
	return out


static func _first_opus_id() -> int:
	if _opus_first < 0:
		var ob: Array = _opus_buildings()
		_opus_first = int(ob[0]["id"]) if not ob.is_empty() else 0
	return _opus_first


## Two cranes, beside the first two Opus towers on the side of the site's middle: [{mast (Vector2), dir (Vector2: the
## jib, over its tower), h (mast top)}]. A mast closer than CINE_CLEAR_M to a baked cinematic stage is dropped.
static func _crane_plan() -> Array:
	var ob: Array = _opus_buildings()
	var md: MapData = MapData.load_default()
	var top: float = 0.0
	var mid := Vector2.ZERO
	for b: Dictionary in ob:
		top = maxf(top, MapBuilder._building_height(b))
		mid += MapBuilder._centroid(MapBuilder._open(MapData.poly(b["outer"])))
	if ob.is_empty():
		return []
	mid /= float(ob.size())
	var site: Variant = md.landmark("opus_site") if md != null else null
	if site is Array:
		mid = MapBuilder._centroid(MapBuilder._open(MapData.poly(site)))
	var cine: PackedVector2Array = NightRoads.cine_clear_points()
	var out: Array = []
	for i: int in range(mini(2, ob.size())):
		var ring: PackedVector2Array = MapBuilder._open(MapData.poly(ob[i]["outer"]))
		var cb: Vector2 = MapBuilder._centroid(ring)
		var d: Vector2 = (mid - cb).normalized() if mid.distance_to(cb) > 1.0 else Vector2.RIGHT
		var t: float = 0.0
		while t < 80.0 and Geometry2D.is_point_in_polygon(cb + d * t, ring):
			t += 1.0
		var mast: Vector2 = cb + d * (t + 4.0 + CRANE_W * 0.5)
		var clear: bool = true
		for q: Vector2 in cine:
			if q.distance_to(mast) < CINE_CLEAR_M:
				clear = false
		if clear:
			out.append({"mast": mast, "dir": -d, "h": top + CRANE_ABOVE_M})
	return out


## The cab, the counterweights and the hook block of the cranes (the first Opus tower's trim surface: no extra draw call).
static func _emit_crane_blocks(pb: MapBuilder.Batch, cranes: Array) -> void:
	for cr: Dictionary in cranes:
		var m: Vector2 = cr["mast"]
		var d: Vector2 = cr["dir"]
		var h: float = cr["h"]
		var side := Vector2(-d.y, d.x)
		pb.col = COUNTERWEIGHT
		var cw: Vector2 = m - d * (CRANE_COUNTER_M - 2.0)
		_slab(pb, cw - side * 1.2, cw + side * 1.2, d, -1.5, 3.0, h - 2.6, h)
		pb.col = CRANE_COLOR
		_slab(pb, m - side * 1.0, m + side * 1.0, d, CRANE_W * 0.5, 2.2, h - 4.5, h - 1.5)
		var hook: Vector2 = m + d * (CRANE_JIB_M * 0.6)
		pb.col = COUNTERWEIGHT
		_slab(pb, hook - side * 0.4, hook + side * 0.4, d, -0.4, 0.8, h - 14.0, h - 13.0)


## The blue hoarding along every edge of the landmark "opus_site" that has a carriageway within 12 m in front of it.
static func _emit_hoarding(pb: MapBuilder.Batch) -> void:
	var md: MapData = MapData.load_default()
	var site: Variant = md.landmark("opus_site") if md != null else null
	if not (site is Array):
		return
	var ring: PackedVector2Array = MapBuilder._open(MapData.poly(site))
	var rd: Dictionary = _ring_data(ring, false)
	var cine: PackedVector2Array = NightRoads.cine_clear_points()
	pb.col = HOARDING
	for sg: Dictionary in rd["segs"]:
		var a: Vector2 = sg["a"]
		var c: Vector2 = sg["c"]
		var out: Vector2 = sg["out"]
		var mid: Vector2 = a.lerp(c, 0.5)
		if float(sg["len"]) < 4.0 or not MapBuilder._near_carriageway(mid + out * 6.0, 6.0):
			continue
		var clear: bool = true
		for q: Vector2 in cine:
			if Geometry2D.get_closest_point_to_segment(q, a, c).distance_to(q) < CINE_CLEAR_M:
				clear = false
		if clear:
			_slab(pb, a, c, out, -0.12, 0.12, 0.0, HOARDING_H)


## The crane lattice (one MultiMeshInstance3D "Cranes" of mast and jib sections under `parent`), the red lights at the
## jib tips and mast tops (MapBuilder roof-light set when it is being collected) and a BoxShape3D per mast.
static func _add_cranes(parent: Node3D, cranes: Array, colliders: bool) -> void:
	var xf: Array = []
	for cr: Dictionary in cranes:
		var m: Vector2 = cr["mast"]
		var d: Vector2 = cr["dir"]
		var h: float = cr["h"]
		var n: int = ceili(h / CRANE_SECTION_M)
		var y0: float = h - float(n) * CRANE_SECTION_M
		for k: int in range(n + 1):
			xf.append(Transform3D(Basis.IDENTITY, Vector3(m.x, y0 + float(k) * CRANE_SECTION_M, m.y)))
		# jib and counter-jib: sections lying along d (local y along the arm, local z up)
		var d3 := Vector3(d.x, 0.0, d.y)
		var basis := Basis(d3.cross(Vector3.UP), d3, Vector3.UP)
		var arm := basis
		for k: int in range(ceili(CRANE_JIB_M / CRANE_SECTION_M)):
			var o: Vector2 = m + d * (CRANE_W * 0.5 + float(k) * CRANE_SECTION_M)
			xf.append(Transform3D(arm, Vector3(o.x, h - CRANE_W * 0.5, o.y)))
		for k: int in range(1, ceili(CRANE_COUNTER_M / CRANE_SECTION_M) + 1):
			var o: Vector2 = m - d * (CRANE_W * 0.5 + float(k) * CRANE_SECTION_M)
			xf.append(Transform3D(arm, Vector3(o.x, h - CRANE_W * 0.5, o.y)))
		if MapBuilder._roof_lights != null:
			var tip: Vector2 = m + d * (CRANE_W * 0.5 + CRANE_JIB_M)
			(MapBuilder._roof_lights as Array).append(Vector3(tip.x, h + 0.6, tip.y))
			(MapBuilder._roof_lights as Array).append(Vector3(m.x, h + CRANE_SECTION_M + 0.6, m.y))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _crane_section()
	mm.instance_count = xf.size()
	for i: int in range(xf.size()):
		mm.set_instance_transform(i, xf[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Cranes"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # thin lattice: no shadow pass in every cascade
	parent.add_child(mmi)
	if not colliders:
		return
	var sb := StaticBody3D.new()
	sb.name = "CraneMasts"
	for cr: Dictionary in cranes:
		var m: Vector2 = cr["mast"]
		var h: float = cr["h"]
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(CRANE_W, h, CRANE_W)
		cs.shape = box
		cs.position = Vector3(m.x, h * 0.5, m.y)
		sb.add_child(cs)
	parent.add_child(sb)


## One lattice section CRANE_W x CRANE_SECTION_M (local y up the section): four chords, the rungs at its foot and a
## diagonal on every face, as thin beams (cached).
static func _crane_section() -> ArrayMesh:
	if _section_mesh != null:
		return _section_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w: float = CRANE_W * 0.5
	var hgt: float = CRANE_SECTION_M
	var cs: Array = [Vector3(-w, 0, -w), Vector3(w, 0, -w), Vector3(w, 0, w), Vector3(-w, 0, w)]
	for i: int in range(4):
		var a: Vector3 = cs[i]
		var b: Vector3 = cs[(i + 1) % 4]
		_beam(st, a, a + Vector3(0, hgt, 0), 0.16)
		_beam(st, a, b, 0.1)
		_beam(st, a, b + Vector3(0, hgt, 0), 0.08)
	_crane_mat_get()
	st.set_material(_crane_mat)
	_section_mesh = st.commit()
	return _section_mesh


static func _crane_mat_get() -> StandardMaterial3D:
	if _crane_mat == null:
		_crane_mat = StandardMaterial3D.new()
		_crane_mat.albedo_color = CRANE_COLOR
		_crane_mat.roughness = 0.7
		_crane_mat.metallic = 0.2
	return _crane_mat


## A square beam of width `w` from a to b (six faces, flat normals).
static func _beam(st: SurfaceTool, a: Vector3, b: Vector3, w: float) -> void:
	var ax: Vector3 = (b - a).normalized()
	var ref: Vector3 = Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT
	var u: Vector3 = ax.cross(ref).normalized() * (w * 0.5)
	var v: Vector3 = ax.cross(u).normalized() * (w * 0.5)
	var c: Array = [-u - v, u - v, u + v, -u + v]
	for i: int in range(4):
		var p0: Vector3 = a + c[i]
		var p1: Vector3 = a + c[(i + 1) % 4]
		var p2: Vector3 = b + c[(i + 1) % 4]
		var p3: Vector3 = b + c[i]
		var nrm: Vector3 = (c[i] + c[(i + 1) % 4]).normalized()
		_beam_quad(st, p0, p1, p2, p3, nrm)
	_beam_quad(st, a + c[0], a + c[1], a + c[2], a + c[3], -ax)
	_beam_quad(st, b + c[0], b + c[1], b + c[2], b + c[3], ax)


static func _beam_quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, want: Vector3) -> void:
	for tri: Array in [[p0, p1, p2], [p0, p2, p3]]:
		var q0: Vector3 = tri[0]
		var q1: Vector3 = tri[1]
		var q2: Vector3 = tri[2]
		var order: Array = [q0, q2, q1] if (q1 - q0).cross(q2 - q0).dot(want) > 0.0 else [q0, q1, q2]
		for q: Vector3 in order:
			st.set_normal(want)
			st.add_vertex(q)


## 1 at the main corners of a ring: convex, both edges CORNER_MIN_EDGE_M or more, within CORNER_TOL_DEG of square (the
## corners _round_corners rounds), else 0.
static func _corner_flags(ring: PackedVector2Array) -> PackedByteArray:
	var n: int = ring.size()
	var sgn: float = 1.0 if MapBuilder._signed_area(ring) > 0.0 else -1.0
	var cos_tol: float = sin(deg_to_rad(CORNER_TOL_DEG))
	var res := PackedByteArray()
	for i: int in range(n):
		res.append(1 if _is_main_corner(ring, i, sgn, cos_tol) else 0)
	return res


static func _is_main_corner(ring: PackedVector2Array, i: int, sgn: float, cos_tol: float) -> bool:
	var n: int = ring.size()
	var e1: Vector2 = ring[i] - ring[(i - 1 + n) % n]
	var e2: Vector2 = ring[(i + 1) % n] - ring[i]
	var l1: float = e1.length()
	var l2: float = e2.length()
	if l1 < CORNER_MIN_EDGE_M or l2 < CORNER_MIN_EDGE_M:
		return false
	var d1: Vector2 = e1 / l1
	var d2: Vector2 = e2 / l2
	return absf(d1.dot(d2)) < cos_tol and d1.cross(d2) * sgn > 0.0


## [ring, sharp flags, arc flags]: every convex corner of about 90 degrees between two long edges replaced by a CORNER_R
## arc (CORNER_SEGS segments, a quadratic curve through the corner's tangent points). A run starts at the first arc
## point (sharp), so u = 0 there and runs on round the arc (header); the other arc points are not sharp. Arc flag 1 = the
## segment from that vertex is an arc segment (the white corner frame). Other vertices stay sharp.
static func _round_corners(ring: PackedVector2Array) -> Array:
	var n: int = ring.size()
	var sgn: float = 1.0 if MapBuilder._signed_area(ring) > 0.0 else -1.0
	var out := PackedVector2Array()
	var sharp := PackedByteArray()
	var arc := PackedByteArray()
	var cos_tol: float = sin(deg_to_rad(CORNER_TOL_DEG))
	for i: int in range(n):
		var p: Vector2 = ring[(i - 1 + n) % n]
		var v: Vector2 = ring[i]
		var q: Vector2 = ring[(i + 1) % n]
		var e1: Vector2 = v - p
		var e2: Vector2 = q - v
		var l1: float = e1.length()
		var l2: float = e2.length()
		if not _is_main_corner(ring, i, sgn, cos_tol):
			out.append(v)
			sharp.append(1)
			arc.append(0)
			continue
		var t1: Vector2 = v - e1 / l1 * CORNER_R
		var t2: Vector2 = v + e2 / l2 * CORNER_R
		for j: int in range(CORNER_SEGS + 1):
			var t: float = float(j) / float(CORNER_SEGS)
			out.append(t1.lerp(v, t).lerp(v.lerp(t2, t), t))
			sharp.append(1 if j == 0 else 0)
			arc.append(1 if j < CORNER_SEGS else 0)
	return [out, sharp, arc]


## The Origami steps: [[ring data, k_from, k_to] x 3], two long edges moved in STEP_M, 2 STEP_M, 3 STEP_M (each
## vertex the meeting point of its two neighbour lines). The two longest edges first; when that turns an edge round
## (a short jog next to a moved edge would face inward) the next pairs of the four longest are tried. Empty when no
## pair gives sane outlines.
static func _step_rings(ring: PackedVector2Array, levels: int) -> Array:
	var n: int = ring.size()
	var order: Array = range(n)
	order.sort_custom(func(x: int, y: int) -> bool: return ring[(x + 1) % n].distance_to(ring[x]) > ring[(y + 1) % n].distance_to(ring[y]))
	for pair: Array in [[0, 1], [0, 2], [1, 2], [0, 3], [1, 3], [2, 3]]:
		if int(pair[1]) >= n:
			continue
		var res: Array = _step_rings_moving(ring, levels, {order[pair[0]]: true, order[pair[1]]: true})
		if not res.is_empty():
			return res
	return _step_rings_notched(ring, levels, [order[0], order[1]])


## Fallback for outlines full of short jogs (S9.01, S9.03): each step cuts a strip STEP_M x s deep off the footprint
## behind the two longest edges (their own length only), so every remaining wall is part of an old one or a strip side
## and faces outward. Empty when a cut splits the footprint or leaves under 30 % of it.
static func _step_rings_notched(ring: PackedVector2Array, levels: int, edges: Array) -> Array:
	var n: int = ring.size()
	var sgn: float = 1.0 if MapBuilder._signed_area(ring) > 0.0 else -1.0
	var area0: float = absf(MapBuilder._signed_area(ring))
	var res: Array = []
	var k0: int = levels - STEP_STOREYS
	for s: int in range(1, 4):
		var d: float = STEP_M * float(s)
		var cur: PackedVector2Array = ring
		for i: int in edges:
			var a: Vector2 = ring[i]
			var c: Vector2 = ring[(i + 1) % n]
			var nin: Vector2 = (_offset_point(ring, i, 1.0, sgn) - a)
			var strip := PackedVector2Array([a - nin, c - nin, c + nin * d, a + nin * d])
			var pieces: Array = Geometry2D.clip_polygons(cur, strip)
			var best := PackedVector2Array()
			var best_a: float = 0.0
			var rest: float = 0.0
			for pc: PackedVector2Array in pieces:
				var ar: float = absf(MapBuilder._signed_area(pc))
				if ar > best_a:
					rest += best_a
					best_a = ar
					best = pc
				else:
					rest += ar
			cur = _clean_ring(best)
			if cur.size() < 3 or rest > 1.0:
				return []
		if absf(MapBuilder._signed_area(cur)) < area0 * 0.3:
			return []
		res.append([_ring_data(cur, false), k0 + 2 * (s - 1), k0 + 2 * s])
	return res


static func _step_rings_moving(ring: PackedVector2Array, levels: int, moved: Dictionary) -> Array:
	var n: int = ring.size()
	var sgn: float = 1.0 if MapBuilder._signed_area(ring) > 0.0 else -1.0
	var area0: float = absf(MapBuilder._signed_area(ring))
	var res: Array = []
	var k0: int = levels - STEP_STOREYS
	for s: int in range(1, 4):
		var d: float = STEP_M * float(s)
		var r := PackedVector2Array()
		for j: int in range(n):
			var ia: int = (j - 1 + n) % n
			var pa: Vector2 = _offset_point(ring, ia, d if moved.has(ia) else 0.0, sgn)
			var da: Vector2 = ring[j] - ring[ia]
			var pb: Vector2 = _offset_point(ring, j, d if moved.has(j) else 0.0, sgn)
			var db: Vector2 = ring[(j + 1) % n] - ring[j]
			var x: Variant = Geometry2D.line_intersects_line(pa, da, pb, db)
			var pj: Vector2 = (x as Vector2) if x != null else pb
			if pj.distance_to(ring[j]) > d * 3.0 + 0.01:
				return []
			r.append(pj)
		for j: int in range(n):
			# an edge turned round: its walls would face inward (N1)
			var e0: Vector2 = ring[(j + 1) % n] - ring[j]
			if e0.length_squared() > 1e-4 and (r[(j + 1) % n] - r[j]).dot(e0) <= 0.0:
				return []
		var area: float = MapBuilder._signed_area(r)
		if area * sgn <= 0.0 or absf(area) < area0 * 0.3:
			return []
		res.append([_ring_data(r, false), k0 + 2 * (s - 1), k0 + 2 * s])
	return res


## A clipped ring without repeated points, slivers under 0.2 m and spikes (a vertex whose two edges run back along each other: the
## clipper leaves them where a strip side is nearly collinear with an old wall).
static func _clean_ring(r: PackedVector2Array) -> PackedVector2Array:
	var cur: PackedVector2Array = r
	var changed: bool = true
	while changed and cur.size() >= 3:
		changed = false
		var n: int = cur.size()
		for j: int in range(n):
			var p0: Vector2 = cur[(j - 1 + n) % n]
			var p1: Vector2 = cur[j]
			var p2: Vector2 = cur[(j + 1) % n]
			var e1: Vector2 = p1 - p0
			var e2: Vector2 = p2 - p1
			if e1.length() < 0.02 or e2.length() < 0.2 or e1.normalized().dot(e2.normalized()) < -0.99:
				cur.remove_at(j)
				changed = true
				break
	return cur


## The start of edge i of a ring moved `d` inward.
static func _offset_point(ring: PackedVector2Array, i: int, d: float, sgn: float) -> Vector2:
	var a: Vector2 = ring[i]
	if d == 0.0:
		return a
	var e: Vector2 = (ring[(i + 1) % ring.size()] - a).normalized()
	# positive-area rings have their interior on the left of travel
	return a + Vector2(-e.y, e.x) * sgn * d


## Ginza (R2.4): the cornice band under the roof line round the whole outline and half-round dormers standing on it every
## DORMER_EVERY_M along the faces of FRONT_MIN_M or more, on the swatch row (walls surface, so no extra draw call).
static func _emit_ginza(W: Walls, ctx: Dictionary, rd: Dictionary) -> void:
	var s: Dictionary = ctx["s"]
	var row: int = int(s["swatch"])
	var v0: float = _row_v0(row)
	var v1: float = _row_v1(row)
	var vm: float = (v0 + v1) * 0.5
	var e0: float = _erow_v0(0)
	var e1: float = _erow_v1(0)
	var h: float = ctx["height"]
	var y0: float = h - CORNICE_H
	for sg: Dictionary in rd["segs"]:
		var a: Vector2 = sg["a"]
		var c: Vector2 = sg["c"]
		var out: Vector2 = sg["out"]
		var len: float = sg["len"]
		var ua: float = sg["ua"]
		var uc: float = sg["uc"]
		var ao: Vector2 = a + out * CORNICE_OUT
		var co: Vector2 = c + out * CORNICE_OUT
		var o3 := Vector3(out.x, 0.0, out.y)
		var z := Vector2.ZERO
		# front face, top and soffit of the band
		W.wall(ao, co, y0, h, ua, uc, v0, v1, ua, uc, e0, e1, out)
		W.tri(Vector3(a.x, h, a.y), Vector3(c.x, h, c.y), Vector3(co.x, h, co.y), Vector2(ua, v0), Vector2(uc, v0), Vector2(uc, vm), z, z, z, Vector3.UP)
		W.tri(Vector3(a.x, h, a.y), Vector3(co.x, h, co.y), Vector3(ao.x, h, ao.y), Vector2(ua, v0), Vector2(uc, vm), Vector2(ua, vm), z, z, z, Vector3.UP)
		W.tri(Vector3(a.x, y0, a.y), Vector3(c.x, y0, c.y), Vector3(co.x, y0, co.y), Vector2(ua, vm), Vector2(uc, vm), Vector2(uc, v1), z, z, z, Vector3.DOWN)
		W.tri(Vector3(a.x, y0, a.y), Vector3(co.x, y0, co.y), Vector3(ao.x, y0, ao.y), Vector2(ua, vm), Vector2(uc, v1), Vector2(ua, v1), z, z, z, Vector3.DOWN)
		if len < FRONT_MIN_M + 2.0:
			continue
		# dormers: half discs on the band, flush with its front face, both sides
		var dir: Vector2 = (c - a) / len
		var count: int = maxi(1, int(floor((len - 2.0) / DORMER_EVERY_M)))
		var first: float = (len - float(count - 1) * DORMER_EVERY_M) * 0.5
		for j: int in range(count):
			var m: Vector2 = a + dir * (first + float(j) * DORMER_EVERY_M) + out * (CORNICE_OUT - 0.05)
			var prev := Vector3(m.x - dir.x * DORMER_R, h, m.y - dir.y * DORMER_R)
			var centre := Vector3(m.x, h, m.y)
			var tu := Vector2(ua, vm)
			for q: int in range(1, 7):
				var ang: float = PI * float(q) / 6.0
				var p := Vector3(m.x - dir.x * DORMER_R * cos(ang), h + DORMER_R * sin(ang), m.y - dir.y * DORMER_R * cos(ang))
				W.tri(centre, prev, p, tu, tu, tu, z, z, z, o3)
				W.tri(centre, prev, p, tu, tu, tu, z, z, z, -o3)
				prev = p


# ===========================================================================
# PODIUM CANOPY, ENTRANCE
# ===========================================================================

## A canopy slab at CANOPY_Y along every front segment of the podium (parapet surface): CANOPY_DEPTH deep, or less where
## the carriageway comes nearer (the free depth, CANOPY_CLEAR_M off its edge), none under CANOPY_MIN_M.
static func _emit_canopies(pb: MapBuilder.Batch, ctx: Dictionary, rd: Dictionary) -> void:
	if int(ctx["podium"]) <= 0:
		return
	pb.col = TowerSkins.color(ctx["skin"], "canopy")
	var y: float = minf(CANOPY_Y, float((ctx["ys"] as PackedFloat32Array)[int(ctx["podium"])]) - 0.3)
	for sg: Dictionary in rd["segs"]:
		if not _is_front(sg):
			continue
		var a: Vector2 = sg["a"]
		var c: Vector2 = sg["c"]
		var d: Vector2 = (c - a).normalized()
		var depth: float = _free_depth_span(a + d * 0.3, c - d * 0.3, sg["out"], CANOPY_DEPTH)
		if depth >= CANOPY_MIN_M:
			_slab(pb, a + d * 0.3, c - d * 0.3, sg["out"], 0.0, depth, y - CANOPY_T, y)


## How far out from wall point `p` (along `out`) stays CANOPY_CLEAR_M clear of every carriageway, up to `want`
## (`near`: the carriageway pieces round the wall, _carriageways_near).
static func _free_depth(p: Vector2, out: Vector2, want: float, near: Array) -> float:
	var t: float = 0.5
	while t <= want + 0.6:
		if _hits(near, p + out * t, CANOPY_CLEAR_M + 0.1):
			return maxf(0.0, t - 0.6)
		t += 0.5
	return want


## The smallest free depth along a wall run a .. c (probes at both ends and every 4 m between). The road index is
## asked once per run (MapBuilder._segments_near gathers nine 64 m cells, the expensive part); the probes then test
## the few carriageway pieces near the run.
static func _free_depth_span(a: Vector2, c: Vector2, out: Vector2, want: float) -> float:
	var mid: Vector2 = a.lerp(c, 0.5)
	var near: Array = _carriageways_near(mid, a.distance_to(c) * 0.5 + want + CANOPY_CLEAR_M + 1.0)
	if near.is_empty():
		return want
	var n: int = maxi(1, ceili(a.distance_to(c) / 4.0))
	var res: float = want
	for i: int in range(n + 1):
		res = minf(res, _free_depth(a.lerp(c, float(i) / float(n)), out, res, near))
		if res <= 0.0:
			break
	return res


## The carriageway pieces [a, b, half width] within `r` of `p` (their ribbon edge).
static func _carriageways_near(p: Vector2, r: float) -> Array:
	var res: Array = []
	for sv: Vector2i in MapBuilder._segments_near(p):
		var cw: Array = MapBuilder._carriageways[sv.x]
		var pts: PackedVector2Array = cw[0]
		var hw: float = float(cw[1]) * 0.5
		if Geometry2D.get_closest_point_to_segment(p, pts[sv.y], pts[sv.y + 1]).distance_to(p) <= hw + r:
			res.append([pts[sv.y], pts[sv.y + 1], hw])
	return res


## `p` within `margin` of one of the pieces' ribbons (as MapBuilder._near_carriageway).
static func _hits(near: Array, p: Vector2, margin: float) -> bool:
	for e: Array in near:
		if Geometry2D.get_closest_point_to_segment(p, e[0], e[1]).distance_to(p) <= float(e[2]) + margin:
			return true
	return false


## A box hugging a wall: from `a` to `c` (on the wall line), from `off` to `off + depth` along `out`, y0 .. y1.
static func _slab(pb: MapBuilder.Batch, a: Vector2, c: Vector2, out: Vector2, off: float, depth: float, y0: float, y1: float) -> void:
	var a0: Vector2 = a + out * off
	var c0: Vector2 = c + out * off
	var a1: Vector2 = a + out * (off + depth)
	var c1: Vector2 = c + out * (off + depth)
	var o3 := Vector3(out.x, 0.0, out.y)
	var d: Vector2 = (c - a).normalized()
	var d3 := Vector3(d.x, 0.0, d.y)
	var uv := Vector2.ZERO
	MapBuilder._quad(pb, Vector3(a0.x, y1, a0.y), Vector3(c0.x, y1, c0.y), Vector3(c1.x, y1, c1.y), Vector3(a1.x, y1, a1.y), uv, uv, uv, uv, Vector3.UP)
	MapBuilder._quad(pb, Vector3(a0.x, y0, a0.y), Vector3(c0.x, y0, c0.y), Vector3(c1.x, y0, c1.y), Vector3(a1.x, y0, a1.y), uv, uv, uv, uv, Vector3.DOWN)
	MapBuilder._quad(pb, Vector3(a1.x, y0, a1.y), Vector3(c1.x, y0, c1.y), Vector3(c1.x, y1, c1.y), Vector3(a1.x, y1, a1.y), uv, uv, uv, uv, o3)
	MapBuilder._quad(pb, Vector3(a0.x, y0, a0.y), Vector3(a1.x, y0, a1.y), Vector3(a1.x, y1, a1.y), Vector3(a0.x, y1, a0.y), uv, uv, uv, uv, -d3)
	MapBuilder._quad(pb, Vector3(c0.x, y0, c0.y), Vector3(c1.x, y0, c1.y), Vector3(c1.x, y1, c1.y), Vector3(c0.x, y1, c0.y), uv, uv, uv, uv, d3)
	if off > 0.0:
		MapBuilder._quad(pb, Vector3(a0.x, y0, a0.y), Vector3(c0.x, y0, c0.y), Vector3(c0.x, y1, c0.y), Vector3(a0.x, y1, a0.y), uv, uv, uv, uv, -o3)


## The lower-detail entrance of spec 13.1 on BE1, BE2, BE3, BE5, BE7: on a front segment of 10 m or more, a canopy
## 8 m wide and up to ENTRANCE_DEPTH_M deep (the free depth: never over the carriageway or within CANOPY_CLEAR_M of it),
## on two posts when 3 m or deeper, a glass door, and (labels on) a plaque with the tower code. The segment is the one
## nearest its road among those with the full depth free, else the one with the most free depth; no segment with
## ENTRANCE_MIN_M free = no entrance. Returns the canopy frame ({} for none).
static func _emit_entrance(pb: MapBuilder.Batch, ctx: Dictionary, rd: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	var best_key: float = INF
	var best_free: float = 0.0
	for sg: Dictionary in rd["segs"]:
		if float(sg["len"]) < 10.0 or not _is_front(sg):
			continue
		var m: Vector2 = (sg["a"] as Vector2).lerp(sg["c"], 0.5)
		var dr: Vector2 = ((sg["c"] as Vector2) - (sg["a"] as Vector2)).normalized()
		var free: float = _free_depth_span(m - dr * 4.0, m + dr * 4.0, sg["out"], ENTRANCE_DEPTH_M)
		if free < ENTRANCE_MIN_M:
			continue
		# full depth first (nearest road wins), then the most free depth
		var key: float = (_front_distance(sg) - float(sg["len"]) * 0.01) if free >= ENTRANCE_DEPTH_M else 1000.0 - free
		if key < best_key:
			best_key = key
			best = sg
			best_free = free
	if best.is_empty():
		return {}
	var a: Vector2 = best["a"]
	var c: Vector2 = best["c"]
	var out: Vector2 = best["out"]
	var mid: Vector2 = a.lerp(c, 0.5)
	var dir: Vector2 = (c - a).normalized()
	var depth: float = minf(ENTRANCE_DEPTH_M, best_free)
	var y: float = 4.6
	pb.col = TowerSkins.color(ctx["skin"], "accent")
	_slab(pb, mid - dir * 4.0, mid + dir * 4.0, out, 0.0, depth, y - 0.35, y)
	pb.col = TowerSkins.color(ctx["skin"], "band")
	_slab(pb, mid - dir * 4.0, mid + dir * 4.0, out, depth - 0.1, 0.12, y - 0.6, y - 0.35)
	if depth >= 3.0:
		pb.col = TowerSkins.color(ctx["skin"], "canopy")
		for sd: float in [-3.7, 3.7]:
			var p: Vector2 = mid + dir * sd
			_slab(pb, p - dir * 0.15, p + dir * 0.15, out, depth - 0.5, 0.3, 0.0, y - 0.35)
	pb.col = DOOR_GLASS
	_slab(pb, mid - dir * 1.6, mid + dir * 1.6, out, 0.0, 0.06, 0.0, 3.0)
	return {"mid": mid, "out": out, "y": y, "depth": depth}


static func _add_plaque(mi: MeshInstance3D, code: String, e: Dictionary) -> void:
	var out: Vector2 = e["out"]
	var mid: Vector2 = e["mid"]
	var l := Label3D.new()
	l.name = "Plaque"
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	l.text = code
	l.font_size = 64
	l.pixel_size = 0.008
	l.outline_size = 6
	l.modulate = Color("#E3C27A")
	l.outline_modulate = Color(0.1, 0.1, 0.12, 0.9)
	l.double_sided = false
	var p: Vector2 = mid + out * (float(e["depth"]) + 0.08)
	l.position = Vector3(p.x, float(e["y"]) - 0.47, p.y)
	l.basis = Basis.looking_at(Vector3(-out.x, 0.0, -out.y), Vector3.UP)
	l.visibility_range_end = 60.0
	l.visibility_range_end_margin = 8.0
	l.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	MapBuilder.as_world_label(l)
	mi.add_child(l)


# ===========================================================================
# COLLIDER, LABEL
# ===========================================================================

## The plain footprint prism as one trimesh, as every unskinned building has (walls of every ring up to the parapet
## top, the roof): written straight into the shape's faces from the ring data and the rendered roof surface (a second
## pass through MapBuilder._emit_building and SurfaceTool cost a third of the kit's build time), plus the plant room
## box (`plant` = [centre, size]) so the roof cannot be walked through. The other shapes of the kit (canopies; the Opus
## cranes have their own) stay visual. Faces wind as the render triangles.
static func _add_footprint_collider(mi: MeshInstance3D, rings: Array, top: float, plant: Array = []) -> void:
	var faces := PackedVector3Array()
	for rd: Dictionary in rings:
		for sg: Dictionary in rd["segs"]:
			var a: Vector2 = sg["a"]
			var c: Vector2 = sg["c"]
			var out: Vector2 = sg["out"]
			var a0 := Vector3(a.x, 0.0, a.y)
			var c0 := Vector3(c.x, 0.0, c.y)
			var c1 := Vector3(c.x, top, c.y)
			var a1 := Vector3(a.x, top, a.y)
			if (c.x - a.x) * out.y - (c.y - a.y) * out.x > 0.0:
				faces.append_array([a0, c1, c0, a0, a1, c1])
			else:
				faces.append_array([a0, c0, c1, a0, c1, a1])
	var roof: Array = (mi.mesh as ArrayMesh).surface_get_arrays(1)
	faces.append_array(roof[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	if not plant.is_empty():
		# the plant room on the roof: its four sides and top (as MapBuilder's box)
		var pc: Vector3 = plant[0]
		var h: Vector3 = (plant[1] as Vector3) * 0.5
		var q: Array = []
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				q.append(Vector2(pc.x + sx * h.x, pc.z + sz * h.z))
		var y0: float = pc.y - h.y
		var y1: float = pc.y + h.y
		var ring: Array = [q[0], q[1], q[3], q[2]]
		var ctr := Vector2(pc.x, pc.z)
		for i: int in range(4):
			var a: Vector2 = ring[i]
			var c: Vector2 = ring[(i + 1) % 4]
			var o: Vector2 = (a.lerp(c, 0.5) - ctr)
			var want := Vector3(o.x, 0.0, o.y)
			_face_tri(faces, Vector3(a.x, y0, a.y), Vector3(c.x, y0, c.y), Vector3(c.x, y1, c.y), want)
			_face_tri(faces, Vector3(a.x, y0, a.y), Vector3(c.x, y1, c.y), Vector3(a.x, y1, a.y), want)
		var r3: Array = []
		for p: Vector2 in ring:
			r3.append(Vector3(p.x, y1, p.y))
		_face_tri(faces, r3[0], r3[1], r3[2], Vector3.UP)
		_face_tri(faces, r3[0], r3[2], r3[3], Vector3.UP)
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	var sb := StaticBody3D.new()
	sb.name = "Col"
	var cs := CollisionShape3D.new()
	cs.shape = shape
	sb.add_child(cs)
	mi.add_child(sb)


## One collider triangle wound as MapBuilder's render triangles (front = clockwise seen from `want`).
static func _face_tri(faces: PackedVector3Array, p0: Vector3, p1: Vector3, p2: Vector3, want: Vector3) -> void:
	if (p1 - p0).cross(p2 - p0).dot(want) > 0.0:
		faces.append_array([p0, p2, p1])
	else:
		faces.append_array([p0, p1, p2])


## The floating name label, as MapBuilder.build_building (never on a skyline building).
static func _add_name_label(mi: MeshInstance3D, b: Dictionary, outer: PackedVector2Array, top: float) -> void:
	var text: String = str(b.get("display", ""))
	if text == "":
		text = str(b.get("name", ""))
	if text == "":
		return
	var c: Vector2 = MapBuilder._centroid(outer)
	var l := Label3D.new()
	l.text = text
	l.font_size = 48
	l.pixel_size = MapBuilder.LABEL_PX
	l.outline_size = 10
	l.modulate = Color(0.12, 0.10, 0.22)
	l.outline_modulate = Color(1.0, 1.0, 1.0, 0.9)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = Vector3(c.x, top + 2.5, c.y)
	l.visibility_range_begin = MapBuilder.LABEL_NEAR_M
	l.visibility_range_begin_margin = MapBuilder.LABEL_NEAR_FADE_M
	l.visibility_range_end = MapBuilder.LABEL_FAR_M
	l.visibility_range_end_margin = MapBuilder.LABEL_FADE_M
	l.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	MapBuilder.as_world_label(l)
	mi.add_child(l)


# ===========================================================================
# CONTRACT CHECK (tests/test_tower_kit.gd, tests/test_mapbuilder.gd)
# ===========================================================================

## Problems of a built skinned building against the header contract (empty = fine): three surfaces walls / roof /
## parapet with the skin and trim materials, UV2 on every wall vertex, flat wall normals, wall triangles of storey
## walls inside one atlas row (or rows 7-8), never mirrored and facing outward (off the swatch row: 0.3 m behind the
## face is inside the data footprint), roof triangles facing up, no label on a skyline building.
static func contract_problems(mi: MeshInstance3D, b: Dictionary) -> Array[String]:
	var p: Array[String] = []
	var mesh: ArrayMesh = mi.mesh as ArrayMesh
	if mesh == null or mesh.get_surface_count() != 3:
		p.append("expected 3 surfaces")
		return p
	var names: Array = [mesh.surface_get_name(0), mesh.surface_get_name(1), mesh.surface_get_name(2)]
	if names != ["walls", "roof", "parapet"]:
		p.append("surfaces %s, expected walls, roof, parapet" % str(names))
	var skin: String = str(b.get("skin", ""))
	if mesh.surface_get_material(0) != TowerSkins.material(skin) or mesh.surface_get_material(2) != TowerSkins.trim_material():
		p.append("walls must use the %s skin material and parapet the trim material" % skin)
	var arr: Array = unindexed(mesh.surface_get_arrays(0))
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var uv2: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2] if arr[Mesh.ARRAY_TEX_UV2] != null else PackedVector2Array()
	if uv2.size() != v.size() or v.is_empty():
		p.append("walls carry no UV2 (%d of %d)" % [uv2.size(), v.size()])
		return p
	var swatch: int = int((TowerSkins.SKINS.get(skin, {}) as Dictionary).get("swatch", -1))
	var bad_n: int = 0
	var bad_row: int = 0
	var mirrored: int = 0
	var inward: int = 0
	var outer: PackedVector2Array = MapData.poly(b.get("outer", []))
	var inners: Array = []
	for r: Variant in b.get("inner", []):
		inners.append(MapData.poly(r))
	for t: int in range(0, v.size(), 3):
		var geo: Vector3 = -(v[t + 1] - v[t]).cross(v[t + 2] - v[t])
		if geo.length_squared() < 1e-10:
			continue
		geo = geo.normalized()
		if geo.dot(n[t]) < 0.9:
			bad_n += 1
		var lo: float = minf(uv[t].y, minf(uv[t + 1].y, uv[t + 2].y))
		var hi: float = maxf(uv[t].y, maxf(uv[t + 1].y, uv[t + 2].y))
		var r0: int = int(floor(lo * TowerSkins.ROWS + 0.001))
		var r1: int = int(floor(hi * TowerSkins.ROWS - 0.001))
		if r0 != r1 and not (r0 == 7 and r1 == 8):
			bad_row += 1
		if absf(geo.y) < 0.3 and r0 != swatch:
			if _tri_mirrored(v, uv, t, geo):
				mirrored += 1
			# faces outward: 0.3 m behind the face is inside the data footprint (and outside every courtyard)
			var c3: Vector3 = (v[t] + v[t + 1] + v[t + 2]) / 3.0 - geo * 0.3
			var c2 := Vector2(c3.x, c3.z)
			var inside: bool = outer.size() < 3 or Geometry2D.is_point_in_polygon(c2, outer)
			for r: PackedVector2Array in inners:
				if inside and r.size() >= 3 and Geometry2D.is_point_in_polygon(c2, r):
					inside = false
			if not inside:
				inward += 1
	if bad_n > 0:
		p.append("%d wall triangles whose normal is not the face normal" % bad_n)
	if bad_row > 0:
		p.append("%d wall triangles span more than one atlas row" % bad_row)
	if mirrored > 0:
		p.append("%d wall triangles with a mirrored facade (u must grow to the viewer's right)" % mirrored)
	if inward > 0:
		p.append("%d wall triangles facing inward (0.3 m behind them is outside the footprint)" % inward)
	var roof: Array = unindexed(mesh.surface_get_arrays(1))
	var rv: PackedVector3Array = roof[Mesh.ARRAY_VERTEX]
	var rbad: int = 0
	for t: int in range(0, rv.size(), 3):
		if -(rv[t + 1] - rv[t]).cross(rv[t + 2] - rv[t]).y <= 0.0:
			rbad += 1
	if rbad > 0 or rv.is_empty():
		p.append("%d roof triangles facing down (%d)" % [rbad, rv.size() / 3])
	var labels: int = 0
	for ch: Node in mi.get_children():
		if ch is Label3D and ch.name != "Plaque":
			labels += 1
	if bool(b.get("skyline", false)) and labels > 0:
		p.append("a skyline building carries a name label")
	return p


## A surface's arrays with every triangle corner its own vertex (vertex, normal, uv, uv2), index slot cleared.
static func unindexed(arr: Array) -> Array:
	var ix: Variant = arr[Mesh.ARRAY_INDEX]
	if not (ix is PackedInt32Array) or (ix as PackedInt32Array).is_empty():
		return arr
	var out: Array = arr.duplicate()
	for slot: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL]:
		if arr[slot] == null:
			continue
		var src: PackedVector3Array = arr[slot]
		var dst := PackedVector3Array()
		dst.resize(ix.size())
		for i: int in range(ix.size()):
			dst[i] = src[ix[i]]
		out[slot] = dst
	for slot: int in [Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
		if arr[slot] == null:
			continue
		var src2: PackedVector2Array = arr[slot]
		var dst2 := PackedVector2Array()
		dst2.resize(ix.size())
		for i: int in range(ix.size()):
			dst2[i] = src2[ix[i]]
		out[slot] = dst2
	out[Mesh.ARRAY_INDEX] = null
	return out


static func _tri_mirrored(v: PackedVector3Array, uv: PackedVector2Array, t: int, geo: Vector3) -> bool:
	var right := Vector3(geo.z, 0.0, -geo.x)
	for pair: Array in [[t, t + 1], [t + 1, t + 2], [t, t + 2]]:
		var a: int = pair[0]
		var b: int = pair[1]
		var d: Vector3 = v[b] - v[a]
		if absf(d.y) < 0.001 and Vector2(d.x, d.z).length() > 0.1:
			return (uv[b].x - uv[a].x) * d.dot(right) < 0.0
	return false
