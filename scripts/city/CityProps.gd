# File: res://scripts/city/CityProps.gd
# Shared props of the wave "phố thật" (brief 2026-11-19-real-streets-brief.md step 0 item 8; plan
# docs/superpowers/plans/2026-11-19-rs-data.md), used by several streams (roads: the D1 median palms; landmarks: the
# Golden Eagle ring and The Oasis; parks: the central lawn ring), so they land first and nobody copies them.
#   date_palm_mesh(height) -> ArrayMesh: a Phoenix-type date palm (SV1, SV2.3: 4 to 6 m) as ONE surface with vertex
#       colours: a squat six-sided trunk 0.56 m across whose rings turn by half a facet each step (a diamond pattern drawn
#       by code, bark #8F8578 with darker rings), and 16 arching fronds #4E7A3E (8 rising, 8 drooping), double-sided.
#       Base at y = 0, the crown top at `height`. Meshes are cached per height (0.1 m steps), the material is shared.
#   multimesh(parent, mesh, xforms, range_m) -> MultiMeshInstance3D: one instance node for every transform, visibility
#       range end range_m (fading over the last 10 %). Shadows up to SHADOW_MAX_M: a field with range_m <= SHADOW_MAX_M
#       casts from the node itself; a longer one casts none from the node but gets a child "Shadow" that shares the
#       same MultiMesh, SHADOWS_ONLY, visible up to SHADOW_MAX_M (one shadow-pass draw, only up close; review rs-data
#       S7). No collider. Every node is named "CityProps": give it your own name when you add several under one parent.
# Static only, no node lookups, no autoload names (class_name scripts compile before the autoloads in --script tests).
class_name CityProps
extends RefCounted

const BARK: Color = Color("#8F8578")
const BARK_DARK: Color = Color("#6F675C")
const FROND: Color = Color("#4E7A3E")
const FROND_TIP: Color = Color("#6E9A52")
const TRUNK_R: float = 0.28
const TRUNK_SIDES: int = 6
const FRONDS: int = 16
const FROND_SEGMENTS: int = 4
const SHADOW_MAX_M: float = 120.0
const FROND_LEN: float = 0.55        # frond length / palm height
const FROND_ROOT: float = 0.15       # fronds start this far above the trunk top
const FROND_PEAK: float = 0.15625    # 0.75^2 / (4 * 0.9): the highest point of an upper frond, per metre of frond

static var _mat: StandardMaterial3D = null
static var _cache: Dictionary = {}


## The shared vertex-colour material of the props (double-sided for the fronds).
static func material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true   # the BARK / FROND colours are sRGB; without it the palms read pale mint
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat.roughness = 0.9
	return _mat


## A date palm `height` m tall (clamped to 3..8 m), base at the origin. One surface, cached per 0.1 m.
static func date_palm_mesh(height: float) -> ArrayMesh:
	var h: float = clampf(snappedf(height, 0.1), 3.0, 8.0)
	var key: int = int(round(h * 10.0))
	if _cache.has(key):
		return _cache[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# the upper fronds peak FROND_PEAK * length above their root (max of rise * t - 0.9 t^2), so the crown top is at h
	var trunk_h: float = h - FROND_ROOT - h * FROND_LEN * FROND_PEAK
	_trunk(st, trunk_h)
	_fronds(st, trunk_h, h)
	st.generate_normals()
	var mesh: ArrayMesh = st.commit()
	mesh.surface_set_material(0, material())
	mesh.surface_set_name(0, "date_palm")
	_cache[key] = mesh
	return mesh


## One MultiMeshInstance3D of `mesh` at every transform of `xforms` (Array of Transform3D), added under `parent` (when
## not null), visible up to `range_m` metres.
static func multimesh(parent: Node3D, mesh: Mesh, xforms: Array, range_m: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i: int in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "CityProps"
	mmi.multimesh = mm
	mmi.visibility_range_end = range_m
	mmi.visibility_range_end_margin = range_m * 0.1
	mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	if range_m <= SHADOW_MAX_M:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	else:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sh := MultiMeshInstance3D.new()
		sh.name = "Shadow"
		sh.multimesh = mm
		sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		sh.visibility_range_end = SHADOW_MAX_M
		sh.visibility_range_end_margin = SHADOW_MAX_M * 0.1
		mmi.add_child(sh)
	if parent != null:
		parent.add_child(mmi)
	return mmi


# --- geometry ---------------------------------------------------------------------------------------------------------

static func _trunk(st: SurfaceTool, trunk_h: float) -> void:
	var rings: int = maxi(4, int(trunk_h / 0.35))
	var prev := PackedVector3Array()
	for k: int in range(rings + 1):
		var y: float = trunk_h * float(k) / float(rings)
		var r: float = TRUNK_R * (1.18 - 0.22 * float(k) / float(rings))       # a slightly swollen foot
		var turn: float = (PI / TRUNK_SIDES) * float(k % 2)                      # half a facet per ring: diamonds
		var ring := PackedVector3Array()
		for s: int in range(TRUNK_SIDES):
			var a: float = TAU * float(s) / TRUNK_SIDES + turn
			ring.append(Vector3(cos(a) * r, y, sin(a) * r))
		if k > 0:
			var c: Color = BARK if k % 2 == 0 else BARK_DARK
			for s: int in range(TRUNK_SIDES):
				var s1: int = (s + 1) % TRUNK_SIDES
				_tri(st, prev[s], ring[s], prev[s1], c)
				_tri(st, prev[s1], ring[s], ring[s1], c)
		prev = ring
	# the cap under the crown
	var top := Vector3(0.0, trunk_h, 0.0)
	for s: int in range(TRUNK_SIDES):
		_tri(st, prev[s], top, prev[(s + 1) % TRUNK_SIDES], BARK_DARK)


static func _fronds(st: SurfaceTool, base_y: float, h: float) -> void:
	var length: float = h * FROND_LEN
	for f: int in range(FRONDS):
		var upper: bool = f % 2 == 0
		var yaw: float = TAU * float(f) / FRONDS + (0.0 if upper else PI / FRONDS)
		var rise: float = 0.75 if upper else 0.15        # initial slope; gravity bends every frond over
		var dir := Vector3(cos(yaw), 0.0, sin(yaw))
		var side := Vector3(-dir.z, 0.0, dir.x)
		var pts := PackedVector3Array()
		var widths := PackedFloat32Array()
		for i: int in range(FROND_SEGMENTS + 1):
			var t: float = float(i) / FROND_SEGMENTS
			var out: float = length * t
			var y: float = base_y + FROND_ROOT + length * (rise * t - 0.9 * t * t)
			pts.append(dir * out + Vector3(0.0, y, 0.0))
			widths.append(0.42 * sin(PI * minf(1.0, t * 1.15 + 0.05)))
		for i: int in range(FROND_SEGMENTS):
			var a: Vector3 = pts[i]
			var b: Vector3 = pts[i + 1]
			var wa: float = widths[i]
			var wb: float = widths[i + 1]
			var c: Color = FROND.lerp(FROND_TIP, float(i) / FROND_SEGMENTS)
			_tri(st, a - side * wa, b - side * wb, a + side * wa, c)
			_tri(st, a + side * wa, b - side * wb, b + side * wb, c)


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	st.set_color(col)
	st.add_vertex(a)
	st.set_color(col)
	st.add_vertex(b)
	st.set_color(col)
	st.add_vertex(c)
