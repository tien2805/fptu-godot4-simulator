# File: res://scripts/city/Landmarks.gd
# The places a resident points at (wave "phố thật", stream landmarks; brief 2026-11-19-real-streets-brief.md "Stream
# landmarks", plan docs/superpowers/plans/2026-11-19-rs-landmarks.md). Attached through RoamExtras (attach(roam)); built
# once from the landmark keys of MapData (step 0, plan 2026-11-19-rs-data.md); nothing ticks: the water and the colour
# cycling run in shaders on TIME.
#
# One child Node3D per landmark, in a local frame (origin on the ground, -Z along the key's yaw), holding at most:
#   Body       one merged vertex-colour mesh (flat normals, one shared material), shadows on
#   Atlas      quads on landmark_atlas.png (generate_landmark_textures.py; ATLAS_CELLS = its CELLS), one shared material
#   Glow*      night overlays in group "vice_neon" (ViceStyle shows them at night only; hidden at build), additive unshaded
#              shaders at ViceStyle.sign_energy: vertex colour (Glow), the emission atlas (GlowAtlas), a TextMesh copy
#   Water      the shader-only water (fountain jets, waterfall sheets) and the seven-colour strips
#   Text*      a TextMesh (fallback font, TEXT_DEPTH deep) for the five big names (TEXT_MAX)
#   Col        one StaticBody3D with box or cylinder shapes (all landmarks together at most MAX_COLLIDERS)
# Every mesh carries a visibility range. Placement rules (tests/test_landmarks.gd checks them): no collider in a
# carriageway plus its apron or on a footway ribbon, nothing within CINE_CLEAR_M of a baked cinematic stage
# (NightRoads.cine_clear_points()), no collider within ANCHOR_CLEAR_M of a story anchor or a bus stop.
#
# Landmarks (key -> builder):
#   vgp_gate       the diamond gate over Cầu Vồng 5 (SV7.3): two pylons 24 m apart, three golden legs each, a gem cap,
#                  the beam with 14 rhombi and VINHOMES GRAND PARK on both faces. It stands at the key (47 m along the
#                  road from Nguyễn Xiển, where both pylons clear footprint 9000002303); if a data change ever puts a
#                  pylon in a footprint, it slides along the road into VGP and warns (meta "gate_slide_m").
# No autoload identifiers here (class_name scripts compile before the autoloads in --script tests).
class_name Landmarks
extends Node3D

const TEX_ATLAS: String = "landmark_atlas.png"
const TEX_ATLAS_E: String = "landmark_atlas_e.png"
const ATLAS_PX: float = 1024.0
## Pixel rects (x, y, w, h) on the 1024 atlas: the contract with generate_landmark_textures.py CELLS.
const ATLAS_CELLS: Dictionary = {
	"poster0": [0, 0, 384, 256], "poster1": [384, 0, 384, 256], "poster2": [0, 256, 384, 256],
	"poster3": [384, 256, 384, 256],
	"gantry": [512, 512, 512, 192], "depot_sign": [512, 832, 512, 96],
	"glory": [0, 768, 512, 128], "rock": [0, 896, 512, 128],
}
const CINE_CLEAR_M: float = 45.0
const ANCHOR_CLEAR_M: float = 8.0
const MAX_COLLIDERS: int = 40
const TEXT_MAX: int = 5
const TEXT_DEPTH: float = 0.15
const TEXT_FONT_SIZE: int = 96
const TEXT_CAP: float = 0.72          # cap height / font size of the fallback font
const VIS_FAR: float = 900.0
const VIS_MID: float = 500.0
const VIS_NEAR: float = 260.0
const GLOW_GROUP: StringName = &"vice_neon"
const APRON_DEFAULT: float = 3.0      # MapBuilder.APRON_W
const KERB_W: float = 0.3

# The gate (brief item 1, SV7.3)
const GATE_HALF_SPAN: float = 12.0
const GATE_LEG_R: float = 0.35
const GATE_LEG_BASE_R: float = 1.73   # a 3 m triangle at the ground
const GATE_LEG_TOP_R: float = 0.46    # a 0.8 m triangle at 6 m
const GATE_LEG_TOP_Y: float = 6.0
const GATE_GEM_Y: float = 8.5
const GATE_GEM_R: float = 4.0
const GATE_BEAM: Vector3 = Vector3(24.0, 1.6, 1.0)
const GATE_TEXT_H: float = 1.1
const GATE_TEXT_SQUEEZE: float = 0.82
const GATE_SLIDE_STEP: float = 2.0
const GATE_SLIDE_MAX: float = 40.0
const GATE_PYLON_CLEAR: float = 2.6   # pylon footprint radius kept clear of buildings
const GOLD: Color = Color("#E0B43C")
const GEM_COLOURS: Array[Color] = [Color("#D7263D"), Color("#F28C28"), Color("#E0389A"), Color("#7B3FBF"),
	Color("#2FB7B0"), Color("#F6C945")]
const GEM_FRAME: Color = Color("#2A2A30")
const LAWN: Color = Color("#6E9A4A")
const CROTON: Array[Color] = [Color("#C8302C"), Color("#E8B23A"), Color("#B5482A"), Color("#6E8F2E")]
const AGAVE: Color = Color("#6F9A8C")
const TEAL: Color = Color("#2FB7B0")

static var _mats: Dictionary = {}
const META_K: StringName = &"sign_k"
static var _shaders: Dictionary = {}
static var _tex: Dictionary = {}

var md: MapData = null
var build_ms: int = 0
var collider_count: int = 0
var texts: Array[String] = []
var _blds: Array = []        # [PackedVector2Array (open ring), Rect2, id]
var _roads: Array = []       # [PackedVector2Array, half carriageway, apron, lanes, id]
var _keep: PackedVector2Array = PackedVector2Array()       # baked cinematic stage points
var _anchors: PackedVector2Array = PackedVector2Array()    # story anchors and bus stops
var _bgrid: Dictionary = {}  # Vector2i cell -> Array of _blds indices
var _rgrid: Dictionary = {}  # Vector2i cell -> Array of [a, b, edge] road segments
const GRID_M: float = 32.0
const SITE_MARGIN_M: float = 170.0   # map data further than this from every site is not indexed
const SITE_KEYS: Array[String] = ["vgp_gate", "mall_entrance", "d2a_arch", "glory_sign", "golden_eagle", "oasis_pool",
	"oasis_sign", "telecom_mast", "d1_gantry"]
var _site_cells: Dictionary = {}
var unindexed_queries: int = 0   # map queries that reached past the indexed cells (warned once)
const GROUND_Y: float = -0.03      # MapBuilder.GROUND_Y
const WATER_Y: float = -0.3        # MapBuilder.WATER_Y


## RoamExtras entry: the landmarks of roam's map (or the shipped map), built once.
static func attach(roam: Node3D) -> Node:
	var m: MapData = null
	if roam != null and "md" in roam:
		m = roam.get("md") as MapData
	if m == null:
		m = MapData.load_default()
	if m == null:
		return null
	var extra := PackedVector2Array()
	var sr: Variant = roam.get("story_roam") if roam != null else null
	if sr is Object and is_instance_valid(sr):
		var anchors: Variant = (sr as Object).get("anchors")
		if anchors is Dictionary:
			for a: Variant in (anchors as Dictionary).values():
				if a is Dictionary and (a as Dictionary).get("pos") is Vector3:
					var p: Vector3 = (a as Dictionary)["pos"]
					extra.append(Vector2(p.x, p.z))
	return build(m, extra)


## Builds every landmark of `m` into a new, parentless "Landmarks" node.
static func build(m: MapData, extra_anchors: PackedVector2Array = PackedVector2Array()) -> Landmarks:
	var t0: int = Time.get_ticks_usec()
	var n := Landmarks.new()
	n.name = "Landmarks"
	n.md = m
	LookSwitch.follow("landmarks", func() -> void: Landmarks.sync_sign_energy())
	sync_sign_energy()
	n._index()
	n._anchors.append_array(extra_anchors)
	n._build_gate()
	n._build_mall()
	n._build_arch()
	n._build_glory()
	n._build_eagle()
	n._build_oasis()
	n._build_depot()
	n._build_lumiere()
	n._build_rainbow()
	n._build_island()
	n._build_mast()
	n._build_gantry()
	n.build_ms = int((Time.get_ticks_usec() - t0) / 1000)
	n.set_meta("build_ms", n.build_ms)
	n.set_meta("colliders", n.collider_count)
	n.set_meta("texts", n.texts.duplicate())
	return n


# =====================================================================================================================
# The map queries (map plane: Vector2(x, z))
# =====================================================================================================================
func _index() -> void:
	_site_cells = {}
	for q: Vector2 in site_points(md):
		var k: int = ceili(SITE_MARGIN_M / GRID_M)
		var c := Vector2i(floori(q.x / GRID_M), floori(q.y / GRID_M))
		for dx: int in range(-k, k + 1):
			for dz: int in range(-k, k + 1):
				_site_cells[c + Vector2i(dx, dz)] = true
	for b: Dictionary in md.buildings():
		var raw: Array = b.get("outer", [])
		if raw.size() < 3:
			continue
		var r := Rect2(float(raw[0][0]), float(raw[0][1]), 0.0, 0.0)
		for v: Variant in raw:
			r = r.expand(Vector2(float(v[0]), float(v[1])))
		if not _rect_near_site(r):     # by its bounding box: a long footprint counts wherever it reaches a site cell
			continue
		var ring: PackedVector2Array = MapData.poly(raw)
		if ring.size() >= 2 and ring[0].is_equal_approx(ring[ring.size() - 1]):
			ring.remove_at(ring.size() - 1)
		if ring.size() < 3:
			continue
		_grid_add(_bgrid, r, _blds.size(), _site_cells)
		_blds.append([ring, r, int(b.get("id", 0))])
	for rd: Dictionary in md.roads():
		var pts: PackedVector2Array = MapData.poly(rd.get("points", []))
		if pts.size() < 2:
			continue
		var lanes: int = int(rd.get("lanes", 0))
		var half: float = float(rd.get("width", 4.0)) * 0.5
		var apron: float = 0.0
		if lanes > 0:
			apron = float(rd.get("walk", APRON_DEFAULT)) + KERB_W
		var ri: int = _roads.size()
		_roads.append([pts, half, apron, lanes, int(rd.get("id", 0))])
		for i: int in range(pts.size() - 1):
			var sr := Rect2(pts[i], Vector2.ZERO).expand(pts[i + 1]).grow(half + apron)
			_grid_add(_rgrid, sr, [pts[i], pts[i + 1], half + apron, ri], _site_cells)
	_keep = NightRoads.cine_clear_points()
	_anchors = story_anchor_points(md)


## The spots no landmark collider may stand within ANCHOR_CLEAR_M of: the side-activity spots, the spawn, the campus
## gates and every bus stop, plus (headless, where no StoryRoam exists) a copy of StoryRoam's anchors on the map outside
## BE6 and the campus (the bridge, the shop, the yard). attach() adds the live StoryRoam anchors on top.
static func story_anchor_points(m: MapData) -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(2133.0, 184.0), Vector2(2145.0, 150.0), Vector2(2140.0, 156.0),
		Vector2(2151.0, 160.0), Vector2(2122.3, 118.5), LairYard.CENTER])
	for sp: Dictionary in StorySideActivities.spots():
		var at: Variant = sp.get("at")
		if at is Vector3:
			out.append(Vector2((at as Vector3).x, (at as Vector3).z))
	var sp: Transform3D = m.spawn_transform()
	out.append(Vector2(sp.origin.x, sp.origin.z))
	for k: String in ["campus_main_gate", "campus_west_gate", "bus_stop_fpt", "bus_stop_hutech"]:
		var g: Variant = m.landmark(k)
		if g is Array and (g as Array).size() >= 2:
			out.append(Vector2(float(g[0]), float(g[1])))
	for p: Dictionary in m.pois():
		if String(p.get("kind", "")) == "bus_stop":
			out.append(Vector2(float(p.get("x", 0.0)), float(p.get("z", 0.0))))
	return out


## The points the landmarks stand at (the index covers SITE_MARGIN_M round them): the builders' own constants (the
## Lumière point, the route start, the depot area and the Rainbow Park pond by id) and the landmark keys.
static func site_points(m: MapData) -> Array[Vector2]:
	var out: Array[Vector2] = [LUMIERE_KEY, ROUTE_START]
	for f: Array in [[DEPOT_AREA, false], [RAINBOW_POND, true], [EAGLE_WATER, true]]:
		for d: Dictionary in (m.water() if bool(f[1]) else m.areas()):
			if int(d.get("id", 0)) == int(f[0]):
				var ring: PackedVector2Array = MapData.poly(d.get("outer", []))
				if not ring.is_empty():
					var r := Rect2(ring[0], Vector2.ZERO)
					for q: Vector2 in ring:
						r = r.expand(q)
					out.append(r.get_center())
	for k: String in SITE_KEYS:
		var v: Variant = m.landmark(k)
		if v is Array and (v as Array).size() >= 2:
			out.append(Vector2(float(v[0]), float(v[1])))
	return out


## Keep-out discs [Vector2 centre, float radius] round the landmarks that street trees, verge palms and street props
## must not cover or stand in (the integrator hands them to RoadDress._context, MapBuilder._palm_context and
## StreetLayer's extra_keep): the gate (its span and caps), the mall canopy, the D2A arch, the Glory Heights sign, the
## eagle column, its name and the road edge on the line column -> name, the Oasis sign, the Lumière monolith and the road side in
## front of it, the telecom mast, the D1 gantry posts and the Beverly island. Builds nothing: it indexes the map once
## per MapData (about the index cost of build) and runs the same spot searches as the builders, so the discs sit where
## build() puts the pieces. Cached per MapData.
static func keepout(m: MapData) -> Array:
	if m == null:
		return []
	if _ko_md != m:
		var n := Landmarks.new()
		n.md = m
		n._index()
		_ko = n._keepout()
		_ko_md = m
		n.free()
	return _ko.duplicate()


static var _ko_md: MapData = null
static var _ko: Array = []
const KEEP_GATE_R: float = 18.0
const KEEP_MALL_R: float = 14.0
const KEEP_ARCH_R: float = 7.0
const KEEP_SIGN_R: float = 6.0
const KEEP_EAGLE_R: float = 8.0
const KEEP_EAGLE_VIEW_R: float = 10.0
const KEEP_LUMIERE_R: float = 8.0
const KEEP_MAST_R: float = 6.0
const KEEP_POST_R: float = 3.0
const KEEP_ISLAND_R: float = 10.0


func _keepout() -> Array:
	var out: Array = []
	var g: Variant = md.landmark("vgp_gate")
	if g is Array and (g as Array).size() >= 2:
		out.append([Vector2(float(g[0]), float(g[1])), KEEP_GATE_R])
	var e: Variant = md.landmark("mall_entrance")
	if e is Array and (e as Array).size() >= 3:
		out.append([to_map(Vector2(float(e[0]), float(e[1])), deg_to_rad(float(e[2])), Vector3(0.0, 0.0, -MALL_CANOPY_D * 0.6)), KEEP_MALL_R])
	var ar: Array = _arch_spot()
	if not ar.is_empty():
		out.append([ar[0], KEEP_ARCH_R])
	for k: String in ["glory_sign", "oasis_sign"]:
		var sg: Variant = md.landmark(k)
		if sg is Array and (sg as Array).size() >= 2:
			out.append([Vector2(float(sg[0]), float(sg[1])), KEEP_SIGN_R])
	var eg: Variant = md.landmark("golden_eagle")
	if eg is Array and (eg as Array).size() >= 2:
		var p: Vector2 = _eagle_spot(eg)
		out.append([p, KEEP_EAGLE_R])
		var bk: Array = _eagle_bank(p, _ring_of(EAGLE_WATER, true))
		if not bk.is_empty():
			var q: Vector2 = bk[0]
			out.append([q, KEEP_SIGN_R])
			var d: Vector2 = bk[1]
			for t: int in range(0, 80, 2):   # the road met on the line column -> name -> on: where a verge palm hides the column
				if road_gap(q + d * float(t), 3.0) < 0.0:
					out.append([q + d * float(t), KEEP_EAGLE_VIEW_R])
					break
	var lu: Array = _lumiere_spot()
	if not lu.is_empty():              # the monolith stands at local (-6, 0, 0) and faces D1 (+Z)
		out.append([to_map(lu[0], lu[1], Vector3(-6.0, 0.0, 3.0)), KEEP_LUMIERE_R])
	var ms: Array = _mast_spot()
	if not ms.is_empty():
		out.append([ms[0], KEEP_MAST_R])
	var gt: Array = _gantry_spot()
	if not gt.is_empty():
		for x: float in gt[2]:
			out.append([to_map(gt[0], gt[1], Vector3(x, 0.0, 0.0)), KEEP_POST_R])
	var isl: Array = _island_spot()
	if not isl.is_empty():
		out.append([isl[0], KEEP_ISLAND_R])
	return out


