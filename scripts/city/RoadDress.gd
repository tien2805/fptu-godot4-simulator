# File: res://scripts/city/RoadDress.gd
# The furniture of the real streets (wave "phố thật", stream roads; brief 2026-11-19-real-streets-brief.md "Stream
# roads" items 3, 4, 6, 7; plan docs/superpowers/plans/2026-11-19-rs-roads.md task R5). FreeRoam attaches it through
# RoamExtras (attach(roam) builds once, under the roam root, in map coordinates); nothing ticks, nothing allocates in a
# frame. Everything reads the road table of step 0 (MapData road fields: verge, verge_gap, median, pair, median_w,
# deck_h) and the landmark keys (mini_roundabouts, nvt_junction), never a hard-coded way id.
#   - MEDIANS between the two carriageways of a `median` pair (`wide`: every way one-sided, up to half way to the
#     nearest antiparallel way of the same name), sampled every MEDIAN_STEP_M along the way, only where the
#     other runs beside it (the strip between the inner kerbs; a junction disc, the campus plot and 45 m of a baked
#     cinematic stage are left out): `planted` (D2A) soil and a low clipped hedge #3E7030; `barrier` (Nguyễn Xiển south
#     of the gate) a 0.5 m high, 0.4 m wide concrete barrier with red / white chevrons (road_chevron.png) and ONE
#     StaticBody3D of box shapes; `wide` (Đường D1) a lawn, date palms every 18 m on the centre line (planted by the
#     lower way id of the two halves, CityProps), rounded shrub mounds every 12 m (alternating halves). The kerbs either side are MapBuilder's (painted red / white there).
#   - MINI ROUNDABOUTS at `mini_roundabouts`: an island of the landmark radius (about 2.7 m) with a red / white kerb ring and a flower bed,
#     visual only (traffic lanes cross the junction disc).
#   - STREET TREES (street_trees()): a 1.2 m grass pit under each broadleaf tree that stands on its road's paved apron
#     (none on bare ground; free roam only, Màn 1 builds no street trees and no pits; the pits share the median lawn mesh):
#     `broadleaf` verges get rounded broadleaf trees 8-12 m every verge_gap (default 9) m on both sides, the carriageway
#     edge + 1.5 m out (Cầu Vồng 5: 7.5 m, crowns touching, a run of four left out now and then); `shade` verges get
#     rain trees 12-15 m every 18 m on the east side, 3 m out. Skips as the palms: a carriageway (1 m own, 1.5 m other),
#     12 m of a junction, a footway ribbon, a building (+1 m), water (+1.5 m), 8 m of a bus stop / the spawn / a hotspot,
#     9 m of a campus gate, the campus plot, the BE6 plaza ring, 60 m of a baked cinematic stage (TREE_CINE_CLEAR = the
#     palms' keep zone), 3 m of another tree.
#     At most MAX_BROADLEAF_PER_REGION per region (the spacing of that region grows to fit). Every tree's size and turn
#     come from a hash of its own base (local, like the palms).
#   - THE RING ROAD 3 BELT: two tree rows each side at 24 and 30 m from the midline of the viaduct pair, every 10 m,
#     between BELT_FROM and BELT_TO, and a 1.8 m green mesh fence (road_fence.png) at 20 m, by the same skips.
#   - SIGNS: yellow street-name plates (#F2C200, black letters, the real street name as a Label3D seen up to 35 m, group
#     world_name_labels) on 3 m grey poles at the VGP junctions of named roads, one per road per junction, at most 80
#     (the ones nearest the BE6 -> FPTU route first); round "30" signs at the VGP entrances (five
#     wanted; the data has three VGP way ends within 15 m of a primary / secondary / tertiary road), the "30" a fading
#     world_name_labels Label3D.
#   - Every plate, sign and EV post keeps FURNITURE_CLEAR (1.2 m) from a street tree and from a NightRoads lamp base
#     (attach() reads the roam's night_roads, built before RoamExtras).
#   - EV POSTS: white 1.4 m posts with a blue screen (the screens glow at night: group vice_neon) in yellow-marked bays,
#     20 on the park side of Hải Đăng between x 3900 and 4100, 12 on D2A by the Light Park; one MultiMesh.
#   - THE NGUYỄN VĂN TĂNG LIGHTS at nvt_junction.lights: a pole, an arm over the road, two signal heads (the green lens glows
#     at night only: group vice_neon, hidden by day).
# Repeated things are MultiMeshes per kind per CELL m cell (visibility TREE_RANGE m, shadows up close only, the
# CityProps "Shadow" child); vertex-colour meshes share CityProps.material(). No tree colliders.
class_name RoadDress
extends Node3D

const CELL: float = 320.0   # 320 m cells: at 160 m the trees in view cost about ten more draws (rs-roads R7 PERF_BARE)
const TREE_RANGE: float = 450.0
const PROP_RANGE: float = 250.0
const MAX_BROADLEAF_PER_REGION: int = 1400
const BROADLEAF_GAP: float = 9.0
const SHADE_GAP: float = 18.0
const TREE_EDGE_OUT: float = 1.5
const SHADE_EDGE_OUT: float = 3.0
const TREE_OWN_CLEAR: float = 1.0
const TREE_ROAD_CLEAR: float = 1.5
const TREE_JUNCTION_CLEAR: float = 12.0
const TREE_FOOT_CLEAR: float = 0.6
const TREE_STOP_CLEAR: float = 8.0
const TREE_MIN_GAP: float = 3.0
const TREE_PIT_M: float = 1.2
const CINE_CLEAR: float = 45.0
# a street tree stays out of the whole zone where a stage keeps the palms it was baked with (MapBuilder's palm rule):
# one constant for both, so a palm and a broadleaf tree never share a verge near a stage
const TREE_CINE_CLEAR: float = MapBuilder.PALM_CINE_KEEP_M
const TUNNEL_GAP_MAX: float = 8.0      # verge_gap below this = a tree tunnel: runs of TUNNEL_RUN trees left out now and then
const TUNNEL_RUN: int = 4
const MEDIAN_STEP_M: float = 4.0
const HEDGE_H: float = 0.75
const BARRIER_H: float = 0.5
const BARRIER_W: float = 0.4
const MEDIAN_PALM_EVERY: float = 18.0
const MEDIAN_MOUND_EVERY: float = 12.0
const ROUNDABOUT_R: float = 2.7   # fallback island radius (the landmark gives its own, rs-data S4)
const BELT_FROM: Vector2 = Vector2(2952.0, 384.0)
const BELT_TO: Vector2 = Vector2(3372.0, -753.0)
const BELT_ROWS: Array[float] = [24.0, 30.0]
const BELT_EVERY: float = 10.0
const FENCE_AT: float = 20.0
const FENCE_H: float = 1.8
const MAX_PLATES: int = 80
const PLATE_RANGE: float = 35.0
const SPEED_SIGNS: int = 5
# the diamond gate over Cầu Vồng 5 (vgp_gate [x, z, yaw]): rs-landmarks builds it GATE_SLIDE_SEEN m along its forward
# axis from the key (its pylons slide clear of a footprint; the slide is decided at run time and not exposed), so the
# keep-out box runs from the key to the moved spot, GATE_KEEP_ALONG m beyond each, GATE_KEEP_ACROSS m either side
const GATE_SLIDE_SEEN: float = 22.0
const GATE_KEEP_ALONG: float = 8.0
const GATE_KEEP_ACROSS: float = 16.0
const ENTRANCE_REACH: float = 15.0
const FURNITURE_CLEAR: float = 1.2   # a plate / sign / EV post this far from a street tree and from a lamp base at least   # a VGP way end this close to a primary / secondary / tertiary road = an entrance
const EV_HAIDANG: int = 20
const EV_D2A: int = 12
const EV_BAY_M: float = 2.6
const YELLOW := Color("#F2C200")
const LEAF_DARK := Color("#2F5A2A")
const LEAF := Color("#3E6B33")
const LEAF_LIGHT := Color("#557F3E")
const BARK := Color("#5E5044")
const HEDGE := Color("#3E7030")
const SOIL := Color("#5A4632")
const POLE_GREY := Color("#7D8084")

static var _trees_md: MapData = null
static var _trees: Array = []          # [Vector3 base, String kind, int road id, String region, float height, float yaw]
static var _mesh_cache: Dictionary = {}
static var _ctx_md: MapData = null
static var _ctx: Dictionary = {}
static var _wh_src: Array = []
static var _wh: Dictionary = {}
static var _tree_cells_md: MapData = null
static var _tree_cells: Dictionary = {}
var _lamp_cells: Dictionary = {}
var _md: MapData = null

var build_ms: float = 0.0
## What was built (tests and the report): counts per part.
var counts: Dictionary = {}
## Build time per part, ms (tests and the report).
var part_ms: Dictionary = {}
## Median pieces, map plane: [PackedVector2Array quad, String kind, int way id] (tests).
var median_quads: Array = []
var median_palms: Array = []          # Transform3D of each median date palm (tests)
var belt_points: PackedVector2Array = PackedVector2Array()
var fence_quads: Array = []
var plates: Array = []                 # [Vector3 base, String text]
var speed_signs: PackedVector3Array = PackedVector3Array()
var ev_posts: PackedVector3Array = PackedVector3Array()
var roundabouts: PackedVector3Array = PackedVector3Array()   # x, z, island radius
var barrier_body: StaticBody3D = null
## Tree pit squares (map plane quads, tests).
var tree_pits: Array = []
var _lawn := MapBuilder.Batch.new()   # the median lawns and the tree pits: one park-grass mesh


static func attach(roam: Node3D) -> Node:
	if roam == null:
		return null
	var md: MapData = roam.get("md") as MapData
	if md == null:
		return null
	var d := RoadDress.new()
	d.name = "RoadDress"
	roam.add_child(d)
	var nr: Variant = roam.get("night_roads")   # FreeRoam builds its lamps before RoamExtras attaches
	if nr is NightRoads:
		d.set_lamps((nr as NightRoads).lamp_base)
	d.build(md)
	return d


func build(md: MapData) -> void:
	_md = md
	var t0: int = Time.get_ticks_usec()
	var steps: Array = [["index", func() -> void: MapBuilder._prepare_road_index(md); MapBuilder._prepare_palm_index(md)],
		["trees", _build_street_trees.bind(md)], ["medians", _build_medians.bind(md)], ["roundabouts", _build_roundabouts.bind(md)],
		["belt", _build_belt.bind(md)], ["signs", _build_signs.bind(md)], ["ev", _build_ev_posts.bind(md)], ["nvt", _build_nvt_lights.bind(md)]]
	for st: Array in steps:
		var ts: int = Time.get_ticks_usec()
		(st[1] as Callable).call()
		part_ms[st[0]] = float(Time.get_ticks_usec() - ts) / 1000.0
	build_ms = float(Time.get_ticks_usec() - t0) / 1000.0
	set_meta("build_ms", build_ms)


