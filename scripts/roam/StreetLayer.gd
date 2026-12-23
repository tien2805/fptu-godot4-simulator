# File: res://scripts/roam/StreetLayer.gd
# Wave "phố thật", stream street (spec 14.6 pulled forward; plan docs/superpowers/plans/2026-11-19-rs-street.md): the
# things between the kerb and the walls that say Thủ Đức, for VGP, Nguyễn Xiển and the route BE6 -> FPTU.
# Built once at attach (RoamExtras), nothing ticks:
#   - overhead (above 2.6 m): shop signboards, vertical lightboxes, deep metal / vinyl / cloth awnings, concrete poles
#     with sagging cable bundles, transformers, stencils, banners across the Hẻm mouths, the "Lọ Academy" billboard every
#     600 m of the route, rooftop shade nets near Đường số 12, the NVT junction corners; merged into one mesh per
#     CELL_M cell on the code-drawn sign atlas (generate_street_textures.py), visibility VIS_M;
#   - the Nguyễn Văn Tăng infill strip (SV13.6): shophouse lots in the real gaps of the NVT frontage, MapBuilder's own
#     shophouse facade, one box collider per run;
#   - places: Nguyễn Xiển east stalls, gap fences, the Đường số 12 shed and wall, the Hàng Tre repair shacks and scrub,
#     the Ginza forecourt, the VGP motorbike strips and café sets (PodiumPlan), the Light Park night market (vice_neon);
#   - ground props (motorbikes, café sets, carts, bins, pots, A-boards): one MultiMesh per kind per GROUND_CELL_M cell;
#     the density sets "phố thưa" / "phố đông" only change visible_instance_count (no rebuild, no draw call);
#   - POI signs: an in-scope shop POI gets its name on a board (owns_poi; MapBuilder._build_pois skips its label).
# Night: the atlas material is a ViceStyle soft emitter (street_signs_e.png at ViceStyle.sign_energy), lit at night only.
# Rules: nothing within 45 m of a baked cinematic stage, 8 m of a story anchor, side-activity start or bus stop, 30 m of
# the BE6 spawn; ground props never on a carriageway, in a building or in water; colliders only on carts, bike rows (at
# most MAX_COLLIDERS) and the infill runs. Static only where noted; no autoload names (compiles in --script tests).
# Wave 10 (plan docs/superpowers/plans/2026-11-26-w10-street.md): the scope is every primary, tertiary and residential
# way of the map (WIDE_CLASSES) minus the FPT campus plot (FPTUCampusBuilder's); "hard" discs (the BE6 site disc of
# BE6_CLEAR, home's, and every keepout() disc of KEEPOUT_SCRIPTS) hold no prop, front, collider, overhead triangle or
# label. Seated people (SeatedPeople): one or two on the stools of about a quarter of the café sets and the courier asleep
# on the NX bike, one MultiMesh per look per GROUND_CELL_M cell (base sets first, like the ground props).
class_name StreetLayer
extends Node3D

const ATLAS: String = "street_signs.png"
const ATLAS_E: String = "street_signs_e.png"
const ATLAS_PX: Vector2 = Vector2(2048.0, 1280.0)
const CELL_M: float = 128.0
const GROUND_CELL_M: float = 160.0
const VIS_M: float = 300.0
const VIS_MARGIN: float = 30.0
## Main-thread work per frame of the sliced commit (attach); a step that starts under it may run past it.
const COMMIT_SLICE_MS: float = 5.0
## No gap fence within this of the VGP gate landmark (its forecourt).
const GATE_FENCE_CLEAR: float = 60.0
const GROUND_VIS_M: float = 220.0
const INFILL_VIS_M: float = 300.0
const LABEL_VIS_M: float = 70.0
const HASH_M: float = 32.0
const ROUTE_REACH: float = 30.0
const NX_REACH: float = 30.0
const VGP_REACH: float = 40.0
const VIN_MARGIN: float = 40.0
const FRONT_REACH: float = 30.0
const FRONT_MIN_M: float = 2.5
const FRONT_PARALLEL: float = 0.88
const BAY_M: float = 4.0
const KERB_W: float = 0.3
## An msft front whose wall would have to move back further than this to clear a footway is not dressed.
const MSFT_SHIFT_MAX: float = 2.0
const MSFT_CLEAR: float = 1.0          # MapBuilder clips msft footprints KERB_W + MSFT_ROAD_CLEAR off the carriageway
const CINE_CLEAR: float = 45.0
const ANCHOR_CLEAR: float = 8.0
const SPAWN_CLEAR: float = 30.0
const BE6_CLEAR: float = 60.0          # Wave 10: the BE6 site disc around BE6Site.center() is home's (a hard disc)
## Wave 10: every way of these classes is in scope, WIDE_REACH either side (the campus ring roads, the corridor side
## streets, Phước Thiện, D1, the Vinhomes internal roads).
const WIDE_CLASSES: Array[String] = ["primary", "primary_link", "tertiary", "tertiary_link", "residential", "living_street"]
const WIDE_REACH: float = 30.0
## Wave 10 contract: each of these provides `static func keepout(m: MapData) -> Array` of [Vector2 centre, float radius];
## the ones that exist are hard discs (keepouts()).
const KEEPOUT_SCRIPTS: Array[String] = ["res://scripts/home/BE6Home.gd", "res://scripts/roam/HideSpots.gd",
	"res://scripts/roam/RoamEvents.gd", "res://scripts/mischief/GagProps.gd",
	"res://scripts/roam/PhotoSpots.gd", "res://scripts/shops/ShopHost.gd"]   # Wave 11: move's and shops2's, once they have keepout()
## FreeRoam.SKIP_BUILDING_IDS (FPTUCampusBuilder builds its own there): never a front on them.
const SKIP_BUILDING_IDS: Array = [13698121, 605379726, 605379727, 605379728]
const MAX_COLLIDERS: int = 80
const PROP_KINDS: Array[String] = ["bike", "set", "stool", "cart", "bin", "pot", "aboard", "box", "tyres"]
## Wave 10 (plan task 7): the ground kinds a fight can end on, by the kind finisher_spots() reports.
const FINISHER_KINDS: Dictionary = {"bin": "bin", "cart": "cart", "stool": "stools", "set": "stools", "bike": "bike"}
## A nose-in motorbike's footprint radius (1.9 m long): its tail must stay off the carriageway.
const BIKE_R: float = 0.95
## A bike row's collider splits where two parked bikes are this far apart or more (two empty 0.8 m slots; one empty
## slot leaves a 0.9 m hole nobody walks through, and one box per bike would spend the collider budget).
const BIKE_GAP_M: float = 2.0
## Every collider footprint point stays this far off every carriageway.
const COL_ROAD_M: float = 0.3
const POI_FRONT_M: float = 25.0
## owns_poi's clearance from a baked cinematic stage (CINE_CLEAR + POI_FRONT_M + 3 m).
const POI_CINE_M: float = CINE_CLEAR + POI_FRONT_M + 3.0
## A post-mounted POI board (no front within POI_FRONT_M) searches this far from the POI point for clear ground.
const POI_POST_SEARCH_M: float = 15.0
## The density sets (the LookSwitch row "street", registered by register_look_row, shows "phố đông" / "phố thưa"): id -> name.
const DENSITY_SETS: Dictionary = {"đông": "đủ quán xá", "thưa": "bớt quán xá"}
const DENSITY_ORDER: Array[String] = ["đông", "thưa"]
const DENSITY_DEFAULT: String = "đông"
const BASE_SHARE: float = 0.6
const BULB_K: float = 1.25             # the market bulbs' energy per sign energy (2.0 at night set B, 1.6)
const SHOP_KINDS: Array[String] = ["cafe", "restaurant", "food_court", "convenience", "supermarket", "pharmacy",
	"hairdresser", "bank", "post_office", "furniture", "curtain", "interior_decoration", "bed", "rice", "car_repair",
	"hardware", "seafood", "bakery", "books", "garden_centre"]
const NX_NAME: String = "Nguyễn Xiển"
const NVT_NAME: String = "Nguyễn Văn Tăng"
const SO12_ID: int = 561802037
const HANG_TRE_ID: int = 32576616
const NX_BRIDGE_Z: float = 134.0       # Nguyễn Xiển north of the Rạch Hầm bridge: z below this
## The NX east stalls north of the bridge run from here (map z) to the bridge gap.
const NX_EAST_NORTH_Z: float = -150.0
const SO12_CORNER: Vector2 = Vector2(841.0, -376.0)
const NET_REACH: float = 220.0
const INFILL_ID0: int = 8000000000

# atlas swatches (generate_street_textures.py SWATCHES, 32 px cells at x 1536 + i * 32, y 896)
const SW_WHITE: int = 0
const SW_LGREY: int = 1
const SW_DGREY: int = 2
const SW_BLACK: int = 3
const SW_RED: int = 4
const SW_YELLOW: int = 5
const SW_BLUE: int = 6
const SW_BROWN: int = 7
const SW_PINK: int = 8
const SW_ORANGE: int = 9
const SW_GREEN: int = 10
const SW_CREAM: int = 11
const SW_RUST: int = 12
const SW_BLUEGREEN: int = 13
const SW_LBLUE: int = 14
const SW_MINT: int = 15
const CORR_BLUEGREEN: int = 0
const CORR_GREEN: int = 1
const CORR_RUST: int = 2
const CORR_BLUE: int = 3
const LIGHTBOXES: int = 32
const BOARDS: int = 32

## Sign words: [board cell, parody board cell (-1 none), weight, lightbox cell] (generate_street_textures.py BOARD,
## LIGHTBOX). Nguyễn Xiển "home and car" weights of the brief (SV7.2).
const WORDS_NX: Array = [[0, 11, 15, 7], [1, -1, 10, 8], [2, 12, 12, 5], [3, 13, 8, 6], [4, 14, 10, 9], [5, -1, 12, 0],
	[6, 15, 8, 10], [7, 16, 8, 11], [8, 17, 7, 4], [9, 18, 5, 12], [10, 19, 5, 13], [31, -1, 4, 31]]
## Nguyễn Văn Tăng and the lanes: everyday shops, food and drinks first (SV13.6).
const WORDS_NVT: Array = [[5, -1, 10, 0], [20, -1, 8, 2], [21, -1, 8, 3], [22, -1, 7, 1], [23, -1, 6, 14], [28, -1, 5, 16],
	[29, -1, 5, 15], [2, 12, 8, 5], [3, 13, 4, 6], [10, 19, 7, 13], [8, 17, 5, 4], [7, 16, 5, 11], [24, -1, 5, 27],
	[25, -1, 3, 28], [26, -1, 4, 29], [27, -1, 4, 17], [0, 11, 4, 7], [4, 14, 4, 9], [9, 18, 3, 12], [31, -1, 3, 31],
	[6, 15, 3, 10], [1, -1, 3, 8]]
## VGP shophouses: drinks, minimarts, services.
const WORDS_VGP: Array = [[20, -1, 10, 2], [21, -1, 10, 3], [30, -1, 8, 26], [26, -1, 5, 29], [24, -1, 5, 27],
	[27, -1, 4, 17], [8, 17, 5, 4], [22, -1, 5, 1], [23, -1, 5, 14], [7, 16, 4, 11], [28, -1, 3, 16], [29, -1, 3, 15]]

## The density set in use (DENSITY_SETS key); LookSwitch keeps it in user://look.cfg.
static var density_set: String = DENSITY_DEFAULT
static var _live: Array = []                  # WeakRef of every built layer (set_density reaches them)
static var _atlas_mat: StandardMaterial3D = null
static var _prop_mat: StandardMaterial3D = null
static var _bulb_mat: StandardMaterial3D = null
static var _prop_meshes: Dictionary = {}
static var _prop_boxes: Dictionary = {}       # kind -> AABB of its prop mesh (filled on the main thread)
static var _tex_task: int = -1
static var _tex_imgs: Array = [null, null]
## Bytes of the two atlas images as uploaded (S3TC or the RGBA8 fallback, with mipmaps): the texture memory of the layer.
static var _atlas_bytes: int = 0
# scope caches (per MapData)
static var _scope_md: MapData = null
static var _vin_c: Vector2 = Vector2.ZERO
static var _vin_r: float = 0.0
static var _scope_idx: SegIndex = null
static var _cine_pts: PackedVector2Array = PackedVector2Array()
static var _plot: PackedVector2Array = PackedVector2Array()   # the FPT campus plot (out of scope)
static var _plot_bb: Rect2 = Rect2()
static var _hard_s: Array = []                # the BE6 disc + keepouts() of _scope_md (owns_poi's view)

var md: MapData = null
var build_ms: float = 0.0
## Main-thread milliseconds (preparation + commit); the rest ran on a worker thread under attach.
var main_ms: float = 0.0
var _t0: int = 0
var _task: int = -1
## Wave 10 (plan task 9): set when the layer is freed while its worker still builds (PREDELETE); the worker stops at its
## next phase, building, front, street or cell, so the wait in PREDELETE is a few ms instead of the rest of the build.
var _abort: bool = false
## How long the last PREDELETE waited for its worker, in ms (-1 until one waited; test hook).
static var predelete_wait_ms: float = -1.0
var _built: bool = false
var _market_geo: Array = []
var _fence_avoid: Array = []                  # [[centre, radius]] the gap fences keep out of
var _labels: Array = []
var _steps: Array = []                        # the commit steps [distance, Callable] (see _commit_steps)
var _step_i: int = 0
var _commit_frames: int = 0
var _commit_worst: float = 0.0
var _overhead: Node3D = null
var _infill: Node3D = null
var _ground_holder: Node3D = null
## Counts for the report and the test: fronts, boards, lightboxes, awnings, poles, spans, lots, sets, bikes, colliders...
var stats: Dictionary = {}
## Every ground prop placed: [Vector2 map point, String kind, float radius, int own building id] (the test checks them).
var placed: Array = []
## [MultiMeshInstance3D, int base count] of every ground MultiMesh (the density sets).
var density_nodes: Array = []
## Wave 10: [MultiMeshInstance3D, int base count] of the seated people, one per look per cell (the density sets).
var sit_nodes: Array = []
var market: Node3D = null
var market_extra: Node3D = null

var _streets: Array = []                      # Dictionary per carriageway in scope (see _prep_streets)
var _street_idx: SegIndex = null
var _bld: BldIndex = null
var _keep: DiscIndex = null
var _areas: BldIndex = null
var _fronts: Array = []
var _occ: Dictionary = {}                     # "street:side" -> PackedByteArray (1 m bins along the street)
var _geo: Dictionary = {}                     # Vector2i cell -> Geo (atlas)
var _ground: Dictionary = {}                  # "kind|cx|cz" -> [Array xforms, Array colours, Array extra xf, Array extra col]
var _sit: Dictionary = {}                     # Wave 10: "cx|cz" -> [[SeatedPeople look, Transform3D, bool base]]
var _cols: Array = []                         # [Transform3D, Vector3 size, float priority]
var _infill_cols: Array = []
var _infill_batches: Dictionary = {}          # Vector2i cell -> [walls, roof, parapet] MapBuilder.Batch
var _infill_n: int = 0
var _route_idx: SegIndex = null
var _bld_by_id: Dictionary = {}
var _s_idx: SegIndex = null                   # snapshot of the scope caches for the worker (see _prep_main)
var _s_vin_c: Vector2 = Vector2.ZERO
var _s_vin_r: float = 0.0
var _s_cine: PackedVector2Array = PackedVector2Array()
var _bld_scoped: Dictionary = {}              # id -> true: a building with a point in scope (it gets fronts)
var _s_plot: PackedVector2Array = PackedVector2Array()
var _s_plot_bb: Rect2 = Rect2()
var _hard: Array = []                         # [Vector2 centre, float radius]: the hard discs of this build
var _resv: DiscIndex = null                   # Wave 10: the Street View items' own ground (only ground props keep off)
var _banhmi: Array = []                       # [p, d, nrm] of the NX east bánh mì cart (the side carts stand by it)
## Wave 10, the SV13.6 / 13.8 items built: [String kind, Vector2 map point] (kind coconut, shed, tree, hotpot, gate).
var sv_items: Array = []
                   # [Vector3 pos, Basis, float w, float h, String text]


# ======================================================================================================================
# PUBLIC API
# ======================================================================================================================

## RoamExtras: builds the layer for the roam's map (both free roam and the story: it is scenery). Never null.
static func attach(roam: Node3D) -> Node:
	var m: MapData = roam.get("md") as MapData if roam != null else null
	if m == null:
		m = MapData.load_default()
	if m == null:
		return null
	var extra: Array = []
	var sr: Variant = roam.get("story_roam") if roam != null else null
	if sr is Object and is_instance_valid(sr):
		var anchors: Variant = (sr as Object).get("anchors")
		if anchors is Dictionary:
			for a: Variant in (anchors as Dictionary).values():
				if a is Dictionary and (a as Dictionary).get("pos") is Vector3:
					var p: Vector3 = (a as Dictionary)["pos"]
					extra.append([Vector2(p.x, p.z), ANCHOR_CLEAR])
	if ResourceLoader.exists("res://scripts/city/Landmarks.gd"):   # phố thật landmarks: infill lots and props stay off them
		extra.append_array((load("res://scripts/city/Landmarks.gd") as Script).call("keepout", m))
	register_look_row()
	LookSwitch.ensure_loaded()   # the saved density set
	var s := StreetLayer.new()
	s.name = "StreetLayer"
	s.md = m
	s._t0 = Time.get_ticks_usec()
	_start_texture_load()
	s._prep_main(extra, keepouts(m))
	s.main_ms = float(Time.get_ticks_usec() - s._t0) / 1000.0
	s._task = WorkerThreadPool.add_task(s._build_data.bind(true))
	return s


## Builds the whole layer for `m` (no scene tree needed; the test calls it headless). `extra_keep`: more
## [Vector2 centre, float radius] discs to keep clear (the story anchors); `hard_keep`: more hard discs (attach passes
## keepouts(m)), on top of the BE6 site disc.
static func build(m: MapData, extra_keep: Array = [], hard_keep: Array = []) -> StreetLayer:
	register_look_row()
	var s := StreetLayer.new()
	s.name = "StreetLayer"
	s.md = m
	s._t0 = Time.get_ticks_usec()
	_start_texture_load()
	s._prep_main(extra_keep, hard_keep)
	s._build_data(false)
	s._finish_build()
	return s


## True once the layer's nodes exist (attach builds its data on a worker thread and commits on the main thread).
func is_built() -> bool:
	return _built


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _task >= 0:
		var tw: int = Time.get_ticks_usec()
		_abort = true
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		predelete_wait_ms = float(Time.get_ticks_usec() - tw) / 1000.0


## True when the map-plane point is in the street layer's scope: the vinhomes disc (+ VIN_MARGIN), within VGP_REACH of a
## skinned VGP building, ROUTE_REACH of the route, NX_REACH of a Nguyễn Xiển way or (Wave 10) WIDE_REACH of any way of
## WIDE_CLASSES; never inside the FPT campus plot.
static func in_scope(p: Vector2, m: MapData = null) -> bool:
	_prep_scope(m)
	if _scope_md == null:
		return false
	if _plot_bb.has_point(p) and Geometry2D.is_point_in_polygon(p, _plot):
		return false
	if p.distance_to(_vin_c) <= _vin_r:
		return true
	return _scope_idx.within(p)


## in_scope on the snapshot (worker side; never prepares).
func _scoped(p: Vector2) -> bool:
	if _in_plot(p):
		return false
	return p.distance_to(_s_vin_c) <= _s_vin_r or _s_idx.within(p)


## True inside the FPT campus plot (snapshot; FPTUCampusBuilder owns it).
func _in_plot(p: Vector2) -> bool:
	return _s_plot_bb.has_point(p) and Geometry2D.is_point_in_polygon(p, _s_plot)


## The hard discs [Vector2 centre, float radius] of map m: the BE6 site disc (BE6Site.center(), BE6_CLEAR, home's) and
## keepouts(m).
static func hard_discs(m: MapData) -> Array:
	var c: Vector3 = BE6Site.center()
	var out: Array = [[Vector2(c.x, c.z), BE6_CLEAR]]
	out.append_array(keepouts(m))
	return out


## Every keep-out disc of the Wave 10 scripts that exist (KEEPOUT_SCRIPTS, the Landmarks pattern): their
## `static func keepout(m: MapData) -> Array` of [Vector2 centre, float radius]; malformed entries are skipped.
static func keepouts(m: MapData) -> Array:
	var out: Array = []
	for path: String in KEEPOUT_SCRIPTS:
		if not ResourceLoader.exists(path):
			continue
		var sc: Script = load(path) as Script
		if sc == null or not _has_static_keepout(sc):
			continue
		var got: Variant = sc.call("keepout", m)
		if not (got is Array):
			continue
		for e: Variant in got:
			if e is Array and (e as Array).size() >= 2 and (e as Array)[0] is Vector2:
				out.append([(e as Array)[0], float((e as Array)[1])])
	return out


## A listed script may exist before its keepout() does (Wave 11: ShopHost): it adds no disc until then.
static func _has_static_keepout(sc: Script) -> bool:
	for m: Dictionary in sc.get_script_method_list():
		if String(m["name"]) == "keepout" and (int(m["flags"]) & METHOD_FLAG_STATIC) != 0:
			return true
	return false


## True when q is within one of the discs [Vector2 centre, float radius] grown by `grow`.
static func _in_discs(q: Vector2, discs: Array, grow: float) -> bool:
	for e: Array in discs:
		if q.distance_to(e[0]) < float(e[1]) + grow:
			return true
	return false


## owns_poi on the snapshot (worker side).
func _owns(p: Dictionary) -> bool:
	if not SHOP_KINDS.has(str(p.get("kind", ""))):
		return false
	if str(p.get("display", p.get("name", ""))) == "" and str(p.get("name", "")) == "":
		return false
	var q := Vector2(float(p.get("x", 0.0)), float(p.get("z", 0.0)))
	return _scoped(q) and _cine_clear(q, POI_CINE_M) and not _in_discs(q, _hard, POI_FRONT_M + 3.0)


## True when the street layer puts this POI's name on a sign (MapBuilder._build_pois then builds no floating label):
## a shop kind, in scope, not within POI_CINE_M of a baked cinematic stage (the board can stand up to POI_FRONT_M + 3 m
## from the POI point, so neither it nor its label ever enters CINE_CLEAR).
static func owns_poi(p: Dictionary, m: MapData = null) -> bool:
	if not SHOP_KINDS.has(str(p.get("kind", ""))):
		return false
	if str(p.get("display", p.get("name", ""))) == "" and str(p.get("name", "")) == "":
		return false
	var q := Vector2(float(p.get("x", 0.0)), float(p.get("z", 0.0)))
	if not in_scope(q, m):
		return false
	for c: Vector2 in _cine_pts:
		if q.distance_to(c) < POI_CINE_M:
			return false
	return not _in_discs(q, _hard_s, POI_FRONT_M + 3.0)


## The LookSwitch row "phố" ([Shift+F10] after "tòa"): phố đông / phố thưa, saved as look/street. Safe to repeat.
static func register_look_row() -> void:
	LookSwitch.add_row("street", "phố", DENSITY_SETS, func(id: String) -> void: StreetLayer._on_look(id), DENSITY_DEFAULT)


## The look row's apply_fn. LookSwitch._apply calls it after ViceStyle.set_night_energies on every pick (night picks
## included), so the density set and the signs' night energy both follow [F10] with no edit to ViceStyle / LookSwitch.
static func _on_look(id: String) -> void:
	set_density(id)
	sync_sign_energy()


## The street layer's emitters at the night set's sign energy: the atlas (boards, lightboxes, stall signs, banners and
## stencils are all on it) at ViceStyle.sign_energy, the market's string lights at BULB_K times it (2.0 at set B).
static func sync_sign_energy() -> void:
	if _atlas_mat != null:
		_atlas_mat.emission_energy_multiplier = ViceStyle.sign_energy
	if _bulb_mat != null:
		_bulb_mat.emission_energy_multiplier = BULB_K * ViceStyle.sign_energy


## Picks a density set ("đông" | "thưa") and applies it to every live layer at once. false for an unknown set.
static func set_density(set_id: String) -> bool:
	if not DENSITY_SETS.has(set_id):
		return false
	density_set = set_id
	var keep: Array = []
	for w: WeakRef in _live:
		var s: StreetLayer = w.get_ref() as StreetLayer
		if s != null:
			s.apply_density()
			keep.append(w)
	_live = keep
	return true


