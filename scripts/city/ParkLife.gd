# File: res://scripts/city/ParkLife.gd
# Wave "phố thật", stream parks (brief docs/superpowers/plans/2026-11-19-real-streets-brief.md "Stream parks"; plan
# docs/superpowers/plans/2026-11-19-rs-parks.md). The places of the 36 ha park a Vinhomes Grand Park resident knows,
# built once from the step 0 landmarks (MapData.landmark): the Light Park's 15 super trees, the central lawn, the
# beach, the water park as a skyline and the golf range.
#
# A RoamExtras member: attach(roam) builds everything in one pass and returns the node (story and free roam alike: it is
# scenery). Nothing ticks: no _process, no timer. The night colour work is ONE overlay mesh ("ParkGlow", group
# "vice_neon", so ViceStyle shows it only at night in the Xavalo City art style) with one shared ShaderMaterial (GLOW_CODE)
# that cycles the LED pixels on TIME, on the GPU.
#   UV2.x = colour phase, UV2.y = mode: 0 the super-tree LED pixels (cyan, magenta, violet, green, white cycling, energy
#   tree_energy), 1 a solid static glow in the vertex colour (kerb rings, globes, floodlights), 2 static multicoloured
#   fairy-light dots (the lantern zone). UV is in "pixel" units: one LED dot per unit.
# Look sets "cây đèn" (the LookSwitch row "tree", register_look_row): A 1.6, B 2.4 (default), C 3.2 = tree_energy (pick()).
#
# Wave 10 (stream street, plan task 9): the night light on the ground, ONE more mesh ("ParkPools", group "vice_neon" like
# ParkGlow, shown only at night): NightRoads' lamp pool recipe (radial fade, added light) in vertex colours, a pool under
# every lamp, bollard, lantern tree and super tree, the four floodlights on the central lawn and the super trees' colour
# spill on the grass around the plaza (strongest at the trees, gone 150 m out: a falloff, not a flat wash). No light node.
# Clusters (one MeshInstance3D each, at most two surfaces: vertex colour, lattice / net alpha scissor or sand; the paving
# of every cluster in one shadowless "ParkPaving"; shadows only on LightPark, Lawn and WaterPark;
# palms through CityProps.multimesh). Every piece passes spot_free(): off carriageways and their aprons, footway ribbons,
# buildings, water, pools, the street stream's `night_market` rectangle, and CINE_CLEAR_M from every baked cinematic
# stage (NightRoads.cine_clear_points). Colliders (one StaticBody3D, MAX_SHAPES): trunks, masts, the big top, towers and
# the golf shed only; nothing on a path, road, lane or story marker.
# Static helpers only use class_name scripts (no autoload names: LookSwitch, compiled before the autoloads in --script
# tests, references this class).
class_name ParkLife
extends Node3D

const TREE_SETS: Dictionary = {"A": 1.6, "B": 2.4, "C": 3.2}
const TREE_ORDER: Array[String] = ["A", "B", "C"]
const TREE_DEFAULT: String = "B"
const NEAR_M: float = 120.0             # [F10] at night cycles "cây đèn" within this distance of `light_park`:
                                        # the plaza (about 120 x 100 m) and its edge; the night market (127.7 m), the
                                        # mall entrance and the rs_mall camera keep the city night sets
const STATIC_GLOW: float = 1.6          # kerb rings, globes, lamps (= ViceStyle.SIGN_ENERGY_DEFAULT)
const CINE_CLEAR_M: float = 45.0
const MAX_SHAPES: int = 30
const LED_PITCH_M: float = 0.35         # one LED dot per 0.35 m on the super trees
const CELL_M: float = 32.0
const SMALL_RANGE_M: float = 400.0      # small props (the bedding tufts) are seen to this distance
const BUILDING_REACH_M: float = 400.0   # no building is this wide (the widest is 160 m): one far corner puts it out
const MAX_MARGIN_M: float = 12.0        # spot_free() margins up to this use the grid; above it every road is scanned
const BOUNDS: Rect2 = Rect2(3250.0, -400.0, 1500.0, 1250.0)

# super trees (SV5.2)
const TRUNK_R0: float = 0.9
const TRUNK_R1: float = 0.3
const CANOPY_DEPTH: float = 2.0
const CANOPY_R_SMALL: float = 4.5
const CANOPY_R_BIG: float = 5.0
const BIG_TREE_M: float = 16.0
const LATTICE_TILE_M: float = 1.5
const KERB_H: float = 0.45
const KERB_W: float = 0.3
const WHITE: Color = Color("#F3F3F0")
const KERB_GREY: Color = Color("#D9D6CE")
const SOIL: Color = Color("#5B4632")
const LEAF: Color = Color("#3E7030")
const BED_RED: Color = Color("#C8243A")
const RING_BLUE: Color = Color("#2F7BFF")
const GLOBE_WARM: Color = Color("#FFE2B0")
const LAMP_BLACK: Color = Color("#1E1E20")
const STATUE_WHITE: Color = Color("#F2F1EC")
const PAVING_TILE_M: float = 4.0
## Wave 10 night pools (radius m, colour with its strength in alpha): see the header.
const POOL_Y: float = 0.08              # over the plaza paving (0.028), the lawn ring (0.027) and a road's lane overlay
const POOL_RANGE_M: float = 900.0       # like ParkGlow
const SPILL_R: float = 150.0
const SPILL_COL := Color(0.62, 0.5, 1.0, 0.24)
const TREE_POOL_COLS: Array[Color] = [Color(0.25, 0.9, 1.0, 0.34), Color(1.0, 0.35, 0.85, 0.34), Color(0.62, 0.45, 1.0, 0.34), Color(0.35, 1.0, 0.6, 0.3)]
const LAMP_POOL := Color(1.0, 0.88, 0.68, 0.34)
const LAMP_POOL_R: float = 6.5
const BOLLARD_POOL_R: float = 2.2
const LANTERN_POOL := Color(1.0, 0.8, 0.55, 0.26)
const LANTERN_POOL_R: float = 5.0
const FLOOD_POOL := Color(0.86, 0.9, 1.0, 0.17)   # four overlap on the lawn centre
const FLOOD_POOL_R: float = 60.0
const SAND_TILE_M: float = 6.0

const GLOW_CODE: String = """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform float tree_energy = 2.4;
uniform float static_energy = 1.6;
uniform float speed = 0.14;

vec3 pal(int i) {
	if (i == 0) return vec3(0.204, 0.878, 1.0);
	if (i == 1) return vec3(1.0, 0.247, 0.706);
	if (i == 2) return vec3(0.541, 0.361, 1.0);
	if (i == 3) return vec3(0.298, 1.0, 0.478);
	return vec3(1.0);
}

vec3 cycle(float t) {
	float k = mod(t, 5.0);
	int i = int(floor(k));
	return mix(pal(i), pal((i + 1) % 5), smoothstep(0.6, 1.0, fract(k)));
}

void fragment() {
	float mode = UV2.y;
	vec3 col = pow(COLOR.rgb, vec3(2.2));   // the vertex colours are sRGB hexes
	float e = static_energy;
	if (mode < 0.5) {
		col = cycle(TIME * speed + UV2.x + UV.y * 0.03 + UV.x * 0.015);
		e = tree_energy;
	} else if (mode > 1.5) {
		float h = fract(sin(dot(floor(UV), vec2(12.9898, 78.233))) * 43758.5453);
		col = pal(int(h * 4.99));
	}
	if (mode < 0.5 || mode > 1.5) {
		float w = fwidth(UV.x) + fwidth(UV.y);
		float far = smoothstep(0.35, 0.8, w);
		if (far < 0.5 && length(fract(UV) - 0.5) > 0.3) {
			discard;
		}
		e *= mix(1.0, 0.4, far);
	}
	ALBEDO = col * e;
}
"""

## The "cây đèn" set in use (TREE_SETS key). LookSwitch's row "tree" picks it and saves it (look/tree).
static var tree_set: String = TREE_DEFAULT
static var _glow_mat: ShaderMaterial = null
static var _mats: Dictionary = {}
static var _texs: Dictionary = {}

## Test hooks: build time, placed pieces per kind (Array of Vector2 / Vector3), collision shapes, the glow node.
var build_ms: float = 0.0
var placed: Dictionary = {}
var shapes: int = 0
var glow: MeshInstance3D = null
var pools: MeshInstance3D = null      # Wave 10: the night pools (see the header)
var pool_count: int = 0
var body: StaticBody3D = null
var build_parts: Dictionary = {}      # part -> ms of the last build (test hook)
var md: MapData = null

var _glow_geo: Geo = null
var _paving: Geo = null               # the flat paving of every cluster: one surface, no shadows
var _tufts: Geo = null                # the Light Park's bedding tufts: one shadowless surface, small-prop range
var _segs: Array = []                 # [a: Vector2, b: Vector2, clear: float]
var _grid: Dictionary = {}            # Vector2i -> PackedInt32Array of _segs indices
var _polys: Array = []                # [poly: PackedVector2Array, bbox: Rect2, kind: String]
var _pgrid: Dictionary = {}           # Vector2i -> PackedInt32Array of _polys indices (bbox grown by MAX_MARGIN_M)
var _cine: PackedVector2Array = PackedVector2Array()
var _pv := PackedVector3Array()       # Wave 10: the night pools' quads (vertex, colour, UV)
var _pc := PackedColorArray()
var _puv := PackedVector2Array()
var _market: Rect2 = Rect2()


# --- geometry ---------------------------------------------------------------------------------------------------------