# ===========================================================================
# PLACEMENT RULES (shared by the trees, the belt and the furniture)
# ===========================================================================

## Keep-out discs [Vector2, r] (spawn, hotspot, gates, bus stops), no-go polygons [poly, Rect2] (campus plot, BE6 plaza
## ring) and the cinematic stage points.
static func _context(md: MapData) -> Dictionary:
	if _ctx_md == md:
		return _ctx
	var pc: Dictionary = MapBuilder._palm_context(md, "vinhomes", MapBuilder._defaults({"landmarks": true}))   # free roam only: the landmark discs too
	var keep: Array = (pc["keep"] as Array).duplicate()
	for p: Dictionary in md.pois():
		if str(p.get("kind", "")) == "bus_stop":
			keep.append([Vector2(float(p.get("x", 0.0)), float(p.get("z", 0.0))), TREE_STOP_CLEAR])
	var no_go: Array = (pc["no_go"] as Array).duplicate()
	var gate: PackedVector2Array = gate_keepout(md)
	if gate.size() >= 3:
		no_go.append([gate, MapBuilder._bbox(gate)])
	var cine: PackedVector2Array = NightRoads.cine_clear_points()
	var cine_cells: Dictionary = {}   # 64 m cells (> TREE_CINE_CLEAR): a candidate reads its own cell and the 8 around
	for k: Vector2 in cine:
		var ck := Vector2i(int(floor(k.x / 64.0)), int(floor(k.y / 64.0)))
		if not cine_cells.has(ck):
			cine_cells[ck] = PackedVector2Array()
		var arr: PackedVector2Array = cine_cells[ck]
		arr.append(k)
		cine_cells[ck] = arr
	var keep_cells: Dictionary = {}   # the keep-out discs by 64 m cell of their centre (every radius < 64 m)
	for k: Array in keep:
		var kc: Vector2 = k[0]
		var ck := Vector2i(int(floor(kc.x / 64.0)), int(floor(kc.y / 64.0)))
		if not keep_cells.has(ck):
			keep_cells[ck] = []
		(keep_cells[ck] as Array).append(k)
	_ctx = {"keep": keep, "no_go": no_go, "cine": cine, "cine_cells": cine_cells, "keep_cells": keep_cells}
	_ctx_md = md
	return _ctx


## The keep-out box round the diamond gate (map plane, 4 corners; empty without the vgp_gate key): from the key's
## point to GATE_SLIDE_SEEN m along the gate's forward axis, grown GATE_KEEP_ALONG / GATE_KEEP_ACROSS m.
static func gate_keepout(md: MapData) -> PackedVector2Array:
	var g: Variant = md.landmark("vgp_gate") if md != null else null
	if not (g is Array and (g as Array).size() >= 3):
		return PackedVector2Array()
	var p0 := Vector2(float(g[0]), float(g[1]))
	var yaw: float = deg_to_rad(float(g[2]))
	var fwd := Vector2(-sin(yaw), -cos(yaw))   # Landmarks' gate frame: the slide runs along this
	var right := Vector2(cos(yaw), -sin(yaw))
	var a: Vector2 = p0 - fwd * GATE_KEEP_ALONG
	var b: Vector2 = p0 + fwd * (GATE_SLIDE_SEEN + GATE_KEEP_ALONG)
	return PackedVector2Array([a - right * GATE_KEEP_ACROSS, b - right * GATE_KEEP_ACROSS, b + right * GATE_KEEP_ACROSS, a + right * GATE_KEEP_ACROSS])


## The lamp bases the furniture keeps FURNITURE_CLEAR from (NightRoads.lamp_base), by 8 m cell.
func set_lamps(bases: PackedVector3Array) -> void:
	_lamp_cells = {}
	for b: Vector3 in bases:
		_take(Vector2(b.x, b.z), _lamp_cells)


## True when a plate, a sign or an EV post at `c` keeps FURNITURE_CLEAR from every street tree and lamp base.
func furniture_ok(c: Vector2) -> bool:
	if _tree_cells_md != _md:
		_tree_cells = {}
		for t: Array in street_trees(_md):
			_take(Vector2((t[0] as Vector3).x, (t[0] as Vector3).z), _tree_cells)
		_tree_cells_md = _md
	return not _taken(c, _tree_cells, FURNITURE_CLEAR) and not _taken(c, _lamp_cells, FURNITURE_CLEAR)


## True when a tree (or a post) may stand at `c`: own = the road id it belongs to (-1 = none).
static func spot_ok(c: Vector2, own: int, ctx: Dictionary, junction_clear: float = TREE_JUNCTION_CLEAR) -> bool:
	if near_cine(c, CINE_CLEAR, ctx):
		return false
	# the road hashes hold every segment in each cell its box touches: only the cells within the clearance are read
	for key: Vector2i in _cells_near(c, MapBuilder._max_road_w * 0.5 + TREE_ROAD_CLEAR):
		for sv: Vector2i in MapBuilder._seg_hash.get(key, []):
			var cw: Array = MapBuilder._carriageways[sv.x]
			var pts: PackedVector2Array = cw[0]
			var gap: float = MapBuilder._dist_point_segment(c, pts[sv.y], pts[sv.y + 1]) - float(cw[1]) * 0.5
			if gap < (TREE_OWN_CLEAR if int(MapBuilder._cway_ids[sv.x]) == own else TREE_ROAD_CLEAR):
				return false
	for key: Vector2i in _cells_near(c, maxf(junction_clear, MapBuilder._max_disc_r + 0.5)):
		for di: int in MapBuilder._disc_hash.get(key, []):
			if c.distance_to(MapBuilder._discs[di][0]) < maxf(junction_clear, float(MapBuilder._discs[di][1]) + 0.5):
				return false
	for key: Vector2i in _cells_near(c, MapBuilder._max_foot_w * 0.5 + TREE_FOOT_CLEAR):
		for sv: Vector2i in MapBuilder._foot_hash.get(key, []):
			var fw: Array = MapBuilder._footways[sv.x]
			var fp: PackedVector2Array = fw[0]
			if MapBuilder._dist_point_segment(c, fp[sv.y], fp[sv.y + 1]) < float(fw[1]) * 0.5 + TREE_FOOT_CLEAR:
				return false
	var cell: Vector2i = MapBuilder._cell(c)
	for bi: int in MapBuilder._palm_bld_hash.get(cell, []):
		var b: Array = MapBuilder._palm_bld[bi]
		if (b[1] as Rect2).has_point(c) and Geometry2D.is_point_in_polygon(c, b[0]):
			return false
	for wi: int in _water_hash().get(cell, []):
		var w: Array = MapBuilder._palm_water[wi]
		if (w[1] as Rect2).has_point(c) and Geometry2D.is_point_in_polygon(c, w[0]):
			return false
	var kcells: Variant = ctx.get("keep_cells")
	if kcells is Dictionary:
		var ck := Vector2i(int(floor(c.x / 64.0)), int(floor(c.y / 64.0)))
		for dx: int in [-1, 0, 1]:
			for dz: int in [-1, 0, 1]:
				for k: Array in (kcells as Dictionary).get(Vector2i(ck.x + dx, ck.y + dz), []):
					if c.distance_squared_to(k[0]) < float(k[1]) * float(k[1]):
						return false
	else:
		for k: Array in ctx["keep"]:
			if c.distance_squared_to(k[0]) < float(k[1]) * float(k[1]):
				return false
	for p: Array in ctx["no_go"]:
		if (p[1] as Rect2).has_point(c) and Geometry2D.is_point_in_polygon(c, p[0]):
			return false
	return true


## True when a cinematic stage point lies within `r` (<= 64 m) of `c`: the 64 m cells of ctx.cine_cells when the
## context has them, else every point of ctx.cine.
static func near_cine(c: Vector2, r: float, ctx: Dictionary) -> bool:
	var cells: Variant = ctx.get("cine_cells")
	if cells is Dictionary and r <= 64.0:
		var ck := Vector2i(int(floor(c.x / 64.0)), int(floor(c.y / 64.0)))
		for dx: int in [-1, 0, 1]:
			for dz: int in [-1, 0, 1]:
				for k: Vector2 in (cells as Dictionary).get(Vector2i(ck.x + dx, ck.y + dz), PackedVector2Array()):
					if c.distance_squared_to(k) < r * r:
						return true
		return false
	for k: Vector2 in ctx["cine"]:
		if c.distance_squared_to(k) < r * r:
			return true
	return false


## The MapBuilder hash cells within `r` of `c` (usually one).
static func _cells_near(c: Vector2, r: float) -> Array:
	var c0: Vector2i = MapBuilder._cell(c - Vector2(r, r))
	var c1: Vector2i = MapBuilder._cell(c + Vector2(r, r))
	if c0 == c1:
		return [c0]
	var out: Array = []
	for cx: int in range(c0.x, c1.x + 1):
		for cy: int in range(c0.y, c1.y + 1):
			out.append(Vector2i(cx, cy))
	return out


## MapBuilder._palm_water by hash cell (every cell a water box touches), built once per palm index.
static func _water_hash() -> Dictionary:
	if is_same(_wh_src, MapBuilder._palm_water) and not _wh.is_empty():
		return _wh
	_wh = {"_": []}
	for wi: int in range(MapBuilder._palm_water.size()):
		var bb: Rect2 = MapBuilder._palm_water[wi][1]
		for key: Vector2i in MapBuilder._cells_of_box(bb, 0.0):
			if not _wh.has(key):
				_wh[key] = []
			(_wh[key] as Array).append(wi)
	_wh_src = MapBuilder._palm_water
	return _wh


static func _taken(c: Vector2, taken: Dictionary, gap: float) -> bool:
	var cell := Vector2i(int(floor(c.x / 8.0)), int(floor(c.y / 8.0)))
	for dx: int in [-1, 0, 1]:
		for dy: int in [-1, 0, 1]:
			for q: Vector2 in taken.get(Vector2i(cell.x + dx, cell.y + dy), []):
				if c.distance_to(q) < gap:
					return true
	return false


static func _take(c: Vector2, taken: Dictionary) -> void:
	var cell := Vector2i(int(floor(c.x / 8.0)), int(floor(c.y / 8.0)))
	if not taken.has(cell):
		taken[cell] = []
	(taken[cell] as Array).append(c)


## A value in [0, 1) from a map point and a salt (deterministic, local).
static func hash01(p: Vector2, salt: int) -> float:
	var xi: int = roundi(p.x * 100.0)
	var zi: int = roundi(p.y * 100.0)
	var h: int = absi((xi * 73856093) ^ (zi * 19349663) ^ (salt * 83492791)) % 1000003
	return float(h) / 1000003.0


# ===========================================================================
# STREET TREES
# ===========================================================================