## Wave 10 (plan task 7): the ground props a fight can end on within r m of the map point p, nearest first, read from the
## built data of every live layer: {"kind": "bin" | "cart" | "stools" | "bike", "xform": Transform3D (the instance's: on
## the ground, local +Z its front), "mesh": Mesh (its prop mesh, vertex colours)}. Only what the density set shows (phố
## thưa: the base instances); a café set with people on it and the courier's bike are taken (no throw into a sitter).
static func finisher_spots(p: Vector2, r: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if r <= 0.0:
		return out
	var dense: bool = density_set != "thưa"
	var found: Array = []
	var c0 := Vector2i(floori((p.x - r) / GROUND_CELL_M), floori((p.y - r) / GROUND_CELL_M))
	var c1 := Vector2i(floori((p.x + r) / GROUND_CELL_M), floori((p.y + r) / GROUND_CELL_M))
	for w: WeakRef in _live:
		var s: StreetLayer = w.get_ref() as StreetLayer
		if s == null or not s._built:
			continue
		var seated: Array = []   # [Vector2, bool sleeper] of the people within reach
		for cx: int in range(c0.x, c1.x + 1):
			for cz: int in range(c0.y, c1.y + 1):
				for it: Array in s._sit.get("%d|%d" % [cx, cz], []):
					if dense or bool(it[2]):
						var o: Vector3 = (it[1] as Transform3D).origin
						seated.append([Vector2(o.x, o.z), int(it[0]) == SeatedPeople.SLEEPER])
		for cx: int in range(c0.x, c1.x + 1):
			for cz: int in range(c0.y, c1.y + 1):
				for kind: String in FINISHER_KINDS.keys():
					var e: Variant = s._ground.get("%s|%d|%d" % [kind, cx, cz])
					if e == null:
						continue
					var xs: Array = ((e as Array)[0] as Array) + (((e as Array)[2] as Array) if dense else [])
					for xf: Transform3D in xs:
						var q := Vector2(xf.origin.x, xf.origin.z)
						var d: float = q.distance_to(p)
						if d > r or (kind in ["set", "bike"] and _taken(q, kind == "bike", seated)):
							continue
						found.append([d, {"kind": String(FINISHER_KINDS[kind]), "xform": xf, "mesh": _prop_mesh(kind)}])
	found.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
	for f: Array in found:
		out.append(f[1])
	return out


## A café set with someone on its stools (0.65 m out) or the bike the courier sleeps on.
static func _taken(q: Vector2, bike: bool, seated: Array) -> bool:
	for e: Array in seated:
		if bool(e[1]) == bike and (e[0] as Vector2).distance_to(q) < (0.1 if bike else 0.8):
			return true
	return false


## This layer's ground MultiMeshes and the night market extras for the current density set.
func apply_density() -> void:
	var dense: bool = density_set != "thưa"
	for e: Array in density_nodes:
		var mmi: MultiMeshInstance3D = e[0]
		if is_instance_valid(mmi) and mmi.multimesh:
			mmi.multimesh.visible_instance_count = -1 if dense else int(e[1])
	for e: Array in sit_nodes:
		var smi: MultiMeshInstance3D = e[0]
		if is_instance_valid(smi) and smi.multimesh:
			smi.multimesh.visible_instance_count = -1 if dense else int(e[1])
	if is_instance_valid(market_extra):
		market_extra.visible = dense


## Instances visible now in the ground MultiMeshes (the test).
func visible_ground_count() -> int:
	var n: int = 0
	for e: Array in density_nodes:
		var mm: MultiMesh = (e[0] as MultiMeshInstance3D).multimesh
		n += mm.instance_count if mm.visible_instance_count < 0 else mm.visible_instance_count
	return n


## The shared atlas material: street_signs.png, a ViceStyle soft emitter (street_signs_e.png at the sign energy), off by
## day (ViceStyle turns it on at night only).
static func atlas_material() -> StandardMaterial3D:
	if _atlas_mat != null:
		return _atlas_mat
	_start_texture_load()
	WorkerThreadPool.wait_for_task_completion(_tex_task)
	_tex_task = -1
	var m := StandardMaterial3D.new()
	_atlas_bytes = 0
	for img: Variant in _tex_imgs:
		if img is Image:
			_atlas_bytes += (img as Image).get_data_size()
	m.albedo_texture = ImageTexture.create_from_image(_tex_imgs[0]) if _tex_imgs[0] != null else null
	m.roughness = 0.9
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.emission_texture = ImageTexture.create_from_image(_tex_imgs[1]) if _tex_imgs[1] != null else null
	_tex_imgs = [null, null]
	m.emission = Color(0.0, 0.0, 0.0)
	m.emission_operator = BaseMaterial3D.EMISSION_OP_ADD
	m.emission_energy_multiplier = ViceStyle.sign_energy
	m.emission_enabled = false
	m.set_meta("vice_soft_emitter", true)
	_atlas_mat = m
	return m


## The vertex-colour material of the ground props (MultiMesh instance colour multiplies it).
static func prop_material() -> StandardMaterial3D:
	if _prop_mat != null:
		return _prop_mat
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.9
	_prop_mat = m
	return m


# ======================================================================================================================
# BUILD
# ======================================================================================================================

## Main thread: the shared caches (scope, MapBuilder's road and water indexes and shophouse material, the side-activity
## spots) and the keep-clear discs; everything after only reads them.
func _prep_main(extra_keep: Array, hard_keep: Array = []) -> void:
	_prep_scope(md)
	# the worker reads this snapshot, never the statics (a main-thread in_scope / owns_poi call with another MapData
	# during the build would rebuild them)
	_s_idx = _scope_idx
	_s_vin_c = _vin_c
	_s_vin_r = _vin_r
	_s_cine = _cine_pts
	_s_plot = _plot
	_s_plot_bb = _plot_bb
	var be6: Vector3 = BE6Site.center()
	_hard = [[Vector2(be6.x, be6.z), BE6_CLEAR]]
	for e: Variant in hard_keep:
		if e is Array and (e as Array).size() >= 2:
			_hard.append([(e as Array)[0], float((e as Array)[1])])
	MapBuilder._prepare_road_index(md)
	MapBuilder._prepare_water_hash(md)
	MapBuilder._mat_for_style("shophouse")
	for k: String in PROP_KINDS:
		if not _prop_boxes.has(k):
			_prop_boxes[k] = _prop_mesh(k).get_aabb()   # the worker reads the footprints, never builds a mesh
	_prep_keep(extra_keep)


## Everything that is data (no node): on a worker thread under attach (then _finish_build is deferred to the main
## thread), inline under build().
func _build_data(threaded: bool) -> void:
	var t: int = Time.get_ticks_usec()
	var ms: Dictionary = {}
	_prep_buildings()
	t = _lap(ms, "_prep_buildings", t)
	if _abort:
		return
	_prep_areas()
	t = _lap(ms, "_prep_areas", t)
	if _abort:
		return
	_prep_streets()
	t = _lap(ms, "_prep_streets", t)
	if _abort:
		return
	_prep_route()
	t = _lap(ms, "_prep_route", t)
	if _abort:
		return
	_find_fronts()
	t = _lap(ms, "_find_fronts", t)
	if _abort:
		return
	_build_sv_items()
	t = _lap(ms, "_build_sv_items", t)
	if _abort:
		return
	_build_infill()
	t = _lap(ms, "_build_infill", t)
	if _abort:
		return
	for f: Dictionary in _fronts:
		if _abort:
			return
		_dress_front(f)
	t = _lap(ms, "_dress_fronts", t)
	if _abort:
		return
	_build_power_lines()
	t = _lap(ms, "_build_power_lines", t)
	if _abort:
		return
	_build_junction()
	t = _lap(ms, "_build_junction", t)
	if _abort:
		return
	_build_banners()
	t = _lap(ms, "_build_banners", t)
	if _abort:
		return
	_build_billboards()
	t = _lap(ms, "_build_billboards", t)
	if _abort:
		return
	_build_nx_east()
	t = _lap(ms, "_build_nx_east", t)
	if _abort:
		return
	_build_lanes_places()
	t = _lap(ms, "_build_lanes_places", t)
	if _abort:
		return
	_build_gap_fences()
	t = _lap(ms, "_build_gap_fences", t)
	if _abort:
		return
	_build_ginza()
	t = _lap(ms, "_build_ginza", t)
	if _abort:
		return
	_build_market()
	t = _lap(ms, "_build_market", t)
	if _abort:
		return
	_build_poi_signs()
	t = _lap(ms, "_build_poi_signs", t)
	if _abort:
		return
	_clip_cells()
	t = _lap(ms, "_clip_cells", t)
	if _abort:
		return
	stats["phase_ms"] = ms
	if threaded:
		call_deferred("_finish_build")


## Main thread: the nodes (cell meshes, infill, ground MultiMeshes, colliders, the market, the POI labels), as a list of
## steps nearest the player first. Under attach (in the tree) the steps run COMMIT_SLICE_MS a frame from _process, which
## is switched off again after the last step (a one-off sequence of frames after load, not per-frame work); under
## build() all at once.
func _finish_build() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	PerfOverlay.mark("street layer commit")
	var focus := Vector2(INF, INF)
	if is_inside_tree() and get_viewport() != null and get_viewport().get_camera_3d() != null:
		var c: Vector3 = get_viewport().get_camera_3d().global_position
		focus = Vector2(c.x, c.z)
	elif md != null:
		var sp: Transform3D = md.spawn_transform()
		focus = Vector2(sp.origin.x, sp.origin.z)
	_steps = _commit_steps(focus)
	_step_i = 0
	_live.append(weakref(self))
	if is_inside_tree():
		set_process(true)
		_process(0.0)
	else:
		while _step_i < _steps.size():
			_run_step()
		_commit_done()


func _ready() -> void:
	set_process(not _steps.is_empty() and _step_i < _steps.size())


func _process(_delta: float) -> void:
	if _steps.is_empty():
		set_process(false)
		return
	var t: int = Time.get_ticks_usec()
	while _step_i < _steps.size():
		_run_step()
		if float(Time.get_ticks_usec() - t) / 1000.0 >= COMMIT_SLICE_MS:
			break
	_commit_frames += 1
	_commit_worst = maxf(_commit_worst, float(Time.get_ticks_usec() - t) / 1000.0)
	if _step_i >= _steps.size():
		set_process(false)
		_commit_done()


func _run_step() -> void:
	var t: int = Time.get_ticks_usec()
	(_steps[_step_i][1] as Callable).call()
	_step_i += 1
	main_ms += float(Time.get_ticks_usec() - t) / 1000.0


func _commit_done() -> void:
	_steps = []
	build_ms = float(Time.get_ticks_usec() - _t0) / 1000.0
	stats["build_ms"] = snappedf(build_ms, 0.1)
	stats["main_ms"] = snappedf(main_ms, 0.1)
	stats["commit_frames"] = _commit_frames
	stats["commit_worst_ms"] = snappedf(_commit_worst, 0.01)
	stats["cells"] = _overhead.get_child_count() if _overhead != null else 0
	_built = true
	apply_density()


func _lap(ms: Dictionary, k: String, t: int) -> int:
	var now: int = Time.get_ticks_usec()
	ms[k] = snappedf(float(now - t) / 1000.0, 0.1)
	return now


# --- scope ------------------------------------------------------------------------------------------------------------

static func _prep_scope(m: MapData) -> void:
	if m == null:
		m = MapData.load_default()
	if m == null or _scope_md == m:
		return
	_scope_md = m
	var sc: Dictionary = m.data.get("scope", {})
	var c: Array = sc.get("vinhomes_center", [0.0, 0.0])
	_vin_c = Vector2(float(c[0]), float(c[1]))
	_vin_r = float(sc.get("vinhomes_radius", 900.0)) + VIN_MARGIN
	_scope_idx = SegIndex.new(64.0)
	var rp: PackedVector2Array = m.route_points(0.0)
	for i: int in range(rp.size() - 1):
		_scope_idx.add(rp[i], rp[i + 1], ROUTE_REACH, 0)
	for r: Dictionary in m.roads():
		if str(r.get("name", "")) != NX_NAME:
			continue
		var pts: PackedVector2Array = MapData.poly(r.get("points", []))
		for i: int in range(pts.size() - 1):
			_scope_idx.add(pts[i], pts[i + 1], NX_REACH, 1)
	for b: Dictionary in m.buildings("vinhomes"):
		if not b.has("skin"):
			continue
		var o: PackedVector2Array = MapBuilder._open(MapData.poly(b.get("outer", [])))
		for i: int in range(o.size()):
			_scope_idx.add(o[i], o[(i + 1) % o.size()], VGP_REACH, 2)
	for r: Dictionary in m.roads():
		if not WIDE_CLASSES.has(str(r.get("class", ""))):
			continue
		var wp: PackedVector2Array = MapData.poly(r.get("points", []))
		for i: int in range(wp.size() - 1):
			_scope_idx.add(wp[i], wp[i + 1], WIDE_REACH, 3)
	_plot = PackedVector2Array()
	_plot_bb = Rect2()
	if m.landmark("campus_plot") is Array:
		_plot = MapBuilder._open(MapData.poly(m.landmark("campus_plot")))
		if _plot.size() >= 3:
			_plot_bb = MapBuilder._bbox(_plot)
	_cine_pts = NightRoads.cine_clear_points()
	_hard_s = hard_discs(m)


# --- keep-clear -------------------------------------------------------------------------------------------------------

func _prep_keep(extra_keep: Array) -> void:
	_keep = DiscIndex.new(HASH_M)
	for q: Vector2 in _cine_pts:
		_keep.add(q, CINE_CLEAR)
	for p: Dictionary in md.pois():
		if str(p.get("kind", "")) == "bus_stop":
			_keep.add(Vector2(float(p.get("x", 0.0)), float(p.get("z", 0.0))), ANCHOR_CLEAR)
	var sp: Transform3D = md.spawn_transform()
	_keep.add(Vector2(sp.origin.x, sp.origin.z), SPAWN_CLEAR)
	for s: Dictionary in StorySideActivities.spots():
		var at: Variant = s.get("at")
		if at is Vector3:
			_keep.add(Vector2((at as Vector3).x, (at as Vector3).z), ANCHOR_CLEAR)
	for e: Variant in extra_keep:
		if e is Array and (e as Array).size() >= 2:
			_keep.add((e as Array)[0], float((e as Array)[1]))
	for e: Array in _hard:
		_keep.add(e[0], float(e[1]))
	_resv = DiscIndex.new(HASH_M)


# --- buildings and areas ----------------------------------------------------------------------------------------------

func _prep_buildings() -> void:
	_bld = BldIndex.new(HASH_M)
	for b: Dictionary in md.buildings():
		if _abort:
			return
		var raw: Array = b.get("outer", [])
		if raw.is_empty():
			continue
		# quick reject on the raw bounding box (a tower's first corner can be 60 m from the part that is in scope)
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for pt: Array in raw:
			var v := Vector2(float(pt[0]), float(pt[1]))
			lo = lo.min(v)
			hi = hi.max(v)
		var bb := Rect2(lo, hi - lo)
		# every building that touches a cell of the scope index (segments hashed with their reach) goes in the index,
		# so a prop never stands in a neighbour; only those with a point in scope get fronts
		var near: bool = bb.get_center().distance_to(_s_vin_c) <= _s_vin_r + 120.0
		var cs: float = _s_idx.cell
		for gx: int in range(floori(lo.x / cs), floori(hi.x / cs) + 1):
			if near:
				break
			for gy: int in range(floori(lo.y / cs), floori(hi.y / cs) + 1):
				if _s_idx.hash.has(Vector2i(gx, gy)):
					near = true
					break
		if not near:
			continue
		var o: PackedVector2Array = MapBuilder._open(MapData.poly(raw))
		if o.size() < 3:
			continue
		var id: int = int(b.get("id", 0))
		_bld_by_id[id] = b
		if MapBuilder.is_msft(b):
			# the wall MapBuilder builds: the footprint clipped off the carriageways and footways (its OSM, water and
			# earlier-piece cuts only remove more, so this is the same piece or a little larger)
			var cut: Array = MapBuilder._road_cutters(bb)
			cut.append_array(MapBuilder._footway_cutters(bb))
			var pieces: Array = [o] if cut.is_empty() else MapBuilder._subtract([o], cut)
			for pc: PackedVector2Array in pieces:
				var q: PackedVector2Array = MapBuilder._open(pc)
				if q.size() >= 3 and MapBuilder._abs_area(q) >= MapBuilder.MSFT_MIN_PIECE_M2:
					_bld.add(q, id)
		else:
			_bld.add(o, id)
		if SKIP_BUILDING_IDS.has(id):
			continue
		for c: Vector2 in [bb.get_center(), lo, hi, Vector2(lo.x, hi.y), Vector2(hi.x, lo.y)]:
			if _scoped(c):
				_bld_scoped[id] = true
				break


func _prep_areas() -> void:
	_areas = BldIndex.new(64.0)
	for a: Dictionary in md.areas():
		var k: String = str(a.get("kind", ""))
		if not (k in ["park", "campus", "pool", "water_park", "pitch", "parking"]):
			continue
		if float(a.get("area", 0.0)) > MapBuilder.BIG_AREA_SKIP_M2:
			continue
		var o: PackedVector2Array = MapBuilder._open(MapData.poly(a.get("outer", [])))
		if o.size() >= 3 and _scoped(MapBuilder._bbox(o).get_center()):
			_areas.add(o, int(a.get("id", 0)))


## True when a ground prop of radius r may stand at p (not on a carriageway, in a building other than `own`, in water,
## in a keep-clear disc).
func _ground_ok(p: Vector2, r: float, own: int = 0) -> bool:
	if MapBuilder._near_carriageway(p, r + 0.15):
		return false
	if _bld.inside(p, own):
		return false
	if MapBuilder._in_water(p):
		return false
	if _in_plot(p):
		return false
	if _resv != null and _resv.hits(p, r):
		return false
	return not _keep.hits(p, r)


## Ground height at p: the footway ribbon top where MapBuilder draws one, else just above the apron.
static func _ground_y(p: Vector2) -> float:
	var c: Vector2i = MapBuilder._cell(p)
	for dx: int in [-1, 0, 1]:
		for dy: int in [-1, 0, 1]:
			var key := Vector2i(c.x + dx, c.y + dy)
			if not MapBuilder._foot_hash.has(key):
				continue
			for sv: Vector2i in MapBuilder._foot_hash[key]:
				var fw: Array = MapBuilder._footways[sv.x]
				var pts: PackedVector2Array = fw[0]
				var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, pts[sv.y], pts[sv.y + 1])
				if q.distance_to(p) <= float(fw[1]) * 0.5:
					return MapBuilder.FOOTWAY_Y
	return 0.02


# --- streets ----------------------------------------------------------------------------------------------------------

## Every carriageway with a point in scope: {pts, w, zone, cls, id, name, len, cum (PackedFloat32Array)}.
func _prep_streets() -> void:
	_street_idx = SegIndex.new(HASH_M)
	for r: Dictionary in md.roads():
		if int(r.get("lanes", 0)) <= 0 or bool(r.get("bridge", false)):
			continue
		var w: float = float(r.get("width", 6.0))
		var nm: String = str(r.get("name", ""))
		var hem: bool = nm.begins_with("Hẻm")
		if w < 5.0 and not hem:
			continue
		var pts: PackedVector2Array = MapData.poly(r.get("points", []))
		if pts.size() < 2:
			continue
		var any_in: bool = false
		for p: Vector2 in pts:
			if _scoped(p):
				any_in = true
				break
		if not any_in:
			continue
		var zone: String = "other"
		var id: int = int(r.get("id", 0))
		if nm == NX_NAME:
			zone = "nx"
		elif nm == NVT_NAME:
			zone = "nvt"
		elif hem or id == SO12_ID or id == HANG_TRE_ID:
			zone = "lane"
		elif str(r.get("region", "")) == "vinhomes":
			zone = "vgp"
		var cum := PackedFloat32Array()
		cum.append(0.0)
		for i: int in range(1, pts.size()):
			cum.append(cum[i - 1] + pts[i - 1].distance_to(pts[i]))
		var si: int = _streets.size()
		_streets.append({"pts": pts, "w": w, "zone": zone, "cls": str(r.get("class", "residential")), "id": id,
			"name": nm, "len": cum[cum.size() - 1], "cum": cum, "hem": hem})
		if not hem:
			for i: int in range(pts.size() - 1):
				_street_idx.add(pts[i], pts[i + 1], FRONT_REACH, si * 4096 + i)


func _prep_route() -> void:
	_route_idx = SegIndex.new(64.0)
	var rp: PackedVector2Array = md.route_points(0.0)
	for i: int in range(rp.size() - 1):
		_route_idx.add(rp[i], rp[i + 1], 200.0, i)


## Arc position of p along street si: [s, signed offset (+ right of the direction of travel, - on the _left side)].
func _project(si: int, p: Vector2) -> Vector2:
	var st: Dictionary = _streets[si]
	var pts: PackedVector2Array = st["pts"]
	var cum: PackedFloat32Array = st["cum"]
	var best: float = INF
	var out := Vector2.ZERO
	for i: int in range(pts.size() - 1):
		var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, pts[i], pts[i + 1])
		var d: float = q.distance_to(p)
		if d < best:
			best = d
			var dir: Vector2 = (pts[i + 1] - pts[i]).normalized()
			var side: float = signf(dir.x * (p.y - q.y) - dir.y * (p.x - q.x))
			out = Vector2(cum[i] + pts[i].distance_to(q), best * side)
	return out


## Point and unit direction of street si at arc s.
func _at(si: int, s: float) -> Array:
	var st: Dictionary = _streets[si]
	var pts: PackedVector2Array = st["pts"]
	var cum: PackedFloat32Array = st["cum"]
	s = clampf(s, 0.0, float(st["len"]))
	for i: int in range(pts.size() - 1):
		if s <= cum[i + 1] or i == pts.size() - 2:
			var seg: float = maxf(cum[i + 1] - cum[i], 0.001)
			var t: float = clampf((s - cum[i]) / seg, 0.0, 1.0)
			return [pts[i].lerp(pts[i + 1], t), (pts[i + 1] - pts[i]) / seg]
	return [pts[0], Vector2.RIGHT]


## Left normal of a unit direction (map plane: x east, y south).
static func _left(d: Vector2) -> Vector2:
	return Vector2(d.y, -d.x)


func _occ_of(si: int, side: int) -> PackedByteArray:
	var key: String = "%d:%d" % [si, side]
	if not _occ.has(key):
		var a := PackedByteArray()
		a.resize(int(ceilf(float(_streets[si]["len"]))) + 2)
		_occ[key] = a
	return _occ[key]


func _mark(si: int, side: int, s0: float, s1: float) -> void:
	var a: PackedByteArray = _occ_of(si, side)
	for k: int in range(maxi(0, floori(minf(s0, s1))), mini(a.size(), ceili(maxf(s0, s1)) + 1)):
		a[k] = 1
	_occ["%d:%d" % [si, side]] = a


## Free stretches [s0, s1] (at least min_len m) of street si on `side`, inside scope.
func _gaps(si: int, side: int, min_len: float) -> Array:
	var a: PackedByteArray = _occ_of(si, side)
	var out: Array = []
	var start: int = -1
	for k: int in range(a.size() + 1):
		var free: bool = k < a.size() and a[k] == 0
		if free and start < 0:
			start = k
		elif not free and start >= 0:
			if float(k - start) >= min_len:
				out.append(Vector2(float(start), float(k - 1)))
			start = -1
	return out


# --- fronts -----------------------------------------------------------------------------------------------------------