## A local frame point (origin p, yaw as _frame) on the map plane.
static func to_map(p: Vector2, yaw: float, local: Vector3) -> Vector2:
	return p + Vector2(cos(yaw), -sin(yaw)) * local.x + Vector2(sin(yaw), cos(yaw)) * local.z


func _rect_near_site(r: Rect2) -> bool:
	for cx: int in range(floori(r.position.x / GRID_M), floori(r.end.x / GRID_M) + 1):
		for cz: int in range(floori(r.position.y / GRID_M), floori(r.end.y / GRID_M) + 1):
			if _site_cells.has(Vector2i(cx, cz)):
				return true
	return false


## The index cells within `reach` of p; a query past the indexed cells would quietly read "clear", so it warns (once).
func _query_cells(p: Vector2, reach: float) -> Array[Vector2i]:
	var cells: Array[Vector2i] = _cells(p, reach)
	for c: Vector2i in cells:
		if not _site_cells.has(c):
			unindexed_queries += 1
			if unindexed_queries == 1:
				push_warning("Landmarks: a map query at (%.0f, %.0f) reaches past the index (%.0f m round site_points); add the site to SITE_KEYS or site_points" % [p.x, p.y, SITE_MARGIN_M])
			break
	return cells


## Distance from p to the nearest building wall (negative inside a footprint), searched within `reach` m.
func building_gap(p: Vector2, reach: float = 30.0) -> float:
	var best: float = reach
	var seen: Dictionary = {}
	for cell: Vector2i in _query_cells(p, reach):
		for bi: int in _bgrid.get(cell, []):
			if seen.has(bi):
				continue
			seen[bi] = true
			var b: Array = _blds[bi]
			var r: Rect2 = b[1]
			if p.x < r.position.x - reach or p.x > r.end.x + reach or p.y < r.position.y - reach or p.y > r.end.y + reach:
				continue
			var ring: PackedVector2Array = b[0]
			var d: float = _ring_dist(p, ring)
			if Geometry2D.is_point_in_polygon(p, ring):
				d = -d
			best = minf(best, d)
	return best


## Clearance from p to the nearest road surface: a carriageway plus its kerb and apron, or a footway / path ribbon
## (negative = on it), searched within `reach` m.
func road_gap(p: Vector2, reach: float = 40.0) -> float:
	var best: float = reach
	for cell: Vector2i in _query_cells(p, reach):
		for sg: Array in _rgrid.get(cell, []):
			var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, sg[0], sg[1])
			best = minf(best, p.distance_to(q) - float(sg[2]))
	return best


static func _grid_add(grid: Dictionary, r: Rect2, item: Variant, only: Dictionary = {}) -> void:
	for cx: int in range(floori(r.position.x / GRID_M), floori(r.end.x / GRID_M) + 1):
		for cz: int in range(floori(r.position.y / GRID_M), floori(r.end.y / GRID_M) + 1):
			var key := Vector2i(cx, cz)
			if not only.is_empty() and not only.has(key):
				continue
			if not grid.has(key):
				grid[key] = []
			(grid[key] as Array).append(item)


static func _cells(p: Vector2, reach: float) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for cx: int in range(floori((p.x - reach) / GRID_M), floori((p.x + reach) / GRID_M) + 1):
		for cz: int in range(floori((p.y - reach) / GRID_M), floori((p.y + reach) / GRID_M) + 1):
			out.append(Vector2i(cx, cz))
	return out


## Distance from p to the nearest baked cinematic stage point.
func cine_gap(p: Vector2) -> float:
	var best: float = INF
	for q: Vector2 in _keep:
		best = minf(best, p.distance_to(q))
	return best


func anchor_gap(p: Vector2) -> float:
	var best: float = INF
	for q: Vector2 in _anchors:
		best = minf(best, p.distance_to(q))
	return best


## The nearest carriageway (lanes > 0) to p: {"id", "point", "dir", "half", "apron", "dist"} ({} when none in reach).
func nearest_road(p: Vector2, reach: float = 80.0) -> Dictionary:
	var out: Dictionary = {}
	var best: float = reach
	for cell: Vector2i in _query_cells(p, reach):
		for sg: Array in _rgrid.get(cell, []):
			var rd: Array = _roads[int(sg[3])]
			if int(rd[3]) <= 0:
				continue
			var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, sg[0], sg[1])
			var d: float = p.distance_to(q)
			if d < best:
				best = d
				out = {"id": rd[4], "point": q, "dir": ((sg[1] as Vector2) - (sg[0] as Vector2)).normalized(), "half": rd[1],
					"apron": rd[2], "dist": d}
	return out


## A spot near p (rings of `step` m up to `reach`) at least `r` m from buildings and roads, and away from the stages and
## anchors; p itself when nothing is found.
func free_spot(p: Vector2, r: float, reach: float = 40.0, step: float = 2.0) -> Vector2:
	if _spot_ok(p, r):
		return p
	var rad: float = step
	while rad <= reach:
		var n: int = maxi(8, int(TAU * rad / step))
		for k: int in range(n):
			var a: float = TAU * float(k) / float(n)
			var q: Vector2 = p + Vector2(cos(a), sin(a)) * rad
			if _spot_ok(q, r):
				return q
		rad += step
	return p


func _spot_ok(q: Vector2, r: float) -> bool:
	return building_gap(q, r + 1.0) >= r and road_gap(q, r + 1.0) >= r * 0.5 and cine_gap(q) >= CINE_CLEAR_M \
		and anchor_gap(q) >= ANCHOR_CLEAR_M


static func _ring_dist(p: Vector2, ring: PackedVector2Array) -> float:
	var best: float = INF
	var n: int = ring.size()
	for i: int in range(n):
		var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, ring[i], ring[(i + 1) % n])
		best = minf(best, p.distance_to(q))
	return best


# =====================================================================================================================
# Frames, meshes, materials
# =====================================================================================================================
## A landmark's frame: origin at the map point p on the ground, -Z along the map direction of yaw (radians).
func _frame(node_name: String, p: Vector2, yaw: float) -> Node3D:
	var f := Node3D.new()
	f.name = node_name
	f.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, 0.0, p.y))
	add_child(f)
	return f


## Map point of a local point of frame f.
static func map_point(f: Node3D, local: Vector3) -> Vector2:
	var w: Vector3 = f.transform * local
	return Vector2(w.x, w.z)