## Every street tree of the map (cached per MapData): [Vector3 base, String kind, int road id, String region,
## float height, float yaw, bool wide]. The grass pits under them are RoadDress's own (_build_street_trees).
static func street_trees(md: MapData) -> Array:
	if _trees_md == md:
		return _trees
	MapBuilder._prepare_road_index(md)
	MapBuilder._prepare_palm_index(md)
	var ctx: Dictionary = _context(md)
	var by_region: Dictionary = {}
	for r: Dictionary in md.roads():
		var verge: String = str(r.get("verge", ""))
		if not (verge in ["broadleaf", "shade"]) or int(r.get("lanes", 0)) <= 0 or bool(r.get("bridge", false)):
			continue
		var reg: String = str(r.get("region", ""))
		if not by_region.has(reg):
			by_region[reg] = []
		(by_region[reg] as Array).append(r)
	var out: Array = []
	var regions: Array = by_region.keys()
	regions.sort()
	for reg: String in regions:
		var factor: float = 1.0
		var got: Array = []
		for _round: int in range(5):
			got = _region_trees(by_region[reg], reg, factor, ctx)
			var n_broad: int = 0
			for t: Array in got:
				if String(t[1]) == "broadleaf":
					n_broad += 1
			if n_broad <= MAX_BROADLEAF_PER_REGION:
				break
			factor *= float(n_broad) / float(MAX_BROADLEAF_PER_REGION) * 1.02
		out.append_array(got)
	_trees_md = md
	_trees = out
	return out


static func _region_trees(roads: Array, region: String, factor: float, ctx: Dictionary) -> Array:
	var out: Array = []
	var taken: Dictionary = {}
	for r: Dictionary in roads:
		var shade: bool = str(r.get("verge", "")) == "shade"
		var pts: PackedVector2Array = MapData.poly(r.get("points", []))
		if pts.size() < 2:
			continue
		var gap: float = float(r.get("verge_gap", SHADE_GAP if shade else BROADLEAF_GAP)) * (1.0 if shade else factor)
		var tunnel: bool = not shade and gap < TUNNEL_GAP_MAX
		var out_d: float = float(r.get("width", 6.0)) * 0.5 + (SHADE_EDGE_OUT if shade else TREE_EDGE_OUT)
		var own: int = int(r.get("id", 0))
		var sides: Array = [-1.0, 1.0]
		if shade:
			sides = [1.0 if MapBuilder._east_side_index(pts) == 1 else -1.0]
		var s_next: float = gap * 0.5
		var acc: float = 0.0
		var k: int = 0
		for i: int in range(pts.size() - 1):
			var a: Vector2 = pts[i]
			var seg: Vector2 = pts[i + 1] - a
			var len: float = seg.length()
			if len < 0.01:
				continue
			var d: Vector2 = seg / len
			var nrm := Vector2(-d.y, d.x)
			while s_next <= acc + len:
				var q: Vector2 = a + d * (s_next - acc)
				var run_skip: bool = tunnel and hash01(Vector2(float(own % 100000), float(k / TUNNEL_RUN)), 5) < 0.12
				for sgn: float in sides:
					var c: Vector2 = q + nrm * (out_d * sgn)
					if run_skip or _taken(c, taken, TREE_MIN_GAP) or near_cine(c, TREE_CINE_CLEAR, ctx) or not spot_ok(c, own, ctx):
						continue
					_take(c, taken)
					var hmin: float = 12.0 if shade else 8.0
					var hmax: float = 15.0 if shade else 12.0
					if tunnel:
						hmin = 8.0
						hmax = 10.0
					var h: float = lerpf(hmin, hmax, hash01(c, 1))
					out.append([Vector3(c.x, 0.0, c.y), "shade" if shade else ("tunnel" if tunnel else "broadleaf"), own, region, h, hash01(c, 2) * TAU])
				s_next += gap
				k += 1
			acc += len
	for t: Array in out:
		if String(t[1]) == "tunnel":
			t[1] = "broadleaf"
			t.append(true)   # tunnel crowns are wider (7.5 m apart, touching)
		else:
			t.append(false)
	return out


func _build_street_trees(md: MapData) -> void:
	var by_kind: Dictionary = {"broadleaf": [], "shade": []}
	for t: Array in street_trees(md):
		var p: Vector3 = t[0]
		var h: float = t[4]
		var wide: float = 1.25 if bool(t[6]) else 1.0
		var unit: float = 10.0 if String(t[1]) == "broadleaf" else 13.0
		var s: float = h / unit
		var basis := Basis(Vector3.UP, float(t[5])).scaled(Vector3(s * wide * lerpf(0.9, 1.1, hash01(Vector2(p.x, p.z), 3)), s, s * wide))
		(by_kind[String(t[1])] as Array).append(Transform3D(basis, p))
	_build_tree_pits(md)
	counts["broadleaf"] = (by_kind["broadleaf"] as Array).size()
	counts["shade"] = (by_kind["shade"] as Array).size()
	_cells("StreetTrees_broadleaf", broadleaf_mesh(), by_kind["broadleaf"], TREE_RANGE, true)
	_cells("StreetTrees_shade", rain_tree_mesh(), by_kind["shade"], TREE_RANGE, true)


## A 1.2 m grass square under each broadleaf tree whose pit lies wholly on its road's apron (kerb + walk, off every
## carriageway and water; a tree beyond the apron stands on bare ground and gets none). Shade trees stand on the grass verge already.
func _build_tree_pits(md: MapData) -> void:
	var by_id: Dictionary = {}
	for r: Dictionary in md.roads():
		by_id[int(r.get("id", 0))] = r
	var h: float = TREE_PIT_M * 0.5
	var y: float = MapBuilder.APRON_Y + 0.002
	_col(_lawn, Color.WHITE)   # the lawn batch carries vertex colours (the median lawns set white too)
	for t: Array in street_trees(md):
		var r: Dictionary = by_id.get(int(t[2]), {})
		if String(t[1]) != "broadleaf" or r.is_empty():
			continue
		if TREE_EDGE_OUT + h > MapBuilder.KERB_W + float(r.get("walk", MapBuilder.APRON_W)):
			continue
		var p: Vector3 = t[0]
		var q := PackedVector2Array([Vector2(p.x - h, p.z - h), Vector2(p.x + h, p.z - h), Vector2(p.x + h, p.z + h), Vector2(p.x - h, p.z + h)])
		if not _pit_on_apron(q):
			continue
		MapBuilder._quad(_lawn, Vector3(q[0].x, y, q[0].y), Vector3(q[1].x, y, q[1].y), Vector3(q[2].x, y, q[2].y), Vector3(q[3].x, y, q[3].y),
			q[0] * 0.5, q[1] * 0.5, q[2] * 0.5, q[3] * 0.5, Vector3.UP)
		tree_pits.append(q)
	counts["tree_pits"] = tree_pits.size()


## False when a corner of the pit square lies over water, where MapBuilder skips the apron pieces (a pit would float
## on bare ground). No corner reaches a carriageway: a tree keeps 1 m from its own and 1.5 m from any other (spot_ok),
## a corner is 0.85 m from the tree.
static func _pit_on_apron(q: PackedVector2Array) -> bool:
	for c: Vector2 in q:
		for wi: int in _water_hash().get(MapBuilder._cell(c), []):
			var w: Array = MapBuilder._palm_water[wi]
			if (w[1] as Rect2).has_point(c) and Geometry2D.is_point_in_polygon(c, w[0]):
				return false
	return true


## Small props cast no shadow (a shadow caster is drawn again in every shadow cascade it falls in): the node's own
## shadow off and CityProps' "Shadow" child removed.
static func _no_shadow(mmi: MultiMeshInstance3D) -> MultiMeshInstance3D:
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sh: Node = mmi.get_node_or_null("Shadow")
	if sh:
		mmi.remove_child(sh)
		sh.free()
	return mmi


## One MultiMeshInstance3D per CELL m cell of the transforms (named <prefix>_<cx>_<cz>), visibility `range_m`.
func _cells(prefix: String, mesh: Mesh, xforms: Array, range_m: float, shadow: bool) -> int:
	var cells: Dictionary = {}
	for xf: Transform3D in xforms:
		var key := Vector2i(int(floor(xf.origin.x / CELL)), int(floor(xf.origin.z / CELL)))
		if not cells.has(key):
			cells[key] = []
		(cells[key] as Array).append(xf)
	var keys: Array = cells.keys()
	keys.sort()
	for key: Vector2i in keys:
		var mmi: MultiMeshInstance3D = CityProps.multimesh(self, mesh, cells[key], range_m)
		mmi.name = "%s_%d_%d" % [prefix, key.x, key.y]
		if not shadow:   # CityProps casts up to its SHADOW_MAX_M (the node itself, or its "Shadow" child for long ranges)
			_no_shadow(mmi)
		mmi.multimesh.set_meta("cine_xforms", cells[key])
	return keys.size()


# ===========================================================================
# MEDIANS
# ===========================================================================