## Triangle soup with flat normals, vertex colours, UV and UV2. Every triangle gets the winding that faces away from the
## `inside` hint (Godot's front faces are clockwise), so solids light correctly with culling on or off.
class Geo:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var glow2: Vector2 = Vector2.ZERO       # UV2 written with every vertex (the glow phase / mode)

	func tri(a: Vector3, b: Vector3, d: Vector3, col: Color, inside: Vector3, ua: Vector2 = Vector2.ZERO,
			ub: Vector2 = Vector2.ZERO, ud: Vector2 = Vector2.ZERO) -> void:
		var nn: Vector3 = (d - a).cross(b - a)
		if nn.length_squared() < 1e-12:
			return
		nn = nn.normalized()
		if nn.dot((a + b + d) / 3.0 - inside) < 0.0:
			var t: Vector3 = b
			b = d
			d = t
			var tu: Vector2 = ub
			ub = ud
			ud = tu
			nn = -nn
		v.append(a)
		v.append(b)
		v.append(d)
		uv.append(ua)
		uv.append(ub)
		uv.append(ud)
		n.append(nn)
		n.append(nn)
		n.append(nn)
		c.append(col)
		c.append(col)
		c.append(col)
		uv2.append(glow2)
		uv2.append(glow2)
		uv2.append(glow2)

	func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, col: Color, inside: Vector3, ua: Vector2 = Vector2.ZERO,
			ub: Vector2 = Vector2.ZERO, ud: Vector2 = Vector2.ZERO, ue: Vector2 = Vector2.ZERO) -> void:
		tri(a, b, d, col, inside, ua, ub, ud)
		tri(a, d, e, col, inside, ua, ud, ue)

	## A vertical tapered prism (r0 at base.y, r1 at base.y + h). uv_m > 0: UV in units of uv_m metres (around, up).
	func prism(base: Vector3, h: float, r0: float, r1: float, sides: int, col: Color, top: bool = false,
			bottom: bool = false, uv_m: float = 0.0, rot: float = 0.0, uv_slant: bool = false) -> void:
		var top_c: Vector3 = base + Vector3(0.0, h, 0.0)
		var slant: float = Vector2(r1 - r0, h).length()
		for s: int in range(sides):
			var a0: float = rot + TAU * float(s) / sides
			var a1: float = rot + TAU * float(s + 1) / sides
			var d0 := Vector3(cos(a0), 0.0, sin(a0))
			var d1 := Vector3(cos(a1), 0.0, sin(a1))
			var p0: Vector3 = base + d0 * r0
			var p1: Vector3 = base + d1 * r0
			var q0: Vector3 = top_c + d0 * r1
			var q1: Vector3 = top_c + d1 * r1
			var hint: Vector3 = base + Vector3(0.0, h * 0.5, 0.0) - (d0 + d1) * 0.001
			if uv_m > 0.0:
				var tiles: float = maxf(1.0, roundf(maxf(r0, r1) * TAU / uv_m))   # whole tiles round: no seam
				var u0: float = tiles * float(s) / sides
				var u1: float = tiles * float(s + 1) / sides
				var vt: float = (slant if uv_slant else h) / uv_m
				quad(p0, p1, q1, q0, col, hint, Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, vt), Vector2(u0, vt))
			else:
				quad(p0, p1, q1, q0, col, hint)
			if top and r1 > 0.001:
				tri(top_c, q0, q1, col, top_c - Vector3(0.0, 1.0, 0.0))
			if bottom and r0 > 0.001:
				tri(base, p0, p1, col, base + Vector3(0.0, 1.0, 0.0))

	## An axis-aligned (by `basis`) box.
	func box(center: Vector3, size: Vector3, col: Color, basis: Basis = Basis.IDENTITY) -> void:
		var hx: Vector3 = basis.x * size.x * 0.5
		var hy: Vector3 = basis.y * size.y * 0.5
		var hz: Vector3 = basis.z * size.z * 0.5
		var p: Array[Vector3] = []
		for i: int in range(8):
			p.append(center + hx * (1.0 if i & 1 else -1.0) + hy * (1.0 if i & 2 else -1.0) + hz * (1.0 if i & 4 else -1.0))
		for f: Array in [[0, 1, 3, 2], [4, 5, 7, 6], [0, 1, 5, 4], [2, 3, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5]]:
			quad(p[f[0]], p[f[1]], p[f[2]], p[f[3]], col, center)

	## A low-poly sphere.
	func sphere(center: Vector3, r: float, col: Color, rings: int = 4, segs: int = 8, squash: float = 1.0, uv_m: float = 0.0) -> void:
		var tiles: float = maxf(1.0, roundf(TAU * r / uv_m)) if uv_m > 0.0 else 0.0
		var vt: float = PI * r / uv_m if uv_m > 0.0 else 0.0
		for i: int in range(rings):
			var t0: float = PI * float(i) / rings - PI * 0.5
			var t1: float = PI * float(i + 1) / rings - PI * 0.5
			for s: int in range(segs):
				var a0: float = TAU * float(s) / segs
				var a1: float = TAU * float(s + 1) / segs
				var p00: Vector3 = center + _sp(t0, a0, r, squash)
				var p01: Vector3 = center + _sp(t0, a1, r, squash)
				var p10: Vector3 = center + _sp(t1, a0, r, squash)
				var p11: Vector3 = center + _sp(t1, a1, r, squash)
				var u00 := Vector2(tiles * float(s) / segs, vt * float(i) / rings)
				var u11 := Vector2(tiles * float(s + 1) / segs, vt * float(i + 1) / rings)
				tri(p00, p01, p11, col, center, u00, Vector2(u11.x, u00.y), u11)
				tri(p00, p11, p10, col, center, u00, u11, Vector2(u00.x, u11.y))

	## A low five-sided dome for a bedding tuft: five triangles, the base on `center` (the soil hides the rest).
	func tuft(center: Vector3, r: float, h: float, col: Color, turn: float = 0.0) -> void:
		var apex: Vector3 = center + Vector3(0.0, h, 0.0)
		var below: Vector3 = center - Vector3(0.0, r, 0.0)
		for s: int in range(5):
			var a0: float = turn + TAU * float(s) / 5.0
			var a1: float = turn + TAU * float(s + 1) / 5.0
			tri(center + Vector3(cos(a0) * r, 0.0, sin(a0) * r), center + Vector3(cos(a1) * r, 0.0, sin(a1) * r), apex, col, below)

	func _sp(t: float, a: float, r: float, squash: float) -> Vector3:
		return Vector3(cos(t) * cos(a) * r, sin(t) * r * squash, cos(t) * sin(a) * r)

	## A kerb ring: outer and inner walls and the top annulus.
	func ring(center: Vector3, r_in: float, r_out: float, h: float, segs: int, col: Color) -> void:
		var up := Vector3(0.0, h, 0.0)
		for s: int in range(segs):
			var a0: float = TAU * float(s) / segs
			var a1: float = TAU * float(s + 1) / segs
			var d0 := Vector3(cos(a0), 0.0, sin(a0))
			var d1 := Vector3(cos(a1), 0.0, sin(a1))
			var mid: Vector3 = center + (d0 + d1).normalized() * (r_in + r_out) * 0.5 + up * 0.5
			quad(center + d0 * r_out, center + d1 * r_out, center + d1 * r_out + up, center + d0 * r_out + up, col, mid)
			quad(center + d0 * r_in, center + d1 * r_in, center + d1 * r_in + up, center + d0 * r_in + up, col, mid)
			quad(center + d0 * r_in + up, center + d1 * r_in + up, center + d1 * r_out + up, center + d0 * r_out + up, col, mid - up)

	## A flat disc facing up (UV in uv_m metre units of world x / z when uv_m > 0).
	func disc(center: Vector3, r: float, segs: int, col: Color, uv_m: float = 0.0) -> void:
		var below: Vector3 = center - Vector3(0.0, 1.0, 0.0)
		for s: int in range(segs):
			var a0: float = TAU * float(s) / segs
			var a1: float = TAU * float(s + 1) / segs
			var p0: Vector3 = center + Vector3(cos(a0), 0.0, sin(a0)) * r
			var p1: Vector3 = center + Vector3(cos(a1), 0.0, sin(a1)) * r
			tri(center, p0, p1, col, below, _wuv(center, uv_m), _wuv(p0, uv_m), _wuv(p1, uv_m))

	## A flat annulus facing up.
	func annulus(center: Vector3, r_in: float, r_out: float, segs: int, col: Color, uv_m: float = 0.0) -> void:
		var below: Vector3 = center - Vector3(0.0, 1.0, 0.0)
		for s: int in range(segs):
			var a0: float = TAU * float(s) / segs
			var a1: float = TAU * float(s + 1) / segs
			var d0 := Vector3(cos(a0), 0.0, sin(a0))
			var d1 := Vector3(cos(a1), 0.0, sin(a1))
			var p: Array[Vector3] = [center + d0 * r_in, center + d1 * r_in, center + d1 * r_out, center + d0 * r_out]
			quad(p[0], p[1], p[2], p[3], col, below, _wuv(p[0], uv_m), _wuv(p[1], uv_m), _wuv(p[2], uv_m), _wuv(p[3], uv_m))

	## A flat polygon (map plane) at height y, facing up.
	func flat(poly: PackedVector2Array, y: float, col: Color, uv_m: float = 0.0) -> void:
		var idx: PackedInt32Array = Geometry2D.triangulate_polygon(poly)
		for i: int in range(0, idx.size(), 3):
			var a := Vector3(poly[idx[i]].x, y, poly[idx[i]].y)
			var b := Vector3(poly[idx[i + 1]].x, y, poly[idx[i + 1]].y)
			var d := Vector3(poly[idx[i + 2]].x, y, poly[idx[i + 2]].y)
			tri(a, b, d, col, (a + b + d) / 3.0 - Vector3(0.0, 1.0, 0.0), _wuv(a, uv_m), _wuv(b, uv_m), _wuv(d, uv_m))

	## A tube of radius r along `path` (sides facets), closed at neither end.
	func tube(path: PackedVector3Array, r: float, sides: int, col: Color) -> void:
		var prev := PackedVector3Array()
		for i: int in range(path.size()):
			var t: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
			var side: Vector3 = t.cross(Vector3.UP)
			if side.length_squared() < 1e-4:
				side = t.cross(Vector3.RIGHT)
			side = side.normalized()
			var up: Vector3 = side.cross(t).normalized()
			var ring_pts := PackedVector3Array()
			for s: int in range(sides):
				var a: float = TAU * float(s) / sides
				ring_pts.append(path[i] + (side * cos(a) + up * sin(a)) * r)
			if i > 0:
				for s: int in range(sides):
					var s1: int = (s + 1) % sides
					quad(prev[s], prev[s1], ring_pts[s1], ring_pts[s], col, (path[i] + path[i - 1]) * 0.5)
			prev = ring_pts

	## An ellipsoid (radii along basis x, y, z).
	func ellipsoid(center: Vector3, radii: Vector3, col: Color, basis: Basis = Basis.IDENTITY, rings: int = 4, segs: int = 8) -> void:
		for i: int in range(rings):
			var t0: float = PI * float(i) / rings - PI * 0.5
			var t1: float = PI * float(i + 1) / rings - PI * 0.5
			for s: int in range(segs):
				var a0: float = TAU * float(s) / segs
				var a1: float = TAU * float(s + 1) / segs
				var p: Array[Vector3] = []
				for ta: Vector2 in [Vector2(t0, a0), Vector2(t0, a1), Vector2(t1, a1), Vector2(t1, a0)]:
					var l := Vector3(cos(ta.x) * cos(ta.y) * radii.x, sin(ta.x) * radii.y, cos(ta.x) * sin(ta.y) * radii.z)
					p.append(center + basis * l)
				quad(p[0], p[1], p[2], p[3], col, center)

	func _wuv(p: Vector3, uv_m: float) -> Vector2:
		return Vector2(p.x, p.z) / uv_m if uv_m > 0.0 else Vector2.ZERO

	func empty() -> bool:
		return v.is_empty()

	func add_to(mesh: ArrayMesh, mat: Material) -> void:
		if v.is_empty():
			return
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = n
		arrays[Mesh.ARRAY_COLOR] = c
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_TEX_UV2] = uv2
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)


# --- RoamExtras, look sets --------------------------------------------------------------------------------------------

## RoamExtras: builds the parks once (null when the map has no Light Park data).
static func attach(_roam: Node3D) -> Node:
	var m: MapData = MapData.load_default()
	if m == null or not (m.landmark("light_trees") is Array):
		return null
	var n := ParkLife.new()
	n.name = "ParkLife"
	n.build(m)
	return n


## The LookSwitch row "cây đèn" ([Shift+F10] after "tòa" and "phố"): the super-tree sets, saved as look/tree. Safe to
## repeat; the label reads "LOOK · cây đèn B · 2,4".
static func register_look_row() -> void:
	var sets: Dictionary = {}
	for id: String in TREE_SETS:
		sets[id] = ("%.1f" % float(TREE_SETS[id])).replace(".", ",")
	LookSwitch.add_row("tree", "cây đèn", sets, func(id: String) -> void: ParkLife.pick(id), TREE_DEFAULT)


## Picks a "cây đèn" set (TREE_SETS key): the super-tree LED energy. false for an unknown set.
static func pick(set_id: String) -> bool:
	if not TREE_SETS.has(set_id):
		return false
	tree_set = set_id
	if _glow_mat != null:
		_glow_mat.set_shader_parameter("tree_energy", float(TREE_SETS[tree_set]))
	return true


## The set after the current one (A -> B -> C -> A).
static func next_set() -> String:
	return TREE_ORDER[(TREE_ORDER.find(tree_set) + 1) % TREE_ORDER.size()]


## The LookSwitch label of the current set ("LOOK · cây đèn B · 2,4").
static func describe() -> String:
	return "LOOK · cây đèn %s · %s" % [tree_set, ("%.1f" % float(TREE_SETS[tree_set])).replace(".", ",")]


## True when the map-plane point `p` is within NEAR_M of the Light Park.
static func near(p: Vector2) -> bool:
	var m: MapData = MapData.load_default()
	var lp: Variant = m.landmark("light_park") if m != null else null
	return lp is Array and p.distance_to(Vector2(float(lp[0]), float(lp[1]))) <= NEAR_M