## Every building edge (FRONT_MIN_M or longer) whose outward ray meets an in-scope carriageway within FRONT_REACH,
## nearly parallel to it; closest first, a per-side 1 m occupancy keeps them apart.
func _find_fronts() -> void:
	var cands: Array = []
	var be6: Variant = md.landmark("be6_center")
	var be6_c: Vector2 = Vector2(float(be6[0]), float(be6[1])) if be6 is Array else Vector2(INF, INF)
	for i: int in range(_bld.polys.size()):
		if _abort:
			return
		var id: int = _bld.ids[i]
		var b: Dictionary = _bld_by_id[id]
		var style: String = str(b.get("style", ""))
		if style == "mall" or style == "industrial":
			continue
		if not _bld_scoped.has(id):
			continue
		var o: PackedVector2Array = _bld.polys[i]
		if Geometry2D.is_point_in_polygon(be6_c, o):
			continue
		var msft: bool = MapBuilder.is_msft(b)
		var sgn: float = 1.0 if MapBuilder._signed_area(o) > 0.0 else -1.0
		var n: int = o.size()
		for e: int in range(n):
			var a: Vector2 = o[e]
			var c: Vector2 = o[(e + 1) % n]
			var d: Vector2 = c - a
			var ln: float = d.length()
			if ln < FRONT_MIN_M:
				continue
			var dir: Vector2 = d / ln
			var outward: Vector2 = -Vector2(-d.y, d.x) / ln * sgn
			var mid: Vector2 = (a + c) * 0.5
			var hit: Array = _ray_street(mid, outward, dir)
			if hit.is_empty():
				continue
			var si: int = hit[0]
			var t: float = hit[1]
			var st: Dictionary = _streets[si]
			var w: float = st["w"]
			var clip: float = w * 0.5 + KERB_W + MSFT_CLEAR
			if msft:
				# MapBuilder clips msft footprints KERB_W + 0.7 m off the carriageway and 0.3 m off the footway ribbons
				var sh: float = maxf(0.0, clip - t)
				# at both ends and the middle: an edge not parallel to the footway meets MapBuilder's clip at one end first
				var fsh: float = 0.0
				for q: Vector2 in [a, mid, c]:
					fsh = maxf(fsh, _footway_shift(q - outward * sh, outward))
				if fsh > MSFT_SHIFT_MAX:
					continue   # a footway runs through the outline: MapBuilder's piece is not where this edge says
				sh += fsh
				if sh > 0.0:
					a -= outward * sh
					c -= outward * sh
					t += sh
			if t < w * 0.5 + KERB_W + 0.3:
				continue
			cands.append({"a": a, "c": c, "n": outward, "dir": dir, "len": ln, "si": si, "t": t,
				"free": t - w * 0.5 - KERB_W, "bid": id, "edge": e, "height": MapBuilder._building_height(b),
				"levels": MapBuilder._building_levels(b), "zone": st["zone"], "skin": b.has("skin"), "msft": msft,
				"infill": false})
	cands.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x["t"]) < float(y["t"]))
	for f: Dictionary in cands:
		var si: int = f["si"]
		var pa: Vector2 = _project(si, f["a"])
		var pc: Vector2 = _project(si, f["c"])
		# Wave 10: the side in the layer's own terms (the normal is _left(d) * side, as the infill, the lanes, the fences
		# and the NX east side read it); _project's offset is positive on the right, so a front on the left is side 1
		var side: int = 1 if (pa.y + pc.y) < 0.0 else -1
		var a_occ: PackedByteArray = _occ_of(si, side)
		var s0: int = maxi(0, floori(minf(pa.x, pc.x)))
		var s1: int = mini(a_occ.size() - 1, ceili(maxf(pa.x, pc.x)))
		if s1 <= s0:
			continue
		var taken: int = 0
		for k: int in range(s0, s1 + 1):
			taken += a_occ[k]
		if float(taken) > 0.5 * float(s1 - s0 + 1):
			continue   # a closer front already faces this stretch
		f["side"] = side
		f["s0"] = minf(pa.x, pc.x)
		f["s1"] = maxf(pa.x, pc.x)
		_mark(si, side, f["s0"], f["s1"])
		_fronts.append(f)
	stats["fronts"] = _fronts.size()


## How far a wall point must move back (against `outward`) to clear every footway ribbon by MapBuilder's 0.3 m.
static func _footway_shift(p: Vector2, outward: Vector2) -> float:
	var sh: float = 0.0
	while sh < 8.0 and _in_footway(p - outward * sh, MapBuilder.MSFT_FOOTWAY_CLEAR):
		sh += 0.25
	return sh


static func _in_footway(p: Vector2, margin: float) -> bool:
	var c: Vector2i = MapBuilder._cell(p)
	for dx: int in [-1, 0, 1]:
		for dy: int in [-1, 0, 1]:
			var key := Vector2i(c.x + dx, c.y + dy)
			if not MapBuilder._foot_hash.has(key):
				continue
			for sv: Vector2i in MapBuilder._foot_hash[key]:
				var fw: Array = MapBuilder._footways[sv.x]
				var pts: PackedVector2Array = fw[0]
				var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, pts[sv.y], pts[sv.y + 1])
				if q.distance_to(p) <= float(fw[1]) * 0.5 + margin:
					return true
	return false


## [street index, distance] of the first in-scope carriageway the ray mid + outward * t (t <= FRONT_REACH) crosses
## nearly parallel to the edge direction, or [].
func _ray_street(mid: Vector2, outward: Vector2, dir: Vector2) -> Array:
	var end: Vector2 = mid + outward * FRONT_REACH
	var best: float = INF
	var bi: int = -1
	for k: int in _street_idx.near_ids(mid):
		var pa: Vector2 = _street_idx.a[k]
		var pb: Vector2 = _street_idx.b[k]
		var x: Variant = Geometry2D.segment_intersects_segment(mid, end, pa, pb)
		if x == null:
			continue
		var sd: Vector2 = (pb - pa).normalized()
		if absf(sd.dot(dir)) < FRONT_PARALLEL:
			continue
		var t: float = mid.distance_to(x as Vector2)
		if t < best:
			best = t
			bi = _street_idx.tag[k] / 4096
	if bi < 0:
		return []
	return [bi, best]


# --- geometry access --------------------------------------------------------------------------------------------------

func _g(p: Vector2) -> Geo:
	var key := Vector2i(floori(p.x / CELL_M), floori(p.y / CELL_M))
	if not _geo.has(key):
		_geo[key] = Geo.new()
	return _geo[key]


static func _uv(px: Rect2) -> Rect2:
	return Rect2(px.position / ATLAS_PX, px.size / ATLAS_PX)


static func _sw(i: int) -> Rect2:
	return _uv(Rect2(1536.0 + float(i) * 32.0 + 10.0, 920.0, 12.0, 80.0))


static func _lb(i: int) -> Rect2:
	return _uv(Rect2(float(i) * 64.0 + 1.0, 1.0, 62.0, 254.0))


static func _bd(i: int) -> Rect2:
	return _uv(Rect2(float(i % 8) * 256.0 + 1.0, 256.0 + float(i / 8) * 64.0 + 1.0, 254.0, 62.0))


static func _bn(i: int) -> Rect2:
	return _uv(Rect2(float(i % 2) * 512.0 + 1.0, 512.0 + float(i / 2) * 64.0 + 1.0, 510.0, 62.0))


static func _stl(i: int) -> Rect2:
	return _uv(Rect2(1024.0 + float(i % 4) * 256.0 + 1.0, 512.0 + float(i / 4) * 64.0 + 1.0, 254.0, 62.0))


static func _corr(i: int, u0: float = 0.0, u1: float = 1.0, v0: float = 0.0, v1: float = 1.0) -> Rect2:
	var x0: float = float(i) * 192.0 + 1.0 + u0 * 190.0
	var y0: float = 768.0 + 1.0 + v0 * 254.0
	return _uv(Rect2(x0, y0, (u1 - u0) * 190.0, (v1 - v0) * 254.0))


static func _stripe(k: int) -> Rect2:
	return _uv(Rect2(769.0, 768.0 + float(k) * 128.0 + 1.0, 254.0, 126.0))


const R_BILL: Rect2 = Rect2(1025.0, 769.0, 510.0, 126.0)
const R_NOTICE: Rect2 = Rect2(1025.0, 897.0, 254.0, 126.0)
const R_STENCIL: Rect2 = Rect2(1281.0, 897.0, 254.0, 126.0)
const R_PHARM: Rect2 = Rect2(1537.0, 769.0, 510.0, 126.0)
# Wave 10, the strip y 1024 .. 1280 (generate_street_textures.py)
const R_STENCIL_P: Rect2 = Rect2(1.0, 1025.0, 126.0, 254.0)
const R_CART_MIA: Rect2 = Rect2(129.0, 1025.0, 254.0, 126.0)
const R_CART_CV: Rect2 = Rect2(129.0, 1153.0, 254.0, 126.0)
const R_GATE: Rect2 = Rect2(385.0, 1025.0, 254.0, 190.0)
const R_COCONUT: Rect2 = Rect2(385.0, 1217.0, 254.0, 62.0)
const R_WIFI: Rect2 = Rect2(641.0, 1025.0, 126.0, 126.0)
const R_AC: Rect2 = Rect2(641.0, 1153.0, 126.0, 126.0)
const R_HOTPOT: Rect2 = Rect2(769.0, 1025.0, 510.0, 126.0)
const NAT_DARK: int = 0
const NAT_MID: int = 1
const NAT_LIGHT: int = 2
const NAT_OLIVE: int = 3
const NAT_BARK: int = 4
const NAT_GRASS: int = 5
const NAT_EARTH: int = 6
const NAT_TARP: int = 7


## A flat nature colour (NATURE in the generator: canopy, bark, grass, tarp blue).
static func _nat(i: int) -> Rect2:
	return _uv(Rect2(1280.0 + float(i) * 32.0 + 10.0, 1048.0, 12.0, 80.0))


static func _v3(p: Vector2, y: float = 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)


static func _pick(table: Array, rng: RandomNumberGenerator) -> Array:
	var total: int = 0
	for e: Array in table:
		total += int(e[2])
	var h: int = rng.randi_range(0, total - 1)
	for e: Array in table:
		h -= int(e[2])
		if h < 0:
			return e
	return table[0]


# --- dressing a front -------------------------------------------------------------------------------------------------

func _dress_front(f: Dictionary) -> void:
	var zone: String = f["zone"]
	var a: Vector2 = f["a"]
	var c: Vector2 = f["c"]
	var n: Vector2 = f["n"]
	var dir: Vector2 = f["dir"]
	var ln: float = f["len"]
	var h: float = f["height"]
	var free: float = f["free"]
	var mid: Vector2 = (a + c) * 0.5
	if _keep.hits(mid, 2.0) or _keep.hits(a, 1.0) or _keep.hits(c, 1.0):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(int(f["bid"]) % 1000000007, int(f["edge"])))
	if str(f.get("sv", "")) != "":
		return   # dressed by _build_sv_items (the "312" hot-pot restaurant)
	if bool(f["skin"]):
		_dress_tower(f, rng)
		return
	var corner: String = _corner_of(int(f["bid"]))
	if corner != "":
		_dress_corner(f, corner, rng)
		return
	var g: Geo = _g(mid)
	var n3: Vector3 = _v3(n)
	var table: Array = WORDS_NX if zone == "nx" else (WORDS_VGP if zone == "vgp" else WORDS_NVT)
	var board_p: float = {"nx": 0.95, "nvt": 1.0, "lane": 0.6, "vgp": 0.6, "other": 0.45}[zone]
	var lb_every: int = {"nx": 3, "nvt": 2, "lane": 3, "vgp": 3, "other": 4}[zone]
	# awning over the whole front
	var awn: String = ""
	var awn_d: float = 0.0
	var north: bool = mid.y < NX_BRIDGE_Z
	match zone:
		"nx":
			if north and rng.randf() < 0.5:
				awn = "vinyl"
				awn_d = 3.0
			elif rng.randf() < 0.6:
				awn = "metal"
				awn_d = 2.0
		"nvt":
			if rng.randf() < 0.45:
				awn = "cloth" if rng.randf() < 0.6 else "vinyl"
				awn_d = rng.randf_range(1.5, 2.6)
		"lane":
			if rng.randf() < 0.4:
				awn = "tarp"
				awn_d = rng.randf_range(1.5, 2.5)
		"vgp":
			if rng.randf() < 0.25:
				awn = "cloth"
				awn_d = 1.6
		_:
			if rng.randf() < 0.2:
				awn = "metal"
				awn_d = 1.5
	awn_d = minf(awn_d, free - 0.4)
	if awn_d < 0.8:
		awn = ""
	if awn != "":
		_awning(g, a, c, n, awn, awn_d, rng)
		stats["awnings"] = int(stats.get("awnings", 0)) + 1
	# boards per bay
	var nb: int = maxi(1, roundi(ln / BAY_M))
	var bw: float = ln / float(nb)
	var prev: int = -1
	var y0: float = 3.5 if awn != "" else 2.75
	var big: bool = zone == "nvt" or zone == "nx"
	var tops: Array[float] = []
	for k: int in range(nb):
		tops.append(0.0)
		var bc: Vector2 = a + dir * (bw * (float(k) + 0.5))
		var e: Array = _pick(table, rng)
		var cell: int = int(e[0])
		if int(e[1]) >= 0 and rng.randf() < 0.5:
			cell = int(e[1])
		if cell == prev:
			e = table[(table.find(e) + 1) % table.size()]
			cell = int(e[0])
		prev = cell
		if rng.randf() < board_p:
			var bh: float = clampf(bw * 0.3, 0.8, 1.5) if big else clampf(bw * 0.26, 0.7, 1.1)
			_board(g, bc + n * 0.09, n3, bw * 0.5 - 0.1, y0, y0 + bh, _bd(cell), SW_DGREY)
			stats["boards"] = int(stats.get("boards", 0)) + 1
			tops[k] = y0 + bh
			if zone == "nvt" and h >= 6.4 and rng.randf() < 0.3:
				var e2: Array = _pick(table, rng)
				_board(g, bc + n * 0.09, n3, bw * 0.5 - 0.25, 4.7, 4.7 + clampf(bw * 0.24, 0.7, 1.1), _bd(int(e2[0])), SW_DGREY)
				stats["boards"] = int(stats.get("boards", 0)) + 1
				tops[k] = 4.7 + clampf(bw * 0.24, 0.7, 1.1)
		if k % lb_every == 0 and h >= 6.0:
			var lp: Vector2 = a + dir * (bw * float(k) + 0.35)
			_lightbox(g, lp, n, dir, 3.6, 5.8, int(e[3]))
			stats["lightboxes"] = int(stats.get("lightboxes", 0)) + 1
	_ac_units(g, f, nb, bw, tops)
	# freestanding standing sign at the road edge (Nguyễn Xiển, one front in two)
	if zone == "nx" and rng.randf() < 0.5 and free > 1.6:
		var sp: Vector2 = mid + n * (free - 0.7)
		if _ground_ok(sp, 0.5, int(f["bid"])):
			_standing_sign(g, sp, dir, int(_pick(table, rng)[3]))
	# shade nets near Đường số 12
	if mid.distance_to(SO12_CORNER) < NET_REACH and h < 8.0 and rng.randf() < 0.5:
		_shade_net(g, a - n * 0.2, c - n * 0.2, -n, minf(5.0, ln), h)
	_front_ground(f, rng)


## Ground sets on a front: one per 25 m (primary to tertiary) or 60 m (others), only where FRONT free >= 2.5 m.
func _front_ground(f: Dictionary, rng: RandomNumberGenerator) -> void:
	var free: float = f["free"]
	if free < 1.4:
		return
	var narrow: bool = free < 2.5   # only flat things against the wall (pots, bins, A-boards) where it is narrow
	var st: Dictionary = _streets[int(f["si"])]
	var cls: String = st["cls"]
	var spacing: float = 25.0 if cls in ["primary", "secondary", "tertiary", "primary_link", "secondary_link", "trunk"] else 60.0
	if str(f["zone"]) in ["nx", "nvt"]:
		spacing = 7.0
	elif str(f["zone"]) == "lane":
		spacing = 14.0
	var ln: float = f["len"]
	var count: int = int(ln / spacing + rng.randf())
	# Wave 10: the spec's band (one set per 25 m on a primary to tertiary road, one per 60 m on the others, outside the
	# denser nx / nvt / lane zones), summed per band for test_street_layer
	var bk: String = ""
	if spacing >= 25.0:
		bk = "band25" if spacing == 25.0 else "band60"
		stats[bk + "_m"] = float(stats.get(bk + "_m", 0.0)) + ln
		stats[bk + "_sets"] = int(stats.get(bk + "_sets", 0)) + count
		stats[bk + "_fronts"] = int(stats.get(bk + "_fronts", 0)) + 1
		var fr: float = fposmod(ln / spacing, 1.0)
		stats[bk + "_var"] = float(stats.get(bk + "_var", 0.0)) + fr * (1.0 - fr)
	var a: Vector2 = f["a"]
	var dir: Vector2 = f["dir"]
	var n: Vector2 = f["n"]
	var zone: String = f["zone"]
	# review S2: the band's slots that placed something (placed grew), after the narrow fronts' empty slots and every
	# refusal of _ground_ok / _footprint_ok
	var mark: int = placed.size()
	var landed: int = 0
	for i: int in range(count):
		if placed.size() > mark:
			landed += 1
		mark = placed.size()
		var u: float = (float(i) + rng.randf_range(0.2, 0.8)) / float(maxi(count, 1)) * ln
		var p: Vector2 = a + dir * u
		var base: bool = rng.randf() < BASE_SHARE
		var r: float = rng.randf()
		if narrow:
			if r < 0.25:
				_put("pot", p + n * 0.4, 0.0, Color.WHITE, base, 0.35, int(f["bid"]))
			elif r < 0.4:
				_put("bin", p + n * 0.45, atan2(n.x, n.y), Color.WHITE, base, 0.4, int(f["bid"]))
			elif r < 0.55:
				_put("aboard", p + n * 0.6, atan2(dir.x, dir.y), Color.WHITE, base, 0.35, int(f["bid"]))
			continue
		if zone == "nx" or zone == "nvt":
			if r < 0.48:
				_bike_row(p - dir * 1.2, dir, n, rng.randi_range(2, 6), base, f, rng)
			elif r < 0.66:
				_put("set", p + n * 1.3, atan2(dir.x, dir.y), _stool_col(rng), base, 1.3, int(f["bid"]))
			elif r < 0.72 and free >= 3.0:
				_cart(p + n * 1.4, dir, n, base, int(f["bid"]), rng)
			elif r < 0.82:
				_put("pot", p + n * 0.45, 0.0, Color.WHITE, base, 0.4, int(f["bid"]))
			elif r < 0.9:
				_put("bin", p + n * 0.5, atan2(n.x, n.y), Color.WHITE, base, 0.45, int(f["bid"]))
			else:
				_put("aboard", p + n * 1.1, atan2(dir.x, dir.y), Color.WHITE, base, 0.4, int(f["bid"]))
		else:
			if r < 0.3:
				_bike_row(p, dir, n, rng.randi_range(2, 4), base, f, rng)
			elif r < 0.5:
				_put("pot", p + n * 0.45, 0.0, Color.WHITE, base, 0.4, int(f["bid"]))
			elif r < 0.7:
				_put("set", p + n * 1.3, atan2(dir.x, dir.y), _stool_col(rng), base, 1.3, int(f["bid"]))
			elif r < 0.85:
				_put("bin", p + n * 0.5, atan2(n.x, n.y), Color.WHITE, base, 0.45, int(f["bid"]))
			else:
				_put("aboard", p + n * 1.1, atan2(dir.x, dir.y), Color.WHITE, base, 0.4, int(f["bid"]))
	if placed.size() > mark:
		landed += 1
	if bk != "":
		stats[bk + "_placed"] = int(stats.get(bk + "_placed", 0)) + landed


## Wave 10 (14.6): air-conditioner outdoor units on the upper floors of a dressed front, one bay in two or so, always
## above 2.6 m and above the bay's signboards, at the bay's far end (the lightboxes hang at the near end); merged into
## the cell mesh. tops: the top of each bay's highest board (0 when none).
func _ac_units(g: Geo, f: Dictionary, nb: int, bw: float, tops: Array[float]) -> void:
	var h: float = f["height"]
	if h < 6.0 or bw < 2.2:
		return
	var a: Vector2 = f["a"]
	var dir: Vector2 = f["dir"]
	var n: Vector2 = f["n"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(int(f["bid"]) % 1000000007, int(f["edge"]) + 7919))
	for k: int in range(nb):
		if rng.randf() > 0.45:
			continue
		var ay: float = maxf(maxf(tops[k], 3.6) + 0.35, 5.1)
		if h >= 10.0 and rng.randf() < 0.5:
			ay = 8.5
		if ay + 0.55 > h - 0.35:
			continue
		var ap: Vector2 = a + dir * (bw * float(k + 1) - 0.7) + n * 0.17
		g.obox(_v3(ap), _v3(n), 0.4, 0.16, ay, ay + 0.55, _uv(R_AC), _sw(SW_LGREY))
		stats["ac_units"] = int(stats.get("ac_units", 0)) + 1


## Wave 10 (14.6): a trà đá rack beside a quarter of the stool sets (picked by place, not by the front's rng): a small
## cabinet with the wifi-password card taped on its road side, the big orange jug and a row of glasses on top. sp is the
## set (every stool set placed by _put), dir its long axis; the card faces the nearer carriageway.
func _tra_da(sp: Vector2, dir: Vector2, own: int) -> void:
	if posmod(hash(Vector2i(roundi(sp.x * 10.0), roundi(sp.y * 10.0))), 4) != 0:
		return
	var n: Vector2 = _left(dir)
	if not MapBuilder._near_carriageway(sp + n * 5.0, 0.0) and MapBuilder._near_carriageway(sp - n * 5.0, 0.0):
		n = -n
	stats["tra_da_sets"] = int(stats.get("tra_da_sets", 0)) + 1
	for o: Vector2 in [Vector2(1.25, -0.3), Vector2(-1.25, -0.3), Vector2(0.8, -1.0), Vector2(-0.8, -1.0)]:   # beside, at the wall
		var q: Vector2 = sp + dir * o.x + n * o.y
		if not _ground_ok(q, 0.35, own):
			continue
		var clear: bool = true
		for i: int in range(maxi(0, placed.size() - 16), placed.size() - 1):   # this front's props, the set itself aside
			if (placed[i][0] as Vector2).distance_to(q) < float(placed[i][2]) + 0.35:
				clear = false
		if not clear:
			continue
		var g: Geo = _g(q)
		var f3: Vector3 = _v3(n)
		g.obox(_v3(q), f3, 0.3, 0.2, 0.0, 0.72, _sw(SW_LBLUE), _sw(SW_LGREY))
		g.face(_v3(q + n * 0.205), f3, 0.11, 0.3, 0.52, _uv(R_WIFI))
		g.obox(_v3(q - dir * 0.13), f3, 0.13, 0.13, 0.72, 1.1, _sw(SW_ORANGE), _sw(SW_ORANGE))
		g.obox(_v3(q - dir * 0.13), f3, 0.09, 0.09, 1.1, 1.16, _sw(SW_RED), _sw(SW_RED))
		for k: int in range(3):
			g.obox(_v3(q + dir * (0.07 + 0.07 * float(k))), f3, 0.025, 0.025, 0.72, 0.82, _sw(SW_WHITE), _sw(SW_WHITE))
		stats["tra_da"] = int(stats.get("tra_da", 0)) + 1
		return


static func _stool_col(rng: RandomNumberGenerator) -> Color:
	var r: float = rng.randf()
	if r < 0.45:
		return Color(0.86, 0.16, 0.16)
	if r < 0.8:
		return Color(0.16, 0.36, 0.78)
	return Color(0.2, 0.62, 0.3)


static func _paint(rng: RandomNumberGenerator) -> Color:
	var cols: Array[Color] = [Color(0.92, 0.92, 0.9), Color(0.12, 0.12, 0.14), Color(0.75, 0.12, 0.12),
		Color(0.2, 0.32, 0.62), Color(0.62, 0.64, 0.66), Color(0.86, 0.7, 0.18), Color(0.3, 0.5, 0.32)]
	return cols[rng.randi_range(0, cols.size() - 1)]


## A short row of nose-in motorbikes along a shophouse front (no collider: the NX / NVT rows are short and many; the
## collider budget goes to the tower rows on the route).
func _bike_row(p: Vector2, dir: Vector2, n: Vector2, count: int, base: bool, f: Dictionary, rng: RandomNumberGenerator) -> void:
	var yaw: float = atan2(-n.x, -n.y)
	for k: int in range(count):
		var q: Vector2 = p + dir * (0.8 * float(k)) + n * 1.15
		_put("bike", q, yaw + rng.randf_range(-0.12, 0.12), _paint(rng), base, BIKE_R, int(f["bid"]))


func _cart(p: Vector2, dir: Vector2, n: Vector2, base: bool, own: int, rng: RandomNumberGenerator) -> void:
	if _put("cart", p, atan2(dir.x, dir.y), Color.WHITE, base, 1.1, own):
		_add_col(p, dir, Vector3(1.6, 1.1, 0.8), 0.0)
		if rng.randf() < 0.6:
			_put("set", p + n * 1.6 + dir * 1.4, atan2(dir.x, dir.y), _stool_col(rng), base, 1.3, own)


