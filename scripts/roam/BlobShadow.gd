# File: res://scripts/roam/BlobShadow.gd
# Wave 10 stream street (plan task 8): the soft dark blob on the ground under a walker, a vehicle and the far crowd, so
# they stand on the street at night and past the sun's shadow distance. NightRoads' lamp pool recipe (a radial
# GradientTexture2D, alpha 1 -> 0, on a flat quad, unshaded, no depth write) turned dark: black, mixed instead of added.
# One shared quad and one shared material; a blob is a child of its body (it rides along, no per-frame work, no shadow
# map), drawn to a range that grows with its size. The far crowd (CrowdImpostors) draws all of its blobs with one
# MultiMesh it fills in flush().
class_name BlobShadow
extends RefCounted

const NODE_NAME: String = "BlobShadow"
## Height over the body's origin: a vehicle's origin is on the carriageway (MapBuilder.ROAD_Y), so a little over it.
const Y: float = 0.03
## A walker's: people stand on the physics floor (y 0) also where MapBuilder draws the raised footway ribbon over it
## (FOOTWAY_Y 0.12), so their blob goes just over the ribbon (and under the kerb top, 0.15); on the road or an apron it
## floats about 0.1 m, which the soft edge hides.
const WALKER_Y: float = MapBuilder.FOOTWAY_Y + 0.02
## Darkness at the middle of the blob (the gradient keeps most of it to about half way, then fades it to nothing at the
## rim): a walker's feet hide the middle, so the ring around them has to read on bright paving, where the filmic tone
## map (white 6) squeezes a mild darkening to almost nothing (0.42 and 0.58 did not show in the shots).
const ALPHA: float = 0.85
## The quad's side over the footprint: the radial fade makes the dark part about the footprint.
const SPREAD: float = 1.25
## Draw range: VIS_PER_M m per metre of the longer side, clamped (a walker 50 m, a car about 135 m, a bus 160 m).
const VIS_PER_M: float = 35.0
const VIS_MIN: float = 50.0
const VIS_MAX: float = 160.0
const VIS_FADE: float = 8.0
## Drawn after the lamp pools (render priority 0): a blob darkens a lit patch the same way at every angle (no flicker
## from the two transparent layers trading places).
const PRIORITY: int = 1

static var _mat: StandardMaterial3D
static var _quad: PlaneMesh


## A blob under body: footprint size (x across, y along the body's local Z) in metres, y over the body's origin (Y, or
## WALKER_Y for people). Called again on the same body it resizes the blob it has. Returns the blob (a MeshInstance3D
## named NODE_NAME). reach > 0: its draw range in metres instead of the size's (a walker's reaches its tier swap).
static func under(body: Node3D, size: Vector2, y: float = Y, reach: float = 0.0) -> MeshInstance3D:
	var mi: MeshInstance3D = body.get_node_or_null(NODE_NAME) as MeshInstance3D
	if mi == null:
		mi = MeshInstance3D.new()
		mi.name = NODE_NAME
		mi.mesh = quad()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		mi.visibility_range_end_margin = VIS_FADE
		body.add_child(mi)
	mi.position = Vector3(0.0, y, 0.0)
	mi.scale = Vector3(size.x * SPREAD, 1.0, size.y * SPREAD)
	mi.visibility_range_end = reach if reach > 0.0 else clampf(VIS_PER_M * maxf(size.x, size.y), VIS_MIN, VIS_MAX)
	return mi


## The far crowd's blobs: one MultiMesh of n quads (transforms from blob_xform, the count set by the caller).
static func multimesh(n: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad()
	mm.instance_count = n
	mm.visible_instance_count = 0
	return mm


## The transform of a blob of footprint size, y over the point p (the blob turned by yaw).
static func blob_xform(p: Vector3, yaw: float, size: Vector2, y: float = Y) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(size.x * SPREAD, 1.0, size.y * SPREAD)), p + Vector3(0.0, y, 0.0))


## The shared 1 m quad (facing up) with the blob material.
static func quad() -> PlaneMesh:
	if _quad == null:
		_quad = PlaneMesh.new()
		_quad.size = Vector2.ONE
		_quad.material = material()
	return _quad


## The lamp pool's material turned dark: black, alpha from the radial gradient (a soft core, then the fade), mixed.
static func material() -> StandardMaterial3D:
	if _mat != null:
		return _mat
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	g.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	g.add_point(0.6, Color(1.0, 1.0, 1.0, 0.8))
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
	m.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.albedo_color = Color(0.0, 0.0, 0.0, ALPHA)
	m.albedo_texture = tex
	m.render_priority = PRIORITY
	m.set_meta("vice_done", true)
	_mat = m
	return m