## The shared night overlay material (one for every cluster).
static func glow_material() -> ShaderMaterial:
	if _glow_mat == null:
		var sh := Shader.new()
		sh.code = GLOW_CODE
		_glow_mat = ShaderMaterial.new()
		_glow_mat.shader = sh
		_glow_mat.set_shader_parameter("static_energy", STATIC_GLOW)
	if not TREE_SETS.has(tree_set):
		tree_set = TREE_DEFAULT
	_glow_mat.set_shader_parameter("tree_energy", float(TREE_SETS[tree_set]))
	return _glow_mat


static func _tex(file: String) -> Texture2D:
	if not _texs.has(file):
		_texs[file] = FPTUCampusBuilder.load_texture(file)
	return _texs[file]


## Shared materials: "vc" (vertex colour), "lattice" and "net" (alpha scissor), "paving" and "sand" (ground textures).
static func material(key: String) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true      # the colour table is in sRGB hexes (as MapBuilder's vertex-colour props)
	m.roughness = 0.9
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	match key:
		"lattice", "net":
			m.albedo_texture = _tex("park_%s.png" % key)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.5
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		"paving", "sand":
			m.albedo_texture = _tex("park_%s.png" % key)
			m.cull_mode = BaseMaterial3D.CULL_BACK
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mats[key] = m
	return m


# --- build ------------------------------------------------------------------------------------------------------------

## Builds every cluster from `m`'s landmarks under this node.
func build(m: MapData) -> void:
	register_look_row()
	var t0: int = Time.get_ticks_usec()
	md = m
	_index()
	_lap("index", t0)
	_glow_geo = Geo.new()
	_paving = Geo.new()
	body = StaticBody3D.new()
	body.name = "ParkBody"
	add_child(body)
	_build_light_park()
	_lap("light_park", t0)
	_build_lawn()
	_lap("lawn", t0)
	_build_beach()
	_lap("beach", t0)
	_build_water_park()
	_lap("water_park", t0)
	_build_golf()
	_lap("golf", t0)
	_mesh_node("ParkPaving", [[_paving, material("paving")]], 700.0, false)
	glow = _mesh_node("ParkGlow", [[_glow_geo, glow_material()]], 900.0, false)
	_lap("paving_glow", t0)
	if glow != null:
		glow.add_to_group(ViceStyle.NEON_GROUP)
		glow.visible = false        # ViceStyle shows the group at night
	pools = _pools_node()
	build_ms = float(Time.get_ticks_usec() - t0) / 1000.0


## Records the ms since the last lap under `part` in build_parts (the test prints it).
func _lap(part: String, t0: int) -> void:
	var now: float = float(Time.get_ticks_usec() - t0) / 1000.0
	var spent: float = 0.0
	for v: float in build_parts.values():
		spent += v
	build_parts[part] = now - spent


func _mesh_node(node_name: String, surfaces: Array, range_m: float, shadows: bool) -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	for s: Array in surfaces:
		var g: Geo = s[0]
		g.add_to(mesh, s[1])
	if mesh.get_surface_count() == 0:
		return null
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.visibility_range_end = range_m
	mi.visibility_range_end_margin = range_m * 0.1
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## Wave 10: one night pool (a quad, the radial fade in UV) of radius r at p, shrunk to keep CINE_CLEAR_M from every baked
## cinematic stage (dropped under 1 m); its centre is a "pool" place.
func _pool(p: Vector2, r: float, col: Color) -> void:
	for s: Vector2 in _cine:
		r = minf(r, s.distance_to(p) - CINE_CLEAR_M)
	if r < 1.0:
		return
	var y: float = POOL_Y
	var q: Array[Vector3] = [Vector3(p.x - r, y, p.y - r), Vector3(p.x + r, y, p.y - r), Vector3(p.x + r, y, p.y + r), Vector3(p.x - r, y, p.y + r)]
	var uv: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)]
	for k: int in [0, 1, 2, 0, 2, 3]:
		_pv.append(q[k])
		_puv.append(uv[k])
		_pc.append(col)
	pool_count += 1
	_place("pool", p)


## The night pools' node: one surface, the pool material, hidden until ViceStyle shows the night layer.
func _pools_node() -> MeshInstance3D:
	if _pv.is_empty():
		return null
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _pv
	arr[Mesh.ARRAY_COLOR] = _pc
	arr[Mesh.ARRAY_TEX_UV] = _puv
	var nrm := PackedVector3Array()
	nrm.resize(_pv.size())
	nrm.fill(Vector3.UP)
	arr[Mesh.ARRAY_NORMAL] = nrm
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.surface_set_material(0, pool_material())
	var mi := MeshInstance3D.new()
	mi.name = "ParkPools"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = POOL_RANGE_M
	mi.visibility_range_end_margin = POOL_RANGE_M * 0.1
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	mi.add_to_group(ViceStyle.NEON_GROUP)
	mi.visible = false
	add_child(mi)
	return mi


## The pools' shared material: NightRoads' lamp pool (radial fade, unshaded, added, no depth write, "vice_done") with the
## colour and strength from the vertex colours, both faces drawn.
static func pool_material() -> StandardMaterial3D:
	if _mats.has("pool"):
		return _mats["pool"]
	var m: StandardMaterial3D = NightRoads._pool_material()
	m.albedo_color = Color.WHITE
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats["pool"] = m
	return m


func _place(kind: String, p: Variant) -> void:
	if not placed.has(kind):
		placed[kind] = []
	(placed[kind] as Array).append(p)


func _col_cyl(base: Vector3, r: float, h: float) -> void:
	if shapes >= MAX_SHAPES:
		return
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = r
	sh.height = h
	cs.shape = sh
	cs.position = base + Vector3(0.0, h * 0.5, 0.0)
	body.add_child(cs)
	shapes += 1


func _col_box(xf: Transform3D, size: Vector3) -> void:
	if shapes >= MAX_SHAPES:
		return
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.transform = xf
	body.add_child(cs)
	shapes += 1


static func _v2(a: Variant) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))


# --- spot_free(): where things may stand -----------------------------------------------------------------------------------

## The spatial index of everything a park piece must keep off: carriageways (+ kerb and apron), footway ribbons,
## buildings, water, pools, the night market, the cinematic stages.
func _index() -> void:
	_segs.clear()
	_grid.clear()
	_polys.clear()
	_pgrid.clear()
	var area: Rect2 = BOUNDS.grow(40.0)
	for r: Dictionary in md.roads():
		var pts: PackedVector2Array = MapData.poly(r.get("points", []))
		if pts.size() < 2:
			continue
		var clear: float
		if int(r.get("lanes", 0)) <= 0:
			clear = clampf(float(r.get("width", 2.0)), 1.5, 2.5) * 0.5
		else:
			clear = float(r.get("width", 6.0)) * 0.5 + MapBuilder.KERB_W + float(r.get("walk", MapBuilder.APRON_W))
		for i: int in range(1, pts.size()):
			var a: Vector2 = pts[i - 1]
			var b: Vector2 = pts[i]
			var bb := Rect2(a, Vector2.ZERO).expand(b).grow(clear + MAX_MARGIN_M)
			if not bb.intersects(area):
				continue
			var k: int = _segs.size()
			_segs.append([a, b, clear, float(r.get("width", 6.0)) * 0.5 if int(r.get("lanes", 0)) > 0 else -1.0])
			for cx: int in range(floori(bb.position.x / CELL_M), floori(bb.end.x / CELL_M) + 1):
				for cz: int in range(floori(bb.position.y / CELL_M), floori(bb.end.y / CELL_M) + 1):
					var key := Vector2i(cx, cz)
					if not _grid.has(key):
						_grid[key] = PackedInt32Array()
					var arr: PackedInt32Array = _grid[key]
					arr.append(k)
					_grid[key] = arr
	var near_area: Rect2 = area.grow(BUILDING_REACH_M)
	for b: Dictionary in md.buildings():
		var outer: Variant = b.get("outer", [])
		if outer is Array and not (outer as Array).is_empty():
			var p0: Variant = (outer as Array)[0]
			if p0 is Array and not near_area.has_point(Vector2(float(p0[0]), float(p0[1]))):
				continue   # a building is far smaller than BUILDING_REACH_M: its first corner decides, no conversion
		_add_poly(outer, "building", area)
	for w: Dictionary in md.water():
		if w.has("outer"):
			_add_poly(w["outer"], "water", area)
	for a: Dictionary in md.areas("", "pool"):
		_add_poly(a.get("outer", []), "pool", area)
	_cine = NightRoads.cine_clear_points()
	var nm: Variant = md.landmark("night_market")
	if nm is Array and (nm as Array).size() >= 4:
		_market = Rect2(Vector2(float(nm[0]), float(nm[1])), Vector2.ZERO).expand(Vector2(float(nm[2]), float(nm[3])))


func _add_poly(pts: Variant, kind: String, area: Rect2) -> void:
	if not (pts is Array) or (pts as Array).size() < 3:
		return
	var poly: PackedVector2Array = MapData.poly(pts)
	var bb := Rect2(poly[0], Vector2.ZERO)
	for p: Vector2 in poly:
		bb = bb.expand(p)
	if not bb.intersects(area):
		return
	var k: int = _polys.size()
	_polys.append([poly, bb, kind])
	var gb: Rect2 = bb.grow(MAX_MARGIN_M)
	for cx: int in range(floori(gb.position.x / CELL_M), floori(gb.end.x / CELL_M) + 1):
		for cz: int in range(floori(gb.position.y / CELL_M), floori(gb.end.y / CELL_M) + 1):
			var key := Vector2i(cx, cz)
			if not _pgrid.has(key):
				_pgrid[key] = PackedInt32Array()
			var arr: PackedInt32Array = _pgrid[key]
			arr.append(k)
			_pgrid[key] = arr


## spot_free: true when a piece of radius `margin` may stand at map-plane point p. `allow` lists polygon kinds it may stand in
## ("pool", "water").
func spot_free(p: Vector2, margin: float = 1.0, allow: Array = []) -> bool:
	for c: Vector2 in _cine:
		if p.distance_to(c) < CINE_CLEAR_M + margin:
			return false
	if _market.size != Vector2.ZERO and _market.grow(margin).has_point(p):
		return false
	if margin > MAX_MARGIN_M:
		# a big footprint (the big top's 18 m): the grid only reaches MAX_MARGIN_M, so scan every indexed road
		for s: Array in _segs:
			var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, s[0], s[1])
			if p.distance_to(q) < float(s[2]) + margin:
				return false
	else:
		var key := Vector2i(floori(p.x / CELL_M), floori(p.y / CELL_M))
		if _grid.has(key):
			for k: int in (_grid[key] as PackedInt32Array):
				var s: Array = _segs[k]
				var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, s[0], s[1])
				if p.distance_to(q) < float(s[2]) + margin:
					return false
	var near_polys: Variant = _polys
	if margin <= MAX_MARGIN_M:
		near_polys = []
		var pkey := Vector2i(floori(p.x / CELL_M), floori(p.y / CELL_M))
		if _pgrid.has(pkey):
			for k: int in (_pgrid[pkey] as PackedInt32Array):
				(near_polys as Array).append(_polys[k])
	for e: Array in near_polys:
		if allow.has(e[2]):
			continue
		var bb: Rect2 = e[1]
		if not bb.grow(margin).has_point(p):
			continue
		var poly: PackedVector2Array = e[0]
		if Geometry2D.is_point_in_polygon(p, poly):
			return false
		if margin > 0.0:
			for i: int in range(poly.size()):
				var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, poly[i], poly[(i + 1) % poly.size()])
				if p.distance_to(q) < margin:
					return false
	return true


## The distance from p to the nearest carriageway edge (kerb + apron included) among the indexed roads within reach,
## INF when none is indexed near (test hook and the big-top rule).
func road_gap(p: Vector2) -> float:
	var best: float = INF
	for s: Array in _segs:
		var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, s[0], s[1])
		best = minf(best, p.distance_to(q) - float(s[2]))
	return best


