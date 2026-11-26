# File: res://scripts/roam/NightRoads.gd
# Q3 night roads of free roam (master plan 2026-10-29 Q3 "Night roads"; plan docs/superpowers/plans/2026-10-29-q3-look.md
# Task 4). FreeRoam builds it after its regions and switches it in set_time_of_day (set_night):
#   - street lamps: every SPACING_MAIN m on primary / secondary / tertiary / trunk ways and every SPACING_SIDE m on
#     residential ways, alternating kerbs, KERB_OUT m past the carriageway edge, arm over the road; not on bridges, not on
#     service lanes, not inside the campus plot (FPTUCampusBuilder dresses it), not on water, not on another carriageway
#     or inside a junction disc (MapBuilder road index), never closer than MIN_GAP m to another lamp, and never within
#     CINE_CLEAR m of a baked cinematic stage (CineStageBake.TABLE spots and centres: the stage searches and their bake
#     test see the same clutter as before, and no pole stands in a scene);
#   - per CELL m grid cell: one MultiMeshInstance3D of posts (MapBuilder "pole" material, always shown, visibility range),
#     one of lamp heads (their own emissive material: lit at night only) and one of light pools (unshaded additive radial
#     quads on the road under each head, the traffic LampPool idea; shown at night only, fading out by distance). A few
#     dozen draw calls in view, no per-lamp node;
#   - LIGHTS real OmniLight3D (no shadows) moved to the lamps nearest the camera at LIGHT_HZ (spatial hash, no allocation),
#     night only;
#   - at night the lane paint (night_line materials that ViceStyle made soft emitters) glows brighter (LINE_NIGHT_ENERGY,
#     still under the glow threshold) and the POI sign plates (MapBuilder "sign_blue") glow like neon; both go back to the
#     ViceStyle values by day and when the node leaves the tree (shared materials: no leak into other scenes).
# Night = the "night" preset only (dawn / sunset skies are bright; the traffic lamps already cover those).
# Wave 7 (plan 2026-11-17-w7-look.md), a night you can see away from the roads:
#   - spot lamps: rings of the same lamps round the places people stand at night (spot_rings: the BE6 plaza, the mall
#     plaza, the Rạch Hầm bridge bank, the Trà Sữa Lọ shop). Not on roads, water or building footprints, MIN_GAP from
#     the road lamps, and outside every baked cinematic stage rectangle (half diagonal + SPOT_MARGIN: a pole may show
#     behind a scene, never in it). Their own arrays and MultiMeshes (spot_*), so the road lamp rules stay as they were;
#   - campus globes: the lamp globes FPTUCampusBuilder puts in the group GLOBE_GROUP get a light pool on the ground and
#     join the points the real lights hop between (adopted the first night, the campus is built by then);
#   - the light around the player: one shadowless OmniLight3D parented to the host's `player` and one to its `bike`
#     (found through the parent's properties in set_night and on a look change: nothing in the tick, a hidden player
#     hides its light), on at night, off while a horror look (SELF_OFF_LOOKS) is the active LookPresets preset (NightRoads
#     listens to the host's look: LookPresets.watch; a mission that needs the dark pushes such a look, "port_hide").
class_name NightRoads
extends Node3D

const CELL: float = 160.0
const HASH: float = 40.0
const MAIN_CLASSES: Array[String] = ["primary", "secondary", "tertiary", "trunk"]
const SIDE_CLASSES: Array[String] = ["residential"]
const SPACING_MAIN: float = 30.0
const SPACING_SIDE: float = 42.0
const KERB_OUT: float = 0.6
const MIN_GAP: float = 14.0
const POLE_H: float = 7.4
const ARM: float = 1.8
const POOL_SIZE: float = 12.0
const POOL_IN: float = 3.2
const POOL_Y: float = MapBuilder.ROAD_Y + 0.035      # above the lane overlay (+0.01) like the traffic LampPool
const SODIUM := Color(1.0, 0.76, 0.45)
const POOL_COLOR := Color(1.0, 0.78, 0.5, 0.36)
const LED_POOL_COLOR := Color(1.0, 0.94, 0.84, 0.34)   # the LED kinds' warm-white pools (rs-roads fix round)
const HEAD_ENERGY: float = 2.4                       # > the night glow threshold (1.4): lamp heads glow
const POST_RANGE: float = 420.0
const HEAD_RANGE: float = 650.0
const POOL_RANGE: float = 220.0
const POOL_FADE: float = 40.0
const LIGHTS: int = 6
const LIGHT_RANGE: float = 16.0
const LIGHT_ENERGY: float = 2.6                      # W7: 4.0 before the night ambient rose and the lights went from 4 to 6 (a lamp-lit street read as day)
const LIGHT_ATTEN: float = 0.7                       # ~7 m up: visibly lights the road and riders under the lamp
const LIGHT_HZ: float = 4.0
const LIGHT_NEAR: float = 70.0
const LINE_NIGHT_ENERGY: float = 0.8
const SIGN_NIGHT_ENERGY: float = 1.6
const SIGN_GLOW := Color(0.3, 0.6, 1.0)
const CINE_CLEAR: float = 45.0
const SPOT_MARGIN: float = 4.0
const SPOT_BLD_NEAR: float = 200.0
const MALL_ID: int = 1115566351                      # the Vincom Mega Mall footprint (OSM building id)
const GLOBE_GROUP: StringName = &"night_globe"
const GLOBE_POOL: float = 10.0
const GLOBE_POOL_Y: float = 0.09
const SELF_NAME: String = "NightSelfLight"
const SELF_COLOR := Color(0.8, 0.85, 1.0)
const SELF_ENERGY: float = 0.9
const SELF_RANGE: float = 9.0
const SELF_ATTEN: float = 1.2
const SELF_HEIGHT: float = 2.6
## Looks of scenes where darkness is the mechanic: no light round the player, real lights on the road lamps only.
const SELF_OFF_LOOKS: Array[String] = ["campus_horror", "port_hide"]
## Wave "phố thật" (plan 2026-11-19-rs-roads.md R6, Street View notes 6-8): the pole kinds. KIND_CLASSIC = the Q3 lamp
## above (POLE_H, ARM, sodium, alternating kerbs); KIND_VGP = the Vinhomes single-arm grey steel pole VGP_POLE_H m tall
## on one verge (the park side where a park touches the road, else the right-hand side) every SPACING_VGP m with a
## flat warm-white LED head (LED); KIND_MEDIAN_LED / KIND_MEDIAN_SODIUM = the double-arm MEDIAN_POLE_H m pole on the
## median of a planted / wide `median` pair (D2A in the park town: LED; Đường D1: sodium) every SPACING_MEDIAN m, once
## per pair (wide: every D1 way one-sided against its antiparallel namesakes, the lower id plants), both heads in one
## instance. One posts / heads / pools triple per (cell, kind).
const KIND_CLASSIC: int = 0
const KIND_VGP: int = 1
const KIND_MEDIAN_LED: int = 2
const KIND_MEDIAN_SODIUM: int = 3
const VGP_POLE_H: float = 9.0
const VGP_ARM: float = 2.2
const SPACING_VGP: float = 32.0
const MEDIAN_POLE_H: float = 11.0
const MEDIAN_ARM: float = 2.6
const SPACING_MEDIAN: float = 36.0
const MEDIAN_KINDS: Array[String] = ["planted", "wide"]
const LED := Color("#FFE9C8")
const PARK_LOOK_M: float = 12.0