func _build_medians(md: MapData) -> void:
	var ctx: Dictionary = _context(md)
	var by_id: Dictionary = {}
	for r: Dictionary in md.roads():
		by_id[int(r.get("id", 0))] = r
	var soil := MapBuilder.Batch.new()
	var hedge := MapBuilder.Batch.new()
	var lawn: MapBuilder.Batch = _lawn   # already holds the tree pits (_build_tree_pits)
	var barrier := MapBuilder.Batch.new()
	var palms: Array = []
	var mounds: Array = []
	var shapes: Array = []
	var done: Dictionary = {}
	var name_lines: Dictionary = {}   # name -> [lines, widths, ids, segment hash] (`wide`)
	var ids: Array = by_id.keys()
	ids.sort()
	var by_name: Dictionary = {}
	for id: int in ids:
		var rn: Dictionary = by_id[id]
		if int(rn.get("lanes", 0)) > 0 and str(rn.get("name", "")) != "":
			if not by_name.has(rn["name"]):
				by_name[rn["name"]] = []
			(by_name[rn["name"]] as Array).append(rn)
	for id: int in ids:
		var r: Dictionary = by_id[id]
		if not r.has("median"):
			continue
		var kind: String = str(r["median"])
		var strip: Array = []
		var other_ids: Array = []
		if kind == "wide":
			# every `wide` way (Đường D1, paired or not, rs-data contract) fills its own inner side up to half the
			# distance to the nearest antiparallel way of the same name; the two halves meet on the centre line. The
			# lines of one name and their segment hash are built once (build time), the way's own line skipped.
			var nm: String = str(r.get("name", ""))
			if not name_lines.has(nm):
				var lines: Array = []
				var widths: Array = []
				var ids_n: Array = []
				var max_w: float = 0.0
				for o2: Dictionary in by_name.get(nm, []):
					lines.append(MapData.poly(o2.get("points", [])))
					widths.append(float(o2.get("width", 6.0)))
					ids_n.append(int(o2.get("id", 0)))
					max_w = maxf(max_w, float(o2.get("width", 6.0)))
				var reach: float = 40.0 + max_w + MapBuilder.KERB_W * 2.0 + 2.0
				name_lines[nm] = [lines, widths, ids_n, _segment_hash_multi(lines, reach)]
			var nl: Array = name_lines[nm]
			other_ids = nl[2]
			strip = median_strip(MapData.poly(r.get("points", [])), float(r.get("width", 6.0)), nl[0], nl[1], kind, ctx, true, nl[3], (nl[2] as Array).find(id))
		elif r.has("pair") and by_id.has(int(r["pair"])):
			var pid: int = int(r["pair"])
			var key := Vector2i(mini(id, pid), maxi(id, pid))
			if done.has(key):
				continue
			done[key] = true
			var o: Dictionary = by_id[pid]
			strip = median_strip(MapData.poly(r.get("points", [])), float(r.get("width", 6.0)), [MapData.poly(o.get("points", []))], [float(o.get("width", 6.0))], kind, ctx, false)
		else:
			continue
		var along: float = 0.0
		for piece: Array in strip:
			var q: PackedVector2Array = piece[0]
			median_quads.append([q, kind, id])
			var mid_a: Vector2 = (q[0] + q[3]) * 0.5
			var mid_b: Vector2 = (q[1] + q[2]) * 0.5
			var seg_len: float = mid_a.distance_to(mid_b)
			match kind:
				"planted":
					_flat(soil, q, MapBuilder.KERB_ABOVE_ROAD + MapBuilder.ROAD_Y - 0.02, SOIL)
					_hedge(hedge, q, 0.3, HEDGE_H)
				"barrier":
					var c: Vector2 = (mid_a + mid_b) * 0.5
					var dir: Vector2 = (mid_b - mid_a).normalized()
					_barrier_box(barrier, mid_a, mid_b, along)
					shapes.append([c, dir, seg_len])
				"wide":
					_flat(lawn, q, MapBuilder.KERB_ABOVE_ROAD + MapBuilder.ROAD_Y - 0.01, Color.WHITE)
					var w: float = q[0].distance_to(q[3]) * 2.0   # the whole median (this strip is its half)
					# the palms stand on the centre line (the strip's far edge eb, q[3] -> q[2]); of the two halves only
					# the way with the lower id plants them
					var own_row: bool = piece.size() > 2 and id < int(other_ids[int(piece[2])])
					for k: int in range(int(floor(along / MEDIAN_PALM_EVERY)) + 1, int(floor((along + seg_len) / MEDIAN_PALM_EVERY)) + 1):
						var t: float = (float(k) * MEDIAN_PALM_EVERY - along) / maxf(0.01, seg_len)
						var p: Vector2 = q[3].lerp(q[2], t)
						if w > 3.0 and own_row:
							palms.append(Transform3D(Basis(Vector3.UP, hash01(p, 7) * TAU), Vector3(p.x, 0.12, p.y)))
					for k: int in range(int(floor((along + 6.0) / MEDIAN_MOUND_EVERY)) + 1, int(floor((along + 6.0 + seg_len) / MEDIAN_MOUND_EVERY)) + 1):
						var t2: float = (float(k) * MEDIAN_MOUND_EVERY - 6.0 - along) / maxf(0.01, seg_len)
						var p2: Vector2 = mid_a.lerp(mid_b, t2)
						# the mounds alternate halves (even k on the lower id's half) so the median keeps one per 12 m
						if w > 4.0 and (k % 2 == 0) == own_row:
							var sc: float = lerpf(0.8, 1.3, hash01(p2, 8))
							mounds.append(Transform3D(Basis.IDENTITY.scaled(Vector3(sc, sc * 0.8, sc)), Vector3(p2.x, 0.1, p2.y)))
			along += seg_len
	var m: Dictionary = MapBuilder.materials()
	_add_mesh(soil, CityProps.material(), "MedianSoil", false)
	_add_mesh(hedge, CityProps.material(), "MedianHedges", false)
	_add_mesh(lawn, m["park"], "MedianLawns", false)
	var bmi: MeshInstance3D = _add_mesh(barrier, _chevron_material(), "MedianBarrier", false)
	if bmi and not shapes.is_empty():
		barrier_body = StaticBody3D.new()
		barrier_body.name = "MedianBarrierBody"
		for s: Array in shapes:
			var box := BoxShape3D.new()
			box.size = Vector3(BARRIER_W, BARRIER_H, float(s[2]))
			var cs := CollisionShape3D.new()
			cs.shape = box
			var c: Vector2 = s[0]
			var dir: Vector2 = s[1]
			cs.transform = Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.y)), Vector3(c.x, MapBuilder.ROAD_Y + BARRIER_H * 0.5, c.y))
			barrier_body.add_child(cs)
		add_child(barrier_body)
	if not palms.is_empty():
		CityProps.multimesh(self, CityProps.date_palm_mesh(5.0), palms, PROP_RANGE).name = "MedianPalms"
	if not mounds.is_empty():
		_no_shadow(CityProps.multimesh(self, mound_mesh(), mounds, PROP_RANGE)).name = "MedianMounds"
	counts["median_pieces"] = median_quads.size()
	counts["barrier_shapes"] = shapes.size()
	counts["median_palms"] = palms.size()
	median_palms = palms
	counts["median_mounds"] = mounds.size()


## The strip between the inner kerbs of carriageway A and the nearest of the ways `others` (their widths in `widths`):
## map-plane quads [a_i, a_i+1, b_i+1, b_i] with the kind, sampled every MEDIAN_STEP_M along A where an other way runs
## beside it within the kind's width range, outside every junction disc, the campus plot and 45 m of a cinematic stage.
## half: one-sided (a `wide` way): only antiparallel ways count, and the strip stops half way across. pre_hash: a
## _segment_hash_multi of `others` built by the caller (its cell at least the reach), skip: an index of `others` to
## ignore (the way itself). A piece is [quad, kind, index of the other way hit].
static func median_strip(a_pts: PackedVector2Array, a_w: float, others: Array, widths: Array, kind: String, ctx: Dictionary, half: bool = false, pre_hash: Dictionary = {}, skip: int = -1) -> Array:
	var out: Array = []
	if a_pts.size() < 2 or others.is_empty():
		return out
	var max_gap: float = {"planted": 6.0, "barrier": 3.0, "wide": 40.0}.get(kind, 6.0)
	var rs: PackedVector2Array = MapBuilder._resample(a_pts, MEDIAN_STEP_M)
	var ha: float = a_w * 0.5 + MapBuilder.KERB_W
	var max_hb: float = 0.0
	for w: float in widths:
		max_hb = maxf(max_hb, w * 0.5 + MapBuilder.KERB_W)
	var reach: float = max_gap + ha + max_hb + 2.0
	var seg_hash: Dictionary = pre_hash if not pre_hash.is_empty() and float(pre_hash["cell"]) >= reach else _segment_hash_multi(others, reach)
	var prev: Variant = null
	for i: int in range(rs.size()):
		var p: Vector2 = rs[i]
		var d: Vector2 = (rs[mini(i + 1, rs.size() - 1)] - rs[maxi(i - 1, 0)]).normalized()
		var nrm := Vector2(-d.y, d.x)
		var hit: Array = _closest_multi(p, others, seg_hash, reach, d if half else Vector2.ZERO, skip)
		var ok: bool = not hit.is_empty()
		if ok:
			var q: Vector2 = hit[0]
			var hb: float = float(widths[int(hit[1])]) * 0.5 + MapBuilder.KERB_W
			var v: Vector2 = q - p
			var dist: float = v.length()
			ok = dist > 0.01
			if ok:
				var side: float = signf(nrm.dot(v))
				var gap: float = dist - ha - hb
				ok = absf(nrm.dot(v / dist)) > 0.85 and gap > 0.2 and gap < max_gap
				if ok:
					var ea: Vector2 = p + nrm * side * ha
					var eb: Vector2 = q - v / dist * hb
					if half:
						eb = (ea + eb) * 0.5
					var mid: Vector2 = (ea + eb) * 0.5
					# a road crossing the median off a junction disc (a U-turn cut) breaks the strip too
					ok = MapBuilder._disc_edge_dist(mid) > 0.5 and _clear_of(mid, ctx) and not MapBuilder._near_carriageway(mid, 0.3)
					if ok and prev != null:
						var pv: Array = prev
						out.append([PackedVector2Array([pv[0], ea, eb, pv[1]]), kind, int(hit[1])])
					prev = [ea, eb] if ok else null
		if not ok:
			prev = null
	return out


## Segments of several polylines by `cell`-sized grid cell: Vector2i -> Array[Vector2i(polyline, segment)].
static func _segment_hash_multi(lines: Array, cell: float) -> Dictionary:
	var h: Dictionary = {"cell": cell}
	for li: int in range(lines.size()):
		var pts: PackedVector2Array = lines[li]
		for i: int in range(pts.size() - 1):
			var lo: Vector2 = pts[i].min(pts[i + 1])
			var hi: Vector2 = pts[i].max(pts[i + 1])
			for cx: int in range(int(floor(lo.x / cell)), int(floor(hi.x / cell)) + 1):
				for cz: int in range(int(floor(lo.y / cell)), int(floor(hi.y / cell)) + 1):
					var k := Vector2i(cx, cz)
					if not h.has(k):
						h[k] = []
					(h[k] as Array).append(Vector2i(li, i))
	return h


## [closest point, polyline index] among the hashed segments near `p` (within about `reach`), [] when none. A non-zero
## `against` keeps only segments running the other way (dot < -0.3).
static func _closest_multi(p: Vector2, lines: Array, h: Dictionary, reach: float, against: Vector2, skip: int = -1) -> Array:
	var cell: float = h["cell"]
	var c := Vector2i(int(floor(p.x / cell)), int(floor(p.y / cell)))
	var best: float = reach * reach * 4.0
	var out: Array = []
	for dx: int in [-1, 0, 1]:
		for dz: int in [-1, 0, 1]:
			for sv: Vector2i in h.get(Vector2i(c.x + dx, c.y + dz), []):
				if sv.x == skip:
					continue
				var pts: PackedVector2Array = lines[sv.x]
				var a: Vector2 = pts[sv.y]
				var b: Vector2 = pts[sv.y + 1]
				if against != Vector2.ZERO and (b - a).normalized().dot(against) > -0.3:
					continue
				var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, a, b)
				var dd: float = q.distance_squared_to(p)
				if dd < best:
					best = dd
					out = [q, sv.x]
	return out