## The distance from p to the nearest road surface edge, INF when none is near: the painted carriageway (no kerb or
## apron) and the footway ribbons (their half width) both count.
func carriage_gap(p: Vector2) -> float:
	var best: float = INF
	for s: Array in _segs:
		var half: float = float(s[3]) if float(s[3]) >= 0.0 else float(s[2])
		var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, s[0], s[1])
		best = minf(best, p.distance_to(q) - half)
	return best


# --- the Light Park (brief parks items 1 and 2, SV5.2) ----------------------------------------------------------------

func _build_light_park() -> void:
	var beds: Array = md.landmark("light_trees")
	var trees := Geo.new()       # vertex colour: kerbs, soil, cores, rims
	var lattice := Geo.new()
	_tufts = Geo.new()
	for i: int in range(beds.size()):
		var b: Array = beds[i]
		var c := Vector3(float(b[0]), 0.0, float(b[1]))
		var r: float = float(b[2])
		var h: float = float(b[3])
		_super_tree(trees, lattice, c, r, h, i)
		_pool(Vector2(c.x, c.z), r + 5.0, TREE_POOL_COLS[i % TREE_POOL_COLS.size()])
	_light_park_props(trees, _paving, beds)
	_mesh_node("LightPark", [[trees, material("vc")], [lattice, material("lattice")]], 700.0, true)
	_mesh_node("ParkBeds", [[_tufts, material("vc")]], SMALL_RANGE_M, false)


## Around the trees (brief parks item 2, SV5.2): the paved plaza (the beds' hull + 6 m), 30 warm globe bollards in pairs,
## 12 black post-top lamps with white globes, 6 white classical statues on 1.2 m plinths along the edge, red bedding in
## curved beds, and the lantern zone (8 ordinary trees at the west edge, fairy lights at night).
func _light_park_props(g: Geo, paving: Geo, beds: Array) -> void:
	var centres := PackedVector2Array()
	var r_max: float = 0.0
	for b: Array in beds:
		centres.append(Vector2(float(b[0]), float(b[1])))
		r_max = maxf(r_max, float(b[2]))
	var hull: PackedVector2Array = Geometry2D.convex_hull(centres)
	var grown: Array = Geometry2D.offset_polygon(hull, r_max + 6.0, Geometry2D.JOIN_ROUND)
	if grown.is_empty():
		return
	var plaza: PackedVector2Array = grown[0]
	paving.flat(plaza, 0.028, Color.WHITE, PAVING_TILE_M)
	_place("plaza", plaza)
	var mid := Vector2.ZERO
	for p: Vector2 in centres:
		mid += p
	mid /= float(centres.size())
	_pool(mid, SPILL_R, SPILL_COL)
	# bollards: one pair per bed, across the bed
	for i: int in range(beds.size()):
		var c: Vector2 = centres[i]
		var r: float = float(beds[i][2]) + 1.0
		var a: float = (c - mid).angle() + PI * 0.5
		for k: int in range(2):
			var p: Vector2 = c + Vector2.from_angle(a + PI * float(k)) * r
			if spot_free(p, 0.3):
				_bollard(g, p)
	# lamps (12) and statues (6) along the plaza edge, inset
	var edge_l: Array = Geometry2D.offset_polygon(plaza, -1.5, Geometry2D.JOIN_ROUND)
	var edge_s: Array = Geometry2D.offset_polygon(plaza, -2.8, Geometry2D.JOIN_ROUND)
	if not edge_l.is_empty():
		for p: Vector2 in _along(edge_l[0], 12, 0.0):
			if spot_free(p, 0.4):
				_lamp(g, p)
	if not edge_s.is_empty():
		for p: Vector2 in _along(edge_s[0], 6, 1.0 / 24.0):
			if spot_free(p, 0.8):
				_statue(g, p, (mid - p).angle())
	# red bedding in curved beds on the outer side of every other bed
	for i: int in range(0, beds.size(), 2):
		var c: Vector2 = centres[i]
		var r: float = float(beds[i][2])
		var a: float = (c - mid).angle() if c.distance_to(mid) > 1.0 else 0.0
		if spot_free(c + Vector2.from_angle(a) * (r + 2.2), 1.0):
			_flower_arc(g, Vector3(c.x, 0.0, c.y), r + 1.6, r + 2.8, a, deg_to_rad(140.0))
	# the lantern zone: 8 trees west of the plaza, every 12 m, fairy lights at night
	var bb := Rect2(plaza[0], Vector2.ZERO)
	for p: Vector2 in plaza:
		bb = bb.expand(p)
	var n: int = 0
	for col: int in range(4):
		var x: float = bb.position.x - 9.0 - 9.0 * float(col)
		var z: float = bb.position.y + 6.0 + 4.5 * float(col % 2)
		while z < bb.end.y - 4.0 and n < 8:
			var p := Vector2(x, z)
			if spot_free(p, 3.5):
				_lantern_tree(g, p, n)
				n += 1
			z += 12.0
		if n >= 8:
			break


## `count` points evenly spaced along the closed polygon, starting at fraction `start` of its length.
static func _along(poly: PackedVector2Array, count: int, start: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var total: float = 0.0
	for i: int in range(poly.size()):
		total += poly[i].distance_to(poly[(i + 1) % poly.size()])
	if total <= 0.0:
		return out
	var want: float = start * total
	var step: float = total / float(count)
	var acc: float = 0.0
	for i: int in range(poly.size()):
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % poly.size()]
		var l: float = a.distance_to(b)
		while want <= acc + l and out.size() < count:
			out.append(a.lerp(b, (want - acc) / maxf(l, 0.001)))
			want += step
		acc += l
	return out


func _bollard(g: Geo, p: Vector2) -> void:
	var b := Vector3(p.x, 0.0, p.y)
	g.prism(b, 0.62, 0.12, 0.1, 8, LAMP_BLACK, true)
	g.sphere(b + Vector3(0.0, 0.72, 0.0), 0.16, Color("#FFF1D6"), 3, 8)
	_glow_geo.glow2 = Vector2(0.0, 1.0)
	_glow_geo.sphere(b + Vector3(0.0, 0.72, 0.0), 0.18, GLOBE_WARM, 3, 8)
	_pool(p, BOLLARD_POOL_R, LAMP_POOL)
	_place("bollard", p)


func _lamp(g: Geo, p: Vector2) -> void:
	var b := Vector3(p.x, 0.0, p.y)
	g.prism(b, 0.35, 0.16, 0.12, 8, LAMP_BLACK, true)
	g.prism(b, 3.7, 0.07, 0.06, 6, LAMP_BLACK, true)
	g.sphere(b + Vector3(0.0, 3.95, 0.0), 0.28, Color("#F7F5EE"), 4, 8)
	_glow_geo.glow2 = Vector2(0.0, 1.0)
	_glow_geo.sphere(b + Vector3(0.0, 3.95, 0.0), 0.3, Color("#FFF3DC"), 4, 8)
	_pool(p, LAMP_POOL_R, LAMP_POOL)
	_place("lamp", p)


## A white classical statue on its plinth: a robed figure (no face, no likeness), one arm raised.
func _statue(g: Geo, p: Vector2, face: float) -> void:
	var b := Vector3(p.x, 0.0, p.y)
	var basis := Basis(Vector3.UP, -face)
	g.box(b + Vector3(0.0, 0.6, 0.0), Vector3(1.0, 1.2, 1.0), Color("#E2DFD8"), basis)
	g.box(b + Vector3(0.0, 1.25, 0.0), Vector3(1.15, 0.1, 1.15), Color("#E2DFD8"), basis)
	g.prism(b + Vector3(0.0, 1.3, 0.0), 1.35, 0.36, 0.2, 8, STATUE_WHITE, true)
	g.sphere(b + Vector3(0.0, 2.72, 0.0), 0.2, STATUE_WHITE, 3, 8, 0.8)
	g.sphere(b + Vector3(0.0, 2.95, 0.0), 0.14, STATUE_WHITE, 4, 8)
	var side: Vector3 = basis.x
	var arm0: Vector3 = b + Vector3(0.0, 2.6, 0.0) + side * 0.22
	var arm1: Vector3 = arm0 + side * 0.25 + Vector3(0.0, 0.55, 0.0)
	g.box((arm0 + arm1) * 0.5, Vector3(0.11, 0.11, arm0.distance_to(arm1)), STATUE_WHITE, Basis.looking_at(arm1 - arm0, Vector3.FORWARD))
	_place("statue", p)


## A curved bed of red bedding plants: an annular sector, a low green edge and red tufts on top.
func _flower_arc(g: Geo, c: Vector3, r0: float, r1: float, mid_a: float, span: float) -> void:
	var segs: int = 10
	for s: int in range(segs):
		var a0: float = mid_a - span * 0.5 + span * float(s) / segs
		var a1: float = a0 + span / segs
		var d0 := Vector3(cos(a0), 0.0, sin(a0))
		var d1 := Vector3(cos(a1), 0.0, sin(a1))
		var y := Vector3(0.0, 0.18, 0.0)
		var inside: Vector3 = c + (d0 + d1).normalized() * (r0 + r1) * 0.5
		g.quad(c + d0 * r0 + y, c + d1 * r0 + y, c + d1 * r1 + y, c + d0 * r1 + y, Color("#4A3828"), inside)
		g.quad(c + d0 * r1, c + d1 * r1, c + d1 * r1 + y, c + d0 * r1 + y, LEAF, inside)
		g.quad(c + d0 * r0, c + d1 * r0, c + d1 * r0 + y, c + d0 * r0 + y, LEAF, inside)
		for k: int in range(2):
			var rr: float = lerpf(r0, r1, 0.3 + 0.4 * float(k))
			_tufts.tuft(c + d0.lerp(d1, 0.5 * float(k) + 0.25).normalized() * rr + y, 0.34, 0.2, BED_RED, float(s + k))
	_place("flowerbed", Vector2(c.x, c.z))


## An ordinary tree of the lantern zone; at night its crown is dotted with multicoloured fairy lights (glow mode 2).
func _lantern_tree(g: Geo, p: Vector2, i: int) -> void:
	var b := Vector3(p.x, 0.0, p.y)
	var h: float = 5.0 + 0.6 * float(i % 3)
	g.prism(b, h - 1.5, 0.26, 0.16, 6, Color("#5A4632"), true)
	g.sphere(b + Vector3(0.0, h, 0.0), 2.8, Color("#3F7A35"), 4, 9, 0.8)
	g.sphere(b + Vector3(0.8, h + 1.1, 0.4), 1.8, Color("#4C8A3E"), 3, 8, 0.85)
	_glow_geo.glow2 = Vector2(0.0, 2.0)
	_glow_geo.sphere(b + Vector3(0.0, h, 0.0), 2.86, Color.WHITE, 4, 9, 0.8, 0.55)
	_glow_geo.prism(b + Vector3(0.0, 0.4, 0.0), h - 2.0, 0.3, 0.2, 6, Color.WHITE, false, false, 0.45)
	_pool(p, LANTERN_POOL_R, LANTERN_POOL)
	_place("lantern", p)


# --- the central lawn (brief parks item 3, SV5.1) ---------------------------------------------------------------------

const TENT_R: float = 18.0
const TENT_H: float = 14.0
const TENT_ROAD_CLEAR: float = 25.0
const TENT_WHITE: Color = Color("#F2F2F0")
const TENT_GREY: Color = Color("#9DA1A6")
const MAST_GREY: Color = Color("#9DA1A6")