var night: bool = false
var lamp_base: PackedVector3Array = PackedVector3Array()
var lamp_head: PackedVector3Array = PackedVector3Array()
var lamp_in: PackedVector3Array = PackedVector3Array()   # unit vector from the kerb toward the road centre
var lamp_kind: PackedInt32Array = PackedInt32Array()     # KIND_* per lamp
## Kind of each cell entry (same order as posts / heads / pools / cell_centers).
var cell_kinds: PackedInt32Array = PackedInt32Array()
var led_mat: StandardMaterial3D
var posts: Array[MultiMeshInstance3D] = []
var heads: Array[MultiMeshInstance3D] = []
var pools: Array[MultiMeshInstance3D] = []
var lights: Array[OmniLight3D] = []
## Wave 7: the spot lamps (same layout as lamp_*), one MultiMesh triple per ring; the campus globes; every point a real
## light can sit at (lamp heads, then spot heads, then globes); the lights round the player and the bike.
var spot_base: PackedVector3Array = PackedVector3Array()
var spot_head: PackedVector3Array = PackedVector3Array()
var spot_in: PackedVector3Array = PackedVector3Array()
var spot_posts: Array[MultiMeshInstance3D] = []
var spot_heads: Array[MultiMeshInstance3D] = []
var spot_pools: Array[MultiMeshInstance3D] = []
var globe_pts: PackedVector3Array = PackedVector3Array()
var globe_pools: MultiMeshInstance3D
var light_pts: PackedVector3Array = PackedVector3Array()
var self_lights: Array[OmniLight3D] = []
## True while a horror look is active on the host: no light round the player, and the real lights keep to the road lamps
## (a shadowless light at a campus globe or a plaza lamp would shine through the walls of the dark corridor).
var dark_look: bool = false
## True while the host plays a cinematic: the real lights keep to the road lamps there too (the cinematics were staged
## without plaza lamps or lit globes next to their actors; the posts and their pools may show behind a scene).
var in_cine: bool = false
## Centre of each cell (same order as posts / heads / pools; the render budget test, the headless server has no AABBs).
var cell_centers: PackedVector3Array = PackedVector3Array()
var build_ms: float = 0.0
## Tests: a fixed viewer position instead of the current camera (null = camera).
var viewer_override: Variant = null
var head_mat: StandardMaterial3D
var pool_mat: StandardMaterial3D
var led_pool_mat: StandardMaterial3D   # KIND_VGP / KIND_MEDIAN_LED pools: warm white, not sodium
var _hash: Dictionary = {}                  # Vector2i -> PackedInt32Array of lamp indices
var _t: float = 0.0
var _near_i: PackedInt32Array = PackedInt32Array()
var _near_d: PackedFloat32Array = PackedFloat32Array()
var _clear_pts: PackedVector2Array = PackedVector2Array()
var _gate_poly: PackedVector2Array = PackedVector2Array()   # RoadDress.gate_keepout: no pole under the diamond gate
var _gate_box: Rect2 = Rect2()
var _spot_clear: PackedVector3Array = PackedVector3Array()   # x, y = map point, z = radius without spot lamps
var _spot_bld: Array = []                                    # [polygon, bbox] of the footprints near the rings
var _spot_ring: PackedInt32Array = PackedInt32Array()        # ring index of each spot lamp
var _post_mesh_c: ArrayMesh
var _head_mesh_c: BoxMesh
var _pool_mesh_c: PlaneMesh


func _init() -> void:
	name = "NightRoads"
	_near_i.resize(LIGHTS)
	_near_d.resize(LIGHTS)