## Segments of `pts` by `cell`-sized grid cell (every cell a segment's box touches): Vector2i -> Array[int].
static func _segment_hash(pts: PackedVector2Array, cell: float) -> Dictionary:
	var h: Dictionary = {"cell": cell}
	for i: int in range(pts.size() - 1):
		var lo: Vector2 = pts[i].min(pts[i + 1])
		var hi: Vector2 = pts[i].max(pts[i + 1])
		for cx: int in range(int(floor(lo.x / cell)), int(floor(hi.x / cell)) + 1):
			for cz: int in range(int(floor(lo.y / cell)), int(floor(hi.y / cell)) + 1):
				var k := Vector2i(cx, cz)
				if not h.has(k):
					h[k] = []
				(h[k] as Array).append(i)
	return h


## The closest point of `pts` to `p` among the segments hashed near it (within about `reach`); `p` itself when none.
static func _closest_hashed(p: Vector2, pts: PackedVector2Array, h: Dictionary, reach: float) -> Vector2:
	var cell: float = h["cell"]
	var c := Vector2i(int(floor(p.x / cell)), int(floor(p.y / cell)))
	var best: float = INF
	var at: Vector2 = p
	for dx: int in [-1, 0, 1]:
		for dz: int in [-1, 0, 1]:
			for i: int in h.get(Vector2i(c.x + dx, c.y + dz), []):
				var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, pts[i], pts[i + 1])
				var dd: float = q.distance_squared_to(p)
				if dd < best:
					best = dd
					at = q
	return at if best <= reach * reach * 4.0 else p


static func _nearest_point_dist(p: Vector2, pts: PackedVector2Array) -> float:
	var best: float = INF
	for q: Vector2 in pts:
		best = minf(best, q.distance_squared_to(p))
	return sqrt(best) if best < INF else 0.0


static func _closest_on(p: Vector2, pts: PackedVector2Array) -> Vector2:
	var best: float = INF
	var at: Vector2 = pts[0]
	for i: int in range(pts.size() - 1):
		var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, pts[i], pts[i + 1])
		var d: float = q.distance_squared_to(p)
		if d < best:
			best = d
			at = q
	return at


## Outside the campus plot / BE6 ring and 45 m of every cinematic stage.
static func _clear_of(c: Vector2, ctx: Dictionary) -> bool:
	if near_cine(c, CINE_CLEAR, ctx):
		return false
	for p: Array in ctx["no_go"]:
		if (p[1] as Rect2).has_point(c) and Geometry2D.is_point_in_polygon(c, p[0]):
			return false
	return true


# ===========================================================================
# MINI ROUNDABOUTS
# ===========================================================================

func _build_roundabouts(md: MapData) -> void:
	var lm: Variant = md.landmark("mini_roundabouts")
	if not (lm is Array):
		return
	var ctx: Dictionary = _context(md)
	var ring := MapBuilder.Batch.new()
	var bed := MapBuilder.Batch.new()
	for e: Variant in lm:
		if not (e is Array) or (e as Array).size() < 2:
			continue
		var c := Vector2(float(e[0]), float(e[1]))
		if not _clear_of(c, {"cine": ctx["cine"], "no_go": []}):
			continue
		var rr: float = float(e[2]) if (e as Array).size() >= 3 and float(e[2]) > 1.0 else ROUNDABOUT_R   # the island radius of the data (about 2.7 m)
		roundabouts.append(Vector3(c.x, c.y, rr))
		var segs: int = 24
		var y_top: float = MapBuilder.ROAD_Y + MapBuilder.KERB_ABOVE_ROAD
		for k: int in range(segs):
			var a0: float = TAU * float(k) / float(segs)
			var a1: float = TAU * float(k + 1) / float(segs)
			var o0 := Vector2(cos(a0), sin(a0))
			var o1 := Vector2(cos(a1), sin(a1))
			var r_in: float = rr - 0.3
			var u0: float = a0 * rr * 0.5
			var u1: float = a1 * rr * 0.5
			var po0: Vector2 = c + o0 * rr
			var po1: Vector2 = c + o1 * rr
			var pi0: Vector2 = c + o0 * r_in
			var pi1: Vector2 = c + o1 * r_in
			MapBuilder._quad(ring, Vector3(po0.x, y_top, po0.y), Vector3(po1.x, y_top, po1.y), Vector3(pi1.x, y_top, pi1.y), Vector3(pi0.x, y_top, pi0.y),
				Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 0.3), Vector2(u0, 0.3), Vector3.UP)
			MapBuilder._quad(ring, Vector3(po0.x, MapBuilder.ROAD_Y - 0.02, po0.y), Vector3(po1.x, MapBuilder.ROAD_Y - 0.02, po1.y), Vector3(po1.x, y_top, po1.y), Vector3(po0.x, y_top, po0.y),
				Vector2(u0, 0.5), Vector2(u1, 0.5), Vector2(u1, 0.4), Vector2(u0, 0.4), Vector3(o0.x + o1.x, 0.0, o0.y + o1.y))
			# the bed: soil wedge, then a ring of flowers and a green centre
			_tri_col(bed, Vector3(c.x, y_top - 0.01, c.y), Vector3(pi0.x, y_top - 0.01, pi0.y), Vector3(pi1.x, y_top - 0.01, pi1.y), HEDGE)
		# flowers: small coloured blobs on the bed (deterministic)
		var flowers: Array = [Color("#D7263D"), Color("#F6C945"), Color("#E0389A"), Color("#F28C28")]
		for f: int in range(24):
			var ang: float = TAU * float(f) / 24.0
			var rad: float = (rr - 0.8) * (0.55 + 0.4 * hash01(c, 20 + f))
			var p: Vector2 = c + Vector2(cos(ang), sin(ang)) * rad
			_blob(bed, Vector3(p.x, y_top, p.y), 0.35, 0.3, flowers[f % flowers.size()])
		_blob(bed, Vector3(c.x, y_top, c.y), rr * 0.3, 0.9, HEDGE)
	var m: Dictionary = MapBuilder.materials()
	_add_mesh(ring, m["kerb_paint"], "RoundaboutKerbs", false)
	_add_mesh(bed, CityProps.material(), "RoundaboutBeds", false)
	counts["roundabouts"] = roundabouts.size()


# ===========================================================================
# THE RING ROAD 3 BELT
# ===========================================================================

func _build_belt(md: MapData) -> void:
	var deck: Array = []
	for r: Dictionary in md.roads():
		if r.has("deck_h"):
			deck.append(MapData.poly(r.get("points", [])))
	if deck.size() < 2:
		return
	var ctx: Dictionary = _context(md)
	var a_pts: PackedVector2Array = deck[0]
	var b_pts: PackedVector2Array = deck[1]
	var axis: Vector2 = BELT_TO - BELT_FROM
	var axis_len: float = axis.length()
	var rs: PackedVector2Array = MapBuilder._resample(a_pts, BELT_EVERY)
	var b_hash: Dictionary = _segment_hash(b_pts, 80.0)
	var trees: Array = []
	var taken: Dictionary = {}
	var fence := MapBuilder.Batch.new()
	var prev_f: Array = [null, null]
	for i: int in range(rs.size()):
		var p: Vector2 = rs[i]
		var t: float = (p - BELT_FROM).dot(axis) / (axis_len * axis_len)
		if t < 0.0 or t > 1.0:
			prev_f = [null, null]
			continue
		var q: Vector2 = _closest_hashed(p, b_pts, b_hash, 80.0)
		var mid: Vector2 = (p + q) * 0.5
		var d: Vector2 = (rs[mini(i + 1, rs.size() - 1)] - rs[maxi(i - 1, 0)]).normalized()
		var nrm := Vector2(-d.y, d.x)
		for si: int in range(2):
			var sgn: float = -1.0 if si == 0 else 1.0
			for row: float in BELT_ROWS:
				var c: Vector2 = mid + nrm * row * sgn + d * (2.5 if row > 25.0 else 0.0)
				if _taken(c, taken, TREE_MIN_GAP) or not spot_ok(c, -1, ctx, 6.0):
					continue
				_take(c, taken)
				belt_points.append(c)
				var h: float = lerpf(8.0, 11.0, hash01(c, 4))
				var s: float = h / 10.0
				trees.append(Transform3D(Basis(Vector3.UP, hash01(c, 5) * TAU).scaled(Vector3(s, s, s)), Vector3(c.x, 0.0, c.y)))
			var fp: Vector2 = mid + nrm * FENCE_AT * sgn
			var f_ok: bool = not MapBuilder._near_carriageway(fp, 1.0) and spot_ok(fp, -1, {"keep": [], "no_go": ctx["no_go"], "cine": ctx["cine"], "cine_cells": ctx["cine_cells"]}, 0.0)
			if f_ok and prev_f[si] != null:
				var a: Vector2 = prev_f[si]
				fence_quads.append(PackedVector2Array([a, fp]))
				var len: float = a.distance_to(fp)
				MapBuilder._quad(fence, Vector3(a.x, 0.0, a.y), Vector3(fp.x, 0.0, fp.y), Vector3(fp.x, FENCE_H, fp.y), Vector3(a.x, FENCE_H, a.y),
					Vector2(0, FENCE_H * 2.0), Vector2(len * 2.0, FENCE_H * 2.0), Vector2(len * 2.0, 0), Vector2(0, 0), Vector3(nrm.x, 0.0, nrm.y) * sgn)
			prev_f[si] = fp if f_ok else null
	counts["belt_trees"] = trees.size()
	counts["fence_pieces"] = fence_quads.size()
	_cells("BeltTrees", broadleaf_mesh(), trees, TREE_RANGE, true)
	_add_mesh(fence, _fence_material(), "BeltFence", false)


# ===========================================================================
# SIGNS
# ===========================================================================

