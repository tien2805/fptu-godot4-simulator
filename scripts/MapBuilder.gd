# File: res://scripts/MapBuilder.gd
# Dựng hình học thủ tục từ dữ liệu bản đồ thật (MapData <- assets/data/mapdata.json): đường, nhà, nước, khu đất,
# cây và bảng tên POI cho từng vùng (campus | corridor | vinhomes), có collider. Plan Task 3
# (docs/superpowers/plans/2026-10-22-real-map-world.md). Toạ độ: mét, x = đông, z = nam, y = lên.
# Không dùng GameFX / StageManager ở đây: file này được biên dịch trước autoload khi chạy test --script.
#
# OUTPUT TREE (build_region): Map_<region> (meta region) -> Ground, Areas_<kind>, AreaLines, Water, Banks,
#   Roads_<class> (+StaticBody3D), Kerbs (+body), RoadLines, Footways (+body), BridgeParts (+body),
#   Buildings/<B<id> | name> (OSM buildings: MeshInstance3D, meta building_id, +StaticBody3D/ConcavePolygonShape3D,
#   Label3D), Buildings/MSChunk_<gx>_<gz> (Microsoft footprints merged per MSFT_CHUNK_M cell, see below),
#   Trees/Trees_<variant> (MultiMeshInstance3D) (+TreeColliders), POIs (Label3D + POISigns/POIPlates),
#   PalmField (opts.palms only: PropBuilder.build_palm_field, Trunks + Crowns MultiMeshInstance3D, +PalmColliders).
#   Every direct child of the region root carries meta "region" too.
#
# PALMS (opts.palms, Vice City plan VC-2; callers pass it only when the art style is vice, so classic scenes keep their
#   exact node content): palm_points() walks every carriageway of the region (lanes > 0, not service, not a bridge) and
#   drops a palm on both sides every palm_spacing m (14) at width / 2 + palm_verge (PALM_VERGE_M = 2.6 m behind the
#   kerb), skipping a
#   point closer than PALM_OWN_ROAD_CLEAR to the edge of its own carriageway (inside of bends) or PALM_ROAD_CLEAR to any
#   other carriageway, within PALM_JUNCTION_CLEAR of a junction node (the junction disc centres), on (or PALM_FOOT_CLEAR
#   from) a footway / steps / path ribbon, inside (or PALM_BUILDING_CLEAR from) any building footprint (OSM or raw
#   Microsoft outline), in (or PALM_WATER_CLEAR from) water, within PALM_TREE_CLEAR of one of the region's own park /
#   forest trees (build_region only; palm_points() alone does not know them), outside region_shape() (the corridor stays on the route
#   buffer), inside the FPT campus plot or the BE6 plaza ring (BE6 footprint grown PALM_BE6_RING_M), within
#   PALM_HOTSPOT_CLEAR of the BE6 spawn / the FreeRoam Stage 1 hotspot or PALM_GATE_CLEAR of a campus gate (main, west,
#   back = the Stage 2 hotspot), or within the extra opts.palm_keepout discs. More than MAX_PALMS_PER_REGION -> the
#   spacing grows until they fit. One PalmField per region, visual-only unless opts.palm_colliders.
#   Phố thật roads: a way whose `verge` is broadleaf / shade / none gets no palms (RoadDress plants its street trees),
#   except within PALM_CINE_KEEP_M of a baked cinematic stage (the stage keeps the clutter it was baked with); a `palm`
#   verge with `verge_gap` uses it as its spacing (Rodeo 8 m). LOCALITY: each palm's shape (height, yaw, lean, crown
#   turn) comes from palm_seed(its own base), never from one sequence over the field, and placement walks each way on
#   its own, so a building or road changed in one place cannot move or reshape a palm anywhere else (the baked
#   cinematic stages read the palms as clutter).
#
# FACADE UV CONTRACT (walls, see Task 2 tile table): every facade material has uv1_scale = (1, 1, 1); the repeats
#   are baked into the mesh UVs. u = u0 + distance along the edge / TILE_W[style], growing to the right as seen from
#   outside whatever the ring winding (sign text never mirrored), restarting at u0 at the left end of every building
#   edge, so each facade starts on a whole bay (u0 = 0 for OSM buildings). One-storey tiles (TILE_STOREYS 1): v = 0
#   at the roof edge and v = levels at the ground.
#   SHOPHOUSE ATLAS (Wave 8 city, spec 14.3; city_shophouse_facade.png, 32 m x two 2-storey rows): the top row (v 0 ..
#   0.5) holds eight open fronts of SHOPHOUSE_BAY_M, the bottom row (v 0.5 .. 1) the side and back walls. A FRONT edge
#   (_is_front_edge: a carriageway within SHOP_FRONT_REACH_M along its outward normal, never a courtyard, never an edge
#   under SHOP_FRONT_MIN_M) is split into n = max(1, round(length / 4 m)) whole bays; every bay shows one hashed front
#   cell, u = [f / 8, (f + 1) / 8] inset half a texel, the same cell on every storey: ground storey v 0.5 -> 0.25 (the
#   shop), upper storeys v 0.25 -> 0 (the windows). Every other edge shows the side row: u continuous round every corner
#   at 32 m per atlas width from a hashed start (up or down the ring, whichever keeps u growing to the right; one seam
#   where the ring closes), ground storey v 1 -> 0.75, upper storeys v 0.75 -> 0.5 (inset half a
#   texel at the row edge). u still grows to the viewer's right (never mirrored). The plaster is near white: every
#   shophouse wall vertex carries one of SHOP_TINTS (by building id) as its colour, the material multiplies it in
#   (vertex_color_use_as_albedo).
#   One tile row covers one storey of the building's own storey height (height / levels: 3.2 m towers, 3.6 m
#   shophouse/mall); equivalent to the plan's "u = length / 3 m, v = levels" with uv1_scale = (3 / TILE_W,
#   1 / TILE_STOREYS, 1) folded into the UVs. Roof uv = world (x, z) / 4 m.
#   GROUND (Wave 8 city, spec 14.4): every kerbed carriageway (width >= KERB_MIN_ROAD_W, not a bridge) gets a paved
#   apron, an APRON_W ribbon of the sidewalk material just outside its kerbs (_emit_apron), at APRON_Y (above the
#   campus area plane, under parks), outside the junction discs like the kerbs, pieces over water dropped; one mesh
#   "Aprons" per region, no collider (it is paint on the ground, the walk floor stays where it was). In the vice art
#   style the region ground, park and forest materials and the FreeRoam plane (roam_ground_material) use the calm
#   code-drawn city_ground_vice.png (8 m tile) tinted by the ground set (GROUND_SETS; LookSwitch picks it); classic
#   keeps the old lawn. Parks of PARK_CLUMP_M2 and more get their trees in clumps (same count), except a park within
#   PARK_CINE_KEEP_M of a baked cinematic stage (NightRoads.cine_clear_points), which keeps the old uniform points.
#   The open central lawn (landmark central_lawn [x, z, radius], stream parks dresses it: path ring, palms, big top)
#   gets no generic park trees: the park containing its centre is left bare and no tree point falls within its radius.
#   UV2 (Wave 8 city, spec 14.2): the walls of WINDOW_GRID_STYLES (tower, beverly) also carry uv2 = (uv + offset) /
#   WINDOW_GRID, the offset a whole number of tiles per building and edge (_window_grid_base): their night emission map
#   is a WINDOW_GRID x WINDOW_GRID grid of window tiles with about a third lit, sampled on UV2 (ViceStyle sets
#   emission_on_uv2), so every tower lights a different scatter of rooms. Every building of >= 10 storeys with a plant
#   room gets a red warning light on it: one MultiMeshInstance3D "RoofLights" per region, group vice_neon (night only).
#
# MICROSOFT FOOTPRINTS ("source": "msft", ~2.5k unnamed tube houses / warehouses merged by tools/osm_to_mapdata.py,
#   ids >= 9e9): never one node per building. msft_footprints() first clips every footprint MSFT_ROAD_CLEAR m off each
#   carriageway ribbon (+ kerb), MSFT_FOOTWAY_CLEAR m off each drawn footway / steps / path ribbon (lanes == 0), out of
#   OSM buildings, water and the msft footprints placed before it (the imagery outlines overlap the OSM road widths by
#   up to 4 m and each other at party walls); then every clipped piece is opened (eroded and dilated by MSFT_OPEN_R,
#   clipped back to the piece) so thin fins and necks under 2 * MSFT_OPEN_R vanish, and parts under MSFT_MIN_PIECE_M2
#   or thinner than MSFT_MIN_WIDTH_M are dropped. _build_msft_chunks() groups the buildings by the MSFT_CHUNK_M cell of
#   their centroid and appends the same _emit_building() geometry as build_building() into per-material batches:
#   one MeshInstance3D "MSChunk_<gx>_<gz>" per cell (surfaces walls_<style>, roof, parapet, tank; lod 2: one box
#   surface), meta source = "msft", building_ids (Array[int]) and tank_count, visibility_range_end 700 m (lod 0) /
#   450 m (lod >= 1) with a 40 m self fade, no Label3D, and one StaticBody3D "Col" per chunk with LEAN shapes, never a
#   trimesh of the render mesh (no Mesh.get_faces() / TriangleMesh cache on the chunk meshes): per footprint piece a
#   ConvexPolygonShape3D prism (ground .. roof) when the piece is convex, else a ConcavePolygonShape3D of its walls and
#   flat roof only (no parapet, no tank). Shophouse facades start on a per-id whole 4 m bay (u0) so neighbours differ
#   in colour; ~MSFT_TANK_SHARE of the roofs (deterministic per id) carry a stainless-steel water tank on two legs
#   (<= TANK_MAX_TRIS triangles, visual only). skip_building_ids applies before clipping.
#
# Y STACK: ground -0.03 | area planes 0.0..0.035 by kind | roads 0.05 | lane overlay +0.01 | footways 0.12
#   (dipping to 0.03 where they cross a carriageway) | kerb top 0.15 | water -0.3 (ground cut out around it,
#   banks down to -0.5) | bridges ramp to +6 m over 40 m with 0.9 m barriers, deck underside and pillars.
# ROAD RULES: one carriageway per way (oneway ways are single carriageways: edge lines only, no centre line);
#   roundabout pieces are plain ribbons; bridge == true raises the ribbon; lanes == 0 (footway/steps/path) =
#   1.5..2.5 m sidewalk ribbon without kerbs; kerbs are cut inside junction discs so no kerb crosses a junction.
# CORRIDOR EXTENT: region_shape("corridor") is the route polyline buffered by scope.corridor_radius (150 m),
#   never bounds("corridor") (whole OSM ways are tagged corridor, so that AABB spans 5 x 8 km).
class_name MapBuilder
extends RefCounted

# Task 2 tile table (= TILE_W / TILE_STOREYS in generate_city_textures.py)
const TILE_W: Dictionary = {"tower": 3.0, "beverly": 3.0, "mall": 6.0, "industrial": 6.0, "shophouse": 32.0}
const TILE_STOREYS: Dictionary = {"tower": 1, "beverly": 1, "mall": 1, "industrial": 1, "shophouse": 2}
const STOREY_M: float = 3.2
const NORMAL_MAPPED_STYLES: Array[String] = ["tower", "beverly"]
## Styles whose walls carry UV2 into the WINDOW_GRID x WINDOW_GRID window grid of their emission map (header).
const WINDOW_GRID_STYLES: Array[String] = ["tower", "beverly"]
const WINDOW_GRID: int = 8
## Rooftop warning light: a small red box on top of the plant room (6 x 2.6 x 4 m at height + 1.3).
const ROOF_LIGHT_SIZE: float = 0.9
const ROOF_LIGHT_COLOR: Color = Color(1.0, 0.12, 0.08)
const ROOF_LIGHT_ENERGY: float = 3.0

const GROUND_Y: float = -0.03
const ROAD_Y: float = 0.05
const OVERLAY_LIFT: float = 0.01
const FOOTWAY_Y: float = 0.12
const FOOTWAY_DIP_Y: float = 0.03
const KERB_ABOVE_ROAD: float = 0.10   # kerb top = ROAD_Y + 0.10 = 0.15
const KERB_W: float = 0.3
const KERB_MIN_ROAD_W: float = 5.0    # 4 m service lanes get no kerb
## Wave 8 city (header "GROUND"): the paved apron outside the kerbs.
const APRON_W: float = 3.0
const APRON_Y: float = 0.0075
const APRON_PIECE_M: float = 8.0
## The calm vice ground (header "GROUND"): texture, tile and the two tint sets (per material: region ground, park,
## forest, the FreeRoam plane).
const GROUND_VICE_TEX: String = "city_ground_vice.png"
const GROUND_VICE_TILE_M: float = 8.0
const GROUND_SETS: Dictionary = {
	"A": {"name": "ô liu bụi", "ground": Color(0.86, 0.8, 0.7), "park": Color(0.8, 0.84, 0.68), "forest": Color(0.66, 0.72, 0.58), "roam": Color(0.86, 0.8, 0.7)},
	"B": {"name": "xanh dịu", "ground": Color(0.72, 0.84, 0.7), "park": Color(0.68, 0.88, 0.66), "forest": Color(0.58, 0.74, 0.56), "roam": Color(0.72, 0.84, 0.7)},
}
const GROUND_SET_DEFAULT: String = "A"
## Parks at least this big get clumped trees; a park within PARK_CINE_KEEP_M of a cinematic stage keeps uniform ones.
const PARK_CLUMP_M2: float = 6000.0
const PARK_CINE_KEEP_M: float = 90.0
const WATER_Y: float = -0.3
const POOL_Y: float = 0.035
const BRIDGE_H: float = 6.0
const BRIDGE_RAMP_M: float = 40.0
const BARRIER_H: float = 0.9
const BARRIER_W: float = 0.3
const DECK_T: float = 0.7
const PILLAR_EVERY_M: float = 25.0
const OVERLAY_TILE_M: float = 4.0
const ROOF_TILE_M: float = 4.0
const WATER_TILE_M: float = 8.0
const RIBBON_STEP_M: float = 8.0
const FOOTWAY_STEP_M: float = 4.0
const TREE_M2: float = 250.0
const FOREST_M2: float = 120.0
const MAX_TREES_PER_REGION: int = 1500
const HASH_CELL: float = 64.0
const BIG_AREA_SKIP_M2: float = 300000.0   # district-level landuse polygons are just ground
const AREA_Y: Dictionary = {"other": 0.0, "campus": 0.005, "park": 0.01, "pitch": 0.02, "parking": 0.02, "pool": POOL_Y, "water_park": POOL_Y}
const CLASS_ALIAS: Dictionary = {"primary_link": "primary", "secondary_link": "secondary", "tertiary_link": "tertiary", "motorway_link": "motorway", "unclassified": "residential", "living_street": "residential"}
const INVALID_NAME_CHARS: Array[String] = [".", ":", "@", "/", "\"", "%"]
# Microsoft footprints (header "MICROSOFT FOOTPRINTS")
const MSFT_CHUNK_M: float = 128.0
const MSFT_VIS_END_LOD0: float = 700.0
const MSFT_VIS_END_FAR: float = 450.0
const MSFT_VIS_MARGIN: float = 40.0
const MSFT_ROAD_CLEAR: float = 0.7      # gap between a clipped footprint and the kerb (or the edge of a kerb-less lane)
const MSFT_FOOTWAY_CLEAR: float = 0.3   # gap between a clipped footprint and the edge of a drawn footway ribbon
const MSFT_MIN_PIECE_M2: float = 6.0
const MSFT_MIN_WIDTH_M: float = 1.0     # 2 * area / perimeter of a kept piece (~ its width)
const MSFT_OPEN_R: float = 0.5          # opening radius: parts / fins narrower than 2 * MSFT_OPEN_R are dropped
const MSFT_CONVEX_TOL_M2: float = 0.05  # hull area - piece area up to which a piece gets a convex collider
const MSFT_TANK_SHARE: float = 0.4
const SHOPHOUSE_BAY_M: float = 4.0      # one front cell of the 32 m shophouse atlas (8 cells)
## Wave 8 city atlas (city_shophouse_facade.png, 2048 x 1024, header "SHOPHOUSE ATLAS"): the top half (v 0 .. 0.5)
## holds the eight open fronts, the bottom half (v 0.5 .. 1) the side and back walls; each half is one 2-storey row.
const SHOP_ATLAS_ROW_V: float = 0.5
const SHOP_ATLAS_PX: Vector2 = Vector2(2048.0, 1024.0)
## A shophouse edge is a front when a carriageway lies within this reach along its outward normal.
const SHOP_FRONT_REACH_M: float = 14.0
const SHOP_FRONT_MIN_M: float = 2.5
## Per-building pastel tints of the near-white plaster (sRGB vertex colours), the colours of Vietnamese tube houses:
## cream, mint, pale yellow, salmon, sky blue, lilac. About 20-45 % off white: the day grade washes out anything weaker
## and pushes green up (a yellow with G = R renders lime).
const SHOP_TINTS: Array[Color] = [Color(1.0, 0.87, 0.72), Color(0.74, 0.94, 0.82), Color(1.0, 0.86, 0.52),
	Color(1.0, 0.76, 0.66), Color(0.74, 0.88, 1.0), Color(0.86, 0.78, 1.0)]
const FOOTWAY_MIN_W: float = 1.5
const FOOTWAY_MAX_W: float = 2.5
const TANK_R: float = 0.45
const TANK_L: float = 1.6
const TANK_LEG_H: float = 0.3
const TANK_CLEAR: float = 0.4           # tank footprint margin to the roof edge (parapet 0.3 m thick)
const TANK_SEGMENTS: int = 8
const TANK_MAX_TRIS: int = 30           # _emit_roof_tank budget (7 drum facets + two 8-gon caps + two leg plates)
# Palms (header "PALMS")
const PALM_SPACING_M: float = 14.0
const PALM_VERGE_M: float = 2.6           # palm line = carriageway half width + 2.6 m
const PALM_OWN_ROAD_CLEAR: float = 2.0    # min gap to the edge of the palm's own carriageway (inside of a bend)
const PALM_ROAD_CLEAR: float = 3.0        # min gap to the edge of any other carriageway
const PALM_FOOT_CLEAR: float = 0.6        # min gap to the edge of a drawn footway ribbon
const PALM_BUILDING_CLEAR: float = 1.0
const PALM_WATER_CLEAR: float = 1.5
const PALM_JUNCTION_CLEAR: float = 12.0
const PALM_TREE_CLEAR: float = 3.5        # min distance to a park / forest tree of the same region (no palm in a canopy)
const PALM_HOTSPOT_CLEAR: float = 8.0
const PALM_GATE_CLEAR: float = 9.0
const PALM_BE6_RING_M: float = 25.0
const MAX_PALMS_PER_REGION: int = 1500
## Phố thật roads (header "PALMS"): verges that get no palms (street trees or nothing instead), except within
## PALM_CINE_KEEP_M of a baked cinematic stage, where the palms the stage was baked with stay.
const NO_PALM_VERGES: Array[String] = ["broadleaf", "shade", "none"]
const PALM_CINE_KEEP_M: float = 60.0
# Phố thật roads (header "ROAD PROFILES")
const WALK_KINDS: Array[String] = ["tiles", "tiles2", "forecourt", "brick", "grass"]
const WALK_MATERIAL: Dictionary = {"tiles": "sidewalk", "tiles2": "walk_tiles2", "forecourt": "walk_forecourt", "brick": "walk_brick", "grass": "park"}
const KERB_PAINT_M: float = 6.0          # red / white kerb paint this far from a junction disc on VGP roads
const KERB_PAINT_STEP_M: float = 2.0
const TACTILE_W: float = 0.4
const TACTILE_IN: float = 0.8            # the yellow tactile line starts this far behind the kerb
const MARK_LIFT: float = 0.004
const TACTILE_ROADS: Dictionary = {"Đường Hải Đăng": "north", "Đường Cầu Vồng 5": "both"}
const RUMBLE_ROADS: Array[String] = ["Đường Cầu Vồng 5"]
const RUMBLE_W: float = 0.35
const RUMBLE_GAP: float = 1.0            # between bars (edge to edge)
const RUMBLE_COUNT: int = 6
const RUMBLE_BEFORE_M: float = 15.0      # the last bar this far before the junction disc
const VIADUCT_PIER_EVERY_M: float = 38.0
const VIADUCT_PIER_SIZE: Vector2 = Vector2(2.4, 1.6)   # across the deck, along it
const VIADUCT_PIER_SLIDE_M: float = 12.0   # a pier in a ground carriageway slides this far along the deck at most
const VIADUCT_PARAPET_H: float = 1.1

static var _mats: Dictionary = {}
## The ground set in use (GROUND_SETS key) and the FreeRoam ground materials handed out (WeakRef), retinted on a change.
static var ground_set: String = GROUND_SET_DEFAULT
static var _roam_grounds: Array = []
## Water polygons by HASH_CELL cell (indices into _water_cache), for the apron.
static var _water_hash_md: MapData = null
static var _water_hash: Dictionary = {}
static var _style_mats: Dictionary = {}
## Rooftop light points (Array of Vector3) collected while build_region() builds its buildings (null outside).
static var _roof_lights: Variant = null
static var _tree_meshes: Array = []          # ArrayMesh variants: 3 baked FPTUCampusBuilder tropical trees
static var _hash_md: MapData = null
static var _seg_hash: Dictionary = {}        # Vector2i cell -> Array[Vector2i(carriageway index, segment index)]
static var _carriageways: Array = []         # [PackedVector2Array points, float width]
static var _discs: Array = []                # [Vector2 centre, float radius] junction discs (no kerb / no lines inside)
static var _disc_hash: Dictionary = {}       # Vector2i cell -> Array[int]
static var _max_disc_r: float = 0.0
static var _max_road_w: float = 0.0
static var _footways: Array = []             # [PackedVector2Array points, float drawn width] (lanes == 0 ways)
static var _foot_hash: Dictionary = {}       # Vector2i cell -> Array[Vector2i(footway index, segment index)]
static var _max_foot_w: float = 0.0
static var _water_cache_md: MapData = null
static var _water_cache: Array = []          # PackedVector2Array polygons of every water body (all regions)
static var _osm_md: MapData = null
static var _osm_polys: Array = []            # PackedVector2Array outer ring of every OSM building (all regions)
static var _osm_boxes: Array = []            # Rect2 per _osm_polys entry
static var _osm_hash: Dictionary = {}        # Vector2i cell -> Array[int] into _osm_polys
static var _cway_ids: Array = []             # road id per _carriageways entry (palms: own carriageway vs others)
static var _names_md: MapData = null
static var _names_by_id: Dictionary = {}   # road id -> name (rumble bars: named junctions)
static var _cway_bridge: Array = []          # true per _carriageways entry that is a bridge deck (viaduct piers)
## The viaduct pier centres of the last _build_roads (map plane; tests: spacing, none in a ground carriageway).
static var viaduct_piers: PackedVector2Array = PackedVector2Array()
static var _palm_md: MapData = null
static var _palm_bld: Array = []             # [PackedVector2Array outline, Rect2 bbox] of every building (OSM + raw msft)
static var _palm_bld_hash: Dictionary = {}   # Vector2i cell -> Array[int] into _palm_bld
static var _palm_water: Array = []           # [PackedVector2Array polygon, Rect2 bbox] of every water body