func _mesh_node(parent: Node3D, node_name: String, mesh: Mesh, range_m: float, shadows: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.visibility_range_end = range_m
	mi.visibility_range_end_margin = range_m * 0.08
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Commits the kits of a landmark: Body (solid), Atlas, Glow, GlowAtlas, Water kits by name; empty kits are skipped.
## `glow_k` scales the night overlays' energy (the mall keeps its street under the night brightness range).
func _commit(parent: Node3D, kits: Dictionary, range_m: float, shadows: bool = true, glow_k: float = 1.0) -> void:
	var body: Kit = kits.get("body")
	if body != null and not body.empty():
		_mesh_node(parent, "Body", body.mesh(_mat_solid()), range_m, shadows)
	var atlas: Kit = kits.get("atlas")
	if atlas != null and not atlas.empty():
		_mesh_node(parent, "Atlas", atlas.mesh(_mat_atlas()), range_m, false)
		var ge: MeshInstance3D = _mesh_node(parent, "GlowAtlas", atlas.mesh(_mat_glow_atlas(glow_k)), range_m, false)
		_night(ge)
	var glow: Kit = kits.get("glow")
	if glow != null and not glow.empty():
		_night(_mesh_node(parent, "Glow", glow.mesh(_mat_glow(glow_k)), range_m, false))
	var water: Kit = kits.get("water")
	if water != null and not water.empty():
		_mesh_node(parent, "Water", water.mesh(_mat_water()), range_m, false)


static func _night(n: Node) -> void:
	n.add_to_group(GLOW_GROUP)
	if n is Node3D:
		(n as Node3D).visible = false


## A TextMesh of `s` with capital letters `h` m tall, centred at xf (its front faces +Z of xf). Its night copy (additive,
## `col` at sign energy) sits 0.02 m in front. Returns the day node.
func _text(parent: Node3D, node_name: String, s: String, h: float, col: Color, xf: Transform3D, range_m: float,
		mesh: TextMesh = null, glow_k: float = 1.0) -> TextMesh:
	var tm: TextMesh = mesh
	if tm == null:
		tm = TextMesh.new()
		tm.text = s
		tm.font_size = TEXT_FONT_SIZE
		tm.pixel_size = h / (TEXT_CAP * float(TEXT_FONT_SIZE))
		tm.depth = TEXT_DEPTH
		tm.curve_step = 2.0
		texts.append(s)
	var day: MeshInstance3D = _mesh_node(parent, node_name, tm, range_m, false)
	day.transform = xf
	day.material_override = _mat_text(col)
	var nt: MeshInstance3D = _mesh_node(parent, node_name + "Glow", tm, range_m, false)
	nt.transform = xf.translated_local(Vector3(0.0, 0.0, 0.02))
	nt.material_override = _mat_glow_tint(col, glow_k)
	_night(nt)
	return tm


## Collision: a StaticBody3D "Col" under the frame (made on first use), one shape per call.
func _col_box(f: Node3D, centre: Vector3, size: Vector3, yaw: float = 0.0) -> void:
	var sh := BoxShape3D.new()
	sh.size = size
	_col_add(f, sh, Transform3D(Basis(Vector3.UP, yaw), centre))


func _col_cyl(f: Node3D, base: Vector3, r: float, h: float) -> void:
	var sh := CylinderShape3D.new()
	sh.radius = r
	sh.height = h
	_col_add(f, sh, Transform3D(Basis.IDENTITY, base + Vector3(0.0, h * 0.5, 0.0)))


func _col_add(f: Node3D, sh: Shape3D, xf: Transform3D) -> void:
	if collider_count >= MAX_COLLIDERS:
		push_warning("Landmarks: collider budget reached, %s gets no more" % f.name)
		return
	var sb: StaticBody3D = f.get_node_or_null("Col") as StaticBody3D
	if sb == null:
		sb = StaticBody3D.new()
		sb.name = "Col"
		f.add_child(sb)
	var cs := CollisionShape3D.new()
	cs.shape = sh
	cs.transform = xf
	sb.add_child(cs)
	collider_count += 1


static func _mat_solid() -> StandardMaterial3D:
	if not _mats.has("solid"):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.85
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats["solid"] = m
	return _mats["solid"]


static func _mat_atlas() -> StandardMaterial3D:
	if not _mats.has("atlas"):
		var m := StandardMaterial3D.new()
		m.albedo_texture = _texture(TEX_ATLAS)
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.8
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_mats["atlas"] = m
	return _mats["atlas"]


static func _mat_text(col: Color) -> StandardMaterial3D:
	var key: String = "text_" + col.to_html()
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = 0.45
		m.metallic = 0.3 if col.r > col.b * 1.4 else 0.0     # gold letters catch a little sheen
		_mats[key] = m
	return _mats[key]


const GLOW_CODE: String = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform float energy = 1.6;
uniform vec4 tint : source_color = vec4(1.0);
void fragment() {
	ALBEDO = COLOR.rgb * tint.rgb * energy;
}
"""
const GLOW_ATLAS_CODE: String = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform float energy = 1.6;
uniform sampler2D emission_map : source_color, filter_linear_mipmap;
void fragment() {
	ALBEDO = texture(emission_map, UV).rgb * energy;
}
"""


static func _shader(key: String, code: String) -> Shader:
	if not _shaders.has(key):
		var s := Shader.new()
		s.code = code
		_shaders[key] = s
	return _shaders[key]


## The glow materials (`k` = their share of ViceStyle.sign_energy, META_K) at the night set's sign energy: at build and on
## every [F10] pick (LookSwitch.follow).
static func sync_sign_energy() -> void:
	for m: Variant in _mats.values():
		if m is ShaderMaterial and (m as ShaderMaterial).has_meta(META_K):
			(m as ShaderMaterial).set_shader_parameter("energy", ViceStyle.sign_energy * float((m as ShaderMaterial).get_meta(META_K)))


static func _glow_new(shader: Shader, k: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_meta(META_K, k)
	m.set_shader_parameter("energy", ViceStyle.sign_energy * k)
	return m


static func _mat_glow(k: float) -> ShaderMaterial:
	return _mat_glow_tint(Color.WHITE, k)


static func _mat_glow_tint(col: Color, k: float) -> ShaderMaterial:
	var key: String = "glow_%s_%.2f" % [col.to_html(), k]
	if not _mats.has(key):
		var m: ShaderMaterial = _glow_new(_shader("glow", GLOW_CODE), k)
		m.set_shader_parameter("tint", col)
		_mats[key] = m
	return _mats[key]


static func _mat_glow_atlas(k: float) -> ShaderMaterial:
	var key: String = "glow_atlas_%.2f" % k
	if not _mats.has(key):
		var m: ShaderMaterial = _glow_new(_shader("glow_atlas", GLOW_ATLAS_CODE), k)
		m.set_shader_parameter("emission_map", _texture(TEX_ATLAS_E))
		_mats[key] = m
	return _mats[key]


static func _texture(file_name: String) -> Texture2D:
	if not _tex.has(file_name):
		_tex[file_name] = FPTUCampusBuilder.load_texture(file_name)
	return _tex[file_name]


## UV rect (normalised) of an atlas cell.
static func cell_uv(cell: String) -> Rect2:
	var c: Array = ATLAS_CELLS[cell]
	return Rect2(float(c[0]) / ATLAS_PX, float(c[1]) / ATLAS_PX, float(c[2]) / ATLAS_PX, float(c[3]) / ATLAS_PX)


# =====================================================================================================================
# The kit: flat-shaded triangles with vertex colours (and UVs for the atlas), in a landmark's local frame
# =====================================================================================================================
class Kit:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()

	func empty() -> bool:
		return v.is_empty()

	## A triangle a, b, c clockwise seen from its front (Godot's front-face winding); the normal points to the front.
	func tri(a: Vector3, b: Vector3, cc: Vector3, col: Color, ua: Vector2 = Vector2.ZERO, ub: Vector2 = Vector2.ZERO,
			uc: Vector2 = Vector2.ZERO) -> void:
		var nn: Vector3 = (cc - a).cross(b - a)
		if nn.length_squared() < 1e-12:
			return
		nn = nn.normalized()
		v.push_back(a)
		v.push_back(b)
		v.push_back(cc)
		n.push_back(nn)
		n.push_back(nn)
		n.push_back(nn)
		c.push_back(col)
		c.push_back(col)
		c.push_back(col)
		uv.push_back(ua)
		uv.push_back(ub)
		uv.push_back(uc)

	## As tri with a colour per corner (light falling off up a trunk); the normal by winding.
	func tri_c(a: Vector3, b: Vector3, cc: Vector3, ca: Color, cb: Color, ccol: Color) -> void:
		var nn: Vector3 = (cc - a).cross(b - a)
		if nn.length_squared() < 1e-12:
			return
		nn = nn.normalized()
		v.push_back(a)
		v.push_back(b)
		v.push_back(cc)
		n.push_back(nn)
		n.push_back(nn)
		n.push_back(nn)
		c.push_back(ca)
		c.push_back(cb)
		c.push_back(ccol)
		uv.push_back(Vector2.ZERO)
		uv.push_back(Vector2.ZERO)
		uv.push_back(Vector2.ZERO)

	## As tri, turned so that the normal points away from `centre`.
	func tri_out(a: Vector3, b: Vector3, cc: Vector3, col: Color, centre: Vector3) -> void:
		var nn: Vector3 = (cc - a).cross(b - a)
		if nn.dot((a + b + cc) / 3.0 - centre) < 0.0:
			tri(a, cc, b, col)
		else:
			tri(a, b, cc, col)

	## A quad a b c d (in order round its edge), front by winding.
	func quad(a: Vector3, b: Vector3, cc: Vector3, d: Vector3, col: Color) -> void:
		tri(a, b, cc, col)
		tri(a, cc, d, col)

	## A textured quad: corners a (top-left), b (top-right), cc (bottom-right), d (bottom-left) seen from the front,
	## mapped onto the UV rect r.
	func quad_uv(a: Vector3, b: Vector3, cc: Vector3, d: Vector3, r: Rect2, col: Color = Color.WHITE) -> void:
		var ta := r.position
		var tb := Vector2(r.end.x, r.position.y)
		var tc := r.end
		var td := Vector2(r.position.x, r.end.y)
		tri(a, b, cc, col, ta, tb, tc)
		tri(a, cc, d, col, ta, tc, td)

	## A box of `size` centred at `centre`, under transform t.
	func box(t: Transform3D, centre: Vector3, size: Vector3, col: Color) -> void:
		var h: Vector3 = size * 0.5
		var p: Array[Vector3] = []
		for k: int in range(8):
			p.append(t * (centre + Vector3(h.x * (1.0 if k & 1 else -1.0), h.y * (1.0 if k & 2 else -1.0), h.z * (1.0 if k & 4 else -1.0))))
		var cw: Vector3 = t * centre
		for f: Array in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
			tri_out(p[f[0]], p[f[1]], p[f[2]], col, cw)
			tri_out(p[f[0]], p[f[2]], p[f[3]], col, cw)

	## A frustum along +Y of t: bottom radius r0 at base, top radius r1 at base + h; `rot` turns the facets.
	func prism(t: Transform3D, base: Vector3, r0: float, r1: float, h: float, sides: int, col: Color, rot: float = 0.0,
			caps: bool = true, top_col: Color = Color(0, 0, 0, 0)) -> void:
		var lo: Array[Vector3] = []
		var hi: Array[Vector3] = []
		for s: int in range(sides):
			var a: float = TAU * float(s) / float(sides) + rot
			lo.append(t * (base + Vector3(cos(a) * r0, 0.0, sin(a) * r0)))
			hi.append(t * (base + Vector3(cos(a) * r1, h, sin(a) * r1)))
		var cw: Vector3 = t * (base + Vector3(0.0, h * 0.5, 0.0))
		for s: int in range(sides):
			var s1: int = (s + 1) % sides
			if r0 > 0.0001 or r1 > 0.0001:
				tri_out(lo[s], hi[s], hi[s1], col, cw)
				tri_out(lo[s], hi[s1], lo[s1], col, cw)
		if caps:
			var tc: Color = top_col if top_col.a > 0.0 else col
			var cb: Vector3 = t * base
			var ct: Vector3 = t * (base + Vector3(0.0, h, 0.0))
			for s: int in range(sides):
				var s1: int = (s + 1) % sides
				if r0 > 0.0001:
					tri_out(cb, lo[s], lo[s1], col, ct)
				if r1 > 0.0001:
					tri_out(ct, hi[s1], hi[s], tc, cb)

	## A tube of radius r through the points (already in the kit's frame).
	func tube(pts: Array[Vector3], r: float, sides: int, col: Color) -> void:
		var rings: Array = []
		for i: int in range(pts.size()):
			var d: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
			var side: Vector3 = d.cross(Vector3.UP)
			if side.length_squared() < 1e-6:
				side = d.cross(Vector3.RIGHT)
			side = side.normalized()
			var up: Vector3 = side.cross(d).normalized()
			var ring: Array[Vector3] = []
			for s: int in range(sides):
				var a: float = TAU * float(s) / float(sides)
				ring.append(pts[i] + (side * cos(a) + up * sin(a)) * r)
			rings.append(ring)
		for i: int in range(pts.size() - 1):
			var ra: Array[Vector3] = rings[i]
			var rb: Array[Vector3] = rings[i + 1]
			var mid: Vector3 = (pts[i] + pts[i + 1]) * 0.5
			for s: int in range(sides):
				var s1: int = (s + 1) % sides
				tri_out(ra[s], rb[s], rb[s1], col, mid)
				tri_out(ra[s], rb[s1], ra[s1], col, mid)

	## A flat polygon (local xz points) at height y facing up.
	func flat(t: Transform3D, pts: PackedVector2Array, y: float, col: Color) -> void:
		var idx: PackedInt32Array = Geometry2D.triangulate_polygon(pts)
		for i: int in range(0, idx.size(), 3):
			var a: Vector3 = t * Vector3(pts[idx[i]].x, y, pts[idx[i]].y)
			var b: Vector3 = t * Vector3(pts[idx[i + 1]].x, y, pts[idx[i + 1]].y)
			var cc: Vector3 = t * Vector3(pts[idx[i + 2]].x, y, pts[idx[i + 2]].y)
			tri_out(a, b, cc, col, (a + b + cc) / 3.0 - t.basis.y)

	## A flat ellipse (radii rx, rz) at height y facing up.
	func disc(t: Transform3D, centre: Vector3, rx: float, rz: float, sides: int, col: Color) -> void:
		var pts := PackedVector2Array()
		for s: int in range(sides):
			var a: float = TAU * float(s) / float(sides)
			pts.append(Vector2(centre.x + cos(a) * rx, centre.z + sin(a) * rz))
		flat(t, pts, centre.y, col)

	## Both faces of a quad (thin plates: wings, discs, rhombi).
	func plate(a: Vector3, b: Vector3, cc: Vector3, d: Vector3, col: Color) -> void:
		quad(a, b, cc, d, col)
		quad(a, d, cc, b, col)

	func mesh(mat: Material) -> ArrayMesh:
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_TEX_UV] = uv
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		m.surface_set_material(0, mat)
		return m


# =====================================================================================================================
# 1. The diamond gate (vgp_gate, SV7.3)
# =====================================================================================================================
func _build_gate() -> void:
	var g: Variant = md.landmark("vgp_gate")
	if not (g is Array and (g as Array).size() >= 3):
		return
	var p0 := Vector2(float(g[0]), float(g[1]))
	var yaw: float = deg_to_rad(float(g[2]))
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	var right := Vector2(cos(yaw), -sin(yaw))
	var p: Vector2 = p0
	var slide: float = 0.0
	while slide <= GATE_SLIDE_MAX:
		var q: Vector2 = p0 + fwd * slide
		if building_gap(q + right * GATE_HALF_SPAN, 6.0) >= GATE_PYLON_CLEAR and building_gap(q - right * GATE_HALF_SPAN, 6.0) >= GATE_PYLON_CLEAR:
			p = q
			break
		slide += GATE_SLIDE_STEP
	if slide > GATE_SLIDE_MAX:
		slide = 0.0
		push_warning("Landmarks: no clear spot for the gate pylons, built at the key's point")
	elif slide > 0.0:   # a guard: the key (osm_to_mapdata.py) is the gate's spot; it should never need to slide
		push_warning("Landmarks: vgp_gate's pylons stand in a footprint, the gate slid %.0f m; move the key" % slide)
	var f: Node3D = _frame("Gate", p, yaw)
	f.set_meta("gate_slide_m", slide)
	var body := Kit.new()
	var glow := Kit.new()
	for side: float in [-1.0, 1.0]:
		var c := Vector3(side * GATE_HALF_SPAN, 0.0, 0.0)
		_gate_pylon(body, glow, c, int(side > 0.0))
		_gate_beds(body, c, int(side > 0.0) + 7)
		_col_cyl(f, c, GATE_LEG_BASE_R + 0.2, GATE_LEG_TOP_Y + 0.5)
	# the beam between the gem caps: dark, 14 rhombi on each face
	body.box(Transform3D.IDENTITY, Vector3(0.0, GATE_GEM_Y, 0.0), GATE_BEAM, GEM_FRAME)
	var n_r: int = 14
	for face: float in [-1.0, 1.0]:
		var z: float = face * (GATE_BEAM.z * 0.5 + 0.02)
		for k: int in range(n_r):
			var x: float = lerpf(-7.6, 7.6, float(k) / float(n_r - 1))
			var col: Color = GEM_COLOURS[(k + (0 if face < 0.0 else 3)) % GEM_COLOURS.size()]
			var a := Vector3(x, GATE_GEM_Y + 0.6, z)
			var b := Vector3(x + 0.42, GATE_GEM_Y, z)
			var cc := Vector3(x, GATE_GEM_Y - 0.6, z)
			var d := Vector3(x - 0.42, GATE_GEM_Y, z)
			body.plate(a, b, cc, d, col)
			glow.plate(a + Vector3(0, 0, face * 0.02), b + Vector3(0, 0, face * 0.02), cc + Vector3(0, 0, face * 0.02), d + Vector3(0, 0, face * 0.02), col)
	# the name on top of the beam, on both faces, and a plain teal rhombus at its left (never the real logo)
	var top_y: float = GATE_GEM_Y + GATE_BEAM.y * 0.5
	var ty: float = top_y + GATE_TEXT_H * 0.5 + 0.08
	var sq: Basis = Basis.from_scale(Vector3(GATE_TEXT_SQUEEZE, 1.0, 1.0))   # condensed letters: the name fits between the caps
	var tm: TextMesh = _text(f, "TextOut", "VINHOMES GRAND PARK", GATE_TEXT_H, Color("#F4F4F0"),
		Transform3D(sq, Vector3(0.6, ty, 0.12)), VIS_FAR)
	_text(f, "TextIn", "", GATE_TEXT_H, Color("#F4F4F0"),
		Transform3D(Basis(Vector3.UP, PI) * sq, Vector3(-0.6, ty, -0.12)), VIS_FAR, tm)
	var half_w: float = tm.get_aabb().size.x * 0.5 * GATE_TEXT_SQUEEZE if tm.get_aabb().size.x > 0.0 else 7.0
	for face: float in [-1.0, 1.0]:
		var lx: float = (0.6 - half_w - 0.9) * face
		var z: float = face * 0.25
		var a := Vector3(lx, ty + 0.7, z)
		var b := Vector3(lx + 0.55, ty, z)
		var cc := Vector3(lx, ty - 0.7, z)
		var d := Vector3(lx - 0.55, ty, z)
		body.plate(a, b, cc, d, TEAL)
		glow.plate(a, b, cc, d, TEAL)
	body.box(Transform3D.IDENTITY, Vector3(0.0, top_y + 0.05, 0.0), Vector3(17.5, 0.1, 0.9), GEM_FRAME)
	_commit(f, {"body": body, "glow": glow}, VIS_FAR)


## One pylon at c: three curving golden legs and the gem cap.
func _gate_pylon(body: Kit, glow: Kit, c: Vector3, seed_v: int) -> void:
	for k: int in range(3):
		var a: float = TAU * float(k) / 3.0 + PI * 0.5
		var dir := Vector3(cos(a), 0.0, sin(a))
		var p0: Vector3 = c + dir * GATE_LEG_BASE_R
		var p1: Vector3 = c + dir * (GATE_LEG_TOP_R * 1.3) + Vector3(0.0, GATE_LEG_TOP_Y * 0.45, 0.0)
		var p2: Vector3 = c + dir * GATE_LEG_TOP_R + Vector3(0.0, GATE_LEG_TOP_Y, 0.0)
		var pts: Array[Vector3] = []
		for i: int in range(11):
			var t: float = float(i) / 10.0
			pts.append(p0.lerp(p1, t).lerp(p1.lerp(p2, t), t))
		pts.append(c + dir * GATE_LEG_TOP_R * 0.8 + Vector3(0.0, GATE_LEG_TOP_Y + 1.2, 0.0))
		body.tube(pts, GATE_LEG_R, 8, GOLD)
		body.prism(Transform3D.IDENTITY, p0 - Vector3(0, 0.02, 0), GATE_LEG_R * 1.6, GATE_LEG_R * 1.2, 0.3, 8, GOLD.darkened(0.2))
	# the gem: an inverted cone (2.7 m), a girdle (0.8 m), a crown ring and a pyramid top (1.5 m together)
	var sides: int = 8
	var r: float = GATE_GEM_R
	var gb: float = GATE_GEM_Y - 0.4
	var gt: float = GATE_GEM_Y + 0.4
	var apex_lo: Vector3 = c + Vector3(0.0, gb - 2.7, 0.0)
	var apex_hi: Vector3 = c + Vector3(0.0, gt + 1.5, 0.0)
	var lo: Array[Vector3] = []
	var hi: Array[Vector3] = []
	var crown: Array[Vector3] = []
	for s: int in range(sides):
		var a: float = TAU * float(s) / float(sides)
		lo.append(c + Vector3(cos(a) * r, gb, sin(a) * r))
		hi.append(c + Vector3(cos(a) * r, gt, sin(a) * r))
		var a2: float = a + PI / float(sides)
		crown.append(c + Vector3(cos(a2) * r * 0.6, gt + 1.0, sin(a2) * r * 0.6))
	var centre: Vector3 = c + Vector3(0.0, GATE_GEM_Y, 0.0)
	var facets: Array = []
	for s: int in range(sides):
		var s1: int = (s + 1) % sides
		facets.append([apex_lo, lo[s1], lo[s]])
		facets.append([lo[s], lo[s1], hi[s1]])
		facets.append([lo[s], hi[s1], hi[s]])
		facets.append([hi[s], hi[s1], crown[s]])
		facets.append([crown[s], hi[s1], crown[s1]])
		facets.append([crown[s], crown[s1], apex_hi])
	for i: int in range(facets.size()):
		var t: Array = facets[i]
		var col: Color = GEM_COLOURS[(i * 7 + seed_v * 3 + (i / 6)) % GEM_COLOURS.size()]
		var a: Vector3 = t[0]
		var b: Vector3 = t[1]
		var cc: Vector3 = t[2]
		body.tri_out(a, b, cc, GEM_FRAME, centre)
		var m: Vector3 = (a + b + cc) / 3.0
		var nn: Vector3 = (m - centre).normalized()
		var ia: Vector3 = m.lerp(a, 0.8) + nn * 0.03
		var ib: Vector3 = m.lerp(b, 0.8) + nn * 0.03
		var ic: Vector3 = m.lerp(cc, 0.8) + nn * 0.03
		body.tri_out(ia, ib, ic, col, centre)
		glow.tri_out(ia + nn * 0.02, ib + nn * 0.02, ic + nn * 0.02, col, centre)


## Lawn, croton clumps and agave round a pylon's feet.
func _gate_beds(body: Kit, c: Vector3, seed_v: int) -> void:
	body.disc(Transform3D.IDENTITY, c + Vector3(0.0, 0.04, 0.0), 5.2, 3.2, 20, LAWN)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v * 7919
	for k: int in range(14):
		var a: float = TAU * float(k) / 14.0 + rng.randf() * 0.3
		var rr: float = rng.randf_range(2.4, 4.4)
		var p: Vector3 = c + Vector3(cos(a) * rr, 0.04, sin(a) * rr * 0.6)
		if k % 3 == 2:
			for j: int in range(6):
				var b: float = TAU * float(j) / 6.0
				var tip: Vector3 = p + Vector3(cos(b) * 0.55, 0.7, sin(b) * 0.55)
				body.tri(p + Vector3(cos(b + 1.4) * 0.08, 0.0, sin(b + 1.4) * 0.08), tip, p + Vector3(cos(b - 1.4) * 0.08, 0.0, sin(b - 1.4) * 0.08), AGAVE)
				body.tri(p + Vector3(cos(b - 1.4) * 0.08, 0.0, sin(b - 1.4) * 0.08), tip, p + Vector3(cos(b + 1.4) * 0.08, 0.0, sin(b + 1.4) * 0.08), AGAVE)
		else:
			body.prism(Transform3D.IDENTITY, p, 0.45, 0.3, 0.55, 6, CROTON[k % CROTON.size()], rng.randf() * PI)


## Yaw (radians) that turns a frame's -Z onto the map direction d.
static func yaw_of(d: Vector2) -> float:
	return atan2(-d.x, -d.y)


## An upward-facing quad on the local xz rectangle from (x0, z0) to (x1, z1) at height y.
static func up_quad(k: Kit, x0: float, z0: float, x1: float, z1: float, y: float, col: Color) -> void:
	var a := Vector3(x0, y, z0)
	var b := Vector3(x1, y, z0)
	var cc := Vector3(x1, y, z1)
	var d := Vector3(x0, y, z1)
	var below := Vector3((x0 + x1) * 0.5, y - 1.0, (z0 + z1) * 0.5)
	k.tri_out(a, b, cc, col, below)
	k.tri_out(a, cc, d, col, below)


## A box whose -Z face shows the atlas cell `front` and whose other faces show `side` (each face stretched to its cell).
static func atlas_box(k: Kit, t: Transform3D, centre: Vector3, size: Vector3, front: String, side: String) -> void:
	var h: Vector3 = size * 0.5
	var fr: Rect2 = cell_uv(front)
	var sr: Rect2 = cell_uv(side)
	var q: Array[Vector3] = []
	for s: Vector3 in [Vector3(1, 1, -1), Vector3(-1, 1, -1), Vector3(-1, -1, -1), Vector3(1, -1, -1),     # front, seen from -Z
			Vector3(-1, 1, 1), Vector3(1, 1, 1), Vector3(1, -1, 1), Vector3(-1, -1, 1),                     # back, seen from +Z
			Vector3(-1, 1, -1), Vector3(-1, 1, 1), Vector3(-1, -1, 1), Vector3(-1, -1, -1),                 # -X side
			Vector3(1, 1, 1), Vector3(1, 1, -1), Vector3(1, -1, -1), Vector3(1, -1, 1),                     # +X side
			Vector3(1, 1, 1), Vector3(-1, 1, 1), Vector3(-1, 1, -1), Vector3(1, 1, -1)]:                    # top
		q.append(t * (centre + h * s))
	for f: int in range(5):
		k.quad_uv(q[f * 4], q[f * 4 + 1], q[f * 4 + 2], q[f * 4 + 3], fr if f == 0 else sr)


# =====================================================================================================================
# 2. The VinMall front (mall_entrance, SV4): faceted canopy on four columns, the name, the plaza, the poster banners
# =====================================================================================================================
const MALL_CANOPY_W: float = 24.0
const MALL_CANOPY_Y: float = 6.0
const MALL_CANOPY_D: float = 8.0
const MALL_DARK: Color = Color("#3C3F44")
const MALL_TEXT_H: float = 2.4
const MALL_GLOW: float = 0.7          # the mall's night overlays at 0.7 of the sign energy (rs_mall_night stays <= 80)
const MALL_PLAZA: Vector2 = Vector2(40.0, 25.0)
const TILE_A: Color = Color("#D8C9A8")
const TILE_B: Color = Color("#A9A9A4")
const POSTER: Vector2 = Vector2(6.0, 4.0)
const POSTER_X: Array[float] = [-22.0, -15.0, 15.0, 22.0]


func _build_mall() -> void:
	var e: Variant = md.landmark("mall_entrance")
	if not (e is Array and (e as Array).size() >= 3):
		return
	var f: Node3D = _frame("MallFront", Vector2(float(e[0]), float(e[1])), deg_to_rad(float(e[2])))
	# the plaza (mall_plaza: 40 m wide, its usable depth) runs out from the wall, each 1 m column as far as the road's
	# apron allows; the canopy stops a metre short of the shallowest column under it
	var size: Vector2 = MALL_PLAZA
	var mp: Variant = md.landmark("mall_plaza")
	if mp is Array and (mp as Array).size() >= 5:
		size = Vector2(float(mp[3]), float(mp[4]))
	var half: int = int(size.x * 0.5)
	var cols: Array[int] = []
	var probe: Array[int] = []          # the depth at every 2 m edge (x = -half, -half + 2, ..., half)
	for i: int in range(-half, half + 1, 2):
		var dj: int = 0
		while dj < int(size.y) and _plaza_ok(f, float(i), -float(dj) - 1.0):
			dj += 1
		probe.append(dj)
	for i: int in range(-half, half):
		var pe: int = (i + half) / 2
		cols.append(mini(probe[pe], probe[mini(pe + 1, probe.size() - 1)]))
	var under: int = int(size.y)
	for i: int in range(-int(MALL_CANOPY_W * 0.5), int(MALL_CANOPY_W * 0.5)):
		under = mini(under, cols[i + half])
	var dz: float = clampf(float(under) - 1.0, 4.0, MALL_CANOPY_D)
	f.set_meta("plaza_depth_m", float(under))
	f.set_meta("canopy_depth_m", dz)
	var body := Kit.new()
	var atlas := Kit.new()
	var glow := Kit.new()
	var w: float = MALL_CANOPY_W
	var y0: float = MALL_CANOPY_Y
	body.box(Transform3D.IDENTITY, Vector3(0.0, y0 + 0.2, -dz * 0.5), Vector3(w, 0.4, dz), MALL_DARK)
	# the facets: a low pyramid on top of every 2 m cell and a shallower one hanging under it
	var cell: float = 2.0
	var nx: int = int(w / cell)
	var nz: int = int(dz / cell)
	var cz: float = dz / float(nz)
	for i: int in range(nx):
		for j: int in range(nz):
			var x0: float = -w * 0.5 + float(i) * cell
			var z0: float = -float(j) * cz
			var mid := Vector3(x0 + cell * 0.5, 0.0, z0 - cz * 0.5)
			var tone: Color = MALL_DARK.lightened(0.07 * float((i * 2 + j) % 3))
			_pyramid(body, x0, z0, x0 + cell, z0 - cz, y0 + 0.4, mid + Vector3(0.0, y0 + 1.1, 0.0), tone)
			_pyramid(body, x0, z0, x0 + cell, z0 - cz, y0, mid + Vector3(0.0, y0 - 0.5, 0.0), tone.darkened(0.2))
			if (i + j) % 5 == 0:     # a few lit facets on the street face at night
				glow.tri_out(Vector3(x0, y0 + 0.42, z0 - cz), mid + Vector3(0.0, y0 + 1.12, 0.0), Vector3(x0 + cell, y0 + 0.42, z0 - cz),
					Color("#7FE8FF"), mid + Vector3(0.0, y0 + 0.42, 0.0))
	for k: int in range(4):
		var x: float = lerpf(-w * 0.5 + 1.5, w * 0.5 - 1.5, float(k) / 3.0)
		body.prism(Transform3D.IDENTITY, Vector3(x, 0.0, -dz + 0.6), 0.35, 0.35, y0, 10, Color("#D9DCDF"))
		_col_cyl(f, Vector3(x, 0.0, -dz + 0.6), 0.4, y0)
	# glass doors under the canopy
	body.box(Transform3D.IDENTITY, Vector3(0.0, 2.2, -0.12), Vector3(14.0, 4.4, 0.1), Color("#3E6E7E"))
	for k: int in range(8):
		body.box(Transform3D.IDENTITY, Vector3(-7.0 + float(k) * 2.0, 2.2, -0.2), Vector3(0.12, 4.4, 0.06), Color("#C9D1D6"))
	# the name standing on the canopy's street edge
	_text(f, "Text", "VinMall Grand Park", MALL_TEXT_H, Color("#FFFFFF"),
		Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, y0 + 1.25 + MALL_TEXT_H * 0.5, -dz + 0.3)), VIS_MID, null, MALL_GLOW)
	# four poster banners on the wall, two each side of the canopy
	for k: int in range(POSTER_X.size()):
		var x: float = POSTER_X[k]
		var z: float = -0.16
		var y1: float = 0.9
		var y2: float = y1 + POSTER.y
		atlas.quad_uv(Vector3(x + POSTER.x * 0.5, y2, z), Vector3(x - POSTER.x * 0.5, y2, z),
			Vector3(x - POSTER.x * 0.5, y1, z), Vector3(x + POSTER.x * 0.5, y1, z), cell_uv("poster%d" % k))
		body.box(Transform3D.IDENTITY, Vector3(x, (y1 + y2) * 0.5, -0.07), Vector3(POSTER.x + 0.3, POSTER.y + 0.3, 0.1), Color("#E8EAEC"))
	# the plaza: two-tone 1 m tiles
	for i: int in range(-half, half):
		for j: int in range(cols[i + half]):
			up_quad(body, float(i), -float(j), float(i + 1), -float(j + 1), 0.045, TILE_A if (i + j) % 2 == 0 else TILE_B)
	_commit(f, {"body": body, "atlas": atlas, "glow": glow}, VIS_MID, true, MALL_GLOW)