func _build_signs(md: MapData) -> void:
	var ctx: Dictionary = _context(md)
	var route: PackedVector2Array = md.route_points(100.0)
	var cands: Array = []   # [route distance, Vector2 base, Vector2 facing, String text]
	var seen: Dictionary = {}
	var vgp: Array = []
	for r: Dictionary in md.roads():
		if MapBuilder.is_vgp_road(r) and str(r.get("name", "")) != "" and int(r.get("lanes", 0)) > 0:
			vgp.append(r)
	for r: Dictionary in vgp:
		var pts: PackedVector2Array = MapData.poly(r.get("points", []))
		var half: float = float(r.get("width", 6.0)) * 0.5
		var name: String = str(r.get("name", ""))
		var near_discs: Array = []
		for key: Vector2i in MapBuilder._cells_of_box(MapBuilder._bbox(pts), MapBuilder._max_disc_r + 2.0):
			near_discs.append_array(MapBuilder._disc_hash.get(key, []))
		for di: int in near_discs:
			var dc: Vector2 = MapBuilder._discs[di][0]
			var dr: float = MapBuilder._discs[di][1]
			if not MapBuilder._bbox(pts).grow(dr + 2.0).has_point(dc):
				continue
			var best: float = INF
			var bi: int = -1
			for i: int in range(pts.size() - 1):
				var dd: float = MapBuilder._dist_point_segment(dc, pts[i], pts[i + 1])
				if dd < best:
					best = dd
					bi = i
			if best > 0.7:
				continue
			var key: String = "%s|%d|%d" % [name, roundi(dc.x), roundi(dc.y)]
			if seen.has(key):
				continue
			seen[key] = true
			# leave the disc along the road (the direction away from the junction), stand on the right-hand verge
			var a: Vector2 = pts[bi]
			var c: Vector2 = pts[bi + 1]
			var d: Vector2 = (c - a).normalized()
			if (c - dc).length() < (a - dc).length():
				d = -d
			var base: Vector2 = dc + d * (dr + 2.0) + Vector2(d.y, -d.x) * (half + 1.0)
			if not spot_ok(base, int(r.get("id", 0)), {"keep": ctx["keep"], "keep_cells": ctx["keep_cells"], "no_go": ctx["no_go"], "cine": ctx["cine"], "cine_cells": ctx["cine_cells"]}, 0.0) or not furniture_ok(base):
				continue
			var rd: float = _nearest_point_dist(base, route)
			cands.append([rd, base, d, name.to_upper()])
	cands.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]) or (float(x[0]) == float(y[0]) and String(x[3]) < String(y[3])))
	var xfs: Array = []
	var taken: Dictionary = {}
	for cd: Array in cands:
		if plates.size() >= MAX_PLATES:
			break
		var base: Vector2 = cd[1]
		if _taken(base, taken, 1.5):
			continue
		_take(base, taken)
		var d: Vector2 = cd[2]
		var yaw: float = atan2(d.x, d.y)   # the plate runs along the road
		xfs.append(Transform3D(Basis(Vector3.UP, yaw), Vector3(base.x, 0.0, base.y)))
		plates.append([Vector3(base.x, 0.0, base.y), String(cd[3])])
		for side: float in [1.0, -1.0]:
			var l := Label3D.new()
			l.text = String(cd[3])
			l.font_size = 40
			l.pixel_size = 0.0055
			l.modulate = Color(0.05, 0.05, 0.05)
			l.outline_size = 0
			l.double_sided = false
			l.shaded = false
			l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
			l.position = Vector3(base.x, 2.75, base.y) + Vector3(sin(yaw + PI * 0.5), 0.0, cos(yaw + PI * 0.5)) * 0.03 * side
			l.rotation = Vector3(0.0, yaw + PI * 0.5 + (0.0 if side > 0.0 else PI), 0.0)
			l.visibility_range_end = PLATE_RANGE
			l.visibility_range_end_margin = 5.0
			l.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			MapBuilder.as_world_label(l)
			add_child(l)
	if not xfs.is_empty():
		_no_shadow(CityProps.multimesh(self, plate_mesh(), xfs, 120.0)).name = "StreetPlates"
	# "30" signs at the VGP entrances: VGP way ends that meet a bigger road
	var big: Array = []
	for r: Dictionary in md.roads():
		var cls: String = str(MapBuilder.CLASS_ALIAS.get(str(r.get("class", "")), str(r.get("class", ""))))
		if cls in ["primary", "secondary", "tertiary", "trunk"] and int(r.get("lanes", 0)) > 0:
			big.append(MapData.poly(r.get("points", [])))
	var ents: Array = []
	for r: Dictionary in vgp:
		var pts: PackedVector2Array = MapData.poly(r.get("points", []))
		for end: int in [0, pts.size() - 1]:
			var e: Vector2 = pts[end]
			var touches: bool = false
			for bp: PackedVector2Array in big:
				if MapBuilder._bbox(bp).grow(ENTRANCE_REACH).has_point(e) and MapBuilder._dist_polyline2(e, bp) < ENTRANCE_REACH:
					touches = true
					break
			if not touches:
				continue
			var inward: Vector2 = (pts[1] - pts[0]).normalized() if end == 0 else (pts[end - 1] - pts[end]).normalized()
			var half: float = float(r.get("width", 6.0)) * 0.5
			var p: Vector2 = e + inward * 18.0 + Vector2(inward.y, -inward.x) * (half + 1.3)
			ents.append([e.x, p, inward, int(r.get("id", 0))])
	ents.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
	var sxf: Array = []
	for en: Array in ents:
		if speed_signs.size() >= SPEED_SIGNS:
			break
		var p: Vector2 = en[1]
		var dup: bool = false
		for q: Vector3 in speed_signs:
			if Vector2(q.x, q.z).distance_to(p) < 120.0:
				dup = true
		if dup or not spot_ok(p, int(en[3]), {"keep": ctx["keep"], "keep_cells": ctx["keep_cells"], "no_go": ctx["no_go"], "cine": ctx["cine"], "cine_cells": ctx["cine_cells"]}, 0.0) or not furniture_ok(p):
			continue
		var inward: Vector2 = en[2]
		var yaw: float = atan2(-inward.x, -inward.y)   # the face looks back at the driver coming in
		speed_signs.append(Vector3(p.x, 0.0, p.y))
		sxf.append(Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, 0.0, p.y)))
		var l := Label3D.new()
		l.text = "30"
		l.font_size = 64
		l.pixel_size = 0.006
		l.modulate = Color(0.05, 0.05, 0.05)
		l.outline_size = 0
		l.double_sided = false
		l.shaded = false
		l.position = Vector3(p.x, 2.55, p.y) + Vector3(sin(yaw), 0.0, cos(yaw)) * 0.06
		l.rotation = Vector3(0.0, yaw, 0.0)
		l.visibility_range_end = 60.0
		l.visibility_range_end_margin = 6.0
		l.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		MapBuilder.as_world_label(l)   # world_name_labels: cinematics hide it like the plates
		add_child(l)
	if not sxf.is_empty():
		_no_shadow(CityProps.multimesh(self, speed_sign_mesh(), sxf, 160.0)).name = "SpeedSigns"
	counts["plates"] = plates.size()
	counts["speed_signs"] = speed_signs.size()


# ===========================================================================
# EV POSTS
# ===========================================================================

func _build_ev_posts(md: MapData) -> void:
	var ctx: Dictionary = _context(md)
	var post_xf: Array = []
	var marks := MapBuilder.Batch.new()
	var light := Vector2(3753.0, 97.0)
	var lp: Variant = md.landmark("light_park")
	if lp is Array and (lp as Array).size() >= 2:
		light = Vector2(float(lp[0]), float(lp[1]))
	# Hải Đăng: the park side (south, +z) between x 3900 and 4100; D2A: the outer side of the carriageway nearest the park
	var hd: Array = []
	var d2a: Array = []
	for r: Dictionary in md.roads():
		var n: String = str(r.get("name", ""))
		if n == "Đường Hải Đăng":
			hd.append(r)
		elif n == "Đường D2A" and r.has("median"):
			d2a.append(r)
	var placed_hd: int = _ev_row(hd, func(p: Vector2) -> bool: return p.x >= 3900.0 and p.x <= 4100.0, 1.0, EV_HAIDANG, Vector2(4000.0, -300.0), ctx, post_xf, marks)
	var placed_d2a: int = _ev_row(d2a, func(p: Vector2) -> bool: return p.distance_to(light) < 260.0, 0.0, EV_D2A, light, ctx, post_xf, marks)
	if not post_xf.is_empty():
		_no_shadow(CityProps.multimesh(self, ev_post_mesh(), post_xf, PROP_RANGE)).name = "EVPosts"
		var screens: MultiMeshInstance3D = _no_shadow(CityProps.multimesh(self, ev_screen_mesh(), post_xf, PROP_RANGE))
		screens.name = "EVScreens"
		screens.material_override = _glow_material(Color("#2F7BFF"))
		screens.add_to_group(ViceStyle.NEON_GROUP)
		screens.visible = false
	var m: Dictionary = MapBuilder.materials()
	_add_mesh(marks, m["road_marks"], "EVBayLines", false)
	counts["ev_posts"] = ev_posts.size()
	counts["ev_haidang"] = placed_hd
	counts["ev_d2a"] = placed_d2a


## `want` posts EV_BAY_M apart on the chosen side (1 = south / +z, 0 = away from the median pair) of the roads, in the
## stretch where `inside` holds, centred on the stretch point nearest `centre`; yellow bay lines on the road edge.
func _ev_row(roads: Array, inside: Callable, side_rule: float, want: int, centre: Vector2, ctx: Dictionary, xfs: Array, marks: MapBuilder.Batch) -> int:
	var cands: Array = []   # [distance to centre, Vector2 base, Vector2 dir, Vector2 out normal, float half]
	for r: Dictionary in roads:
		var pts: PackedVector2Array = MapBuilder._resample(MapData.poly(r.get("points", [])), EV_BAY_M)
		var half: float = float(r.get("width", 6.0)) * 0.5
		var sgn: float = 1.0
		if side_rule > 0.5:
			var sz: float = 0.0
			for i: int in range(pts.size() - 1):
				sz += (pts[i + 1] - pts[i]).normalized().x
			sgn = 1.0 if sz > 0.0 else -1.0   # +1 side normal z = d.x: south when positive
		else:
			sgn = 1.0
			var dict_pair: Variant = r.get("pair", null)
			if dict_pair != null:
				var o_pts: PackedVector2Array = PackedVector2Array()
				for o: Dictionary in roads:
					if int(o.get("id", 0)) == int(dict_pair):
						o_pts = MapData.poly(o.get("points", []))
				if o_pts.size() >= 2 and pts.size() >= 2:
					var mid: Vector2 = pts[pts.size() / 2]
					var d0: Vector2 = (pts[mini(pts.size() / 2 + 1, pts.size() - 1)] - pts[maxi(pts.size() / 2 - 1, 0)]).normalized()
					var n0 := Vector2(-d0.y, d0.x)
					sgn = -1.0 if MapBuilder._dist_polyline2(mid + n0 * 3.0, o_pts) < MapBuilder._dist_polyline2(mid - n0 * 3.0, o_pts) else 1.0
		for i: int in range(1, pts.size() - 1):
			var p: Vector2 = pts[i]
			if not inside.call(p):
				continue
			var d: Vector2 = (pts[i + 1] - pts[i - 1]).normalized()
			var nrm := Vector2(-d.y, d.x) * sgn
			var base: Vector2 = p + nrm * (half + MapBuilder.KERB_W + 0.9)
			cands.append([base.distance_to(centre), base, d, nrm, half, p, int(r.get("id", 0))])
	cands.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
	var placed: int = 0
	var taken: Dictionary = {}
	for cd: Array in cands:
		if placed >= want:
			break
		var base: Vector2 = cd[1]
		if _taken(base, taken, EV_BAY_M * 0.8) or not spot_ok(base, int(cd[6]), ctx, 6.0) or not furniture_ok(base):
			continue
		_take(base, taken)
		var d: Vector2 = cd[2]
		var nrm: Vector2 = cd[3]
		var yaw: float = atan2(-nrm.x, -nrm.y)   # the screen faces the road
		xfs.append(Transform3D(Basis(Vector3.UP, yaw), Vector3(base.x, 0.0, base.y)))
		ev_posts.append(Vector3(base.x, 0.0, base.y))
		# a yellow bay line on the road edge, 2 m into the carriageway, between this bay and the next
		var e: Vector2 = (cd[5] as Vector2) + nrm * (float(cd[4]) - 0.05) + d * EV_BAY_M * 0.5
		var e2: Vector2 = e - nrm * 2.0
		var w: Vector2 = d * 0.06
		var y: float = MapBuilder.ROAD_Y + MapBuilder.OVERLAY_LIFT * 2.0
		MapBuilder._quad(marks, Vector3(e.x - w.x, y, e.y - w.y), Vector3(e.x + w.x, y, e.y + w.y), Vector3(e2.x + w.x, y, e2.y + w.y), Vector3(e2.x - w.x, y, e2.y - w.y),
			Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN, Vector3.UP)
		placed += 1
	return placed