## A SurfaceTool plus its vertex count (SurfaceTool cannot be asked whether it is empty).
class Batch:
	var st: SurfaceTool
	var n: int = 0
	## Window grid walls (WINDOW_GRID_STYLES): every vertex also gets uv2 = (uv + uv2_off) / WINDOW_GRID; uv2_base is
	## the building's whole-tile offset, _emit_walls() adds a per-edge one.
	var uv2_on: bool = false
	var uv2_base: Vector2 = Vector2.ZERO
	var uv2_off: Vector2 = Vector2.ZERO
	## Shophouse walls: the building id (hashes the front cells), and every vertex gets colour `col` (the tint).
	var bid: int = 0
	var col_on: bool = false
	var col: Color = Color.WHITE

	func _init() -> void:
		st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)


# ===========================================================================
# PUBLIC API
# ===========================================================================

## Builds one region ("campus" | "corridor" | "vinhomes") under `parent` and returns its root Node3D.
## opts: colliders (true), roads (true), buildings (true), water (true), areas (true), trees (true), labels (true),
##       skip_building_ids ([]: OSM or msft ids), skip_area_ids ([]: area ids drawn by someone else, e.g. the FPT plot that
##       FPTUCampusBuilder covers with its own grass), lod (0 full | 1 no labels/trees | 2 boxes only), y (0.0 ground offset),
##       palms (false: one PalmField along the carriageways, header "PALMS"; pass it only for the vice art style),
##       palm_spacing (14.0 m), palm_verge (2.6 m behind the carriageway edge; Stage 1 moves its palms behind the
##       RoadManager route-tree row), palm_colliders (false: one CylinderShape3D per trunk), palm_keepout ([]: extra
##       [Vector2 centre, float radius] discs kept free of palms), palm_verge_rule (true: the rs-roads verge rule, header
##       "PALMS"; Màn 1 passes false and keeps the palms it had before the wave: every eligible verge, one spacing),
##       landmarks (false: true adds Landmarks.keepout's discs to the palm keep-out; free roam passes it, Màn 1 does not).
static func build_region(parent: Node3D, md: MapData, region: String, opts: Dictionary = {}) -> Node3D:
	var t0: int = Time.get_ticks_msec()
	var o: Dictionary = _defaults(opts)
	var m: Dictionary = materials()
	var root := Node3D.new()
	root.name = "Map_" + region
	root.set_meta("region", region)
	if float(o["y"]) != 0.0:
		root.position.y = float(o["y"])
	parent.add_child(root)
	_prepare_road_index(md)
	_apply_ground_style(m)
	var water_polys: Array = _water_polygons(md)
	_build_ground(root, md, region, water_polys, m)
	if bool(o["areas"]):
		_build_areas(root, md, region, water_polys, m, o)
	if bool(o["water"]):
		_build_water(root, md, region, m)
	if bool(o["roads"]):
		_build_roads(root, md, region, m, o)
	if bool(o["buildings"]):
		_roof_lights = []
		_build_buildings(root, md, region, m, o)
		_build_roof_lights(root, _roof_lights)
		_roof_lights = null
	if bool(o["labels"]) and int(o["lod"]) == 0:
		_build_pois(root, md, region, m)
	if bool(o["palms"]):
		_build_palms(root, md, region, o)
	for c: Node in root.get_children():
		c.set_meta("region", region)
	root.set_meta("build_ms", Time.get_ticks_msec() - t0)
	return root


## The planar extent of a region: campus / vinhomes = disc of scope.*_radius (+40 m margin), corridor = the route
## polyline buffered by scope.corridor_radius. Ground planes and culling helpers use this, never bounds("corridor").
static func region_shape(md: MapData, region: String) -> Array:
	var scope: Dictionary = md.data.get("scope", {})
	match region:
		"campus":
			return [_disc_poly(Vector2.ZERO, float(scope.get("campus_radius", 700.0)) + 40.0, 64)]
		"vinhomes":
			var c: Array = scope.get("vinhomes_center", [0.0, 0.0])
			return [_disc_poly(Vector2(float(c[0]), float(c[1])), float(scope.get("vinhomes_radius", 900.0)) + 40.0, 64)]
		_:
			var r: float = float(scope.get("corridor_radius", 150.0)) + 40.0
			var pts: PackedVector2Array = md.route_points(0.0)
			if pts.size() < 2:
				return []
			var polys: Array = Geometry2D.offset_polyline(pts, r, Geometry2D.JOIN_ROUND, Geometry2D.END_ROUND)
			var out: Array = []
			for p: PackedVector2Array in polys:
				if not _is_hole_of_any(p, polys):
					out.append(p)
			return out


## True when the map-plane point lies inside region_shape(region).
static func region_contains(md: MapData, region: String, p: Vector2) -> bool:
	for poly: PackedVector2Array in region_shape(md, region):
		if Geometry2D.is_point_in_polygon(p, poly):
			return true
	return false


## One road ribbon (mitred joints) as a MeshInstance3D with children "Lines" (lane overlay), "Kerbs" and a
## StaticBody3D trimesh collider. opts: y (ROAD_Y), kerb (true), overlay (true), oneway (false), bridge (false),
## colliders (true), material (asphalt), lanes (2).
static func build_road(parent: Node3D, points: PackedVector2Array, width: float, opts: Dictionary = {}) -> MeshInstance3D:
	var m: Dictionary = materials()
	if points.size() < 2:
		return null
	var bridge: bool = bool(opts.get("bridge", false))
	var y: float = float(opts.get("y", ROAD_Y))
	var pts3: PackedVector3Array = _road_profile(points, bridge, y)
	var rb := Batch.new()
	_emit_ribbon(rb, pts3, width, 0.0, 0.0, 1.0, 1.0 / OVERLAY_TILE_M)
	var mat: Material = opts.get("material", m["asphalt"])
	var mi: MeshInstance3D = _commit(rb, mat, "Road")
	if mi == null:
		return null
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	if bool(opts.get("overlay", true)):
		var ob := Batch.new()
		_emit_overlay(ob, pts3, width, bool(opts.get("oneway", false)))
		var omi: MeshInstance3D = _commit(ob, m["overlay"], "Lines")
		if omi:
			omi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.add_child(omi)
	var colliders: bool = bool(opts.get("colliders", true))
	if bridge:
		var bb := Batch.new()
		_emit_bridge_parts(bb, pts3, width)
		var bmi: MeshInstance3D = _commit(bb, m["barrier"], "BridgeParts")
		if bmi:
			mi.add_child(bmi)
			if colliders:
				_add_trimesh_collider(bmi)
	elif bool(opts.get("kerb", true)):
		var kb := Batch.new()
		_emit_kerbs(kb, pts3, width)
		var kmi: MeshInstance3D = _commit(kb, m["kerb"], "Kerbs")
		if kmi:
			mi.add_child(kmi)
			if colliders:
				_add_trimesh_collider(kmi)
	if colliders:
		_add_trimesh_collider(mi)
	return mi


## Wave 7 (stream hud): the world name labels (building and POI names): group, size (metres per font pixel at font size
## 48) and the distances. Fix round, the size decision: a building name is read while walking up to it and never
## dominates: one size, letters about 1.3 m (LABEL_PX x 48), shown from LABEL_NEAR_M to LABEL_FAR_M, fading in over
## LABEL_NEAR_FADE_M at the near end and out over LABEL_FADE_M at the far end (it used to show only beyond 70 m, as a
## distant landmark, and was gone by the time the player reached the building).
const LABEL_GROUP: StringName = &"world_name_labels"
const LABEL_PX: float = 0.027
const LABEL_NEAR_M: float = 15.0
const LABEL_NEAR_FADE_M: float = 6.0
const LABEL_FAR_M: float = 90.0
const LABEL_FADE_M: float = 15.0
## POI signs (font size 36): 0.43 m letters, a name wraps at about 5 m, the sign shows up to POI_FAR_M.
const POI_PX: float = 0.012
const POI_WRAP_PX: float = 420.0
const POI_FAR_M: float = 80.0


## A world name label joins LABEL_GROUP, hidden from the start when WorldLabels hides the names now (fix round: a label
## built under the map or a cinematic used to show until the next change).
static func as_world_label(l: Label3D) -> Label3D:
	l.add_to_group(LABEL_GROUP)
	l.visible = not WorldLabels.names_hidden
	return l


## One building: walls (facade tile UVs, see header), flat roof (city_roof_flat.png), parapet, optional rooftop
## plant room, StaticBody3D with a ConcavePolygonShape3D of the whole mesh, Label3D with the display name.
## The geometry is _emit_building(), shared with the merged Microsoft chunks.
static func build_building(parent: Node3D, b: Dictionary, opts: Dictionary = {}) -> Node3D:
	# wave "phố thật" (stream towers): skinned towers are built by TowerKit (its header holds the contract)
	if TowerKit.handles(b, opts):
		return TowerKit.build(parent, b, opts)
	var o: Dictionary = _defaults(opts)
	var m: Dictionary = materials()
	var style: String = str(b.get("style", "shophouse"))
	var levels: int = _building_levels(b)
	var height: float = _building_height(b)
	var outer: PackedVector2Array = _open(MapData.poly(b.get("outer", [])))
	if outer.size() < 3:
		return null
	var inners: Array = []
	for ring: Variant in b.get("inner", []):
		var r: PackedVector2Array = _open(MapData.poly(ring))
		if r.size() >= 3:
			inners.append(r)
	var wb := Batch.new()
	var rb := Batch.new()
	var pb := Batch.new()
	if style in WINDOW_GRID_STYLES:
		wb.uv2_on = true
		wb.uv2_base = _window_grid_base(int(b.get("id", 0)))
	_shop_batch(wb, style, int(b.get("id", 0)))
	_emit_building(wb, rb, pb, outer, inners, style, levels, height, 0.0)
	var mesh := ArrayMesh.new()
	wb.st.generate_tangents()
	wb.st.commit(mesh)
	mesh.surface_set_name(0, "walls")
	mesh.surface_set_material(0, _mat_for_style(style))
	rb.st.commit(mesh)
	mesh.surface_set_name(1, "roof")
	mesh.surface_set_material(1, m["roof"])
	pb.st.commit(mesh)
	mesh.surface_set_name(2, "parapet")
	mesh.surface_set_material(2, m["parapet"])
	var ph: float = _parapet_h(style)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.name = building_node_name(b)
	mi.set_meta("building_id", int(b.get("id", 0)))
	parent.add_child(mi)
	if bool(o["colliders"]):
		_add_trimesh_collider(mi)
	var text: String = str(b.get("display", ""))
	if text == "":
		text = str(b.get("name", ""))
	if bool(o["labels"]) and int(o["lod"]) == 0 and text != "":
		var c: Vector2 = _centroid(outer)
		var l := Label3D.new()
		l.text = text
		l.font_size = 48
		# Wave 7 (stream hud): modest name labels (they were 2.4 m / 1.2 m: the largest text on screen inside the campus,
		# right behind the HUD). Fix round: one size, about 1.3 m letters, from LABEL_NEAR_M to LABEL_FAR_M with a fade at
		# both ends; WorldLabels hides the group in cinematics, in missions and under the map.
		l.pixel_size = LABEL_PX
		l.outline_size = 10
		l.modulate = Color(0.12, 0.10, 0.22)
		l.outline_modulate = Color(1.0, 1.0, 1.0, 0.9)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.position = Vector3(c.x, height + ph + 2.5, c.y)
		l.visibility_range_begin = LABEL_NEAR_M
		l.visibility_range_begin_margin = LABEL_NEAR_FADE_M
		l.visibility_range_end = LABEL_FAR_M
		l.visibility_range_end_margin = LABEL_FADE_M
		l.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		as_world_label(l)
		mi.add_child(l)
	return mi


## One water body: kind "area" -> polygon at WATER_Y, kind "line" -> buffered polyline; plus bank walls.
static func build_water(parent: Node3D, w: Dictionary) -> Node3D:
	var m: Dictionary = materials()
	var poly: PackedVector2Array = _water_polygon(w)
	if poly.size() < 3:
		return null
	var wb := Batch.new()
	_emit_polygon(wb, poly, WATER_Y, Vector3.UP, 1.0 / WATER_TILE_M)
	var mi: MeshInstance3D = _commit(wb, m["water"], "Water")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	var bb := Batch.new()
	_emit_bank(bb, poly)
	var bmi: MeshInstance3D = _commit(bb, m["bank"], "Banks")
	if bmi:
		mi.add_child(bmi)
	return mi


## One area polygon (park = grass + trees, pitch = green + white outline, parking = dark + bay stripes,
## pool = blue plane + white kerb, campus/other = light plane). `m` = materials().
static func build_area(parent: Node3D, a: Dictionary, m: Dictionary, opts: Dictionary = {}) -> Node3D:
	var o: Dictionary = _defaults(opts)
	var poly: PackedVector2Array = _open(MapData.poly(a.get("outer", [])))
	if poly.size() < 3:
		return null
	var kind: String = str(a.get("kind", "other"))
	var tag: String = str(a.get("tag", ""))
	var key: String = _area_material_key(kind, tag)
	var y: float = float(AREA_Y.get(kind, 0.0))
	var b := Batch.new()
	_emit_polygon(b, poly, y, Vector3.UP, 1.0 / 6.0)
	var mi: MeshInstance3D = _commit(b, m[key], "Area_" + kind)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	var lines := Batch.new()
	_emit_area_lines(lines, kind, poly, y)
	var lmi: MeshInstance3D = _commit(lines, m["line"], "AreaLines")
	if lmi:
		lmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.add_child(lmi)
	if bool(o["trees"]) and int(o["lod"]) == 0:
		var density: float = _tree_density(kind, tag)
		if density > 0.0:
			var pts := PackedVector2Array()
			_sample_tree_points(poly, [poly], float(a.get("area", _abs_area(poly))) / density, int(a.get("id", 1)), pts)
			_build_trees(mi, pts, o)
	return mi


## Node name for a building: "BE6" for "Tòa BE6", the OSM name without spaces for other named buildings
## (invalid node-name characters replaced by "_"), "B<id>" for unnamed ones.
static func building_node_name(b: Dictionary) -> String:
	var n: String = str(b.get("name", "")).strip_edges()
	for prefix: String in ["Tòa nhà ", "Tòa "]:
		if n.begins_with(prefix):
			n = n.substr(prefix.length())
			break
	n = n.replace(" ", "")
	for ch: String in INVALID_NAME_CHARS:
		n = n.replace(ch, "_")
	if n == "":
		n = "B%d" % int(b.get("id", 0))
	return n


## Shared materials: campus keys reused from FPTUCampusBuilder.make_materials() (asphalt, line, yellow_line,
## white, dark, granite, concrete, pitch, leaf*, trunk) plus the map-specific ones (ground, park, other,
## campus_area, parking, pool, water, bank, kerb, sidewalk, roof, parapet, overlay, barrier, pole, sign_blue, box).
static func materials() -> Dictionary:
	if not _mats.is_empty():
		return _mats
	LookSwitch.ensure_loaded()   # W8 city: the saved ground set before the ground materials are made
	var cm: Dictionary = FPTUCampusBuilder.make_materials()
	var m: Dictionary = _mats
	for k: String in ["asphalt", "line", "yellow_line", "white", "dark", "granite", "concrete", "pitch", "leaf", "leaf2", "leaf3", "trunk", "palm_trunk", "steel"]:
		m[k] = cm[k]
	var ground: StandardMaterial3D = _tex_mat("grass_lawn.png", Color("#7F8A4E"), true, 1.0 / 3.5, 0.95, "grass_lawn_n.png", 0.35)
	ground.albedo_color = Color(0.84, 0.82, 0.64)
	m["ground"] = ground
	var park: StandardMaterial3D = _tex_mat("grass_lawn.png", Color("#4A8036"), true, 1.0 / 3.0, 0.95, "grass_lawn_n.png", 0.45)
	park.albedo_color = Color(0.90, 1.0, 0.84)
	m["park"] = park
	var forest: StandardMaterial3D = _tex_mat("grass_lawn.png", Color("#3E7030"), true, 1.0 / 3.0, 0.95, "grass_lawn_n.png", 0.45)
	forest.albedo_color = Color(0.70, 0.86, 0.64)
	m["forest"] = forest
	for k: String in ["ground", "park", "forest"]:
		var gm: StandardMaterial3D = m[k]
		gm.set_meta("ground_classic", [gm.albedo_texture, gm.albedo_color, gm.uv1_scale, gm.normal_enabled])
	var other: StandardMaterial3D = _tex_mat("sidewalk_tiles.png", Color("#B9B2A4"), true, 1.0 / 2.0, 0.9, "sidewalk_tiles_n.png", 0.4)
	other.albedo_color = Color(0.80, 0.78, 0.74)
	m["other"] = other
	var campus_area: StandardMaterial3D = _tex_mat("sidewalk_tiles.png", Color("#B4B2AC"), true, 1.0 / 2.0, 0.9, "sidewalk_tiles_n.png", 0.4)
	campus_area.albedo_color = Color(0.88, 0.87, 0.80)
	m["campus_area"] = campus_area
	m["sand"] = _plain(Color("#D9C79A"), 0.95)
	var parking: StandardMaterial3D = _tex_mat("asphalt_road_hd.png", Color("#3A3F46"), true, 0.12, 0.9, "asphalt_road_n.png", 0.5)
	parking.albedo_color = Color(0.82, 0.82, 0.86)
	m["parking"] = parking
	var pool: StandardMaterial3D = _plain(Color(0.42, 0.80, 0.90), 0.12)
	pool.metallic = 0.25
	m["pool"] = pool
	var water: StandardMaterial3D = _tex_mat("city_canal_water.png", Color(0.1, 0.55, 0.6), false, 1.0, 0.15)
	water.metallic = 0.3
	water.albedo_color = Color(0.9, 0.97, 1.0)
	m["water"] = water
	m["bank"] = _plain(Color(0.46, 0.42, 0.36), 0.95)
	m["kerb"] = _plain(Color(0.78, 0.77, 0.73), 0.9)
	m["sidewalk"] = _tex_mat("sidewalk_tiles.png", Color("#C3AF8C"), true, 1.0 / 1.6, 0.9, "sidewalk_tiles_n.png", 0.5)
	m["roof"] = _tex_mat("city_roof_flat.png", Color("#B9AEA8"), false, 1.0, 0.92)
	m["parapet"] = _plain(Color(0.90, 0.88, 0.84), 0.85)
	var overlay: StandardMaterial3D = _tex_mat("city_road_overlay.png", Color(1, 1, 1, 0), false, 1.0, 0.85)
	overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	overlay.alpha_scissor_threshold = 0.35
	overlay.set_meta("night_line", true)   # ViceStyle: lane paint glows softly at night only (no emission here / in classic)
	m["overlay"] = overlay
	m["barrier"] = _plain(Color(0.74, 0.74, 0.72), 0.88)
	m["pole"] = _plain(Color(0.35, 0.37, 0.4), 0.45)
	m["sign_blue"] = _plain(Color(0.12, 0.38, 0.78), 0.5)
	m["box"] = _plain(Color(0.84, 0.80, 0.78), 0.9)
	# phố thật roads (header "ROAD PROFILES"): the apron kinds, kerb paint, yellow road marks, the viaduct concrete
	m["walk_tiles2"] = _tex_mat("road_tiles2.png", Color("#C8BEA6"), false, 1.0, 0.9)
	var fc: StandardMaterial3D = _tex_mat("road_forecourt.png", Color("#B5B0A6"), false, 1.0, 0.95)
	fc.uv1_scale = Vector3(0.5, 0.5, 1.0)   # apron UVs run 1 per 2 m, the forecourt texture spans 4 m
	m["walk_forecourt"] = fc
	m["walk_brick"] = _tex_mat("road_brick.png", Color("#B9715E"), false, 1.0, 0.9)
	m["kerb_paint"] = _tex_mat("road_kerb_rw.png", Color("#C8302C"), false, 1.0, 0.8)
	m["road_marks"] = _plain(Color("#F2C200"), 0.7)
	m["viaduct"] = _plain(Color("#B9BBB8"), 0.85)
	var tank: StandardMaterial3D = _plain(Color(0.80, 0.81, 0.83), 0.3)   # brushed stainless steel water tank
	tank.metallic = 0.8
	tank.cull_mode = BaseMaterial3D.CULL_DISABLED   # one-quad leg plates seen from both sides (_emit_roof_tank)
	m["tank"] = tank
	return m


# ===========================================================================
# REGION PARTS
# ===========================================================================

static func _defaults(opts: Dictionary) -> Dictionary:
	var o: Dictionary = {"colliders": true, "roads": true, "buildings": true, "water": true, "areas": true, "trees": true, "labels": true, "skip_building_ids": [], "skip_area_ids": [], "lod": 0, "y": 0.0,
		"palms": false, "palm_spacing": PALM_SPACING_M, "palm_verge": PALM_VERGE_M, "palm_colliders": false, "palm_keepout": [], "palm_verge_rule": true,
		"landmarks": false}
	for k: Variant in opts.keys():
		o[k] = opts[k]
	return o


static func _build_ground(root: Node3D, md: MapData, region: String, water_polys: Array, m: Dictionary) -> void:
	var pieces: Array = _subtract(region_shape(md, region), water_polys)
	var b := Batch.new()
	for piece: PackedVector2Array in pieces:
		_emit_polygon(b, piece, GROUND_Y, Vector3.UP, 1.0 / 8.0)
	var mi: MeshInstance3D = _commit(b, m["ground"], "Ground")
	if mi:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)


static func _area_material_key(kind: String, tag: String) -> String:
	match kind:
		"park":
			return "forest" if tag == "forest" else "park"
		"pitch":
			return "pitch"
		"parking":
			return "parking"
		"pool", "water_park":
			return "pool"
		"campus":
			return "campus_area"
		_:
			match tag:
				"forest":
					return "forest"
				"meadow", "greenfield", "grass", "garden":
					return "park"
				"construction":
					return "sand"
				_:
					return "other"


static func _tree_density(kind: String, tag: String) -> float:
	if tag == "forest":
		return FOREST_M2
	if kind == "park":
		return TREE_M2
	return 0.0