## Places the lamps of `regions` (deduplicated ways) and builds the cells. skip_poly: map-plane polygon without lamps
## (the campus plot).
func build(md: MapData, regions: Array, skip_poly: PackedVector2Array = PackedVector2Array()) -> void:
	var t0: int = Time.get_ticks_usec()
	if md == null:
		return
	MapBuilder._prepare_road_index(md)
	var water: Array = []
	for wp: PackedVector2Array in MapBuilder._water_polygons(md):
		water.append([wp, MapBuilder._bbox(wp)])
	var skip_box: Rect2 = MapBuilder._bbox(skip_poly) if skip_poly.size() >= 3 else Rect2()
	var seen: Dictionary = {}
	var taken: Dictionary = {}
	_clear_pts = cine_clear_points()
	_gate_poly = RoadDress.gate_keepout(md)
	_gate_box = MapBuilder._bbox(_gate_poly) if _gate_poly.size() >= 3 else Rect2()
	var by_id: Dictionary = {}
	var by_name: Dictionary = {}   # `wide` medians: the same-name ways (rs-data: a D1 way need not have a pair)
	for r: Dictionary in md.roads():
		by_id[int(r.get("id", 0))] = r
		if int(r.get("lanes", 0)) > 0 and str(r.get("name", "")) != "":
			if not by_name.has(r["name"]):
				by_name[r["name"]] = []
			(by_name[r["name"]] as Array).append(r)
	var parks: Array = []
	for a: Dictionary in md.areas("", "park"):
		var pp: PackedVector2Array = MapData.poly(a.get("outer", []))
		if pp.size() >= 3:
			parks.append([pp, MapBuilder._bbox(pp)])
	# three passes so the bigger poles claim their spots first: median pairs, the VGP verges, then the classic lamps
	var todo: Array = []
	for reg: String in regions:
		for r: Dictionary in md.roads(reg):
			var id: int = int(r.get("id", 0))
			if seen.has(id):
				continue
			seen[id] = true
			if int(r.get("lanes", 0)) <= 0 or bool(r.get("bridge", false)):
				continue
			todo.append(r)
	for pass_i: int in range(3):
		for r: Dictionary in todo:
			var id: int = int(r.get("id", 0))
			if str(r.get("median", "")) == "wide":
				# one-sided, as RoadDress: every D1 way looks for the nearest antiparallel way of its name; a pole goes
				# on the centre line where that way has the higher id (the lower id plants each pole once)
				if pass_i == 0:
					var others: Array = (by_name.get(r.get("name", ""), []) as Array).filter(func(o: Dictionary) -> bool: return int(o.get("id", 0)) != id)
					_place_median(r, others, water, skip_poly, skip_box, taken, true)
				continue
			var paired: bool = str(r.get("median", "")) in MEDIAN_KINDS and by_id.has(int(r.get("pair", -1)))
			if paired:
				if pass_i == 0 and id < int(r["pair"]):
					_place_median(r, [by_id[int(r["pair"])]], water, skip_poly, skip_box, taken)
				continue
			var vgp: bool = MapBuilder.is_vgp_road(r)
			if vgp:
				if pass_i == 1:
					_place_vgp(r, parks, water, skip_poly, skip_box, taken)
				continue
			if pass_i != 2:
				continue
			var cls: String = str(r.get("class", "residential"))
			cls = str(MapBuilder.CLASS_ALIAS.get(cls, cls))
			var spacing: float = SPACING_MAIN if cls in MAIN_CLASSES else (SPACING_SIDE if cls in SIDE_CLASSES else 0.0)
			if spacing <= 0.0:
				continue
			_place_road(MapData.poly(r.get("points", [])), float(r.get("width", 6.0)), spacing, water, skip_poly, skip_box, taken)
	_place_spots(md, water, skip_poly, skip_box, taken)
	_build_cells()
	_build_lights()
	set_night(night)
	build_ms = float(Time.get_ticks_usec() - t0) / 1000.0


## Map-plane points lamps keep CINE_CLEAR m away from: every baked cinematic stage spot and its search centre.
static func cine_clear_points() -> PackedVector2Array:
	var out := PackedVector2Array()
	for v: Variant in CineStageBake.TABLE.values():
		var e: Array = v
		if e.size() >= 10:
			out.append(Vector2(float(e[0]), float(e[2])))
			out.append(Vector2(float(e[8]), float(e[9])))
	return out


func lamp_count() -> int:
	return lamp_base.size()


# ---------------------------------------------------------------------------
# Wave 7: spot lamps (plazas, mission spots)
# ---------------------------------------------------------------------------
## Rings of lamps, map plane: [centre, radius (m), lamps asked for]. The BE6 plaza (the spawn point is 6 m outside the
## lobby door), the Rạch Hầm bridge bank (the Day 2 duel and Day 3 ledger spots), the Trà Sữa Lọ shop (Day 6) and the
## plaza in front of the longest wall of the mall.
static func spot_rings(md: MapData) -> Array:
	var out: Array = []
	if md == null:
		return out
	if md.landmark("spawn") is Dictionary:
		var sp: Vector3 = md.spawn_transform().origin
		out.append([Vector2(sp.x, sp.z), 20.0, 6])
	out.append([Vector2(2145.0, 150.0), 17.0, 5])
	out.append([Vector2(2122.3, 118.5), 11.0, 3])
	var mall: Variant = _mall_plaza(md)
	if mall is Vector2:
		out.append([mall, 16.0, 6])
	return out


## 30 m out from the middle of the longest wall of the mall (null when the map has no such building).
static func _mall_plaza(md: MapData) -> Variant:
	for b: Dictionary in md.buildings("vinhomes"):
		if int(b.get("id", 0)) != MALL_ID:
			continue
		var poly: PackedVector2Array = MapData.poly(b.get("outer", []))
		if poly.size() < 3:
			return null
		var c := Vector2.ZERO
		for q: Vector2 in poly:
			c += q
		c /= float(poly.size())
		var li: int = 0
		var ll: float = 0.0
		for i: int in range(poly.size() - 1):
			var d: float = poly[i].distance_to(poly[i + 1])
			if d > ll:
				ll = d
				li = i
		var mid: Vector2 = (poly[li] + poly[li + 1]) * 0.5
		var edge: Vector2 = (poly[li + 1] - poly[li]).normalized()
		var nrm := Vector2(-edge.y, edge.x)
		if nrm.dot(mid - c) < 0.0:
			nrm = -nrm
		return mid + nrm * 30.0
	return null