# ===========================================================================
# THE NGUYỄN VĂN TĂNG LIGHTS
# ===========================================================================

func _build_nvt_lights(md: MapData) -> void:
	var j: Variant = md.landmark("nvt_junction")
	if not (j is Dictionary) or not (j as Dictionary).has("lights") or not (j as Dictionary).has("centre"):
		return
	var lp: Array = j["lights"]
	var cp: Array = j["centre"]
	var p := Vector2(float(lp[0]), float(lp[1]))
	var c := Vector2(float(cp[0]), float(cp[1]))
	if not _clear_of(p, {"cine": NightRoads.cine_clear_points(), "no_go": []}):
		return
	var to_c: Vector2 = (c - p).normalized()
	var b := MapBuilder.Batch.new()
	var lens := MapBuilder.Batch.new()
	var pole_h: float = 6.0
	_box_col(b, Vector3(p.x, pole_h * 0.5, p.y), Vector3(0.22, pole_h, 0.22), 0.0, POLE_GREY)
	var arm_len: float = 5.0
	var arm_mid: Vector2 = p + to_c * arm_len * 0.5
	var yaw: float = atan2(to_c.x, to_c.y)
	_box_col(b, Vector3(arm_mid.x, pole_h - 0.25, arm_mid.y), Vector3(0.14, 0.14, arm_len), yaw, POLE_GREY)
	# heads: one at the arm tip facing the incoming Nguyễn Xiển traffic, one on the pole facing across
	var heads: Array = [[p + to_c * arm_len, yaw + PI, pole_h - 0.9], [p, yaw + PI * 0.5, 3.4]]
	for h: Array in heads:
		var hp: Vector2 = h[0]
		var hy: float = h[1]
		var at := Vector3(hp.x, float(h[2]), hp.y)
		_box_col(b, at, Vector3(0.38, 1.05, 0.28), hy, Color("#202226"))
		var fwd := Vector3(sin(hy), 0.0, cos(hy))
		var cols: Array = [Color("#5A1414"), Color("#5A4A14"), Color("#1F5A30")]
		for k: int in range(3):
			var lc: Vector3 = at + fwd * 0.15 + Vector3(0.0, 0.32 - 0.32 * float(k), 0.0)
			_box_col(b, lc, Vector3(0.22, 0.22, 0.03), hy, cols[k])   # the unlit lenses, day and night
			if k == 2:   # the green one glows at night only (vice_neon), just in front of its unlit lens
				_box_col(lens, lc + fwd * 0.02, Vector3(0.22, 0.22, 0.03), hy, Color("#3CFF7A"))
	_add_mesh(b, CityProps.material(), "NVTLights", true)
	var lmi: MeshInstance3D = _add_mesh(lens, CityProps.material(), "NVTLightsGreen", false)
	if lmi:
		lmi.material_override = _glow_material(Color("#3CFF7A"))
		lmi.add_to_group(ViceStyle.NEON_GROUP)
		lmi.visible = false
	counts["nvt_lights"] = 1


# ===========================================================================
# MESHES AND MATERIALS
# ===========================================================================

func _add_mesh(b: MapBuilder.Batch, mat: Material, nm: String, shadow: bool) -> MeshInstance3D:
	var mi: MeshInstance3D = MapBuilder._commit(b, mat, nm)
	if mi == null:
		return null
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = TREE_RANGE
	add_child(mi)
	return mi


static func _flat(b: MapBuilder.Batch, q: PackedVector2Array, y: float, col: Color) -> void:
	_col(b, col)
	MapBuilder._quad(b, Vector3(q[0].x, y, q[0].y), Vector3(q[1].x, y, q[1].y), Vector3(q[2].x, y, q[2].y), Vector3(q[3].x, y, q[3].y),
		q[0] / 3.0, q[1] / 3.0, q[2] / 3.0, q[3] / 3.0, Vector3.UP)


## A clipped hedge prism inside the median quad (inset `inset` m from both kerbs), `h` m tall, slightly varied green.
static func _hedge(b: MapBuilder.Batch, q: PackedVector2Array, inset: float, h: float) -> void:
	var a0: Vector2 = q[0].lerp(q[3], inset / maxf(0.01, q[0].distance_to(q[3])))
	var a1: Vector2 = q[3].lerp(q[0], inset / maxf(0.01, q[0].distance_to(q[3])))
	var b0: Vector2 = q[1].lerp(q[2], inset / maxf(0.01, q[1].distance_to(q[2])))
	var b1: Vector2 = q[2].lerp(q[1], inset / maxf(0.01, q[1].distance_to(q[2])))
	if q[0].distance_to(q[3]) < inset * 2.0 + 0.2:
		return
	var y0: float = MapBuilder.ROAD_Y + MapBuilder.KERB_ABOVE_ROAD - 0.02
	var top: float = y0 + h * lerpf(0.85, 1.1, hash01((q[0] + q[1]) * 0.5, 9))
	_col(b, HEDGE.lerp(LEAF_LIGHT, hash01(q[0], 10) * 0.5))
	MapBuilder._quad(b, Vector3(a0.x, top, a0.y), Vector3(b0.x, top, b0.y), Vector3(b1.x, top, b1.y), Vector3(a1.x, top, a1.y), Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN, Vector3.UP)
	var out_a := Vector3(a0.x - a1.x, 0.0, a0.y - a1.y)
	MapBuilder._quad(b, Vector3(a0.x, y0, a0.y), Vector3(b0.x, y0, b0.y), Vector3(b0.x, top, b0.y), Vector3(a0.x, top, a0.y), Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN, out_a)
	MapBuilder._quad(b, Vector3(a1.x, y0, a1.y), Vector3(b1.x, y0, b1.y), Vector3(b1.x, top, b1.y), Vector3(a1.x, top, a1.y), Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN, -out_a)


## A barrier box BARRIER_W x BARRIER_H from a to b on the median centre (chevron texture: u = metres / 2 along the
## sides, from `along`).
static func _barrier_box(b: MapBuilder.Batch, a: Vector2, c: Vector2, along: float) -> void:
	var d: Vector2 = (c - a).normalized()
	var n := Vector2(-d.y, d.x) * BARRIER_W * 0.5
	var y0: float = MapBuilder.ROAD_Y
	var y1: float = MapBuilder.ROAD_Y + BARRIER_H
	var u0: float = along * 0.5
	var u1: float = (along + a.distance_to(c)) * 0.5
	for s: float in [-1.0, 1.0]:
		var p0: Vector2 = a + n * s
		var p1: Vector2 = c + n * s
		MapBuilder._quad(b, Vector3(p0.x, y0, p0.y), Vector3(p1.x, y0, p1.y), Vector3(p1.x, y1, p1.y), Vector3(p0.x, y1, p0.y),
			Vector2(u0, 1.0), Vector2(u1, 1.0), Vector2(u1, 0.0), Vector2(u0, 0.0), Vector3(n.x * s, 0.0, n.y * s))
	var t0: Vector2 = a + n
	var t1: Vector2 = c + n
	var t2: Vector2 = c - n
	var t3: Vector2 = a - n
	MapBuilder._quad(b, Vector3(t0.x, y1, t0.y), Vector3(t1.x, y1, t1.y), Vector3(t2.x, y1, t2.y), Vector3(t3.x, y1, t3.y),
		Vector2(u0, 0.02), Vector2(u1, 0.02), Vector2(u1, 0.04), Vector2(u0, 0.04), Vector3.UP)


static func _col(b: MapBuilder.Batch, c: Color) -> void:
	b.col_on = true
	b.col = c
	b.st.set_color(c)


static func _tri_col(b: MapBuilder.Batch, p0: Vector3, p1: Vector3, p2: Vector3, c: Color) -> void:
	_col(b, c)
	MapBuilder._tri(b, p0, p1, p2, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector3.UP)


## A low faceted dome (6 sides) of radius r and height h standing at `at`, colour `c`.
static func _blob(b: MapBuilder.Batch, at: Vector3, r: float, h: float, c: Color) -> void:
	_col(b, c)
	var top := at + Vector3(0.0, h, 0.0)
	for k: int in range(6):
		var a0: float = TAU * float(k) / 6.0
		var a1: float = TAU * float(k + 1) / 6.0
		var p0: Vector3 = at + Vector3(cos(a0) * r, h * 0.35, sin(a0) * r)
		var p1: Vector3 = at + Vector3(cos(a1) * r, h * 0.35, sin(a1) * r)
		var g0: Vector3 = at + Vector3(cos(a0) * r * 0.8, 0.0, sin(a0) * r * 0.8)
		var g1: Vector3 = at + Vector3(cos(a1) * r * 0.8, 0.0, sin(a1) * r * 0.8)
		var out := Vector3(cos((a0 + a1) * 0.5), 0.6, sin((a0 + a1) * 0.5))
		MapBuilder._tri(b, top, p0, p1, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, out)
		MapBuilder._quad(b, g0, g1, p1, p0, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN, Vector3(out.x, 0.1, out.z))


## A box centred at `centre`, turned `yaw` about +Y, vertex colour `c`.
static func _box_col(b: MapBuilder.Batch, centre: Vector3, size: Vector3, yaw: float, c: Color) -> void:
	_col(b, c)
	var basis := Basis(Vector3.UP, yaw)
	var h: Vector3 = size * 0.5
	var corners: Array = []
	for i: int in range(8):
		var v := Vector3(h.x * (1.0 if i & 1 else -1.0), h.y * (1.0 if i & 2 else -1.0), h.z * (1.0 if i & 4 else -1.0))
		corners.append(centre + basis * v)
	# faces: y- / y+ (bit 1), z- / z+ (bit 2), x- / x+ (bit 0), corner loops in order
	var faces: Array = [[0, 1, 5, 4, Vector3(0, -1, 0)], [2, 3, 7, 6, Vector3(0, 1, 0)], [0, 1, 3, 2, Vector3(0, 0, -1)], [4, 5, 7, 6, Vector3(0, 0, 1)], [0, 2, 6, 4, Vector3(-1, 0, 0)], [1, 3, 7, 5, Vector3(1, 0, 0)]]
	for f: Array in faces:
		var want: Vector3 = basis * (f[4] as Vector3)
		MapBuilder._quad(b, corners[f[0]], corners[f[1]], corners[f[2]], corners[f[3]], Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN, want)