static func _build_areas(root: Node3D, md: MapData, region: String, water_polys: Array, m: Dictionary, o: Dictionary) -> void:
	var batches: Dictionary = {}
	var lines := Batch.new()
	var tree_pts := PackedVector2Array()
	var lod: int = int(o["lod"])
	var skip_areas: Array = o["skip_area_ids"]
	var cine_pts: PackedVector2Array = NightRoads.cine_clear_points()
	var lawn: Vector3 = open_lawn(md)
	for a: Dictionary in md.areas(region):
		if skip_areas.has(int(a.get("id", 0))):
			continue
		var kind: String = str(a.get("kind", "other"))
		var tag: String = str(a.get("tag", ""))
		var area_m2: float = float(a.get("area", 0.0))
		if kind == "other" and area_m2 > BIG_AREA_SKIP_M2:
			continue
		var poly: PackedVector2Array = _open(MapData.poly(a.get("outer", [])))
		if poly.size() < 3:
			continue
		var key: String = _area_material_key(kind, tag)
		var y: float = float(AREA_Y.get(kind, 0.0))
		var pieces: Array = [poly] if key == "pool" else _subtract([poly], water_polys)
		if not batches.has(key):
			batches[key] = Batch.new()
		var b: Batch = batches[key]
		for piece: PackedVector2Array in pieces:
			_emit_polygon(b, piece, y, Vector3.UP, 1.0 / 6.0)
		if lod < 2:
			_emit_area_lines(lines, kind, poly, y)
		if bool(o["trees"]) and lod == 0:
			var density: float = _tree_density(kind, tag)
			if lawn.z > 0.0 and _bbox(poly).has_point(Vector2(lawn.x, lawn.y)) and Geometry2D.is_point_in_polygon(Vector2(lawn.x, lawn.y), poly):
				density = 0.0   # the open central lawn
			if density > 0.0:
				if kind == "park" and tag != "forest" and area_m2 >= PARK_CLUMP_M2 and not _near_cine_stage(poly, cine_pts):
					_sample_tree_clumps(poly, pieces, area_m2 / density, int(a.get("id", 1)), tree_pts)
				else:
					_sample_tree_points(poly, pieces, area_m2 / density, int(a.get("id", 1)), tree_pts)
	for key: String in batches.keys():
		var mi: MeshInstance3D = _commit(batches[key], m[key], "Areas_" + key)
		if mi:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
	var lmi: MeshInstance3D = _commit(lines, m["line"], "AreaLines")
	if lmi:
		lmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(lmi)
	if lawn.z > 0.0:
		var kept := PackedVector2Array()
		for tp: Vector2 in tree_pts:
			if tp.distance_to(Vector2(lawn.x, lawn.y)) > lawn.z:
				kept.append(tp)
		tree_pts = kept
	if tree_pts.size() > MAX_TREES_PER_REGION:
		var keep := PackedVector2Array()
		var step: float = float(tree_pts.size()) / float(MAX_TREES_PER_REGION)
		for i: int in range(MAX_TREES_PER_REGION):
			keep.append(tree_pts[int(float(i) * step)])
		tree_pts = keep
	if tree_pts.size() > 0:
		_build_trees(root, tree_pts, o)
	o["_tree_pts"] = tree_pts   # palms keep clear of these canopies (build_region's private copy of the opts)


## The open central lawn: Vector3(x, z, radius) from the landmark central_lawn, radius 0 when the map has none.
static func open_lawn(md: MapData) -> Vector3:
	var v: Variant = md.landmark("central_lawn")
	if v is Array and (v as Array).size() >= 3:
		return Vector3(float(v[0]), float(v[1]), float(v[2]))
	return Vector3.ZERO


static func _emit_area_lines(lines: Batch, kind: String, poly: PackedVector2Array, y: float) -> void:
	match kind:
		"pitch":
			_emit_outline_strip(lines, poly, y + 0.01, 0.12)
		"pool", "water_park":
			_emit_outline_strip(lines, poly, y + 0.005, 0.45)
		"parking":
			_emit_parking_stripes(lines, poly, y + 0.01)


static func _build_water(root: Node3D, md: MapData, region: String, m: Dictionary) -> void:
	var wb := Batch.new()
	var bb := Batch.new()
	for w: Dictionary in md.water(region):
		var poly: PackedVector2Array = _water_polygon(w)
		if poly.size() < 3:
			continue
		_emit_polygon(wb, poly, WATER_Y, Vector3.UP, 1.0 / WATER_TILE_M)
		_emit_bank(bb, poly)
	var mi: MeshInstance3D = _commit(wb, m["water"], "Water")
	if mi:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	var bmi: MeshInstance3D = _commit(bb, m["bank"], "Banks")
	if bmi:
		bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(bmi)


static func _build_roads(root: Node3D, md: MapData, region: String, m: Dictionary, o: Dictionary) -> void:
	var by_class: Dictionary = {}
	var kerbs := Batch.new()
	var paint := Batch.new()
	var marks := Batch.new()
	var overlay := Batch.new()
	var foot := Batch.new()
	var bridge_parts := Batch.new()
	var viaduct := Batch.new()
	viaduct_piers = PackedVector2Array()
	var aprons: Dictionary = {}
	for k: String in WALK_KINDS:
		aprons[k] = Batch.new()
	var lod: int = int(o["lod"])
	_prepare_water_hash(md)
	var pairs: Dictionary = _pair_points(md)
	for r: Dictionary in md.roads(region):
		var pts2: PackedVector2Array = MapData.poly(r.get("points", []))
		if pts2.size() < 2:
			continue
		var width: float = float(r.get("width", 6.0))
		var lanes: int = int(r.get("lanes", 2))
		if lanes <= 0:
			var w: float = footway_width(width)
			var fp: PackedVector3Array = _footway_profile(pts2)
			_emit_ribbon(foot, fp, w, 0.0, 0.0, 1.0, 1.0 / OVERLAY_TILE_M)
			_emit_skirts(foot, fp, w, GROUND_Y - 0.05)
			continue
		var bridge: bool = bool(r.get("bridge", false))
		var deck_h: float = float(r.get("deck_h", BRIDGE_H))
		var pts3: PackedVector3Array = _road_profile(pts2, bridge, ROAD_Y, deck_h)
		var cls: String = str(r.get("class", "residential"))
		cls = str(CLASS_ALIAS.get(cls, cls))
		if not by_class.has(cls):
			by_class[cls] = Batch.new()
		_emit_ribbon(by_class[cls], pts3, width, 0.0, 0.0, 1.0, 1.0 / OVERLAY_TILE_M)
		if lod >= 2:
			continue
		if bridge:
			if r.has("deck_h"):
				_emit_bridge_parts(viaduct, pts3, width, VIADUCT_PIER_EVERY_M, VIADUCT_PARAPET_H, true)
			else:
				_emit_bridge_parts(bridge_parts, pts3, width)
		elif width >= KERB_MIN_ROAD_W:
			var pair_pts: PackedVector2Array = pairs.get(int(r.get("pair", -1)), PackedVector2Array()) if r.has("median") else PackedVector2Array()
			_emit_kerbs(kerbs, pts3, width, paint if (is_vgp_road(r) or pair_pts.size() >= 2) else null, is_vgp_road(r), pair_pts, int(r.get("id", 0)))
			var kind: String = walk_kind(r)
			var sides: Array = [aprons[kind], aprons[kind]]
			if str(r.get("verge", "")) == "shade":
				sides[_east_side_index(pts2)] = aprons["grass"]
			_emit_apron(aprons[kind], pts3, width, float(r.get("walk", APRON_W)), sides, marks, _tactile_mask(r, pts2))
			if str(r.get("name", "")) in RUMBLE_ROADS:
				_emit_rumble_bars(marks, pts3, width, md, str(r["name"]))
		if width >= KERB_MIN_ROAD_W and cls != "service":
			_emit_overlay(overlay, pts3, width, bool(r.get("oneway", false)))
	var colliders: bool = bool(o["colliders"])
	for cls: String in by_class.keys():
		var mi: MeshInstance3D = _commit(by_class[cls], m["asphalt"], "Roads_" + cls)
		if mi == null:
			continue
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		if colliders:
			_add_trimesh_collider(mi)
	var kmi: MeshInstance3D = _commit(kerbs, m["kerb"], "Kerbs")
	if kmi:
		root.add_child(kmi)
		if colliders:
			_add_trimesh_collider(kmi)
	var omi: MeshInstance3D = _commit(overlay, m["overlay"], "RoadLines")
	if omi:
		omi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(omi)
	var pmi: MeshInstance3D = _commit(paint, m["kerb_paint"], "KerbPaint")
	if pmi:
		pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # 10 cm of paint: not worth a shadow draw per cascade
		root.add_child(pmi)
		if colliders:
			_add_trimesh_collider(pmi)
	var mmi: MeshInstance3D = _commit(marks, m["road_marks"], "RoadMarks")
	if mmi:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mmi)
	var amesh := ArrayMesh.new()
	for k: String in WALK_KINDS:
		var ab: Batch = aprons[k]
		if ab.n == 0:
			continue
		ab.st.commit(amesh)
		var si: int = amesh.get_surface_count() - 1
		amesh.surface_set_name(si, k)
		amesh.surface_set_material(si, m[WALK_MATERIAL[k]])
	if amesh.get_surface_count() > 0:
		var ami := MeshInstance3D.new()
		ami.name = "Aprons"
		ami.mesh = amesh
		ami.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(ami)
	var vmi: MeshInstance3D = _commit(viaduct, m["viaduct"], "ViaductParts")
	if vmi:
		root.add_child(vmi)
		if colliders:
			_add_trimesh_collider(vmi)
	var fmi: MeshInstance3D = _commit(foot, m["sidewalk"], "Footways")
	if fmi:
		fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(fmi)
		if colliders:
			_add_trimesh_collider(fmi)
	var bmi: MeshInstance3D = _commit(bridge_parts, m["barrier"], "BridgeParts")
	if bmi:
		root.add_child(bmi)
		if colliders:
			_add_trimesh_collider(bmi)


static func _build_buildings(root: Node3D, md: MapData, region: String, m: Dictionary, o: Dictionary) -> void:
	var holder := Node3D.new()
	holder.name = "Buildings"
	root.add_child(holder)
	var skip: Array = o["skip_building_ids"]
	var lod: int = int(o["lod"])
	var boxes := Batch.new()
	for b: Dictionary in md.buildings(region):
		if is_msft(b):
			continue   # merged per chunk below
		if skip.has(int(b.get("id", 0))):
			continue
		if lod >= 2:
			var outer: PackedVector2Array = _open(MapData.poly(b.get("outer", [])))
			if outer.size() < 3:
				continue
			var height: float = maxf(3.0, float(b.get("height", 7.2)))
			_emit_walls(boxes, outer, 0.0, height, 1.0, 1.0, false)
			_emit_polygon(boxes, outer, height, Vector3.UP, 0.25)
			continue
		build_building(holder, b, o)
	if lod >= 2:
		var mi: MeshInstance3D = _commit(boxes, m["box"], "BuildingBoxes")
		if mi:
			holder.add_child(mi)
			if bool(o["colliders"]):
				_add_trimesh_collider(mi)
	_build_msft_chunks(holder, md, region, m, o)


## Red warning lights on the plant rooms of the region's tall buildings (header, UV2): one MultiMeshInstance3D
## "RoofLights" in group vice_neon (ViceStyle shows it at night only; hidden until then), no shadow, no collider.
static func _build_roof_lights(root: Node3D, pts: Array) -> void:
	if pts.is_empty():
		return
	var box := BoxMesh.new()
	box.size = Vector3.ONE * ROOF_LIGHT_SIZE
	var mat := StandardMaterial3D.new()
	mat.albedo_color = ROOF_LIGHT_COLOR
	mat.emission_enabled = true
	mat.emission = ROOF_LIGHT_COLOR
	mat.emission_energy_multiplier = ROOF_LIGHT_ENERGY
	box.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = box
	mm.instance_count = pts.size()
	for i: int in range(pts.size()):
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, pts[i] as Vector3))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "RoofLights"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visible = false
	mmi.add_to_group(&"vice_neon")
	mmi.set_meta("light_count", pts.size())
	root.add_child(mmi)


static func _build_pois(root: Node3D, md: MapData, region: String, m: Dictionary) -> void:
	var holder := Node3D.new()
	holder.name = "POIs"
	root.add_child(holder)
	var poles := Batch.new()
	var plates := Batch.new()
	# Wave 7 (stream hud): the POI signs are street furniture read from close by. The two "Trường Đại Học FPT Thành phố
	# Hồ Chí Minh" signs stood INSIDE the campus plot, 3.3 m up in the courtyard: with 0.72 m letters and a 40-letter
	# name that was a 16 m banner across every campus view, the largest text on screen, right behind the HUD. A POI inside
	# the campus plot is not built (the campus has its own gate sign), the letters are 0.43 m, a long name wraps at about
	# 5 m, and a sign fades out beyond POI_FAR_M. WorldLabels hides the group in cinematics, missions and under the map.
	var plot: PackedVector2Array = MapData.poly(md.landmark("campus_plot")) if md.landmark("campus_plot") is Array else PackedVector2Array()
	for p: Dictionary in md.pois(region):
		if StreetLayer.owns_poi(p, md):
			continue   # stream street (rs-street): a shop in its scope gets its name on the shop's own board
		var text: String = str(p.get("display", ""))
		if text == "":
			text = str(p.get("name", ""))
		if text == "":
			continue
		var pos := Vector3(float(p.get("x", 0.0)), 0.0, float(p.get("z", 0.0)))
		if plot.size() >= 3 and Geometry2D.is_point_in_polygon(Vector2(pos.x, pos.z), plot):
			continue
		_emit_box(poles, pos + Vector3(0.0, 1.4, 0.0), Vector3(0.08, 2.8, 0.08))
		if str(p.get("kind", "")) == "bus_stop":
			_emit_box(plates, pos + Vector3(0.0, 2.55, 0.0), Vector3(0.7, 0.45, 0.06))
		var l := Label3D.new()
		l.text = text
		l.font_size = 36
		l.pixel_size = POI_PX
		l.outline_size = 8
		l.modulate = Color(0.12, 0.10, 0.22)
		l.outline_modulate = Color(1.0, 1.0, 1.0, 0.9)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.width = POI_WRAP_PX
		l.position = pos + Vector3(0.0, 3.3, 0.0)
		l.visibility_range_end = POI_FAR_M
		l.visibility_range_end_margin = LABEL_FADE_M
		l.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		as_world_label(l)
		holder.add_child(l)
	var pmi: MeshInstance3D = _commit(poles, m["pole"], "POISigns")
	if pmi:
		holder.add_child(pmi)
	var bmi: MeshInstance3D = _commit(plates, m["sign_blue"], "POIPlates")
	if bmi:
		holder.add_child(bmi)


# ===========================================================================
# MICROSOFT FOOTPRINTS (clipped, merged per MSFT_CHUNK_M cell; header "MICROSOFT FOOTPRINTS")
# ===========================================================================

## True for a Microsoft Global ML Building Footprints entry ("source": "msft" from tools/osm_to_mapdata.py).
## Buildings without a source tag (older data) count as OSM.
static func is_msft(b: Dictionary) -> bool:
	return str(b.get("source", "osm")) == "msft"


## The region's Microsoft buildings (minus `skip` ids) with their final footprints, in data order:
## [[building Dictionary, pieces], ...], pieces = Array of open PackedVector2Array rings clipped MSFT_ROAD_CLEAR m off
## every carriageway ribbon (+ kerb), MSFT_FOOTWAY_CLEAR m off every drawn footway ribbon, out of every OSM building,
## every water body and the msft pieces placed before it, then opened (_open_piece: fins and necks narrower than
## 2 * MSFT_OPEN_R removed); slivers (< MSFT_MIN_PIECE_M2 or thinner than MSFT_MIN_WIDTH_M) are dropped, so pieces
## can be empty.
static func msft_footprints(md: MapData, region: String, skip: Array = []) -> Array:
	_prepare_road_index(md)
	_prepare_osm_index(md)
	var water: Array = _water_polygons(md)
	var water_boxes: Array = []
	for w: PackedVector2Array in water:
		water_boxes.append(_bbox(w))
	var placed: Array = []           # accepted msft pieces
	var placed_boxes: Array = []
	var placed_hash: Dictionary = {}  # Vector2i cell -> Array[int] into placed
	var out: Array = []
	for b: Dictionary in md.buildings(region):
		if not is_msft(b) or skip.has(int(b.get("id", 0))):
			continue
		var outer: PackedVector2Array = _open(MapData.poly(b.get("outer", [])))
		if outer.size() < 3:
			out.append([b, []])
			continue
		var bb: Rect2 = _bbox(outer)
		var cells: Array = _cells_of_box(bb, 0.0)
		var cutters: Array = _road_cutters(bb)
		cutters.append_array(_footway_cutters(bb))
		var seen: Dictionary = {}
		for cell: Vector2i in cells:
			for oi: int in _osm_hash.get(cell, []):
				if not seen.has(oi) and (_osm_boxes[oi] as Rect2).intersects(bb):
					seen[oi] = true
					cutters.append(_osm_polys[oi])
		for wi: int in range(water.size()):
			if (water_boxes[wi] as Rect2).intersects(bb):
				cutters.append(water[wi])
		seen = {}
		for cell: Vector2i in cells:
			for pi: int in placed_hash.get(cell, []):
				if not seen.has(pi) and (placed_boxes[pi] as Rect2).intersects(bb):
					seen[pi] = true
					cutters.append(placed[pi])
		var pieces: Array = [outer] if cutters.is_empty() else _subtract([outer], cutters)
		var keep: Array = []
		for p: PackedVector2Array in pieces:
			var q: PackedVector2Array = _open(p)
			if q.size() < 3 or _abs_area(q) < MSFT_MIN_PIECE_M2:
				continue
			for part: PackedVector2Array in _open_piece(q):
				var area: float = _abs_area(part)
				if area < MSFT_MIN_PIECE_M2 or 2.0 * area / maxf(_perimeter(part), 0.001) < MSFT_MIN_WIDTH_M:
					continue
				keep.append(part)
				var qb: Rect2 = _bbox(part)
				var qi: int = placed.size()
				placed.append(part)
				placed_boxes.append(qb)
				for cell: Vector2i in _cells_of_box(qb, 0.0):
					if not placed_hash.has(cell):
						placed_hash[cell] = []
					(placed_hash[cell] as Array).append(qi)
		out.append([b, keep])
	return out


## Morphological opening of one clipped footprint piece: erode by MSFT_OPEN_R, dilate every surviving core back by
## MSFT_OPEN_R (mitre joins, so right-angled corners come back exactly) and clip the result to the piece, which drops
## every part, fin or neck narrower than 2 * MSFT_OPEN_R. Parts grown from different cores never overlap. A piece the
## opening leaves as it was (one part, area within 0.05 m2) is returned unchanged, vertex for vertex.
static func _open_piece(q: PackedVector2Array) -> Array:
	var cores: Array = Geometry2D.offset_polygon(q, -MSFT_OPEN_R, Geometry2D.JOIN_MITER)
	var out: Array = []
	for core: PackedVector2Array in cores:
		if core.size() < 3 or _is_hole_of_any(core, cores):
			continue
		var grown: Array = Geometry2D.offset_polygon(core, MSFT_OPEN_R, Geometry2D.JOIN_MITER)
		for g: PackedVector2Array in grown:
			if g.size() < 3 or _is_hole_of_any(g, grown):
				continue
			var parts: Array = Geometry2D.intersect_polygons(g, q)
			for part: PackedVector2Array in parts:
				if part.size() < 3 or _is_hole_of_any(part, parts):
					continue
				for r: PackedVector2Array in _subtract([part], out):
					var c: PackedVector2Array = _clean_ring(_open(r), 0.01)
					if c.size() >= 3:
						out.append(c)
	if out.size() == 1 and absf(_abs_area(out[0]) - _abs_area(q)) < 0.05:
		return [q]
	return out


## Drops near-duplicate and collinear vertices (closer than `tol` to the segment joining their neighbours).
static func _clean_ring(ring: PackedVector2Array, tol: float) -> PackedVector2Array:
	var pts: PackedVector2Array = ring.duplicate()
	var i: int = 0
	var guard: int = pts.size() * 4 + 4
	while pts.size() > 3 and i < pts.size() and guard > 0:
		guard -= 1
		var n: int = pts.size()
		if _dist_point_segment(pts[i], pts[(i - 1 + n) % n], pts[(i + 1) % n]) < tol:
			pts.remove_at(i)
			i = maxi(0, i - 1)
		else:
			i += 1
	return pts


## Drawn width of a footway / steps / path ribbon (lanes == 0) for its data width.
static func footway_width(width: float) -> float:
	return clampf(width, FOOTWAY_MIN_W, FOOTWAY_MAX_W)


## Rectangles of the footway / steps / path segments (lanes == 0) near `bb`, MSFT_FOOTWAY_CLEAR m wider than the drawn
## ribbon (footway_width) on both sides, extended past interior vertices up to the mitre point of that widened ribbon
## (so consecutive rectangles close the outer wedge of every bend) and MSFT_FOOTWAY_CLEAR m past the ends of a way.
static func _footway_cutters(bb: Rect2) -> Array:
	var out: Array = []
	if _foot_hash.is_empty():
		return out
	var seen: Dictionary = {}
	var c: Vector2 = bb.get_center()
	var rad: float = bb.size.length() * 0.5
	var reach: float = (_max_foot_w * 0.5 + MSFT_FOOTWAY_CLEAR) * 3.0
	for cell: Vector2i in _cells_of_box(bb, reach):
		if not _foot_hash.has(cell):
			continue
		for sv: Vector2i in _foot_hash[cell]:
			if seen.has(sv):
				continue
			seen[sv] = true
			var fw: Array = _footways[sv.x]
			var pts: PackedVector2Array = fw[0]
			var half: float = float(fw[1]) * 0.5 + MSFT_FOOTWAY_CLEAR
			var a: Vector2 = pts[sv.y]
			var e: Vector2 = pts[sv.y + 1]
			if _dist_point_segment(c, a, e) > half * 3.0 + rad:
				continue
			var d: Vector2 = e - a
			var len: float = d.length()
			if len < 0.01:
				continue
			d /= len
			var n := Vector2(-d.y, d.x) * half
			var ext0: float = MSFT_FOOTWAY_CLEAR if sv.y == 0 else half * _mitre_tan(pts[sv.y - 1], a, e) + 0.05
			var ext1: float = MSFT_FOOTWAY_CLEAR if sv.y == pts.size() - 2 else half * _mitre_tan(a, e, pts[sv.y + 2]) + 0.05
			var a2: Vector2 = a - d * ext0
			var e2: Vector2 = e + d * ext1
			out.append(PackedVector2Array([a2 + n, e2 + n, e2 - n, a2 - n]))
	return out


## tan(turn angle / 2) at vertex b of the polyline a -> b -> c: how far past b the outer edge of a ribbon of half
## width 1 runs to its mitre point. Clamped to 2 (the drawn mitre is clamped at 2x the half width, _mitre_offsets).
static func _mitre_tan(a: Vector2, b: Vector2, c: Vector2) -> float:
	var d0: Vector2 = (b - a).normalized()
	var d1: Vector2 = (c - b).normalized()
	var dot: float = d0.dot(d1)
	if dot <= -0.6:
		return 2.0
	return minf(2.0, absf(d0.cross(d1)) / (1.0 + dot))


## One merged MeshInstance3D per MSFT_CHUNK_M cell of the building centroids (name MSChunk_<gx>_<gz>, meta source,
## building_ids, tank_count), visibility range by lod, one StaticBody3D "Col" of lean per-piece shapes when
## opts.colliders (_piece_shape). Ids whose footprint was clipped away entirely are listed in the holder's meta
## "msft_dropped_ids".
static func _build_msft_chunks(holder: Node3D, md: MapData, region: String, m: Dictionary, o: Dictionary) -> void:
	var lod: int = int(o["lod"])
	var cells: Dictionary = {}
	var order: Array = []
	var dropped: Array = []
	for e: Array in msft_footprints(md, region, o["skip_building_ids"]):
		var b: Dictionary = e[0]
		if (e[1] as Array).is_empty():
			dropped.append(int(b.get("id", 0)))
			continue
		var key: Vector2i = msft_chunk_key(b)
		if not cells.has(key):
			cells[key] = []
			order.append(key)
		(cells[key] as Array).append(e)
	holder.set_meta("msft_dropped_ids", dropped)
	for key: Vector2i in order:
		var mi: MeshInstance3D = _build_msft_chunk(cells[key], lod, m, bool(o["colliders"]))
		if mi == null:
			continue
		mi.name = "MSChunk_%d_%d" % [key.x, key.y]
		mi.visibility_range_end = MSFT_VIS_END_LOD0 if lod == 0 else MSFT_VIS_END_FAR
		mi.visibility_range_end_margin = MSFT_VIS_MARGIN
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		holder.add_child(mi)