## Discs no spot lamp stands in: each baked cinematic stage (its spot and its search centre), radius = the half
## diagonal of the stage + SPOT_MARGIN (the size is the fourth field of the bake signature).
static func spot_clear_discs() -> PackedVector3Array:
	var out := PackedVector3Array()
	for sig: Variant in CineStageBake.TABLE.keys():
		var e: Array = CineStageBake.TABLE[sig]
		if e.size() < 10:
			continue
		var parts: PackedStringArray = String(sig).split("|")
		var r: float = 9.0
		if parts.size() >= 4:
			var sz: PackedStringArray = parts[3].split(",")
			if sz.size() == 2:
				r = 0.5 * Vector2(float(sz[0]), float(sz[1])).length()
		out.append(Vector3(float(e[0]), float(e[2]), r + SPOT_MARGIN))
		out.append(Vector3(float(e[8]), float(e[9]), r + SPOT_MARGIN))
	return out


func spot_count() -> int:
	return spot_base.size()


func _place_spots(md: MapData, water: Array, skip_poly: PackedVector2Array, skip_box: Rect2, taken: Dictionary) -> void:
	var rings: Array = spot_rings(md)
	if rings.is_empty():
		return
	_spot_clear = spot_clear_discs()
	_spot_bld = []
	for b: Dictionary in md.buildings(""):
		var raw: Variant = b.get("outer", [])
		if not (raw is Array) or (raw as Array).is_empty():
			continue
		var p0: Variant = (raw as Array)[0]
		if not (p0 is Array) or (p0 as Array).size() < 2:
			continue
		var first := Vector2(float(p0[0]), float(p0[1]))
		for ring: Array in rings:
			if first.distance_to(ring[0]) < SPOT_BLD_NEAR:
				var poly: PackedVector2Array = MapData.poly(raw)
				if poly.size() >= 3:
					_spot_bld.append([poly, MapBuilder._bbox(poly)])
				break
	for ri: int in range(rings.size()):
		var centre: Vector2 = rings[ri][0]
		var radius: float = float(rings[ri][1])
		var n: int = int(rings[ri][2])
		for k: int in range(n):
			var a: float = TAU * (float(k) + 0.5) / float(n)
			var c: Vector2 = centre + Vector2(cos(a), sin(a)) * radius
			if not _lamp_ok(c, water, skip_poly, skip_box, taken, true):
				continue
			var cell := Vector2i(int(floor(c.x / HASH)), int(floor(c.y / HASH)))
			if not taken.has(cell):
				taken[cell] = []
			(taken[cell] as Array).append(c)
			var inward: Vector2 = (centre - c).normalized()
			spot_base.append(Vector3(c.x, 0.0, c.y))
			spot_in.append(Vector3(inward.x, 0.0, inward.y))
			spot_head.append(Vector3(c.x + inward.x * ARM, POLE_H - 0.2, c.y + inward.y * ARM))
			_spot_ring.append(ri)


func _place_road(pts: PackedVector2Array, width: float, spacing: float, water: Array, skip_poly: PackedVector2Array, skip_box: Rect2, taken: Dictionary) -> void:
	if pts.size() < 2:
		return
	var off: float = width * 0.5 + KERB_OUT
	var s_next: float = spacing * 0.5
	var acc: float = 0.0
	var side: float = 1.0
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
			var c: Vector2 = q + nrm * (off * side)
			if _lamp_ok(c, water, skip_poly, skip_box, taken):
				_add_lamp(c, -nrm * side, KIND_CLASSIC, taken)
			side = -side
			s_next += spacing
		acc += len


func _add_lamp(c: Vector2, inward: Vector2, kind: int, taken: Dictionary) -> void:
	var cell := Vector2i(int(floor(c.x / HASH)), int(floor(c.y / HASH)))
	if not taken.has(cell):
		taken[cell] = []
	(taken[cell] as Array).append(c)
	lamp_base.append(Vector3(c.x, 0.0, c.y))
	lamp_in.append(Vector3(inward.x, 0.0, inward.y))
	lamp_kind.append(kind)
	match kind:
		KIND_VGP:
			lamp_head.append(Vector3(c.x + inward.x * VGP_ARM, VGP_POLE_H - 0.2, c.y + inward.y * VGP_ARM))
		KIND_MEDIAN_LED, KIND_MEDIAN_SODIUM:
			lamp_head.append(Vector3(c.x, MEDIAN_POLE_H - 0.2, c.y))
		_:
			lamp_head.append(Vector3(c.x + inward.x * ARM, POLE_H - 0.2, c.y + inward.y * ARM))


## A VGP road: one pole every SPACING_VGP m on one verge, the side with more park PARK_LOOK_M m past the kerb, else the
## right-hand side (+ normal (-d.y, d.x) in the map plane: x east, z south).
func _place_vgp(r: Dictionary, parks: Array, water: Array, skip_poly: PackedVector2Array, skip_box: Rect2, taken: Dictionary) -> void:
	var pts: PackedVector2Array = MapData.poly(r.get("points", []))
	if pts.size() < 2:
		return
	var off: float = float(r.get("width", 6.0)) * 0.5 + KERB_OUT
	var votes: float = 0.0
	for i: int in range(pts.size() - 1):
		var seg: Vector2 = pts[i + 1] - pts[i]
		if seg.length() < 0.01:
			continue
		var d: Vector2 = seg.normalized()
		var nrm := Vector2(-d.y, d.x)
		var mid: Vector2 = (pts[i] + pts[i + 1]) * 0.5
		for sgn: float in [1.0, -1.0]:
			var q: Vector2 = mid + nrm * (off + PARK_LOOK_M) * sgn
			for pk: Array in parks:
				if (pk[1] as Rect2).has_point(q) and Geometry2D.is_point_in_polygon(q, pk[0]):
					votes += sgn * seg.length()
					break
	var side: float = -1.0 if votes < 0.0 else 1.0
	var s_next: float = SPACING_VGP * 0.5
	var acc: float = 0.0
	for i: int in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var seg: Vector2 = pts[i + 1] - a
		var len: float = seg.length()
		if len < 0.01:
			continue
		var d: Vector2 = seg / len
		var nrm := Vector2(-d.y, d.x)
		while s_next <= acc + len:
			var c: Vector2 = a + d * (s_next - acc) + nrm * (off * side)
			if _lamp_ok(c, water, skip_poly, skip_box, taken):
				_add_lamp(c, -nrm * side, KIND_VGP, taken)
			s_next += SPACING_VGP
		acc += len