## One ground prop; false when the spot is not free.
func _put(kind: String, p: Vector2, yaw: float, col: Color, base: bool, r: float, own: int = 0) -> bool:
	if not _ground_ok(p, r, own):
		return false
	if not _footprint_ok(kind, p, yaw, own):
		return false
	var key: String = "%s|%d|%d" % [kind, floori(p.x / GROUND_CELL_M), floori(p.y / GROUND_CELL_M)]
	if not _ground.has(key):
		_ground[key] = [[], [], [], []]
	var e: Array = _ground[key]
	var xf := Transform3D(Basis(Vector3.UP, yaw), _v3(p, _ground_y(p)))
	if base:
		(e[0] as Array).append(xf)
		(e[1] as Array).append(col)
	else:
		(e[2] as Array).append(xf)
		(e[3] as Array).append(col)
	placed.append([p, kind, r, own])
	stats[kind] = int(stats.get(kind, 0)) + 1
	if kind == "set":
		_tra_da(p, Vector2(sin(yaw), cos(yaw)), own)
		_seat_people(p, yaw, base)
	return true


## Wave 10 (plan task 6): one or two people on the stools of about a quarter of the café sets (a hash of their own, not
## _tra_da's), the second across the table; each turned 0.75-1.0 rad off the table so the knees (0.6 m up) clear its top
## (0.48 m) and sit 5 cm back from the stool centre. The look is drawn from SeatedPeople.LOOKS.
func _seat_people(p: Vector2, yaw: float, base: bool) -> void:
	var h: int = hash(Vector2i(roundi(p.x * 7.0), roundi(p.y * 7.0)))
	if posmod(h, 4) != 1:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = h
	var spots: Array[Vector3] = [Vector3(0.67, 0.0, 0.0), Vector3(0.0, 0.0, 0.65), Vector3(-0.67, 0.0, 0.0), Vector3(0.0, 0.0, -0.65)]
	var first: int = rng.randi_range(0, 3)
	var n: int = 1 if rng.randf() < 0.55 else 2
	var bs := Basis(Vector3.UP, yaw)
	var y: float = _ground_y(p)
	for i: int in range(n):
		var o: Vector3 = spots[(first + 2 * i) % 4]
		var w: Vector3 = bs * o
		var turn: float = rng.randf_range(0.75, 1.0) * (1.0 if rng.randf() < 0.5 else -1.0)
		var xf := Transform3D(Basis(Vector3.UP, yaw + atan2(o.x, o.z) + turn), Vector3(p.x + w.x, y, p.y + w.z))
		_add_sitter(rng.randi_range(0, SeatedPeople.LOOKS.size() - 1), xf, base)


func _add_sitter(k: int, xf: Transform3D, base: bool) -> void:
	var key: String = "%d|%d" % [floori(xf.origin.x / GROUND_CELL_M), floori(xf.origin.z / GROUND_CELL_M)]
	if not _sit.has(key):
		_sit[key] = []
	(_sit[key] as Array).append([k, xf, base])
	stats["sit_people"] = int(stats.get("sit_people", 0)) + 1


## The prop's real footprint (its mesh box turned by yaw): no corner on a carriageway or inside any building wall, its
## own included (msft walls are the clipped pieces, see _prep_buildings).
func _footprint_ok(kind: String, p: Vector2, yaw: float, _own: int) -> bool:
	if not _prop_boxes.has(kind):
		return true
	var bb: AABB = _prop_boxes[kind]
	var bs := Basis(Vector3.UP, yaw)
	for lp: Vector3 in [Vector3(bb.position.x, 0.0, bb.position.z), Vector3(bb.end.x, 0.0, bb.position.z),
			Vector3(bb.position.x, 0.0, bb.end.z), Vector3(bb.end.x, 0.0, bb.end.z)]:
		var w: Vector3 = bs * lp
		var q := Vector2(p.x + w.x, p.y + w.z)
		if MapBuilder._near_carriageway(q, 0.05) or _bld.inside(q, 0):
			return false
	return true


## A collider box (ground props): centre p, long side along dir, priority = distance to the route (lower first). No box
## (false) when its footprint is not clear (_col_clear): an invisible wall on a road is worse than no wall.
func _add_col(p: Vector2, dir: Vector2, size: Vector3, _pri: float) -> bool:
	if not _col_clear(p, dir, size):
		stats["cols_refused"] = int(stats.get("cols_refused", 0)) + 1
		return false
	var pri: float = _route_idx.dist(p)
	var xf := Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.y) - PI * 0.5), _v3(p, size.y * 0.5))
	_cols.append([xf, size, pri])
	return true


## True when every point of a box footprint (0.5 m grid; size.x along dir, size.z across) is COL_ROAD_M off every
## carriageway and outside every keep-clear disc.
func _col_clear(p: Vector2, dir: Vector2, size: Vector3) -> bool:
	var side := Vector2(-dir.y, dir.x)
	var nx: int = maxi(2, ceili(size.x / 0.5))
	var nz: int = maxi(2, ceili(size.z / 0.5))
	for i: int in range(nx + 1):
		for k: int in range(nz + 1):
			var q: Vector2 = p + dir * (size.x * (float(i) / float(nx) - 0.5)) + side * (size.z * (float(k) / float(nz) - 0.5))
			if MapBuilder._near_carriageway(q, COL_ROAD_M) or _keep.hits(q, 0.0):
				return false
	return true


## The colliders of a row of nose-in bikes at `us` (metres along dir from `a`): split at gaps of BIKE_GAP_M or more,
## each box grown bike by bike while its footprint stays clear, sized from the bikes it holds.
func _bike_cols(a: Vector2, dir: Vector2, us: Array[float]) -> void:
	var i: int = 0
	while i < us.size():
		var last_ok: int = -1
		var j: int = i
		while j < us.size() and (j == i or us[j] - us[j - 1] < BIKE_GAP_M):
			if not _col_clear(a + dir * ((us[i] + us[j]) * 0.5), dir, Vector3(us[j] - us[i] + 0.8, 1.1, 1.9)):
				break
			last_ok = j
			j += 1
		if last_ok < 0:
			i += 1
			continue
		_add_col(a + dir * ((us[i] + us[last_ok]) * 0.5), dir, Vector3(us[last_ok] - us[i] + 0.8, 1.1, 1.9), 0.0)
		stats["bike_rows"] = int(stats.get("bike_rows", 0)) + 1
		i = last_ok + 1


# --- overhead pieces --------------------------------------------------------------------------------------------------

## A flat signboard on a wall: centre bc (map), facing n3, half width hw, y0..y1; sides and back in swatch `sw`.
func _board(g: Geo, bc: Vector2, n3: Vector3, hw: float, y0: float, y1: float, front: Rect2, sw: int) -> void:
	g.obox(_v3(bc), n3, hw, 0.05, y0, y1, front, _sw(sw))


## A vertical lightbox sticking out of the wall at p (map), 0.6 m out, cell `cell` on both faces.
func _lightbox(g: Geo, p: Vector2, n: Vector2, dir: Vector2, y0: float, y1: float, cell: int) -> void:
	var c: Vector2 = p + n * 0.42
	var d3: Vector3 = _v3(dir)
	var r: Rect2 = _lb(cell % LIGHTBOXES)
	g.face(_v3(c + dir * 0.12), d3, 0.3, y0, y1, r)
	g.face(_v3(c - dir * 0.12), -d3, 0.3, y0, y1, r)
	g.face(_v3(c + n * 0.3), _v3(n), 0.12, y0, y1, _sw(SW_WHITE))
	g.hquad(_v3(c, y1), _v3(n), 0.12, 0.3, _sw(SW_DGREY), Vector3.UP)
	g.hquad(_v3(c, y0), _v3(n), 0.12, 0.3, _sw(SW_DGREY), Vector3.DOWN)
	g.obox(_v3(p + n * 0.06), _v3(n), 0.03, 0.06, y0 + 0.4, y0 + 0.5, _sw(SW_DGREY), _sw(SW_DGREY))
	g.obox(_v3(p + n * 0.06), _v3(n), 0.03, 0.06, y1 - 0.5, y1 - 0.4, _sw(SW_DGREY), _sw(SW_DGREY))


## A standing sign (lightbox cell, 0.8 x 2.4 m) on two posts, perpendicular to the road.
func _standing_sign(g: Geo, p: Vector2, dir: Vector2, cell: int) -> void:
	var d3: Vector3 = _v3(dir)
	var r: Rect2 = _lb(cell % LIGHTBOXES)
	var across := Vector2(-dir.y, dir.x)
	g.face(_v3(p + dir * 0.06), d3, 0.6, 0.8, 3.2, r)
	g.face(_v3(p - dir * 0.06), -d3, 0.6, 0.8, 3.2, r)
	g.obox(_v3(p), _v3(across), 0.06, 0.62, 3.2, 3.26, _sw(SW_DGREY), _sw(SW_DGREY))
	for s: float in [-0.54, 0.54]:
		g.obox(_v3(p + across * s), d3, 0.04, 0.04, 0.0, 0.8, _sw(SW_LGREY), _sw(SW_LGREY))
	stats["standing"] = int(stats.get("standing", 0)) + 1


## An awning a -> c on the wall, depth d out along n, sloping down from 3.1 m.
func _awning(g: Geo, a: Vector2, c: Vector2, n: Vector2, kind: String, d: float, rng: RandomNumberGenerator) -> void:
	var ln: float = a.distance_to(c)
	var dir: Vector2 = (c - a) / ln
	var top: float = 3.4
	var low: float = maxf(3.0, top - d * 0.15)
	var piece: float = 1.5 if kind == "metal" else 2.0
	var cnt: int = maxi(1, roundi(ln / piece))
	var pw: float = ln / float(cnt)
	var corr: int = [CORR_RUST, CORR_BLUE, CORR_BLUEGREEN, CORR_GREEN][rng.randi_range(0, 3)]
	var vinyl_sw: int = [SW_YELLOW, SW_RED, SW_BLUE, SW_ORANGE][rng.randi_range(0, 3)]
	var stripe: int = rng.randi_range(0, 1)
	var up := Vector3.UP
	for k: int in range(cnt):
		var p0: Vector2 = a + dir * (pw * float(k)) + n * 0.05
		var p1: Vector2 = p0 + dir * pw
		var q0: Vector2 = p0 + n * d
		var q1: Vector2 = p1 + n * d
		var r: Rect2
		match kind:
			"metal":
				r = _corr(corr, 0.0, 1.0, 0.0, minf(1.0, d / 2.0))
			"cloth":
				r = _stripe(stripe)
			"vinyl":
				r = _sw(vinyl_sw)
			_:
				r = _sw(SW_BLUE)
		# top side and underside (u along the wall, v from the wall out)
		g.quad(_v3(q0, low), _v3(q1, low), _v3(p1, top), _v3(p0, top), r, up)
		g.quad(_v3(q0, low), _v3(q1, low), _v3(p1, top), _v3(p0, top), r, -up)
	if kind == "metal" or kind == "tarp":
		var l0: Vector2 = a + n * (d + 0.05)
		var l1: Vector2 = c + n * (d + 0.05)
		var lr: Rect2 = _corr(corr, 0.0, 1.0, 0.0, 0.12) if kind == "metal" else _sw(SW_BLUE)
		g.quad(_v3(l0, low - 0.22), _v3(l1, low - 0.22), _v3(l1, low), _v3(l0, low), lr, _v3(n))
		g.quad(_v3(l0, low - 0.22), _v3(l1, low - 0.22), _v3(l1, low), _v3(l0, low), lr, -_v3(n))
	if kind == "vinyl" or kind == "cloth":
		# the hanging valance at the outer edge
		var e0: Vector2 = a + n * (d + 0.05)
		var e1: Vector2 = c + n * (d + 0.05)
		var vr: Rect2 = _sw(vinyl_sw) if kind == "vinyl" else _stripe(stripe)
		g.quad(_v3(e0, low - 0.35), _v3(e1, low - 0.35), _v3(e1, low), _v3(e0, low), vr, _v3(n))
		g.quad(_v3(e0, low - 0.35), _v3(e1, low - 0.35), _v3(e1, low), _v3(e0, low), vr, -_v3(n))


## A green shade net over a roof strip behind the wall line a -> c (inward `inn`), at roof + 2 m on thin posts.
func _shade_net(g: Geo, a: Vector2, c: Vector2, inn: Vector2, depth: float, roof: float) -> void:
	var y: float = roof + 2.0
	var p0: Vector2 = a + inn * 0.3
	var p1: Vector2 = c + inn * 0.3
	var q0: Vector2 = p0 + inn * depth
	var q1: Vector2 = p1 + inn * depth
	var r: Rect2 = _sw(SW_GREEN)
	g.quad(_v3(p0, y), _v3(p1, y), _v3(q1, y - 0.2), _v3(q0, y - 0.2), r, Vector3.UP)
	g.quad(_v3(p0, y), _v3(p1, y), _v3(q1, y - 0.2), _v3(q0, y - 0.2), r, Vector3.DOWN)
	for p: Vector2 in [p0, p1, q0, q1]:
		g.obox(_v3(p), Vector3.FORWARD, 0.03, 0.03, roof, y, _sw(SW_DGREY), _sw(SW_DGREY))
	stats["nets"] = int(stats.get("nets", 0)) + 1


# --- VGP towers -------------------------------------------------------------------------------------------------------

## A skinned tower front: motorbike strip on the kerb side (one collider each) and café sets before drinks and food bays.
func _dress_tower(f: Dictionary, rng: RandomNumberGenerator) -> void:
	var free: float = f["free"]
	if free < 3.0:
		return
	var a: Vector2 = f["a"]
	var dir: Vector2 = f["dir"]
	var n: Vector2 = f["n"]
	var ln: float = f["len"]
	var st: Dictionary = _streets[int(f["si"])]
	# bikes: one run of 8 to 20 m on half the fronts, 0.8 m per bike, 60 % filled, 1.4 m back from the kerb, noses to the
	# tower (a whole podium lined with bikes read as a wall of boxes)
	if ln >= 12.0 and rng.randf() < 0.5:
		var run: float = minf(ln - 4.0, rng.randf_range(8.0, 20.0))
		var u0: float = rng.randf_range(2.0, maxf(2.0, ln - run - 2.0))
		var off: float = free - 1.4
		var yaw: float = atan2(-n.x, -n.y)
		var cnt: int = int(run / 0.8)
		var base_cut: int = int(float(cnt) * BASE_SHARE)
		var kept: Array[float] = []
		for k: int in range(cnt):
			if rng.randf() > 0.6:
				continue
			var u: float = u0 + 0.8 * float(k)
			if _put("bike", a + dir * u + n * off, yaw + rng.randf_range(-0.1, 0.1), _paint(rng), k < base_cut, BIKE_R, int(f["bid"])):
				kept.append(u)
		_bike_cols(a + n * off, dir, kept)
	# café sets before one drinks or food podium bay in two (PodiumPlan's bays on the stored ring, moved with the front)
	var bl: Array = PodiumPlan.bays(_bld_by_id[int(f["bid"])])
	if int(f["edge"]) < bl.size():
		var be: Dictionary = bl[int(f["edge"])]
		var sh: Vector2 = a - (be["a"] as Vector2)
		var nth: int = 0
		for b: int in range(int(be["count"])):
			var kind: String = PodiumPlan.bay_kind(int(f["bid"]), int(f["edge"]), b)
			if kind != "drinks" and kind != "food":
				continue
			nth += 1
			if nth % 2 == 0:
				continue   # brief item 6: one drinks or food bay in two
			var p: Vector2 = PodiumPlan.bay_mid(be, b) + sh + n * 2.2
			_put("set", p, atan2(dir.x, dir.y), _stool_col(rng), rng.randf() < BASE_SHARE, 1.3, int(f["bid"]))
	if st["zone"] == "vgp" and rng.randf() < 0.3:
		_put("aboard", a + dir * (ln * 0.5) + n * 1.2, atan2(dir.x, dir.y), Color.WHITE, true, 0.4, int(f["bid"]))


# --- NVT junction corners ---------------------------------------------------------------------------------------------

func _corner_of(bid: int) -> String:
	var j: Variant = md.landmark("nvt_junction")
	if not (j is Dictionary):
		return ""
	var cs: Dictionary = (j as Dictionary).get("corners", {})
	for k: String in cs.keys():
		if int(cs[k]) == bid:
			return k
	return ""


func _dress_corner(f: Dictionary, corner: String, rng: RandomNumberGenerator) -> void:
	var a: Vector2 = f["a"]
	var c: Vector2 = f["c"]
	var n: Vector2 = f["n"]
	var dir: Vector2 = f["dir"]
	var ln: float = f["len"]
	var h: float = f["height"]
	var mid: Vector2 = (a + c) * 0.5
	var g: Geo = _g(mid)
	var n3: Vector3 = _v3(n)
	var j: Dictionary = md.landmark("nvt_junction")
	var jc := Vector2(float(j["centre"][0]), float(j["centre"][1]))
	var near_end: Vector2 = a if a.distance_to(jc) < c.distance_to(jc) else c
	match corner:
		"sw":   # blue corrugated pharmacy box, green board
			var cnt: int = maxi(1, roundi(ln / 6.0))
			var pw: float = ln / float(cnt)
			for k: int in range(cnt):
				var pc: Vector2 = a + dir * (pw * (float(k) + 0.5)) + n * 0.14
				g.obox(_v3(pc), n3, pw * 0.5, 0.06, 2.7, 4.6, _uv(R_PHARM), _sw(SW_BLUE))
			if h >= 6.0:
				_board(g, mid + n * 0.09, n3, minf(ln * 0.5 - 0.2, 3.0), 4.8, 5.8, _bd(8), SW_DGREY)
			_lightbox(g, near_end + dir * (0.4 if near_end == a else -0.4), n, dir, 3.0, 5.6, 4)
		"se":   # pink sign tower at the corner
			var tp: Vector2 = near_end + n * 0.8
			var across: Vector2 = dir
			g.face(_v3(tp + n * 0.2), n3, 0.6, 3.0, 8.0, _lb(29))
			g.face(_v3(tp - n * 0.2), -n3, 0.6, 3.0, 8.0, _lb(29))
			g.obox(_v3(tp), n3, 0.62, 0.18, 8.0, 8.15, _sw(SW_PINK), _sw(SW_PINK))
			g.obox(_v3(tp), n3, 0.08, 0.08, 0.0, 3.0, _sw(SW_LGREY), _sw(SW_LGREY))
			for s: float in [-0.6, 0.6]:
				g.face(_v3(tp + across * s), _v3(across) * signf(s), 0.2, 3.0, 8.0, _sw(SW_PINK))
			_board(g, mid + n * 0.09, n3, ln * 0.5 - 0.2, 2.8, 4.2, _bd(26), SW_PINK)
		"nw":   # the huge pawn-shop board
			_board(g, mid + n * 0.09, n3, ln * 0.5 - 0.1, 2.8, 4.8, _bd(25), SW_RED)
		"ne":   # the huge orange phone board
			_board(g, mid + n * 0.09, n3, ln * 0.5 - 0.1, 2.8, 4.6, _bd(24), SW_ORANGE)
	stats["corners"] = int(stats.get("corners", 0)) + 1
	_front_ground(f, rng)


## Heavy cable bundles across the NVT junction between four corner poles.
func _build_junction() -> void:
	var j: Variant = md.landmark("nvt_junction")
	if not (j is Dictionary):
		return
	var jc := Vector2(float((j as Dictionary)["centre"][0]), float((j as Dictionary)["centre"][1]))
	var poles: Array = []
	for k: int in range(4):
		var ang: float = PI * 0.25 + PI * 0.5 * float(k)
		var dv := Vector2(cos(ang), sin(ang))
		for r: float in [10.0, 12.0, 14.0, 16.0, 18.0]:
			var p: Vector2 = jc + dv * r
			if _ground_ok(p, 0.3):
				poles.append(p)
				_pole(_g(p), p, Vector2(-dv.y, dv.x), dv, k == 0, false)
				break
	if poles.size() < 2:
		return
	for k: int in range(poles.size()):
		var p: Vector2 = poles[k]
		var q: Vector2 = poles[(k + 1) % poles.size()]
		_bundle(_g((p + q) * 0.5), p, q, 8, 1.6)
	if poles.size() == 4:
		_bundle(_g(jc), poles[0], poles[2], 6, 1.8)


# --- poles and cables -------------------------------------------------------------------------------------------------

## A concrete pole 11 m at p: two crossarms along `across`, a transformer pair, a stencil facing `face`.
func _pole(g: Geo, p: Vector2, across: Vector2, face: Vector2, transformer: bool, stencil: bool) -> void:
	var a3: Vector3 = _v3(across)
	var f3: Vector3 = _v3(face)
	var grey: Rect2 = _sw(SW_LGREY)
	g.obox(_v3(p), f3, 0.16, 0.16, 0.0, 5.5, grey, grey)
	g.obox(_v3(p), f3, 0.12, 0.12, 5.5, 11.0, grey, grey)
	g.obox(_v3(p), a3, 0.06, 0.95, 9.9, 10.04, _sw(SW_DGREY), _sw(SW_DGREY))
	g.obox(_v3(p), a3, 0.06, 0.75, 9.2, 9.34, _sw(SW_DGREY), _sw(SW_DGREY))
	# a coil of slack cable on the pole
	g.obox(_v3(p + face * 0.18), f3, 0.25, 0.08, 7.6, 8.1, _sw(SW_BLACK), _sw(SW_BLACK))
	if transformer:
		var d := Vector2(face.y, -face.x)
		for s: float in [-0.55, 0.55]:
			g.obox(_v3(p + d * s + face * 0.2), f3, 0.25, 0.25, 6.2, 7.2, _sw(SW_DGREY), _sw(SW_DGREY))
		g.obox(_v3(p + face * 0.2), f3, 0.9, 0.3, 6.1, 6.2, _sw(SW_DGREY), _sw(SW_DGREY))
		stats["transformers"] = int(stats.get("transformers", 0)) + 1
	if stencil:
		g.face(_v3(p + face * 0.165), f3, 0.17, 1.6, 2.3, _uv(R_STENCIL_P))   # Wave 10: the portrait cell, not squashed
	stats["poles"] = int(stats.get("poles", 0)) + 1


## A bundle of `wires` sagging cables between the crossarms of two poles (map points), sag in metres.
func _bundle(g: Geo, p: Vector2, q: Vector2, wires: int, sag: float) -> void:
	var d: Vector2 = q - p
	if d.length() < 2.0:
		return
	var across: Vector2 = Vector2(-d.y, d.x).normalized()
	for k: int in range(wires):
		var off: float = (float(k % 5) - 2.0) * 0.3
		var y: float = 9.95 if k < 5 else 9.25
		var s: float = sag * (1.0 + 0.08 * float(k % 3))
		_wire(g, _v3(p + across * off, y), _v3(q + across * off * 0.9, y), s)
	stats["spans"] = int(stats.get("spans", 0)) + 1


func _wire(g: Geo, a: Vector3, b: Vector3, sag: float) -> void:
	var segs: int = 6
	var th: float = 0.045
	var r: Rect2 = _sw(SW_BLACK)
	var hor: Vector3 = Vector3(b.x - a.x, 0.0, b.z - a.z).normalized()
	var side := Vector3(hor.z, 0.0, -hor.x)
	var prev: Vector3 = a
	for k: int in range(1, segs + 1):
		var t: float = float(k) / float(segs)
		var p: Vector3 = a.lerp(b, t)
		p.y -= sag * 4.0 * t * (1.0 - t)
		var up := Vector3(0.0, th, 0.0)
		g.quad(prev, p, p + up, prev + up, r, side)
		g.quad(prev, p, p + up, prev + up, r, -side)
		var sd: Vector3 = side * th * 0.5
		g.quad(prev - sd, p - sd, p + sd, prev + sd, r, Vector3.UP)
		prev = p


## Poles and cables: the Nguyễn Xiển line (east side, every 35 +- 3 m, transformers every fourth pole, crossing to a
## west pole every fourth span), Nguyễn Văn Tăng both sides (every 30 m, crossing every third span), the lanes one side.
func _build_power_lines() -> void:
	for si: int in range(_streets.size()):
		if _abort:
			return
		var st: Dictionary = _streets[si]
		var zone: String = st["zone"]
		var w: float = st["w"]
		var rng := RandomNumberGenerator.new()
		rng.seed = int(st["id"]) % 2147483647
		match zone:
			"nx":
				_line(si, _east_side(si), w * 0.5 + KERB_W + 3.0 + 0.6, 35.0, 3.0, 4, 10, 4, rng)
			"nvt":
				_line(si, 1, w * 0.5 + KERB_W + 1.0, 30.0, 3.0, 5, 6, 3, rng)
				_line(si, -1, w * 0.5 + KERB_W + 1.0, 33.0, 3.0, 6, 4, 0, rng)
			"lane":
				if not bool(st["hem"]):
					_line(si, 1, w * 0.5 + KERB_W + 0.6, 28.0, 3.0, 0, 4, 0, rng)