## A four-sided pyramid on the local rectangle (x0, z0)-(x1, z1) at height y with its tip at `tip`.
static func _pyramid(k: Kit, x0: float, z0: float, x1: float, z1: float, y: float, tip: Vector3, col: Color) -> void:
	var p: Array[Vector3] = [Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1)]
	var inner := Vector3((x0 + x1) * 0.5, y, (z0 + z1) * 0.5)
	for s: int in range(4):
		k.tri_out(p[s], p[(s + 1) % 4], tip, col, inner)


func _plaza_ok(f: Node3D, x: float, z: float) -> bool:
	var p: Vector2 = map_point(f, Vector3(x, 0.0, z))
	return road_gap(p, 3.0) >= 0.3 and building_gap(p, 3.0) >= 0.3


# =====================================================================================================================
# 3. Đường D2A (SV13.2): the pinwheel-disc arch over the drive (d2a_arch) and the fake-ivy hoarding on the west side
# =====================================================================================================================
const ARCH_HALF: float = 5.0
const ARCH_H: float = 6.0
const ARCH_POST: Color = Color("#2E2F33")
const PINWHEEL: Array[Color] = [Color("#D7263D"), Color("#2E9E4F"), Color("#F4F4F0")]
const ARCH_DISCS: Array = [[-4.0, 6.9, 1.4, 0.14], [-2.0, 7.9, 1.1, -0.14], [0.0, 6.95, 1.45, 0.14], [2.0, 7.9, 1.1, -0.14],
	[4.0, 6.9, 1.4, 0.14], [0.0, 9.0, 1.0, -0.14]]       # x, centre height, radius, z
const IVY: Color = Color("#4E7A3E")
const IVY_H: float = 2.5
const D2A_WAY: int = 1278461375
const HOARD_COLLIDERS: int = 3
const HOARD_SEARCH_M: float = 6.0


func _build_arch() -> void:
	var sp: Array = _arch_spot()
	if sp.is_empty():
		return
	var p: Vector2 = sp[0]
	var yaw: float = sp[1]
	var slid: float = sp[2]
	var f: Node3D = _frame("D2AArch", p, yaw)
	f.set_meta("slide_m", slid)
	var body := Kit.new()
	for s: float in [-1.0, 1.0]:
		body.box(Transform3D.IDENTITY, Vector3(s * ARCH_HALF, ARCH_H * 0.5, 0.0), Vector3(0.5, ARCH_H, 0.5), ARCH_POST)
		if slid >= 0.0:
			_col_box(f, Vector3(s * ARCH_HALF, ARCH_H * 0.5, 0.0), Vector3(0.6, ARCH_H, 0.6))
	body.box(Transform3D.IDENTITY, Vector3(0.0, ARCH_H - 0.2, 0.0), Vector3(ARCH_HALF * 2.0 + 0.5, 0.4, 0.4), ARCH_POST)
	for i: int in range(ARCH_DISCS.size()):
		var d: Array = ARCH_DISCS[i]
		var c := Vector3(float(d[0]), float(d[1]), float(d[3]))
		_pinwheel(body, c, float(d[2]), i)
		body.box(Transform3D.IDENTITY, Vector3(c.x, (ARCH_H + c.y) * 0.5, c.z * 0.5), Vector3(0.12, c.y - ARCH_H, 0.12), ARCH_POST)
	_commit(f, {"body": body}, VIS_MID)
	_build_hoarding()


## The arch's spot: [map point, yaw, slide m (-1 = no clear spot, built at the key without colliders)] ([] = no key).
func _arch_spot() -> Array:
	var a: Variant = md.landmark("d2a_arch")
	if not (a is Array and (a as Array).size() >= 3):
		return []
	var p := Vector2(float(a[0]), float(a[1]))
	var yaw: float = deg_to_rad(float(a[2]))
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	var right := Vector2(cos(yaw), -sin(yaw))
	for k: int in range(12):        # move away from D2A while a post would stand on a footway or against a wall
		var q: Vector2 = p + fwd * float(k)
		if _post_ok(q + right * ARCH_HALF) and _post_ok(q - right * ARCH_HALF):
			return [q, yaw, float(k)]
	return [p, yaw, -1.0]


func _hoard_ok(q: Vector2) -> bool:
	return road_gap(q, 3.0) >= 0.6 and building_gap(q, 3.0) >= 0.8 and anchor_gap(q) >= ANCHOR_CLEAR_M \
		and cine_gap(q) >= CINE_CLEAR_M


func _post_ok(q: Vector2) -> bool:
	return road_gap(q, 3.0) >= 0.5 and building_gap(q, 3.0) >= 0.6 and anchor_gap(q) >= ANCHOR_CLEAR_M


## A flat disc of radius r facing Z: 12 wedges in red, green and white round a dark hub.
static func _pinwheel(k: Kit, c: Vector3, r: float, seed_v: int) -> void:
	var n: int = 12
	for s: int in range(n):
		var a0: float = TAU * float(s) / float(n) + float(seed_v) * 0.3
		var a1: float = TAU * float(s + 1) / float(n) + float(seed_v) * 0.3
		var col: Color = PINWHEEL[(s + seed_v) % PINWHEEL.size()]
		var p0: Vector3 = c + Vector3(cos(a0) * r, sin(a0) * r, 0.0)
		var p1: Vector3 = c + Vector3(cos(a1) * r, sin(a1) * r, 0.0)
		var h0: Vector3 = c + Vector3(cos(a0) * r * 0.18, sin(a0) * r * 0.18, 0.0)
		var h1: Vector3 = c + Vector3(cos(a1) * r * 0.18, sin(a1) * r * 0.18, 0.0)
		k.plate(h0, p0, p1, h1, col)
		k.tri(c, h0, h1, ARCH_POST)
		k.tri(c, h1, h0, ARCH_POST)


## The 2.5 m fake-ivy hoarding behind the west footway of the two-way D2A piece (SV13.2), broken wherever a road,
## footway, building, story marker or cinematic stage comes close. Colliders on the longest straight pieces only.
func _build_hoarding() -> void:
	var way: Dictionary = {}
	for r: Dictionary in md.roads():
		if int(r.get("id", 0)) == D2A_WAY:
			way = r
	if way.is_empty():
		return
	var pts: PackedVector2Array = MapData.poly(way.get("points", []))
	var mall: Variant = md.landmark("mall_entrance")
	var mall_p: Vector2 = Vector2(float(mall[0]), float(mall[1])) if mall is Array else pts[0]
	var off: float = float(way.get("width", 9.0)) * 0.5 + float(way.get("walk", 3.0)) + KERB_W + 0.8
	var step: float = 2.0
	var runs: Array = []        # each: Array of map points on one road segment, all clear
	for i: int in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var dir: Vector2 = (b - a).normalized()
		var nrm := Vector2(-dir.y, dir.x)
		if nrm.dot(mall_p - a) > 0.0:
			nrm = -nrm               # away from the mall: the west side
		var segl: float = a.distance_to(b)
		var cur: Array = []
		var last: float = -1.0
		var t: float = 1.0
		while t <= segl - 1.0:
			var got: float = -1.0
			var o: float = off
			while o <= off + HOARD_SEARCH_M:     # the first clear line behind the footways and service lanes
				if _hoard_ok(a + dir * t + nrm * o):
					got = o
					break
				o += 0.5
			if got >= 0.0 and (last < 0.0 or absf(got - last) <= 1.0):
				cur.append(a + dir * t + nrm * got)
			else:
				if cur.size() >= 3:
					runs.append(cur)
				cur = [a + dir * t + nrm * got] if got >= 0.0 else []
			last = got
			t += step
		if cur.size() >= 3:
			runs.append(cur)
	if runs.is_empty():
		return
	var f: Node3D = _frame("D2AHoarding", Vector2.ZERO, 0.0)
	var body := Kit.new()
	runs.sort_custom(func(x: Array, y: Array) -> bool: return x.size() > y.size())
	var metres: float = 0.0
	var boxes: int = 0
	for ri: int in range(runs.size()):
		var run: Array = runs[ri]
		for i: int in range(run.size() - 1):
			var p0: Vector2 = run[i]
			var p1: Vector2 = run[i + 1]
			var col: Color = IVY.darkened(0.1 * float(i % 3)).lightened(0.06 * float((i * 7) % 2))
			body.quad(Vector3(p0.x, 0.0, p0.y), Vector3(p0.x, IVY_H, p0.y), Vector3(p1.x, IVY_H, p1.y), Vector3(p1.x, 0.0, p1.y), col)
			for leaf: int in range(3):       # a few leaf clumps so the top edge is not ruler-straight
				var q: Vector2 = p0.lerp(p1, (float(leaf) + 0.5) / 3.0)
				body.prism(Transform3D.IDENTITY, Vector3(q.x, IVY_H - 0.15, q.y), 0.28, 0.12, 0.35, 5, col.lightened(0.08), float(i + leaf))
			metres += p0.distance_to(p1)
		var s0: Vector2 = run[0]
		var s1: Vector2 = run[run.size() - 1]
		var dd: Vector2 = s1 - s0
		var straight: bool = true
		for q: Vector2 in run:
			straight = straight and q.distance_to(Geometry2D.get_closest_point_to_segment(q, s0, s1)) <= 0.25
		if boxes < HOARD_COLLIDERS and straight and dd.length() >= 6.0:
			boxes += 1
			var mid: Vector2 = (s0 + s1) * 0.5
			_col_box(f, Vector3(mid.x, IVY_H * 0.5, mid.y), Vector3(0.3, IVY_H, dd.length()), yaw_of(dd.normalized()))
	f.set_meta("runs", runs.size())
	f.set_meta("metres", metres)
	_commit(f, {"body": body}, VIS_NEAR, false)


# =====================================================================================================================
# 4. The "Glory Heights" estate sign on Đường N2 (glory_sign, SV13.2): gold letters on a rough rock wall, pink flowers
# =====================================================================================================================
const GLORY_WALL: Vector3 = Vector3(8.0, 1.6, 1.0)


