# File: res://scripts/look/RainNight.gd
# Wave 11 look3 (spec 14.10): "Đêm mưa", one rainy night in free roam (RoamExtras member). Looks only: grip, crowds and
# missions do not change.
#   When (on() = all of these):
#     - the time of day is "night" and the art style is Xavalo City (classic has no such sky, wet speculars or signs);
#     - KHÁM PHÁ CAMPUS: the player asked for it: the [T] cycle goes night -> Đêm mưa -> on (cycle_step, called by
#       FreeRoam.cycle_time_of_day). Story: the current beat's day is 2 or 6 and its "tod" is "night" (STORY_DAYS);
#     - no cinematic (gone on its first frame: roam.child_entered_tree, back on cinematic_finished) and no story mission
#       (they are tuned and staged dry).
#   What:
#     - the look "rain_night" on the host's LookPresets stack (fog to 300 m; reflections on screen at quality CAO only);
#     - wet road, parking and pavement materials (WET: roughness down, specular on), the lamps' specular 0.3 -> 1.0;
#       every value is saved first and put back when it stops or the node leaves the tree (shared materials);
#     - one MultiMesh of reflection streaks under the lamp heads, plaza lamps, campus globes and shop fronts, one of
#       puddles by the kerbs (built the first time it rains), the rain itself (one mesh, rain_sheet.gdshader): three draw
#       calls. No collider. The rain hides while something is over the camera (a 4 Hz ray);
#     - SkyDome.set_overcast.
#   raining(): sound3's rain bed asks it.
class_name RainNight
extends Node3D

const LOOK: String = "rain_night"
const STORY_DAYS: Array[int] = [2, 6]
const LABEL: String = "Đêm mưa 23:00 · [T] đổi giờ"
const TICK_S: float = 0.25
const RETRY_S: float = 2.0
const LAMP_SPECULAR: float = 1.0
## Material key (MapBuilder.materials / FPTUCampusBuilder.make_materials) -> its wet roughness.
const WET: Dictionary = {"asphalt": 0.35, "parking": 0.35, "sidewalk": 0.5, "walk_tiles2": 0.5, "walk_forecourt": 0.5,
	"campus_area": 0.5, "other": 0.5}
const STREAKS_RAIN: int = 2200
const STREAK_Y: float = NightRoads.POOL_Y + 0.012
const PUDDLE_Y: float = NightRoads.POOL_Y + 0.006
const PUDDLE_EVERY: float = 22.0
const COVER_M: float = 30.0
const SIGN_COLORS: Array[Color] = [Color("#ff4f9a"), Color("#4fe0ff"), Color("#ffb347"), Color("#ff6a4a"), Color("#7dffb0")]

static var _live: WeakRef = null

var roam: Node3D
var wanted_free: bool = false                # KHÁM PHÁ CAMPUS: picked with [T]
var active: bool = false
var in_cut: bool = false
var streaks: MultiMeshInstance3D
var puddles: MultiMeshInstance3D
var sheet: MeshInstance3D
var fronts_done: bool = false
var covered: bool = false
var _known: Array = []        # [material, wet roughness] seen so far (_remember)
var _saved: Array = []                       # [material, roughness, specular_mode, metallic_specular]
var _lamp_spec: float = 0.3
var _t: float = 0.0
var _retry: float = 0.0
var _streak_mat: ShaderMaterial
var _quad: PlaneMesh
var _ray := PhysicsRayQueryParameters3D.new()


static func attach(r: Node3D) -> Node:
	var n := RainNight.new()
	n.name = "RainNight"
	n.setup(r)
	return n


## True while it rains in the open world.
static func raining() -> bool:
	var n: RainNight = instance()
	return n != null and n.active


static func instance() -> RainNight:
	return _live.get_ref() as RainNight if _live != null else null