## A 4 m grey path ring round the lawn, 37 date palms on a ring outside it (CityProps), four 20 m floodlight masts with a
## ring of 8 lamps, the white and grey striped big top (36 m across, 14 m tall) south of the lawn and 25 m clear of every
## carriageway, a red and white striped carousel tent of 6 m radius beside it and a white teepee.
func _build_lawn() -> void:
	var lw: Variant = md.landmark("central_lawn")
	if not (lw is Array) or (lw as Array).size() < 3:
		return
	var c := Vector2(float(lw[0]), float(lw[1]))
	var r: float = float(lw[2])
	var g := Geo.new()
	_paving.annulus(Vector3(c.x, 0.027, c.y), r, r + 4.0, 72, Color.WHITE, PAVING_TILE_M)
	for rr: float in [r, r + 4.0]:
		var ring_pts := PackedVector2Array()
		for k: int in range(72):
			ring_pts.append(c + Vector2.from_angle(TAU * float(k) / 72.0) * rr)
		_place("lawn_ring", ring_pts)   # the path ring's inner and outer edges (test hook)
	var palm_r: float = r + 8.0
	# the big top: due south of the lawn, moved further from D2A when it would come closer than TENT_ROAD_CLEAR
	var tent := c + Vector2(0.0, palm_r + 4.0 + TENT_R)
	while carriage_gap(tent) < TENT_ROAD_CLEAR + TENT_R and tent.y > c.y + r + TENT_R:
		tent.y -= 1.0
	if spot_free(tent, TENT_R):
		_big_top(g, tent)
	# palms on the ring (none under the big top)
	var xf: Array = []
	for k: int in range(37):
		var a: float = TAU * float(k) / 37.0
		var p: Vector2 = c + Vector2.from_angle(a) * palm_r
		if p.distance_to(tent) < TENT_R + 2.0 or not spot_free(p, 1.0):
			continue
		var s: float = 0.9 + 0.25 * fmod(float(k) * 0.618, 1.0)
		xf.append(Transform3D(Basis(Vector3.UP, a * 3.1).scaled(Vector3(s, s, s)), Vector3(p.x, 0.0, p.y)))
		_place("lawn_palm", p)
	if not xf.is_empty():
		CityProps.multimesh(self, CityProps.date_palm_mesh(5.0), xf, 450.0).name = "LawnPalms"
	# floodlight masts on the diagonals
	for k: int in range(4):
		var p: Vector2 = c + Vector2.from_angle(PI * 0.25 + PI * 0.5 * float(k)) * (r + 12.0)
		if spot_free(p, 1.0):
			_flood_mast(g, p, c)
	# the carousel and the teepee beside the big top
	var car: Vector2 = tent + Vector2(TENT_R + 12.0, 4.0)
	if spot_free(car, 6.5):
		_striped_tent(g, car, 6.0, 2.6, 6.5, Color("#D7263D"), TENT_WHITE, 16)
		_place("carousel", car)
	var tee: Vector2 = tent + Vector2(-TENT_R - 9.0, 2.0)
	if spot_free(tee, 3.0):
		_teepee(g, tee)
	_mesh_node("Lawn", [[g, material("vc")]], 600.0, true)


func _big_top(g: Geo, p: Vector2) -> void:
	var b := Vector3(p.x, 0.0, p.y)
	_striped_tent(g, p, TENT_R, 4.5, TENT_H, TENT_WHITE, TENT_GREY, 28)
	g.prism(b + Vector3(0.0, TENT_H - 0.4, 0.0), 2.6, 0.12, 0.08, 6, Color("#D8D8D4"), true)
	g.quad(b + Vector3(0.0, TENT_H + 1.4, 0.0), b + Vector3(0.0, TENT_H + 2.2, 0.0), b + Vector3(1.4, TENT_H + 1.9, 0.0),
			b + Vector3(1.4, TENT_H + 1.7, 0.0), Color("#D7263D"), b + Vector3(0.7, TENT_H + 1.8, 1.0))
	# the entrance on the south side, under a small awning
	var e: Vector3 = b + Vector3(0.0, 0.0, TENT_R + 0.06)
	g.quad(e + Vector3(-2.2, 0.0, 0.0), e + Vector3(2.2, 0.0, 0.0), e + Vector3(2.2, 3.4, 0.0), e + Vector3(-2.2, 3.4, 0.0),
			Color("#3A2E2A"), b)
	g.box(e + Vector3(0.0, 3.7, 1.0), Vector3(5.4, 0.15, 2.2), TENT_GREY)
	# a ring of warm bulbs along the eave at night
	_glow_geo.glow2 = Vector2(0.0, 1.0)
	for k: int in range(28):
		var a: float = TAU * (float(k) + 0.5) / 28.0
		_glow_geo.sphere(b + Vector3(cos(a) * (TENT_R + 0.15), 4.55, sin(a) * (TENT_R + 0.15)), 0.14, GLOBE_WARM, 2, 6)
	_col_cyl(b, TENT_R, TENT_H)
	_place("big_top", p)


## A circus-style tent: a striped wall of height `wall_h`, a sagging striped roof up to `h` (stripes alternate per segment).
func _striped_tent(g: Geo, p: Vector2, r: float, wall_h: float, h: float, c0: Color, c1: Color, segs: int) -> void:
	var b := Vector3(p.x, 0.0, p.y)
	var rings: Array = [[r, wall_h], [r * 0.72, wall_h + (h - wall_h) * 0.38], [r * 0.4, wall_h + (h - wall_h) * 0.72], [r * 0.05, h]]
	for s: int in range(segs):
		var col: Color = c0 if s % 2 == 0 else c1
		var a0: float = TAU * float(s) / segs
		var a1: float = TAU * float(s + 1) / segs
		var d0 := Vector3(cos(a0), 0.0, sin(a0))
		var d1 := Vector3(cos(a1), 0.0, sin(a1))
		var axis: Vector3 = b + Vector3(0.0, wall_h * 0.5, 0.0)
		g.quad(b + d0 * r, b + d1 * r, b + d1 * r + Vector3(0.0, wall_h, 0.0), b + d0 * r + Vector3(0.0, wall_h, 0.0), col, axis)
		for k: int in range(rings.size() - 1):
			var ra: float = rings[k][0]
			var ya: float = rings[k][1]
			var rb: float = rings[k + 1][0]
			var yb: float = rings[k + 1][1]
			g.quad(b + d0 * ra + Vector3(0.0, ya, 0.0), b + d1 * ra + Vector3(0.0, ya, 0.0), b + d1 * rb + Vector3(0.0, yb, 0.0),
					b + d0 * rb + Vector3(0.0, yb, 0.0), col, b + Vector3(0.0, (ya + yb) * 0.5 - 2.0, 0.0))
	g.sphere(b + Vector3(0.0, h + 0.2, 0.0), maxf(0.25, r * 0.03), Color("#E0B43C"), 3, 8)


func _teepee(g: Geo, p: Vector2) -> void:
	var b := Vector3(p.x, 0.0, p.y)
	g.prism(b, 5.0, 2.6, 0.15, 9, Color("#F4F1EA"), false, false)
	for k: int in range(5):
		var a: float = TAU * float(k) / 5.0
		var top: Vector3 = b + Vector3(cos(a) * 0.35, 6.0, sin(a) * 0.35)
		var foot: Vector3 = b + Vector3(cos(a) * 0.1, 4.6, sin(a) * 0.1)
		g.box((top + foot) * 0.5, Vector3(0.08, 0.08, top.distance_to(foot)), Color("#8B6A48"), Basis.looking_at(top - foot, Vector3.FORWARD))
	g.quad(b + Vector3(-0.6, 0.0, 2.45), b + Vector3(0.6, 0.0, 2.45), b + Vector3(0.0, 2.0, 1.45), b + Vector3(0.0, 2.0, 1.45),
			Color("#3A2E2A"), b)
	_place("teepee", p)


## A 20 m floodlight mast with a ring of 8 lamp heads at the top, the heads facing the lawn lit at night.
func _flood_mast(g: Geo, p: Vector2, look: Vector2) -> void:
	var b := Vector3(p.x, 0.0, p.y)
	g.prism(b, 0.6, 0.55, 0.5, 8, Color("#B9B6AE"), true)
	g.prism(b, 19.4, 0.28, 0.16, 8, MAST_GREY, true)
	g.ring(b + Vector3(0.0, 19.2, 0.0), 0.9, 1.3, 0.12, 12, MAST_GREY)
	_glow_geo.glow2 = Vector2(0.0, 1.0)
	for k: int in range(8):
		var a: float = TAU * float(k) / 8.0
		var hp: Vector3 = b + Vector3(cos(a) * 1.1, 19.6, sin(a) * 1.1)
		var face := Basis.looking_at(Vector3(look.x, 0.0, look.y) - hp, Vector3.UP)
		g.box(hp, Vector3(0.55, 0.4, 0.25), Color("#3A3C40"), face)
		_glow_geo.box(hp - face.z * 0.14, Vector3(0.48, 0.33, 0.04), Color("#F4F7FF"), face)
	_col_cyl(b, 0.3, 20.0)
	_pool(look + (p - look) * 0.3, FLOOD_POOL_R, FLOOD_POOL)
	_place("mast", p)


# --- the beach (brief parks item 4, SV5.1, R5.12) ---------------------------------------------------------------------

const BEACH_W: float = 25.0
const BEACH_MIN_W: float = 6.0
const BEACH_LEN: float = 300.0
const BEACH_STEP: float = 4.0
const BEACH_WIDTHS: Array[float] = [25.0, 22.0, 19.0, 16.0, 13.0, 10.0, 8.0, 6.0]
const KAYAK_COLS: Array[Color] = [Color("#D7263D"), Color("#F6C945"), Color("#F28C28"), Color("#2F7BFF"), Color("#4CB050"), Color("#F6C945")]
static var _coconut: ArrayMesh = null