## Grid cell (MSFT_CHUNK_M) of a building's centroid (vertex average of the data outer ring).
static func msft_chunk_key(b: Dictionary) -> Vector2i:
	var c: Vector2 = _centroid(_open(MapData.poly(b.get("outer", []))))
	return Vector2i(floori(c.x / MSFT_CHUNK_M), floori(c.y / MSFT_CHUNK_M))


## Merged mesh of one chunk: _emit_building() per piece into per-material batches (walls per style, roof, parapet,
## tank), or plain boxes for lod >= 2 (like the OSM BuildingBoxes). With `colliders` a StaticBody3D "Col" child holds
## one lean shape per piece up to its roof (box top for lod >= 2), see _piece_shape(). Null when nothing was emitted.
static func _build_msft_chunk(entries: Array, lod: int, m: Dictionary, colliders: bool = false) -> MeshInstance3D:
	var ids: Array = []
	var walls: Dictionary = {}
	var styles: Array = []
	var roof := Batch.new()
	var parapet := Batch.new()
	var tank := Batch.new()
	var boxes := Batch.new()
	var tanks: int = 0
	var shapes: Array = []
	for e: Array in entries:
		var b: Dictionary = e[0]
		var pieces: Array = e[1]
		var id: int = int(b.get("id", 0))
		ids.append(id)
		var style: String = str(b.get("style", "shophouse"))
		var levels: int = _building_levels(b)
		var height: float = _building_height(b)
		if colliders:
			for p: PackedVector2Array in pieces:
				var sh: Shape3D = _piece_shape(p, maxf(3.0, height) if lod >= 2 else height)
				if sh != null:
					shapes.append(sh)
		if lod >= 2:
			var hb: float = maxf(3.0, height)
			for p: PackedVector2Array in pieces:
				_emit_walls(boxes, p, 0.0, hb, 1.0, 1.0, false)
				_emit_polygon(boxes, p, hb, Vector3.UP, 0.25)
			continue
		if not walls.has(style):
			walls[style] = Batch.new()
			(walls[style] as Batch).uv2_on = style in WINDOW_GRID_STYLES
			styles.append(style)
		(walls[style] as Batch).uv2_base = _window_grid_base(id)
		_shop_batch(walls[style], style, id)
		var u0: float = _msft_bay(id, style)
		var biggest: PackedVector2Array = pieces[0]
		for p: PackedVector2Array in pieces:
			_emit_building(walls[style], roof, parapet, p, [], style, levels, height, u0)
			if _abs_area(p) > _abs_area(biggest):
				biggest = p
		if _hash01(id, 1) < MSFT_TANK_SHARE and _emit_roof_tank(tank, biggest, height):
			tanks += 1
	var mesh := ArrayMesh.new()
	if lod >= 2:
		if boxes.n == 0:
			return null
		boxes.st.commit(mesh)
		mesh.surface_set_name(0, "boxes")
		mesh.surface_set_material(0, m["box"])
	else:
		for style: String in styles:
			var wb: Batch = walls[style]
			if wb.n == 0:
				continue
			if style in NORMAL_MAPPED_STYLES:
				wb.st.generate_tangents()
			wb.st.commit(mesh)
			mesh.surface_set_name(mesh.get_surface_count() - 1, "walls_" + style)
			mesh.surface_set_material(mesh.get_surface_count() - 1, _mat_for_style(style))
		for pair: Array in [[roof, "roof"], [parapet, "parapet"], [tank, "tank"]]:
			var bt: Batch = pair[0]
			if bt.n == 0:
				continue
			bt.st.commit(mesh)
			mesh.surface_set_name(mesh.get_surface_count() - 1, String(pair[1]))
			mesh.surface_set_material(mesh.get_surface_count() - 1, m[String(pair[1])])
	if mesh.get_surface_count() == 0:
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.set_meta("source", "msft")
	mi.set_meta("building_ids", ids)
	mi.set_meta("tank_count", tanks)
	if not shapes.is_empty():
		var sb := StaticBody3D.new()
		sb.name = "Col"
		for sh: Shape3D in shapes:
			var cs := CollisionShape3D.new()
			cs.shape = sh
			sb.add_child(cs)
		mi.add_child(sb)
	return mi


## Lean collider of one footprint piece extruded from the ground to `top` (its roof; no parapet, no tank): a
## ConvexPolygonShape3D prism of the hull when the piece is convex (hull area within MSFT_CONVEX_TOL_M2 of the piece),
## otherwise a ConcavePolygonShape3D of its walls and flat roof only, wound like the render mesh (front faces out / up).
static func _piece_shape(piece: PackedVector2Array, top: float) -> Shape3D:
	var ring: PackedVector2Array = _open(piece)
	if ring.size() < 3:
		return null
	var hull: PackedVector2Array = _open(Geometry2D.convex_hull(ring))
	if hull.size() >= 3 and _abs_area(hull) - _abs_area(ring) <= MSFT_CONVEX_TOL_M2:
		var pts := PackedVector3Array()
		for v: Vector2 in hull:
			pts.append(Vector3(v.x, 0.0, v.y))
			pts.append(Vector3(v.x, top, v.y))
		var convex := ConvexPolygonShape3D.new()
		convex.points = pts
		return convex
	var faces := PackedVector3Array()
	var sgn: float = 1.0 if _signed_area(ring) > 0.0 else -1.0
	var n: int = ring.size()
	for i: int in range(n):
		var a: Vector2 = ring[i]
		var c: Vector2 = ring[(i + 1) % n]
		var d: Vector2 = c - a
		var len: float = d.length()
		if len < 0.01:
			continue
		var outward: Vector2 = Vector2(d.y, -d.x) / len * sgn   # -left * sgn, as in _emit_walls()
		var want := Vector3(outward.x, 0.0, outward.y)
		_face(faces, Vector3(a.x, 0.0, a.y), Vector3(c.x, 0.0, c.y), Vector3(c.x, top, c.y), want)
		_face(faces, Vector3(a.x, 0.0, a.y), Vector3(c.x, top, c.y), Vector3(a.x, top, a.y), want)
	var idx: PackedInt32Array = _triangulate(ring)
	for k: int in range(0, idx.size(), 3):
		var p0: Vector2 = ring[idx[k]]
		var p1: Vector2 = ring[idx[k + 1]]
		var p2: Vector2 = ring[idx[k + 2]]
		_face(faces, Vector3(p0.x, top, p0.y), Vector3(p1.x, top, p1.y), Vector3(p2.x, top, p2.y), Vector3.UP)
	var concave := ConcavePolygonShape3D.new()
	concave.set_faces(faces)
	return concave


## Appends one collision triangle whose front side faces `want` (clockwise seen from the front, like _tri()).
static func _face(faces: PackedVector3Array, p0: Vector3, p1: Vector3, p2: Vector3, want: Vector3) -> void:
	var nrm: Vector3 = (p1 - p0).cross(p2 - p0)
	if nrm.length_squared() < 1e-10:
		return
	faces.append(p0)
	if nrm.dot(want) > 0.0:
		faces.append(p2)
		faces.append(p1)
	else:
		faces.append(p1)
		faces.append(p2)


## Shophouse facades start on a per-id whole bay of the 12 m tile (3 houses of 4 m in 3 colours); other styles 0.
static func _msft_bay(id: int, style: String) -> float:
	if style != "shophouse":
		return 0.0
	var bays: int = int(round(float(TILE_W["shophouse"]) / SHOPHOUSE_BAY_M))
	return float(int(_hash01(id, 2) * float(bays))) / float(bays)


## Shophouse walls batch of building `id`: its id for the front cells and its tint as the vertex colour.
static func _shop_batch(b: Batch, style: String, id: int) -> void:
	if style != "shophouse":
		return
	b.bid = id
	b.col_on = true
	b.col = SHOP_TINTS[int(_hash01(id, 5) * float(SHOP_TINTS.size())) % SHOP_TINTS.size()]


## Whole-tile offset of a building into the window grid (header, UV2): a different scatter of lit rooms per building.
static func _window_grid_base(id: int) -> Vector2:
	return Vector2(floorf(_hash01(id, 7) * float(WINDOW_GRID)), floorf(_hash01(id, 8) * float(WINDOW_GRID)))


## Deterministic 0..1 per (id, salt): two xorshift-multiply rounds on 32 bits (no int64 overflow).
static func _hash01(id: int, salt: int) -> float:
	var x: int = (id ^ (salt * 0x9E3779B1)) & 0xFFFFFFFF
	x = (((x >> 16) ^ x) * 0x45D9F3B) & 0xFFFFFFFF
	x = (((x >> 16) ^ x) * 0x45D9F3B) & 0xFFFFFFFF
	x = (x >> 16) ^ x
	return float(x % 10000) / 10000.0


## Rectangles of the carriageway segments near `bb`, each MSFT_ROAD_CLEAR m (+ KERB_W where kerbs are drawn) wider
## than the ribbon half width on both sides, extended by that half width past interior vertices (covers the mitred
## joints) and 0.3 m past the ends of a way (dead ends do not cut into the house in front of them).
static func _road_cutters(bb: Rect2) -> Array:
	var out: Array = []
	var seen: Dictionary = {}
	var c: Vector2 = bb.get_center()
	var rad: float = bb.size.length() * 0.5
	for cell: Vector2i in _cells_of_box(bb, _max_road_w * 0.5 + KERB_W + MSFT_ROAD_CLEAR):
		if not _seg_hash.has(cell):
			continue
		for sv: Vector2i in _seg_hash[cell]:
			if seen.has(sv):
				continue
			seen[sv] = true
			var cw: Array = _carriageways[sv.x]
			var pts: PackedVector2Array = cw[0]
			var w: float = cw[1]
			var half: float = w * 0.5 + MSFT_ROAD_CLEAR + (KERB_W if w >= KERB_MIN_ROAD_W else 0.0)
			var a: Vector2 = pts[sv.y]
			var e: Vector2 = pts[sv.y + 1]
			if _dist_point_segment(c, a, e) > half + rad:
				continue
			var d: Vector2 = e - a
			var len: float = d.length()
			if len < 0.01:
				continue
			d /= len
			var n := Vector2(-d.y, d.x) * half
			var a2: Vector2 = a - d * (half if sv.y > 0 else 0.3)
			var e2: Vector2 = e + d * (half if sv.y < pts.size() - 2 else 0.3)
			out.append(PackedVector2Array([a2 + n, e2 + n, e2 - n, a2 - n]))
	return out


## Spatial hash of every OSM building outer ring (all regions; cached per MapData) for msft_footprints().
static func _prepare_osm_index(md: MapData) -> void:
	if _osm_md == md:
		return
	_osm_md = md
	_osm_polys = []
	_osm_boxes = []
	_osm_hash = {}
	for b: Dictionary in md.buildings():
		if is_msft(b):
			continue
		var p: PackedVector2Array = _open(MapData.poly(b.get("outer", [])))
		if p.size() < 3:
			continue
		var bb: Rect2 = _bbox(p)
		var i: int = _osm_polys.size()
		_osm_polys.append(p)
		_osm_boxes.append(bb)
		for cell: Vector2i in _cells_of_box(bb, 0.0):
			if not _osm_hash.has(cell):
				_osm_hash[cell] = []
			(_osm_hash[cell] as Array).append(i)


## Stainless-steel rooftop water tank (bồn nước inox, the classic Vietnamese tube-house roof): a horizontal cylinder
## TANK_R x TANK_L lying on two saddle legs, centred on the roof piece with its axis along the longest edge, at least
## TANK_CLEAR inside the roof outline (clear of the parapet). Returns false when it does not fit. At most
## TANK_MAX_TRIS triangles (it sits on ~40 % of ~2.5k roofs): a TANK_SEGMENTS-sided open drum with smooth normals and a
## flat bottom facet, two flat 8-gon end caps and two thin saddle-plate legs across the axis. The tank material is
## double-sided, so each thin leg box is one quad (its mid-plane, seen from both ends) and the drum's bottom facet
## (between the legs, facing the roof, about 0.33 m above it) is left out: from street level the roof edge hides it and
## from other angles the double-sided inside of the drum stands in for it. Visual only: never part of a collider.
static func _emit_roof_tank(b: Batch, piece: PackedVector2Array, roof_y: float) -> bool:
	var ring: PackedVector2Array = _open(piece)
	if ring.size() < 3:
		return false
	var c: Vector2 = _area_centroid(ring)
	var ax := Vector2.RIGHT
	var best: float = 0.0
	for i: int in range(ring.size()):
		var d: Vector2 = ring[(i + 1) % ring.size()] - ring[i]
		if d.length() > best:
			best = d.length()
			ax = d / best
	var side := Vector2(-ax.y, ax.x)
	var hx: float = TANK_L * 0.5 + TANK_CLEAR
	var hz: float = TANK_R + TANK_CLEAR
	for k: Vector2 in [ax * hx + side * hz, ax * hx - side * hz, -ax * hx + side * hz, -ax * hx - side * hz, Vector2.ZERO]:
		if not Geometry2D.is_point_in_polygon(c + k, ring):
			return false
	var a3 := Vector3(ax.x, 0.0, ax.y)
	var s3 := Vector3(side.x, 0.0, side.y)
	var centre := Vector3(c.x, roof_y + TANK_LEG_H + TANK_R, c.y)
	var e0: Vector3 = centre - a3 * (TANK_L * 0.5)
	var e1: Vector3 = centre + a3 * (TANK_L * 0.5)
	# rim directions at angles (k + 0.5) / TANK_SEGMENTS of a turn in the (side, up) plane: facet k joins rim k and
	# k + 1, and the facet centred on -90 degrees is the flat bottom one
	var rim: Array = []
	for k: int in range(TANK_SEGMENTS):
		var t: float = TAU * (float(k) + 0.5) / float(TANK_SEGMENTS)
		rim.append(s3 * cos(t) + Vector3.UP * sin(t))
	var bottom: int = int(round(0.75 * float(TANK_SEGMENTS) - 1.0)) % TANK_SEGMENTS
	for k: int in range(TANK_SEGMENTS):
		if k == bottom:
			continue
		var n0: Vector3 = rim[k]
		var n1: Vector3 = rim[(k + 1) % TANK_SEGMENTS]
		var p00: Vector3 = e0 + n0 * TANK_R
		var p01: Vector3 = e1 + n0 * TANK_R
		var p10: Vector3 = e0 + n1 * TANK_R
		var p11: Vector3 = e1 + n1 * TANK_R
		_tri_smooth(b, p00, p01, p11, n0, n0, n1, n0 + n1)
		_tri_smooth(b, p00, p11, p10, n0, n1, n1, n0 + n1)
	# flat end caps: one TANK_SEGMENTS-gon each, fanned from rim 0
	for cap: Array in [[e0, -a3], [e1, a3]]:
		var ec: Vector3 = cap[0]
		var want: Vector3 = cap[1]
		var r0: Vector3 = ec + (rim[0] as Vector3) * TANK_R
		for k: int in range(1, TANK_SEGMENTS - 1):
			_tri(b, r0, ec + (rim[k] as Vector3) * TANK_R, ec + (rim[k + 1] as Vector3) * TANK_R, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, want)
	# saddle legs: thin plates across the axis, their tops hidden inside the drum (half width inside the 8-gon there)
	var leg_h: float = TANK_LEG_H + TANK_R * 0.35
	var hw: Vector3 = s3 * (TANK_R * 0.62)
	for f: float in [-1.0, 1.0]:
		var base: Vector3 = Vector3(c.x, roof_y, c.y) + a3 * (TANK_L * 0.3 * f)
		var up := Vector3(0.0, leg_h, 0.0)
		_quad(b, base - hw, base + hw, base + hw + up, base - hw + up, Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), a3 * f)
	return true


# ===========================================================================
# TREES (baked FPTUCampusBuilder trees in MultiMeshes)
# ===========================================================================

static func _ensure_tree_meshes() -> void:
	if not _tree_meshes.is_empty():
		return
	var cm: Dictionary = FPTUCampusBuilder.make_materials()
	var tmp := Node3D.new()
	var protos: Array = []
	# royal palms (build_royal_palm) read as antennas at map distances, so parks only get the round canopies
	for v: Array in [[0.9, 11], [1.05, 23], [1.2, 37]]:
		protos.append(FPTUCampusBuilder.build_tropical_tree(tmp, Vector3.ZERO, cm, float(v[0]), int(v[1])))
	for t: Node3D in protos:
		_tree_meshes.append(_bake_node(t))
	tmp.free()


## Merges every MeshInstance3D under `node` (in the parent's frame) into one ArrayMesh, one surface per material,
## with the primitive meshes simplified first (trees are instanced hundreds of times).
static func _bake_node(node: Node3D) -> ArrayMesh:
	var by_mat: Dictionary = {}
	var order: Array = []
	var stack: Array = [[node, node.transform]]
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		var n: Node = item[0]
		var xf: Transform3D = item[1]
		for c: Node in n.get_children():
			if c is MeshInstance3D:
				var mi: MeshInstance3D = c
				var cxf: Transform3D = xf * mi.transform
				if mi.mesh is SphereMesh:
					(mi.mesh as SphereMesh).radial_segments = 10
					(mi.mesh as SphereMesh).rings = 5
				elif mi.mesh is CylinderMesh:
					(mi.mesh as CylinderMesh).radial_segments = 10
					(mi.mesh as CylinderMesh).rings = 1
				for si: int in range(mi.mesh.get_surface_count()):
					var mat: Material = mi.material_override if mi.material_override else mi.mesh.surface_get_material(si)
					if not by_mat.has(mat):
						var st := SurfaceTool.new()
						st.begin(Mesh.PRIMITIVE_TRIANGLES)
						by_mat[mat] = st
						order.append(mat)
					(by_mat[mat] as SurfaceTool).append_from(mi.mesh, si, cxf)
				stack.append([mi, cxf])
			elif c is Node3D:
				stack.append([c, xf * (c as Node3D).transform])
	var out := ArrayMesh.new()
	for mat: Material in order:
		var st: SurfaceTool = by_mat[mat]
		st.commit(out)
		out.surface_set_material(out.get_surface_count() - 1, mat)
	return out


static func _build_trees(root: Node3D, pts: PackedVector2Array, o: Dictionary) -> void:
	if pts.is_empty():
		return
	_ensure_tree_meshes()
	var holder := Node3D.new()
	holder.name = "Trees"
	root.add_child(holder)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var groups: Array = []
	for _vi: int in range(_tree_meshes.size()):
		groups.append([])
	for p: Vector2 in pts:
		var vi: int = rng.randi_range(0, _tree_meshes.size() - 1)
		var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * rng.randf_range(0.85, 1.2))
		(groups[vi] as Array).append(Transform3D(basis, Vector3(p.x, 0.0, p.y)))
	for vi: int in range(groups.size()):
		var g: Array = groups[vi]
		if g.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _tree_meshes[vi]
		mm.instance_count = g.size()
		for i: int in range(g.size()):
			mm.set_instance_transform(i, g[i])
		mm.set_meta("cine_xforms", g)   # FreeRoam's cinematic clutter check (headless RenderingServer returns none)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.name = "Trees_%d" % vi
		holder.add_child(mmi)
	if bool(o["colliders"]):
		var sb := StaticBody3D.new()
		sb.name = "TreeColliders"
		var shape := CylinderShape3D.new()
		shape.radius = 0.35
		shape.height = 6.0
		for p: Vector2 in pts:
			var cs := CollisionShape3D.new()
			cs.shape = shape
			cs.position = Vector3(p.x, 3.0, p.y)
			sb.add_child(cs)
		holder.add_child(sb)


## Rejection sampling of `count` tree positions inside `poly` (and inside one of `pieces`, i.e. not on water),
## at least 2.5 m away from any carriageway. Deterministic per area id.
static func _sample_tree_points(poly: PackedVector2Array, pieces: Array, count: float, seed_val: int, out: PackedVector2Array) -> void:
	var n: int = int(floor(count))
	if n <= 0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var bb: Rect2 = _bbox(poly)
	var tries: int = n * 12
	var placed: int = 0
	while tries > 0 and placed < n:
		tries -= 1
		var p := Vector2(rng.randf_range(bb.position.x, bb.end.x), rng.randf_range(bb.position.y, bb.end.y))
		if not Geometry2D.is_point_in_polygon(p, poly):
			continue
		var in_piece: bool = pieces.is_empty()
		for piece: PackedVector2Array in pieces:
			if Geometry2D.is_point_in_polygon(p, piece):
				in_piece = true
				break
		if not in_piece:
			continue
		if _near_carriageway(p, 2.5):
			continue
		out.append(p)
		placed += 1


## True when a baked cinematic stage point lies within PARK_CINE_KEEP_M of the polygon's bounding box.
static func _near_cine_stage(poly: PackedVector2Array, cine_pts: PackedVector2Array) -> bool:
	var bb: Rect2 = _bbox(poly).grow(PARK_CINE_KEEP_M)
	for c: Vector2 in cine_pts:
		if bb.has_point(c):
			return true
	return false


## Clumped tree positions for a big park (header "GROUND"): exactly as many as _sample_tree_points would place (so the
## region's tree list keeps its length and order elsewhere), in clumps of about ten around rejection-sampled centres,
## by the same rules (inside the park, not on water, 2.5 m off any carriageway); the uniform points fill up when the
## clumps cannot place them all.
static func _sample_tree_clumps(poly: PackedVector2Array, pieces: Array, count: float, seed_val: int, out: PackedVector2Array) -> void:
	var uniform := PackedVector2Array()
	_sample_tree_points(poly, pieces, count, seed_val, uniform)
	var n: int = uniform.size()
	if n == 0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val * 7 + 3
	var bb: Rect2 = _bbox(poly)
	var centres: int = maxi(2, roundi(float(n) / 10.0))
	var sigma: float = 6.0
	var got := PackedVector2Array()
	var tries: int = n * 20
	var centre := Vector2.ZERO
	var left_in_clump: int = 0
	while got.size() < n and tries > 0:
		tries -= 1
		if left_in_clump <= 0:
			centre = Vector2(rng.randf_range(bb.position.x, bb.end.x), rng.randf_range(bb.position.y, bb.end.y))
			if not _tree_spot_ok(centre, poly, pieces):
				continue
			left_in_clump = int(ceil(float(n) / float(centres)))
		var p: Vector2 = centre + Vector2(rng.randfn(0.0, sigma), rng.randfn(0.0, sigma))
		if not _tree_spot_ok(p, poly, pieces):
			continue
		got.append(p)
		left_in_clump -= 1
	for i: int in range(got.size(), n):
		got.append(uniform[i])
	out.append_array(got)


static func _tree_spot_ok(p: Vector2, poly: PackedVector2Array, pieces: Array) -> bool:
	if not Geometry2D.is_point_in_polygon(p, poly):
		return false
	var in_piece: bool = pieces.is_empty()
	for piece: PackedVector2Array in pieces:
		if Geometry2D.is_point_in_polygon(p, piece):
			in_piece = true
			break
	return in_piece and not _near_carriageway(p, 2.5)


# ===========================================================================
# PALMS (header "PALMS")
# ===========================================================================

static func _build_palms(root: Node3D, md: MapData, region: String, o: Dictionary) -> void:
	var pts: PackedVector3Array = palm_points(md, region, o)
	if pts.is_empty():
		return
	_palm_field(root, pts, bool(o["palm_colliders"]))