## FreeRoam.cycle_time_of_day asks first: true = the key was used up by the step from the dry night into the rain.
static func cycle_step(r: Node) -> bool:
	var n: RainNight = instance()
	if n == null or n.roam != r or bool(r.get("story_mode")):
		return false
	if n.wanted_free:
		n.wanted_free = false                # the next time of day follows; it dries there
		return false
	if String(r.get("tod_preset")) != "night" or String(r.get_meta("vice_look", "")) != "night":
		return false
	LookFade.cross(r)
	n.wanted_free = true
	n.refresh()
	if n.active and r.has_method("flash_hint"):
		r.call("flash_hint", LABEL)          # Xavalo City hides the clock chip (tod_label): the key strip says it
	return true


func setup(r: Node3D) -> void:
	roam = r
	_live = weakref(self)
	add_to_group(ViceStyle.LOOK_GROUP)
	r.child_entered_tree.connect(_on_roam_child)
	if r.has_signal("cinematic_finished"):
		r.connect("cinematic_finished", _on_cine_finished)
	var sd: Node = StoryUtil.director()
	if sd != null:
		sd.connect("step_changed", _on_step)


func _ready() -> void:
	_remember()
	refresh()


func _exit_tree() -> void:
	_set_active(false)
	if roam != null and is_instance_valid(roam) and roam.child_entered_tree.is_connected(_on_roam_child):
		roam.child_entered_tree.disconnect(_on_roam_child)
	var sd: Node = StoryUtil.director()
	if sd != null and sd.is_connected("step_changed", _on_step):
		sd.disconnect("step_changed", _on_step)


func _on_roam_child(n: Node) -> void:
	if n is CinePlayer:
		in_cut = true
		_set_active(false)
	elif n is StoryMission:
		_set_active(false)   # before its begin(): MissionBridge writes its fog into the environment it finds


func _on_cine_finished(_slot: String, _skipped: bool) -> void:
	in_cut = false
	refresh()


func _on_step(_step: String) -> void:
	refresh()


## ViceStyle.LOOK_GROUP: a time of day, quality or art-style change. Classic puts the materials' own values back after
## this call, so the rain has to be off (and its saved values gone) by then.
func on_vice_look(root: Node, look: String) -> void:
	if root != roam:
		return
	if look != "night":
		wanted_free = false
	refresh(look)


func refresh(look: String = "?") -> void:
	if roam == null or not is_inside_tree():
		return
	_set_active(on(String(roam.get_meta("vice_look", "")) if look == "?" else look))


## The rule of the header.
func on(look: String) -> bool:
	if look != "night" or in_cut or roam.get("cine_player") != null:
		return false
	if roam.has_method("story_mission_active") and bool(roam.call("story_mission_active")):
		return false
	if not bool(roam.get("story_mode")):
		return wanted_free
	return story_rain(StoryUtil.director())


## The story rains on the free-roam nights of STORY_DAYS.
static func story_rain(sd: Node) -> bool:
	if sd == null or not bool(sd.get("active")):
		return false
	var b: Dictionary = sd.call("beat")
	if bool(b.get("auto", false)):
		return false   # a mission that follows at once: no rain for the few frames in between
	return int(b.get("day", -1)) in STORY_DAYS and String(b.get("tod", "")) == "night"


func _set_active(v: bool) -> void:
	if v == active:
		return
	active = v
	if v:
		_build()
		_wet()
		LookPresets.apply(LOOK, roam)
		covered = false
		_t = 0.0
	else:
		_dry()
		LookPresets.restore(roam, LOOK)
	if streaks != null:
		streaks.visible = v
		puddles.visible = v
		sheet.visible = v
	var sky: SkyDome = roam.get_node_or_null("SkyDome") as SkyDome
	if sky != null:
		sky.set_overcast(1.0 if v else 0.0)
	var label: Label = roam.get("tod_label") as Label
	if label != null and is_instance_valid(label):
		if v:
			label.text = LABEL
		elif label.text == LABEL and String(roam.get("tod_preset")) == "night":
			label.text = "Đêm khuya 23:00 · [T] đổi giờ"