## +1 when the left side of street si faces east (Nguyễn Xiển: the VGP side), else -1.
func _east_side(si: int) -> int:
	var st: Dictionary = _streets[si]
	var pts: PackedVector2Array = st["pts"]
	var d: Vector2 = (pts[pts.size() - 1] - pts[0]).normalized()
	return 1 if _left(d).x > 0.0 else -1


func _line(si: int, side: int, off: float, every: float, jitter: float, tr_every: int, wires: int, cross_every: int, rng: RandomNumberGenerator) -> void:
	var st: Dictionary = _streets[si]
	var ln: float = st["len"]
	var w: float = st["w"]
	var s: float = rng.randf_range(2.0, every * 0.6)
	var prev: Variant = null
	var count: int = 0
	while s < ln - 2.0:
		var at: Array = _at(si, s)
		var p0: Vector2 = at[0]
		var d: Vector2 = at[1]
		var nrm: Vector2 = _left(d) * float(side)
		var p: Vector2 = p0 + nrm * off
		var ok: bool = _scoped(p) and _ground_ok(p, 0.25) and not _keep.hits(p, 0.0)
		if not ok:
			var p2: Vector2 = p0 + nrm * (w * 0.5 + KERB_W + 0.5)
			if _scoped(p2) and _ground_ok(p2, 0.25):
				p = p2
				ok = true
		if ok:
			count += 1
			var stencil: bool = count % 3 == 0
			var tr: bool = tr_every > 0 and count % tr_every == 0
			_pole(_g(p), p, nrm, -nrm, tr, stencil)
			if prev != null and (prev as Vector2).distance_to(p) < every * 1.6:
				_bundle(_g(((prev as Vector2) + p) * 0.5), prev, p, wires, rng.randf_range(1.0, 1.4))
			if cross_every > 0 and count % cross_every == 0:
				var wp: Vector2 = p0 - nrm * off
				if not _ground_ok(wp, 0.25):
					wp = p0 - nrm * (w * 0.5 + KERB_W + 0.5)
				if _ground_ok(wp, 0.25) and _scoped(wp):
					_pole(_g(wp), wp, -nrm, nrm, false, false)
					_bundle(_g((p + wp) * 0.5), p, wp, maxi(4, wires / 2), 1.3)
			prev = p
		else:
			prev = null
		s += every + rng.randf_range(-jitter, jitter)


# --- banners and billboards -------------------------------------------------------------------------------------------

## A red banner across every Hẻm mouth on Nguyễn Văn Tăng, 5 m into the alley.
func _build_banners() -> void:
	var nvt: Array = []
	for si: int in range(_streets.size()):
		if _streets[si]["zone"] == "nvt":
			nvt.append(si)
	if nvt.is_empty():
		return
	var k: int = 0
	for si: int in range(_streets.size()):
		var st: Dictionary = _streets[si]
		if not bool(st["hem"]):
			continue
		var pts: PackedVector2Array = st["pts"]
		for end: int in [0, pts.size() - 1]:
			var e: Vector2 = pts[end]
			var inn: Vector2 = (pts[1] - pts[0]).normalized() if end == 0 else (pts[end - 1] - pts[end]).normalized()
			var close: bool = false
			for ni: int in nvt:
				if absf(_project(ni, e).y) < float(_streets[ni]["w"]) * 0.5 + 6.0:
					close = true
			if not close:
				continue
			var p: Vector2 = e + inn * 9.0
			if _keep.hits(p, 3.0) or not _scoped(p):
				continue
			var across := Vector2(-inn.y, inn.x)
			var hw: float = maxf(2.6, float(st["w"]) * 0.5 + 0.8)
			var g: Geo = _g(p)
			var r: Rect2 = _bn(k % 8)
			g.face(_v3(p + inn * 0.02), -_v3(inn), hw, 4.3, 4.3 + hw * 2.0 / 8.0, r)
			g.face(_v3(p - inn * 0.02), _v3(inn), hw, 4.3, 4.3 + hw * 2.0 / 8.0, r)
			for s: float in [-hw - 0.1, hw + 0.1]:
				g.obox(_v3(p + across * s), _v3(inn), 0.04, 0.04, 0.0, 5.2, _sw(SW_LGREY), _sw(SW_LGREY))
			k += 1
	stats["banners"] = k


## The "Lọ Academy" billboard every 600 m of the route, beside it, facing it.
func _build_billboards() -> void:
	var rp: PackedVector2Array = md.route_points(10.0)
	var acc: float = 300.0
	var n: int = 0
	for i: int in range(1, rp.size()):
		acc += rp[i - 1].distance_to(rp[i])
		if acc < 600.0:
			continue
		var d: Vector2 = (rp[i] - rp[i - 1]).normalized()
		for side: float in [1.0, -1.0]:
			var done: bool = false
			for off: float in [10.0, 13.0, 16.0]:
				var nrm: Vector2 = _left(d) * side
				var p: Vector2 = rp[i] + nrm * off
				if _ground_ok(p, 4.2) and not _keep.hits(p, 6.0):
					_billboard(_g(p), p, -nrm)
					done = true
					break
			if done:
				acc = 0.0
				n += 1
				break
	stats["billboards"] = n


func _billboard(g: Geo, p: Vector2, face: Vector2) -> void:
	var f3: Vector3 = _v3(face)
	g.obox(_v3(p), f3, 4.0, 0.12, 5.0, 7.0, _uv(R_BILL), _sw(SW_DGREY))
	g.face(_v3(p - face * 0.121), -f3, 4.0, 5.0, 7.0, _uv(R_BILL))
	var along := Vector2(face.y, -face.x)
	for s: float in [-2.6, 2.6]:
		g.obox(_v3(p + along * s), f3, 0.15, 0.15, 0.0, 5.0, _sw(SW_DGREY), _sw(SW_DGREY))
	g.obox(_v3(p + face * 0.5), f3, 4.0, 0.3, 4.9, 5.0, _sw(SW_DGREY), _sw(SW_DGREY))


# --- Nguyễn Xiển east, lanes, gaps ------------------------------------------------------------------------------------

## Roadside stalls on the Nguyễn Xiển east side: north of the bridge gap and between it and the gate.
func _build_nx_east() -> void:
	# brief item 5: 6 umbrella stalls, a bánh mì cart, the lit coffee kiosk with plastic stools, two lottery stands and a
	# shipper's bike (Wave 10: the courier asleep on it, SeatedPeople), north of the bridge gap and between it and the gate.
	# North of the bridge the east side is a shophouse strip, so a stall may stand at the kerb before a front when the
	# pavement behind it stays open (2 m to the wall) and no front prop is within 1 m.
	var props := DiscIndex.new(HASH_M)
	for e: Array in placed:
		props.add(e[0], float(e[2]))
	var spots: Array = [[], []]           # 0 north of the bridge, 1 bridge to gate: [p, d, nrm, si, side, s]
	for si: int in range(_streets.size()):
		var st: Dictionary = _streets[si]
		if st["zone"] != "nx":
			continue
		var side: int = _east_side(si)
		var w: float = st["w"]
		var ln: float = st["len"]
		var s: float = 2.0
		while s < ln - 2.0:
			var at: Array = _at(si, s)
			var d: Vector2 = at[1]
			var nrm: Vector2 = _left(d) * float(side)
			var p: Vector2 = (at[0] as Vector2) + nrm * (w * 0.5 + KERB_W + 1.8)
			var key: int = -1
			if p.y > NX_EAST_NORTH_Z and p.y < 90.0:
				key = 0
			elif p.y > 185.0 and p.y < 255.0:
				key = 1
			var ok: bool = key >= 0 and _ground_ok(p, 1.2) and not props.hits(p, 1.0) and not _bld.inside(p + nrm * 2.0, 0)
			if ok and key == 1 and _occ_hit(si, side, s, 2.0):
				ok = false
			if ok:
				(spots[key] as Array).append([p, d, nrm, si, side, s])
				s += 5.0
			else:
				s += 2.0
	# the one-off items first (the gate stretch first), then the stalls alternating from the north; a stretch that runs
	# out of spots hands the rest to the other
	var items: Array = [["kiosk", 1], ["cart", 1], ["lottery", 1], ["lottery", 0], ["bike", 1]]
	for k: int in range(6):
		items.append(["stall", 0 if k % 2 == 0 else 1])
	var plan: Array = [[], []]
	for it: Array in items:
		var want: int = int(it[1])
		if (plan[want] as Array).size() < (spots[want] as Array).size():
			(plan[want] as Array).append(it[0])
		elif (plan[1 - want] as Array).size() < (spots[1 - want] as Array).size():
			(plan[1 - want] as Array).append(it[0])
		else:
			stats["nx_dropped"] = int(stats.get("nx_dropped", 0)) + 1
	var rng := RandomNumberGenerator.new()
	rng.seed = 7700
	var nx_pts: Array = []
	for key: int in [0, 1]:
		var sp: Array = spots[key]
		var n: int = (plan[key] as Array).size()
		for j: int in range(n):
			# spread the items over the stretch's spots
			var e: Array = sp[mini(sp.size() - 1, int((float(j) + 0.5) * float(sp.size()) / float(n)))]
			var what: String = plan[key][j]
			_stall_item(what, e[0], e[1], e[2], rng)
			nx_pts.append(e[0])
			_mark(int(e[3]), int(e[4]), float(e[5]) - 2.0, float(e[5]) + 2.0)
			if what == "stall" and key == 0:
				stats["nx_north_stalls"] = int(stats.get("nx_north_stalls", 0)) + 1
	_side_carts(nx_pts)


## Wave 10 (14.6): the nước mía and cá viên chiên carts beside the bánh mì cart, long side to the road, their fronts
## (new atlas cells) facing it; 1.9 m clear of every other NX item and 1 m of every ground prop.
func _side_carts(nx_pts: Array) -> void:
	if _banhmi.is_empty():
		return
	var p: Vector2 = _banhmi[0]
	var d: Vector2 = _banhmi[1]
	var nrm: Vector2 = _banhmi[2]
	stats["nx_banhmi_at"] = "%.1f %.1f %.2f %.2f" % [p.x, p.y, nrm.x, nrm.y]   # for the shot rows and the report
	var cells: Array = [R_CART_MIA, R_CART_CV]
	var names: Array[String] = ["nx_cart_mia", "nx_cart_cv"]
	var j: int = 0
	for o: float in [2.0, -2.0, 2.6, -2.6, 3.2, -3.2, 3.8, -3.8]:
		if j == 2:
			return
		var q: Vector2 = p + d * o
		if not _ground_ok(q, 0.9) or _occ_free_of(q, nx_pts, 1.9) == false:
			continue
		var clear: bool = true
		for e: Array in placed:
			if (e[0] as Vector2).distance_to(q) < float(e[2]) + 0.8:
				clear = false
				break
		if clear and _put("cart", q, atan2(nrm.x, nrm.y), Color.WHITE, true, 1.0):
			_g(q).face(_v3(q - nrm * 0.41), _v3(-nrm), 0.78, 0.3, 1.08, _uv(cells[j]))
			stats[names[j]] = 1
			nx_pts.append(q)
			j += 1


static func _occ_free_of(q: Vector2, pts: Array, r: float) -> bool:
	for c: Vector2 in pts:
		if c.distance_to(q) < r:
			return false
	return true


func _occ_hit(si: int, side: int, s: float, r: float) -> bool:
	var a: PackedByteArray = _occ_of(si, side)
	for k: int in range(maxi(0, floori(s - r)), mini(a.size(), ceili(s + r) + 1)):
		if a[k] != 0:
			return true
	return false


func _stall_item(what: String, p: Vector2, d: Vector2, nrm: Vector2, rng: RandomNumberGenerator) -> void:
	var g: Geo = _g(p)
	var yaw: float = atan2(d.x, d.y)
	match what:
		"stall":
			_umbrella_stall(g, p, d, nrm, rng.randi_range(0, 13))
			_put("stool", p + nrm * 0.9 + d * 0.6, yaw, _stool_col(rng), true, 0.25)
			_put("stool", p + nrm * 0.9 - d * 0.5, yaw, _stool_col(rng), true, 0.25)
		"cart":
			_put("cart", p, yaw, Color.WHITE, true, 1.0)
			_add_col(p, d, Vector3(1.6, 1.1, 0.8), 0.0)
			g.face(_v3(p + nrm * 0.42, 0.0), _v3(-nrm), 0.75, 1.25, 1.6, _stl(9))
			_banhmi = [p, d, nrm]
		"kiosk":
			var n3: Vector3 = _v3(-nrm)
			g.obox(_v3(p), n3, 1.0, 0.75, 0.0, 2.4, _sw(SW_CREAM), _sw(SW_BROWN))
			g.obox(_v3(p - nrm * 0.2), n3, 1.1, 0.95, 2.4, 2.5, _sw(SW_DGREY), _sw(SW_DGREY))
			g.obox(_v3(p - nrm * 0.82), n3, 1.0, 0.05, 2.55, 3.05, _stl(14), _sw(SW_BLACK))
			# plastic stools beside the kiosk, on the kerb side of its counter
			var stools: int = 0
			for o: Vector2 in [d * 1.5, -d * 1.5, d * 1.5 - nrm * 0.7, -d * 1.5 - nrm * 0.7, d * 2.2, -d * 2.2]:
				if stools < 3 and _put("stool", p + o, yaw + rng.randf_range(-0.4, 0.4), _stool_col(rng), true, 0.25):
					stools += 1
			stats["nx_kiosk_stools"] = stools
			_add_col(p, d, Vector3(2.0, 2.4, 1.5), 0.0)
		"lottery":
			var n3b: Vector3 = _v3(-nrm)
			g.obox(_v3(p), n3b, 0.4, 0.2, 0.0, 1.3, _sw(SW_DGREY), _sw(SW_DGREY))
			g.obox(_v3(p - nrm * 0.05), n3b, 0.42, 0.04, 1.3, 1.62, _stl(15), _sw(SW_RED))
			_put("stool", p - nrm * 0.6, yaw, _stool_col(rng), true, 0.25)
		"bike":   # a shipper's bike parked on the apron, the courier asleep on it (Wave 10, SeatedPeople.SLEEPER)
			if _put("bike", p, yaw, Color(0.2, 0.6, 0.3), true, BIKE_R):
				_add_sitter(SeatedPeople.SLEEPER, Transform3D(Basis(Vector3.UP, yaw), _v3(p, _ground_y(p))), true)
				stats["sit_sleeper"] = int(stats.get("sit_sleeper", 0)) + 1
			_put("box", p - d * 1.2, yaw, Color(0.9, 0.5, 0.12), true, 0.3)   # Wave 10: behind the bike, off its nose
	stats["nx_stalls"] = int(stats.get("nx_stalls", 0)) + 1
	stats["nx_" + what] = int(stats.get("nx_" + what, 0)) + 1


## An umbrella stall: table, umbrella, sign board facing the road.
func _umbrella_stall(g: Geo, p: Vector2, d: Vector2, nrm: Vector2, cell: int) -> void:
	var n3: Vector3 = _v3(-nrm)
	g.obox(_v3(p), n3, 0.8, 0.4, 0.0, 0.85, _sw(SW_LGREY), _sw(SW_DGREY))
	g.face(_v3(p - nrm * 0.41), n3, 0.75, 0.88, 1.18, _stl(cell))
	g.obox(_v3(p - nrm * 0.39), n3, 0.77, 0.01, 0.85, 1.2, _sw(SW_WHITE), _sw(SW_WHITE))
	g.obox(_v3(p + nrm * 0.1), n3, 0.03, 0.03, 0.85, 2.3, _sw(SW_LGREY), _sw(SW_LGREY))
	var col: int = [SW_RED, SW_BLUE, SW_YELLOW, SW_GREEN, SW_ORANGE][posmod(cell, 5)]
	g.cone(_v3(p + nrm * 0.1, 2.0), 1.25, 0.45, 8, _sw(col))


# --- Wave 10: the Street View items of SV13.6 / 13.8 ------------------------------------------------------------------

const SV_200: Vector2 = Vector2(995.0, -195.0)      # NVT "200": the coconut stall (north side), the open sheds (south)
const SV_312: Vector2 = Vector2(1440.0, 8.0)        # NVT "312": the red-pillar hot-pot restaurant, its big shade tree
const SV_GATE: Vector2 = Vector2(565.0, -273.0)     # "173 Hàng Tre": the white sunburst gate, north-east side
const SV_SHED_RUN: Vector2 = Vector2(-22.0, 24.0)   # the open south-side stretch at "200", metres along NVT from the spot


## The SV13.6 / 13.8 items (brief item 3), after the fronts and before the infill and the front dressing, so both keep
## off them (the infill through the occupancy, the ground props through _resv). Each is found from its Street View spot
## on its street; one that finds no free ground is skipped (stat sv_skipped, the test fails on it).
func _build_sv_items() -> void:
	_sv_200()
	_sv_hotpot()
	_sv_gate()


## [si, Vector2(s, offset)] of the street nearest p among those named nm (or with the id), within 40 m; else [].
func _street_near(p: Vector2, nm: String, id: int) -> Array:
	var best: Array = []
	var bd: float = 40.0
	for si: int in range(_streets.size()):
		var st: Dictionary = _streets[si]
		if (nm != "" and str(st["name"]) != nm) or (id != 0 and int(st["id"]) != id):
			continue
		var pr: Vector2 = _project(si, p)
		if absf(pr.y) < bd:
			bd = absf(pr.y)
			best = [si, pr]
	return best


## The side of street si at s whose normal (_left(d) * side) points along want.
func _side_towards(si: int, s: float, want: Vector2) -> int:
	return 1 if _left(_at(si, s)[1]).dot(want) > 0.0 else -1


func _sv_add(kind: String, p: Vector2, r: float) -> void:
	_resv.add(p, r)
	sv_items.append([kind, p])
	stats["sv_" + kind] = int(stats.get("sv_" + kind, 0)) + 1


func _sv_skip(what: String) -> void:
	stats["sv_skipped"] = str(stats.get("sv_skipped", "")) + what + " "


## True when p is clear for an SV item of radius r: free ground, in scope, out of the hard discs.
func _sv_ok(p: Vector2, r: float) -> bool:
	return _scoped(p) and _ground_ok(p, r) and not _in_discs(p, _hard, r)


