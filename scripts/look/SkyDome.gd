# File: res://scripts/look/SkyDome.gd
# Wave 11 look3 (spec 14.9): the clouds over the open world. The sky itself (three colour bands, the sun disc, the moon, the
# stars) is sky_vice.gdshader, set per look by ViceStyle.sky_material for every scene of the game; this RoamExtras member
# adds the cloud dome and the far skyline (SkylineRing, its child), both drawn round whatever camera renders them, so there
# is no _process and nothing to follow.
#   - tinted per look (CLOUDS): cream tops by day, a pink underside at sunset, dark violet at night;
#   - two sets behind [Shift+F10] "mây": A ít mây (default), B nhiều mây (LookSwitch.add_row, saved as look/may);
#   - reapplied by ViceStyle.LOOK_GROUP after every time-of-day, quality or art-style change (hidden in classic) and by the
#     row's apply_fn on every pick; no poll;
#   - overcast (RainNight): the sky's `overcast`, the clouds closed and dark.
class_name SkyDome
extends Node3D

const CLOUD_SHADER: String = "res://assets/shaders/cloud_dome.gdshader"
const SETS: Dictionary = {"A": "ít mây", "B": "nhiều mây"}
const SET_DEFAULT: String = "A"
const COVER: Dictionary = {"A": 0.3, "B": 0.56}
const STREAKS: Dictionary = {"A": 0.45, "B": 0.9}
## lit = the tops, under = the flat undersides, a = the dome's opacity.
const CLOUDS: Dictionary = {
	"dawn": {"lit": Color("#fff0d6"), "under": Color("#e88fa6"), "a": 0.92},
	"day": {"lit": Color("#ffffff"), "under": Color("#a9cfe6"), "a": 0.94},
	"sunset": {"lit": Color("#ffd9a0"), "under": Color("#d9487e"), "a": 0.92},
	"night": {"lit": Color("#4a3a86"), "under": Color("#1d1240"), "a": 0.8},
	"indoor": {"lit": Color("#ffffff"), "under": Color("#b4d2e2"), "a": 0.9},
}
const RAIN_CLOUDS: Dictionary = {"lit": Color("#3a3060"), "under": Color("#171029"), "a": 0.95}
## How far the engine's culling is told to reach round the unit-sized meshes (their real AABB stays small: the cinematic
## clutter test and every other box test pass them by).
const CULL_M: float = 16000.0

static var cloud_set: String = SET_DEFAULT
static var _live: Array = []                 # WeakRef of SkyDome
static var _tex: Texture2D = null

var roam: Node3D
var look: String = ""
var overcast: float = 0.0
var clouds: MeshInstance3D
var ring: SkylineRing
var _mat: ShaderMaterial


static func attach(r: Node3D) -> Node:
	register_look_row()
	var d := SkyDome.new()
	d.name = "SkyDome"
	d.setup(r)
	return d


static func register_look_row() -> void:
	LookSwitch.add_row("may", "mây", SETS, func(id: String) -> void: SkyDome.set_clouds(id), SET_DEFAULT)


## Picks a cloud set ("A" | "B") and shows it at once. false for an unknown set.
static func set_clouds(set_id: String) -> bool:
	if not SETS.has(set_id):
		return false
	cloud_set = set_id
	var keep: Array = []
	for w: WeakRef in _live:
		var d: SkyDome = w.get_ref() as SkyDome
		if d != null:
			d.refresh()
			keep.append(w)
	_live = keep
	return true


func setup(r: Node3D) -> void:
	roam = r
	add_to_group(ViceStyle.LOOK_GROUP)
	_live.append(weakref(self))
	if _tex == null:
		_tex = FPTUCampusBuilder.load_texture("sky_clouds.png")
	position = Vector3(0.0, -900.0, 0.0)     # the meshes ignore it; their small boxes are out of everybody's way
	_mat = ShaderMaterial.new()
	_mat.shader = load(CLOUD_SHADER) as Shader
	_mat.set_shader_parameter(&"clouds", _tex)
	_mat.render_priority = -100              # before every other transparent thing
	var sph := SphereMesh.new()
	sph.radius = 1.0
	sph.height = 1.0
	sph.is_hemisphere = true
	sph.radial_segments = 32
	sph.rings = 10
	clouds = MeshInstance3D.new()
	clouds.name = "Clouds"
	clouds.mesh = sph
	clouds.material_override = _mat
	clouds.extra_cull_margin = CULL_M
	clouds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	clouds.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(clouds)
	ring = SkylineRing.new()
	ring.name = "SkylineRing"
	add_child(ring)
	on_vice_look(roam, String(roam.get_meta("vice_look", "")) if roam != null else "")


## ViceStyle.LOOK_GROUP: the scene was styled again ("" = the classic style: no dome).
func on_vice_look(root: Node, new_look: String) -> void:
	if root != roam:
		return
	look = new_look
	refresh()


## RainNight: 0 = the look's own sky, 1 = closed clouds.
func set_overcast(v: float) -> void:
	overcast = clampf(v, 0.0, 1.0)
	refresh()


func refresh() -> void:
	visible = CLOUDS.has(look)
	if not visible:
		return
	var c: Dictionary = CLOUDS[look]
	var wet: bool = overcast > 0.0
	_mat.set_shader_parameter(&"lit_col", (c["lit"] as Color).lerp(RAIN_CLOUDS["lit"], overcast))
	_mat.set_shader_parameter(&"under_col", (c["under"] as Color).lerp(RAIN_CLOUDS["under"], overcast))
	_mat.set_shader_parameter(&"alpha", lerpf(float(c["a"]), float(RAIN_CLOUDS["a"]), overcast))
	_mat.set_shader_parameter(&"cover", 0.62 if wet else float(COVER[cloud_set]))
	_mat.set_shader_parameter(&"streaks", 1.0 if wet else float(STREAKS[cloud_set]))
	var sky: ShaderMaterial = sky_of(roam)
	if sky != null:
		sky.set_shader_parameter(&"overcast", overcast)
	ring.tint(look, overcast)


## The Xavalo City sky material of a scene, or null (classic).
static func sky_of(root: Node) -> ShaderMaterial:
	var we: WorldEnvironment = root.get_node_or_null("WorldEnvironment") as WorldEnvironment if root != null else null
	if we == null or we.environment == null or we.environment.sky == null:
		return null
	return we.environment.sky.sky_material as ShaderMaterial