func _build_glory() -> void:
	var g: Variant = md.landmark("glory_sign")
	if not (g is Array and (g as Array).size() >= 3):
		return
	var f: Node3D = _frame("GlorySign", Vector2(float(g[0]), float(g[1])), deg_to_rad(float(g[2])))
	var body := Kit.new()
	var atlas := Kit.new()
	var size: Vector3 = GLORY_WALL
	atlas_box(atlas, Transform3D.IDENTITY, Vector3(0.0, size.y * 0.5, 0.0), size, "glory", "rock")
	# boulders at the ends and along the top so the wall does not read as a box
	var rng := RandomNumberGenerator.new()
	rng.seed = 4401
	for k: int in range(9):
		var x: float = lerpf(-size.x * 0.5 - 0.2, size.x * 0.5 + 0.2, float(k) / 8.0)
		var end: bool = k == 0 or k == 8
		var y: float = 0.0 if end else size.y - 0.12
		body.prism(Transform3D.IDENTITY, Vector3(x, y, rng.randf_range(0.0, 0.3)), rng.randf_range(0.4, 0.6),
			rng.randf_range(0.12, 0.3), 1.9 if end else rng.randf_range(0.2, 0.45), 5, Color("#8C8478").darkened(rng.randf() * 0.25), rng.randf() * PI)
	# the bed in front: soil, leaves and pink flowers
	body.disc(Transform3D.IDENTITY, Vector3(0.0, 0.05, -1.25), size.x * 0.6, 0.8, 18, Color("#5A4636"))
	for k: int in range(44):
		var p := Vector3(rng.randf_range(-4.4, 4.4), 0.05, -1.25 + rng.randf_range(-0.55, 0.55))
		var pink: bool = k % 3 != 0
		body.prism(Transform3D.IDENTITY, p, 0.22, 0.12, rng.randf_range(0.25, 0.45), 5,
			Color("#E85A9A") if pink else Color("#3E7030"), rng.randf() * PI)
	_col_box(f, Vector3(0.0, size.y * 0.5, 0.0), size)
	_commit(f, {"body": body, "atlas": atlas}, VIS_NEAR, false)


## The open outer ring of the water body or area with OSM id `id` (empty when absent).
func _ring_of(id: int, water: bool) -> PackedVector2Array:
	for d: Dictionary in (md.water() if water else md.areas()):
		if int(d.get("id", 0)) == id:
			var ring: PackedVector2Array = MapData.poly(d.get("outer", []))
			if ring.size() >= 2 and ring[0].is_equal_approx(ring[ring.size() - 1]):
				ring.remove_at(ring.size() - 1)
			return ring
	return PackedVector2Array()


static func _centroid(ring: PackedVector2Array) -> Vector2:
	var a: float = 0.0
	var c := Vector2.ZERO
	for i: int in range(ring.size()):
		var p: Vector2 = ring[i]
		var q: Vector2 = ring[(i + 1) % ring.size()]
		var w: float = p.x * q.y - q.x * p.y
		a += w
		c += (p + q) * w
	if absf(a) < 1e-6:
		return ring[0] if ring.size() > 0 else Vector2.ZERO
	return c / (3.0 * a)


## The ring offset outward by `d` m (vertex normals, mitre clamped to 2 d); the ring may wind either way.
static func _offset_ring(ring: PackedVector2Array, d: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n: int = ring.size()
	var sgn: float = 1.0 if Geometry2D.is_polygon_clockwise(ring) else -1.0
	for i: int in range(n):
		var a: Vector2 = ring[(i - 1 + n) % n]
		var b: Vector2 = ring[i]
		var c: Vector2 = ring[(i + 1) % n]
		var n0: Vector2 = (b - a).normalized().orthogonal() * sgn
		var n1: Vector2 = (c - b).normalized().orthogonal() * sgn
		var m: Vector2 = (n0 + n1).normalized()
		var k: float = clampf(1.0 / maxf(m.dot(n1), 0.01), 1.0, 2.0)
		out.append(b - m * d * k)
	return out


## A point of the ring offset `d` m outward, walking the perimeter at arc length s.
static func _along_ring(ring: PackedVector2Array, s: float) -> Array:
	var total: float = 0.0
	var n: int = ring.size()
	for i: int in range(n):
		total += ring[i].distance_to(ring[(i + 1) % n])
	var t: float = fposmod(s, total)
	for i: int in range(n):
		var a: Vector2 = ring[i]
		var b: Vector2 = ring[(i + 1) % n]
		var l: float = a.distance_to(b)
		if t <= l:
			return [a.lerp(b, t / maxf(l, 0.001)), (b - a).normalized()]
		t -= l
	return [ring[0], Vector2.RIGHT]


static func _perimeter(ring: PackedVector2Array) -> float:
	var total: float = 0.0
	for i: int in range(ring.size()):
		total += ring[i].distance_to(ring[(i + 1) % ring.size()])
	return total


## A cone of water from radius r0 at `base` to r1 at base + h, UV.y 0 at the base and 1 at the top (`down` flips it).
static func _water_cone(k: Kit, base: Vector3, r0: float, r1: float, h: float, sides: int, down: bool = false) -> void:
	for s: int in range(sides):
		var a0: float = TAU * float(s) / float(sides)
		var a1: float = TAU * float(s + 1) / float(sides)
		var u0: float = float(s) / float(sides)
		var u1: float = float(s + 1) / float(sides)
		var p00: Vector3 = base + Vector3(cos(a0) * r0, 0.0, sin(a0) * r0)
		var p10: Vector3 = base + Vector3(cos(a1) * r0, 0.0, sin(a1) * r0)
		var p01: Vector3 = base + Vector3(cos(a0) * r1, h, sin(a0) * r1)
		var p11: Vector3 = base + Vector3(cos(a1) * r1, h, sin(a1) * r1)
		var v0: float = 1.0 if down else 0.0
		var v1: float = 0.0 if down else 1.0
		k.tri(p00, p01, p11, Color.WHITE, Vector2(u0, v0), Vector2(u0, v1), Vector2(u1, v1))
		k.tri(p00, p11, p10, Color.WHITE, Vector2(u0, v0), Vector2(u1, v1), Vector2(u1, v0))


const WATER_CODE: String = """shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 tint : source_color = vec4(0.86, 0.94, 1.0, 0.6);
void vertex() {
	VERTEX.x += sin(TIME * 3.1 + VERTEX.y * 1.7) * 0.04 * UV.y;
	VERTEX.z += cos(TIME * 2.7 + VERTEX.y * 1.3) * 0.04 * UV.y;
}
void fragment() {
	float streak = fract(UV.y * 5.0 - TIME * 1.4 + sin(UV.x * 37.0) * 0.3);
	float a = tint.a * (0.45 + 0.55 * smoothstep(0.15, 0.6, streak)) * (1.0 - 0.55 * UV.y);
	ALBEDO = tint.rgb;
	ALPHA = clamp(a, 0.0, 1.0);
}
"""


static func _mat_water() -> ShaderMaterial:
	if not _mats.has("water"):
		var m := ShaderMaterial.new()
		m.shader = _shader("water", WATER_CODE)
		_mats["water"] = m
	return _mats["water"]


# =====================================================================================================================
# 5. Golden Eagle (golden_eagle, SV2): the white column on its plinth in the lake, the gold eagle, eight jets, the name
#    at the south edge, 100 date palms on the banks with night uplights
# =====================================================================================================================
const EAGLE_WATER: int = 1503809268
const EAGLE_PLINTH_ID: int = 1503809270      # the tiny mapped "building" in the lake: the statue's plinth
const EAGLE_PLINTH_H: float = 7.6
const EAGLE_COLUMN_H: float = 3.0         # the eagle tops out at about 15 m (SV5.3: 12-15 m); the drum must hide the 7.2 m mapped box
const EAGLE_GOLD: Color = Color("#D4A537")
const EAGLE_JETS: int = 8
const EAGLE_JET_R: float = 6.5
const EAGLE_PALMS: int = 100
const EAGLE_TEXT_H: float = 1.0
const EAGLE_VIEW_COS: float = 0.766        # cos 40 degrees
const STONE: Color = Color("#C9C2B5")


func _build_eagle() -> void:
	var g: Variant = md.landmark("golden_eagle")
	if not (g is Array and (g as Array).size() >= 2):
		return
	var water: PackedVector2Array = _ring_of(EAGLE_WATER, true)
	var p: Vector2 = _eagle_spot(g)
	var f: Node3D = _frame("GoldenEagle", p, 0.0)
	var body := Kit.new()
	var glow := Kit.new()
	var wet := Kit.new()
	var y0: float = WATER_Y
	body.prism(Transform3D.IDENTITY, Vector3(0, y0, 0), 3.2, 3.2, 0.6 - y0, 8, STONE.darkened(0.1), PI / 8.0)
	body.prism(Transform3D.IDENTITY, Vector3(0, 0.6, 0), 2.3, 2.05, EAGLE_PLINTH_H - 0.6, 8, STONE, PI / 8.0)
	body.prism(Transform3D.IDENTITY, Vector3(0, EAGLE_PLINTH_H, 0), 2.5, 2.5, 0.35, 8, STONE.lightened(0.1), PI / 8.0)
	var cy: float = EAGLE_PLINTH_H + 0.35
	body.prism(Transform3D.IDENTITY, Vector3(0, cy, 0), 1.0, 0.8, EAGLE_COLUMN_H, 16, Color("#F2F1EC"))
	for k: int in range(6):             # flutes as thin raised ribs
		var a: float = TAU * float(k) / 6.0
		body.box(Transform3D(Basis(Vector3.UP, -a), Vector3.ZERO), Vector3(0.88, cy + EAGLE_COLUMN_H * 0.5, 0.0), Vector3(0.12, EAGLE_COLUMN_H - 0.6, 0.16), Color("#E4E2DA"))
	var top: float = cy + EAGLE_COLUMN_H
	body.prism(Transform3D.IDENTITY, Vector3(0, top, 0), 1.0, 1.35, 0.6, 16, EAGLE_GOLD.darkened(0.15))
	body.prism(Transform3D.IDENTITY, Vector3(0, top + 0.6, 0), 1.35, 1.35, 0.25, 16, EAGLE_GOLD)
	_eagle(body, glow, Vector3(0, top + 0.85, 0))
	# the jets round the column: shader water by day, gold light cones by night
	var jets: int = 0
	for k: int in range(EAGLE_JETS):
		var a: float = TAU * float(k) / float(EAGLE_JETS) + PI / 8.0
		var c := Vector3(cos(a) * EAGLE_JET_R, y0, sin(a) * EAGLE_JET_R)
		if water.size() >= 3 and not Geometry2D.is_point_in_polygon(p + Vector2(c.x, c.z), water):
			continue
		var h: float = 4.5 if k % 2 == 0 else 6.5
		_water_cone(wet, c, 0.35, 0.08, h, 8)
		_water_cone(wet, c + Vector3(0, h * 0.6, 0), 0.15, 0.9, h * 0.4, 8, true)
		glow.prism(Transform3D.IDENTITY, c, 0.5, 0.12, h, 8, EAGLE_GOLD.darkened(0.55), 0.0, false)
		jets += 1
	f.set_meta("jets", jets)
	_col_cyl(f, Vector3(0, y0, 0), 3.2, EAGLE_PLINTH_H + 0.35 - y0)
	_commit(f, {"body": body, "glow": glow, "water": wet}, VIS_FAR)
	var view: Vector2 = _eagle_text(p, water)
	_eagle_palms(p, water, view)


## The column's map point: the mapped plinth's centroid when it is there (it hides inside ours), else the key.
func _eagle_spot(g: Array) -> Vector2:
	for b: Array in _blds:
		if int(b[2]) == EAGLE_PLINTH_ID:
			return _centroid(b[0])
	return Vector2(float(g[0]), float(g[1]))


## The eagle: a gold body, head and beak, two raised wings (5 m span) and a tail, facing -Z.
static func _eagle(body: Kit, glow: Kit, c: Vector3) -> void:
	var gold: Color = EAGLE_GOLD
	var t := Transform3D(Basis(Vector3.RIGHT, -0.35), c)       # leaning forward
	for k2: Kit in [body, glow]:
		var col: Color = gold if k2 == body else gold.darkened(0.6)
		k2.prism(t, Vector3(0, 0, 0), 0.55, 0.75, 1.3, 8, col)
		k2.prism(t, Vector3(0, 1.3, 0), 0.75, 0.42, 0.9, 8, col)
		k2.prism(t, Vector3(0, 2.2, -0.15), 0.42, 0.3, 0.55, 8, col)
		for s: float in [-1.0, 1.0]:
			var root := Vector3(s * 0.6, 1.6, 0.1)
			var tip := Vector3(s * 2.5, 3.2, 0.6)      # a 5 m span (brief)
			var mid := Vector3(s * 1.6, 2.0, 0.9)
			var low := Vector3(s * 2.1, 1.7, 0.7)
			k2.plate(t * root, t * tip, t * low, t * (root + Vector3(0, -0.6, 0.2)), col)
			k2.plate(t * root, t * mid, t * tip, t * (root + Vector3(0, 0.2, 0.3)), col.lightened(0.08) if k2 == body else col)
		k2.plate(t * Vector3(-0.4, 0.2, 0.5), t * Vector3(0.4, 0.2, 0.5), t * Vector3(0.7, -0.4, 1.6), t * Vector3(-0.7, -0.4, 1.6), col)
	# the beak
	body.prism(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), c + Vector3(0, 2.6, -0.9)), Vector3.ZERO, 0.14, 0.0, 0.45, 4, Color("#B8862A"))


## Puts the name on the first clear bank south of the column; returns the bearing to it (zero when none).
func _eagle_text(p: Vector2, water: PackedVector2Array) -> Vector2:
	var bk: Array = _eagle_bank(p, water)
	if bk.is_empty():
		return Vector2.ZERO
	var q: Vector2 = bk[0]
	var d: Vector2 = bk[1]
	var f: Node3D = _frame("EagleName", q, yaw_of(-d))         # the frame's -Z looks back at the column
	f.set_meta("bearing_deg", bk[2])
	var body := Kit.new()
	body.box(Transform3D.IDENTITY, Vector3(0, 0.3, 0), Vector3(8.4, 0.6, 0.7), STONE)
	_text(f, "Text", "GOLDEN EAGLE", EAGLE_TEXT_H, EAGLE_GOLD, Transform3D(Basis.IDENTITY, Vector3(0, 0.6 + EAGLE_TEXT_H * 0.55, 0.0)), VIS_NEAR)
	_commit(f, {"body": body}, VIS_NEAR, false)
	return d


## The first clear bank south of the column (0, +-25, +-50, +-80 degrees): [map point, bearing, degrees] ([] = none).
func _eagle_bank(p: Vector2, water: PackedVector2Array) -> Array:
	if water.size() < 3:
		return []
	for deg: float in [0.0, 25.0, -25.0, 50.0, -50.0, 80.0, -80.0]:
		var d := Vector2(sin(deg_to_rad(deg)), cos(deg_to_rad(deg)))      # +z is south
		var t: float = 2.0
		while t < 70.0 and Geometry2D.is_point_in_polygon(p + d * t, water):
			t += 0.5
		if t >= 70.0:
			continue
		var q: Vector2 = p + d * (t + 2.0)
		var side := Vector2(d.y, -d.x)
		if road_gap(q, 3.0) < 0.5 or building_gap(q, 3.0) < 1.0 or road_gap(q + side * 4.0, 3.0) < 0.5 or road_gap(q - side * 4.0, 3.0) < 0.5:
			continue
		return [q, d, deg]
	return []


## The grove keeps 14 m round the column and a 80-degree view lane open toward the name, so the column shows.
func _eagle_palms(p: Vector2, water: PackedVector2Array, view: Vector2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2207
	var placed: Array[Vector2] = []
	var tries: int = 0
	while placed.size() < EAGLE_PALMS and tries < EAGLE_PALMS * 12:
		tries += 1
		var a: float = rng.randf() * TAU
		var r: float = sqrt(rng.randf_range(196.0, 2025.0))     # 14 to 45 m, even over the area
		var q: Vector2 = p + Vector2(cos(a), sin(a)) * r
		if view != Vector2.ZERO and Vector2(cos(a), sin(a)).dot(view) > EAGLE_VIEW_COS:
			continue
		if water.size() >= 3 and Geometry2D.is_point_in_polygon(q, water):
			continue
		if road_gap(q, 3.0) < 1.0 or building_gap(q, 3.0) < 2.0 or cine_gap(q) < CINE_CLEAR_M or anchor_gap(q) < 3.0:
			continue
		var near: bool = false
		for o: Vector2 in placed:
			if o.distance_squared_to(q) < 9.0:
				near = true
				break
		if not near:
			placed.append(q)
	_palm_grove("EaglePalms", placed, 2207, VIS_MID, true)


## Date palms at map points (three heights, one MultiMesh each) with, when `lights`, a gold uplight up each trunk.
func _palm_grove(node_name: String, pts: Array[Vector2], seed_v: int, range_m: float, lights: bool) -> void:
	if pts.is_empty():
		return
	var f: Node3D = _frame(node_name, Vector2.ZERO, 0.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var xf: Array = []
	var glow := Kit.new()
	for q: Vector2 in pts:
		var s: float = rng.randf_range(0.85, 1.15)      # one mesh, heights 6 to 8 m by scale (one draw per grove)
		var h: float = 7.0 * s
		xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), Vector3(q.x, GROUND_Y, q.y)))
		if lights:
			var base := Vector3(q.x, 0.02, q.y)
			for a: float in [0.0, PI * 0.5]:
				var sv := Vector3(cos(a), 0.0, sin(a)) * 0.7
				glow.tri_c(base - sv, base + Vector3(0, h * 0.65, 0) - sv * 0.2, base + Vector3(0, h * 0.65, 0) + sv * 0.2,
					Color("#FFC860").darkened(0.35), Color.BLACK, Color.BLACK)
				glow.tri_c(base - sv, base + Vector3(0, h * 0.65, 0) + sv * 0.2, base + sv, Color("#FFC860").darkened(0.35), Color.BLACK,
					Color("#FFC860").darkened(0.35))
	var mmi: MultiMeshInstance3D = CityProps.multimesh(f, CityProps.date_palm_mesh(7.0), xf, range_m)
	mmi.name = "Palms"
	if pts.size() > 4:       # a grove: its shadows would cost a draw per cascade for little
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sh: Node = mmi.get_node_or_null("Shadow")     # CityProps' shadow-only child (ranges over 120 m)
		if sh != null:
			mmi.remove_child(sh)
			sh.free()
	f.set_meta("count", pts.size())
	_commit(f, {"glow": glow}, range_m)