## NVT "200": the coconut-drink stall under a big beige market umbrella at the north kerb, green coconuts piled on the
## pavement; across the road the south side opens to rusty sheds with blue tarps, big trees and open land behind.
func _sv_200() -> void:
	var hit: Array = _street_near(SV_200, NVT_NAME, 0)
	if hit.is_empty():
		_sv_skip("200")
		return
	var si: int = hit[0]
	var s0: float = (hit[1] as Vector2).x
	var w: float = _streets[si]["w"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 13600
	var north: int = _side_towards(si, s0, Vector2(0.0, -1.0))
	var done: bool = false
	for k: int in range(31):
		var s: float = s0 + float((k + 1) / 2) * (1.0 if k % 2 == 0 else -1.0)
		var at: Array = _at(si, s)
		var d: Vector2 = at[1]
		var nrm: Vector2 = _left(d) * float(north)
		var p: Vector2 = (at[0] as Vector2) + nrm * (w * 0.5 + KERB_W + 1.5)
		if _sv_ok(p, 0.9) and _sv_ok(p + d * 1.4, 0.3) and _sv_ok(p - d * 1.4, 0.3):
			_coconut_stall(_g(p), p, d, nrm, rng)
			_sv_add("coconut", p, 1.9)
			done = true
			break
	if not done:
		_sv_skip("coconut")
	# the south side: no infill lots on the open stretch
	var south: int = -north
	_mark(si, south, s0 + SV_SHED_RUN.x, s0 + SV_SHED_RUN.y)
	var sheds: int = 0
	for o: float in [-14.0, 12.0, -10.0, 16.0, -17.0, 8.0, -6.0, 19.0]:   # two sheds, as near these spots as fits
		if sheds == 2:
			break
		var at: Array = _at(si, s0 + o)
		var d: Vector2 = at[1]
		var nrm: Vector2 = _left(d) * float(south)
		var p: Vector2 = (at[0] as Vector2) + nrm * (w * 0.5 + KERB_W + 5.0)
		var ok: bool = _sv_ok(p, 2.2)
		for c: Vector2 in [d * 2.6 + nrm * 2.0, -d * 2.6 + nrm * 2.0, d * 2.6 - nrm * 2.0, -d * 2.6 - nrm * 2.0,
				d * 2.2 - nrm * 4.2, -d * 2.2 - nrm * 4.2]:
			ok = ok and _sv_ok(p + c, 0.15)
		if ok:
			_rust_shed(_g(p), p, d, nrm, rng)
			_sv_add("shed", p, 3.3)
			sheds += 1
	if sheds < 2:
		_sv_skip("shed")
	for e: Vector2 in [Vector2(-21.0, 3.4), Vector2(-2.0, 4.5), Vector2(19.5, 3.6), Vector2(-7.0, 12.0), Vector2(5.0, 10.0)]:
		var at: Array = _at(si, s0 + e.x)
		var p: Vector2 = (at[0] as Vector2) + _left(at[1]) * float(south) * (w * 0.5 + KERB_W + e.y)
		if _sv_ok(p, 0.7):
			_big_tree(_g(p), p, rng.randf_range(10.0, 13.0), rng.randf_range(4.0, 5.2), rng)
			_add_col(p, at[1], Vector3(0.6, 4.0, 0.6), 0.0)
			_sv_add("tree", p, 0.7)
	# open land: grass tufts and banana plants behind the pavement line
	var s: float = s0 + SV_SHED_RUN.x
	while s < s0 + SV_SHED_RUN.y:
		var at: Array = _at(si, s)
		var p: Vector2 = (at[0] as Vector2) + _left(at[1]) * float(south) * (w * 0.5 + KERB_W + rng.randf_range(3.4, 15.0))
		if _sv_ok(p, 0.5):
			if rng.randf() < 0.18:
				_banana(_g(p), p, rng)
			else:
				_tuft(_g(p), p, rng.randf_range(0.6, 1.3), rng)
		s += rng.randf_range(1.0, 2.2)


## The coconut stall: a table with its sign to the road, a big beige umbrella, green coconuts piled beside it and on
## the table, two stools. nrm points away from the road.
func _coconut_stall(g: Geo, p: Vector2, d: Vector2, nrm: Vector2, rng: RandomNumberGenerator) -> void:
	var n3: Vector3 = _v3(-nrm)
	g.obox(_v3(p), n3, 0.7, 0.4, 0.0, 0.8, _sw(SW_LGREY), _sw(SW_DGREY))
	g.face(_v3(p - nrm * 0.41), n3, 0.66, 0.42, 0.75, _uv(R_COCONUT))
	g.obox(_v3(p + nrm * 0.15), n3, 0.03, 0.03, 0.8, 2.45, _sw(SW_LGREY), _sw(SW_LGREY))
	g.cone(_v3(p + nrm * 0.15, 2.2), 1.85, 0.55, 8, _sw(SW_CREAM))
	for k: int in range(14):     # the pile on the pavement beside the table
		var q: Vector2 = p + d * rng.randf_range(0.95, 1.5) + nrm * rng.randf_range(-0.35, 0.35)
		_coconut(g, q, 0.12 if k < 9 else 0.3, rng)
	for k: int in range(4):      # a few on the table
		_coconut(g, p + d * rng.randf_range(-0.5, 0.5) + nrm * rng.randf_range(-0.2, 0.2), 0.92, rng)
	var yaw: float = atan2(d.x, d.y)
	_put("stool", p - d * 1.2 + nrm * 0.5, yaw, _stool_col(rng), true, 0.25)
	_put("stool", p - d * 1.3 - nrm * 0.4, yaw, _stool_col(rng), true, 0.25)


## One green coconut: a squat double cone, its middle at height y.
func _coconut(g: Geo, q: Vector2, y: float, rng: RandomNumberGenerator) -> void:
	var r: float = rng.randf_range(0.1, 0.13)
	var c: Rect2 = _nat(NAT_LIGHT if rng.randf() < 0.6 else NAT_MID)
	g.cone(_v3(q, y), r, r * 1.1, 5, c)
	g.cone(_v3(q, y), r, -r * 0.9, 5, c)


## A 1-storey shed open to the road (SV13.6 "200"): rusty corrugated back and side walls, a rusty roof sloping back, a
## blue tarp on two poles over the pavement side, boxes and tyres inside; one collider over its back half. nrm points
## away from the road; p is the middle of its 5 x 4 m floor.
func _rust_shed(g: Geo, p: Vector2, d: Vector2, nrm: Vector2, rng: RandomNumberGenerator) -> void:
	var rust: Rect2 = _corr(CORR_RUST)
	var n3: Vector3 = _v3(-nrm)
	g.obox(_v3(p + nrm * 1.95), n3, 2.5, 0.05, 0.0, 2.6, _sw(SW_DGREY), rust)
	for sd: float in [-2.45, 2.45]:
		g.obox(_v3(p + d * sd), _v3(d), 2.0, 0.05, 0.0, 2.6, rust, rust)
	var f0: Vector2 = p - nrm * 2.2
	var b0: Vector2 = p + nrm * 2.2
	for up: Vector3 in [Vector3.UP, Vector3.DOWN]:
		g.quad(_v3(f0 - d * 2.7, 2.85), _v3(f0 + d * 2.7, 2.85), _v3(b0 + d * 2.7, 2.6), _v3(b0 - d * 2.7, 2.6), rust, up)
	for sd: float in [-2.45, 2.45]:          # the front posts under the eave
		g.obox(_v3(f0 + nrm * 0.25 + d * sd), n3, 0.05, 0.05, 0.0, 2.85, _sw(SW_DGREY), _sw(SW_DGREY))
	var t1: Vector2 = p - nrm * 4.2
	for up: Vector3 in [Vector3.UP, Vector3.DOWN]:
		g.quad(_v3(f0 - d * 2.3, 2.7), _v3(f0 + d * 2.3, 2.7), _v3(t1 + d * 2.3, 2.2), _v3(t1 - d * 2.3, 2.2), _nat(NAT_TARP), up)
	for sd: float in [-2.2, 2.2]:
		g.obox(_v3(t1 + d * sd), n3, 0.03, 0.03, 0.0, 2.2, _sw(SW_LGREY), _sw(SW_LGREY))
	g.hquad(_v3(p, 0.03), n3, 2.4, 1.95, _nat(NAT_EARTH), Vector3.UP)     # the earth floor
	for k: int in range(rng.randi_range(2, 3)):
		_put("box", p + nrm * rng.randf_range(0.6, 1.4) + d * rng.randf_range(-1.8, 1.8), rng.randf() * TAU,
			Color(0.92, 0.9, 0.86), true, 0.4)
	_put("tyres", p - nrm * 0.6 + d * 1.7, 0.0, Color.WHITE, true, 0.4)
	_put("bike", p - nrm * 0.9 - d * 1.0, atan2(nrm.x, nrm.y), _paint(rng), true, BIKE_R)
	_add_col(p + nrm * 1.0, d, Vector3(5.0, 2.6, 2.0), 0.0)


## A big shade tree (rain tree / Indian almond, 10-14 m, SV13.6): a trunk, three limbs and three crown clumps, each a
## flat double cone, the canopy about 2 cr across.
func _big_tree(g: Geo, p: Vector2, h: float, cr: float, rng: RandomNumberGenerator) -> void:
	var a: float = rng.randf() * TAU
	var bark: Rect2 = _nat(NAT_BARK)
	var fork: float = h * 0.38
	g.obox(_v3(p), Vector3(cos(a), 0.0, sin(a)), 0.27, 0.27, 0.0, fork, bark, bark)
	var cy: float = h - 3.0
	for k: int in range(4):
		var b: float = a + float(k) * TAU / 4.0 + rng.randf_range(-0.35, 0.35)
		var dir := Vector2(cos(b), sin(b))
		var off: Vector2 = dir * cr * rng.randf_range(0.45, 0.6)
		var side: Vector2 = Vector2(-dir.y, dir.x)
		var y: float = cy + rng.randf_range(-0.6, 0.6)
		for wnt: Vector3 in [_v3(side), _v3(-side)]:     # the limb, a ribbon from the fork out under the clump
			g.quad(_v3(p - side * 0.2, fork - 0.4), _v3(p + side * 0.2, fork - 0.4), _v3(p + off * 0.85 + side * 0.09, y - 0.8),
				_v3(p + off * 0.85 - side * 0.09, y - 0.8), bark, wnt)
		var leaf: Rect2 = _nat([NAT_DARK, NAT_MID, NAT_OLIVE, NAT_DARK][k])
		var r: float = cr * rng.randf_range(0.55, 0.7)
		g.cone(_v3(p + off, y), r, rng.randf_range(2.4, 3.2), 9, leaf)
		g.cone(_v3(p + off, y), r, -rng.randf_range(1.4, 2.0), 9, leaf)
	g.cone(_v3(p, h - 2.6), cr * 0.6, 2.6, 9, _nat(NAT_MID))         # the crown's middle
	g.cone(_v3(p, h - 2.6), cr * 0.6, -1.6, 9, _nat(NAT_MID))


## NVT "312": the red-pillar hot-pot restaurant with a dark fascia, on the nearest real front with room for its porch,
## and a big shade tree at the kerb beside it.
func _sv_hotpot() -> void:
	var best: Dictionary = {}
	var bd: float = 25.0
	for f: Dictionary in _fronts:
		if bool(f["infill"]) or bool(f["skin"]) or str(f["zone"]) != "nvt":
			continue
		if float(f["free"]) < 3.0 or float(f["len"]) < 6.0:
			continue
		var mid: Vector2 = (f["a"] + f["c"]) * 0.5
		if mid.distance_to(SV_312) < bd and not _in_discs(mid, _hard, 8.0) and _scoped(mid):
			bd = mid.distance_to(SV_312)
			best = f
	if best.is_empty():
		_sv_skip("hotpot")
		return
	var f: Dictionary = best
	f["sv"] = "hotpot"
	var a: Vector2 = f["a"]
	var c: Vector2 = f["c"]
	var n: Vector2 = f["n"]
	var dir: Vector2 = f["dir"]
	var ln: float = f["len"]
	var own: int = f["bid"]
	var mid: Vector2 = (a + c) * 0.5
	var g: Geo = _g(mid)
	var n3: Vector3 = _v3(n)
	var dep: float = clampf(float(f["free"]) - 0.8, 1.8, 3.0)
	var hw: float = ln * 0.5
	# the porch: a dark roof on red pillars, the fascia board across its road edge
	g.slab(_v3(mid + n * dep * 0.5, 3.3), n3, hw, dep * 0.5, 0.15, _sw(SW_DGREY))
	var np: int = maxi(2, roundi(ln / 3.0) + 1)
	for k: int in range(np):
		var inset: float = 0.2 if k == 0 else (-0.2 if k == np - 1 else 0.0)
		var q: Vector2 = a.lerp(c, float(k) / float(np - 1)) + dir * inset + n * (dep - 0.18)
		g.obox(_v3(q), n3, 0.17, 0.17, 0.0, 3.3, _sw(SW_RED), _sw(SW_RED))
		g.obox(_v3(q), n3, 0.21, 0.21, 0.0, 0.35, _sw(SW_DGREY), _sw(SW_DGREY))
	g.obox(_v3(mid + n * dep), n3, hw, 0.08, 3.3, 4.65, _sw(SW_BLACK), _sw(SW_BLACK))
	var fw: float = minf(hw - 0.15, 2.5)
	g.face(_v3(mid + n * (dep + 0.09)), n3, fw, 3.98 - fw * 0.25, 3.98 + fw * 0.25, _uv(R_HOTPOT))
	g.face(_v3(mid + n * 0.06), n3, hw, 0.0, 3.3, _sw(SW_DGREY))   # the dim dining room behind the pillars
	var rng := RandomNumberGenerator.new()
	rng.seed = 31200
	for o: float in [-1.6, 1.6]:
		_put("set", mid + n * 1.3 + dir * o, atan2(dir.x, dir.y), _stool_col(rng), true, 1.3, own)
	_sv_add("hotpot", mid + n * dep * 0.5, 0.1)
	# the big shade tree at the kerb, beside the porch (first spot that is free)
	var kerb: float = float(f["free"]) - 0.7
	for o: float in [hw + 1.8, -hw - 1.8, hw + 3.5, -hw - 3.5, hw - 0.6, -hw + 0.6]:
		var q: Vector2 = mid + n * kerb + dir * o
		if _sv_ok(q, 0.5):
			_big_tree(_g(q), q, 13.0, 5.2, rng)
			_add_col(q, dir, Vector3(0.6, 4.0, 0.6), 0.0)
			_sv_add("tree", q, 0.7)
			stats["sv_hotpot_tree"] = 1
			break
	if not stats.has("sv_hotpot_tree"):
		_sv_skip("hotpot_tree")


## "173 Hàng Tre": the white metal gate with the sunburst tops between two concrete pillars, low cream walls either side,
## on the north-east side of the lane, with its own keep-out.
func _sv_gate() -> void:
	var hit: Array = _street_near(SV_GATE, "", HANG_TRE_ID)
	if hit.is_empty():
		_sv_skip("gate")
		return
	var si: int = hit[0]
	var s0: float = (hit[1] as Vector2).x
	var w: float = _streets[si]["w"]
	var ne: int = _side_towards(si, s0, Vector2(0.7, -0.7))
	for k: int in range(25):
		var s: float = s0 + float((k + 1) / 2) * (1.0 if k % 2 == 0 else -1.0)
		var at: Array = _at(si, s)
		var d: Vector2 = at[1]
		var nrm: Vector2 = _left(d) * float(ne)
		var off: float = w * 0.5 + 1.3
		while off < w * 0.5 + 8.0 and _in_footway((at[0] as Vector2) + nrm * off, 0.45):
			off += 0.25           # the property line is behind the footway MapBuilder draws
		var p: Vector2 = (at[0] as Vector2) + nrm * off
		var ok: bool = _sv_ok(p, 0.3)
		for o: float in [-2.0, -1.0, 1.0, 2.0, -3.6, 3.6]:
			ok = ok and _sv_ok(p + d * o, 0.25)
		if not ok:
			continue
		var g: Geo = _g(p)
		var n3: Vector3 = _v3(-nrm)       # faces the lane
		var conc: Rect2 = _sw(SW_LGREY)
		for o: float in [-1.85, 1.85]:
			g.obox(_v3(p + d * o), n3, 0.2, 0.2, 0.0, 2.65, conc, conc)
			g.obox(_v3(p + d * o), n3, 0.26, 0.26, 2.65, 2.8, _sw(SW_WHITE), _sw(SW_WHITE))
		g.face(_v3(p - nrm * 0.02), n3, 1.62, 0.04, 2.47, _uv(R_GATE))
		g.face(_v3(p + nrm * 0.02), -n3, 1.62, 0.04, 2.47, _uv(R_GATE))
		for o: float in [-2.9, 2.9]:      # the low cream walls either side
			g.obox(_v3(p + d * o), n3, 0.85, 0.1, 0.0, 1.7, _sw(SW_CREAM), _sw(SW_CREAM))
		_add_col(p, d, Vector3(7.6, 2.4, 0.4), 0.0)
		_mark(si, ne, s - 4.0, s + 4.0)
		_sv_add("gate", p, 2.6)
		return
	_sv_skip("gate")


func _build_lanes_places() -> void:
	for si: int in range(_streets.size()):
		if _abort:
			return
		var st: Dictionary = _streets[si]
		var id: int = st["id"]
		if id != SO12_ID and id != HANG_TRE_ID:
			continue
		var pts: PackedVector2Array = st["pts"]
		var d: Vector2 = (pts[pts.size() - 1] - pts[0]).normalized()
		var rng := RandomNumberGenerator.new()
		rng.seed = id % 100000
		for side: int in [1, -1]:
			var nrm: Vector2 = _left(d) * float(side)
			var ne_side: bool = nrm.x > 0.0 and nrm.y < 0.0
			var se_side: bool = nrm.x > 0.0 and nrm.y > 0.0
			for gap: Vector2 in _gaps(si, side, 6.0):
				if id == SO12_ID:
					if se_side:
						_block_wall(si, side, gap, rng)
					else:
						_shed(si, side, gap, rng)
				elif ne_side:
					_shacks(si, side, gap, rng)
				else:
					_scrub(si, side, gap, rng)


## A grey block wall along the gap, 2 m tall, 2.5 m behind the kerb.
func _block_wall(si: int, side: int, gap: Vector2, _rng: RandomNumberGenerator) -> void:
	var w: float = _streets[si]["w"]
	_along(si, side, gap, w * 0.5 + KERB_W + 2.5, 2.0, func(g: Geo, p: Vector2, q: Vector2, nrm: Vector2) -> void:
		var c: Vector2 = (p + q) * 0.5
		var d: Vector2 = (q - p)
		g.obox(_v3(c), _v3(-nrm), d.length() * 0.5, 0.1, 0.0, 2.0, _sw(SW_LGREY), _sw(SW_LGREY))
		g.obox(_v3(c), _v3(-nrm), d.length() * 0.5, 0.14, 2.0, 2.1, _sw(SW_DGREY), _sw(SW_DGREY)))
	_mark(si, side, gap.x, gap.y)


## A blue corrugated shed (6 x 5 x 3 m, one collider) in the gap, the rest fenced.
func _shed(si: int, side: int, gap: Vector2, rng: RandomNumberGenerator) -> void:
	var st: Dictionary = _streets[si]
	var w: float = st["w"]
	if gap.y - gap.x >= 8.0 and int(stats.get("sheds", 0)) < 2:
		var s: float = (gap.x + gap.y) * 0.5
		var at: Array = _at(si, s)
		var d: Vector2 = at[1]
		var nrm: Vector2 = _left(d) * float(side)
		var p: Vector2 = (at[0] as Vector2) + nrm * (w * 0.5 + KERB_W + 2.0 + 2.5)
		if _ground_ok(p, 2.6) and _ground_ok(p + d * 2.8, 0.2) and _ground_ok(p - d * 2.8, 0.2):
			var g: Geo = _g(p)
			var n3: Vector3 = _v3(-nrm)
			var corr: Rect2 = _corr(CORR_BLUE, 0.0, 1.0, 0.0, 1.0)
			g.obox(_v3(p), n3, 3.0, 2.5, 0.0, 3.0, corr, corr)
			g.slab(_v3(p, 3.0), n3, 3.3, 2.9, 0.5, _corr(CORR_BLUE))
			g.face(_v3(p - nrm * 2.51), n3, 1.4, 0.0, 2.6, _corr(CORR_GREEN, 0.0, 1.0, 0.0, 1.0))   # roll-up shutter
			g.face(_v3(p - nrm * 2.53), n3, 2.4, 2.65, 3.25, _bd(31))   # VẬT LIỆU XÂY DỰNG
			_add_col(p, d, Vector3(6.0, 3.0, 5.0), 0.0)
			stats["sheds"] = int(stats.get("sheds", 0)) + 1
			_mark(si, side, gap.x, gap.y)
			return
	_fence(si, side, gap, rng)


## Hàng Tre repair shacks: rust shacks with blue tarps, white boxes, tyres, a RỬA XE lightbox.
func _shacks(si: int, side: int, gap: Vector2, rng: RandomNumberGenerator) -> void:
	var st: Dictionary = _streets[si]
	var w: float = st["w"]
	var s: float = gap.x + 2.0
	while s < gap.y - 2.0:
		var at: Array = _at(si, s)
		var d: Vector2 = at[1]
		var nrm: Vector2 = _left(d) * float(side)
		var p: Vector2 = (at[0] as Vector2) + nrm * (w * 0.5 + KERB_W + 3.2)
		if int(stats.get("shacks", 0)) >= 6:
			_scrub(si, side, Vector2(s, gap.y), rng)
			return
		if _ground_ok(p, 1.8):
			var g: Geo = _g(p)
			var n3: Vector3 = _v3(-nrm)
			var corr: Rect2 = _corr(CORR_RUST)
			# three walls, the road side open
			g.obox(_v3(p + nrm * 1.45), n3, 1.7, 0.05, 0.0, 2.6, corr, corr)
			for sd: float in [-1.7, 1.7]:
				g.obox(_v3(p + d * sd), _v3(d), 1.5, 0.05, 0.0, 2.6, corr, corr)
			g.face(_v3(p + nrm * 1.38), n3, 1.65, 0.0, 2.5, _sw(SW_DGREY))
			g.slab(_v3(p - nrm * 0.4, 2.75), n3, 2.0, 2.3, 0.4, _sw(SW_BLUE))
			for k: int in range(rng.randi_range(1, 3)):
				_put("box", p - nrm * rng.randf_range(1.6, 2.2) + d * rng.randf_range(-1.4, 1.4), rng.randf() * TAU,
					Color(0.95, 0.95, 0.95), true, 0.4)
			_put("tyres", p - nrm * 1.2 + d * 1.2, 0.0, Color.WHITE, true, 0.4)
			if int(stats.get("shacks", 0)) == 0:
				_lightbox(g, p - nrm * 1.6 + d * 1.75, -nrm, d, 2.8, 5.0, 6)
			stats["shacks"] = int(stats.get("shacks", 0)) + 1
			s += rng.randf_range(5.0, 8.0)
		else:
			s += 2.0
	_mark(si, side, gap.x, gap.y)


## Scrub tufts and banana plants on overgrown land.
func _scrub(si: int, side: int, gap: Vector2, rng: RandomNumberGenerator) -> void:
	var w: float = _streets[si]["w"]
	var s: float = gap.x
	while s < gap.y:
		var at: Array = _at(si, s)
		var nrm: Vector2 = _left(at[1]) * float(side)
		var p: Vector2 = (at[0] as Vector2) + nrm * (w * 0.5 + KERB_W + rng.randf_range(2.0, 7.0))
		if _ground_ok(p, 0.6):
			if rng.randf() < 0.3:
				_banana(_g(p), p, rng)
			else:
				_tuft(_g(p), p, rng.randf_range(0.7, 1.5), rng)
		s += rng.randf_range(1.5, 3.0)
	_mark(si, side, gap.x, gap.y)


## A grass tuft: five leaning blades (Wave 10: blades in the nature greens, the crossed squares read as green boxes).
func _tuft(g: Geo, p: Vector2, h: float, rng: RandomNumberGenerator) -> void:
	var uc: Vector2 = _nat([NAT_MID, NAT_OLIVE, NAT_GRASS, NAT_LIGHT][rng.randi_range(0, 3)]).get_center()
	var a: float = rng.randf() * PI
	for k: int in range(5):
		var b: float = a + float(k) * PI / 5.0 + rng.randf_range(-0.2, 0.2)
		var d := Vector2(cos(b), sin(b))
		var nn: Vector3 = _v3(Vector2(-d.y, d.x))
		var tip: Vector3 = _v3(p + Vector2(-d.y, d.x) * rng.randf_range(-0.35, 0.35) * h + d * rng.randf_range(-0.2, 0.2) * h,
			h * rng.randf_range(0.7, 1.0))
		for wnt: Vector3 in [nn, -nn]:
			g.tri(_v3(p - d * h * 0.2), _v3(p + d * h * 0.2), tip, uc, uc, uc, wnt, Color.WHITE)
	stats["tufts"] = int(stats.get("tufts", 0)) + 1


func _banana(g: Geo, p: Vector2, rng: RandomNumberGenerator) -> void:
	g.obox(_v3(p), Vector3.FORWARD, 0.12, 0.12, 0.0, 2.2, _sw(SW_MINT), _sw(SW_BROWN))
	var r: Rect2 = _sw(SW_GREEN)
	for k: int in range(5):
		var a: float = float(k) * TAU / 5.0 + rng.randf()
		var d := Vector2(cos(a), sin(a))
		var tip: Vector2 = p + d * 1.6
		var side := Vector2(-d.y, d.x) * 0.3
		g.quad(_v3(p + side * 0.3, 2.2), _v3(p - side * 0.3, 2.2), _v3(tip - side, 1.9), _v3(tip + side, 1.9), r, Vector3.UP)
		g.quad(_v3(p + side * 0.3, 2.2), _v3(p - side * 0.3, 2.2), _v3(tip - side, 1.9), _v3(tip + side, 1.9), r, Vector3.DOWN)


## Fence pieces (or any piece builder) along a gap of street si at a fixed offset, about 1.5 m per piece; each piece
## kept when both ends are free ground.
func _along(si: int, side: int, gap: Vector2, off: float, piece: float, emit: Callable, avoid: Array = []) -> int:
	var n: int = 0
	var s: float = gap.x + 0.5
	while s + piece <= gap.y - 0.5:
		var a0: Array = _at(si, s)
		var a1: Array = _at(si, s + piece)
		var nrm: Vector2 = _left(a0[1]) * float(side)
		var nrm1: Vector2 = _left(a1[1]) * float(side)
		var p: Vector2 = (a0[0] as Vector2) + nrm * off
		var q: Vector2 = (a1[0] as Vector2) + nrm1 * off
		var clear: bool = true
		for d: Array in avoid:
			if p.distance_to(d[0]) < float(d[1]) or q.distance_to(d[0]) < float(d[1]):
				clear = false
		if clear and _scoped(p) and _ground_ok(p, 0.15) and _ground_ok(q, 0.15) and _ground_ok((p + q) * 0.5, 0.15):
			emit.call(_g(p), p, q, nrm)
			n += 1
		s += piece
	return n


## A corrugated fence 2.2 m tall at the building line of a gap; a gate on 30 %, a "CẤM ĐỔ RÁC" board on 20 %, the
## drilling stencil on 25 %, shrub tufts behind.
func _fence(si: int, side: int, gap: Vector2, rng: RandomNumberGenerator) -> void:
	var st: Dictionary = _streets[si]
	var w: float = st["w"]
	var off: float = w * 0.5 + KERB_W + 4.0
	var corr: int = [CORR_RUST, CORR_BLUEGREEN, CORR_GREEN, CORR_BLUE, CORR_BLUE][rng.randi_range(0, 4)]
	var gate_at: float = (gap.x + gap.y) * 0.5 if rng.randf() < 0.3 else -100.0
	var notice: bool = rng.randf() < 0.2
	var stencil: bool = rng.randf() < 0.25
	var state: Dictionary = {"k": 0}
	var me: StreetLayer = self
	var n: int = _along(si, side, gap, off, 1.5, func(g: Geo, p: Vector2, q: Vector2, nrm: Vector2) -> void:
		var c: Vector2 = (p + q) * 0.5
		var hw: float = p.distance_to(q) * 0.5
		var s_here: float = me._project(si, c).x
		var n3: Vector3 = _v3(-nrm)
		if absf(s_here - gate_at) < 1.6:
			g.face(_v3(c), n3, hw, 0.0, 2.1, _sw(SW_BLUE))
			g.face(_v3(c), -n3, hw, 0.0, 2.1, _sw(SW_BLUE))
		else:
			g.face(_v3(c), n3, hw, 0.0, 2.2, _corr(corr))
			g.face(_v3(c), -n3, hw, 0.0, 2.2, _corr(corr))
		var k: int = state["k"]
		if k == 2 and notice:
			g.face(_v3(c - nrm * 0.03), n3, 0.9, 1.0, 1.9, _uv(R_NOTICE))
		if k == 4 and stencil:
			g.face(_v3(c - nrm * 0.03), n3, 0.75, 0.6, 1.35, _uv(R_STENCIL))
		if k % 2 == 0:
			me._tuft(g, c + nrm * 1.2, 1.1, rng)
		state["k"] = k + 1, _fence_avoid)
	if n > 0:
		stats["fences"] = int(stats.get("fences", 0)) + 1
		stats["fence_m"] = float(stats.get("fence_m", 0.0)) + 1.5 * float(n)
	_mark(si, side, gap.x, gap.y)


## Real gaps stay gaps: every Nguyễn Xiển frontage gap of 8 m or more gets a fence.
func _build_gap_fences() -> void:
	# the VGP gate's open forecourt (paved, lamps, the landmarks' lawn and beds) is no frontage gap: no fence within
	# GATE_FENCE_CLEAR of the gate (the rs_gate view stood inside one)
	var gate: Variant = md.landmark("vgp_gate")
	if gate is Array:
		_fence_avoid = [[Vector2(float(gate[0]), float(gate[1])), GATE_FENCE_CLEAR]]
	for si: int in range(_streets.size()):
		if _abort:
			return
		var st: Dictionary = _streets[si]
		if st["zone"] != "nx":
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = 4400 + int(st["id"]) % 100000
		for side: int in [1, -1]:
			for gap: Vector2 in _gaps(si, side, 8.0):
				_fence(si, side, gap, rng)


# --- Ginza forecourt --------------------------------------------------------------------------------------------------

func _build_ginza() -> void:
	var gid: Variant = md.landmark("ginza_block")
	if gid == null:
		return
	var best: Dictionary = {}
	for f: Dictionary in _fronts:
		if int(f["bid"]) == int(gid) and (best.is_empty() or float(f["len"]) > float(best["len"])):
			best = f
	if best.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 1502
	var a: Vector2 = best["a"]
	var dir: Vector2 = best["dir"]
	var n: Vector2 = best["n"]
	var ln: float = best["len"]
	var free: float = best["free"]
	var row2: float = minf(4.6, free - 1.4)
	for k: int in range(8):
		var u: float = ln * (0.15 + 0.7 * float(k / 2) / 3.0)
		var off: float = 2.4 if k % 2 == 0 else row2
		_put("set", a + dir * u + n * off, atan2(dir.x, dir.y), _stool_col(rng), true, 1.2, int(gid))
	for k: int in range(6):
		_put("aboard", a + dir * (ln * (0.1 + 0.16 * float(k))) + n * 1.0, atan2(dir.x, dir.y), Color.WHITE, true, 0.4, int(gid))
	stats["ginza"] = 1


# --- Nguyễn Văn Tăng infill -------------------------------------------------------------------------------------------

## Shophouse lots in the free frontage of Nguyễn Văn Tăng (SV13.6): 3.5 to 6 m wide, 1 to 3 storeys, an alley gap every
## 30 to 60 m, MapBuilder's own shophouse facade; one box collider per straight run.
func _build_infill() -> void:
	var walls_mat: Material = null
	for si: int in range(_streets.size()):
		if _abort:
			return
		var st: Dictionary = _streets[si]
		if st["zone"] != "nvt":
			continue
		var w: float = st["w"]
		var off: float = w * 0.5 + KERB_W + 3.0
		for side: int in [1, -1]:
			var rng := RandomNumberGenerator.new()
			rng.seed = int(st["id"]) % 100000 + side * 31
			var occ: PackedByteArray = _occ_of(si, side)
			var s: float = 3.0
			var next_alley: float = rng.randf_range(30.0, 60.0)
			var run: Array = []
			var ln: float = st["len"]
			while s < ln - 6.0:
				var lw: float = rng.randf_range(3.5, 6.0)
				if _occ_busy(occ, s + 1.0, s + lw):
					_close_run(run, si, side)
					run = []
					s += 1.0
					continue
				var at: Array = _at(si, s + lw * 0.5)
				var d: Vector2 = at[1]
				var nrm: Vector2 = _left(d) * float(side)
				var fc: Vector2 = (at[0] as Vector2) + nrm * off
				var lot: PackedVector2Array = PackedVector2Array()
				for depth: float in [9.0, 6.0]:
					var q := PackedVector2Array([fc - d * lw * 0.5, fc + d * lw * 0.5, fc + d * lw * 0.5 + nrm * depth,
						fc - d * lw * 0.5 + nrm * depth])
					if _lot_ok(q, fc, nrm, depth):
						lot = q
						break
				if lot.is_empty():
					_close_run(run, si, side)
					run = []
					s += 1.0
					continue
				if not run.is_empty():
					var pd: Vector2 = run[run.size() - 1]["d"]
					if pd.dot(d) < cos(deg_to_rad(8.0)):
						_close_run(run, si, side)
						run = []
				var lv: int = 1
				var r: float = rng.randf()
				if r > 0.25:
					lv = 2
				if r > 0.8:
					lv = 3
				var lot_e: Dictionary = _emit_lot(lot, lv, fc, d, nrm, lw, walls_mat, si, side)
				run.append(lot_e)
				_mark(si, side, s + 0.6, s + lw - 0.6)
				s += lw
				next_alley -= lw
				if next_alley <= 0.0:
					_close_run(run, si, side)
					run = []
					s += rng.randf_range(3.0, 4.0)
					next_alley = rng.randf_range(30.0, 60.0)
			_close_run(run, si, side)


func _occ_busy(occ: PackedByteArray, s0: float, s1: float) -> bool:
	for k: int in range(maxi(0, floori(s0)), mini(occ.size(), ceili(s1) + 1)):
		if occ[k] != 0:
			return true
	return false


## A lot is free: no carriageway, building, water, park / campus / pool area or keep-clear at its corners, its centre and
## its front middle; in scope.
func _lot_ok(q: PackedVector2Array, fc: Vector2, nrm: Vector2, depth: float) -> bool:
	var probes: Array = [fc + nrm * 0.3, fc + nrm * depth * 0.5, fc + nrm * (depth - 0.3)]
	var cen: Vector2 = (q[0] + q[2]) * 0.5
	for k: int in range(4):
		probes.append(q[k].lerp(cen, 0.08))
	for p: Vector2 in probes:
		if not _scoped(p) or MapBuilder._near_carriageway(p, 0.6) or _bld.inside(p, 0) or MapBuilder._in_water(p):
			return false
		if _areas.inside(p, 0) or _keep.hits(p, 0.0):
			return false
	return not _keep.poly_hits(q)   # review M6: a small disc between the probes of a deep lot


func _emit_lot(lot: PackedVector2Array, lv: int, fc: Vector2, d: Vector2, nrm: Vector2, lw: float, walls_mat: Material, si: int, side: int) -> Dictionary:
	_infill_n += 1
	var id: int = INFILL_ID0 + _infill_n
	var h: float = float(lv) * 3.4
	var key := Vector2i(floori(fc.x / CELL_M), floori(fc.y / CELL_M))
	if not _infill_batches.has(key):
		_infill_batches[key] = [MapBuilder.Batch.new(), MapBuilder.Batch.new(), MapBuilder.Batch.new()]
	var bs: Array = _infill_batches[key]
	var walls: MapBuilder.Batch = bs[0]
	MapBuilder._shop_batch(walls, "shophouse", id)
	MapBuilder._emit_building(walls, bs[1], bs[2], lot, [], "shophouse", lv, h, MapBuilder._msft_bay(id, "shophouse"))
	_bld.add(lot, id)
	stats["lots"] = _infill_n
	var st: Dictionary = _streets[si]
	var f: Dictionary = {"a": lot[0], "c": lot[1], "n": -nrm, "dir": d, "len": lw, "si": si,
		"t": float(st["w"]) * 0.5 + KERB_W + 3.0, "free": 3.0, "bid": id, "edge": 0, "height": h, "levels": lv,
		"zone": "nvt", "skin": false, "msft": false, "infill": true, "side": side}
	# the front polygon edge must face the road: lot[0] -> lot[1] runs along d with the lot on the nrm side
	_fronts.append(f)
	return {"fc": fc, "d": d, "nrm": nrm, "lw": lw, "h": h}


## One box collider over a straight run of lots.
func _close_run(run: Array, _si: int, _side: int) -> void:
	if run.is_empty():
		return
	var first: Dictionary = run[0]
	var last: Dictionary = run[run.size() - 1]
	var d: Vector2 = first["d"]
	var nrm: Vector2 = first["nrm"]
	var a: Vector2 = (first["fc"] as Vector2) - d * float(first["lw"]) * 0.5
	var b: Vector2 = (last["fc"] as Vector2) + d * float(last["lw"]) * 0.5
	var hmax: float = 0.0
	for e: Dictionary in run:
		hmax = maxf(hmax, float(e["h"]))
	var c: Vector2 = (a + b) * 0.5 + nrm * 3.0
	var ln: float = a.distance_to(b)
	_infill_cols.append([Transform3D(Basis(Vector3.UP, atan2(d.x, d.y) - PI * 0.5), _v3(c, hmax * 0.5)), Vector3(ln, hmax, 6.0)])


# --- night market -----------------------------------------------------------------------------------------------------

const TRUCK_HW: float = 2.5   # the market food truck's half length (x) and half width (z)
const TRUCK_HD: float = 1.1


## The Light Park night market: 60 stalls (40 in "phố thưa"), red canopies, umbrellas, three food trucks, string lights;
## night only (group vice_neon); never on a carriageway, 8 m clear of the bus stops.
func _build_market() -> void:
	var rect: Variant = md.landmark("night_market")
	if not (rect is Array) or (rect as Array).size() < 4:
		return
	var r: Array = rect
	var x0: float = float(r[0])
	var z0: float = float(r[1])
	var x1: float = float(r[2])
	var z1: float = float(r[3])
	var base := Geo.new()
	var extra := Geo.new()
	var bulbs := Geo.new()
	var bulbs_x := Geo.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3850
	var spots: Array = []
	var z: float = z0 + 3.0
	while z < z1 - 2.0:
		if _abort:
			return
		var x: float = x0 + 2.5
		while x < x1 - 2.0:
			var p := Vector2(x, z)
			if _ground_ok(p, 1.6) and not MapBuilder._near_carriageway(p, 2.0):
				# the apron and the lawn edge first (brief: "on aprons and lawn edges"): rank by distance to the road
				var m: float = 2.0
				while m < 40.0 and not MapBuilder._near_carriageway(p, m):
					m += 2.0
				spots.append([m, z, x, p])
			x += 4.2
		z += 6.0
	spots.sort_custom(_spot_before)
	var stalls: int = 0
	var trucks: int = 0
	var truck_at: PackedStringArray = []
	for i: int in range(spots.size()):
		if _abort:
			return
		if stalls >= 60:
			break
		var p: Vector2 = spots[i][3]
		# one stall in three is an extra (phố đông only), so phố thưa thins the market instead of cutting rows off
		# a truck is 5 x 2.2 m: Wave 10, every corner and side 0.5 m clear of the kerb and every wall, pulled in across its
		# row (up to 2 m, rows are 6 m apart) when the spot itself leaves a corner on the kerb
		var tq: Vector2 = _truck_spot(p) if trucks < 3 and i % 9 == 4 else Vector2(INF, INF)
		var truck: bool = tq.x != INF
		if truck:
			p = tq
			truck_at.append("%.2f %.2f" % [p.x, p.y])
		var is_extra: bool = stalls % 3 == 2 and not truck
		var g: Geo = extra if is_extra else base
		if truck:
			g.obox(_v3(p), Vector3.BACK, 2.5, 1.1, 0.35, 2.95, _stl(rng.randi_range(0, 13)), _sw([SW_WHITE, SW_YELLOW, SW_LBLUE][trucks]))
			for s: float in [-1.6, 1.6]:
				g.obox(_v3(p + Vector2(s, 0.0)), Vector3.BACK, 0.35, 1.0, 0.0, 0.35, _sw(SW_BLACK), _sw(SW_BLACK))
			trucks += 1
		else:
			g.obox(_v3(p), Vector3.BACK, 0.9, 0.45, 0.0, 0.85, _sw(SW_LGREY), _sw(SW_DGREY))
			g.face(_v3(p + Vector2(0.0, 0.46)), Vector3.BACK, 0.85, 0.88, 1.2, _stl(rng.randi_range(0, 13)))
			if rng.randf() < 0.75:
				g.slab(_v3(p, 2.5), Vector3.BACK, 1.25, 1.0, 0.25, _sw(SW_RED))
				for s: Vector2 in [Vector2(-1.2, -0.95), Vector2(1.2, -0.95), Vector2(-1.2, 0.95), Vector2(1.2, 0.95)]:
					g.obox(_v3(p + s), Vector3.BACK, 0.03, 0.03, 0.0, 2.5, _sw(SW_LGREY), _sw(SW_LGREY))
			else:
				g.obox(_v3(p - Vector2(0.0, 0.3)), Vector3.BACK, 0.03, 0.03, 0.85, 2.3, _sw(SW_LGREY), _sw(SW_LGREY))
				g.cone(_v3(p - Vector2(0.0, 0.3), 2.0), 1.3, 0.45, 8, _sw([SW_BLUE, SW_YELLOW, SW_GREEN][rng.randi_range(0, 2)]))
			stalls += 1
		# string lights over the stall, shown with it
		var bg: Geo = bulbs_x if is_extra else bulbs
		for k: int in range(5):
			var bp: Vector2 = p + Vector2(-2.0 + float(k) * 1.0, 1.3)
			bg.obox(_v3(bp), Vector3.BACK, 0.06, 0.06, 2.75 - 0.15 * absf(float(k) - 2.0), 2.87 - 0.15 * absf(float(k) - 2.0), Rect2(), Rect2())
	_market_geo = [base, extra, bulbs, bulbs_x]
	stats["market_stalls"] = stalls
	stats["market_base"] = stalls - stalls / 3
	stats["market_trucks"] = trucks
	stats["market_truck_at"] = "; ".join(truck_at)


## Wave 10: the food truck's footprint points (its 5 x 2.2 m box: the corners, the ends and the sides) around p.
static func truck_points(p: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for x: float in [-TRUCK_HW, 0.0, TRUCK_HW]:
		for z: float in [-TRUCK_HD, 0.0, TRUCK_HD]:
			out.append(p + Vector2(x, z))
	return out


## Wave 10: the spot nearest p (p itself, then 0.5 .. 2 m across the row) where every footprint point of the truck is on
## free ground 0.5 m from a carriageway (_ground_ok r 0.35 + its 0.15); INF when none.
func _truck_spot(p: Vector2) -> Vector2:
	for d: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5, 2.0, -2.0]:
		var q: Vector2 = p + Vector2(0.0, d)
		var ok: bool = true
		for t: Vector2 in truck_points(q):
			if not _ground_ok(t, 0.35):
				ok = false
				break
		if ok:
			return q
	return Vector2(INF, INF)


## Market spots [road distance, z, x, point]: nearest the road first, then by row and column.
static func _spot_before(u: Array, v: Array) -> bool:
	if float(u[0]) != float(v[0]):
		return float(u[0]) < float(v[0])
	if float(u[1]) != float(v[1]):
		return float(u[1]) < float(v[1])
	return float(u[2]) < float(v[2])


static func _bulb_material() -> StandardMaterial3D:
	if _bulb_mat != null:
		return _bulb_mat
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.85, 0.5)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.emission_enabled = true
	m.emission = Color(1.0, 0.78, 0.4)
	m.emission_energy_multiplier = BULB_K * ViceStyle.sign_energy
	_bulb_mat = m
	return m