## A median (planted pair / wide): a double-arm pole every SPACING_MEDIAN m on the median, half way between the inner
## kerbs, where the nearest of `others` runs beside way `r` with at least 0.8 m of median. one_sided (`wide`): only
## antiparallel others count, and a pole stands only where the hit way has the higher id than `r`.
func _place_median(r: Dictionary, others: Array, water: Array, skip_poly: PackedVector2Array, skip_box: Rect2, taken: Dictionary, one_sided: bool = false) -> void:
	var pts: PackedVector2Array = MapData.poly(r.get("points", []))
	if pts.size() < 2 or others.is_empty():
		return
	var own: int = int(r.get("id", 0))
	var kind: int = KIND_MEDIAN_LED if MapBuilder.is_vgp_road(r) else KIND_MEDIAN_SODIUM
	var ha: float = float(r.get("width", 6.0)) * 0.5 + MapBuilder.KERB_W
	var max_gap: float = 40.0 if str(r.get("median", "")) == "wide" else 8.0
	var s_next: float = SPACING_MEDIAN * 0.5
	var acc: float = 0.0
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
			s_next += SPACING_MEDIAN
			var best: float = INF
			var at: Vector2 = q
			var o: Dictionary = {}
			for od: Dictionary in others:
				var opts: PackedVector2Array = MapData.poly(od.get("points", []))
				if not MapBuilder._bbox(opts).grow(max_gap + 40.0).has_point(q):
					continue
				for k: int in range(opts.size() - 1):
					if one_sided and (opts[k + 1] - opts[k]).normalized().dot(d) > -0.3:
						continue
					var cq: Vector2 = Geometry2D.get_closest_point_to_segment(q, opts[k], opts[k + 1])
					var dd: float = cq.distance_squared_to(q)
					if dd < best:
						best = dd
						at = cq
						o = od
			if o.is_empty() or (one_sided and int(o.get("id", 0)) < own):
				continue
			var hb: float = float(o.get("width", 6.0)) * 0.5 + MapBuilder.KERB_W
			var v: Vector2 = at - q
			var dist: float = v.length()
			if dist < 0.01 or absf(nrm.dot(v / dist)) < 0.85:
				continue
			var gap: float = dist - ha - hb
			if gap < 0.8 or gap > max_gap:
				continue
			var side: float = signf(nrm.dot(v))
			var c: Vector2 = ((q + nrm * side * ha) + (at - v / dist * hb)) * 0.5
			if _lamp_ok(c, water, skip_poly, skip_box, taken):
				_add_lamp(c, nrm * side, kind, taken)
		acc += len


## spot = a Wave 7 spot lamp: the stage discs and the building footprints instead of the CINE_CLEAR rule.
func _lamp_ok(c: Vector2, water: Array, skip_poly: PackedVector2Array, skip_box: Rect2, taken: Dictionary, spot: bool = false) -> bool:
	if skip_poly.size() >= 3 and skip_box.has_point(c) and Geometry2D.is_point_in_polygon(c, skip_poly):
		return false
	if _gate_poly.size() >= 3 and _gate_box.has_point(c) and Geometry2D.is_point_in_polygon(c, _gate_poly):
		return false
	if spot:
		for k3: Vector3 in _spot_clear:
			if c.distance_squared_to(Vector2(k3.x, k3.y)) < k3.z * k3.z:
				return false
		for b: Array in _spot_bld:
			if (b[1] as Rect2).grow(1.0).has_point(c) and Geometry2D.is_point_in_polygon(c, b[0]):
				return false
	else:
		for k: Vector2 in _clear_pts:
			if c.distance_squared_to(k) < CINE_CLEAR * CINE_CLEAR:
				return false
	var cell := Vector2i(int(floor(c.x / HASH)), int(floor(c.y / HASH)))
	for dx: int in [-1, 0, 1]:
		for dy: int in [-1, 0, 1]:
			for o: Vector2 in taken.get(Vector2i(cell.x + dx, cell.y + dy), []):
				if c.distance_to(o) < MIN_GAP:
					return false
	for sv: Vector2i in MapBuilder._segments_near(c):
		var cw: Array = MapBuilder._carriageways[sv.x]
		var p: PackedVector2Array = cw[0]
		if MapBuilder._dist_point_segment(c, p[sv.y], p[sv.y + 1]) < float(cw[1]) * 0.5 + 0.3:
			return false
	var mc: Vector2i = MapBuilder._cell(c)
	for dx: int in [-1, 0, 1]:
		for dy: int in [-1, 0, 1]:
			for di: int in MapBuilder._disc_hash.get(Vector2i(mc.x + dx, mc.y + dy), []):
				if c.distance_to(MapBuilder._discs[di][0]) < float(MapBuilder._discs[di][1]):
					return false
	for w: Array in water:
		if (w[1] as Rect2).has_point(c) and Geometry2D.is_point_in_polygon(c, w[0]):
			return false
	return true