# ---------------------------------------------------------------------------
# The wet materials
# ---------------------------------------------------------------------------
static func wet_materials() -> Array:
	var out: Array = []
	for d: Dictionary in [MapBuilder._mats, FPTUCampusBuilder._materials_cache]:
		for k: String in WET.keys():
			var m: BaseMaterial3D = d.get(k) as BaseMaterial3D
			if m == null:
				continue
			var known: bool = false
			for e: Array in out:
				known = known or e[0] == m
			if not known:
				out.append([m, float(WET[k])])
	return out


## The world's wet materials, kept once seen: an art-style change empties the caches wet_materials() reads, while the world
## goes on wearing the same materials (cross review M1).
func _remember() -> Array:
	for e: Array in wet_materials():
		if not _known.any(func(k: Array) -> bool: return k[0] == e[0]):
			_known.append(e)
	return _known


func _wet() -> void:
	if not _saved.is_empty():
		return
	for e: Array in _remember():
		var m: BaseMaterial3D = e[0]
		_saved.append([m, m.roughness, m.specular_mode, m.metallic_specular])
		m.roughness = e[1]
		m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
		m.metallic_specular = 0.6
	var nr: NightRoads = roam.get("night_roads") as NightRoads
	if nr != null and not nr.lights.is_empty():
		_lamp_spec = nr.lights[0].light_specular
		for l: OmniLight3D in nr.lights:
			l.light_specular = LAMP_SPECULAR


func _dry() -> void:
	for e: Array in _saved:
		var m: BaseMaterial3D = e[0]
		m.roughness = e[1]
		m.specular_mode = e[2]
		m.metallic_specular = e[3]
	_saved.clear()
	var nr: NightRoads = roam.get("night_roads") as NightRoads if is_instance_valid(roam) else null
	if nr != null:
		for l: OmniLight3D in nr.lights:
			if is_instance_valid(l):
				l.light_specular = _lamp_spec


# ---------------------------------------------------------------------------
# Streaks, puddles, the rain
# ---------------------------------------------------------------------------
func _build() -> void:
	if streaks != null:
		if not fronts_done:
			_fill_streaks()
		return
	PerfOverlay.mark("rain night")
	_streak_mat = ShaderMaterial.new()
	_streak_mat.shader = load("res://assets/shaders/wet_streak.gdshader") as Shader
	_streak_mat.render_priority = 2          # over the lamp pools and the puddles
	_quad = PlaneMesh.new()
	_quad.size = Vector2.ONE
	streaks = _mmi("Streaks", _streak_mat)
	streaks.extra_cull_margin = 16.0         # the shader lays each quad out toward the camera
	_fill_streaks()
	var pmat := ShaderMaterial.new()
	pmat.shader = load("res://assets/shaders/puddle.gdshader") as Shader
	pmat.set_shader_parameter(&"blob", FPTUCampusBuilder.load_texture("puddle.png"))
	pmat.render_priority = 1
	puddles = _mmi("Puddles", pmat)
	var xfs: Array[Transform3D] = puddle_spots()
	var pm := MultiMesh.new()
	pm.transform_format = MultiMesh.TRANSFORM_3D
	pm.mesh = _quad
	pm.instance_count = xfs.size()
	for i: int in xfs.size():
		pm.set_instance_transform(i, xfs[i])
	puddles.multimesh = pm
	sheet = MeshInstance3D.new()
	sheet.name = "RainSheet"
	sheet.mesh = _sheet_mesh()
	var smat := ShaderMaterial.new()
	smat.shader = load("res://assets/shaders/rain_sheet.gdshader") as Shader
	smat.render_priority = 5
	sheet.material_override = smat
	sheet.extra_cull_margin = SkyDome.CULL_M
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.position = Vector3(0.0, -900.0, 0.0)
	add_child(sheet)


func _mmi(nm: String, mat: Material) -> MultiMeshInstance3D:
	var mmi := MultiMeshInstance3D.new()
	mmi.name = nm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(mmi)
	return mmi