# =====================================================================================================================
# 6. The Oasis (oasis_pool, oasis_sign, SV3.2): the pool deck, the fountain tower, two thatched kiosks, 12 palms, the
#    stone sign at the N2 corner
# =====================================================================================================================
const OASIS_POOL: int = 1237946034
const OASIS_DECK_W: float = 3.0
const OASIS_DECK: Color = Color("#F2EFE6")
const OASIS_TOWER_H: float = 10.0
const OASIS_PALMS: int = 12
const THATCH: Color = Color("#A07A42")
const WOOD: Color = Color("#6B4A2E")
const SAND: Color = Color("#D8C9B0")


func _build_oasis() -> void:
	var ring: PackedVector2Array = _ring_of(OASIS_POOL, false)
	if ring.size() < 3:
		return
	var c: Vector2 = _centroid(ring)
	if not Geometry2D.is_point_in_polygon(c, ring):
		var lp: Variant = md.landmark("oasis_pool")
		c = Vector2(float(lp[0]), float(lp[1])) if lp is Array else ring[0]
	var f: Node3D = _frame("Oasis", Vector2.ZERO, 0.0)
	var body := Kit.new()
	var wet := Kit.new()
	var glow := Kit.new()
	# the deck: a 3 m strip round the water (outward offset; flipped when the winding said otherwise)
	var outer: PackedVector2Array = _offset_ring(ring, OASIS_DECK_W)
	if Geometry2D.is_point_in_polygon(outer[0], ring):
		outer = _offset_ring(ring, -OASIS_DECK_W)
	for i: int in range(ring.size()):
		var j: int = (i + 1) % ring.size()
		var a := Vector3(ring[i].x, 0.07, ring[i].y)
		var b := Vector3(ring[j].x, 0.07, ring[j].y)
		var bo := Vector3(outer[j].x, 0.07, outer[j].y)
		var ao := Vector3(outer[i].x, 0.07, outer[i].y)
		var below := (a + b + ao + bo) * 0.25 - Vector3(0, 1, 0)
		body.tri_out(a, b, bo, OASIS_DECK, below)
		body.tri_out(a, bo, ao, OASIS_DECK, below)
		body.tri_out(a, b, b + Vector3(0, 0.18, 0), OASIS_DECK.lightened(0.15), Vector3(c.x, 0.0, c.y))      # the coping
		body.tri_out(a, b + Vector3(0, 0.18, 0), a + Vector3(0, 0.18, 0), OASIS_DECK.lightened(0.15), Vector3(c.x, 0.0, c.y))
	# the fountain tower: three basins up a 10 m stem, water falling from each lip
	var t := Transform3D(Basis.IDENTITY, Vector3(c.x, 0.0, c.y))
	body.prism(t, Vector3(0, 0.0, 0), 2.6, 2.6, 0.7, 16, SAND)
	body.prism(t, Vector3(0, 0.0, 0), 0.45, 0.35, OASIS_TOWER_H - 0.8, 10, SAND.lightened(0.1))
	for lvl: Array in [[3.8, 1.9], [6.6, 1.3], [8.8, 0.8]]:
		var y: float = float(lvl[0])
		var r: float = float(lvl[1])
		body.prism(t, Vector3(0, y - 0.4, 0), r * 0.35, r, 0.4, 16, SAND)
		_water_cone(wet, Vector3(c.x, y - 0.05, c.y), r + 0.05, r + 0.35, -(y - 0.75), 16, false)
		glow.prism(t, Vector3(0, y - 0.38, 0), r * 0.4, r * 0.98, 0.02, 16, Color("#2C7FA8"), 0.0, false)
	body.prism(t, Vector3(0, OASIS_TOWER_H - 0.8, 0), 0.5, 0.0, 0.8, 10, Color("#E0B43C"))
	_water_cone(wet, Vector3(c.x, OASIS_TOWER_H - 0.4, c.y), 0.08, 0.5, 1.2, 8)
	_commit(f, {"body": body, "water": wet, "glow": glow}, VIS_MID)
	# kiosks and palms outside the deck
	var per: float = _perimeter(outer)
	var kiosks: int = 0
	var first := Vector2(INF, INF)
	for k: int in range(24):         # two kiosks apart from each other, wherever the paths leave room
		if kiosks >= 2:
			break
		var at: Array = _along_ring(outer, per * (0.1 + float(k) / 24.0))
		var away: Vector2 = ((at[0] as Vector2) - c).normalized()
		for d: float in [3.5, 5.5, 7.5, 9.5]:
			var q: Vector2 = (at[0] as Vector2) + away * d
			if building_gap(q, 4.0) >= 3.0 and road_gap(q, 4.0) >= 1.6 and cine_gap(q) >= CINE_CLEAR_M and anchor_gap(q) >= 4.0 \
					and not Geometry2D.is_point_in_polygon(q, outer) and q.distance_to(first) >= 20.0:
				_kiosk(f, q, yaw_of(-away), kiosks)
				first = q
				kiosks += 1
				break
	f.set_meta("kiosks", kiosks)
	var palms: Array[Vector2] = []
	for k: int in range(OASIS_PALMS * 4):
		if palms.size() >= OASIS_PALMS:
			break
		var at2: Array = _along_ring(outer, per * float(k) / float(OASIS_PALMS * 4) + 1.0)
		for d2: float in [1.2, 2.5]:
			var q2: Vector2 = (at2[0] as Vector2) + ((at2[0] as Vector2) - c).normalized() * d2
			if building_gap(q2, 3.0) >= 1.2 and road_gap(q2, 3.0) >= 0.3 and not Geometry2D.is_point_in_polygon(q2, outer):
				var far: bool = true
				for o: Vector2 in palms:
					far = far and o.distance_to(q2) >= per / float(OASIS_PALMS) * 0.6
				if far:
					palms.append(q2)
				break
	_palm_grove("OasisPalms", palms, 3301, VIS_MID, false)
	_oasis_sign()


## A thatched kiosk: four posts, a counter and a steep straw cone, its counter facing -Z of the frame.
func _kiosk(parent: Node3D, q: Vector2, yaw: float, idx: int) -> void:
	var b := Kit.new()
	var t := Transform3D(Basis(Vector3.UP, yaw), Vector3(q.x, 0.0, q.y))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.box(t, Vector3(sx * 1.3, 1.25, sz * 1.3), Vector3(0.16, 2.5, 0.16), WOOD)
	b.box(t, Vector3(0, 0.55, -1.2), Vector3(2.8, 1.1, 0.5), WOOD.lightened(0.2))
	b.box(t, Vector3(0, 1.12, -1.25), Vector3(3.0, 0.06, 0.7), Color("#D9C29A"))
	b.prism(t, Vector3(0, 2.45, 0), 2.4, 0.05, 1.9, 10, THATCH, 0.3)
	b.prism(t, Vector3(0, 2.3, 0), 2.45, 2.4, 0.18, 10, THATCH.darkened(0.2), 0.3)
	var n := Node3D.new()
	n.name = "Kiosk%d" % idx
	parent.add_child(n)
	_commit(n, {"body": b}, VIS_NEAR, false)


func _oasis_sign() -> void:
	var s: Variant = md.landmark("oasis_sign")
	if not (s is Array and (s as Array).size() >= 2):
		return
	var p := Vector2(float(s[0]), float(s[1]))
	var rd: Dictionary = nearest_road(p)
	var yaw: float = yaw_of(((rd["point"] as Vector2) - p).normalized()) if not rd.is_empty() else 0.0
	var f: Node3D = _frame("OasisSign", p, yaw)
	var body := Kit.new()
	body.box(Transform3D.IDENTITY, Vector3(0, 0.75, 0), Vector3(7.0, 1.5, 0.8), SAND)
	body.box(Transform3D.IDENTITY, Vector3(0, 1.56, 0), Vector3(7.3, 0.12, 0.95), SAND.lightened(0.15))
	var rng := RandomNumberGenerator.new()
	rng.seed = 6604
	for k: int in range(16):
		var q := Vector3(rng.randf_range(-3.3, 3.3), 0.03, rng.randf_range(-1.6, -0.6))
		body.prism(Transform3D.IDENTITY, q, 0.3, 0.12, rng.randf_range(0.35, 0.6), 5, CROTON[k % CROTON.size()], rng.randf() * PI)
	_text(f, "Text", "The Oasis", 0.75, Color("#6B4A1E"), Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.78, -0.42)), VIS_NEAR)
	_col_box(f, Vector3(0, 0.8, 0), Vector3(7.3, 1.6, 0.95))
	_commit(f, {"body": body}, VIS_NEAR, false)


# =====================================================================================================================
# 7. The VèoBus depot (the mapped depot area, SV3.1): eight buses in 60-degree bays under a green shelter, the office,
#    the hedge and fence round the yard with the gate at the bus stop
# =====================================================================================================================
const DEPOT_AREA: int = 1223412806
const DEPOT_BUSES: int = 8
const BUS_HALF: Vector2 = Vector2(1.35, 4.4)       # half width, half length
const BUS_PITCH: float = 4.4
const DEPOT_GREEN: Color = Color("#4E9A3A")
const HEDGE: Color = Color("#3F6B35")


func _build_depot() -> void:
	var ring: PackedVector2Array = _ring_of(DEPOT_AREA, false)
	if ring.size() < 3:
		return
	var stop := Vector2(INF, INF)
	var cen: Vector2 = _centroid(ring)
	for p: Dictionary in md.pois():
		var q := Vector2(float(p.get("x", 0.0)), float(p.get("z", 0.0)))
		if String(p.get("kind", "")) == "bus_stop" and q.distance_to(cen) < stop.distance_to(cen) and q.distance_to(cen) < 60.0:
			stop = q
	# the frame: +X along the longest edge, origin at the middle of the clear part of the yard
	var best: int = 0
	for i: int in range(ring.size()):
		if ring[i].distance_to(ring[(i + 1) % ring.size()]) > ring[best].distance_to(ring[(best + 1) % ring.size()]):
			best = i
	var ex: Vector2 = (ring[(best + 1) % ring.size()] - ring[best]).normalized()
	var yaw: float = atan2(-ex.y, ex.x)
	var r := Rect2(ring[0], Vector2.ZERO)
	for q: Vector2 in ring:
		r = r.expand(q)
	var acc := Vector2.ZERO
	var cnt: int = 0
	var x: float = r.position.x
	while x <= r.end.x:
		var z: float = r.position.y
		while z <= r.end.y:
			var q := Vector2(x, z)
			if Geometry2D.is_point_in_polygon(q, ring) and road_gap(q, 4.0) >= 3.0 and building_gap(q, 4.0) >= 3.0:
				acc += q
				cnt += 1
			z += 3.0
		x += 3.0
	if cnt == 0:
		return
	if cine_gap(acc / float(cnt)) < CINE_CLEAR_M + 60.0:
		return
	var f: Node3D = _frame("Depot", acc / float(cnt), yaw)
	# the bus row: the row line (local z) with the most clear bays, eight bays nearest its middle
	var row_z: float = 0.0
	var slots: Array[float] = []
	for zi: int in range(-8, 9):
		var z: float = float(zi) * 1.5
		var ok: Array[float] = []
		for xi: int in range(-9, 10):
			if _bay_ok(f, ring, float(xi) * BUS_PITCH, z, stop):
				ok.append(float(xi) * BUS_PITCH)
		if ok.size() > slots.size() or (ok.size() == slots.size() and absf(z) < absf(row_z)):
			slots = ok
			row_z = z
	slots.sort_custom(func(a: float, b: float) -> bool: return absf(a) < absf(b))
	slots = slots.slice(0, DEPOT_BUSES)
	slots.sort()
	f.set_meta("buses", slots.size())
	var body := Kit.new()
	var atlas := Kit.new()
	for sx: float in slots:
		_kit_bus(body, Transform3D(Basis(Vector3.UP, deg_to_rad(-30.0)), Vector3(sx, 0.0, row_z)))
		_col_box(f, Vector3(sx, 1.6, row_z), Vector3(BUS_HALF.x * 2.0, 3.2, BUS_HALF.y * 2.0), deg_to_rad(-30.0))
		var lc := Vector2(sx + BUS_PITCH * 0.5, row_z)          # the bay line beside the bus
		var la := Vector2(0.5, -0.866) * 4.6
		body.flat(Transform3D.IDENTITY, PackedVector2Array([lc - la, lc - la + Vector2(0.14, 0), lc + la + Vector2(0.14, 0), lc + la]),
			0.06, Color("#F2F2EE"))
	if not slots.is_empty():
		# the shelter over the bays: green roof on posts in front of and behind the buses
		var x0: float = slots[0] - 3.0
		var x1: float = slots[slots.size() - 1] + 3.0
		var mid: float = (x0 + x1) * 0.5
		body.box(Transform3D.IDENTITY, Vector3(mid, 4.6, row_z), Vector3(x1 - x0, 0.25, 9.8), DEPOT_GREEN)
		body.box(Transform3D.IDENTITY, Vector3(mid, 4.85, row_z), Vector3(x1 - x0, 0.25, 4.0), DEPOT_GREEN.darkened(0.15))
		var px: float = x0 + 0.3
		while px <= x1 - 0.2:
			for sz: float in [-4.8, 4.8]:
				body.box(Transform3D.IDENTITY, Vector3(px, 2.3, row_z + sz), Vector3(0.22, 4.6, 0.22), Color("#D9DCDF"))
			px += (x1 - x0 - 0.6) / 3.0
	_depot_office(f, ring, row_z, body, atlas)
	_depot_fence(ring, stop)
	_commit(f, {"body": body, "atlas": atlas}, VIS_NEAR)


func _bay_ok(f: Node3D, ring: PackedVector2Array, x: float, z: float, stop: Vector2) -> bool:
	var b := Basis(Vector3.UP, deg_to_rad(-30.0))
	for c: Vector3 in [Vector3.ZERO, Vector3(-BUS_HALF.x, 0, -BUS_HALF.y), Vector3(BUS_HALF.x, 0, -BUS_HALF.y),
			Vector3(-BUS_HALF.x, 0, BUS_HALF.y), Vector3(BUS_HALF.x, 0, BUS_HALF.y)]:
		var q: Vector2 = map_point(f, Vector3(x, 0, z) + b * c)
		if not Geometry2D.is_point_in_polygon(q, ring) or road_gap(q, 3.0) < 0.8 or building_gap(q, 3.0) < 1.0 \
				or q.distance_to(stop) < ANCHOR_CLEAR_M + 2.0:
			return false
	return true


## A parked VèoBus in the kit (part of the depot's one Body mesh, so the eight cost no draw call): green body, white
## roof, dark window band and glass ends, a white side stripe, six black wheels; the front faces -Z of t.
static func _kit_bus(k: Kit, t: Transform3D) -> void:
	var w: float = BUS_HALF.x * 2.0 - 0.1
	var l: float = BUS_HALF.y * 2.0 - 0.2
	k.box(t, Vector3(0, 1.75, 0), Vector3(w, 2.5, l), DEPOT_GREEN.darkened(0.05))
	k.box(t, Vector3(0, 3.08, 0), Vector3(w - 0.1, 0.16, l - 0.3), Color("#F2F4F5"))
	k.box(t, Vector3(0, 2.25, 0), Vector3(w + 0.02, 0.95, l - 1.2), Color("#1F2A33"))
	k.box(t, Vector3(0, 1.2, 0), Vector3(w + 0.03, 0.18, l - 0.6), Color("#F2F4F5"))
	k.box(t, Vector3(0, 2.0, -l * 0.5), Vector3(w - 0.3, 1.5, 0.06), Color("#2B3F4C"))
	k.box(t, Vector3(0, 2.3, l * 0.5), Vector3(w - 0.4, 0.8, 0.06), Color("#2B3F4C"))
	for z: float in [-l * 0.5 + 1.6, l * 0.5 - 1.9, l * 0.5 - 2.9]:
		for s: float in [-1.0, 1.0]:
			k.prism(Transform3D(t.basis * Basis(Vector3.FORWARD, PI * 0.5), t * Vector3(s * (w * 0.5 - 0.1), 0.5, z)), Vector3(0, -0.15, 0),
				0.5, 0.5, 0.3, 10, Color("#1A1A1C"))