## The seed of one palm's shape (height, yaw, lean, crown turn): a hash of its own base rounded to 1 cm (header "PALMS",
## locality), so no palm's look depends on how many palms came before it.
static func palm_seed(p: Vector3) -> int:
	var xi: int = roundi(p.x * 100.0)
	var zi: int = roundi(p.z * 100.0)
	return absi((xi * 73856093) ^ (zi * 19349663) ^ 0x5bd1e995) % 2147483647


## The transforms of one palm (PropBuilder.palm_field_xforms of that palm alone, seeded by palm_seed):
## {"trunk": Transform3D, "crown": Transform3D, "height": float}.
static func palm_xform(p: Vector3) -> Dictionary:
	var x: Dictionary = PropBuilder.palm_field_xforms(PackedVector3Array([p]), {"seed": palm_seed(p)})
	return {"trunk": (x["trunk"] as Array)[0], "crown": (x["crown"] as Array)[0], "height": (x["heights"] as PackedFloat32Array)[0]}


## PropBuilder.build_palm_field's node layout (PalmField: Trunks + Crowns, optional PalmColliders, the same metas and
## cine_xforms), with every palm shaped by its own palm_xform() instead of one sequence over the field.
static func _palm_field(parent: Node3D, points: PackedVector3Array, colliders: bool) -> Node3D:
	var pm: Dictionary = PropBuilder.palm_meshes()
	var n: int = points.size()
	var trunks: Array = []
	var crowns: Array = []
	var heights := PackedFloat32Array()
	for p: Vector3 in points:
		var x: Dictionary = palm_xform(p)
		trunks.append(x["trunk"])
		crowns.append(x["crown"])
		heights.append(float(x["height"]))
	var field := Node3D.new()
	field.name = "PalmField"
	var body: StaticBody3D = null
	if colliders:
		body = StaticBody3D.new()
		body.name = "PalmColliders"
		for i: int in range(n):
			var shape := CylinderShape3D.new()
			shape.radius = PropBuilder.PALM_COLLIDER_R
			shape.height = heights[i]
			var cs := CollisionShape3D.new()
			cs.shape = shape
			cs.position = points[i] + Vector3(0.0, heights[i] * 0.5, 0.0)
			body.add_child(cs)
	for pair: Array in [["Trunks", pm["trunk"], trunks], ["Crowns", pm["crown"], crowns]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = pair[1]
		mm.instance_count = n
		var xfs: Array = pair[2]
		for i: int in range(n):
			mm.set_instance_transform(i, xfs[i])
		mm.set_meta("cine_xforms", xfs.duplicate())   # FreeRoam's cinematic clutter check (headless too)
		var mmi := MultiMeshInstance3D.new()
		mmi.name = pair[0]
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		field.add_child(mmi)
	if body:
		field.add_child(body)
	field.set_meta("palm_count", n)
	field.set_meta("palm_points", points)
	field.set_meta("palm_heights", heights)
	parent.add_child(field)
	return field


## Palm bases (y = 0) of a region by the rules of the header "PALMS"; opts as build_region (palm_spacing, palm_keepout).
static func palm_points(md: MapData, region: String, opts: Dictionary = {}) -> PackedVector3Array:
	var o: Dictionary = _defaults(opts)
	_prepare_road_index(md)
	_prepare_palm_index(md)
	var ctx: Dictionary = _palm_context(md, region, o)
	var spacing: float = maxf(4.0, float(o["palm_spacing"]))
	var pts: PackedVector3Array = _palm_candidates(md, region, spacing, ctx)
	var rounds: int = 0
	while pts.size() > MAX_PALMS_PER_REGION and rounds < 4:
		spacing *= float(pts.size()) / float(MAX_PALMS_PER_REGION) * 1.02
		pts = _palm_candidates(md, region, spacing, ctx)
		rounds += 1
	if pts.size() > MAX_PALMS_PER_REGION:
		pts.resize(MAX_PALMS_PER_REGION)
	return pts


## Keep-out discs ([Vector2, radius]), no-go polygons ([poly, Rect2]: campus plot, BE6 plaza ring) and the region ground.
static func _palm_context(md: MapData, region: String, o: Dictionary) -> Dictionary:
	var keep: Array = []
	var sp_v: Variant = md.landmark("spawn")
	if sp_v is Dictionary:
		var sp: Transform3D = md.spawn_transform()
		keep.append([Vector2(sp.origin.x, sp.origin.z), PALM_HOTSPOT_CLEAR])
		# FreeRoam._build_hotspots(): the Stage 1 hotspot stands 7 m ahead of and 3 m right of the spawn
		var plaza: Vector3 = sp.origin + (-sp.basis.z) * 7.0 + sp.basis.x * 3.0
		keep.append([Vector2(plaza.x, plaza.z), PALM_HOTSPOT_CLEAR])
	var gate_xz: Vector2 = FPTUCampusBuilder.REAL_MAIN_GATE_XZ
	var g: Variant = md.landmark("campus_main_gate")
	if g is Array and (g as Array).size() >= 2:
		gate_xz = Vector2(float(g[0]), float(g[1]))
	var xf: Transform3D = FPTUCampusBuilder.real_plot_transform_from(gate_xz)
	for l: Vector3 in [FPTUCampusBuilder.main_gate_local(), FPTUCampusBuilder.west_gate_local(), FPTUCampusBuilder.back_gate_local()]:
		var w: Vector3 = xf * l
		keep.append([Vector2(w.x, w.z), PALM_GATE_CLEAR])
	var wg: Variant = md.landmark("campus_west_gate")
	if wg is Array and (wg as Array).size() >= 2:
		keep.append([Vector2(float(wg[0]), float(wg[1])), PALM_GATE_CLEAR])
	for k: Variant in o["palm_keepout"]:
		if k is Array and (k as Array).size() >= 2 and k[0] is Vector2:
			var kc: Vector2 = k[0]
			keep.append([kc, float(k[1])])
	if bool(o["landmarks"]) and ResourceLoader.exists("res://scripts/city/Landmarks.gd"):   # phố thật landmarks (free roam only; Màn 1 keeps its palms): no palm on the gate, the monolith, the eagle view
		keep.append_array((load("res://scripts/city/Landmarks.gd") as Script).call("keepout", md))
	var no_go: Array = []
	var plot_v: Variant = md.landmark("campus_plot")
	if plot_v is Array:
		var plot: PackedVector2Array = _open(MapData.poly(plot_v))
		if plot.size() >= 3:
			no_go.append([plot, _bbox(plot)])
	var be6_v: Variant = md.landmark("be6_outer")
	if be6_v is Array:
		var be6: PackedVector2Array = _open(MapData.poly(be6_v))
		if be6.size() >= 3:
			var rings: Array = Geometry2D.offset_polygon(be6, PALM_BE6_RING_M, Geometry2D.JOIN_ROUND)
			for ring: PackedVector2Array in rings:
				if not _is_hole_of_any(ring, rings):
					no_go.append([ring, _bbox(ring)])
	var shape: Array = []
	for p: PackedVector2Array in region_shape(md, region):
		shape.append([p, _bbox(p)])
	var trees: Dictionary = {}   # cell -> Array[Vector2]: the region's own park / forest trees (_build_areas)
	for t: Vector2 in (o.get("_tree_pts", PackedVector2Array()) as PackedVector2Array):
		var cell: Vector2i = _cell(t)
		if not trees.has(cell):
			trees[cell] = []
		(trees[cell] as Array).append(t)
	return {"keep": keep, "no_go": no_go, "shape": shape, "verge": maxf(0.5, float(o["palm_verge"])), "trees": trees,
		"cine": NightRoads.cine_clear_points(), "verge_rule": bool(o["palm_verge_rule"])}


## Both sides of every eligible carriageway of the region, every `spacing` m along the polyline (header "PALMS"); a
## candidate closer than spacing / 2 to an accepted palm (the facing rows of two carriageways across a median) is dropped.
static func _palm_candidates(md: MapData, region: String, spacing: float, ctx: Dictionary) -> PackedVector3Array:
	var out := PackedVector3Array()
	var taken: Dictionary = {}
	var min_gap: float = spacing * 0.5
	for r: Dictionary in md.roads(region):
		if int(r.get("lanes", 0)) <= 0 or bool(r.get("bridge", false)):
			continue
		var cls: String = str(r.get("class", "residential"))
		cls = str(CLASS_ALIAS.get(cls, cls))
		if cls == "service":
			continue
		var pts: PackedVector2Array = MapData.poly(r.get("points", []))
		if pts.size() < 2:
			continue
		var verge: String = str(r.get("verge", ""))
		var cine_only: bool = verge in NO_PALM_VERGES and bool(ctx["verge_rule"])
		if cine_only and not _near_any(pts, ctx["cine"], PALM_CINE_KEEP_M + 20.0):
			continue
		var road_spacing: float = spacing
		if verge == "palm" and r.has("verge_gap") and bool(ctx["verge_rule"]):
			road_spacing = spacing * float(r["verge_gap"]) / PALM_SPACING_M
		var half: float = float(r.get("width", 6.0)) * 0.5 + float(ctx["verge"])
		var own: int = int(r.get("id", 0))
		var s_next: float = road_spacing * 0.5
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
				for sgn: float in [-1.0, 1.0]:
					var c: Vector2 = q + nrm * (half * sgn)
					if cine_only and not _near_point(c, ctx["cine"], PALM_CINE_KEEP_M):
						continue
					if _palm_taken(c, taken, min_gap) or not _palm_ok(c, own, ctx):
						continue
					var cell: Vector2i = _cell(c)
					if not taken.has(cell):
						taken[cell] = []
					(taken[cell] as Array).append(c)
					out.append(Vector3(c.x, 0.0, c.y))
				s_next += road_spacing
			acc += len
	return out


## True when a point of `pts` lies within `r` of one of `centres` (bounding boxes first).
static func _near_any(pts: PackedVector2Array, centres: PackedVector2Array, r: float) -> bool:
	var bb: Rect2 = _bbox(pts).grow(r)
	for c: Vector2 in centres:
		if bb.has_point(c):
			for p: Vector2 in pts:
				if p.distance_to(c) < r:
					return true
			for i: int in range(pts.size() - 1):
				if _dist_point_segment(c, pts[i], pts[i + 1]) < r:
					return true
	return false


static func _near_point(p: Vector2, centres: PackedVector2Array, r: float) -> bool:
	for c: Vector2 in centres:
		if p.distance_squared_to(c) < r * r:
			return true
	return false


static func _palm_taken(c: Vector2, taken: Dictionary, min_gap: float) -> bool:
	var cell: Vector2i = _cell(c)
	for dx: int in [-1, 0, 1]:
		for dy: int in [-1, 0, 1]:
			for q: Vector2 in taken.get(Vector2i(cell.x + dx, cell.y + dy), []):
				if c.distance_to(q) < min_gap:
					return true
	return false


static func _palm_ok(c: Vector2, own: int, ctx: Dictionary) -> bool:
	var on_ground: bool = false
	for s: Array in ctx["shape"]:
		if (s[1] as Rect2).has_point(c) and Geometry2D.is_point_in_polygon(c, s[0]):
			on_ground = true
			break
	if not on_ground:
		return false
	for sv: Vector2i in _segments_near(c):
		var cw: Array = _carriageways[sv.x]
		var pts: PackedVector2Array = cw[0]
		var gap: float = _dist_point_segment(c, pts[sv.y], pts[sv.y + 1]) - float(cw[1]) * 0.5
		if gap < (PALM_OWN_ROAD_CLEAR if int(_cway_ids[sv.x]) == own else PALM_ROAD_CLEAR):
			return false
	for k: Array in ctx["keep"]:
		if c.distance_to(k[0]) < float(k[1]):
			return false
	for p: Array in ctx["no_go"]:
		if (p[1] as Rect2).has_point(c) and Geometry2D.is_point_in_polygon(c, p[0]):
			return false
	var cell: Vector2i = _cell(c)
	for dx: int in [-1, 0, 1]:
		for dy: int in [-1, 0, 1]:
			var key := Vector2i(cell.x + dx, cell.y + dy)
			for di: int in _disc_hash.get(key, []):
				if c.distance_to(_discs[di][0]) < PALM_JUNCTION_CLEAR:
					return false
			for sv: Vector2i in _foot_hash.get(key, []):
				var fw: Array = _footways[sv.x]
				var fp: PackedVector2Array = fw[0]
				if _dist_point_segment(c, fp[sv.y], fp[sv.y + 1]) < float(fw[1]) * 0.5 + PALM_FOOT_CLEAR:
					return false
			for t: Vector2 in (ctx["trees"] as Dictionary).get(key, []):
				if c.distance_to(t) < PALM_TREE_CLEAR:
					return false
	for bi: int in _palm_bld_hash.get(cell, []):
		var b: Array = _palm_bld[bi]
		if (b[1] as Rect2).has_point(c) and Geometry2D.is_point_in_polygon(c, b[0]):
			return false
	for w: Array in _palm_water:
		if (w[1] as Rect2).has_point(c) and Geometry2D.is_point_in_polygon(c, w[0]):
			return false
	return true


## Every building outline (OSM and the raw Microsoft footprints) and water polygon of the map grown by its palm clearance
## (Geometry2D.offset_polygon), so a palm test is one point-in-polygon each. Cached per MapData.
static func _prepare_palm_index(md: MapData) -> void:
	if _palm_md == md:
		return
	_palm_md = md
	_palm_bld = []
	_palm_bld_hash = {}
	_palm_water = []
	for b: Dictionary in md.buildings():
		var outline: PackedVector2Array = _open(MapData.poly(b.get("outer", [])))
		if outline.size() < 3:
			continue
		for grown: PackedVector2Array in _grown_outers(outline, PALM_BUILDING_CLEAR):
			var bb: Rect2 = _bbox(grown)
			var i: int = _palm_bld.size()
			_palm_bld.append([grown, bb])
			for cell: Vector2i in _cells_of_box(bb, 0.0):
				if not _palm_bld_hash.has(cell):
					_palm_bld_hash[cell] = []
				(_palm_bld_hash[cell] as Array).append(i)
	for w: PackedVector2Array in _water_polygons(md):
		var wp: PackedVector2Array = _open(w)
		if wp.size() < 3:
			continue
		for grown: PackedVector2Array in _grown_outers(wp, PALM_WATER_CLEAR):
			_palm_water.append([grown, _bbox(grown)])


## Outer rings of `poly` grown by `dist` (holes dropped).
static func _grown_outers(poly: PackedVector2Array, dist: float) -> Array:
	var rings: Array = Geometry2D.offset_polygon(poly, dist, Geometry2D.JOIN_MITER)
	var out: Array = []
	for r: PackedVector2Array in rings:
		if r.size() >= 3 and not _is_hole_of_any(r, rings):
			out.append(r)
	return out


# ===========================================================================
# ROAD GEOMETRY
# ===========================================================================

## Resamples the polyline (<= RIBBON_STEP_M) and assigns y: `y` on the ground, plus the bridge ramp profile.
static func _road_profile(pts2: PackedVector2Array, bridge: bool, y: float, deck_h: float = BRIDGE_H) -> PackedVector3Array:
	var rs: PackedVector2Array = _resample(pts2, RIBBON_STEP_M)
	var out := PackedVector3Array()
	out.resize(rs.size())
	var total: float = 0.0
	for i: int in range(1, rs.size()):
		total += rs[i - 1].distance_to(rs[i])
	var s: float = 0.0
	for i: int in range(rs.size()):
		if i > 0:
			s += rs[i - 1].distance_to(rs[i])
		var h: float = 0.0
		if bridge:
			h = deck_h * clampf(minf(s, total - s) / BRIDGE_RAMP_M, 0.0, 1.0)
		out[i] = Vector3(rs[i].x, y + h, rs[i].y)
	return out


## Footway profile: FOOTWAY_Y, dipping under the asphalt where the path crosses a carriageway.
static func _footway_profile(pts2: PackedVector2Array) -> PackedVector3Array:
	var rs: PackedVector2Array = _resample(pts2, FOOTWAY_STEP_M)
	var out := PackedVector3Array()
	out.resize(rs.size())
	for i: int in range(rs.size()):
		var y: float = FOOTWAY_DIP_Y if _near_carriageway(rs[i], 0.6) else FOOTWAY_Y
		out[i] = Vector3(rs[i].x, y, rs[i].y)
	return out


## Per-vertex lateral offset (unit normal scaled for the mitre, clamped to 2x) of a 3D polyline in the xz plane.
static func _mitre_offsets(pts: PackedVector3Array) -> PackedVector2Array:
	var n: int = pts.size()
	var out := PackedVector2Array()
	out.resize(n)
	for i: int in range(n):
		var d_prev := Vector2.ZERO
		var d_next := Vector2.ZERO
		if i > 0:
			d_prev = Vector2(pts[i].x - pts[i - 1].x, pts[i].z - pts[i - 1].z).normalized()
		if i < n - 1:
			d_next = Vector2(pts[i + 1].x - pts[i].x, pts[i + 1].z - pts[i].z).normalized()
		var d: Vector2 = (d_prev + d_next)
		if d.length_squared() < 1e-6:
			d = d_next if d_next.length_squared() > 0.0 else d_prev
		d = d.normalized()
		var nrm := Vector2(-d.y, d.x)
		var seg_d: Vector2 = d_next if d_next.length_squared() > 0.0 else d_prev
		var seg_n := Vector2(-seg_d.y, seg_d.x)
		var scale: float = 1.0 / maxf(0.5, nrm.dot(seg_n))
		out[i] = nrm * scale
	return out


## Ribbon quads along a 3D polyline (y per vertex), UV u = length * u_scale, v from v0 (left) to v1 (right).
static func _emit_ribbon(b: Batch, pts: PackedVector3Array, width: float, lift: float, v0: float, v1: float, u_scale: float) -> void:
	var n: int = pts.size()
	if n < 2:
		return
	var offs: PackedVector2Array = _mitre_offsets(pts)
	var half: float = width * 0.5
	var u: float = 0.0
	for i: int in range(n - 1):
		var a: Vector3 = pts[i]
		var c: Vector3 = pts[i + 1]
		var seg_len: float = Vector2(c.x - a.x, c.z - a.z).length()
		var oa := Vector3(offs[i].x, 0.0, offs[i].y) * half
		var oc := Vector3(offs[i + 1].x, 0.0, offs[i + 1].y) * half
		var up := Vector3(0.0, lift, 0.0)
		var la: Vector3 = a + oa + up
		var ra: Vector3 = a - oa + up
		var lc: Vector3 = c + oc + up
		var rc: Vector3 = c - oc + up
		var ua: float = u * u_scale
		var uc: float = (u + seg_len) * u_scale
		_quad(b, la, lc, rc, ra, Vector2(ua, v0), Vector2(uc, v0), Vector2(uc, v1), Vector2(ua, v1), Vector3.UP)
		u += seg_len


## Vertical skirts along both ribbon edges down to `y_bottom` plus end caps (raised footways look solid).
static func _emit_skirts(b: Batch, pts: PackedVector3Array, width: float, y_bottom: float) -> void:
	var n: int = pts.size()
	if n < 2:
		return
	var offs: PackedVector2Array = _mitre_offsets(pts)
	var half: float = width * 0.5
	for i: int in range(n - 1):
		var a: Vector3 = pts[i]
		var c: Vector3 = pts[i + 1]
		for side: float in [-1.0, 1.0]:
			var oa := Vector3(offs[i].x, 0.0, offs[i].y) * half * side
			var oc := Vector3(offs[i + 1].x, 0.0, offs[i + 1].y) * half * side
			var ea: Vector3 = a + oa
			var ec: Vector3 = c + oc
			var want := Vector3(oa.x, 0.0, oa.z)
			_quad(b, Vector3(ea.x, y_bottom, ea.z), Vector3(ec.x, y_bottom, ec.z), ec, ea, Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), want)
	for end: int in [0, n - 1]:
		var p: Vector3 = pts[end]
		var o := Vector3(offs[end].x, 0.0, offs[end].y) * half
		var dir: Vector3 = (pts[1] - pts[0]) if end == 0 else (pts[n - 1] - pts[n - 2])
		var want: Vector3 = -dir if end == 0 else dir
		_quad(b, Vector3(p.x + o.x, y_bottom, p.z + o.z), Vector3(p.x - o.x, y_bottom, p.z - o.z), p - o, p + o, Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), want)


## The paved apron of a kerbed carriageway (header "GROUND"): APRON_W wide just outside the kerbs on both sides, flat at
## APRON_Y, over the same runs as the kerbs (outside the junction discs), in pieces of at most APRON_PIECE_M; a piece
## with a corner over water, or its centre on a carriageway, is left out.
## Phố thật roads: `walk` is the apron width (the road's field, default APRON_W), `sides` the batch of the side -1 and
## the side +1 apron (empty = both in `b`), `marks` + `tactile` (bit 0 = side -1, bit 1 = side +1) the yellow tactile
## line TACTILE_W wide, TACTILE_IN behind the kerb.
static func _emit_apron(b: Batch, pts: PackedVector3Array, width: float, walk: float = APRON_W, sides: Array = [], marks: Batch = null, tactile: int = 0) -> void:
	var n: int = pts.size()
	if n < 2:
		return
	var offs: PackedVector2Array = _mitre_offsets(pts)
	var half: float = width * 0.5
	var r0: float = half + KERB_W
	var r1: float = r0 + maxf(0.5, walk)
	var t0r: float = r0 + TACTILE_IN
	var t1r: float = t0r + TACTILE_W
	for side: float in [-1.0, 1.0]:
		var sb: Batch = b if sides.size() < 2 else sides[0 if side < 0.0 else 1]
		var tact: bool = marks != null and (tactile & (1 if side < 0.0 else 2)) != 0 and t1r < r1
		for i: int in range(n - 1):
			var a := Vector2(pts[i].x, pts[i].z)
			var c := Vector2(pts[i + 1].x, pts[i + 1].z)
			var oa: Vector2 = offs[i] * side
			var oc: Vector2 = offs[i + 1] * side
			var seg: float = a.distance_to(c)
			for run: Array in _free_runs(a + oa * half, c + oc * half):
				var t0: float = run[0]
				var t1: float = run[1]
				var pieces: int = maxi(1, ceili((t1 - t0) * seg / APRON_PIECE_M))
				for k: int in range(pieces):
					var ta: float = lerpf(t0, t1, float(k) / float(pieces))
					var tb: float = lerpf(t0, t1, float(k + 1) / float(pieces))
					var pa: Vector2 = a.lerp(c, ta)
					var pb: Vector2 = a.lerp(c, tb)
					var na: Vector2 = oa.lerp(oc, ta)
					var nb: Vector2 = oa.lerp(oc, tb)
					var q0: Vector2 = pa + na * r0
					var q1: Vector2 = pb + nb * r0
					var q2: Vector2 = pb + nb * r1
					var q3: Vector2 = pa + na * r1
					if _in_water(q0) or _in_water(q1) or _in_water(q2) or _in_water(q3):
						continue
					if _near_carriageway((q0 + q2) * 0.5, 0.0):
						continue   # under a crossing or parallel carriageway: never seen
					_quad(sb, Vector3(q0.x, APRON_Y, q0.y), Vector3(q1.x, APRON_Y, q1.y), Vector3(q2.x, APRON_Y, q2.y), Vector3(q3.x, APRON_Y, q3.y),
						q0 * 0.5, q1 * 0.5, q2 * 0.5, q3 * 0.5, Vector3.UP)
					if tact:
						var y: float = APRON_Y + MARK_LIFT
						var m0: Vector2 = pa + na * t0r
						var m1: Vector2 = pb + nb * t0r
						var m2: Vector2 = pb + nb * t1r
						var m3: Vector2 = pa + na * t1r
						_quad(marks, Vector3(m0.x, y, m0.y), Vector3(m1.x, y, m1.y), Vector3(m2.x, y, m2.y), Vector3(m3.x, y, m3.y),
							Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN, Vector3.UP)