## White sand along the lake edge of `beach_line`, extended along the same edge to about BEACH_LEN where the land is free
## (25 m wide, narrower where a road or the night market comes close; it slopes under the water line); two staggered rows
## of coconut palms behind it every 8 m; six kayaks pulled up on the sand in two groups of three. The data's `footbridge` is absent: no bridge.
func _build_beach() -> void:
	var bl: Variant = md.landmark("beach_line")
	if not (bl is Array) or (bl as Array).size() < 2:
		return
	var line: PackedVector2Array = MapData.poly(bl)
	var lake: PackedVector2Array = _lake_of(line[0])
	if lake.size() < 3:
		return
	var ring: PackedVector2Array = _resample(lake, BEACH_STEP)
	var mid: Vector2 = line[line.size() / 2]
	var i0: int = 0
	for i: int in range(ring.size()):
		if ring[i].distance_to(mid) < ring[i0].distance_to(mid):
			i0 = i
	var max_n: int = int(BEACH_LEN / BEACH_STEP)
	var fwd: Array = []      # [p, n, w] going +1 from i0
	var back: Array = []     # going -1 from i0 - 1
	for dir: int in [1, -1]:
		var out: Array = fwd if dir == 1 else back
		var i: int = i0 if dir == 1 else i0 - 1
		var budget: int = (max_n / 2) if dir == 1 else (max_n - fwd.size())
		while out.size() < budget and out.size() < ring.size() / 2:
			var s: Array = _shore(ring, posmod(i, ring.size()), lake)
			if s.is_empty():
				break
			out.append(s)
			i += dir
	back.reverse()
	var samples: Array = back + fwd
	if samples.size() < 4:
		return
	# soften the width: the minimum of the neighbours, then the mean; taper both ends
	var ws := PackedFloat32Array()
	for k: int in range(samples.size()):
		var w: float = float(samples[k][2])
		for j: int in [k - 1, k + 1]:
			if j >= 0 and j < samples.size():
				w = minf(w, float(samples[j][2]) + 3.0)
		ws.append(w)
	for k: int in range(samples.size()):
		var taper: float = minf(1.0, 0.35 + 0.22 * float(mini(k, samples.size() - 1 - k)))
		samples[k][2] = ws[k] * taper
	var sand := Geo.new()
	var g := Geo.new()
	for k: int in range(samples.size() - 1):
		var a: Array = samples[k]
		var b: Array = samples[k + 1]
		var pa: Vector2 = a[0]
		var pb: Vector2 = b[0]
		var na: Vector2 = a[1]
		var nb: Vector2 = b[1]
		var qa := Vector3(pa.x - na.x * 1.8, -0.34, pa.y - na.y * 1.8)
		var qb := Vector3(pb.x - nb.x * 1.8, -0.34, pb.y - nb.y * 1.8)
		var sa := Vector3(pa.x, 0.03, pa.y)
		var sb := Vector3(pb.x, 0.03, pb.y)
		var oa := Vector3(pa.x + na.x * float(a[2]), 0.034, pa.y + na.y * float(a[2]))
		var ob := Vector3(pb.x + nb.x * float(b[2]), 0.034, pb.y + nb.y * float(b[2]))
		var below := Vector3(0.0, -1.0, 0.0)
		sand.quad(qa, qb, sb, sa, Color.WHITE, (qa + sb) * 0.5 + below, _suv(qa), _suv(qb), _suv(sb), _suv(sa))
		sand.quad(sa, sb, ob, oa, Color.WHITE, (sa + ob) * 0.5 + below, _suv(sa), _suv(sb), _suv(ob), _suv(oa))
	var length: float = BEACH_STEP * float(samples.size() - 1)
	placed["beach_len"] = [length]
	for s: Array in samples:
		_place("sand", Vector2(s[0]) + Vector2(s[1]) * float(s[2]))
	var strip := PackedVector2Array()       # the sand outline: the shore, then the land edge back (test hook)
	for s: Array in samples:
		strip.append(Vector2(s[0]))
	for k: int in range(samples.size() - 1, -1, -1):
		strip.append(Vector2(samples[k][0]) + Vector2(samples[k][1]) * float(samples[k][2]))
	_place("sand_strip", strip)
	# coconut palms: two staggered rows behind the sand, every 8 m
	var xf: Array = []
	for k: int in range(samples.size()):
		var s: Array = samples[k]
		var row: int = k % 2
		var p: Vector2 = Vector2(s[0]) + Vector2(s[1]) * (float(s[2]) + (2.5 if row == 0 else 7.5))
		if not spot_free(p, 1.5):
			continue
		var sc: float = 0.85 + 0.3 * fmod(float(k) * 0.618, 1.0)
		xf.append(Transform3D(Basis(Vector3.UP, float(k) * 2.3).scaled(Vector3(sc, sc, sc)), Vector3(p.x, 0.0, p.y)))
		_place("beach_palm", p)
	if not xf.is_empty():
		CityProps.multimesh(self, coconut_mesh(), xf, 500.0).name = "BeachPalms"
	# six kayaks pulled up on the sand in two groups of three, side by side, bows to the water
	var placed_k: int = 0
	for frac: float in [0.38, 0.62]:
		var k2: int = int(frac * float(samples.size() - 1))
		while k2 < samples.size() - 1 and float(samples[k2][2]) < 6.0:
			k2 += 1
		if k2 < 1 or k2 >= samples.size() - 1:
			continue
		var s: Array = samples[k2]
		var nn: Vector2 = s[1]
		var along: Vector2 = (Vector2(samples[k2 + 1][0]) - Vector2(samples[k2 - 1][0])).normalized()
		for j: int in range(3):
			var p: Vector2 = Vector2(s[0]) + nn * (4.0 + 0.4 * float(j % 2)) + along * 1.25 * float(j - 1)
			var basis := Basis.looking_at(Vector3(-nn.x, 0.0, -nn.y), Vector3.UP).rotated(Vector3.UP, 0.08 * float(j - 1))
			var cc := Vector3(p.x, 0.2, p.y)
			g.ellipsoid(cc, Vector3(0.36, 0.17, 2.1), KAYAK_COLS[placed_k], basis, 3, 8)
			g.ellipsoid(cc + Vector3(0.0, 0.14, 0.0), Vector3(0.22, 0.05, 0.45), Color("#26262A"), basis, 2, 6)
			_place("kayak", p)
			placed_k += 1
	_mesh_node("Beach", [[sand, material("sand")], [g, material("vc")]], 500.0, false)


static func _suv(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z) / SAND_TILE_M


## The indexed water polygon whose edge passes nearest to p.
func _lake_of(p: Vector2) -> PackedVector2Array:
	var best: PackedVector2Array = PackedVector2Array()
	var best_d: float = INF
	for e: Array in _polys:
		if e[2] != "water":
			continue
		var poly: PackedVector2Array = e[0]
		for i: int in range(poly.size()):
			var d: float = p.distance_to(Geometry2D.get_closest_point_to_segment(p, poly[i], poly[(i + 1) % poly.size()]))
			if d < best_d:
				best_d = d
				best = poly
	return best if best_d < 10.0 else PackedVector2Array()


## The closed polygon resampled every `step` metres.
static func _resample(poly: PackedVector2Array, step: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var carry: float = 0.0
	for i: int in range(poly.size()):
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % poly.size()]
		var l: float = a.distance_to(b)
		var t: float = carry
		while t < l:
			out.append(a.lerp(b, t / l))
			t += step
		carry = t - l
	return out


## [point, landward normal, sand width] at ring[i], or [] when no BEACH_MIN_W of free land lies behind it.
func _shore(ring: PackedVector2Array, i: int, lake: PackedVector2Array) -> Array:
	var p: Vector2 = ring[i]
	var t: Vector2 = (ring[(i + 1) % ring.size()] - ring[posmod(i - 1, ring.size())]).normalized()
	var n := Vector2(-t.y, t.x)
	if Geometry2D.is_point_in_polygon(p + n * 2.0, lake):
		n = -n
	for w: float in BEACH_WIDTHS:
		if spot_free(p + n * w, 1.5) and spot_free(p + n * (w * 0.5), 1.5) and spot_free(p + n * 2.0, 0.5):
			return [p, n, w]
	return []


## A coconut palm 9 m tall with a gentle lean (one surface, vertex colours, cached).
static func coconut_mesh() -> ArrayMesh:
	if _coconut != null:
		return _coconut
	var g := Geo.new()
	var h: float = 9.0
	var segs: int = 7
	var prev := Vector3.ZERO
	for k: int in range(1, segs + 1):
		var t: float = float(k) / segs
		var cur := Vector3(0.7 * t * t, h * t, 0.0)
		var col: Color = Color("#8A7A66") if k % 2 == 0 else Color("#776A58")
		var r0: float = lerpf(0.22, 0.15, float(k - 1) / segs)
		var r1: float = lerpf(0.22, 0.15, t)
		for s: int in range(6):
			var a0: float = TAU * float(s) / 6.0
			var a1: float = TAU * float(s + 1) / 6.0
			var d0 := Vector3(cos(a0), 0.0, sin(a0))
			var d1 := Vector3(cos(a1), 0.0, sin(a1))
			g.quad(prev + d0 * r0, prev + d1 * r0, cur + d1 * r1, cur + d0 * r1, col, (prev + cur) * 0.5)
		prev = cur
	var top: Vector3 = prev
	for f: int in range(10):
		var yaw: float = TAU * float(f) / 10.0 + 0.2 * float(f % 2)
		var dir := Vector3(cos(yaw), 0.0, sin(yaw))
		var side := Vector3(-dir.z, 0.0, dir.x)
		var length: float = 3.4 + 0.5 * float(f % 3)
		var lift: float = 0.6 if f % 2 == 0 else 0.25
		var a: Vector3 = top
		for i: int in range(1, 5):
			var t: float = float(i) / 4.0
			var b: Vector3 = top + dir * length * t + Vector3(0.0, length * (lift * t - 0.85 * t * t), 0.0)
			var w0: float = 0.5 * sin(PI * minf(1.0, (t - 0.25) * 1.1 + 0.08))
			var w1: float = 0.5 * sin(PI * minf(1.0, t * 1.1 + 0.08))
			var col: Color = Color("#4F8A3A").lerp(Color("#6FA04E"), t)
			g.quad(a - side * w0, a + side * w0, b + side * w1, b - side * w1, col, (a + b) * 0.5 - Vector3(0.0, 1.0, 0.0))
			a = b
	for k: int in range(4):
		var a: float = TAU * float(k) / 4.0 + 0.4
		g.sphere(top + Vector3(cos(a) * 0.28, -0.35, sin(a) * 0.28), 0.17, Color("#6B4A2A"), 2, 5)
	var mesh := ArrayMesh.new()
	g.add_to(mesh, material("vc"))
	_coconut = mesh
	return mesh


# --- the water park as a skyline (brief parks item 5, SV5.5, R5.18; no name, no brand) ---------------------------------

const WAVE_POOL_AT: Vector2 = Vector2(4144.0, 90.0)      # the 4 569 m2 pool (R1.5)
const LEISURE_POOL_AT: Vector2 = Vector2(4057.0, 79.0)   # the 3 408 m2 pool
const NORTH_ISLAND_AT: Vector2 = Vector2(4057.0, -90.0)  # the small pools of the north island (Dream Garden)
const SLIDE_COLS: Array[Color] = [Color("#F28C28"), Color("#F6C945"), Color("#2FB7B0"), Color("#F28C28"), Color("#2FB7B0")]
const RAINBOW: Array[Color] = [Color("#D7263D"), Color("#F28C28"), Color("#F6C945"), Color("#4CB050"), Color("#2F7BFF"), Color("#7B3FBF")]
const TOWER_GREY: Color = Color("#9DA1A6")
const RIDE_RED: Color = Color("#D7263D")
const POST_YELLOW: Color = Color("#F6C945")
const FAR_RANGE_M: float = 900.0

## The water park seen from afar: the dark-blue wave-pool ellipse on the big pool, five tube slides on 14 m towers round
## the leisure pool, a six-lane rainbow slide, a rainbow fan ride on a 12 m mast and a 120 m red ride line on yellow posts
## along the east edge of the north island. Nothing moves; one box collider per tower.
func _build_water_park() -> void:
	var wave: PackedVector2Array = _pool_near(WAVE_POOL_AT)
	var leisure: PackedVector2Array = _pool_near(LEISURE_POOL_AT)
	if wave.is_empty() or leisure.is_empty():
		return
	var g := Geo.new()
	# the wave pool: an 80 x 60 m ellipse along the pool's long axis, clipped to the pool
	var wc: Vector2 = _centroid(wave)
	var axis: float = _long_axis(wave)
	var ell := PackedVector2Array()
	for k: int in range(48):
		var a: float = TAU * float(k) / 48.0
		ell.append(wc + Vector2(cos(a) * 40.0, sin(a) * 30.0).rotated(axis))
	for piece: PackedVector2Array in Geometry2D.intersect_polygons(ell, wave):
		g.flat(piece, MapBuilder.POOL_Y + 0.012, Color("#1F4E9A"))
		_place("wave_pool", _centroid(piece))
	# tube-slide towers round the leisure pool
	var lc: Vector2 = _centroid(leisure)
	var spots: Array = []     # [tower point, edge point, direction to the pool]
	for k: int in range(24):
		var d: Vector2 = Vector2.from_angle(TAU * float(k) / 24.0 + 0.1)
		var t: float = 0.0
		while t < 120.0 and Geometry2D.is_point_in_polygon(lc + d * t, leisure):
			t += 1.0
		var edge: Vector2 = lc + d * t
		var p: Vector2 = edge + d * 7.0
		var ok: bool = spot_free(p, 3.0)
		for s: Array in spots:
			ok = ok and p.distance_to(s[0]) > 18.0
		if ok:
			spots.append([p, edge, -d])
		if spots.size() >= 6:
			break
	for i: int in range(mini(5, spots.size())):
		_slide_tower(g, spots[i][0], spots[i][1], spots[i][2], SLIDE_COLS[i], i)
	if spots.size() >= 6:
		_rainbow_slide(g, spots[5][0], spots[5][2])
	# the north island: the fan and the ride line
	var isl := Rect2()
	var have: bool = false
	for e: Array in _polys:
		if e[2] != "pool":
			continue
		var c: Vector2 = _centroid(e[0])
		if c.y < 0.0 and c.distance_to(NORTH_ISLAND_AT) < 200.0:
			isl = (e[1] as Rect2) if not have else isl.merge(e[1])
			have = true
	if have:
		var fan_at: Vector2 = Vector2.INF
		for k: int in range(40):
			var p: Vector2 = isl.get_center() + Vector2.from_angle(float(k) * 2.4) * (4.0 + 3.0 * float(k))
			if spot_free(p, 6.0):
				fan_at = p
				break
		if fan_at != Vector2.INF:
			_fan_ride(g, fan_at)
		_ride_line(g, Vector2(isl.end.x + 15.0, isl.position.y), 120.0)
	_mesh_node("WaterPark", [[g, material("vc")]], FAR_RANGE_M, true)