# ---------------------------------------------------------------------------
# Meshes
# ---------------------------------------------------------------------------
func _build_cells() -> void:
	var cells: Dictionary = {}
	for i: int in range(lamp_base.size()):
		var b: Vector3 = lamp_base[i]
		var key := Vector3i(int(floor(b.x / CELL)), int(floor(b.z / CELL)), lamp_kind[i])
		if not cells.has(key):
			cells[key] = PackedInt32Array()
		var arr: PackedInt32Array = cells[key]
		arr.append(i)
		cells[key] = arr
		_add_light_pt(lamp_head[i])
	var post_mesh: ArrayMesh = _post_mesh()
	var head_mesh := BoxMesh.new()
	head_mesh.size = Vector3(0.62, 0.12, 0.32)
	var pool_mesh := PlaneMesh.new()
	pool_mesh.size = Vector2(POOL_SIZE, POOL_SIZE)
	head_mat = StandardMaterial3D.new()
	head_mat.albedo_color = Color(0.2, 0.18, 0.16)
	head_mat.emission = SODIUM
	head_mat.emission_energy_multiplier = HEAD_ENERGY
	head_mat.emission_enabled = false
	head_mat.set_meta("vice_done", true)
	led_mat = StandardMaterial3D.new()
	led_mat.albedo_color = Color(0.32, 0.33, 0.34)
	led_mat.emission = LED
	led_mat.emission_energy_multiplier = HEAD_ENERGY
	led_mat.emission_enabled = false
	led_mat.set_meta("vice_done", true)
	pool_mat = _pool_material()
	led_pool_mat = _pool_material()
	led_pool_mat.albedo_color = LED_POOL_COLOR
	_post_mesh_c = post_mesh
	_head_mesh_c = head_mesh
	_pool_mesh_c = pool_mesh
	# per kind: [post mesh, head mesh, pool mesh, head material, pool offset toward the road, pool material]
	var flat_head := BoxMesh.new()
	flat_head.size = Vector3(0.8, 0.07, 0.34)
	var kinds: Dictionary = {
		KIND_CLASSIC: [post_mesh, head_mesh, pool_mesh, head_mat, POOL_IN, pool_mat],
		KIND_VGP: [_post_mesh(VGP_POLE_H, VGP_ARM, false), flat_head, pool_mesh, led_mat, POOL_IN + 0.6, led_pool_mat],
		KIND_MEDIAN_LED: [_post_mesh(MEDIAN_POLE_H, MEDIAN_ARM, true), _double_head_mesh(), _double_pool_mesh(), led_mat, 0.0, led_pool_mat],
		KIND_MEDIAN_SODIUM: [_post_mesh(MEDIAN_POLE_H, MEDIAN_ARM, true), _double_head_mesh(), _double_pool_mesh(), head_mat, 0.0, pool_mat],
	}
	var pole_mat: Material = MapBuilder.materials().get("pole")
	var keys: Array = cells.keys()
	keys.sort()
	for key: Vector3i in keys:
		var kd: Array = kinds[key.z]
		var idx: PackedInt32Array = cells[key]
		var post_xf: Array[Transform3D] = []
		var head_xf: Array[Transform3D] = []
		var pool_xf: Array[Transform3D] = []
		for i: int in idx:
			var inw: Vector3 = lamp_in[i]
			var z: Vector3 = inw.cross(Vector3.UP)
			var basis := Basis(inw, Vector3.UP, z)
			post_xf.append(Transform3D(basis, lamp_base[i]))
			head_xf.append(Transform3D(basis, lamp_head[i]))
			var pc: Vector3 = lamp_base[i] + inw * float(kd[4])
			pool_xf.append(Transform3D(basis, Vector3(pc.x, POOL_Y, pc.z)))
		cell_centers.append(Vector3((float(key.x) + 0.5) * CELL, 0.0, (float(key.y) + 0.5) * CELL))
		cell_kinds.append(key.z)
		var tag: String = "%d_%d" % [key.x, key.y] + ("" if key.z == KIND_CLASSIC else "_k%d" % key.z)
		posts.append(_mm(kd[0], post_xf, pole_mat, POST_RANGE, 0.0, "Posts_" + tag))
		heads.append(_mm(kd[1], head_xf, kd[3], HEAD_RANGE, 0.0, "Heads_" + tag))
		pools.append(_mm(kd[2], pool_xf, kd[5], POOL_RANGE, POOL_FADE, "Pools_" + tag))
	_build_spot_cells(pole_mat)


## One MultiMesh triple per ring of spot lamps (a ring is about 40 m wide: one visibility range each).
func _build_spot_cells(pole_mat: Material) -> void:
	var by_ring: Dictionary = {}
	for i: int in range(spot_base.size()):
		_add_light_pt(spot_head[i])
		var ri: int = _spot_ring[i]
		if not by_ring.has(ri):
			var a0: Array[Transform3D] = []
			var a1: Array[Transform3D] = []
			var a2: Array[Transform3D] = []
			by_ring[ri] = [a0, a1, a2]
		var inw: Vector3 = spot_in[i]
		var basis := Basis(inw, Vector3.UP, inw.cross(Vector3.UP))
		(by_ring[ri][0] as Array[Transform3D]).append(Transform3D(basis, spot_base[i]))
		(by_ring[ri][1] as Array[Transform3D]).append(Transform3D(basis, spot_head[i]))
		var pc: Vector3 = spot_base[i] + inw * POOL_IN
		(by_ring[ri][2] as Array[Transform3D]).append(Transform3D(basis, Vector3(pc.x, POOL_Y, pc.z)))
	for ri2: int in by_ring.keys():
		spot_posts.append(_mm(_post_mesh_c, by_ring[ri2][0], pole_mat, POST_RANGE, 0.0, "SpotPosts_%d" % ri2))
		spot_heads.append(_mm(_head_mesh_c, by_ring[ri2][1], head_mat, HEAD_RANGE, 0.0, "SpotHeads_%d" % ri2))
		spot_pools.append(_mm(_pool_mesh_c, by_ring[ri2][2], pool_mat, POOL_RANGE, POOL_FADE, "SpotPools_%d" % ri2))