## Water polygons of the map by HASH_CELL cell (bounding boxes), built once per MapData.
static func _prepare_water_hash(md: MapData) -> void:
	if _water_hash_md == md:
		return
	_water_hash_md = md
	_water_hash = {}
	var polys: Array = _water_polygons(md)
	for wi: int in range(polys.size()):
		for cell: Vector2i in _cells_of_box(_bbox(polys[wi]), 0.0):
			if not _water_hash.has(cell):
				_water_hash[cell] = []
			(_water_hash[cell] as Array).append(wi)


## True when the map-plane point lies in a water body (_prepare_water_hash first).
static func _in_water(p: Vector2) -> bool:
	var cell: Vector2i = _cell(p)
	if not _water_hash.has(cell):
		return false
	for wi: int in _water_hash[cell]:
		if Geometry2D.is_point_in_polygon(p, _water_cache[wi]):
			return true
	return false


## True when the calm vice ground is used: the vice art style (GameFX art_style; vice when there is no GameFX).
static func vice_ground() -> bool:
	var ml: SceneTree = Engine.get_main_loop() as SceneTree
	if ml and ml.root:
		var g: Node = ml.root.get_node_or_null("GameFX")
		if g:
			return String(g.get("art_style")) != "classic"
	return true


## The ground material of the FreeRoam 12 km plane (header "GROUND"): classic = the old campus grass (triplanar 5 m,
## tint 0.84 / 0.84 / 0.68); vice = city_ground_vice.png, 8 m tile, tinted by the ground set.
static func roam_ground_material() -> StandardMaterial3D:
	var grass: StandardMaterial3D = (FPTUCampusBuilder.make_materials()["grass"] as StandardMaterial3D).duplicate()
	grass.uv1_triplanar = true
	grass.uv1_scale = Vector3(0.2, 0.2, 0.2)
	grass.albedo_color = Color(0.84, 0.84, 0.68)
	if not vice_ground():
		return grass
	var tex: Texture2D = FPTUCampusBuilder.load_texture(GROUND_VICE_TEX)
	if tex == null:
		return grass
	grass.albedo_texture = tex
	grass.uv1_scale = Vector3.ONE / GROUND_VICE_TILE_M
	grass.normal_enabled = false
	grass.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	grass.albedo_color = _ground_tint("roam")
	grass.set_meta("ground_key", "roam")
	_roam_grounds = _roam_grounds.filter(func(w: WeakRef) -> bool: return w.get_ref() != null)   # one per live plane
	_roam_grounds.append(weakref(grass))
	return grass


## LookSwitch: a new ground set (GROUND_SETS key), retints the region ground materials and every live FreeRoam plane.
static func set_ground_set(set_id: String) -> void:
	if not GROUND_SETS.has(set_id):
		return
	ground_set = set_id
	if not _mats.is_empty():
		_apply_ground_style(_mats)
	var live: Array = []
	for w: WeakRef in _roam_grounds:
		var gm := w.get_ref() as StandardMaterial3D
		if gm:
			gm.albedo_color = _ground_tint("roam")
			live.append(w)
	_roam_grounds = live


static func _ground_tint(key: String) -> Color:
	return (GROUND_SETS.get(ground_set, GROUND_SETS[GROUND_SET_DEFAULT]) as Dictionary)[key]


## The region ground, park and forest materials in the current art style: vice = the calm texture and the set's tint,
## classic = the values materials() made (meta "ground_classic").
static func _apply_ground_style(m: Dictionary) -> void:
	var vice: bool = vice_ground()
	var tex: Texture2D = FPTUCampusBuilder.load_texture(GROUND_VICE_TEX) if vice else null
	for k: String in ["ground", "park", "forest"]:
		var gm: StandardMaterial3D = m.get(k)
		if gm == null or not gm.has_meta("ground_classic"):
			continue
		var orig: Array = gm.get_meta("ground_classic")
		if vice and tex != null:
			gm.albedo_texture = tex
			gm.uv1_scale = Vector3.ONE / GROUND_VICE_TILE_M
			gm.normal_enabled = false
			gm.albedo_color = _ground_tint(k)
		else:
			gm.albedo_texture = orig[0]
			gm.albedo_color = orig[1]
			gm.uv1_scale = orig[2]
			gm.normal_enabled = orig[3]


## Kerb boxes (KERB_W wide, top at road y + KERB_ABOVE_ROAD) along both edges, with the runs inside junction
## discs left out and end caps where a run starts or stops.
## Phố thật roads (header "ROAD PROFILES"): with a `paint` batch, the kerb pieces within KERB_PAINT_M of a junction disc
## (when `near_discs`) and the whole kerb on the median side of a pair (the side facing `pair_pts`) go to `paint` (the
## red / white striped material, u = 1 per 2 m) instead of `b`.
static func _emit_kerbs(b: Batch, pts: PackedVector3Array, width: float, paint: Batch = null, near_discs: bool = false, pair_pts: PackedVector2Array = PackedVector2Array(), own_id: int = -1) -> void:
	var n: int = pts.size()
	if n < 2:
		return
	var offs: PackedVector2Array = _mitre_offsets(pts)
	var half: float = width * 0.5
	var y_bottom: float = GROUND_Y - 0.05
	var median_side: float = 0.0
	if paint != null and pair_pts.size() >= 2:
		median_side = _side_towards(pts, offs, pair_pts)
	for side: float in [-1.0, 1.0]:
		if paint != null and (near_discs or side == median_side):
			_emit_kerb_side_painted(b, paint, pts, offs, half, side, side == median_side, own_id)
			continue
		var prev_open: bool = false
		for i: int in range(n - 1):
			var a: Vector3 = pts[i]
			var c: Vector3 = pts[i + 1]
			var oa := Vector3(offs[i].x, 0.0, offs[i].y) * side
			var oc := Vector3(offs[i + 1].x, 0.0, offs[i + 1].y) * side
			var ia: Vector3 = a + oa * half
			var ic: Vector3 = c + oc * half
			var xa: Vector3 = a + oa * (half + KERB_W)
			var xc: Vector3 = c + oc * (half + KERB_W)
			var runs: Array = _free_runs(Vector2(ia.x, ia.z), Vector2(ic.x, ic.z))
			var dir: Vector3 = c - a
			var last_t1: float = -1.0
			for run: Array in runs:
				var t0: float = run[0]
				var t1: float = run[1]
				var i0: Vector3 = ia.lerp(ic, t0)
				var i1: Vector3 = ia.lerp(ic, t1)
				var x0: Vector3 = xa.lerp(xc, t0)
				var x1: Vector3 = xa.lerp(xc, t1)
				var ti0 := Vector3(i0.x, i0.y + KERB_ABOVE_ROAD, i0.z)
				var ti1 := Vector3(i1.x, i1.y + KERB_ABOVE_ROAD, i1.z)
				var tx0 := Vector3(x0.x, x0.y + KERB_ABOVE_ROAD, x0.z)
				var tx1 := Vector3(x1.x, x1.y + KERB_ABOVE_ROAD, x1.z)
				var bx0 := Vector3(x0.x, y_bottom, x0.z)
				var bx1 := Vector3(x1.x, y_bottom, x1.z)
				var u0: float = t0 * dir.length() * 0.5
				var u1: float = t1 * dir.length() * 0.5
				# top
				_quad(b, ti0, ti1, tx1, tx0, Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 0.3), Vector2(u0, 0.3), Vector3.UP)
				# inner face (towards the road)
				_quad(b, i0, i1, ti1, ti0, Vector2(u0, 0.5), Vector2(u1, 0.5), Vector2(u1, 0.4), Vector2(u0, 0.4), -oa)
				# outer face (down to below ground)
				_quad(b, bx0, bx1, tx1, tx0, Vector2(u0, 0.8), Vector2(u1, 0.8), Vector2(u1, 0.6), Vector2(u0, 0.6), oa)
				if t0 > 0.001 or i == 0 or not prev_open:
					_quad(b, Vector3(i0.x, y_bottom, i0.z), bx0, tx0, ti0, Vector2(0, 1), Vector2(0.3, 1), Vector2(0.3, 0.8), Vector2(0, 0.8), -dir)
				if t1 < 0.999 or i == n - 2:
					_quad(b, Vector3(i1.x, y_bottom, i1.z), bx1, tx1, ti1, Vector2(0, 1), Vector2(0.3, 1), Vector2(0.3, 0.8), Vector2(0, 0.8), dir)
				last_t1 = t1
			prev_open = last_t1 >= 0.999


## One side of _emit_kerbs with the paint split: each free run is cut into KERB_PAINT_STEP_M pieces classified painted
## (all of it on the median side, else within KERB_PAINT_M of a junction disc edge), consecutive pieces of one class
## merged; the end caps go to the plain batch.
static func _emit_kerb_side_painted(b: Batch, paint: Batch, pts: PackedVector3Array, offs: PackedVector2Array, half: float, side: float, all_painted: bool, own_id: int = -1) -> void:
	var n: int = pts.size()
	var y_bottom: float = GROUND_Y - 0.05
	var prev_open: bool = false
	var u_acc: float = 0.0   # the stripes run on along the side (u in 2 m tiles), they do not restart per segment
	for i: int in range(n - 1):
		var a: Vector3 = pts[i]
		var c: Vector3 = pts[i + 1]
		var oa := Vector3(offs[i].x, 0.0, offs[i].y) * side
		var oc := Vector3(offs[i + 1].x, 0.0, offs[i + 1].y) * side
		var ia: Vector3 = a + oa * half
		var ic: Vector3 = c + oc * half
		var xa: Vector3 = a + oa * (half + KERB_W)
		var xc: Vector3 = c + oc * (half + KERB_W)
		var runs: Array = _free_runs(Vector2(ia.x, ia.z), Vector2(ic.x, ic.z))
		var dir: Vector3 = c - a
		var seg: float = dir.length()
		var u_base: float = u_acc
		u_acc += seg * 0.5
		# build time: a segment far from every junction disc is one plain piece; the 1 m samples against another
		# carriageway only run where one comes near this kerb strip
		var a2 := Vector2(ia.x, ia.z)
		var c2 := Vector2(ic.x, ic.z)
		var may_paint: bool = all_painted or _seg_disc_gap(a2, c2) < KERB_PAINT_M + KERB_PAINT_STEP_M
		var near_other: bool = may_paint and _other_cway_near(a2, c2, own_id, KERB_W + 0.6)
		var last_t1: float = -1.0
		for run: Array in runs:
			var t0: float = run[0]
			var t1: float = run[1]
			# split into classified pieces
			var pieces: Array = []
			# one piece when the class cannot change along the run (plain far from discs, a median side clear of others)
			var steps: int = maxi(1, ceili((t1 - t0) * seg / KERB_PAINT_STEP_M)) if may_paint and not (all_painted and not near_other) else 1
			for k: int in range(steps):
				var ta: float = lerpf(t0, t1, float(k) / float(steps))
				var tb: float = lerpf(t0, t1, float(k + 1) / float(steps))
				var mid: Vector3 = ia.lerp(ic, (ta + tb) * 0.5)
				var painted: bool = may_paint and (all_painted or _disc_edge_dist(Vector2(mid.x, mid.z)) < KERB_PAINT_M)
				# a piece touching another carriageway stays a plain kerb: RoadManager cuts "Kerbs" there (Màn 1), never
				# "KerbPaint". Inner edge points sit on the own carriageway's edge (margin < 0), outer ones 0.3 m out.
				if painted and near_other:
					for e: Array in [[ia, ic, -0.02], [xa, xc, 0.05]]:
						for t: float in [ta, (ta + tb) * 0.5, tb]:
							var q: Vector3 = (e[0] as Vector3).lerp(e[1] as Vector3, t)
							if _near_carriageway(Vector2(q.x, q.z), float(e[2])):
								painted = false
				if not pieces.is_empty() and bool((pieces[-1] as Array)[2]) == painted:
					(pieces[-1] as Array)[1] = tb
				else:
					pieces.append([ta, tb, painted])
			for pc: Array in pieces:
				var pa: float = pc[0]
				var pb: float = pc[1]
				var tgt: Batch = paint if bool(pc[2]) else b
				var i0: Vector3 = ia.lerp(ic, pa)
				var i1: Vector3 = ia.lerp(ic, pb)
				var x0: Vector3 = xa.lerp(xc, pa)
				var x1: Vector3 = xa.lerp(xc, pb)
				var ti0 := Vector3(i0.x, i0.y + KERB_ABOVE_ROAD, i0.z)
				var ti1 := Vector3(i1.x, i1.y + KERB_ABOVE_ROAD, i1.z)
				var tx0 := Vector3(x0.x, x0.y + KERB_ABOVE_ROAD, x0.z)
				var tx1 := Vector3(x1.x, x1.y + KERB_ABOVE_ROAD, x1.z)
				var bx0 := Vector3(x0.x, y_bottom, x0.z)
				var bx1 := Vector3(x1.x, y_bottom, x1.z)
				var u0: float = u_base + pa * seg * 0.5
				var u1: float = u_base + pb * seg * 0.5
				_quad(tgt, ti0, ti1, tx1, tx0, Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 0.3), Vector2(u0, 0.3), Vector3.UP)
				_quad(tgt, i0, i1, ti1, ti0, Vector2(u0, 0.5), Vector2(u1, 0.5), Vector2(u1, 0.4), Vector2(u0, 0.4), -oa)
				_quad(tgt, bx0, bx1, tx1, tx0, Vector2(u0, 0.8), Vector2(u1, 0.8), Vector2(u1, 0.6), Vector2(u0, 0.6), oa)
			var i0r: Vector3 = ia.lerp(ic, t0)
			var i1r: Vector3 = ia.lerp(ic, t1)
			var x0r: Vector3 = xa.lerp(xc, t0)
			var x1r: Vector3 = xa.lerp(xc, t1)
			if t0 > 0.001 or i == 0 or not prev_open:
				_quad(b, Vector3(i0r.x, y_bottom, i0r.z), Vector3(x0r.x, y_bottom, x0r.z), Vector3(x0r.x, x0r.y + KERB_ABOVE_ROAD, x0r.z), Vector3(i0r.x, i0r.y + KERB_ABOVE_ROAD, i0r.z), Vector2(0, 1), Vector2(0.3, 1), Vector2(0.3, 0.8), Vector2(0, 0.8), -dir)
			if t1 < 0.999 or i == n - 2:
				_quad(b, Vector3(i1r.x, y_bottom, i1r.z), Vector3(x1r.x, y_bottom, x1r.z), Vector3(x1r.x, x1r.y + KERB_ABOVE_ROAD, x1r.z), Vector3(i1r.x, i1r.y + KERB_ABOVE_ROAD, i1r.z), Vector2(0, 1), Vector2(0.3, 1), Vector2(0.3, 0.8), Vector2(0, 0.8), dir)
			last_t1 = t1
		prev_open = last_t1 >= 0.999


## Distance from `p` to the edge of the nearest junction disc (INF when none is within a hash cell).
static func _disc_edge_dist(p: Vector2) -> float:
	var best: float = INF
	var cell: Vector2i = _cell(p)
	for dx: int in [-1, 0, 1]:
		for dy: int in [-1, 0, 1]:
			for di: int in _disc_hash.get(Vector2i(cell.x + dx, cell.y + dy), []):
				best = minf(best, p.distance_to(_discs[di][0]) - float(_discs[di][1]))
	return best


## The smallest gap between segment a->b and the edge of a junction disc near it (INF when none is hashed nearby).
static func _seg_disc_gap(a: Vector2, b: Vector2) -> float:
	var best: float = INF
	var seen: Dictionary = {}
	for cell: Vector2i in _cells_of_box(_seg_box(a, b), KERB_PAINT_M + _max_disc_r):
		for di: int in _disc_hash.get(cell, []):
			if seen.has(di):
				continue
			seen[di] = true
			best = minf(best, _dist_point_segment(_discs[di][0], a, b) - float(_discs[di][1]))
	return best


## True when the ribbon of a carriageway of another road than `own_id` comes within `margin` + KERB_W of segment a->b.
static func _other_cway_near(a: Vector2, b: Vector2, own_id: int, margin: float) -> bool:
	for cell: Vector2i in _cells_of_box(_seg_box(a, b), _max_road_w * 0.5 + margin + KERB_W):
		for sv: Vector2i in _seg_hash.get(cell, []):
			if int(_cway_ids[sv.x]) == own_id:
				continue
			var cw: Array = _carriageways[sv.x]
			var pts: PackedVector2Array = cw[0]
			var cp: PackedVector2Array = Geometry2D.get_closest_points_between_segments(a, b, pts[sv.y], pts[sv.y + 1])
			if cp[0].distance_to(cp[1]) <= float(cw[1]) * 0.5 + margin + KERB_W:
				return true
	return false


## The side (-1 / +1, as _emit_kerbs offsets) of the polyline that faces `other` (majority over the segment midpoints).
static func _side_towards(pts: PackedVector3Array, offs: PackedVector2Array, other: PackedVector2Array) -> float:
	var vote: float = 0.0
	for i: int in range(pts.size() - 1):
		var mid := Vector2((pts[i].x + pts[i + 1].x) * 0.5, (pts[i].z + pts[i + 1].z) * 0.5)
		var o: Vector2 = ((offs[i] + offs[i + 1]) * 0.5).normalized()
		var dp: float = _dist_polyline2(mid + o * 2.0, other)
		var dm: float = _dist_polyline2(mid - o * 2.0, other)
		vote += 1.0 if dp < dm else -1.0
	return 1.0 if vote >= 0.0 else -1.0


static func _dist_polyline2(p: Vector2, pts: PackedVector2Array) -> float:
	var best: float = INF
	for i: int in range(pts.size() - 1):
		best = minf(best, _dist_point_segment(p, pts[i], pts[i + 1]))
	return best


## Road id -> points of every way that is the `pair` of a median way (header "ROAD PROFILES"), all regions.
static func _pair_points(md: MapData) -> Dictionary:
	var want: Dictionary = {}
	for r: Dictionary in md.roads():
		if r.has("median") and r.has("pair"):
			want[int(r["pair"])] = true
	var out: Dictionary = {}
	for r: Dictionary in md.roads():
		var id: int = int(r.get("id", 0))
		if want.has(id):
			out[id] = MapData.poly(r.get("points", []))
	return out


## A VGP street of the road table (a profiled residential way): kerb paint at its junctions, LED lamps, street trees.
static func is_vgp_road(r: Dictionary) -> bool:
	return r.has("walk_kind") and str(CLASS_ALIAS.get(str(r.get("class", "")), str(r.get("class", "")))) == "residential"


## The apron kind of a road (header "ROAD PROFILES"): its walk_kind, an unknown or absent kind -> tiles.
static func walk_kind(r: Dictionary) -> String:
	var k: String = str(r.get("walk_kind", "tiles"))
	return k if k in WALK_KINDS and k != "grass" else "tiles"


## 0 when the side -1 apron of the polyline lies east (+x) on average, else 1 (index into the `sides` of _emit_apron).
static func _east_side_index(pts2: PackedVector2Array) -> int:
	var sx: float = 0.0
	for i: int in range(pts2.size() - 1):
		var d: Vector2 = (pts2[i + 1] - pts2[i]).normalized()
		sx += -d.y   # the left normal (-d.y, d.x) is the +1 side in _mitre_offsets
	return 1 if sx > 0.0 else 0


## The tactile line sides of a road (TACTILE_ROADS: "both", or "north" = the side whose normal points to -z).
static func _tactile_mask(r: Dictionary, pts2: PackedVector2Array) -> int:
	var rule: String = str(TACTILE_ROADS.get(str(r.get("name", "")), ""))
	if rule == "both":
		return 3
	if rule != "north":
		return 0
	var sz: float = 0.0
	for i: int in range(pts2.size() - 1):
		var d: Vector2 = (pts2[i + 1] - pts2[i]).normalized()
		sz += d.x   # z of the +1 side normal (-d.y, d.x)
	return 2 if sz < 0.0 else 1


## RUMBLE_COUNT yellow bars across the carriageway, RUMBLE_W deep and RUMBLE_GAP apart, the nearest RUMBLE_BEFORE_M
## before each named junction on the way (a junction disc another named road runs into; both approaches), in the
## RoadMarks batch.
static func _emit_rumble_bars(b: Batch, pts: PackedVector3Array, width: float, md: MapData = null, own_name: String = "") -> void:
	var n: int = pts.size()
	if n < 2:
		return
	var cum := PackedFloat32Array([0.0])
	for i: int in range(1, n):
		cum.append(cum[i - 1] + Vector2(pts[i].x - pts[i - 1].x, pts[i].z - pts[i - 1].z).length())
	var total: float = cum[n - 1]
	var half: float = width * 0.5
	var stations := PackedFloat32Array()
	for di: int in range(_discs.size()):
		var dc: Vector2 = _discs[di][0]
		var dr: float = _discs[di][1]
		var best: float = INF
		var at: float = 0.0
		for i: int in range(n - 1):
			var a := Vector2(pts[i].x, pts[i].z)
			var c := Vector2(pts[i + 1].x, pts[i + 1].z)
			var q: Vector2 = Geometry2D.get_closest_point_to_segment(dc, a, c)
			var d: float = q.distance_to(dc)
			if d < best:
				best = d
				at = cum[i] + a.distance_to(q)
		if best > 0.7 or (md != null and not _disc_meets_named(md, dc, dr, own_name)):
			continue
		for sgn: float in [-1.0, 1.0]:
			for k: int in range(RUMBLE_COUNT):
				var s: float = at + sgn * (dr + RUMBLE_BEFORE_M + float(k) * (RUMBLE_W + RUMBLE_GAP))
				if s > RUMBLE_W and s < total - RUMBLE_W:
					stations.append(s)
	for s: float in stations:
		var i: int = 0
		while i < n - 2 and cum[i + 1] < s:
			i += 1
		var a := Vector2(pts[i].x, pts[i].z)
		var c := Vector2(pts[i + 1].x, pts[i + 1].z)
		var d: Vector2 = (c - a).normalized()
		var nrm := Vector2(-d.y, d.x)
		var p: Vector2 = a + d * (s - cum[i])
		var y: float = lerpf(pts[i].y, pts[i + 1].y, clampf((s - cum[i]) / maxf(0.01, cum[i + 1] - cum[i]), 0.0, 1.0)) + OVERLAY_LIFT * 2.0
		var f: Vector2 = d * RUMBLE_W * 0.5
		var w: Vector2 = nrm * (half - 0.3)
		var q0: Vector2 = p - f - w
		var q1: Vector2 = p + f - w
		var q2: Vector2 = p + f + w
		var q3: Vector2 = p - f + w
		_quad(b, Vector3(q0.x, y, q0.y), Vector3(q1.x, y, q1.y), Vector3(q2.x, y, q2.y), Vector3(q3.x, y, q3.y), Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN, Vector3.UP)