## The 12 x 8 x 4 m office on the far side of the shelter from the row (or the near side), its sign facing the yard.
func _depot_office(f: Node3D, ring: PackedVector2Array, row_z: float, body: Kit, atlas: Kit) -> void:
	for cand: Vector2 in [Vector2(0, row_z + 13.0), Vector2(0, row_z - 13.0), Vector2(-12, row_z + 13.0), Vector2(12, row_z + 13.0),
			Vector2(-12, row_z - 13.0), Vector2(12, row_z - 13.0), Vector2(-22, row_z), Vector2(22, row_z)]:
		var ok: bool = true
		for c: Vector2 in [Vector2(-6.5, -4.5), Vector2(6.5, -4.5), Vector2(-6.5, 4.5), Vector2(6.5, 4.5), Vector2.ZERO]:
			var q: Vector2 = map_point(f, Vector3(cand.x + c.x, 0, cand.y + c.y))
			ok = ok and Geometry2D.is_point_in_polygon(q, ring) and road_gap(q, 3.0) >= 1.0 and building_gap(q, 3.0) >= 1.0
		if not ok:
			continue
		var face: float = -1.0 if cand.y > row_z else 1.0       # the sign looks toward the buses
		var t := Transform3D(Basis(Vector3.UP, 0.0 if face < 0.0 else PI), Vector3(cand.x, 0.0, cand.y))
		body.box(t, Vector3(0, 2.0, 0), Vector3(12.0, 4.0, 8.0), Color("#E9E4D8"))
		body.box(t, Vector3(0, 4.1, 0), Vector3(12.6, 0.25, 8.6), Color("#8E9499"))
		for wx: float in [-4.0, -1.5, 3.5]:
			body.box(t, Vector3(wx, 1.9, -4.02), Vector3(1.8, 1.3, 0.06), Color("#3E5A66"))
		body.box(t, Vector3(1.2, 1.1, -4.02), Vector3(1.2, 2.2, 0.06), Color("#4A3B30"))
		var y1: float = 2.85
		var y2: float = 3.85
		atlas.quad_uv(t * Vector3(2.75, y2, -4.06), t * Vector3(-2.75, y2, -4.06), t * Vector3(-2.75, y1, -4.06), t * Vector3(2.75, y1, -4.06),
			cell_uv("depot_sign"))
		_col_box(f, Vector3(cand.x, 2.0, cand.y), Vector3(12.0, 4.0, 8.0))
		f.set_meta("office", cand)
		return


## The hedge (1.1 m) with a fence behind it round the yard, held off the road aprons, open at the bus stop.
func _depot_fence(ring: PackedVector2Array, stop: Vector2) -> void:
	var cen: Vector2 = _centroid(ring)
	var pts: Array = []
	var per: float = _perimeter(ring)
	var s: float = 0.0
	while s < per:
		var at: Array = _along_ring(ring, s)
		var q: Vector2 = at[0]
		var inward: Vector2 = (cen - q).normalized()
		var got: Variant = null
		for k: int in range(0, 12):
			var c: Vector2 = q + inward * (1.0 + float(k))
			if road_gap(c, 3.0) >= 0.5 and building_gap(c, 3.0) >= 0.5:
				got = c
				break
		pts.append(got if got != null and (got as Vector2).distance_to(stop) > 7.0 else null)
		s += 2.0
	var f: Node3D = _frame("DepotFence", Vector2.ZERO, 0.0)
	var body := Kit.new()
	var metres: float = 0.0
	for i: int in range(pts.size()):
		var a: Variant = pts[i]
		var b: Variant = pts[(i + 1) % pts.size()]
		if a == null or b == null or (a as Vector2).distance_to(b) > 3.2:
			continue
		var pa: Vector2 = a
		var pb: Vector2 = b
		var d: Vector2 = pb - pa
		var mid: Vector2 = (pa + pb) * 0.5
		var t := Transform3D(Basis(Vector3.UP, yaw_of(d.normalized())), Vector3(mid.x, 0.0, mid.y))
		body.box(t, Vector3(0, 0.55, 0), Vector3(0.8, 1.1, d.length() + 0.1), HEDGE.darkened(0.08 * float(i % 3)))
		body.box(t, Vector3(0.6, 1.0, 0), Vector3(0.05, 2.0, 0.05), Color("#5C6166"))
		body.box(t, Vector3(0.6, 1.85, 0), Vector3(0.04, 0.05, d.length()), Color("#5C6166"))
		metres += d.length()
	f.set_meta("metres", metres)
	_commit(f, {"body": body}, VIS_NEAR, false)


# =====================================================================================================================
# 8. The Lumière Boulevard entrance (SV5): the granite monolith, the barrier arm, the guardhouse and the hedge island
#    with a palm, on the drive between Tower A and Tower E off Đường D1
# =====================================================================================================================
const LUMIERE_KEY: Vector2 = Vector2(3171.0, 126.0)      # the Lumière Boulevard point on D1 (mapdata has no key)
const LUMIERE_D1: int = 851355571
const LUMIERE_TOWERS: Array[int] = [1308941543, 1308941544]
const GRANITE: Color = Color("#2B2B2E")


func _build_lumiere() -> void:
	var sp: Array = _lumiere_spot()
	if sp.is_empty():
		return
	var p: Vector2 = sp[0]
	var yaw: float = sp[1]
	var f: Node3D = _frame("Lumiere", p, yaw)
	var body := Kit.new()
	var glow := Kit.new()
	# the monolith left of the drive, its face to D1 (+Z)
	body.box(Transform3D.IDENTITY, Vector3(-6.0, 0.15, 0.0), Vector3(4.0, 0.3, 1.8), Color("#8E8A84"))
	body.box(Transform3D.IDENTITY, Vector3(-6.0, 2.55, 0.0), Vector3(3.2, 4.5, 0.9), GRANITE)
	body.box(Transform3D.IDENTITY, Vector3(-6.0, 4.85, 0.0), Vector3(3.4, 0.12, 1.0), Color("#B8962E"))
	glow.box(Transform3D.IDENTITY, Vector3(-6.0, 0.36, 0.5), Vector3(3.0, 0.08, 0.08), Color("#FFD27A"))
	_text(f, "Text", "LUMIÈRE\nBOULEVARD", 0.34, Color("#E7C873"), Transform3D(Basis.IDENTITY, Vector3(-6.0, 3.4, 0.46)), VIS_NEAR)
	_col_box(f, Vector3(-6.0, 2.4, 0.0), Vector3(3.4, 4.8, 1.0))
	# the guardhouse right of the drive, a little in
	var g := Vector3(7.0, 0.0, -3.0)
	body.box(Transform3D.IDENTITY, g + Vector3(0, 1.4, 0), Vector3(2.8, 2.8, 2.8), Color("#E6E1D6"))
	body.box(Transform3D.IDENTITY, g + Vector3(0, 2.95, 0), Vector3(3.6, 0.3, 3.6), GRANITE)
	for s: float in [-1.0, 1.0]:
		body.box(Transform3D.IDENTITY, g + Vector3(s * 1.42, 1.7, 0), Vector3(0.05, 1.2, 2.0), Color("#3E5A66"))
	body.box(Transform3D.IDENTITY, g + Vector3(0, 1.7, 1.42), Vector3(2.0, 1.2, 0.05), Color("#3E5A66"))
	glow.box(Transform3D.IDENTITY, g + Vector3(0, 2.78, 0), Vector3(2.6, 0.04, 2.6), Color("#FFE6B0").darkened(0.4))
	_col_box(f, g + Vector3(0, 1.5, 0), Vector3(3.0, 3.0, 3.0))
	# the barrier arm across the incoming lane: red and white bands on a post by the guardhouse
	body.box(Transform3D.IDENTITY, Vector3(4.6, 0.55, -1.0), Vector3(0.4, 1.1, 0.4), Color("#F2C230"))
	for k: int in range(7):
		body.box(Transform3D.IDENTITY, Vector3(4.2 - float(k) * 0.6 - 0.3, 1.0, -1.0), Vector3(0.6, 0.1, 0.1),
			Color("#D7263D") if k % 2 == 0 else Color("#F4F4F0"))
	# the hedge island between the lanes, with a palm and a little up-light
	var isl := Vector3(0.0, 0.0, -6.0)
	body.disc(Transform3D.IDENTITY, isl + Vector3(0, 0.14, 0), 1.5, 5.0, 16, Color("#BDB6AA"))
	body.disc(Transform3D.IDENTITY, isl + Vector3(0, 0.16, 0), 1.2, 4.7, 16, Color("#5A4636"))
	for k: int in range(7):
		body.box(Transform3D.IDENTITY, isl + Vector3(0, 0.45, -3.6 + float(k) * 1.2), Vector3(1.6, 0.6, 1.0), HEDGE.lightened(0.04 * float(k % 2)))
	_commit(f, {"body": body, "glow": glow}, VIS_NEAR)
	var palm: Array[Vector2] = [map_point(f, isl + Vector3(0, 0, -4.2)), map_point(f, isl + Vector3(0, 0, 4.2))]
	_palm_grove("LumierePalm", palm, 5150, VIS_NEAR, true)


# =====================================================================================================================
# 9. Công viên Cầu Vồng (Rainbow Park, SV6): two waterfall walls facing each other across the pond, rainbow light
#    strips, a 20 x 20 m plaza with eight outdoor gym machines
# =====================================================================================================================
const RAINBOW_POND: int = 1125159115
const RAINBOW_PARK: int = 1331225473
const FALL_WALL: Vector3 = Vector3(12.0, 2.5, 1.4)
const FALL_STONE: Color = Color("#8C8478")
const GYM_BLUE: Color = Color("#2F6FB5")
const GYM_YELLOW: Color = Color("#F2C230")

const RAINBOW_CODE: String = """shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform float energy = 1.0;
vec3 hue(float h) {
	return clamp(abs(fract(h + vec3(0.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
}
void fragment() {
	float h = floor(fract(UV.x * 1.5 - TIME * 0.12) * 7.0) / 7.0;      // seven bands drifting along the strip
	ALBEDO = hue(h) * energy;
}
"""


## The entrance frame on the drive off D1 at LUMIERE_KEY: [map point, yaw (-Z into the drive)] ([] = no D1 near).
func _lumiere_spot() -> Array:
	var rd: Dictionary = nearest_road(LUMIERE_KEY, 20.0)
	if rd.is_empty():
		return []
	var dir: Vector2 = rd["dir"]
	var inward := Vector2(dir.y, -dir.x)
	var towers := Vector2.ZERO
	var nt: int = 0
	for b: Array in _blds:
		if int(b[2]) in LUMIERE_TOWERS:
			towers += _centroid(b[0])
			nt += 1
	if nt > 0 and inward.dot(towers / float(nt) - LUMIERE_KEY) < 0.0:
		inward = -inward
	var edge: float = float(rd["half"]) + float(rd["apron"])
	var base: Vector2 = (rd["point"] as Vector2) + inward * (edge + 1.5)
	var yaw: float = yaw_of(inward)
	var right := Vector2(cos(yaw), -sin(yaw))
	for k: int in range(10):           # step in until the monolith and the guardhouse stand clear of the towers
		var q: Vector2 = base + inward * float(k)
		if building_gap(q - right * 6.0, 4.0) >= 2.0 and building_gap(q + right * 7.0 + inward * 3.0, 5.0) >= 2.5 \
				and road_gap(q - right * 6.0, 3.0) >= 0.6 and road_gap(q + right * 7.0 + inward * 3.0, 4.0) >= 2.0:
			return [q, yaw]
	return [base, yaw]


static func _mat_rainbow() -> ShaderMaterial:
	if not _mats.has("rainbow"):
		_mats["rainbow"] = _glow_new(_shader("rainbow", RAINBOW_CODE), 1.0)
	return _mats["rainbow"]


func _build_rainbow() -> void:
	var pond: PackedVector2Array = _ring_of(RAINBOW_POND, true)
	if pond.size() < 3:
		return
	var park: PackedVector2Array = _ring_of(RAINBOW_PARK, false)
	var c: Vector2 = _centroid(pond)
	# the two longest edges of the pond whose outward normals face each other: one wall on each bank
	var edges: Array = []
	for i: int in range(pond.size()):
		var a: Vector2 = pond[i]
		var b: Vector2 = pond[(i + 1) % pond.size()]
		edges.append([a.distance_to(b), a, b])
	edges.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) > float(y[0]))
	var walls: int = 0
	var first_n := Vector2.ZERO
	var spots: Array[Vector2] = []
	for e: Array in edges:
		if walls >= 2 or float(e[0]) < FALL_WALL.x:
			break
		var a: Vector2 = e[1]
		var b: Vector2 = e[2]
		var d: Vector2 = (b - a).normalized()
		var nrm := Vector2(-d.y, d.x)
		var mid: Vector2 = (a + b) * 0.5
		if nrm.dot(c - mid) > 0.0:
			nrm = -nrm                     # outward, onto the bank
		if walls == 1 and nrm.dot(first_n) > -0.5:
			continue                       # the second wall on the other bank
		var placed: bool = false
		for t: float in [0.5, 0.4, 0.6, 0.3, 0.7]:
			var q: Vector2 = a.lerp(b, t) + nrm * (FALL_WALL.z * 0.5 + 0.6)
			var ok: bool = true
			for s: float in [-0.5, 0.0, 0.5]:
				var r: Vector2 = q + d * FALL_WALL.x * s
				ok = ok and road_gap(r, 3.0) >= 0.8 and building_gap(r, 3.0) >= 1.5 and anchor_gap(r) >= ANCHOR_CLEAR_M \
					and cine_gap(r) >= CINE_CLEAR_M
			if ok:
				_fall_wall("Falls%d" % walls, q, yaw_of(-nrm))
				spots.append(q)
				first_n = nrm
				walls += 1
				placed = true
				break
		if not placed:
			continue
	_gym_plaza(park, pond, spots[0] if not spots.is_empty() else c)


## A 12 x 2.5 m stone wall on the bank, its face (-Z) to the pond, a water sheet falling from its lip into the pond and
## a rainbow strip under the lip.
func _fall_wall(node_name: String, q: Vector2, yaw: float) -> void:
	var f: Node3D = _frame(node_name, q, yaw)
	var body := Kit.new()
	var wet := Kit.new()
	var rain := Kit.new()
	var w: float = FALL_WALL.x
	var h: float = FALL_WALL.y
	var dz: float = FALL_WALL.z
	body.box(Transform3D.IDENTITY, Vector3(0, (h + 0.3) * 0.5 - 0.3, 0), Vector3(w, h + 0.3, dz), FALL_STONE)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(node_name)
	for k: int in range(14):              # rough stones on the face and top
		var x: float = lerpf(-w * 0.5 + 0.5, w * 0.5 - 0.5, float(k) / 13.0)
		body.box(Transform3D(Basis(Vector3.UP, rng.randf_range(-0.3, 0.3)), Vector3.ZERO), Vector3(x, h + 0.05, rng.randf_range(-0.3, 0.3)),
			Vector3(rng.randf_range(0.7, 1.1), rng.randf_range(0.25, 0.45), rng.randf_range(0.6, 1.0)), FALL_STONE.darkened(rng.randf() * 0.25))
	body.box(Transform3D.IDENTITY, Vector3(0, h - 0.05, -dz * 0.5 - 0.2), Vector3(w - 0.4, 0.12, 0.5), FALL_STONE.lightened(0.1))      # the lip
	# the sheet: from the lip down to the pond, leaning out a little, UV.y 0 at the top so the streaks fall
	var zt: float = -dz * 0.5 - 0.42
	var zb: float = -dz * 0.5 - 1.1
	var segs: int = 6
	for s: int in range(segs):
		var x0: float = -w * 0.5 + 0.3 + (w - 0.6) * float(s) / float(segs)
		var x1: float = -w * 0.5 + 0.3 + (w - 0.6) * float(s + 1) / float(segs)
		var u0: float = float(s) / float(segs)
		var u1: float = float(s + 1) / float(segs)
		var a := Vector3(x0, h - 0.1, zt)
		var b := Vector3(x1, h - 0.1, zt)
		var cc := Vector3(x1, WATER_Y, zb)
		var d := Vector3(x0, WATER_Y, zb)
		wet.tri(a, b, cc, Color.WHITE, Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, 1))
		wet.tri(a, cc, d, Color.WHITE, Vector2(u0, 0), Vector2(u1, 1), Vector2(u0, 1))
	# the rainbow strips: under the lip on the pond face and along the land face at the foot
	for strip: Array in [[h - 0.22, -dz * 0.5 - 0.46], [0.25, dz * 0.5 + 0.02]]:
		var y: float = float(strip[0])
		var z: float = float(strip[1])
		rain.tri(Vector3(-w * 0.5 + 0.2, y + 0.07, z), Vector3(w * 0.5 - 0.2, y + 0.07, z), Vector3(w * 0.5 - 0.2, y - 0.07, z), Color.WHITE,
			Vector2(0, 0), Vector2(1, 0), Vector2(1, 1))
		rain.tri(Vector3(-w * 0.5 + 0.2, y + 0.07, z), Vector3(w * 0.5 - 0.2, y - 0.07, z), Vector3(-w * 0.5 + 0.2, y - 0.07, z), Color.WHITE,
			Vector2(0, 0), Vector2(1, 1), Vector2(0, 1))
	_col_box(f, Vector3(0, h * 0.5, 0), Vector3(w, h, dz))
	_commit(f, {"body": body, "water": wet}, VIS_MID)
	_night(_mesh_node(f, "Rainbow", rain.mesh(_mat_rainbow()), VIS_MID, false))     # the seven-colour strips: night only