# --- POI signs --------------------------------------------------------------------------------------------------------

## Every owned POI: its display name on a board on the nearest front (POI_FRONT_M), else a board on posts at the POI.
func _build_poi_signs() -> void:
	var n: int = 0
	for p: Dictionary in md.pois():
		if _abort:
			return
		if not _owns(p):
			continue
		var text: String = str(p.get("display", ""))
		if text == "":
			text = str(p.get("name", ""))
		var q := Vector2(float(p.get("x", 0.0)), float(p.get("z", 0.0)))
		var best: Dictionary = {}
		var bd: float = POI_FRONT_M
		for f: Dictionary in _fronts:
			var fa: Vector2 = f["a"]
			var fc: Vector2 = f["c"]
			var cp: Vector2 = Geometry2D.get_closest_point_to_segment(q, fa, fc)
			if cp.distance_to(q) < bd and float(f["len"]) >= 3.0:
				bd = cp.distance_to(q)
				best = f
		var kind: String = str(p.get("kind", ""))
		var sw: int = SW_BLUE
		if kind in ["cafe", "restaurant", "food_court", "bakery", "seafood", "rice"]:
			sw = SW_RED
		elif kind in ["pharmacy", "garden_centre"]:
			sw = SW_GREEN
		elif kind in ["convenience", "supermarket"]:
			sw = SW_ORANGE
		var post: Vector2 = Vector2.INF
		var post_n := Vector2.ZERO
		if best.is_empty():
			# a board on two posts: the first clear spot (no carriageway, building, water or keep-clear within 1.4 m)
			# on the line through the POI point toward its street, nearest first; else the nearest front at any distance
			post_n = _ray_any(q)[0]
			var t: float = 0.0
			while t <= POI_POST_SEARCH_M and post == Vector2.INF:
				for sg: float in [1.0, -1.0]:
					var c2: Vector2 = q + post_n * t * sg
					if _ground_ok(c2, 1.4) and _cine_clear(c2, CINE_CLEAR + 3.0):
						post = c2
						break
				t += 0.5
			if post == Vector2.INF:
				var bd2: float = INF
				for f: Dictionary in _fronts:
					var cp3: Vector2 = Geometry2D.get_closest_point_to_segment(q, f["a"], f["c"])
					if cp3.distance_to(q) < bd2 and float(f["len"]) >= 3.0 and _cine_clear(cp3, CINE_CLEAR + 3.0) and not _in_discs(cp3, _hard, 3.0):
						bd2 = cp3.distance_to(q)
						best = f
		var pos: Vector3
		var nrm: Vector2
		var hw: float
		var y0: float
		var g: Geo
		if not best.is_empty():
			var fa2: Vector2 = best["a"]
			var dir: Vector2 = best["dir"]
			var cp2: Vector2 = Geometry2D.get_closest_point_to_segment(q, fa2 + dir * 1.6, (best["c"] as Vector2) - dir * 1.6)
			nrm = best["n"]
			hw = minf(2.2, float(best["len"]) * 0.5 - 0.2)
			y0 = 4.35 if float(best["height"]) >= 5.6 else 3.3
			pos = _v3(cp2 + nrm * 0.2, y0)
			g = _g(cp2)
			g.obox(_v3(cp2 + nrm * 0.14), _v3(nrm), hw, 0.05, y0, y0 + 0.9, _sw(sw), _sw(SW_DGREY))
		else:
			nrm = post_n
			hw = 1.3
			y0 = 2.0
			pos = _v3(post + nrm * 0.07, y0)
			g = _g(post)
			g.obox(_v3(post), _v3(nrm), hw, 0.05, y0, y0 + 0.9, _sw(sw), _sw(SW_DGREY))
			for s: float in [-1.1, 1.1]:
				g.obox(_v3(post + Vector2(nrm.y, -nrm.x) * s), _v3(nrm), 0.04, 0.04, 0.0, y0, _sw(SW_LGREY), _sw(SW_LGREY))
			stats["poi_posts"] = int(stats.get("poi_posts", 0)) + 1
		_labels.append([text, hw, nrm, pos])
		n += 1
	stats["poi_signs"] = n


func _commit_market() -> void:
	if _market_geo.is_empty():
		return
	market = Node3D.new()
	market.name = "NightMarket"
	market.visible = false
	market.add_to_group(&"vice_neon")
	add_child(market)
	var mb: MeshInstance3D = _mesh_node(_market_geo[0], atlas_material(), "MarketBase", VIS_M)
	if mb:
		market.add_child(mb)
	# the extra stalls and their string lights under one node the density set hides
	market_extra = Node3D.new()
	market_extra.name = "MarketExtra"
	market_extra.visible = density_set != "thưa"
	market.add_child(market_extra)
	var me: MeshInstance3D = _mesh_node(_market_geo[1], atlas_material(), "MarketExtraStalls", VIS_M)
	if me:
		market_extra.add_child(me)
	for k: int in [2, 3]:
		var bl: MeshInstance3D = _mesh_node(_market_geo[k], _bulb_material(), "MarketBulbs" if k == 2 else "MarketExtraBulbs", VIS_M)
		if bl:
			bl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			(market if k == 2 else market_extra).add_child(bl)
	_market_geo = []


func _commit_label(i: int) -> void:
	var e: Array = _labels[i]
	var text: String = e[0]
	var hw: float = e[1]
	var nrm: Vector2 = e[2]
	var pos: Vector3 = e[3]
	var l := Label3D.new()
	l.name = "PoiSign"
	l.text = text
	l.font_size = 48
	l.outline_size = 6
	l.modulate = Color(1.0, 1.0, 0.94)
	l.outline_modulate = Color(0.0, 0.0, 0.0, 0.6)
	l.shaded = false
	l.double_sided = false
	l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	var chars: float = maxf(4.0, float(text.length()))
	l.pixel_size = clampf((hw * 2.0 - 0.3) / (chars * 0.58 * 48.0), 0.004, 0.012)
	var n3: Vector3 = _v3(nrm)
	var right := Vector3(n3.z, 0.0, -n3.x)
	l.transform = Transform3D(Basis(right, Vector3.UP, n3), pos + Vector3(0.0, 0.45, 0.0))
	l.visibility_range_end = LABEL_VIS_M
	l.visibility_range_end_margin = 10.0
	l.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	add_child(l)


## True when p is at least `m` from every baked cinematic stage.
func _cine_clear(p: Vector2, m: float) -> bool:
	for c: Vector2 in _s_cine:
		if p.distance_to(c) < m:
			return false
	return true


## The facing of a freestanding POI board: towards the nearest carriageway (or south).
func _ray_any(q: Vector2) -> Array:
	var best: float = INF
	var nrm := Vector2(0.0, 1.0)
	for k: int in _street_idx.near_ids(q):
		var cp: Vector2 = Geometry2D.get_closest_point_to_segment(q, _street_idx.a[k], _street_idx.b[k])
		var d: float = cp.distance_to(q)
		if d < best and d > 0.01:
			best = d
			nrm = (cp - q) / d
	return [nrm]


# --- commit -----------------------------------------------------------------------------------------------------------

## The commit steps [distance from focus, Callable], sorted: the materials (texture upload), the holders and every
## collider first, then every cell (overhead, infill, ground kind), the market and each label by distance.
func _commit_steps(focus: Vector2) -> Array:
	var steps: Array = [[-3.0, _commit_holders], [-2.0, _commit_colliders]]
	for key: Vector2i in _geo.keys():
		steps.append([_cell_dist(focus, key, CELL_M), _commit_cell.bind(key)])
	for key: Vector2i in _infill_batches.keys():
		steps.append([_cell_dist(focus, key, CELL_M), _commit_infill_cell.bind(key)])
	for key: String in _ground.keys():
		var gk := Vector2i(int(key.get_slice("|", 1)), int(key.get_slice("|", 2)))
		steps.append([_cell_dist(focus, gk, GROUND_CELL_M), _commit_ground.bind(key)])
	var looks: Dictionary = {}   # Wave 10: each seated look baked in a step of its own (about 10 ms) before the cells
	for key: String in _sit.keys():
		for it: Array in _sit[key]:
			looks[int(it[0])] = true
		var sk := Vector2i(int(key.get_slice("|", 0)), int(key.get_slice("|", 1)))
		steps.append([_cell_dist(focus, sk, GROUND_CELL_M), _commit_sitters.bind(key)])
	for k: int in looks.keys():
		steps.append([-1.0, Callable(SeatedPeople, "prepare").bind(k)])
	if not _market_geo.is_empty():
		var rect: Variant = md.landmark("night_market")
		var mc := Vector2.ZERO
		if rect is Array:
			mc = Vector2(float(rect[0]) + float(rect[2]), float(rect[1]) + float(rect[3])) * 0.5
		steps.append([mc.distance_to(focus), _commit_market])
	for i: int in range(_labels.size()):
		var pos: Vector3 = _labels[i][3]
		steps.append([Vector2(pos.x, pos.z).distance_to(focus), _commit_label.bind(i)])
	steps.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
	return steps


static func _cell_dist(focus: Vector2, key: Vector2i, size: float) -> float:
	return Vector2((float(key.x) + 0.5) * size, (float(key.y) + 0.5) * size).distance_to(focus)


## Worker (end of the data): drops the overhead triangles within CINE_CLEAR of a baked cinematic stage.
func _clip_cells() -> void:
	var dropped: int = 0
	var hard: int = 0
	for key: Vector2i in _geo.keys():
		if _abort:
			return
		var cell_c := Vector2((float(key.x) + 0.5) * CELL_M, (float(key.y) + 0.5) * CELL_M)
		var geo: Geo = _geo[key]
		for q: Vector2 in _s_cine:
			if q.distance_to(cell_c) < CINE_CLEAR + CELL_M:
				dropped += geo.clear_discs(_s_cine, CINE_CLEAR + 0.5)
				break
		for e: Array in _hard:   # Wave 10: the hard discs (BE6 site, keepout()) and the campus plot
			if (e[0] as Vector2).distance_to(cell_c) < float(e[1]) + CELL_M:
				hard += geo.clear_discs(PackedVector2Array([e[0]]), float(e[1]) + 0.5)
		if _s_plot.size() >= 3 and _s_plot_bb.grow(CELL_M).has_point(cell_c):
			hard += geo.clear_poly(_s_plot)
	stats["cine_tris_dropped"] = dropped
	stats["hard_tris_dropped"] = hard