## Lane overlay strip (city_road_overlay.png: 4 m along u x one carriageway across v) lifted OVERLAY_LIFT above
## the ribbon, cut inside junction discs. Two-way: full tile (edge lines + yellow centre dashes); oneway: the two
## edge bands only (v 0..0.45 and 0.55..1), so no centre line.
static func _emit_overlay(b: Batch, pts: PackedVector3Array, width: float, oneway: bool) -> void:
	var n: int = pts.size()
	if n < 2:
		return
	var offs: PackedVector2Array = _mitre_offsets(pts)
	var half: float = width * 0.5
	var u: float = 0.0
	var bands: Array = [[-1.0, 1.0, 0.0, 1.0]] if not oneway else [[-1.0, -0.1, 0.0, 0.45], [0.1, 1.0, 0.55, 1.0]]
	for i: int in range(n - 1):
		var a: Vector3 = pts[i]
		var c: Vector3 = pts[i + 1]
		var seg_len: float = Vector2(c.x - a.x, c.z - a.z).length()
		var oa := Vector3(offs[i].x, 0.0, offs[i].y) * half
		var oc := Vector3(offs[i + 1].x, 0.0, offs[i + 1].y) * half
		var runs: Array = _free_runs(Vector2(a.x, a.z), Vector2(c.x, c.z))
		for run: Array in runs:
			var t0: float = run[0]
			var t1: float = run[1]
			if t1 - t0 < 0.02:
				continue
			var p0: Vector3 = a.lerp(c, t0) + Vector3(0.0, OVERLAY_LIFT, 0.0)
			var p1: Vector3 = a.lerp(c, t1) + Vector3(0.0, OVERLAY_LIFT, 0.0)
			var o0: Vector3 = oa.lerp(oc, t0)
			var o1: Vector3 = oa.lerp(oc, t1)
			var u0: float = (u + seg_len * t0) / OVERLAY_TILE_M
			var u1: float = (u + seg_len * t1) / OVERLAY_TILE_M
			for band: Array in bands:
				var l: float = band[0]
				var r: float = band[1]
				var v0: float = band[2]
				var v1: float = band[3]
				_quad(b, p0 + o0 * l, p1 + o1 * l, p1 + o1 * r, p0 + o0 * r, Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1), Vector3.UP)
		u += seg_len


## Bridge extras: side barriers where the deck is up, deck underside, pillars every PILLAR_EVERY_M. The Ring Road 3
## viaduct (header "ROAD PROFILES") passes its own pier spacing and parapet height and oval = true: single oval piers
## VIADUCT_PIER_SIZE (long axis across the deck) instead of the square pillars.
static func _emit_bridge_parts(b: Batch, pts: PackedVector3Array, width: float, pier_every: float = PILLAR_EVERY_M, barrier_h: float = BARRIER_H, oval: bool = false) -> void:
	var n: int = pts.size()
	if n < 2:
		return
	var offs: PackedVector2Array = _mitre_offsets(pts)
	var half: float = width * 0.5
	var s: float = 0.0
	var next_pillar: float = pier_every * 0.5
	for i: int in range(n - 1):
		var a: Vector3 = pts[i]
		var c: Vector3 = pts[i + 1]
		var seg_len: float = Vector2(c.x - a.x, c.z - a.z).length()
		var oa := Vector3(offs[i].x, 0.0, offs[i].y)
		var oc := Vector3(offs[i + 1].x, 0.0, offs[i + 1].y)
		var up: bool = a.y > ROAD_Y + 0.3 or c.y > ROAD_Y + 0.3
		if up:
			# deck underside
			var down := Vector3(0.0, -DECK_T, 0.0)
			_quad(b, a + oa * half + down, c + oc * half + down, c - oc * half + down, a - oa * half + down, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector3.DOWN)
			for side: float in [-1.0, 1.0]:
				var ia: Vector3 = a + oa * half * side
				var ic: Vector3 = c + oc * half * side
				var xa: Vector3 = a + oa * (half + BARRIER_W) * side
				var xc: Vector3 = c + oc * (half + BARRIER_W) * side
				var h := Vector3(0.0, barrier_h, 0.0)
				var want: Vector3 = oa * side
				_quad(b, ia, ic, ic + h, ia + h, Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), -want)
				_quad(b, ia + h, ic + h, xc + h, xa + h, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector3.UP)
				_quad(b, xa + down, xc + down, xc + h, xa + h, Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), want)
		# pillars
		var s_end: float = s + seg_len
		while next_pillar <= s_end and seg_len > 0.0:
			var t: float = (next_pillar - s) / seg_len
			var p: Vector3 = a.lerp(c, t)
			if p.y > ROAD_Y + 2.5:
				var top: float = p.y - DECK_T + 0.05
				var bottom: float = GROUND_Y - 0.5
				if oval:
					# a viaduct pier never stands in a ground carriageway (Đường 15A at about 3356, -1043): it slides
					# along the deck, 2 m at a time, up to VIADUCT_PIER_SLIDE_M either way
					var along: Vector2 = Vector2(c.x - a.x, c.z - a.z).normalized()
					var pc := Vector2(p.x, p.z)
					var clear: float = VIADUCT_PIER_SIZE.x * 0.5 + 0.3
					if _near_ground_carriageway(pc, clear):
						for k: int in range(1, int(VIADUCT_PIER_SLIDE_M / 2.0) + 1):
							var hit: bool = false
							for sg: float in [1.0, -1.0]:
								var q: Vector2 = pc + along * (2.0 * float(k) * sg)
								if not _near_ground_carriageway(q, clear):
									pc = q
									hit = true
									break
							if hit:
								break
					viaduct_piers.append(pc)
					_emit_oval_pier(b, pc, along, bottom, top)
				else:
					_emit_box(b, Vector3(p.x, (top + bottom) * 0.5, p.z), Vector3(1.4, top - bottom, 1.4))
			next_pillar += pier_every
		s = s_end


## One oval pier (VIADUCT_PIER_SIZE, 12 sides) from `bottom` to `top`, its long axis across `along`.
static func _emit_oval_pier(b: Batch, c: Vector2, along: Vector2, bottom: float, top: float) -> void:
	var across := Vector2(-along.y, along.x)
	var sides: int = 12
	var ring := PackedVector2Array()
	for k: int in range(sides):
		var a: float = TAU * float(k) / float(sides)
		ring.append(c + across * cos(a) * VIADUCT_PIER_SIZE.x * 0.5 + along * sin(a) * VIADUCT_PIER_SIZE.y * 0.5)
	for k: int in range(sides):
		var p0: Vector2 = ring[k]
		var p1: Vector2 = ring[(k + 1) % sides]
		var mid: Vector2 = (p0 + p1) * 0.5 - c
		_quad(b, Vector3(p0.x, bottom, p0.y), Vector3(p1.x, bottom, p1.y), Vector3(p1.x, top, p1.y), Vector3(p0.x, top, p0.y),
			Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), Vector3(mid.x, 0.0, mid.y))


# ===========================================================================
# BUILDING GEOMETRY
# ===========================================================================

static func _building_levels(b: Dictionary) -> int:
	return maxi(1, int(b.get("levels", 2)))


## Data height, or levels x STOREY_M when the data has none.
static func _building_height(b: Dictionary) -> float:
	var height: float = float(b.get("height", 0.0))
	if height < 1.0:
		height = float(_building_levels(b)) * STOREY_M
	return height


static func _parapet_h(style: String) -> float:
	return 0.4 if style in NORMAL_MAPPED_STYLES else 0.25


## One building's geometry appended to three batches: facade walls (UV contract in the header, every edge starts at
## u0 tiles), flat roof at `height` with the courtyards cut out, parapet ring(s) and, for >= 10 storeys without a
## courtyard, a rooftop plant room. Shared by build_building() (one node per OSM building) and the msft chunks.
static func _emit_building(walls: Batch, roof: Batch, parapet: Batch, outer: PackedVector2Array, inners: Array, style: String, levels: int, height: float, u0: float) -> void:
	var tile_w: float = float(TILE_W.get(style, 12.0))
	var storeys: int = int(TILE_STOREYS.get(style, 2))
	_emit_facade(walls, outer, height, levels, tile_w, storeys, u0, false)
	for r: PackedVector2Array in inners:
		_emit_facade(walls, r, height, levels, tile_w, storeys, u0, true)
	var n0: int = roof.n
	for piece: PackedVector2Array in _subtract([outer], inners):
		_emit_polygon(roof, piece, height, Vector3.UP, 1.0 / ROOF_TILE_M)
	if roof.n == n0:
		_emit_polygon(roof, outer, height, Vector3.UP, 1.0 / ROOF_TILE_M)
	var ph: float = _parapet_h(style)
	_emit_parapet(parapet, outer, height, ph, 0.3, false)
	for r: PackedVector2Array in inners:
		_emit_parapet(parapet, r, height, ph, 0.3, true)
	if levels >= 10 and inners.is_empty():
		var c: Vector2 = _centroid(outer)
		if Geometry2D.is_point_in_polygon(c, outer):
			_emit_box(parapet, Vector3(c.x, height + 1.3, c.y), Vector3(6.0, 2.6, 4.0))
			if _roof_lights != null:
				(_roof_lights as Array).append(Vector3(c.x + 2.6, height + 2.6 + ROOF_LIGHT_SIZE * 0.5, c.y + 1.6))


## Facade walls of one ring (header "FACADE UV CONTRACT"). One-storey tiles: one quad per edge, v = 0 at the roof ..
## levels at the ground. Multi-storey tiles (shophouse): the ground storey gets the bottom 1 / storeys of the tile
## (shutters + sign) and every upper storey the top 1 / storeys (windows under the cornice band), one quad each.
static func _emit_facade(b: Batch, ring: PackedVector2Array, height: float, levels: int, tile_w: float, storeys: int, u0: float, inward: bool) -> void:
	if storeys <= 1:
		_emit_walls(b, ring, 0.0, height, tile_w, float(levels), inward, 0.0, u0)
		return
	_emit_shop_facade(b, ring, height, levels, tile_w, u0, inward)


## Shophouse walls of one ring (header "SHOPHOUSE ATLAS"): front edges in whole bays on hashed front cells, every other
## edge (and every courtyard) on the side row, u continuous round the corners.
static func _emit_shop_facade(b: Batch, ring: PackedVector2Array, height: float, levels: int, tile_w: float, u0: float, inward: bool) -> void:
	var sh: float = height / float(levels)
	var sgn: float = 1.0 if _signed_area(ring) > 0.0 else -1.0
	var n: int = ring.size()
	var cells: int = maxi(1, roundi(tile_w / SHOPHOUSE_BAY_M))
	var iu: float = 0.5 / SHOP_ATLAS_PX.x
	var iv: float = 0.5 / SHOP_ATLAS_PX.y
	var row: float = SHOP_ATLAS_ROW_V
	var u_side: float = u0 + _hash01(b.bid, 13)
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
		var want := Vector3(outward.x, 0.0, outward.y)
		var flip: bool = d.dot(Vector2(outward.y, -outward.x)) < 0.0   # a -> c runs to the viewer's left
		if not inward and _is_front_edge(a, c, outward, len):
			var bays: int = maxi(1, roundi(len / SHOPHOUSE_BAY_M))
			var prev: int = -1
			for k: int in range(bays):
				var f: int = int(_hash01(b.bid * 131 + i * 17 + k, 11) * float(cells)) % cells
				if f == prev:   # never the same shop twice side by side
					f = (f + 1 + int(_hash01(b.bid * 131 + i * 17 + k, 12) * float(cells - 1))) % cells
				prev = f
				var ul: float = float(f) / float(cells) + iu
				var ur: float = float(f + 1) / float(cells) - iu
				_shop_storeys(b, a.lerp(c, float(k) / float(bays)), a.lerp(c, float(k + 1) / float(bays)), sh, levels,
					ur if flip else ul, ul if flip else ur, row - iv, row * 0.5, iv, want)
		else:
			# u grows to the viewer's right; on a flipped ring that is against a -> c, so u runs down along the ring and
			# each corner still meets the next edge at the same u (one seam per ring, where it closes)
			var u1: float = u_side - len / tile_w if flip else u_side + len / tile_w
			_shop_storeys(b, a, c, sh, levels, u_side, u1, 1.0 - iv, 1.0 - row * 0.5, row + iv, want)
			u_side = u1


## One wall strip p0 -> p1 of a shophouse, storey by storey: the ground storey v v_bottom (pavement) -> v_mid, every
## upper storey v_mid -> v_top; u ua at p0, uc at p1.
static func _shop_storeys(b: Batch, p0: Vector2, p1: Vector2, sh: float, levels: int, ua: float, uc: float, v_bottom: float, v_mid: float, v_top: float, want: Vector3) -> void:
	for k: int in range(levels):
		var y0: float = sh * float(k)
		var y1: float = sh * float(k + 1)
		var vg: float = v_bottom if k == 0 else v_mid
		var vt: float = v_mid if k == 0 else v_top
		_quad(b, Vector3(p0.x, y0, p0.y), Vector3(p1.x, y0, p1.y), Vector3(p1.x, y1, p1.y), Vector3(p0.x, y1, p0.y), Vector2(ua, vg), Vector2(uc, vg), Vector2(uc, vt), Vector2(ua, vt), want)


## True when a carriageway lies within SHOP_FRONT_REACH_M along the outward normal of the edge a -> c (probes at the
## middle, and at a fifth and four fifths of edges of 8 m or more). Edges under SHOP_FRONT_MIN_M are sides. Without a
## road index (a building built outside build_region before any region) every edge is a front.
static func _is_front_edge(a: Vector2, c: Vector2, outward: Vector2, len: float) -> bool:
	if _carriageways.is_empty():
		return true
	if len < SHOP_FRONT_MIN_M:
		return false
	var r: float = SHOP_FRONT_REACH_M * 0.25
	var probes := PackedVector2Array()
	for t: float in ([0.5] if len < 8.0 else [0.5, 0.2, 0.8]):
		var p: Vector2 = a.lerp(c, t)
		probes.append(p + outward * r)
		probes.append(p + outward * (SHOP_FRONT_REACH_M - r))
	var lo: Vector2 = probes[0]
	var hi: Vector2 = probes[0]
	for q: Vector2 in probes:
		lo = lo.min(q)
		hi = hi.max(q)
	# one pass over the road-hash cells around the probes (bounding boxes first), not one lookup per probe
	var reach: float = _max_road_w * 0.5 + r
	var c0: Vector2i = _cell(lo - Vector2(reach, reach))
	var c1: Vector2i = _cell(hi + Vector2(reach, reach))
	for gx: int in range(c0.x, c1.x + 1):
		for gy: int in range(c0.y, c1.y + 1):
			var key := Vector2i(gx, gy)
			if not _seg_hash.has(key):
				continue
			for sv: Vector2i in _seg_hash[key]:
				var cw: Array = _carriageways[sv.x]
				var pts: PackedVector2Array = cw[0]
				var s0: Vector2 = pts[sv.y]
				var s1: Vector2 = pts[sv.y + 1]
				var hw: float = float(cw[1]) * 0.5 + r
				if minf(s0.x, s1.x) > hi.x + hw or maxf(s0.x, s1.x) < lo.x - hw or minf(s0.y, s1.y) > hi.y + hw or maxf(s0.y, s1.y) < lo.y - hw:
					continue
				for q: Vector2 in probes:
					if _dist_point_segment(q, s0, s1) <= hw:
						return true
	return false


## Wall quads for one ring: u = u0 .. u0 + edge length / tile_w (restarting per edge) growing to the right as seen
## from outside (signs and windows never read mirrored, whatever the ring winding), v = v_top at y1 .. v_ground at y0.
## Outer rings face away from the ring interior, inner rings (courtyards) face into it.
static func _emit_walls(b: Batch, ring: PackedVector2Array, y0: float, y1: float, tile_w: float, v_ground: float, inward: bool, v_top: float = 0.0, u0: float = 0.0) -> void:
	var sgn: float = 1.0 if _signed_area(ring) > 0.0 else -1.0
	var n: int = ring.size()
	for i: int in range(n):
		var a: Vector2 = ring[i]
		var c: Vector2 = ring[(i + 1) % n]
		var d: Vector2 = c - a
		var len: float = d.length()
		if len < 0.01:
			continue
		var left := Vector2(-d.y, d.x) / len
		var outward: Vector2 = -left * sgn
		if inward:
			outward = -outward
		var want := Vector3(outward.x, 0.0, outward.y)
		# viewer outside looks along -outward: its right hand is (-outward) x up = (outward.z, -outward.x) in the plane
		var ua: float = u0
		var uc: float = u0 + len / tile_w
		if d.dot(Vector2(outward.y, -outward.x)) < 0.0:
			ua = uc
			uc = u0
		if b.uv2_on:
			b.uv2_off = b.uv2_base + Vector2(float((i * 3) % WINDOW_GRID), float((i * 5) % WINDOW_GRID))
		_quad(b, Vector3(a.x, y0, a.y), Vector3(c.x, y0, c.y), Vector3(c.x, y1, c.y), Vector3(a.x, y1, a.y), Vector2(ua, v_ground), Vector2(uc, v_ground), Vector2(uc, v_top), Vector2(ua, v_top), want)


## Parapet ring on the roof edge: outer face, top and inner face, `t` thick and `h` high.
static func _emit_parapet(b: Batch, ring: PackedVector2Array, y: float, h: float, t: float, inward: bool) -> void:
	var n: int = ring.size()
	if n < 3:
		return
	var sgn: float = 1.0 if _signed_area(ring) > 0.0 else -1.0
	# positive-area ring: interior is to the left of travel; the parapet sits on the building-mass side
	# (inside the outer ring, outside a courtyard ring)
	var inset: PackedVector2Array = _offset_ring(ring, t * sgn * (-1.0 if inward else 1.0))
	for i: int in range(n):
		var j: int = (i + 1) % n
		var a: Vector2 = ring[i]
		var c: Vector2 = ring[j]
		var d: Vector2 = c - a
		if d.length() < 0.01:
			continue
		var left := Vector2(-d.y, d.x).normalized()
		var outward: Vector2 = -left * sgn
		if inward:
			outward = -outward
		var want := Vector3(outward.x, 0.0, outward.y)
		var ai: Vector2 = inset[i]
		var ci: Vector2 = inset[j]
		var u1: float = d.length() * 0.25
		_quad(b, Vector3(a.x, y, a.y), Vector3(c.x, y, c.y), Vector3(c.x, y + h, c.y), Vector3(a.x, y + h, a.y), Vector2(0, 1), Vector2(u1, 1), Vector2(u1, 0), Vector2(0, 0), want)
		_quad(b, Vector3(a.x, y + h, a.y), Vector3(c.x, y + h, c.y), Vector3(ci.x, y + h, ci.y), Vector3(ai.x, y + h, ai.y), Vector2(0, 0), Vector2(u1, 0), Vector2(u1, 0.1), Vector2(0, 0.1), Vector3.UP)
		_quad(b, Vector3(ai.x, y, ai.y), Vector3(ci.x, y, ci.y), Vector3(ci.x, y + h, ci.y), Vector3(ai.x, y + h, ai.y), Vector2(0, 1), Vector2(u1, 1), Vector2(u1, 0), Vector2(0, 0), -want)


## Ring offset along the mitred vertex normals (positive = towards the "left" of travel for a positive-area ring).
static func _offset_ring(ring: PackedVector2Array, dist: float) -> PackedVector2Array:
	var n: int = ring.size()
	var out := PackedVector2Array()
	out.resize(n)
	for i: int in range(n):
		var p: Vector2 = ring[i]
		var d_prev: Vector2 = (p - ring[(i - 1 + n) % n]).normalized()
		var d_next: Vector2 = (ring[(i + 1) % n] - p).normalized()
		var d: Vector2 = (d_prev + d_next)
		if d.length_squared() < 1e-6:
			d = d_next
		d = d.normalized()
		var nrm := Vector2(-d.y, d.x)
		var seg_n := Vector2(-d_next.y, d_next.x)
		var scale: float = 1.0 / maxf(0.5, nrm.dot(seg_n))
		out[i] = p + nrm * scale * dist
	return out


# ===========================================================================
# WATER / AREA GEOMETRY
# ===========================================================================

static func _water_polygon(w: Dictionary) -> PackedVector2Array:
	if str(w.get("kind", "area")) == "line":
		var pts: PackedVector2Array = MapData.poly(w.get("points", []))
		if pts.size() < 2:
			return PackedVector2Array()
		var half: float = maxf(1.0, float(w.get("width", 6.0)) * 0.5)
		var polys: Array = Geometry2D.offset_polyline(pts, half, Geometry2D.JOIN_ROUND, Geometry2D.END_SQUARE)
		var best := PackedVector2Array()
		var best_area: float = 0.0
		for p: PackedVector2Array in polys:
			var a: float = _abs_area(p)
			if a > best_area:
				best_area = a
				best = p
		return best
	return _open(MapData.poly(w.get("outer", [])))


## Every water body of the map as a polygon (cached per MapData): the ground and area planes are cut around them.
static func _water_polygons(md: MapData) -> Array:
	if _water_cache_md == md:
		return _water_cache
	_water_cache_md = md
	_water_cache = []
	for w: Dictionary in md.water():
		var p: PackedVector2Array = _water_polygon(w)
		if p.size() >= 3:
			_water_cache.append(p)
	return _water_cache


## Bank walls along a water outline from just above the ground down below the water surface, facing the water.
static func _emit_bank(b: Batch, poly: PackedVector2Array) -> void:
	var ring: PackedVector2Array = _open(poly)
	var n: int = ring.size()
	if n < 3:
		return
	var sgn: float = 1.0 if _signed_area(ring) > 0.0 else -1.0
	var y_top: float = GROUND_Y + 0.02
	var y_bot: float = WATER_Y - 0.2
	var u: float = 0.0
	for i: int in range(n):
		var a: Vector2 = ring[i]
		var c: Vector2 = ring[(i + 1) % n]
		var d: Vector2 = c - a
		var len: float = d.length()
		if len < 0.01:
			continue
		var left := Vector2(-d.y, d.x) / len
		var inward: Vector2 = left * sgn
		var want := Vector3(inward.x, 0.0, inward.y)
		_quad(b, Vector3(a.x, y_bot, a.y), Vector3(c.x, y_bot, c.y), Vector3(c.x, y_top, c.y), Vector3(a.x, y_top, a.y), Vector2(u * 0.25, 1), Vector2((u + len) * 0.25, 1), Vector2((u + len) * 0.25, 0), Vector2(u * 0.25, 0), want)
		u += len


## White strip along a polygon outline (pitch lines, pool kerb).
static func _emit_outline_strip(b: Batch, poly: PackedVector2Array, y: float, w: float) -> void:
	var ring: PackedVector2Array = _open(poly)
	if ring.size() < 3:
		return
	var pts := PackedVector3Array()
	pts.resize(ring.size() + 1)
	for i: int in range(ring.size()):
		pts[i] = Vector3(ring[i].x, y, ring[i].y)
	pts[ring.size()] = pts[0]
	_emit_ribbon(b, pts, w, 0.0, 0.0, 1.0, 1.0)