func _pool_near(p: Vector2) -> PackedVector2Array:
	for e: Array in _polys:
		if e[2] == "pool" and _centroid(e[0]).distance_to(p) < 25.0:
			return e[0]
	return PackedVector2Array()


static func _centroid(poly: PackedVector2Array) -> Vector2:
	var s := Vector2.ZERO
	for p: Vector2 in poly:
		s += p
	return s / float(maxi(1, poly.size()))


## The angle of the longest vertex-to-vertex span of the polygon.
static func _long_axis(poly: PackedVector2Array) -> float:
	var best: float = 0.0
	var ang: float = 0.0
	for i: int in range(poly.size()):
		for j: int in range(i + 1, poly.size()):
			var d: float = poly[i].distance_squared_to(poly[j])
			if d > best:
				best = d
				ang = (poly[j] - poly[i]).angle()
	return ang


## A 14 m grey lattice tower (four legs, two platforms, a coloured roof) and a tube slide spiralling off its top into
## the pool.
func _slide_tower(g: Geo, p: Vector2, edge: Vector2, to_pool: Vector2, col: Color, i: int) -> void:
	var b := Vector3(p.x, 0.0, p.y)
	for k: int in range(4):
		var o := Vector3(1.6 if k & 1 else -1.6, 0.0, 1.6 if k & 2 else -1.6)
		g.prism(b + o, 14.0, 0.16, 0.14, 6, TOWER_GREY, true)
	for y: float in [4.7, 9.4, 14.0]:
		g.box(b + Vector3(0.0, y, 0.0), Vector3(3.7, 0.3, 3.7), TOWER_GREY)
	g.prism(b + Vector3(0.0, 15.6, 0.0), 1.8, 2.7, 0.1, 4, col, false, true, 0.0, PI * 0.25)
	for k: int in range(4):
		var o := Vector3(1.6 if k & 1 else -1.6, 14.0, 1.6 if k & 2 else -1.6)
		g.prism(b + o, 1.6, 0.08, 0.08, 4, TOWER_GREY)
	# stairs: flights up one side
	var side := Vector3(-to_pool.y, 0.0, to_pool.x)
	for k: int in range(3):
		var y0: float = 4.7 * float(k)
		var a: Vector3 = b + side * 2.4 + Vector3(to_pool.x, 0.0, to_pool.y) * (1.5 if k % 2 == 0 else -1.5) + Vector3(0.0, y0, 0.0)
		var z: Vector3 = b + side * 2.4 + Vector3(to_pool.x, 0.0, to_pool.y) * (-1.5 if k % 2 == 0 else 1.5) + Vector3(0.0, y0 + 4.7, 0.0)
		g.box((a + z) * 0.5, Vector3(1.0, 0.2, a.distance_to(z)), TOWER_GREY, Basis.looking_at(z - a, Vector3.UP))
	# the tube: off the platform, a helix round a point 6 m toward the pool, then a run to the water
	var d3 := Vector3(to_pool.x, 0.0, to_pool.y)
	var o: Vector3 = b + d3 * 6.0
	var turn: float = 1.0 if i % 2 == 0 else -1.0
	var th0: float = atan2(-d3.z, -d3.x)
	var path := PackedVector3Array()
	path.append(b + d3 * 1.9 + Vector3(0.0, 14.3, 0.0))
	for k: int in range(33):
		var t: float = float(k) / 32.0
		var th: float = th0 + turn * t * TAU * 1.25
		path.append(o + Vector3(cos(th) * 3.0, lerpf(13.6, 4.0, t), sin(th) * 3.0))
	var last: Vector3 = path[path.size() - 1]
	var end := Vector3(edge.x, 0.7, edge.y) + d3 * 3.0
	for k: int in range(1, 11):
		var t: float = float(k) / 10.0
		var q: Vector3 = last.lerp(end, t)
		q.y = lerpf(last.y, 0.7, t * t * (3.0 - 2.0 * t))
		path.append(q)
	g.tube(path, 0.6, 8, col)
	_col_box(Transform3D(Basis.IDENTITY, b + Vector3(0.0, 7.5, 0.0)), Vector3(3.6, 15.0, 3.6))
	_place("slide_tower", p)


## A 12 m platform and a six-lane rainbow slide down to the pool edge (lanes red to purple, white side walls).
func _rainbow_slide(g: Geo, p: Vector2, to_pool: Vector2) -> void:
	var b := Vector3(p.x, 0.0, p.y)
	var d := Vector3(to_pool.x, 0.0, to_pool.y)
	var s := Vector3(-d.z, 0.0, d.x)
	var basis := Basis(s, Vector3.UP, -d)
	for k: int in range(4):
		var o: Vector3 = s * (3.0 if k & 1 else -3.0) + d * (2.0 if k & 2 else -2.0)
		g.prism(b + o, 12.0, 0.2, 0.18, 6, TOWER_GREY, true)
	g.box(b + Vector3(0.0, 12.0, 0.0), Vector3(7.6, 0.35, 5.0), TOWER_GREY, basis)
	var length: float = 34.0
	var steps: int = 24
	var lane_w: float = 1.2
	var y_at := func(t: float) -> float:
		return maxf(0.5, 12.0 * (1.0 - t) + 1.4 * sin(t * PI * 3.0) * (1.0 - t))
	for k: int in range(steps):
		var t0: float = float(k) / steps
		var t1: float = float(k + 1) / steps
		var c0: Vector3 = b + d * (2.5 + length * t0) + Vector3(0.0, y_at.call(t0), 0.0)
		var c1: Vector3 = b + d * (2.5 + length * t1) + Vector3(0.0, y_at.call(t1), 0.0)
		for l: int in range(6):
			var o0: float = (float(l) - 3.0) * lane_w
			var o1: float = o0 + lane_w
			g.quad(c0 + s * o0, c1 + s * o0, c1 + s * o1, c0 + s * o1, RAINBOW[l], (c0 + c1) * 0.5 + s * (o0 + 0.6) - Vector3(0.0, 1.0, 0.0))
		for e: float in [-3.6, 3.6]:
			g.quad(c0 + s * e, c1 + s * e, c1 + s * e + Vector3(0.0, 0.5, 0.0), c0 + s * e + Vector3(0.0, 0.5, 0.0), Color("#F2F2F0"), (c0 + c1) * 0.5)
		if k % 4 == 2 and y_at.call(t0) > 1.5:
			g.prism(c0 - Vector3(0.0, y_at.call(t0), 0.0), y_at.call(t0) - 0.2, 0.25, 0.2, 6, TOWER_GREY)
	_col_box(Transform3D(basis, b + Vector3(0.0, 6.0, 0.0)), Vector3(6.4, 12.0, 4.4))
	_place("rainbow_slide", p)


## The rainbow fan: a 12 m mast and a 120-degree fan of five coloured wedges hanging from its top, tilted.
func _fan_ride(g: Geo, p: Vector2) -> void:
	var b := Vector3(p.x, 0.0, p.y)
	g.box(b + Vector3(0.0, 0.3, 0.0), Vector3(5.0, 0.6, 5.0), Color("#B9B6AE"))
	g.prism(b, 12.0, 0.55, 0.4, 8, TOWER_GREY, true)
	var pivot: Vector3 = b + Vector3(0.0, 12.0, 0.0)
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(25.0))
	var cols: Array[Color] = [RAINBOW[0], RAINBOW[1], RAINBOW[2], RAINBOW[3], RAINBOW[4]]
	for k: int in range(5):
		for j: int in range(3):
			var a0: float = deg_to_rad(-60.0 + 24.0 * float(k) + 8.0 * float(j))
			var a1: float = a0 + deg_to_rad(8.0)
			var p0: Vector3 = pivot + tilt * Vector3(sin(a0) * 10.0, -cos(a0) * 10.0, 0.0)
			var p1: Vector3 = pivot + tilt * Vector3(sin(a1) * 10.0, -cos(a1) * 10.0, 0.0)
			var q0: Vector3 = pivot + tilt * Vector3(sin(a0) * 3.0, -cos(a0) * 3.0, 0.0)
			var q1: Vector3 = pivot + tilt * Vector3(sin(a1) * 3.0, -cos(a1) * 3.0, 0.0)
			g.quad(q0, p0, p1, q1, cols[k], pivot + tilt * Vector3(0.0, -6.0, 1.0))
	for k: int in range(6):
		var a: float = deg_to_rad(-60.0 + 24.0 * float(k))
		var tip: Vector3 = pivot + tilt * Vector3(sin(a) * 10.2, -cos(a) * 10.2, 0.0)
		g.box((pivot + tip) * 0.5, Vector3(0.18, 0.18, pivot.distance_to(tip)), Color("#E6E4DE"), Basis.looking_at(tip - pivot, Vector3.FORWARD))
	_col_box(Transform3D(Basis.IDENTITY, b + Vector3(0.0, 6.0, 0.0)), Vector3(1.2, 12.0, 1.2))
	_place("fan", p)


## A red ride line `length` m long running south from `start`, 6 to 12 m up, on yellow posts every 8 m (a post that
## would stand on a path or in a pool is left out; the track spans over it).
func _ride_line(g: Geo, start: Vector2, length: float) -> void:
	var prev := Vector3.INF
	var track := PackedVector2Array()
	var n: int = int(length / 2.0)
	for k: int in range(n + 1):
		var s: float = 2.0 * float(k)
		var y: float = 9.0 + 3.0 * sin(s / length * TAU * 1.5)
		var cur := Vector3(start.x + 2.0 * sin(s / length * PI), y, start.y + s)
		if prev != Vector3.INF:
			var basis := Basis.looking_at(cur - prev, Vector3.UP)
			g.box((prev + cur) * 0.5, Vector3(0.9, 0.35, prev.distance_to(cur) + 0.05), RIDE_RED, basis)
			for e: float in [-0.55, 0.55]:
				g.box((prev + cur) * 0.5 + basis.x * e + Vector3(0.0, 0.3, 0.0), Vector3(0.12, 0.12, prev.distance_to(cur) + 0.05), RIDE_RED, basis)
		if k % 4 == 0 and spot_free(Vector2(cur.x, cur.z), 1.0):
			g.prism(Vector3(cur.x, 0.0, cur.z), y - 0.2, 0.24, 0.2, 6, POST_YELLOW, true)
			_place("ride_post", Vector2(cur.x, cur.z))
		prev = cur
		track.append(Vector2(cur.x, cur.z))
	placed["ride_len"] = [length]
	_place("ride_track", track)   # the track's plan line (test hook)


# --- the golf range (brief parks item 6, R5.19) -----------------------------------------------------------------------

const GOLF_BAYS_PER_TIER: int = 18
const GOLF_BAY_M: float = 4.0
const GOLF_DEPTH: float = 10.0
const GOLF_TIER_M: float = 3.5
const GOLF_ROOF_M: float = 7.0
const NET_POLE_M: float = 28.0
const NET_GAP_M: float = 30.0
const NET_INSET_M: float = 1.5
const SHED_WHITE: Color = Color("#E6E4DE")
const SHED_SLAB: Color = Color("#CFCBC2")
const TURF: Color = Color("#3E7A3E")