static func _chevron_material() -> StandardMaterial3D:
	if _mesh_cache.has("chevron_mat"):
		return _mesh_cache["chevron_mat"]
	var m := StandardMaterial3D.new()
	var t: Texture2D = FPTUCampusBuilder.load_texture("road_chevron.png")
	if t:
		m.albedo_texture = t
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	else:
		m.albedo_color = Color("#C8302C")
	m.roughness = 0.85
	_mesh_cache["chevron_mat"] = m
	return m


static func _fence_material() -> StandardMaterial3D:
	if _mesh_cache.has("fence_mat"):
		return _mesh_cache["fence_mat"]
	var m := StandardMaterial3D.new()
	var t: Texture2D = FPTUCampusBuilder.load_texture("road_fence.png")
	if t:
		m.albedo_texture = t
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.4
	else:
		m.albedo_color = Color("#4F8F5A")
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.7
	_mesh_cache["fence_mat"] = m
	return m


static func _glow_material(c: Color) -> StandardMaterial3D:
	var key: String = "glow_" + c.to_html()
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 1.6
	m.set_meta("vice_done", true)
	_mesh_cache[key] = m
	return m


## A rounded broadleaf street tree 10 m tall (scaled per instance): a brown trunk and a crown of five faceted lumps in
## three greens, one surface with vertex colours.
static func broadleaf_mesh() -> ArrayMesh:
	if _mesh_cache.has("broadleaf"):
		return _mesh_cache["broadleaf"]
	var b := MapBuilder.Batch.new()
	_trunk(b, 0.22, 4.2)
	var lumps: Array = [[Vector3(0.0, 6.6, 0.0), 3.0, LEAF], [Vector3(1.6, 6.0, 0.6), 2.1, LEAF_DARK], [Vector3(-1.4, 6.2, -0.9), 2.2, LEAF_DARK],
		[Vector3(0.5, 7.9, -0.8), 2.0, LEAF_LIGHT], [Vector3(-0.6, 5.6, 1.4), 1.9, LEAF]]
	for l: Array in lumps:
		_lump(b, l[0], float(l[1]), l[2])
	var mesh: ArrayMesh = b.st.commit()
	mesh.surface_set_material(0, CityProps.material())
	_mesh_cache["broadleaf"] = mesh
	return mesh


## A rain tree 13 m tall: a thick trunk forking at 4 m and a wide flat umbrella crown (radius about 6 m).
static func rain_tree_mesh() -> ArrayMesh:
	if _mesh_cache.has("rain"):
		return _mesh_cache["rain"]
	var b := MapBuilder.Batch.new()
	_trunk(b, 0.4, 6.0)
	var lumps: Array = [[Vector3(0.0, 9.5, 0.0), 4.2, LEAF], [Vector3(3.6, 9.0, 1.2), 3.0, LEAF_DARK], [Vector3(-3.4, 9.2, -1.4), 3.1, LEAF_DARK],
		[Vector3(1.0, 9.4, -3.6), 2.9, LEAF_LIGHT], [Vector3(-1.2, 9.0, 3.4), 2.9, LEAF], [Vector3(0.0, 11.2, 0.0), 2.6, LEAF_LIGHT]]
	for l: Array in lumps:
		_lump(b, l[0], float(l[1]), l[2], 0.55)
	var mesh: ArrayMesh = b.st.commit()
	mesh.surface_set_material(0, CityProps.material())
	_mesh_cache["rain"] = mesh
	return mesh


static func _trunk(b: MapBuilder.Batch, r: float, h: float) -> void:
	_col(b, BARK)
	for k: int in range(6):
		var a0: float = TAU * float(k) / 6.0
		var a1: float = TAU * float(k + 1) / 6.0
		var p0 := Vector3(cos(a0) * r, 0.0, sin(a0) * r)
		var p1 := Vector3(cos(a1) * r, 0.0, sin(a1) * r)
		var q0 := Vector3(cos(a0) * r * 0.6, h, sin(a0) * r * 0.6)
		var q1 := Vector3(cos(a1) * r * 0.6, h, sin(a1) * r * 0.6)
		MapBuilder._quad(b, p0, p1, q1, q0, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN, Vector3(cos((a0 + a1) * 0.5), 0.0, sin((a0 + a1) * 0.5)))


## A faceted lump (8 x 4 sphere, squashed by `flat` in y) of radius r at c.
static func _lump(b: MapBuilder.Batch, c: Vector3, r: float, col: Color, flat: float = 0.8) -> void:
	var rings: int = 4
	var segs: int = 8
	for i: int in range(rings):
		var t0: float = PI * float(i) / float(rings)
		var t1: float = PI * float(i + 1) / float(rings)
		_col(b, col.darkened(0.12 * float(i) / float(rings)))
		for k: int in range(segs):
			var a0: float = TAU * float(k) / float(segs)
			var a1: float = TAU * float(k + 1) / float(segs)
			var p00: Vector3 = c + Vector3(sin(t0) * cos(a0) * r, cos(t0) * r * flat, sin(t0) * sin(a0) * r)
			var p01: Vector3 = c + Vector3(sin(t0) * cos(a1) * r, cos(t0) * r * flat, sin(t0) * sin(a1) * r)
			var p10: Vector3 = c + Vector3(sin(t1) * cos(a0) * r, cos(t1) * r * flat, sin(t1) * sin(a0) * r)
			var p11: Vector3 = c + Vector3(sin(t1) * cos(a1) * r, cos(t1) * r * flat, sin(t1) * sin(a1) * r)
			var out: Vector3 = ((p00 + p01 + p10 + p11) * 0.25 - c)
			if i == 0:
				MapBuilder._tri(b, p00, p10, p11, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, out)
			elif i == rings - 1:
				MapBuilder._tri(b, p00, p01, p10, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, out)
			else:
				MapBuilder._quad(b, p00, p01, p11, p10, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN, out)


## A rounded shrub mound (radius 1.6 m, 1 m tall) for the wide median.
static func mound_mesh() -> ArrayMesh:
	if _mesh_cache.has("mound"):
		return _mesh_cache["mound"]
	var b := MapBuilder.Batch.new()
	_lump(b, Vector3(0.0, 0.0, 0.0), 1.6, HEDGE, 0.6)
	var mesh: ArrayMesh = b.st.commit()
	mesh.surface_set_material(0, CityProps.material())
	_mesh_cache["mound"] = mesh
	return mesh


## Street-name plate: a 3 m grey pole and a yellow plate 1.4 x 0.32 m at 2.75 m running along +Z (the road).
static func plate_mesh() -> ArrayMesh:
	if _mesh_cache.has("plate"):
		return _mesh_cache["plate"]
	var b := MapBuilder.Batch.new()
	_box_col(b, Vector3(0.0, 1.5, 0.0), Vector3(0.08, 3.0, 0.08), 0.0, POLE_GREY)
	_box_col(b, Vector3(0.0, 2.75, 0.0), Vector3(0.04, 0.32, 1.4), 0.0, YELLOW)
	var mesh: ArrayMesh = b.st.commit()
	mesh.surface_set_material(0, CityProps.material())
	_mesh_cache["plate"] = mesh
	return mesh


## A round "30" sign: a grey pole and a white disc with a red ring at 2.55 m, the face toward +Z.
static func speed_sign_mesh() -> ArrayMesh:
	if _mesh_cache.has("speed"):
		return _mesh_cache["speed"]
	var b := MapBuilder.Batch.new()
	_box_col(b, Vector3(0.0, 1.3, -0.04), Vector3(0.07, 2.6, 0.07), 0.0, POLE_GREY)
	var c := Vector3(0.0, 2.55, 0.0)
	for k: int in range(16):
		var a0: float = TAU * float(k) / 16.0
		var a1: float = TAU * float(k + 1) / 16.0
		var o0 := Vector3(cos(a0), sin(a0), 0.0)
		var o1 := Vector3(cos(a1), sin(a1), 0.0)
		_col(b, Color("#D7263D"))
		MapBuilder._quad(b, c + o0 * 0.4, c + o1 * 0.4, c + o1 * 0.31, c + o0 * 0.31, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN, Vector3.BACK)
		_col(b, Color("#F4F4F0"))
		MapBuilder._tri(b, c + Vector3(0, 0, 0.005), c + o0 * 0.31 + Vector3(0, 0, 0.005), c + o1 * 0.31 + Vector3(0, 0, 0.005), Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector3.BACK)
		_col(b, POLE_GREY)
		MapBuilder._tri(b, c - Vector3(0, 0, 0.01), c + o0 * 0.4 - Vector3(0, 0, 0.01), c + o1 * 0.4 - Vector3(0, 0, 0.01), Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector3.FORWARD)
	var mesh: ArrayMesh = b.st.commit()
	mesh.surface_set_material(0, CityProps.material())
	_mesh_cache["speed"] = mesh
	return mesh


## EV post: a white 1.4 m post 0.36 x 0.26 m on a grey foot, facing +Z.
static func ev_post_mesh() -> ArrayMesh:
	if _mesh_cache.has("ev"):
		return _mesh_cache["ev"]
	var b := MapBuilder.Batch.new()
	_box_col(b, Vector3(0.0, 0.05, 0.0), Vector3(0.5, 0.1, 0.4), 0.0, Color("#8A8C90"))
	_box_col(b, Vector3(0.0, 0.75, 0.0), Vector3(0.36, 1.3, 0.26), 0.0, Color("#F2F3F3"))
	_box_col(b, Vector3(0.0, 1.05, 0.135), Vector3(0.24, 0.3, 0.01), 0.0, Color("#1F4E9A"))
	var mesh: ArrayMesh = b.st.commit()
	mesh.surface_set_material(0, CityProps.material())
	_mesh_cache["ev"] = mesh
	return mesh


## The glowing screen of an EV post (night overlay, group vice_neon).
static func ev_screen_mesh() -> ArrayMesh:
	if _mesh_cache.has("ev_screen"):
		return _mesh_cache["ev_screen"]
	var b := MapBuilder.Batch.new()
	_box_col(b, Vector3(0.0, 1.05, 0.142), Vector3(0.22, 0.28, 0.006), 0.0, Color("#2F7BFF"))
	var mesh: ArrayMesh = b.st.commit()
	_mesh_cache["ev_screen"] = mesh
	return mesh