func _commit_holders() -> void:
	atlas_material()
	prop_material()
	_overhead = Node3D.new()
	_overhead.name = "Overhead"
	add_child(_overhead)
	_infill = Node3D.new()
	_infill.name = "Infill"
	add_child(_infill)
	_ground_holder = Node3D.new()
	_ground_holder.name = "Ground"
	add_child(_ground_holder)


func _commit_colliders() -> void:
	if not _infill_cols.is_empty():
		var sb := StaticBody3D.new()
		sb.name = "InfillCols"
		for e: Array in _infill_cols:
			var cs := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = e[1]
			cs.shape = box
			cs.transform = e[0]
			sb.add_child(cs)
		_infill.add_child(sb)
	# route first, at most MAX_COLLIDERS
	_cols.sort_custom(func(x: Array, y: Array) -> bool: return float(x[2]) < float(y[2]))
	var body := StaticBody3D.new()
	body.name = "StreetCols"
	for i: int in range(mini(_cols.size(), MAX_COLLIDERS)):
		var cs3 := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = _cols[i][1]
		cs3.shape = bx
		cs3.transform = _cols[i][0]
		body.add_child(cs3)
	add_child(body)
	stats["colliders"] = body.get_child_count()
	stats["colliders_wanted"] = _cols.size()
	stats["infill_colliders"] = _infill_cols.size()


func _commit_cell(key: Vector2i) -> void:
	var mi: MeshInstance3D = _mesh_node(_geo[key], atlas_material(), "Cell_%d_%d" % [key.x, key.y], VIS_M)
	if mi:
		_overhead.add_child(mi)
	_geo.erase(key)


func _commit_infill_cell(key: Vector2i) -> void:
	var m: Dictionary = MapBuilder.materials()
	var bs: Array = _infill_batches[key]
	var names: Array[String] = ["Walls", "Roof", "Parapet"]
	var mats: Array = [MapBuilder._mat_for_style("shophouse"), m["roof"], m["parapet"]]
	for k: int in range(3):
		var mi: MeshInstance3D = MapBuilder._commit(bs[k], mats[k], "Lot%s_%d_%d" % [names[k], key.x, key.y])
		if mi:
			mi.visibility_range_end = INFILL_VIS_M
			mi.visibility_range_end_margin = 40.0
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			_infill.add_child(mi)
	_infill_batches.erase(key)


func _commit_ground(key: String) -> void:
	var e: Array = _ground[key]
	var kind: String = key.get_slice("|", 0)
	var xs: Array = (e[0] as Array) + (e[2] as Array)
	var cs2: Array = (e[1] as Array) + (e[3] as Array)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _prop_mesh(kind)
	mm.instance_count = xs.size()
	for i: int in range(xs.size()):
		mm.set_instance_transform(i, xs[i])
		mm.set_instance_color(i, cs2[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "G_" + key.replace("|", "_")
	mmi.multimesh = mm
	mmi.visibility_range_end = GROUND_VIS_M
	mmi.visibility_range_end_margin = 20.0
	mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ground_holder.add_child(mmi)
	var base_n: int = (e[0] as Array).size()
	density_nodes.append([mmi, base_n])
	mm.visible_instance_count = -1 if density_set != "thưa" else base_n


## Wave 10: the seated people of one cell, one MultiMesh per look (base sets first), no shadow, no collision.
func _commit_sitters(key: String) -> void:
	var by_look: Dictionary = {}   # look -> [base xforms, extra xforms]
	for it: Array in _sit[key]:
		if not by_look.has(int(it[0])):
			by_look[int(it[0])] = [[], []]
		((by_look[int(it[0])] as Array)[0 if bool(it[2]) else 1] as Array).append(it[1])
	for k: int in by_look.keys():
		var e: Array = by_look[k]
		var mmi: MultiMeshInstance3D = SeatedPeople.multimesh(k, (e[0] as Array) + (e[1] as Array))
		mmi.name = "Sit_%s_L%d" % [key.replace("|", "_"), k]
		mmi.set_meta("sit_key", key)
		mmi.set_meta("look", k)
		_ground_holder.add_child(mmi)
		var base_n: int = (e[0] as Array).size()
		sit_nodes.append([mmi, base_n])
		mmi.multimesh.visible_instance_count = -1 if density_set != "thưa" else base_n


static func _mesh_node(g: Geo, mat: Material, nm: String, vis: float) -> MeshInstance3D:
	if g.v.is_empty():
		return null
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = g.commit(mat)
	mi.visibility_range_end = vis
	mi.visibility_range_end_margin = VIS_MARGIN
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	return mi


## Decodes the two atlas images on a worker thread while the layer is built (the material waits for it).
static func _start_texture_load() -> void:
	if _atlas_mat != null or _tex_task >= 0:
		return
	_tex_task = WorkerThreadPool.add_task(Callable(StreetLayer, "_load_images"))


static func _load_images() -> void:
	var out: Array = [null, null]
	for i: int in range(2):
		var img: Image = FPTUCampusBuilder._load_image_file(FPTUCampusBuilder.TEX_DIR + [ATLAS, ATLAS_E][i])
		if img != null:
			compress_image(img)
		out[i] = img
	_tex_imgs = out


## A code-drawn colour texture made ready for the GPU, in place (on the worker): mipmaps, then S3TC from sRGB (DXT1 when
## opaque, DXT5 with alpha), about a quarter of RGBA8; RGBA8 with mipmaps when the compressor is missing or fails.
## TowerSkins.compress_image does the work (static, no shared state, so safe on the worker).
static func compress_image(img: Image) -> void:
	TowerSkins.compress_image(img)


# --- prop meshes (vertex colour, local +Z = the front / the nose) -----------------------------------------------------

static func _prop_mesh(kind: String) -> ArrayMesh:
	if _prop_meshes.has(kind):
		return _prop_meshes[kind]
	var g := Geo.new()
	g.col_on = true
	var white := Color(0.95, 0.95, 0.95)
	var dark := Color(0.12, 0.12, 0.13)
	var steel := Color(0.62, 0.64, 0.66)
	var z := Vector3.BACK
	match kind:
		"bike":
			g.cbox(Vector3(0.0, 0.0, -0.62), z, 0.05, 0.27, 0.06, 0.54, dark)            # rear wheel
			g.cbox(Vector3(0.0, 0.0, 0.66), z, 0.05, 0.25, 0.06, 0.5, dark)              # front wheel
			g.cbox(Vector3(0.0, 0.0, -0.3), z, 0.17, 0.5, 0.36, 0.78, white)              # body (paint)
			g.cbox(Vector3(0.0, 0.0, -0.32), z, 0.15, 0.34, 0.78, 0.86, dark)             # seat
			g.cbox(Vector3(0.0, 0.0, 0.42), z, 0.16, 0.1, 0.3, 1.0, white)                # leg shield (paint)
			g.cbox(Vector3(0.0, 0.0, 0.18), z, 0.1, 0.2, 0.3, 0.44, white)                # floor
			g.cbox(Vector3(0.0, 0.0, 0.52), z, 0.35, 0.03, 1.02, 1.06, steel)            # handlebar
			g.cbox(Vector3(0.0, 0.0, 0.57), z, 0.08, 0.06, 0.95, 1.05, Color(0.95, 0.9, 0.7))   # headlight
			g.cbox(Vector3(0.0, 0.0, 0.62), z, 0.03, 0.03, 0.3, 0.98, steel)             # fork
		"set":
			g.cbox(Vector3.ZERO, z, 0.32, 0.32, 0.0, 0.48, white)                        # low table
			for o: Vector3 in [Vector3(0.62, 0.0, 0.0), Vector3(-0.62, 0.0, 0.0), Vector3(0.0, 0.0, 0.6), Vector3(0.0, 0.0, -0.6)]:
				g.cbox(o, z, 0.15, 0.15, 0.0, 0.3, white)
		"stool":
			g.cbox(Vector3.ZERO, z, 0.15, 0.15, 0.0, 0.3, white)
		"cart":
			g.cbox(Vector3.ZERO, z, 0.8, 0.4, 0.3, 0.95, steel)
			g.cbox(Vector3(0.0, 0.0, 0.0), z, 0.75, 0.35, 0.95, 1.3, Color(0.75, 0.88, 0.92))
			g.cbox(Vector3(0.0, 0.0, 0.0), z, 0.78, 0.38, 1.3, 1.34, steel)
			for sx: float in [-0.6, 0.6]:
				g.cbox(Vector3(sx, 0.0, 0.0), z, 0.04, 0.22, 0.0, 0.44, dark)
			g.cbox(Vector3(0.0, 0.0, -0.2), z, 0.025, 0.025, 1.34, 2.3, steel)
			g.cone(Vector3(0.0, 2.05, -0.2), 1.2, 0.4, 8, Rect2(), Color(0.85, 0.2, 0.18))
		"bin":
			g.cbox(Vector3.ZERO, z, 0.3, 0.35, 0.05, 0.95, Color(0.15, 0.55, 0.25))
			g.cbox(Vector3.ZERO, z, 0.32, 0.38, 0.95, 1.02, Color(0.12, 0.45, 0.2))
			g.cbox(Vector3(0.0, 0.0, -0.3), z, 0.3, 0.05, 0.0, 0.12, dark)
		"pot":
			g.cbox(Vector3.ZERO, z, 0.25, 0.25, 0.0, 0.42, Color(0.55, 0.32, 0.2))
			g.cbox(Vector3.ZERO, z, 0.33, 0.33, 0.42, 1.0, Color(0.22, 0.52, 0.24))
			g.cbox(Vector3.ZERO, z, 0.2, 0.2, 1.0, 1.3, Color(0.3, 0.62, 0.3))
		"aboard":
			var red := Color(0.84, 0.15, 0.18)
			g.quad(Vector3(-0.3, 0.0, 0.25), Vector3(0.3, 0.0, 0.25), Vector3(0.3, 1.0, 0.03), Vector3(-0.3, 1.0, 0.03), Rect2(), z, white)
			g.quad(Vector3(-0.3, 0.0, -0.25), Vector3(0.3, 0.0, -0.25), Vector3(0.3, 1.0, -0.03), Vector3(-0.3, 1.0, -0.03), Rect2(), -z, white)
			g.quad(Vector3(-0.3, 0.72, 0.104), Vector3(0.3, 0.72, 0.104), Vector3(0.3, 0.96, 0.042), Vector3(-0.3, 0.96, 0.042), Rect2(), z, red)
			g.quad(Vector3(-0.3, 0.72, -0.104), Vector3(0.3, 0.72, -0.104), Vector3(0.3, 0.96, -0.042), Vector3(-0.3, 0.96, -0.042), Rect2(), -z, red)
		"box":
			g.cbox(Vector3.ZERO, z, 0.3, 0.3, 0.0, 0.62, white)
		"tyres":
			for k: int in range(3):
				g.cbox(Vector3.ZERO, z, 0.32, 0.32, float(k) * 0.2, float(k) * 0.2 + 0.18, dark)
		_:
			g.cbox(Vector3.ZERO, z, 0.2, 0.2, 0.0, 0.4, white)
	var mesh: ArrayMesh = g.commit(prop_material())
	_prop_meshes[kind] = mesh
	return mesh


# ======================================================================================================================
# HELPER CLASSES
# ======================================================================================================================

## Triangles in packed arrays (atlas UVs, optional vertex colour). Godot front faces wind clockwise as seen from the
## front: quad() flips the order so that the front faces `want` (as MapBuilder._tri).
class Geo:
	var v := PackedVector3Array()
	var nm := PackedVector3Array()
	var uv := PackedVector2Array()
	var cl := PackedColorArray()
	var col_on: bool = false

	func tri(p0: Vector3, p1: Vector3, p2: Vector3, u0: Vector2, u1: Vector2, u2: Vector2, want: Vector3, col: Color) -> void:
		var nrm: Vector3 = (p1 - p0).cross(p2 - p0)
		var l2: float = nrm.length_squared()
		if l2 < 1e-12:
			return
		nrm /= sqrt(l2)
		if nrm.dot(want) > 0.0:
			v.append(p0)
			v.append(p2)
			v.append(p1)
			uv.append(u0)
			uv.append(u2)
			uv.append(u1)
		else:
			nrm = -nrm
			v.append(p0)
			v.append(p1)
			v.append(p2)
			uv.append(u0)
			uv.append(u1)
			uv.append(u2)
		nm.append(nrm)
		nm.append(nrm)
		nm.append(nrm)
		if col_on:
			cl.append(col)
			cl.append(col)
			cl.append(col)

	## p0 bottom-left, p1 bottom-right, p2 top-right, p3 top-left as seen from the front; r is the UV rect (0..1).
	## One winding test per quad (the quad is planar), six vertices appended.
	func quad(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, r: Rect2, want: Vector3, col: Color = Color.WHITE) -> void:
		var nrm: Vector3 = (p1 - p0).cross(p3 - p0)
		var l2: float = nrm.length_squared()
		if l2 < 1e-12:
			nrm = (p1 - p0).cross(p2 - p0)
			l2 = nrm.length_squared()
			if l2 < 1e-12:
				return
		nrm /= sqrt(l2)
		var u0 := Vector2(r.position.x, r.end.y)
		var u1 := Vector2(r.end.x, r.end.y)
		var u2 := Vector2(r.end.x, r.position.y)
		var u3 := Vector2(r.position.x, r.position.y)
		if nrm.dot(want) > 0.0:
			v.append_array([p0, p2, p1, p0, p3, p2])
			uv.append_array([u0, u2, u1, u0, u3, u2])
		else:
			nrm = -nrm
			v.append_array([p0, p1, p2, p0, p2, p3])
			uv.append_array([u0, u1, u2, u0, u2, u3])
		nm.append_array([nrm, nrm, nrm, nrm, nrm, nrm])
		if col_on:
			cl.append_array([col, col, col, col, col, col])

	## Drops every triangle with a vertex within `rad` of one of `pts` (map plane).
	func clear_discs(pts: PackedVector2Array, rad: float) -> int:
		var nv := PackedVector3Array()
		var nn := PackedVector3Array()
		var nu := PackedVector2Array()
		var nc := PackedColorArray()
		var dropped: int = 0
		for i: int in range(0, v.size(), 3):
			var bad: bool = false
			for k: int in range(3):
				var q := Vector2(v[i + k].x, v[i + k].z)
				for c: Vector2 in pts:
					if q.distance_to(c) < rad:
						bad = true
			if bad:
				dropped += 1
				continue
			for k: int in range(3):
				nv.append(v[i + k])
				nn.append(nm[i + k])
				nu.append(uv[i + k])
				if col_on:
					nc.append(cl[i + k])
		v = nv
		nm = nn
		uv = nu
		cl = nc
		return dropped

	## Drops every triangle with a vertex inside the polygon (Wave 10: the FPT campus plot); returns how many.
	func clear_poly(poly: PackedVector2Array) -> int:
		var nv := PackedVector3Array()
		var nn := PackedVector3Array()
		var nu := PackedVector2Array()
		var nc := PackedColorArray()
		var dropped: int = 0
		for i: int in range(0, v.size(), 3):
			var bad: bool = false
			for k: int in range(3):
				if Geometry2D.is_point_in_polygon(Vector2(v[i + k].x, v[i + k].z), poly):
					bad = true
			if bad:
				dropped += 1
				continue
			for k: int in range(3):
				nv.append(v[i + k])
				nn.append(nm[i + k])
				nu.append(uv[i + k])
				if col_on:
					nc.append(cl[i + k])
		v = nv
		nm = nn
		uv = nu
		cl = nc
		return dropped

	## A vertical face centred at c (x, z), facing nrm (horizontal unit), half width hw, y0..y1; u grows to the viewer's
	## right, so text never reads mirrored.
	func face(c: Vector3, nrm: Vector3, hw: float, y0: float, y1: float, r: Rect2, col: Color = Color.WHITE) -> void:
		var right := Vector3(nrm.z, 0.0, -nrm.x) * hw
		var b := Vector3(c.x, 0.0, c.z)
		quad(b - right + Vector3(0.0, y0, 0.0), b + right + Vector3(0.0, y0, 0.0), b + right + Vector3(0.0, y1, 0.0),
			b - right + Vector3(0.0, y1, 0.0), r, nrm, col)

	## A horizontal quad at c.y, half extents hw (across fwd) and hd (along fwd), facing up_dir (UP or DOWN).
	func hquad(c: Vector3, fwd: Vector3, hw: float, hd: float, r: Rect2, up_dir: Vector3, col: Color = Color.WHITE) -> void:
		var right := Vector3(fwd.z, 0.0, -fwd.x) * hw
		var f: Vector3 = fwd * hd
		quad(c - right - f, c + right - f, c + right + f, c - right + f, r, up_dir, col)

	## An oriented box: centre (x, z) of c, front normal fwd (horizontal unit), half width hw across, half depth hd
	## along fwd, y0..y1; `front` UVs on the front face, `other` on the rest.
	func obox(c: Vector3, fwd: Vector3, hw: float, hd: float, y0: float, y1: float, front: Rect2, other: Rect2, col: Color = Color.WHITE) -> void:
		var b := Vector3(c.x, 0.0, c.z)
		var right := Vector3(fwd.z, 0.0, -fwd.x)
		face(b + fwd * hd, fwd, hw, y0, y1, front, col)
		face(b - fwd * hd, -fwd, hw, y0, y1, other, col)
		face(b + right * hw, right, hd, y0, y1, other, col)
		face(b - right * hw, -right, hd, y0, y1, other, col)
		hquad(Vector3(b.x, y1, b.z), fwd, hw, hd, other, Vector3.UP, col)
		if y0 > 0.05:
			hquad(Vector3(b.x, y0, b.z), fwd, hw, hd, other, Vector3.DOWN, col)

	## obox for vertex-colour props (no UVs).
	func cbox(c: Vector3, fwd: Vector3, hw: float, hd: float, y0: float, y1: float, col: Color) -> void:
		obox(c, fwd, hw, hd, y0, y1, Rect2(), Rect2(), col)

	## A slab roof (canopy) at c.y: half extents hw x hd, thickness t; top faces up, edges and underside too.
	func slab(c: Vector3, fwd: Vector3, hw: float, hd: float, t: float, r: Rect2) -> void:
		obox(c, fwd, hw, hd, c.y, c.y + t, r, r)

	## An umbrella / canopy cone: apex above c by h, rim radius rad at c.y, n sides; both sides drawn.
	func cone(c: Vector3, rad: float, h: float, n: int, r: Rect2, col: Color = Color.WHITE) -> void:
		var apex: Vector3 = c + Vector3(0.0, h, 0.0)
		var uc: Vector2 = r.get_center()
		for k: int in range(n):
			var a0: float = TAU * float(k) / float(n)
			var a1: float = TAU * float(k + 1) / float(n)
			var p0: Vector3 = c + Vector3(cos(a0) * rad, 0.0, sin(a0) * rad)
			var p1: Vector3 = c + Vector3(cos(a1) * rad, 0.0, sin(a1) * rad)
			var out: Vector3 = ((p0 + p1) * 0.5 - c).normalized() + Vector3(0.0, 1.0, 0.0)
			tri(apex, p0, p1, uc, uc, uc, out, col)
			tri(apex, p0, p1, uc, uc, uc, -out, col)

	func commit(mat: Material) -> ArrayMesh:
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = nm
		arr[Mesh.ARRAY_TEX_UV] = uv
		if col_on:
			arr[Mesh.ARRAY_COLOR] = cl
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		mesh.surface_set_material(0, mat)
		return mesh


## Segments hashed by cell (each in every cell its box grown by its reach touches).
class SegIndex:
	var cell: float = 64.0
	var a := PackedVector2Array()
	var b := PackedVector2Array()
	var r := PackedFloat32Array()
	var tag := PackedInt32Array()
	var hash: Dictionary = {}

	func _init(c: float) -> void:
		cell = c

	func add(p: Vector2, q: Vector2, reach: float, t: int) -> void:
		var i: int = a.size()
		a.append(p)
		b.append(q)
		r.append(reach)
		tag.append(t)
		var lo: Vector2 = p.min(q) - Vector2(reach, reach)
		var hi: Vector2 = p.max(q) + Vector2(reach, reach)
		for gx: int in range(floori(lo.x / cell), floori(hi.x / cell) + 1):
			for gy: int in range(floori(lo.y / cell), floori(hi.y / cell) + 1):
				var k := Vector2i(gx, gy)
				if not hash.has(k):
					hash[k] = []
				(hash[k] as Array).append(i)

	func near_ids(p: Vector2) -> Array:
		return hash.get(Vector2i(floori(p.x / cell), floori(p.y / cell)), [])

	## True when p is within the reach of a segment.
	func within(p: Vector2) -> bool:
		for i: int in near_ids(p):
			if Geometry2D.get_closest_point_to_segment(p, a[i], b[i]).distance_to(p) <= r[i]:
				return true
		return false

	## Distance to the nearest segment (INF when none is hashed near p).
	func dist(p: Vector2) -> float:
		var best: float = INF
		for i: int in near_ids(p):
			best = minf(best, Geometry2D.get_closest_point_to_segment(p, a[i], b[i]).distance_to(p))
		return best


## Polygons hashed by cell (point-in-polygon tests).
class BldIndex:
	var cell: float = 32.0
	var polys: Array = []
	var ids: Array[int] = []
	var boxes: Array[Rect2] = []
	var hash: Dictionary = {}

	func _init(c: float) -> void:
		cell = c

	func add(poly: PackedVector2Array, id: int) -> void:
		var i: int = polys.size()
		polys.append(poly)
		ids.append(id)
		var lo: Vector2 = poly[0]
		var hi: Vector2 = poly[0]
		for p: Vector2 in poly:
			lo = lo.min(p)
			hi = hi.max(p)
		boxes.append(Rect2(lo, hi - lo))
		for gx: int in range(floori(lo.x / cell), floori(hi.x / cell) + 1):
			for gy: int in range(floori(lo.y / cell), floori(hi.y / cell) + 1):
				var k := Vector2i(gx, gy)
				if not hash.has(k):
					hash[k] = []
				(hash[k] as Array).append(i)

	## True when p lies in a polygon other than `skip` (id; 0 = none skipped).
	func inside(p: Vector2, skip: int) -> bool:
		var k := Vector2i(floori(p.x / cell), floori(p.y / cell))
		if not hash.has(k):
			return false
		for i: int in hash[k]:
			if skip != 0 and ids[i] == skip:
				continue
			if boxes[i].grow(0.01).has_point(p) and Geometry2D.is_point_in_polygon(p, polys[i]):
				return true
		return false


## Keep-clear discs hashed by cell.
class DiscIndex:
	var cell: float = 32.0
	var c := PackedVector2Array()
	var r := PackedFloat32Array()
	var hash: Dictionary = {}

	func _init(cs: float) -> void:
		cell = cs

	func add(p: Vector2, rad: float) -> void:
		var i: int = c.size()
		c.append(p)
		r.append(rad)
		for gx: int in range(floori((p.x - rad) / cell), floori((p.x + rad) / cell) + 1):
			for gy: int in range(floori((p.y - rad) / cell), floori((p.y + rad) / cell) + 1):
				var k := Vector2i(gx, gy)
				if not hash.has(k):
					hash[k] = []
				(hash[k] as Array).append(i)

	## Wave 10 (review M6): true when the polygon q holds a keep-clear disc's centre or comes within its radius.
	func poly_hits(q: PackedVector2Array) -> bool:
		var bb := Rect2(q[0], Vector2.ZERO)
		for p: Vector2 in q:
			bb = bb.expand(p)
		var seen: Dictionary = {}
		for gx: int in range(floori(bb.position.x / cell), floori(bb.end.x / cell) + 1):
			for gy: int in range(floori(bb.position.y / cell), floori(bb.end.y / cell) + 1):
				var k := Vector2i(gx, gy)
				if not hash.has(k):
					continue
				for i: int in hash[k]:
					if seen.has(i):
						continue
					seen[i] = true
					if Geometry2D.is_point_in_polygon(c[i], q):
						return true
					for e: int in range(q.size()):
						if Geometry2D.get_closest_point_to_segment(c[i], q[e], q[(e + 1) % q.size()]).distance_to(c[i]) < r[i]:
							return true
		return false

	## True when a disc of radius extra at p touches a keep-clear disc.
	func hits(p: Vector2, extra: float) -> bool:
		for gx: int in range(floori((p.x - extra) / cell), floori((p.x + extra) / cell) + 1):
			for gy: int in range(floori((p.y - extra) / cell), floori((p.y + extra) / cell) + 1):
				var k := Vector2i(gx, gy)
				if not hash.has(k):
					continue
				for i: int in hash[k]:
					if p.distance_to(c[i]) < r[i] + extra:
						return true
		return false