## A point the real lights can sit at (spatial hash on the map plane).
func _add_light_pt(p: Vector3) -> void:
	var hk := Vector2i(int(floor(p.x / HASH)), int(floor(p.z / HASH)))
	var ha: PackedInt32Array = _hash.get(hk, PackedInt32Array())
	ha.append(light_pts.size())
	_hash[hk] = ha
	light_pts.append(p)


## The campus lamp globes (group GLOBE_GROUP under the host scene): a pool on the ground under each and a point for the
## real lights. Once, at the first night with globes in the tree.
func _adopt_globes() -> void:
	if globe_pools != null or not is_inside_tree() or pool_mat == null:
		return
	var host: Node = get_parent()
	var xfs: Array[Transform3D] = []
	for n: Node in get_tree().get_nodes_in_group(GLOBE_GROUP):
		if n is Node3D and host != null and host.is_ancestor_of(n):
			var p: Vector3 = (n as Node3D).global_position
			globe_pts.append(p)
			_add_light_pt(p)
			xfs.append(Transform3D(Basis.IDENTITY, Vector3(p.x, GLOBE_POOL_Y, p.z)))
	if xfs.is_empty():
		return
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(GLOBE_POOL, GLOBE_POOL)
	globe_pools = _mm(mesh, xfs, pool_mat, POOL_RANGE, POOL_FADE, "PoolsGlobes")


## The light round the player and the one round the bike: made once per node (asked of the host by name, so only from
## set_night and a look change, never from the tick).
func _make_self_lights() -> void:
	var host: Node = get_parent()
	if host == null:
		return
	for i: int in range(self_lights.size() - 1, -1, -1):
		if not is_instance_valid(self_lights[i]):
			self_lights.remove_at(i)
	if self_lights.size() >= 2:
		return
	for prop: String in ["player", "bike"]:
		var v: Variant = host.get(prop)
		if v is Node3D and is_instance_valid(v) and (v as Node3D).get_node_or_null(SELF_NAME) == null:
			var l := OmniLight3D.new()
			l.name = SELF_NAME
			l.light_color = SELF_COLOR
			l.light_energy = SELF_ENERGY
			l.omni_range = SELF_RANGE
			l.omni_attenuation = SELF_ATTEN
			l.shadow_enabled = false
			l.light_specular = 0.0
			l.position = Vector3(0.0, SELF_HEIGHT, 0.0)
			l.visible = false
			(v as Node3D).add_child(l)
			self_lights.append(l)


## Shown at night, outside the dark looks (SELF_OFF_LOOKS: a mission that needs the dark pushes such a look).
func _apply_self_lights() -> void:
	var show: bool = night and not dark_look
	for l: OmniLight3D in self_lights:
		if is_instance_valid(l):
			l.visible = show


## LookPresets listener (watch): the look of the host changed.
func _on_look(look: String, cine: bool) -> void:
	dark_look = look in SELF_OFF_LOOKS
	in_cine = cine
	_make_self_lights()
	_apply_self_lights()
	if night:
		_update_lights()


func _mm(mesh: Mesh, xfs: Array[Transform3D], mat: Material, range_end: float, fade: float, nm: String) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i: int in range(xfs.size()):
		mm.set_instance_transform(i, xfs[i])
	var mi := MultiMeshInstance3D.new()
	mi.name = nm
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.visibility_range_end = range_end
	if fade > 0.0:
		mi.visibility_range_end_margin = fade
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	add_child(mi)
	return mi


## Pole (octagonal, tapered) + the arm over the road (+X) + a small bracket, one surface. double: a second arm and
## bracket toward -X (the median pole).
static func _post_mesh(h: float = POLE_H, arm_len: float = ARM, double: bool = false) -> ArrayMesh:
	var st := SurfaceTool.new()
	var pole := CylinderMesh.new()
	pole.top_radius = 0.07 if h < 8.0 else 0.08
	pole.bottom_radius = 0.11 if h < 8.0 else 0.14
	pole.height = h
	pole.radial_segments = 8
	pole.rings = 1
	st.append_from(pole, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, h * 0.5, 0.0)))
	for sgn: float in ([1.0, -1.0] if double else [1.0]):
		var arm := BoxMesh.new()
		arm.size = Vector3(arm_len + 0.1, 0.08, 0.1)
		st.append_from(arm, 0, Transform3D(Basis.IDENTITY, Vector3((arm_len + 0.1) * 0.5 * sgn, h - 0.1, 0.0)))
		var brace := BoxMesh.new()
		brace.size = Vector3(0.7, 0.05, 0.06)
		st.append_from(brace, 0, Transform3D(Basis(Vector3.BACK, 0.6 * sgn), Vector3(0.3 * sgn, h - 0.45, 0.0)))
	return st.commit()


## The two flat heads of a median pole, at the arm tips (+-MEDIAN_ARM on X), one instance per pole.
static func _double_head_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	var hb := BoxMesh.new()
	hb.size = Vector3(0.8, 0.07, 0.34)
	for sgn: float in [1.0, -1.0]:
		st.append_from(hb, 0, Transform3D(Basis.IDENTITY, Vector3(MEDIAN_ARM * sgn, 0.0, 0.0)))
	return st.commit()


## Two light pools, one under each head of a median pole (centred at +-(MEDIAN_ARM + 1) on X).
static func _double_pool_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(POOL_SIZE, POOL_SIZE)
	for sgn: float in [1.0, -1.0]:
		st.append_from(pm, 0, Transform3D(Basis.IDENTITY, Vector3((MEDIAN_ARM + 1.0) * sgn, 0.0, 0.0)))
	return st.commit()


