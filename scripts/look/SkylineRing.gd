# File: res://scripts/look/SkylineRing.gd
# Wave 11 look3 (spec 14.11): the far city round the horizon, a child of SkyDome: one cylinder as if 2 500 m away round
# whatever camera renders it (skyline_ring.gdshader puts it at the far plane, so every real building stands in front and
# only its angle matters: the mesh is one metre wide). Two rows of a code-drawn silhouette (skyline_ring.png) tinted with
# the look's fog colour; at night a sparse row of lit windows. One draw call, no collider, no _process.
class_name SkylineRing
extends MeshInstance3D

const SHADER: String = "res://assets/shaders/skyline_ring.gdshader"
const RADIUS_M: float = 2500.0
const HEIGHT_M: float = 230.0               # the texture's full height; the towers reach about half of it
const SINK_M: float = 25.0
const SEGMENTS: int = 48
## How far each row leans from the fog colour toward the look's top colour, the opacity, the lit windows.
const TINT: Dictionary = {
	"dawn": {"far": 0.12, "near": 0.3, "a": 0.8, "dots": 0.0},
	"day": {"far": 0.18, "near": 0.36, "a": 0.75, "dots": 0.0},
	"sunset": {"far": 0.16, "near": 0.4, "a": 0.85, "dots": 0.35},
	"night": {"far": 0.25, "near": 0.6, "a": 0.9, "dots": 1.0},
	"indoor": {"far": 0.18, "near": 0.36, "a": 0.0, "dots": 0.0},
}

static var _tex: Texture2D = null
static var _mesh: ArrayMesh = null

var mat: ShaderMaterial


func _init() -> void:
	if _tex == null:
		_tex = FPTUCampusBuilder.load_texture("skyline_ring.png")
	if _mesh == null:
		_mesh = _ring_mesh()
	mesh = _mesh
	mat = ShaderMaterial.new()
	mat.shader = load(SHADER) as Shader
	mat.set_shader_parameter(&"skyline", _tex)
	mat.render_priority = -99                # over the clouds, under everything else transparent
	material_override = mat
	extra_cull_margin = SkyDome.CULL_M
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED


func tint(look: String, overcast: float) -> void:
	var t: Dictionary = TINT.get(look, TINT["day"])
	var p: Dictionary = ViceStyle.LOOKS.get(look, ViceStyle.LOOKS["day"])
	var fog: Color = p["fog"]
	var top: Color = p["top"]
	mat.set_shader_parameter(&"far_col", fog.lerp(top, float(t["far"])))
	mat.set_shader_parameter(&"near_col", fog.lerp(top, float(t["near"])))
	mat.set_shader_parameter(&"alpha", float(t["a"]) * (1.0 - 0.6 * overcast))
	mat.set_shader_parameter(&"dots", float(t["dots"]) * (1.0 - 0.5 * overcast))


static func _ring_mesh() -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var y0: float = -SINK_M / RADIUS_M
	var y1: float = (HEIGHT_M - SINK_M) / RADIUS_M
	for i: int in range(SEGMENTS + 1):
		var u: float = float(i) / float(SEGMENTS)
		var d := Vector3(cos(u * TAU), 0.0, sin(u * TAU))
		v.append(d + Vector3(0.0, y0, 0.0))
		v.append(d + Vector3(0.0, y1, 0.0))
		uv.append(Vector2(u, 1.0))
		uv.append(Vector2(u, 0.0))
		if i < SEGMENTS:
			var k: int = i * 2
			idx.append_array(PackedInt32Array([k, k + 1, k + 2, k + 1, k + 3, k + 2]))
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m