## The 20 x 20 m plaza (two-tone 2 m tiles) nearest the first waterfall on clear park ground, eight gym machines on it.
func _gym_plaza(park: PackedVector2Array, pond: PackedVector2Array, near: Vector2) -> void:
	var best := Vector2(INF, INF)
	var size: float = 20.0
	for sz: float in [16.0, 12.0]:          # 20 m does not fit between the pond, the park drives and the towers
		var rad: float = 0.0
		while rad <= 60.0 and best.x == INF:          # rings out from the first waterfall, nearest first
			var cnt: int = maxi(1, int(TAU * rad / 4.0))
			for k: int in range(cnt):
				var a: float = TAU * float(k) / float(cnt)
				var q: Vector2 = near + Vector2(cos(a), sin(a)) * rad
				if _plaza_square_ok(q, sz, park, pond):
					best = q
					break
			rad += 4.0
		if best.x != INF:
			size = sz
			break
	if best.x == INF:
		return
	var f: Node3D = _frame("RainbowPlaza", best, 0.0)
	f.set_meta("size_m", size)
	var body := Kit.new()
	var n: int = int(size / 2.0)
	for i: int in range(n):
		for j: int in range(n):
			up_quad(body, -size * 0.5 + float(i) * 2.0, -size * 0.5 + float(j) * 2.0, -size * 0.5 + float(i + 1) * 2.0,
				-size * 0.5 + float(j + 1) * 2.0, 0.05, TILE_A if (i + j) % 2 == 0 else Color("#C9B79A"))
	for k: int in range(8):
		var gx: float = -size * 0.5 + size * (float(k % 4) + 0.5) / 4.0
		var gz: float = -size * 0.25 if k < 4 else size * 0.25
		_gym(body, Vector3(gx, 0.05, gz), k)
	_commit(f, {"body": body}, VIS_NEAR, false)


func _plaza_square_ok(q: Vector2, size: float, park: PackedVector2Array, pond: PackedVector2Array) -> bool:
	for i: int in range(3):
		for j: int in range(3):
			var r: Vector2 = q + Vector2((float(i) - 1.0) * size * 0.5, (float(j) - 1.0) * size * 0.5)
			if park.size() >= 3 and i == 1 and j == 1 and _ring_dist(r, park) > 30.0 and not Geometry2D.is_point_in_polygon(r, park):
				return false        # in the park or on the green just beside it
			if Geometry2D.is_point_in_polygon(r, pond) or _ring_dist(r, pond) < 2.0:
				return false
			if road_gap(r, 3.0) < 0.5 or building_gap(r, 3.0) < 1.5 or anchor_gap(r) < 4.0:
				return false
	return true


## One outdoor gym machine (blue frame, yellow moving parts); `kind` cycles four shapes.
static func _gym(k: Kit, c: Vector3, kind: int) -> void:
	var t := Transform3D(Basis.IDENTITY, c)
	for s: float in [-0.6, 0.6]:
		k.prism(t, Vector3(s, 0, 0), 0.06, 0.06, 1.7, 8, GYM_BLUE)
	k.box(t, Vector3(0, 1.72, 0), Vector3(1.4, 0.12, 0.12), GYM_BLUE)
	k.box(t, Vector3(0, 0.08, 0), Vector3(1.6, 0.16, 0.5), Color("#6E7378"))
	match kind % 4:
		0:      # air walker: two swinging legs
			for s: float in [-0.25, 0.25]:
				k.box(t, Vector3(s, 1.0, 0), Vector3(0.06, 1.3, 0.06), GYM_YELLOW)
				k.box(t, Vector3(s, 0.38, 0.12), Vector3(0.3, 0.05, 0.3), GYM_YELLOW)
		1:      # waist twister: a disc on a stem
			k.prism(t, Vector3(0, 0, 0), 0.05, 0.05, 0.3, 8, GYM_YELLOW)
			k.prism(t, Vector3(0, 0.3, 0), 0.35, 0.35, 0.06, 14, GYM_YELLOW)
		2:      # pull-down: a bar hanging from the beam
			k.box(t, Vector3(0, 1.3, 0.3), Vector3(0.9, 0.06, 0.06), GYM_YELLOW)
			k.box(t, Vector3(0, 1.5, 0.15), Vector3(0.05, 0.45, 0.05), GYM_YELLOW)
		3:      # rider: a seat and handles
			k.box(t, Vector3(0, 0.6, 0.1), Vector3(0.4, 0.08, 0.5), GYM_YELLOW)
			k.box(t, Vector3(0, 0.95, -0.3), Vector3(0.6, 0.05, 0.05), GYM_YELLOW)


# =====================================================================================================================
# 10. SV13 route pieces: the Beverly drop-off island at the route start, the telecom mast, the D1 overhead sign gantry
#     (the Nguyễn Văn Tăng corner signs belong to the street stream, StreetLayer._dress_corner)
# =====================================================================================================================
const ROUTE_START: Vector2 = Vector2(3959.8, -330.1)
const ISLAND_R: Vector2 = Vector2(9.0, 4.0)
const MAST_H: float = 35.0
const STEEL: Color = Color("#8E9499")


func _build_island() -> void:
	var sp: Array = _island_spot()
	if sp.is_empty():
		return
	var spot: Vector2 = sp[0]
	var dir: Vector2 = sp[1]
	var f: Node3D = _frame("BeverlyIsland", spot, yaw_of(dir))
	var body := Kit.new()
	var rx: float = ISLAND_R.y        # local x across the drive, local z along it
	var rz: float = ISLAND_R.x
	body.disc(Transform3D.IDENTITY, Vector3(0, 0.16, 0), rx + 0.3, rz + 0.3, 28, Color("#C9C4BA"))
	body.disc(Transform3D.IDENTITY, Vector3(0, 0.2, 0), rx, rz, 28, Color("#4E3B2C"))
	body.disc(Transform3D.IDENTITY, Vector3(0, 0.21, 0), rx * 0.9, rz * 0.93, 28, LAWN)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1301
	for k: int in range(46):         # croton rings along the edge, agaves inside
		var a: float = TAU * float(k) / 46.0
		var q := Vector3(cos(a) * rx * 0.8, 0.2, sin(a) * rz * 0.86)
		body.prism(Transform3D.IDENTITY, q, 0.38, 0.16, rng.randf_range(0.5, 0.8), 6, CROTON[k % CROTON.size()], rng.randf() * PI)
	for k: int in range(10):
		var q := Vector3(rng.randf_range(-rx * 0.45, rx * 0.45), 0.2, rng.randf_range(-rz * 0.6, rz * 0.6))
		body.prism(Transform3D.IDENTITY, q, 0.5, 0.05, 0.9, 7, AGAVE, rng.randf() * PI)
	_commit(f, {"body": body}, VIS_NEAR, false)
	var palms: Array[Vector2] = [map_point(f, Vector3(0, 0, -rz * 0.5)), map_point(f, Vector3(0, 0, 0)), map_point(f, Vector3(0, 0, rz * 0.5))]
	_palm_grove("BeverlyIslandPalms", palms, 1302, VIS_NEAR, true)


## The island's spot: the nearest clear oval round the route start, [map point, drive direction] ([] = none).
func _island_spot() -> Array:
	var rd: Dictionary = nearest_road(ROUTE_START, 30.0)
	var dir: Vector2 = rd["dir"] if not rd.is_empty() else Vector2.RIGHT
	var side := Vector2(-dir.y, dir.x)
	var rad: float = 4.0
	while rad <= 36.0:
		var cnt: int = maxi(8, int(TAU * rad / 4.0))
		for k: int in range(cnt):
			var a: float = TAU * float(k) / float(cnt)
			var q: Vector2 = ROUTE_START + Vector2(cos(a), sin(a)) * rad
			if _oval_ok(q, dir, side):
				return [q, dir]
		rad += 2.0
	return []


func _oval_ok(q: Vector2, along: Vector2, side: Vector2) -> bool:
	if cine_gap(q) < CINE_CLEAR_M or anchor_gap(q) < 3.0:
		return false
	for k: int in range(9):
		var r: Vector2 = q
		if k > 0:
			var a: float = TAU * float(k - 1) / 8.0
			r = q + along * cos(a) * (ISLAND_R.x + 0.4) + side * sin(a) * (ISLAND_R.y + 0.4)
		if road_gap(r, 3.0) < 0.2 or building_gap(r, 3.0) < 1.0:
			return false
	return true


## The mast's spot: the nearest clear ground to telecom_mast, [map point, key] ([] = no key or no clear ground).
func _mast_spot() -> Array:
	var m: Variant = md.landmark("telecom_mast")
	if not (m is Array and (m as Array).size() >= 2):
		return []
	var key := Vector2(float(m[0]), float(m[1]))
	var p: Vector2 = free_spot(key, 4.0, 40.0, 2.0)
	if not _spot_ok(p, 4.0):
		return []
	return [p, key]


## The 35 m lattice mast (telecom_mast, SV13.4) on the nearest clear ground: three legs, rings and braces, the panel
## antennas and dishes, a red light on top at night.
func _build_mast() -> void:
	var sp: Array = _mast_spot()
	if sp.is_empty():
		return
	var p: Vector2 = sp[0]
	var key: Vector2 = sp[1]
	var f: Node3D = _frame("TelecomMast", p, 0.0)
	f.set_meta("moved_m", p.distance_to(key))
	var body := Kit.new()
	var glow := Kit.new()
	var leg: Array[Vector3] = []
	for k: int in range(3):
		var a: float = TAU * float(k) / 3.0
		leg.append(Vector3(cos(a), 0, sin(a)))
	var r_at := func(y: float) -> float: return lerpf(2.6, 0.55, y / MAST_H)
	for k: int in range(3):
		var pts: Array[Vector3] = [leg[k] * r_at.call(0.0), leg[k] * r_at.call(MAST_H) + Vector3(0, MAST_H, 0)]
		body.tube(pts, 0.14, 5, STEEL)
	var y: float = 0.0
	var step: float = 3.5
	while y < MAST_H - 0.1:
		var y1: float = minf(y + step, MAST_H)
		for k: int in range(3):
			var a0: Vector3 = leg[k] * r_at.call(y) + Vector3(0, y, 0)
			var b0: Vector3 = leg[(k + 1) % 3] * r_at.call(y) + Vector3(0, y, 0)
			var a1: Vector3 = leg[k] * r_at.call(y1) + Vector3(0, y1, 0)
			var b1: Vector3 = leg[(k + 1) % 3] * r_at.call(y1) + Vector3(0, y1, 0)
			_bar(body, a1, b1, 0.05, STEEL)
			_bar(body, a0, b1, 0.04, STEEL.lightened(0.1))
			_bar(body, b0, a1, 0.04, STEEL.lightened(0.1))
		y = y1
	# panel antennas in three sectors, two dishes lower down, the platform
	for k: int in range(3):
		var a: float = TAU * float(k) / 3.0 + PI / 3.0
		var dir := Vector3(cos(a), 0, sin(a))
		for s: float in [-0.35, 0.35]:
			var t := Transform3D(Basis(Vector3.UP, -a), dir * 1.05 + Vector3(0, MAST_H - 2.2, 0))
			body.box(t, Vector3(0, 0, s), Vector3(0.12, 1.8, 0.3), Color("#EDEDEA"))
	body.prism(Transform3D.IDENTITY, Vector3(0, MAST_H - 3.4, 0), 1.3, 1.3, 0.12, 12, STEEL.darkened(0.2))
	for k: int in range(2):
		var a: float = PI * 0.25 + float(k) * PI
		var c := Vector3(cos(a) * 1.4, 22.0 - float(k) * 4.0, sin(a) * 1.4)
		body.prism(Transform3D(Basis(Vector3.UP, -a) * Basis(Vector3.FORWARD, PI * 0.5), c), Vector3.ZERO, 0.6, 0.15, 0.3, 12, Color("#E4E4E0"))
	body.prism(Transform3D.IDENTITY, Vector3(0, MAST_H, 0), 0.06, 0.03, 3.0, 5, STEEL)
	body.prism(Transform3D.IDENTITY, Vector3(0, MAST_H + 3.0, 0), 0.14, 0.14, 0.25, 8, Color("#8A1010"))
	glow.prism(Transform3D.IDENTITY, Vector3(0, MAST_H + 2.95, 0), 0.22, 0.22, 0.35, 8, Color("#FF2A2A"))
	body.box(Transform3D.IDENTITY, Vector3(0, 0.15, 0), Vector3(6.0, 0.3, 6.0), Color("#9C9890"))
	_col_cyl(f, Vector3.ZERO, 2.4, 3.0)
	_commit(f, {"body": body, "glow": glow}, VIS_FAR)


## The D1 overhead sign gantry (d1_gantry, SV13.5): two posts outside the carriageway and its apron, a truss beam and
## the green direction board facing the oncoming route traffic (-Z).
func _build_gantry() -> void:
	var sp: Array = _gantry_spot()
	if sp.is_empty():
		return
	var c: Vector2 = sp[0]
	var yaw: float = sp[1]
	var xs: Array[float] = []
	xs.assign(sp[2])
	var f: Node3D = _frame("D1Gantry", c, yaw)
	var right := Vector2(cos(yaw), -sin(yaw))
	f.set_meta("posts", xs)
	var body := Kit.new()
	var atlas := Kit.new()
	var top: float = 10.2
	for x: float in xs:
		body.box(Transform3D.IDENTITY, Vector3(x, top * 0.5, 0), Vector3(0.5, top, 0.5), STEEL)
		body.box(Transform3D.IDENTITY, Vector3(x, 0.3, 0), Vector3(1.2, 0.6, 1.2), Color("#A8A49C"))
		if road_gap(c + right * x, 3.0) >= 0.35:
			_col_box(f, Vector3(x, top * 0.5, 0), Vector3(0.6, top, 0.6))
	var span: float = xs[1] - xs[0]
	var mid: float = (xs[0] + xs[1]) * 0.5
	for yb: float in [top - 0.15, top - 1.35]:
		body.box(Transform3D.IDENTITY, Vector3(mid, yb, 0.2), Vector3(span + 0.4, 0.18, 0.18), STEEL)
	for k: int in range(int(span / 1.2)):
		var x: float = xs[0] + float(k) * 1.2
		var pts: Array[Vector3] = [Vector3(x, top - 0.15, 0.2), Vector3(x + 1.2, top - 1.35, 0.2)]
		body.tube(pts, 0.04, 4, STEEL)
	# the board over the carriageway (8:3), centred on the route lane side
	var bw: float = 10.0
	var bh: float = 3.75
	var y0: float = top - 1.45 - bh
	atlas.quad_uv(Vector3(bw * 0.5, y0 + bh, -0.02), Vector3(-bw * 0.5, y0 + bh, -0.02), Vector3(-bw * 0.5, y0, -0.02),
		Vector3(bw * 0.5, y0, -0.02), cell_uv("gantry"))
	body.box(Transform3D.IDENTITY, Vector3(0, y0 + bh * 0.5, 0.1), Vector3(bw + 0.2, bh + 0.2, 0.2), Color("#5F656B"))
	for x: float in [-bw * 0.3, bw * 0.3]:
		body.box(Transform3D.IDENTITY, Vector3(x, top - 1.4 - 0.05, 0.15), Vector3(0.12, 0.2, 0.12), STEEL)
	f.set_meta("clear_m", y0)
	_commit(f, {"body": body, "atlas": atlas}, VIS_MID)


## The gantry over D1 at d1_gantry: [centre on the road, yaw, the two post offsets along local x] ([] = none).
func _gantry_spot() -> Array:
	var g: Variant = md.landmark("d1_gantry")
	if not (g is Array and (g as Array).size() >= 3):
		return []
	var rd: Dictionary = nearest_road(Vector2(float(g[0]), float(g[1])), 20.0)
	if rd.is_empty():
		return []
	var yaw: float = deg_to_rad(float(g[2]))
	var c: Vector2 = rd["point"]
	var right := Vector2(cos(yaw), -sin(yaw))
	var edge: float = float(rd["half"]) + float(rd["apron"])
	var xs: Array[float] = []
	for sv: float in [-1.0, 1.0]:
		var x: float = edge + 0.5
		while x < edge + 5.0 and road_gap(c + right * sv * x, 3.0) < 0.45:
			x += 0.25
		xs.append(sv * x)
	return [c, yaw, xs]


static func _bar(k: Kit, a: Vector3, b: Vector3, r: float, col: Color) -> void:
	var pts: Array[Vector3] = [a, b]
	k.tube(pts, r, 4, col)