## Unshaded additive radial falloff (the traffic LampPool recipe), centred.
static func _pool_material() -> StandardMaterial3D:
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	g.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 64
	tex.height = 64
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.albedo_color = POOL_COLOR
	m.albedo_texture = tex
	m.set_meta("vice_done", true)
	return m


func _build_lights() -> void:
	for i: int in range(LIGHTS):
		var l := OmniLight3D.new()
		l.name = "LampLight%d" % i
		l.light_color = SODIUM
		l.light_energy = LIGHT_ENERGY
		l.omni_range = LIGHT_RANGE
		l.omni_attenuation = LIGHT_ATTEN
		l.shadow_enabled = false
		l.light_specular = 0.3
		l.visible = false
		add_child(l)
		lights.append(l)


# ---------------------------------------------------------------------------
# Day / night
# ---------------------------------------------------------------------------
## Lamps on (pools, heads, near lights, brighter lane paint, glowing signs) or off.
func set_night(on: bool) -> void:
	night = on
	for p: MultiMeshInstance3D in pools:
		p.visible = on
	for sp: MultiMeshInstance3D in spot_pools:
		sp.visible = on
	if on:
		_adopt_globes()
	if globe_pools:
		globe_pools.visible = on
	var host: Node = get_parent()
	dark_look = host != null and LookPresets.active(host) in SELF_OFF_LOOKS
	_make_self_lights()
	_apply_self_lights()
	if head_mat:
		head_mat.emission_enabled = on
	if led_mat:
		led_mat.emission_enabled = on
	if not on:
		for l: OmniLight3D in lights:
			l.visible = false
	else:
		_t = 0.0
		_update_lights()
	_shared_materials(on)


func _ready() -> void:
	LookPresets.watch(get_parent(), _on_look)


func _exit_tree() -> void:
	LookPresets.unwatch(get_parent(), _on_look)
	_shared_materials(false)
	for l: OmniLight3D in self_lights:
		if is_instance_valid(l):
			l.queue_free()
	self_lights.clear()


func _process(delta: float) -> void:
	if not night:
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = 1.0 / LIGHT_HZ
	_update_lights()


func viewer_position() -> Variant:
	if viewer_override != null:
		return viewer_override
	var vp: Viewport = get_viewport() if is_inside_tree() else null
	var cam: Camera3D = vp.get_camera_3d() if vp else null
	return cam.global_position if cam else null


## The LIGHTS lamps nearest the viewer within LIGHT_NEAR m get the real lights (a fixed-size insertion list, no allocation).
func _update_lights() -> void:
	var v: Variant = viewer_position()
	if v == null:
		return
	var p: Vector3 = v
	for k: int in range(LIGHTS):
		_near_i[k] = -1
		_near_d[k] = INF
	var hc := Vector2i(int(floor(p.x / HASH)), int(floor(p.z / HASH)))
	var road_n: int = lamp_head.size()
	for dx: int in range(-2, 3):
		for dy: int in range(-2, 3):
			var key := Vector2i(hc.x + dx, hc.y + dy)
			if not _hash.has(key):
				continue
			var arr: PackedInt32Array = _hash[key]
			for i: int in arr:
				if (dark_look or in_cine) and i >= road_n:
					continue
				var h: Vector3 = light_pts[i]
				var d: float = Vector2(h.x - p.x, h.z - p.z).length_squared()
				if d > LIGHT_NEAR * LIGHT_NEAR or d >= _near_d[LIGHTS - 1]:
					continue
				var k2: int = LIGHTS - 1
				while k2 > 0 and _near_d[k2 - 1] > d:
					_near_d[k2] = _near_d[k2 - 1]
					_near_i[k2] = _near_i[k2 - 1]
					k2 -= 1
				_near_d[k2] = d
				_near_i[k2] = i
	for k: int in range(LIGHTS):
		var l: OmniLight3D = lights[k]
		var i: int = _near_i[k]
		l.visible = i >= 0
		if i >= 0:
			l.global_position = light_pts[i] + Vector3(0.0, -0.35, 0.0)
			var lk: int = lamp_kind[i] if i < lamp_kind.size() else KIND_CLASSIC
			l.light_color = LED if lk == KIND_VGP or lk == KIND_MEDIAN_LED else SODIUM


func lights_on() -> int:
	var c: int = 0
	for l: OmniLight3D in lights:
		if l.visible:
			c += 1
	return c


## Lane paint (night_line soft emitters) brighter and POI sign plates glowing at night; ViceStyle values otherwise.
static func _shared_materials(on: bool) -> void:
	var mats: Array = []
	for d: Dictionary in [MapBuilder._mats, FPTUCampusBuilder._materials_cache]:
		for k: String in ["overlay", "line", "yellow_line"]:
			var m: Variant = d.get(k)
			if m is BaseMaterial3D and not mats.has(m):
				mats.append(m)
	for m: BaseMaterial3D in mats:
		if m.has_meta("vice_soft_emitter") and m.has_meta(ViceStyle.NIGHT_LINE_META):
			m.emission_energy_multiplier = LINE_NIGHT_ENERGY if on else ViceStyle.NIGHT_LINE_ENERGY
	var sign: Variant = MapBuilder._mats.get("sign_blue")
	if sign is BaseMaterial3D:
		var s := sign as BaseMaterial3D
		if on:
			if not s.has_meta("night_sign"):
				s.set_meta("night_sign", s.emission_enabled)
			s.emission_enabled = true
			s.emission = SIGN_GLOW
			s.emission_energy_multiplier = SIGN_NIGHT_ENERGY
		elif s.has_meta("night_sign"):
			s.emission_enabled = bool(s.get_meta("night_sign"))
			s.remove_meta("night_sign")