## Parking bay stripes perpendicular to the longest edge, every 2.5 m, only where fully inside the polygon.
static func _emit_parking_stripes(b: Batch, poly: PackedVector2Array, y: float) -> void:
	var ring: PackedVector2Array = _open(poly)
	var n: int = ring.size()
	if n < 3:
		return
	var best_i: int = 0
	var best_len: float = -1.0
	for i: int in range(n):
		var l: float = ring[i].distance_to(ring[(i + 1) % n])
		if l > best_len:
			best_len = l
			best_i = i
	var a: Vector2 = ring[best_i]
	var d: Vector2 = (ring[(best_i + 1) % n] - a).normalized()
	var nrm := Vector2(-d.y, d.x)
	var c: Vector2 = _centroid(ring)
	if (c - a).dot(nrm) < 0.0:
		nrm = -nrm
	var bay: float = 5.0
	var count: int = int(best_len / 2.5)
	for k: int in range(count + 1):
		var p0: Vector2 = a + d * (float(k) * 2.5) + nrm * 0.4
		var p1: Vector2 = p0 + nrm * bay
		if not Geometry2D.is_point_in_polygon(p0, ring) or not Geometry2D.is_point_in_polygon(p1, ring):
			continue
		var pts := PackedVector3Array([Vector3(p0.x, y, p0.y), Vector3(p1.x, y, p1.y)])
		_emit_ribbon(b, pts, 0.12, 0.0, 0.0, 1.0, 1.0)


# ===========================================================================
# JUNCTION / CARRIAGEWAY INDEX
# ===========================================================================

## Spatial hash of every carriageway segment of the map plus the junction discs (kerb-free zones), and of every
## footway / steps / path (lanes == 0, as _build_roads draws them) with its drawn width.
static func _prepare_road_index(md: MapData) -> void:
	if _hash_md == md:
		return
	_hash_md = md
	_seg_hash = {}
	_carriageways = []
	_cway_ids = []
	_cway_bridge = []
	_discs = []
	_disc_hash = {}
	_max_disc_r = 0.0
	_max_road_w = 0.0
	_footways = []
	_foot_hash = {}
	_max_foot_w = 0.0
	for r: Dictionary in md.roads():
		if int(r.get("lanes", 2)) <= 0:
			var fpts: PackedVector2Array = MapData.poly(r.get("points", []))
			if fpts.size() >= 2:
				var fi: int = _footways.size()
				var fw: float = footway_width(float(r.get("width", 6.0)))
				_footways.append([fpts, fw])
				_max_foot_w = maxf(_max_foot_w, fw)
				for si: int in range(fpts.size() - 1):
					for cell: Vector2i in _cells_of_box(_seg_box(fpts[si], fpts[si + 1]), 0.0):
						if not _foot_hash.has(cell):
							_foot_hash[cell] = []
						(_foot_hash[cell] as Array).append(Vector2i(fi, si))
		if int(r.get("lanes", 0)) <= 0:
			continue
		var pts: PackedVector2Array = MapData.poly(r.get("points", []))
		if pts.size() < 2:
			continue
		var ci: int = _carriageways.size()
		_carriageways.append([pts, float(r.get("width", 6.0))])
		_cway_ids.append(int(r.get("id", 0)))
		_cway_bridge.append(bool(r.get("bridge", false)))
		_max_road_w = maxf(_max_road_w, float(r.get("width", 6.0)))
		for si: int in range(pts.size() - 1):
			for cell: Vector2i in _cells_of_box(_seg_box(pts[si], pts[si + 1]), 0.0):
				if not _seg_hash.has(cell):
					_seg_hash[cell] = []
				(_seg_hash[cell] as Array).append(Vector2i(ci, si))
	for ci: int in range(_carriageways.size()):
		var pts: PackedVector2Array = _carriageways[ci][0]
		var w: float = _carriageways[ci][1]
		var last: int = pts.size() - 1
		for k: int in range(pts.size()):
			var p: Vector2 = pts[k]
			var touching: Dictionary = {}
			for sv: Vector2i in _segments_near(p):
				if sv.x == ci:
					continue
				var op: PackedVector2Array = _carriageways[sv.x][0]
				if _dist_point_segment(p, op[sv.y], op[sv.y + 1]) <= 0.6:
					touching[sv.x] = true
			if touching.is_empty():
				continue
			var is_end: bool = (k == 0 or k == last)
			if is_end and touching.size() == 1 and _is_continuation(pts, k, w, int(touching.keys()[0])):
				continue
			var max_w: float = 0.0
			for oc: int in touching.keys():
				max_w = maxf(max_w, float(_carriageways[oc][1]))
			var rad: float = sqrt((w * 0.5) * (w * 0.5) + (max_w * 0.5) * (max_w * 0.5)) + KERB_W + 0.6
			_discs.append([p, rad])
			_max_disc_r = maxf(_max_disc_r, rad)
	for di: int in range(_discs.size()):
		var cell: Vector2i = _cell(_discs[di][0])
		if not _disc_hash.has(cell):
			_disc_hash[cell] = []
		(_disc_hash[cell] as Array).append(di)


## True when way `pts` ends at vertex k where carriageway `oc` of the same width continues it almost straight
## (the same street split into OSM ways): no junction disc there, the kerbs simply continue.
static func _is_continuation(pts: PackedVector2Array, k: int, w: float, oc: int) -> bool:
	var op: PackedVector2Array = _carriageways[oc][0]
	var ow: float = _carriageways[oc][1]
	if absf(ow - w) > 0.1 or op.size() < 2:
		return false
	var p: Vector2 = pts[k]
	var last: int = pts.size() - 1
	var o_end: int = -1
	if op[0].distance_to(p) <= 0.6:
		o_end = 0
	elif op[op.size() - 1].distance_to(p) <= 0.6:
		o_end = op.size() - 1
	if o_end < 0:
		return false
	var in_dir: Vector2 = (pts[last] - pts[last - 1]).normalized() if k == last else (pts[0] - pts[1]).normalized()
	var out_dir: Vector2 = (op[1] - op[0]).normalized() if o_end == 0 else (op[o_end - 1] - op[o_end]).normalized()
	return in_dir.dot(out_dir) > cos(deg_to_rad(25.0))


static func _cell(p: Vector2) -> Vector2i:
	return Vector2i(int(floor(p.x / HASH_CELL)), int(floor(p.y / HASH_CELL)))


static func _seg_box(a: Vector2, b: Vector2) -> Rect2:
	return Rect2(Vector2(minf(a.x, b.x), minf(a.y, b.y)), Vector2(absf(a.x - b.x), absf(a.y - b.y)))


static func _cells_of_box(box: Rect2, grow: float) -> Array:
	var c0: Vector2i = _cell(box.position - Vector2(grow, grow))
	var c1: Vector2i = _cell(box.end + Vector2(grow, grow))
	var out: Array = []
	for cx: int in range(c0.x, c1.x + 1):
		for cy: int in range(c0.y, c1.y + 1):
			out.append(Vector2i(cx, cy))
	return out


static func _segments_near(p: Vector2) -> Array:
	var c: Vector2i = _cell(p)
	var out: Array = []
	for dx: int in [-1, 0, 1]:
		for dy: int in [-1, 0, 1]:
			var key := Vector2i(c.x + dx, c.y + dy)
			if _seg_hash.has(key):
				out.append_array(_seg_hash[key])
	return out


## True when `p` lies on a carriageway ribbon (distance to the centreline <= width / 2 + margin).
static func _near_carriageway(p: Vector2, margin: float) -> bool:
	for sv: Vector2i in _segments_near(p):
		var cw: Array = _carriageways[sv.x]
		var pts: PackedVector2Array = cw[0]
		if _dist_point_segment(p, pts[sv.y], pts[sv.y + 1]) <= float(cw[1]) * 0.5 + margin:
			return true
	return false


## True when a carriageway of a named road other than `own_name` reaches the junction disc (dc, dr).
static func _disc_meets_named(md: MapData, dc: Vector2, dr: float, own_name: String) -> bool:
	if _names_md != md:
		_names_by_id = {}
		for r: Dictionary in md.roads():
			_names_by_id[int(r.get("id", 0))] = str(r.get("name", ""))
		_names_md = md
	for sv: Vector2i in _segments_near(dc):
		var nm: String = _names_by_id.get(int(_cway_ids[sv.x]), "")
		if nm == "" or nm == own_name:
			continue
		var cw: Array = _carriageways[sv.x]
		var pts: PackedVector2Array = cw[0]
		if _dist_point_segment(dc, pts[sv.y], pts[sv.y + 1]) <= maxf(dr, float(cw[1]) * 0.5 + 0.6):
			return true
	return false


## True when `p` lies within `margin` of the edge of a carriageway that is not a bridge deck (or inside one).
static func _near_ground_carriageway(p: Vector2, margin: float) -> bool:
	for sv: Vector2i in _segments_near(p):
		if bool(_cway_bridge[sv.x]):
			continue
		var cw: Array = _carriageways[sv.x]
		var pts: PackedVector2Array = cw[0]
		if _dist_point_segment(p, pts[sv.y], pts[sv.y + 1]) <= float(cw[1]) * 0.5 + margin:
			return true
	return false


## Parameter intervals [t0, t1] of segment a->b that lie OUTSIDE every junction disc.
static func _free_runs(a: Vector2, b: Vector2) -> Array:
	var d: Vector2 = b - a
	var len2: float = d.length_squared()
	if len2 < 1e-6:
		return []
	if _discs.is_empty():
		return [[0.0, 1.0]]
	var ivs: Array = []
	for cell: Vector2i in _cells_of_box(_seg_box(a, b), _max_disc_r):
		if not _disc_hash.has(cell):
			continue
		for di: int in _disc_hash[cell]:
			var c: Vector2 = _discs[di][0]
			var r: float = _discs[di][1]
			var f: Vector2 = a - c
			var bq: float = 2.0 * d.dot(f)
			var cq: float = f.length_squared() - r * r
			var disc: float = bq * bq - 4.0 * len2 * cq
			if disc <= 0.0:
				continue
			var sq: float = sqrt(disc)
			var t0: float = (-bq - sq) / (2.0 * len2)
			var t1: float = (-bq + sq) / (2.0 * len2)
			if t1 <= 0.0 or t0 >= 1.0:
				continue
			ivs.append([maxf(0.0, t0), minf(1.0, t1)])
	if ivs.is_empty():
		return [[0.0, 1.0]]
	ivs.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var runs: Array = []
	var cur: float = 0.0
	for iv: Array in ivs:
		if iv[0] > cur + 0.001:
			runs.append([cur, iv[0]])
		cur = maxf(cur, iv[1])
	if cur < 0.999:
		runs.append([cur, 1.0])
	return runs


static func _dist_point_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var l2: float = ab.length_squared()
	if l2 < 1e-9:
		return p.distance_to(a)
	var t: float = clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)


# ===========================================================================
# POLYGON HELPERS
# ===========================================================================

## Subtracts every cutter polygon from the pieces; a cutter fully inside a piece (which would leave a hole) is
## handled by splitting the piece along the vertical line through the cutter's bbox centre first, so every
## result is a simple polygon that Geometry2D.triangulate_polygon accepts.
static func _subtract(pieces: Array, cutters: Array) -> Array:
	var cur: Array = pieces.duplicate()
	for cutter: PackedVector2Array in cutters:
		if cutter.size() < 3:
			continue
		var cb: Rect2 = _bbox(cutter)
		var next: Array = []
		for piece: PackedVector2Array in cur:
			if piece.size() < 3:
				continue
			var pb: Rect2 = _bbox(piece)
			if not pb.intersects(cb):
				next.append(piece)
				continue
			var res: Array = Geometry2D.clip_polygons(piece, cutter)
			if res.is_empty():
				continue
			if _has_hole(res):
				var cx: float = cb.position.x + cb.size.x * 0.5
				var gb: Rect2 = pb.grow(10.0)
				for half: PackedVector2Array in [_rect_poly(gb.position.x, gb.position.y, cx, gb.end.y), _rect_poly(cx, gb.position.y, gb.end.x, gb.end.y)]:
					for part: PackedVector2Array in Geometry2D.intersect_polygons(piece, half):
						for r: PackedVector2Array in Geometry2D.clip_polygons(part, cutter):
							if r.size() >= 3:
								next.append(r)
			else:
				for r: PackedVector2Array in res:
					if r.size() >= 3:
						next.append(r)
		cur = next
	return cur


static func _has_hole(polys: Array) -> bool:
	for i: int in range(polys.size()):
		if _is_hole_of_any(polys[i], polys):
			return true
	return false


static func _is_hole_of_any(p: PackedVector2Array, polys: Array) -> bool:
	if p.size() < 1:
		return false
	for q: PackedVector2Array in polys:
		if q == p or q.size() < 3:
			continue
		if Geometry2D.is_point_in_polygon(p[0], q):
			return true
	return false


static func _rect_poly(x0: float, y0: float, x1: float, y1: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)])


static func _disc_poly(c: Vector2, r: float, segments: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(segments)
	for i: int in range(segments):
		var a: float = float(i) / float(segments) * TAU
		out[i] = c + Vector2(cos(a), sin(a)) * r
	return out


static func _triangulate(poly: PackedVector2Array) -> PackedInt32Array:
	var idx: PackedInt32Array = Geometry2D.triangulate_polygon(poly)
	if idx.is_empty() and poly.size() >= 3:
		var d: PackedInt32Array = Geometry2D.triangulate_delaunay(poly)
		for k: int in range(0, d.size(), 3):
			var c: Vector2 = (poly[d[k]] + poly[d[k + 1]] + poly[d[k + 2]]) / 3.0
			if Geometry2D.is_point_in_polygon(c, poly):
				idx.append(d[k])
				idx.append(d[k + 1])
				idx.append(d[k + 2])
	return idx


## Triangulated horizontal polygon at height y with world-space UVs (uv = xz * uv_scale).
static func _emit_polygon(b: Batch, poly: PackedVector2Array, y: float, want: Vector3, uv_scale: float) -> void:
	var p: PackedVector2Array = _open(poly)
	if p.size() < 3:
		return
	var idx: PackedInt32Array = _triangulate(p)
	for k: int in range(0, idx.size(), 3):
		var a: Vector2 = p[idx[k]]
		var c: Vector2 = p[idx[k + 1]]
		var d: Vector2 = p[idx[k + 2]]
		_tri(b, Vector3(a.x, y, a.y), Vector3(c.x, y, c.y), Vector3(d.x, y, d.y), a * uv_scale, c * uv_scale, d * uv_scale, want)


static func _emit_box(b: Batch, centre: Vector3, size: Vector3) -> void:
	var h: Vector3 = size * 0.5
	var x0: float = centre.x - h.x
	var x1: float = centre.x + h.x
	var y0: float = centre.y - h.y
	var y1: float = centre.y + h.y
	var z0: float = centre.z - h.z
	var z1: float = centre.z + h.z
	var uv: Array = [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
	_quad(b, Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x0, y1, z1), uv[0], uv[1], uv[2], uv[3], Vector3.UP)
	_quad(b, Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x0, y0, z1), uv[0], uv[1], uv[2], uv[3], Vector3.DOWN)
	_quad(b, Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1), uv[0], uv[1], uv[2], uv[3], Vector3.BACK)
	_quad(b, Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x0, y1, z0), uv[0], uv[1], uv[2], uv[3], Vector3.FORWARD)
	_quad(b, Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), uv[0], uv[1], uv[2], uv[3], Vector3.RIGHT)
	_quad(b, Vector3(x0, y0, z0), Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x0, y1, z0), uv[0], uv[1], uv[2], uv[3], Vector3.LEFT)


## Quad a-b-c-d as two triangles wound so that the face normal points along `want`.
static func _quad(b: Batch, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, uv0: Vector2, uv1: Vector2, uv2: Vector2, uv3: Vector2, want: Vector3) -> void:
	_tri(b, p0, p1, p2, uv0, uv1, uv2, want)
	_tri(b, p0, p2, p3, uv0, uv2, uv3, want)


## One triangle whose front side faces `want`. Godot front faces wind CLOCKWISE as seen from the front
## (ArrayMesh docs), i.e. (b - a) x (c - a) points AWAY from the viewer, so the order is flipped when that
## cross product has a positive dot with `want`. The shading normal is the face normal along `want`.
static func _tri(b: Batch, p0: Vector3, p1: Vector3, p2: Vector3, uv0: Vector2, uv1: Vector2, uv2: Vector2, want: Vector3) -> void:
	var nrm: Vector3 = (p1 - p0).cross(p2 - p0)
	var l2: float = nrm.length_squared()
	if l2 < 1e-10:
		return
	var st: SurfaceTool = b.st
	var g: bool = b.uv2_on
	var inv: float = 1.0 / float(WINDOW_GRID)
	if b.col_on:
		st.set_color(b.col)
	if nrm.dot(want) > 0.0:
		st.set_normal(nrm / sqrt(l2))
		st.set_uv(uv0)
		if g:
			st.set_uv2((uv0 + b.uv2_off) * inv)
		st.add_vertex(p0)
		st.set_uv(uv2)
		if g:
			st.set_uv2((uv2 + b.uv2_off) * inv)
		st.add_vertex(p2)
		st.set_uv(uv1)
		if g:
			st.set_uv2((uv1 + b.uv2_off) * inv)
		st.add_vertex(p1)
	else:
		st.set_normal(-nrm / sqrt(l2))
		st.set_uv(uv0)
		if g:
			st.set_uv2((uv0 + b.uv2_off) * inv)
		st.add_vertex(p0)
		st.set_uv(uv1)
		if g:
			st.set_uv2((uv1 + b.uv2_off) * inv)
		st.add_vertex(p1)
		st.set_uv(uv2)
		if g:
			st.set_uv2((uv2 + b.uv2_off) * inv)
		st.add_vertex(p2)
	b.n += 3


## Like _tri() (front side towards `want`, clockwise winding) but with per-vertex shading normals (smooth drums).
static func _tri_smooth(b: Batch, p0: Vector3, p1: Vector3, p2: Vector3, n0: Vector3, n1: Vector3, n2: Vector3, want: Vector3) -> void:
	var nrm: Vector3 = (p1 - p0).cross(p2 - p0)
	if nrm.length_squared() < 1e-10:
		return
	var verts: Array = [[p0, n0], [p2, n2], [p1, n1]] if nrm.dot(want) > 0.0 else [[p0, n0], [p1, n1], [p2, n2]]
	for v: Array in verts:
		b.st.set_normal(v[1])
		b.st.set_uv(Vector2.ZERO)
		b.st.add_vertex(v[0])
	b.n += 3



static func _commit(b: Batch, mat: Material, name: String) -> MeshInstance3D:
	if b.n == 0:
		return null
	var mesh: ArrayMesh = b.st.commit()
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.name = name
	return mi


static func _add_trimesh_collider(mi: MeshInstance3D) -> void:
	if mi.mesh == null:
		return
	var shape: ConcavePolygonShape3D = mi.mesh.create_trimesh_shape()
	if shape == null:
		return
	var sb := StaticBody3D.new()
	sb.name = "Col"
	var cs := CollisionShape3D.new()
	cs.shape = shape
	sb.add_child(cs)
	mi.add_child(sb)


static func _resample(pts: PackedVector2Array, max_seg: float) -> PackedVector2Array:
	if max_seg <= 0.0 or pts.size() < 2:
		return pts
	var out := PackedVector2Array()
	out.append(pts[0])
	for i: int in range(1, pts.size()):
		var a: Vector2 = pts[i - 1]
		var c: Vector2 = pts[i]
		var n: int = maxi(1, ceili(a.distance_to(c) / max_seg))
		for k: int in range(1, n + 1):
			out.append(a.lerp(c, float(k) / float(n)))
	return out


## Drops the repeated closing point of a closed ring.
static func _open(poly: PackedVector2Array) -> PackedVector2Array:
	if poly.size() >= 2 and poly[0].distance_to(poly[poly.size() - 1]) < 0.01:
		return poly.slice(0, poly.size() - 1)
	return poly


static func _signed_area(ring: PackedVector2Array) -> float:
	var s: float = 0.0
	var n: int = ring.size()
	for i: int in range(n):
		var a: Vector2 = ring[i]
		var c: Vector2 = ring[(i + 1) % n]
		s += a.x * c.y - c.x * a.y
	return s * 0.5


static func _abs_area(ring: PackedVector2Array) -> float:
	return absf(_signed_area(_open(ring)))


static func _centroid(ring: PackedVector2Array) -> Vector2:
	var c := Vector2.ZERO
	if ring.is_empty():
		return c
	for p: Vector2 in ring:
		c += p
	return c / float(ring.size())


## Area centroid of a simple ring (falls back to the vertex average for degenerate rings).
static func _area_centroid(ring: PackedVector2Array) -> Vector2:
	var n: int = ring.size()
	var a2: float = 0.0
	var acc := Vector2.ZERO
	for i: int in range(n):
		var p: Vector2 = ring[i]
		var q: Vector2 = ring[(i + 1) % n]
		var cr: float = p.x * q.y - q.x * p.y
		a2 += cr
		acc += (p + q) * cr
	if absf(a2) < 1e-6:
		return _centroid(ring)
	return acc / (3.0 * a2)


static func _perimeter(ring: PackedVector2Array) -> float:
	var s: float = 0.0
	var n: int = ring.size()
	for i: int in range(n):
		s += ring[i].distance_to(ring[(i + 1) % n])
	return s


static func _bbox(poly: PackedVector2Array) -> Rect2:
	if poly.is_empty():
		return Rect2()
	var r := Rect2(poly[0], Vector2.ZERO)
	for p: Vector2 in poly:
		r = r.expand(p)
	return r


# ===========================================================================
# MATERIALS
# ===========================================================================

static func _plain(color: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	return m


static func _tex_mat(file: String, fallback: Color, triplanar: bool, scale: float, rough: float, normal_file: String = "", normal_scale: float = 0.5) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var t: Texture2D = FPTUCampusBuilder.load_texture(file)
	if t:
		m.albedo_texture = t
		m.uv1_triplanar = triplanar
		m.uv1_scale = Vector3(scale, scale, scale) if triplanar else Vector3.ONE
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if normal_file != "":
			var nt: Texture2D = FPTUCampusBuilder.load_texture(normal_file)
			if nt:
				m.normal_enabled = true
				m.normal_texture = nt
				m.normal_scale = normal_scale
	else:
		m.albedo_color = fallback
	m.roughness = rough
	return m


## Facade material per style (cached): city_<style>_facade.png (+ _n normal map for tower/beverly),
## uv1_scale = (1, 1, 1) because the tile repeats are baked into the wall UVs (see the header).
static func _mat_for_style(style: String) -> StandardMaterial3D:
	if _style_mats.has(style):
		return _style_mats[style]
	var s: String = style if TILE_W.has(style) else "shophouse"
	var fallback: Dictionary = {"tower": Color("#8FBFD6"), "beverly": Color("#F2E8DA"), "mall": Color("#F0A050"), "shophouse": Color("#F6D2A8"), "industrial": Color("#A8D8CC")}
	var m: StandardMaterial3D = _tex_mat("city_%s_facade.png" % s, fallback[s], false, 1.0, 0.45 if s in ["tower", "mall"] else 0.8, "city_%s_facade_n.png" % s if s in NORMAL_MAPPED_STYLES else "", 0.7)
	m.uv1_scale = Vector3.ONE
	m.metallic = 0.05
	if s == "shophouse":
		m.vertex_color_use_as_albedo = true   # the per-building tint (header "SHOPHOUSE ATLAS")
		m.vertex_color_is_srgb = true
		if vice_ground():
			ViceStyle.preload_shutters()   # decoded at build time, not on the first switch to night during play
	m.set_meta("facade_style", s)   # ViceStyle: night window lights find facade materials by this tag, not by the cache
	_style_mats[style] = m
	return m