## The two-tier 36-bay shed (72 x 10 x 7 m) on the range's south short edge, facing up the 150 m field (the 76 m short
## side holds the 72 m shed), net poles 28 m tall every 30 m or less round the other three sides with sparse green
## netting (alpha scissor), four target greens with flags; warm lights under the slabs at night; one box collider.
func _build_golf() -> void:
	var poly := PackedVector2Array()
	for a: Dictionary in md.areas("", "pitch"):
		if String(a.get("tag", "")) == "golf_course":
			poly = MapData.poly(a.get("outer", []))
			break
	if poly.size() > 3 and poly[0].distance_to(poly[poly.size() - 1]) < 0.01:
		poly.remove_at(poly.size() - 1)
	if poly.size() < 3:
		return
	var c: Vector2 = _centroid(poly)
	# the shed edge: the shortest edges, the more southern of them
	var e0: int = 0
	var best: float = INF
	for i: int in range(poly.size()):
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % poly.size()]
		var score: float = a.distance_to(b) - 0.5 * (a.y + b.y) * 0.5
		if score < best:
			best = score
			e0 = i
	var pa: Vector2 = poly[e0]
	var pb: Vector2 = poly[(e0 + 1) % poly.size()]
	var g := Geo.new()
	var net := Geo.new()
	_golf_shed(g, pa, pb, c)
	for k: int in range(1, poly.size()):
		var i: int = (e0 + k) % poly.size()
		_net_side(g, net, poly[i], poly[(i + 1) % poly.size()], c, k == 1, k == poly.size() - 1)
	_mesh_node("Golf", [[g, material("vc")], [net, material("net")]], FAR_RANGE_M, false)


func _golf_shed(g: Geo, pa: Vector2, pb: Vector2, c: Vector2) -> void:
	var u2: Vector2 = (pb - pa).normalized()
	var n2 := Vector2(-u2.y, u2.x)
	if n2.dot(c - (pa + pb) * 0.5) < 0.0:
		n2 = -n2
	var length: float = minf(GOLF_BAYS_PER_TIER * GOLF_BAY_M, pa.distance_to(pb) - 2.0)
	var bays: int = int(length / GOLF_BAY_M)
	length = float(bays) * GOLF_BAY_M
	var mid2: Vector2 = (pa + pb) * 0.5 + n2 * (1.0 + GOLF_DEPTH * 0.5)
	var o := Vector3(mid2.x, 0.0, mid2.y)
	var n := Vector3(n2.x, 0.0, n2.y)
	var basis := Basis.looking_at(-n, Vector3.UP)      # +z faces the field, x runs along the shed
	var lp := func(lx: float, y: float, lz: float) -> Vector3:
		return o + basis.x * lx + Vector3(0.0, y, 0.0) + basis.z * lz
	var hd: float = GOLF_DEPTH * 0.5
	g.box(lp.call(0.0, 0.15, 0.0), Vector3(length, 0.3, GOLF_DEPTH), SHED_SLAB, basis)
	g.box(lp.call(0.0, GOLF_TIER_M + 0.15, 0.0), Vector3(length, 0.3, GOLF_DEPTH), SHED_SLAB, basis)
	g.box(lp.call(0.0, GOLF_ROOF_M, 0.4), Vector3(length + 1.0, 0.35, GOLF_DEPTH + 1.6), Color("#5E6A64"), basis)
	g.box(lp.call(0.0, GOLF_ROOF_M * 0.5, -hd), Vector3(length, GOLF_ROOF_M, 0.3), SHED_WHITE, basis)
	for e: float in [-0.5, 0.5]:
		g.box(lp.call(length * e, GOLF_ROOF_M * 0.5, 0.0), Vector3(0.3, GOLF_ROOF_M, GOLF_DEPTH), SHED_WHITE, basis)
	_glow_geo.glow2 = Vector2(0.0, 1.0)
	for k: int in range(bays + 1):
		var lx: float = -length * 0.5 + GOLF_BAY_M * float(k)
		g.box(lp.call(lx, GOLF_ROOF_M * 0.5, hd - 0.2), Vector3(0.35, GOLF_ROOF_M, 0.35), SHED_SLAB, basis)
		for y: float in [0.3, GOLF_TIER_M + 0.3]:
			g.box(lp.call(lx, y + 1.3, 1.5), Vector3(0.1, 2.6, 3.0), SHED_WHITE, basis)
		if k < bays:
			for t: int in range(2):
				var y: float = 0.32 + (GOLF_TIER_M + 0.0) * float(t)
				g.box(lp.call(lx + GOLF_BAY_M * 0.5, y, 3.2), Vector3(2.6, 0.05, 2.2), TURF, basis)
				_place("bay", Vector2(lp.call(lx + GOLF_BAY_M * 0.5, 0.0, 3.2).x, lp.call(lx + GOLF_BAY_M * 0.5, 0.0, 3.2).z))
	g.box(lp.call(0.0, GOLF_TIER_M + 1.35, hd - 0.1), Vector3(length, 0.08, 0.08), Color("#3A3C40"), basis)
	for y: float in [GOLF_TIER_M - 0.2, GOLF_ROOF_M - 0.25]:
		_glow_geo.box(lp.call(0.0, y, hd - 0.6), Vector3(length - 1.0, 0.1, 0.2), GLOBE_WARM, basis)
	# target greens with flags up the field
	for k: int in range(4):
		var lz: float = 35.0 + 30.0 * float(k)
		var lx: float = (-12.0 if k % 2 == 0 else 10.0)
		var p: Vector3 = lp.call(lx, 0.035, lz)
		if spot_free(Vector2(p.x, p.z), 4.0):
			g.disc(p, 4.0 + float(k), 20, Color("#7DB65A"))
			g.prism(p, 3.0, 0.04, 0.04, 4, Color("#F2F2F0"))
			g.quad(p + Vector3(0.0, 2.2, 0.0), p + Vector3(0.0, 3.0, 0.0), p + Vector3(0.9, 2.7, 0.0), p + Vector3(0.9, 2.5, 0.0), Color("#D7263D"), p + Vector3(0.4, 2.6, 1.0))
			_place("target", Vector2(p.x, p.z))
	_col_box(Transform3D(basis, lp.call(0.0, GOLF_ROOF_M * 0.5, 0.0)), Vector3(length, GOLF_ROOF_M, GOLF_DEPTH))
	_place("golf_shed", mid2)


## Net poles and netting along one side (inset NET_INSET_M toward the field); the poles at the shed's corners stand at
## the corners too.
func _net_side(g: Geo, net: Geo, a: Vector2, b: Vector2, c: Vector2, first: bool, last: bool) -> void:
	var u: Vector2 = (b - a).normalized()
	var nn := Vector2(-u.y, u.x)
	if nn.dot(c - (a + b) * 0.5) < 0.0:
		nn = -nn
	a += nn * NET_INSET_M + u * (NET_INSET_M if first else 0.0)
	b += nn * NET_INSET_M - u * (NET_INSET_M if last else 0.0)
	var count: int = maxi(1, ceili(a.distance_to(b) / NET_GAP_M))
	var prev := Vector2.INF
	var along: float = 0.0
	for k: int in range(count + 1):
		var p: Vector2 = a.lerp(b, float(k) / count)
		if k > 0 or first:
			g.prism(Vector3(p.x, 0.0, p.y), NET_POLE_M, 0.25, 0.16, 6, Color("#8E9196"), true)
			_place("net_pole", p)
		if prev != Vector2.INF:
			var l: float = prev.distance_to(p)
			var p0 := Vector3(prev.x, 1.0, prev.y)
			var p1 := Vector3(p.x, 1.0, p.y)
			var top := Vector3(0.0, NET_POLE_M - 1.5, 0.0)
			var vt: float = (NET_POLE_M - 2.5) / 2.0
			net.quad(p0, p1, p1 + top, p0 + top, Color.WHITE, (p0 + p1) * 0.5 + top * 0.5 + Vector3(nn.x, 0.0, nn.y),
					Vector2(along / 2.0, 0.0), Vector2((along + l) / 2.0, 0.0), Vector2((along + l) / 2.0, vt), Vector2(along / 2.0, vt))
			along += l
		prev = p


## One super tree on its bed: kerb ring (lit blue at night), soil and plants, the six-sided lattice trunk, a white core,
## the inverted lattice cone, the rim band; LED pixels on trunk and canopy in the glow overlay; a trunk collider.
func _super_tree(g: Geo, lat: Geo, c: Vector3, r: float, h: float, i: int) -> void:
	var big: bool = h >= BIG_TREE_M
	var cr: float = CANOPY_R_BIG if big else CANOPY_R_SMALL
	var segs: int = 28 if big else 20
	var trunk_h: float = h - CANOPY_DEPTH
	g.ring(c, r - KERB_W, r, KERB_H, segs, KERB_GREY)
	g.disc(c + Vector3(0.0, KERB_H - 0.12, 0.0), r - KERB_W, segs, SOIL)
	# bedding: a ring of low red and green tufts inside the kerb
	var tufts: int = int(r * 3.0)
	for k: int in range(tufts):
		var a: float = TAU * float(k) / tufts + float(i) * 0.3
		var rr: float = r - KERB_W - 0.7 - 0.5 * float(k % 2)
		var col: Color = BED_RED if k % 3 != 2 else LEAF
		_tufts.tuft(c + Vector3(cos(a) * rr, KERB_H - 0.1, sin(a) * rr), 0.47, 0.3, col, a)
	# trunk: solid white core and the lattice skin
	g.prism(c, trunk_h + 0.2, 0.22, 0.14, 6, WHITE, true)
	lat.prism(c + Vector3(0.0, KERB_H - 0.1, 0.0), trunk_h - KERB_H + 0.1, TRUNK_R0, TRUNK_R1, 6, Color.WHITE, false, false, LATTICE_TILE_M)
	# canopy: inverted cone from the trunk top to the rim, a solid rim band and six spokes
	var ct := c + Vector3(0.0, trunk_h, 0.0)
	lat.prism(ct, CANOPY_DEPTH, TRUNK_R1, cr, 18, Color.WHITE, false, false, LATTICE_TILE_M, 0.0, true)
	g.prism(ct + Vector3(0.0, CANOPY_DEPTH - 0.25, 0.0), 0.25, cr, cr + 0.05, 24, WHITE)
	for k: int in range(6):
		var a: float = TAU * float(k) / 6.0
		var tip := ct + Vector3(cos(a) * cr, CANOPY_DEPTH - 0.1, sin(a) * cr)
		var mid: Vector3 = (ct + tip) * 0.5
		g.box(mid, Vector3(0.12, 0.12, ct.distance_to(tip)), WHITE, Basis.looking_at(tip - ct, Vector3.UP))
	# night: LED pixels (mode 0, a phase per tree), the blue kerb ring (mode 1)
	_glow_geo.glow2 = Vector2(fmod(float(i) * 1.37, 5.0), 0.0)
	_glow_geo.prism(c + Vector3(0.0, KERB_H, 0.0), trunk_h - KERB_H, TRUNK_R0 + 0.04, TRUNK_R1 + 0.04, 6, Color.WHITE, false, false, LED_PITCH_M)
	_glow_geo.prism(ct + Vector3(0.0, 0.02, 0.0), CANOPY_DEPTH, TRUNK_R1 + 0.04, cr + 0.04, 18, Color.WHITE, false, false, LED_PITCH_M, 0.0, true)
	_glow_geo.glow2 = Vector2(0.0, 1.0)
	_glow_geo.prism(c + Vector3(0.0, KERB_H - 0.1, 0.0), 0.08, r + 0.02, r + 0.02, segs, RING_BLUE)
	_col_cyl(c, TRUNK_R0, trunk_h)
	_place("tree", Vector3(c.x, h, c.z))
	_place("canopy_r", cr)