## [ground point, colour] of every light with a reflection. The shop fronts come when StreetLayer has finished building.
func streak_points() -> Array:
	var out: Array = []
	var nr: NightRoads = roam.get("night_roads") as NightRoads
	if nr != null:
		for i: int in nr.lamp_head.size():
			var led: bool = nr.lamp_kind[i] == NightRoads.KIND_VGP or nr.lamp_kind[i] == NightRoads.KIND_MEDIAN_LED
			out.append([nr.lamp_head[i], NightRoads.LED if led else NightRoads.SODIUM])
		for h: Vector3 in nr.spot_head:
			out.append([h, NightRoads.SODIUM])
		for g: Vector3 in nr.globe_pts:
			out.append([g, NightRoads.SODIUM])
	var st: StreetLayer = roam.get_node_or_null("StreetLayer") as StreetLayer
	fronts_done = st == null or st.is_built()
	if st != null and fronts_done:
		var k: int = 0
		for f: Dictionary in st._fronts:
			k += 1
			# from the kerb (free = facade to kerb): the pavement top lies over STREAK_Y and would hide a nearer start
			var mid: Vector2 = ((f["a"] as Vector2) + (f["c"] as Vector2)) * 0.5 + (f["n"] as Vector2) * (float(f["free"]) + StreetLayer.KERB_W + 0.3)
			out.append([Vector3(mid.x, 0.0, mid.y), SIGN_COLORS[(k * 7) % SIGN_COLORS.size()] * 0.8])
	return out


func _fill_streaks() -> void:
	var pts: Array = streak_points()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _quad
	mm.instance_count = pts.size()
	for i: int in pts.size():
		var p: Vector3 = pts[i][0]
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(p.x, STREAK_Y, p.z)))
		mm.set_instance_color(i, pts[i][1])
	streaks.multimesh = mm


## A puddle about every PUDDLE_EVERY m of every road, on alternate sides, 0.4 to 1.0 m from the kerb (so a few are always
## in view, also where the lamps stand far back, as at BE6). Not on bridge decks. Seeded by the road's index: the same
## puddles every night.
static func puddle_spots() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	for ci: int in MapBuilder._carriageways.size():
		var width: float = float(MapBuilder._carriageways[ci][1])
		if width < 5.0 or bool(MapBuilder._cway_bridge[ci]):
			continue
		rng.seed = 1410 + ci
		var pts: PackedVector2Array = MapBuilder._carriageways[ci][0]
		var way: float = 1.0 if ci % 2 == 0 else -1.0
		var next: float = rng.randf_range(4.0, PUDDLE_EVERY)
		var acc: float = 0.0
		for i: int in pts.size() - 1:
			var seg: Vector2 = pts[i + 1] - pts[i]
			var ln: float = seg.length()
			while next < acc + ln:
				var d: Vector2 = seg / ln
				var wd: float = rng.randf_range(1.6, 2.4)
				var q: Vector2 = pts[i] + d * (next - acc) + Vector2(-d.y, d.x) * way * (width * 0.5 - rng.randf_range(0.4, 1.0) - wd * 0.5)
				var along := Vector3(d.x, 0.0, d.y) * way      # one blob, two ways round
				out.append(Transform3D(Basis(along * rng.randf_range(3.0, 6.0), Vector3.UP, along.cross(Vector3.UP) * wd), Vector3(q.x, PUDDLE_Y, q.y)))
				way = -way
				next += PUDDLE_EVERY * rng.randf_range(0.7, 1.3)
			acc += ln
	return out


static func _sheet_mesh() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1410
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for i: int in STREAKS_RAIN:
		var p := Vector3(rng.randf(), rng.randf(), rng.randf())
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			v.append(p)
			uv.append(c)
		var k: int = i * 4
		idx.append_array(PackedInt32Array([k, k + 1, k + 2, k, k + 2, k + 3]))
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## 4 Hz: a mission started or ended, the camera went under a roof, the shop fronts came late.
func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = TICK_S
	refresh()
	if not active:
		return
	if not fronts_done:
		_retry -= TICK_S
		if _retry <= 0.0:
			_retry = RETRY_S
			_build()
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or sheet == null:
		return
	_ray.from = cam.global_position
	_ray.to = cam.global_position + Vector3(0.0, COVER_M, 0.0)
	covered = not get_world_3d().direct_space_state.intersect_ray(_ray).is_empty()
	sheet.visible = not covered
