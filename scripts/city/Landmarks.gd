# File: res://scripts/city/Landmarks.gd
# The places a resident points at (wave "phố thật", stream landmarks; brief 2026-11-19-real-streets-brief.md "Stream
# landmarks", plan docs/superpowers/plans/2026-11-19-rs-landmarks.md). Attached through RoamExtras (attach(roam)); built
# once from the landmark keys of MapData (step 0, plan 2026-11-19-rs-data.md); nothing ticks: the water and the colour
# cycling run in shaders on TIME.
#
# One child Node3D per landmark, in a local frame (origin on the ground, -Z along the key's yaw), holding at most:
#   Body       one merged vertex-colour mesh (flat normals, one shared material), shadows on
#   Atlas      quads on landmark_atlas.png (tools/generate_landmark_textures.py; ATLAS_CELLS = its CELLS), one shared material
#   Glow*      night overlays in group "vice_neon" (ViceStyle shows them at night only; hidden at build), additive unshaded
#              shaders at ViceStyle.sign_energy: vertex colour (Glow), the emission atlas (GlowAtlas), a TextMesh copy
#   Water      the shader-only water (fountain jets, waterfall sheets) and the seven-colour strips
#   Text*      a TextMesh (fallback font, TEXT_DEPTH deep) for the five big names (TEXT_MAX)
#   Col        one StaticBody3D with box or cylinder shapes (all landmarks together at most MAX_COLLIDERS)
# Every mesh carries a visibility range. Placement rules (tests/test_landmarks.gd checks them): no collider in a
# carriageway plus its apron or on a footway ribbon, nothing within CINE_CLEAR_M of a baked cinematic stage
# (NightRoads.cine_clear_points()), no collider within ANCHOR_CLEAR_M of a story anchor or a bus stop.
#
# Landmarks (key -> builder):
#   vgp_gate       the diamond gate over Cầu Vồng 5 (SV7.3): two pylons 24 m apart, three golden legs each, a gem cap,
#                  the beam with 14 rhombi and VINHOMES GRAND PARK on both faces. The key's own spot puts the north pylon
#                  inside a Microsoft footprint, so the gate slides along the road into VGP until both pylons are clear
#                  (meta "gate_slide_m").
# No autoload identifiers here (class_name scripts compile before the autoloads in --script tests).
class_name Landmarks
extends Node3D

const TEX_ATLAS: String = "landmark_atlas.png"
const TEX_ATLAS_E: String = "landmark_atlas_e.png"
const ATLAS_PX: float = 1024.0
## Pixel rects (x, y, w, h) on the 1024 atlas: the contract with tools/generate_landmark_textures.py CELLS.
const ATLAS_CELLS: Dictionary = {
	"poster0": [0, 0, 384, 256], "poster1": [384, 0, 384, 256], "poster2": [0, 256, 384, 256],
	"poster3": [384, 256, 384, 256], "pink_tower": [768, 0, 128, 512], "pharmacy": [0, 512, 512, 256],
	"gantry": [512, 512, 512, 192], "pink_board": [512, 704, 512, 128], "depot_sign": [512, 832, 512, 96],
	"glory": [0, 768, 512, 128], "rock": [0, 896, 512, 128],
}
const CINE_CLEAR_M: float = 45.0
const ANCHOR_CLEAR_M: float = 8.0
const MAX_COLLIDERS: int = 40
const TEXT_MAX: int = 5
const TEXT_DEPTH: float = 0.15
const TEXT_FONT_SIZE: int = 96
const TEXT_CAP: float = 0.72          # cap height / font size of the fallback font
const VIS_FAR: float = 900.0
const VIS_MID: float = 500.0
const VIS_NEAR: float = 260.0
const GLOW_GROUP: StringName = &"vice_neon"
const APRON_DEFAULT: float = 3.0      # MapBuilder.APRON_W
const KERB_W: float = 0.3

# The gate (brief item 1, SV7.3)
const GATE_HALF_SPAN: float = 12.0
const GATE_LEG_R: float = 0.35
const GATE_LEG_BASE_R: float = 1.73   # a 3 m triangle at the ground
const GATE_LEG_TOP_R: float = 0.46    # a 0.8 m triangle at 6 m
const GATE_LEG_TOP_Y: float = 6.0
const GATE_GEM_Y: float = 8.5
const GATE_GEM_R: float = 4.0
const GATE_BEAM: Vector3 = Vector3(24.0, 1.6, 1.0)
const GATE_TEXT_H: float = 1.1
const GATE_TEXT_SQUEEZE: float = 0.82
const GATE_SLIDE_STEP: float = 2.0
const GATE_SLIDE_MAX: float = 40.0
const GATE_PYLON_CLEAR: float = 2.6   # pylon footprint radius kept clear of buildings
const GOLD: Color = Color("#E0B43C")
const GEM_COLOURS: Array[Color] = [Color("#D7263D"), Color("#F28C28"), Color("#E0389A"), Color("#7B3FBF"),
	Color("#2FB7B0"), Color("#F6C945")]
const GEM_FRAME: Color = Color("#2A2A30")
const LAWN: Color = Color("#6E9A4A")
const CROTON: Array[Color] = [Color("#C8302C"), Color("#E8B23A"), Color("#B5482A"), Color("#6E8F2E")]
const AGAVE: Color = Color("#6F9A8C")
const TEAL: Color = Color("#2FB7B0")

static var _mats: Dictionary = {}
static var _shaders: Dictionary = {}
static var _tex: Dictionary = {}

var md: MapData = null
var build_ms: int = 0
var collider_count: int = 0
var texts: Array[String] = []
var _blds: Array = []        # [PackedVector2Array (open ring), Rect2, id]
var _roads: Array = []       # [PackedVector2Array, half carriageway, apron, lanes, id]
var _keep: PackedVector2Array = PackedVector2Array()       # baked cinematic stage points
var _anchors: PackedVector2Array = PackedVector2Array()    # story anchors and bus stops
var _energy: float = 1.6


## RoamExtras entry: the landmarks of roam's map (or the shipped map), built once.
static func attach(roam: Node3D) -> Node:
	var m: MapData = null
	if roam != null and "md" in roam:
		m = roam.get("md") as MapData
	if m == null:
		m = MapData.load_default()
	if m == null:
		return null
	return build(m)


## Builds every landmark of `m` into a new, parentless "Landmarks" node.
static func build(m: MapData) -> Landmarks:
	var t0: int = Time.get_ticks_usec()
	var n := Landmarks.new()
	n.name = "Landmarks"
	n.md = m
	n._energy = ViceStyle.sign_energy
	n._index()
	n._build_gate()
	n.build_ms = int((Time.get_ticks_usec() - t0) / 1000)
	n.set_meta("build_ms", n.build_ms)
	n.set_meta("colliders", n.collider_count)
	n.set_meta("texts", n.texts.duplicate())
	return n


# =====================================================================================================================
# The map queries (map plane: Vector2(x, z))
# =====================================================================================================================
func _index() -> void:
	for b: Dictionary in md.buildings():
		var ring: PackedVector2Array = MapData.poly(b.get("outer", []))
		if ring.size() >= 2 and ring[0].is_equal_approx(ring[ring.size() - 1]):
			ring.remove_at(ring.size() - 1)
		if ring.size() < 3:
			continue
		var r := Rect2(ring[0], Vector2.ZERO)
		for q: Vector2 in ring:
			r = r.expand(q)
		_blds.append([ring, r, int(b.get("id", 0))])
	for rd: Dictionary in md.roads():
		var pts: PackedVector2Array = MapData.poly(rd.get("points", []))
		if pts.size() < 2:
			continue
		var lanes: int = int(rd.get("lanes", 0))
		var half: float = float(rd.get("width", 4.0)) * 0.5
		var apron: float = 0.0
		if lanes > 0:
			apron = float(rd.get("walk", APRON_DEFAULT)) + KERB_W
		_roads.append([pts, half, apron, lanes, int(rd.get("id", 0))])
	_keep = NightRoads.cine_clear_points()
	_anchors = story_anchor_points(md)


## The story anchors of StoryRoam that lie on the map outside BE6 and the campus (the bridge, the shop, the yard), the
## spawn, the campus gates and every bus stop: no landmark collider within ANCHOR_CLEAR_M of them.
static func story_anchor_points(m: MapData) -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(2133.0, 184.0), Vector2(2145.0, 150.0), Vector2(2140.0, 156.0),
		Vector2(2151.0, 160.0), Vector2(2122.3, 118.5), LairYard.CENTER])
	var sp: Transform3D = m.spawn_transform()
	out.append(Vector2(sp.origin.x, sp.origin.z))
	for k: String in ["campus_main_gate", "campus_west_gate", "bus_stop_fpt", "bus_stop_hutech"]:
		var g: Variant = m.landmark(k)
		if g is Array and (g as Array).size() >= 2:
			out.append(Vector2(float(g[0]), float(g[1])))
	for p: Dictionary in m.pois():
		if String(p.get("kind", "")) == "bus_stop":
			out.append(Vector2(float(p.get("x", 0.0)), float(p.get("z", 0.0))))
	return out


## Distance from p to the nearest building wall (negative inside a footprint), searched within `reach` m.
func building_gap(p: Vector2, reach: float = 30.0) -> float:
	var best: float = reach
	for b: Array in _blds:
		var r: Rect2 = b[1]
		if p.x < r.position.x - reach or p.x > r.end.x + reach or p.y < r.position.y - reach or p.y > r.end.y + reach:
			continue
		var ring: PackedVector2Array = b[0]
		var d: float = _ring_dist(p, ring)
		if Geometry2D.is_point_in_polygon(p, ring):
			d = -d
		best = minf(best, d)
	return best


## Clearance from p to the nearest road surface: a carriageway plus its kerb and apron, or a footway / path ribbon
## (negative = on it), searched within `reach` m.
func road_gap(p: Vector2, reach: float = 40.0) -> float:
	var best: float = reach
	for rd: Array in _roads:
		var pts: PackedVector2Array = rd[0]
		var edge: float = float(rd[1]) + float(rd[2])
		for i: int in range(pts.size() - 1):
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			if p.x < minf(a.x, b.x) - reach - edge or p.x > maxf(a.x, b.x) + reach + edge:
				continue
			if p.y < minf(a.y, b.y) - reach - edge or p.y > maxf(a.y, b.y) + reach + edge:
				continue
			var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, a, b)
			best = minf(best, p.distance_to(q) - edge)
	return best


## Distance from p to the nearest baked cinematic stage point.
func cine_gap(p: Vector2) -> float:
	var best: float = INF
	for q: Vector2 in _keep:
		best = minf(best, p.distance_to(q))
	return best


func anchor_gap(p: Vector2) -> float:
	var best: float = INF
	for q: Vector2 in _anchors:
		best = minf(best, p.distance_to(q))
	return best


## The nearest carriageway (lanes > 0) to p: {"id", "point", "dir", "half", "apron", "dist"} ({} when none in reach).
func nearest_road(p: Vector2, reach: float = 80.0) -> Dictionary:
	var out: Dictionary = {}
	var best: float = reach
	for rd: Array in _roads:
		if int(rd[3]) <= 0:
			continue
		var pts: PackedVector2Array = rd[0]
		for i: int in range(pts.size() - 1):
			var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, pts[i], pts[i + 1])
			var d: float = p.distance_to(q)
			if d < best:
				best = d
				out = {"id": rd[4], "point": q, "dir": (pts[i + 1] - pts[i]).normalized(), "half": rd[1],
					"apron": rd[2], "dist": d}
	return out


## A spot near p (rings of `step` m up to `reach`) at least `r` m from buildings and roads, and away from the stages and
## anchors; p itself when nothing is found.
func free_spot(p: Vector2, r: float, reach: float = 40.0, step: float = 2.0) -> Vector2:
	if _spot_ok(p, r):
		return p
	var rad: float = step
	while rad <= reach:
		var n: int = maxi(8, int(TAU * rad / step))
		for k: int in range(n):
			var a: float = TAU * float(k) / float(n)
			var q: Vector2 = p + Vector2(cos(a), sin(a)) * rad
			if _spot_ok(q, r):
				return q
		rad += step
	return p


func _spot_ok(q: Vector2, r: float) -> bool:
	return building_gap(q, r + 1.0) >= r and road_gap(q, r + 1.0) >= r * 0.5 and cine_gap(q) >= CINE_CLEAR_M \
		and anchor_gap(q) >= ANCHOR_CLEAR_M


static func _ring_dist(p: Vector2, ring: PackedVector2Array) -> float:
	var best: float = INF
	var n: int = ring.size()
	for i: int in range(n):
		var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, ring[i], ring[(i + 1) % n])
		best = minf(best, p.distance_to(q))
	return best


# =====================================================================================================================
# Frames, meshes, materials
# =====================================================================================================================
## A landmark's frame: origin at the map point p on the ground, -Z along the map direction of yaw (radians).
func _frame(node_name: String, p: Vector2, yaw: float) -> Node3D:
	var f := Node3D.new()
	f.name = node_name
	f.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, 0.0, p.y))
	add_child(f)
	return f


## Map point of a local point of frame f.
static func map_point(f: Node3D, local: Vector3) -> Vector2:
	var w: Vector3 = f.transform * local
	return Vector2(w.x, w.z)


func _mesh_node(parent: Node3D, node_name: String, mesh: Mesh, range_m: float, shadows: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.visibility_range_end = range_m
	mi.visibility_range_end_margin = range_m * 0.08
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Commits the kits of a landmark: Body (solid), Atlas, Glow, GlowAtlas, Water kits by name; empty kits are skipped.
func _commit(parent: Node3D, kits: Dictionary, range_m: float) -> void:
	var body: Kit = kits.get("body")
	if body != null and not body.empty():
		_mesh_node(parent, "Body", body.mesh(_mat_solid()), range_m, true)
	var atlas: Kit = kits.get("atlas")
	if atlas != null and not atlas.empty():
		_mesh_node(parent, "Atlas", atlas.mesh(_mat_atlas()), range_m, true)
		var ge: MeshInstance3D = _mesh_node(parent, "GlowAtlas", atlas.mesh(_mat_glow_atlas(_energy)), range_m, false)
		_night(ge)
	var glow: Kit = kits.get("glow")
	if glow != null and not glow.empty():
		_night(_mesh_node(parent, "Glow", glow.mesh(_mat_glow(_energy)), range_m, false))


static func _night(n: Node) -> void:
	n.add_to_group(GLOW_GROUP)
	if n is Node3D:
		(n as Node3D).visible = false


## A TextMesh of `s` with capital letters `h` m tall, centred at xf (its front faces +Z of xf). Its night copy (additive,
## `col` at sign energy) sits 0.02 m in front. Returns the day node.
func _text(parent: Node3D, node_name: String, s: String, h: float, col: Color, xf: Transform3D, range_m: float,
		mesh: TextMesh = null) -> TextMesh:
	var tm: TextMesh = mesh
	if tm == null:
		tm = TextMesh.new()
		tm.text = s
		tm.font_size = TEXT_FONT_SIZE
		tm.pixel_size = h / (TEXT_CAP * float(TEXT_FONT_SIZE))
		tm.depth = TEXT_DEPTH
		tm.curve_step = 2.0
		texts.append(s)
	var day: MeshInstance3D = _mesh_node(parent, node_name, tm, range_m, true)
	day.transform = xf
	day.material_override = _mat_text(col)
	var nt: MeshInstance3D = _mesh_node(parent, node_name + "Glow", tm, range_m, false)
	nt.transform = xf.translated_local(Vector3(0.0, 0.0, 0.02))
	nt.material_override = _mat_glow_tint(col, _energy)
	_night(nt)
	return tm


## Collision: a StaticBody3D "Col" under the frame (made on first use), one shape per call.
func _col_box(f: Node3D, centre: Vector3, size: Vector3, yaw: float = 0.0) -> void:
	var sh := BoxShape3D.new()
	sh.size = size
	_col_add(f, sh, Transform3D(Basis(Vector3.UP, yaw), centre))


func _col_cyl(f: Node3D, base: Vector3, r: float, h: float) -> void:
	var sh := CylinderShape3D.new()
	sh.radius = r
	sh.height = h
	_col_add(f, sh, Transform3D(Basis.IDENTITY, base + Vector3(0.0, h * 0.5, 0.0)))


func _col_add(f: Node3D, sh: Shape3D, xf: Transform3D) -> void:
	if collider_count >= MAX_COLLIDERS:
		push_warning("Landmarks: collider budget reached, %s gets no more" % f.name)
		return
	var sb: StaticBody3D = f.get_node_or_null("Col") as StaticBody3D
	if sb == null:
		sb = StaticBody3D.new()
		sb.name = "Col"
		f.add_child(sb)
	var cs := CollisionShape3D.new()
	cs.shape = sh
	cs.transform = xf
	sb.add_child(cs)
	collider_count += 1


static func _mat_solid() -> StandardMaterial3D:
	if not _mats.has("solid"):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.85
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats["solid"] = m
	return _mats["solid"]


static func _mat_atlas() -> StandardMaterial3D:
	if not _mats.has("atlas"):
		var m := StandardMaterial3D.new()
		m.albedo_texture = _texture(TEX_ATLAS)
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.8
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_mats["atlas"] = m
	return _mats["atlas"]


static func _mat_text(col: Color) -> StandardMaterial3D:
	var key: String = "text_" + col.to_html()
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = 0.45
		m.metallic = 0.3 if col.r > col.b * 1.4 else 0.0     # gold letters catch a little sheen
		_mats[key] = m
	return _mats[key]


const GLOW_CODE: String = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform float energy = 1.6;
uniform vec4 tint : source_color = vec4(1.0);
void fragment() {
	ALBEDO = COLOR.rgb * tint.rgb * energy;
}
"""
const GLOW_ATLAS_CODE: String = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform float energy = 1.6;
uniform sampler2D emission_map : source_color, filter_linear_mipmap;
void fragment() {
	ALBEDO = texture(emission_map, UV).rgb * energy;
}
"""


static func _shader(key: String, code: String) -> Shader:
	if not _shaders.has(key):
		var s := Shader.new()
		s.code = code
		_shaders[key] = s
	return _shaders[key]


static func _mat_glow(energy: float) -> ShaderMaterial:
	return _mat_glow_tint(Color.WHITE, energy)


static func _mat_glow_tint(col: Color, energy: float) -> ShaderMaterial:
	var key: String = "glow_%s_%.2f" % [col.to_html(), energy]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = _shader("glow", GLOW_CODE)
		m.set_shader_parameter("energy", energy)
		m.set_shader_parameter("tint", col)
		_mats[key] = m
	return _mats[key]


static func _mat_glow_atlas(energy: float) -> ShaderMaterial:
	var key: String = "glow_atlas_%.2f" % energy
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = _shader("glow_atlas", GLOW_ATLAS_CODE)
		m.set_shader_parameter("energy", energy)
		m.set_shader_parameter("emission_map", _texture(TEX_ATLAS_E))
		_mats[key] = m
	return _mats[key]


static func _texture(file_name: String) -> Texture2D:
	if not _tex.has(file_name):
		_tex[file_name] = FPTUCampusBuilder.load_texture(file_name)
	return _tex[file_name]


## UV rect (normalised) of an atlas cell.
static func cell_uv(cell: String) -> Rect2:
	var c: Array = ATLAS_CELLS[cell]
	return Rect2(float(c[0]) / ATLAS_PX, float(c[1]) / ATLAS_PX, float(c[2]) / ATLAS_PX, float(c[3]) / ATLAS_PX)


# =====================================================================================================================
# The kit: flat-shaded triangles with vertex colours (and UVs for the atlas), in a landmark's local frame
# =====================================================================================================================
class Kit:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()

	func empty() -> bool:
		return v.is_empty()

	## A triangle a, b, c clockwise seen from its front (Godot's front-face winding); the normal points to the front.
	func tri(a: Vector3, b: Vector3, cc: Vector3, col: Color, ua: Vector2 = Vector2.ZERO, ub: Vector2 = Vector2.ZERO,
			uc: Vector2 = Vector2.ZERO) -> void:
		var nn: Vector3 = (cc - a).cross(b - a)
		if nn.length_squared() < 1e-12:
			return
		nn = nn.normalized()
		v.append_array([a, b, cc])
		n.append_array([nn, nn, nn])
		c.append_array([col, col, col])
		uv.append_array([ua, ub, uc])

	## As tri, turned so that the normal points away from `centre`.
	func tri_out(a: Vector3, b: Vector3, cc: Vector3, col: Color, centre: Vector3) -> void:
		var nn: Vector3 = (cc - a).cross(b - a)
		if nn.dot((a + b + cc) / 3.0 - centre) < 0.0:
			tri(a, cc, b, col)
		else:
			tri(a, b, cc, col)

	## A quad a b c d (in order round its edge), front by winding.
	func quad(a: Vector3, b: Vector3, cc: Vector3, d: Vector3, col: Color) -> void:
		tri(a, b, cc, col)
		tri(a, cc, d, col)

	## A textured quad: corners a (top-left), b (top-right), cc (bottom-right), d (bottom-left) seen from the front,
	## mapped onto the UV rect r.
	func quad_uv(a: Vector3, b: Vector3, cc: Vector3, d: Vector3, r: Rect2, col: Color = Color.WHITE) -> void:
		var ta := r.position
		var tb := Vector2(r.end.x, r.position.y)
		var tc := r.end
		var td := Vector2(r.position.x, r.end.y)
		tri(a, b, cc, col, ta, tb, tc)
		tri(a, cc, d, col, ta, tc, td)

	## A box of `size` centred at `centre`, under transform t.
	func box(t: Transform3D, centre: Vector3, size: Vector3, col: Color) -> void:
		var h: Vector3 = size * 0.5
		var p: Array[Vector3] = []
		for k: int in range(8):
			p.append(t * (centre + Vector3(h.x * (1.0 if k & 1 else -1.0), h.y * (1.0 if k & 2 else -1.0), h.z * (1.0 if k & 4 else -1.0))))
		var cw: Vector3 = t * centre
		for f: Array in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
			tri_out(p[f[0]], p[f[1]], p[f[2]], col, cw)
			tri_out(p[f[0]], p[f[2]], p[f[3]], col, cw)

	## A frustum along +Y of t: bottom radius r0 at base, top radius r1 at base + h; `rot` turns the facets.
	func prism(t: Transform3D, base: Vector3, r0: float, r1: float, h: float, sides: int, col: Color, rot: float = 0.0,
			caps: bool = true, top_col: Color = Color(0, 0, 0, 0)) -> void:
		var lo: Array[Vector3] = []
		var hi: Array[Vector3] = []
		for s: int in range(sides):
			var a: float = TAU * float(s) / float(sides) + rot
			lo.append(t * (base + Vector3(cos(a) * r0, 0.0, sin(a) * r0)))
			hi.append(t * (base + Vector3(cos(a) * r1, h, sin(a) * r1)))
		var cw: Vector3 = t * (base + Vector3(0.0, h * 0.5, 0.0))
		for s: int in range(sides):
			var s1: int = (s + 1) % sides
			if r0 > 0.0001 or r1 > 0.0001:
				tri_out(lo[s], hi[s], hi[s1], col, cw)
				tri_out(lo[s], hi[s1], lo[s1], col, cw)
		if caps:
			var tc: Color = top_col if top_col.a > 0.0 else col
			var cb: Vector3 = t * base
			var ct: Vector3 = t * (base + Vector3(0.0, h, 0.0))
			for s: int in range(sides):
				var s1: int = (s + 1) % sides
				if r0 > 0.0001:
					tri_out(cb, lo[s], lo[s1], col, ct)
				if r1 > 0.0001:
					tri_out(ct, hi[s1], hi[s], tc, cb)

	## A tube of radius r through the points (already in the kit's frame).
	func tube(pts: Array[Vector3], r: float, sides: int, col: Color) -> void:
		var rings: Array = []
		for i: int in range(pts.size()):
			var d: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
			var side: Vector3 = d.cross(Vector3.UP)
			if side.length_squared() < 1e-6:
				side = d.cross(Vector3.RIGHT)
			side = side.normalized()
			var up: Vector3 = side.cross(d).normalized()
			var ring: Array[Vector3] = []
			for s: int in range(sides):
				var a: float = TAU * float(s) / float(sides)
				ring.append(pts[i] + (side * cos(a) + up * sin(a)) * r)
			rings.append(ring)
		for i: int in range(pts.size() - 1):
			var ra: Array[Vector3] = rings[i]
			var rb: Array[Vector3] = rings[i + 1]
			var mid: Vector3 = (pts[i] + pts[i + 1]) * 0.5
			for s: int in range(sides):
				var s1: int = (s + 1) % sides
				tri_out(ra[s], rb[s], rb[s1], col, mid)
				tri_out(ra[s], rb[s1], ra[s1], col, mid)

	## A flat polygon (local xz points) at height y facing up.
	func flat(t: Transform3D, pts: PackedVector2Array, y: float, col: Color) -> void:
		var idx: PackedInt32Array = Geometry2D.triangulate_polygon(pts)
		for i: int in range(0, idx.size(), 3):
			var a: Vector3 = t * Vector3(pts[idx[i]].x, y, pts[idx[i]].y)
			var b: Vector3 = t * Vector3(pts[idx[i + 1]].x, y, pts[idx[i + 1]].y)
			var cc: Vector3 = t * Vector3(pts[idx[i + 2]].x, y, pts[idx[i + 2]].y)
			tri_out(a, b, cc, col, (a + b + cc) / 3.0 - t.basis.y)

	## A flat ellipse (radii rx, rz) at height y facing up.
	func disc(t: Transform3D, centre: Vector3, rx: float, rz: float, sides: int, col: Color) -> void:
		var pts := PackedVector2Array()
		for s: int in range(sides):
			var a: float = TAU * float(s) / float(sides)
			pts.append(Vector2(centre.x + cos(a) * rx, centre.z + sin(a) * rz))
		flat(t, pts, centre.y, col)

	## Both faces of a quad (thin plates: wings, discs, rhombi).
	func plate(a: Vector3, b: Vector3, cc: Vector3, d: Vector3, col: Color) -> void:
		quad(a, b, cc, d, col)
		quad(a, d, cc, b, col)

	func mesh(mat: Material) -> ArrayMesh:
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_TEX_UV] = uv
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		m.surface_set_material(0, mat)
		return m


# =====================================================================================================================
# 1. The diamond gate (vgp_gate, SV7.3)
# =====================================================================================================================
func _build_gate() -> void:
	var g: Variant = md.landmark("vgp_gate")
	if not (g is Array and (g as Array).size() >= 3):
		return
	var p0 := Vector2(float(g[0]), float(g[1]))
	var yaw: float = deg_to_rad(float(g[2]))
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	var right := Vector2(cos(yaw), -sin(yaw))
	var p: Vector2 = p0
	var slide: float = 0.0
	while slide <= GATE_SLIDE_MAX:
		var q: Vector2 = p0 + fwd * slide
		if building_gap(q + right * GATE_HALF_SPAN, 6.0) >= GATE_PYLON_CLEAR and building_gap(q - right * GATE_HALF_SPAN, 6.0) >= GATE_PYLON_CLEAR:
			p = q
			break
		slide += GATE_SLIDE_STEP
	if slide > GATE_SLIDE_MAX:
		slide = 0.0
		push_warning("Landmarks: no clear spot for the gate pylons, built at the key's point")
	var f: Node3D = _frame("Gate", p, yaw)
	f.set_meta("gate_slide_m", slide)
	var body := Kit.new()
	var glow := Kit.new()
	for side: float in [-1.0, 1.0]:
		var c := Vector3(side * GATE_HALF_SPAN, 0.0, 0.0)
		_gate_pylon(body, glow, c, int(side > 0.0))
		_gate_beds(body, c, int(side > 0.0) + 7)
		_col_cyl(f, c, GATE_LEG_BASE_R + 0.2, GATE_LEG_TOP_Y + 0.5)
	# the beam between the gem caps: dark, 14 rhombi on each face
	body.box(Transform3D.IDENTITY, Vector3(0.0, GATE_GEM_Y, 0.0), GATE_BEAM, GEM_FRAME)
	var n_r: int = 14
	for face: float in [-1.0, 1.0]:
		var z: float = face * (GATE_BEAM.z * 0.5 + 0.02)
		for k: int in range(n_r):
			var x: float = lerpf(-7.6, 7.6, float(k) / float(n_r - 1))
			var col: Color = GEM_COLOURS[(k + (0 if face < 0.0 else 3)) % GEM_COLOURS.size()]
			var a := Vector3(x, GATE_GEM_Y + 0.6, z)
			var b := Vector3(x + 0.42, GATE_GEM_Y, z)
			var cc := Vector3(x, GATE_GEM_Y - 0.6, z)
			var d := Vector3(x - 0.42, GATE_GEM_Y, z)
			body.plate(a, b, cc, d, col)
			glow.plate(a + Vector3(0, 0, face * 0.02), b + Vector3(0, 0, face * 0.02), cc + Vector3(0, 0, face * 0.02), d + Vector3(0, 0, face * 0.02), col)
	# the name on top of the beam, on both faces, and a plain teal rhombus at its left (never the real logo)
	var top_y: float = GATE_GEM_Y + GATE_BEAM.y * 0.5
	var ty: float = top_y + GATE_TEXT_H * 0.5 + 0.08
	var sq: Basis = Basis.from_scale(Vector3(GATE_TEXT_SQUEEZE, 1.0, 1.0))   # condensed letters: the name fits between the caps
	var tm: TextMesh = _text(f, "TextOut", "VINHOMES GRAND PARK", GATE_TEXT_H, Color("#F4F4F0"),
		Transform3D(sq, Vector3(0.6, ty, 0.12)), VIS_FAR)
	_text(f, "TextIn", "", GATE_TEXT_H, Color("#F4F4F0"),
		Transform3D(Basis(Vector3.UP, PI) * sq, Vector3(-0.6, ty, -0.12)), VIS_FAR, tm)
	var half_w: float = tm.get_aabb().size.x * 0.5 * GATE_TEXT_SQUEEZE if tm.get_aabb().size.x > 0.0 else 7.0
	for face: float in [-1.0, 1.0]:
		var lx: float = (0.6 - half_w - 0.9) * face
		var z: float = face * 0.25
		var a := Vector3(lx, ty + 0.7, z)
		var b := Vector3(lx + 0.55, ty, z)
		var cc := Vector3(lx, ty - 0.7, z)
		var d := Vector3(lx - 0.55, ty, z)
		body.plate(a, b, cc, d, TEAL)
		glow.plate(a, b, cc, d, TEAL)
	body.box(Transform3D.IDENTITY, Vector3(0.0, top_y + 0.05, 0.0), Vector3(17.5, 0.1, 0.9), GEM_FRAME)
	_commit(f, {"body": body, "glow": glow}, VIS_FAR)


## One pylon at c: three curving golden legs and the gem cap.
func _gate_pylon(body: Kit, glow: Kit, c: Vector3, seed_v: int) -> void:
	for k: int in range(3):
		var a: float = TAU * float(k) / 3.0 + PI * 0.5
		var dir := Vector3(cos(a), 0.0, sin(a))
		var p0: Vector3 = c + dir * GATE_LEG_BASE_R
		var p1: Vector3 = c + dir * (GATE_LEG_TOP_R * 1.3) + Vector3(0.0, GATE_LEG_TOP_Y * 0.45, 0.0)
		var p2: Vector3 = c + dir * GATE_LEG_TOP_R + Vector3(0.0, GATE_LEG_TOP_Y, 0.0)
		var pts: Array[Vector3] = []
		for i: int in range(11):
			var t: float = float(i) / 10.0
			pts.append(p0.lerp(p1, t).lerp(p1.lerp(p2, t), t))
		pts.append(c + dir * GATE_LEG_TOP_R * 0.8 + Vector3(0.0, GATE_LEG_TOP_Y + 1.2, 0.0))
		body.tube(pts, GATE_LEG_R, 8, GOLD)
		body.prism(Transform3D.IDENTITY, p0 - Vector3(0, 0.02, 0), GATE_LEG_R * 1.6, GATE_LEG_R * 1.2, 0.3, 8, GOLD.darkened(0.2))
	# the gem: an inverted cone (2.7 m), a girdle (0.8 m), a crown ring and a pyramid top (1.5 m together)
	var sides: int = 8
	var r: float = GATE_GEM_R
	var gb: float = GATE_GEM_Y - 0.4
	var gt: float = GATE_GEM_Y + 0.4
	var apex_lo: Vector3 = c + Vector3(0.0, gb - 2.7, 0.0)
	var apex_hi: Vector3 = c + Vector3(0.0, gt + 1.5, 0.0)
	var lo: Array[Vector3] = []
	var hi: Array[Vector3] = []
	var crown: Array[Vector3] = []
	for s: int in range(sides):
		var a: float = TAU * float(s) / float(sides)
		lo.append(c + Vector3(cos(a) * r, gb, sin(a) * r))
		hi.append(c + Vector3(cos(a) * r, gt, sin(a) * r))
		var a2: float = a + PI / float(sides)
		crown.append(c + Vector3(cos(a2) * r * 0.6, gt + 1.0, sin(a2) * r * 0.6))
	var centre: Vector3 = c + Vector3(0.0, GATE_GEM_Y, 0.0)
	var facets: Array = []
	for s: int in range(sides):
		var s1: int = (s + 1) % sides
		facets.append([apex_lo, lo[s1], lo[s]])
		facets.append([lo[s], lo[s1], hi[s1]])
		facets.append([lo[s], hi[s1], hi[s]])
		facets.append([hi[s], hi[s1], crown[s]])
		facets.append([crown[s], hi[s1], crown[s1]])
		facets.append([crown[s], crown[s1], apex_hi])
	for i: int in range(facets.size()):
		var t: Array = facets[i]
		var col: Color = GEM_COLOURS[(i * 7 + seed_v * 3 + (i / 6)) % GEM_COLOURS.size()]
		var a: Vector3 = t[0]
		var b: Vector3 = t[1]
		var cc: Vector3 = t[2]
		body.tri_out(a, b, cc, GEM_FRAME, centre)
		var m: Vector3 = (a + b + cc) / 3.0
		var nn: Vector3 = (m - centre).normalized()
		var ia: Vector3 = m.lerp(a, 0.8) + nn * 0.03
		var ib: Vector3 = m.lerp(b, 0.8) + nn * 0.03
		var ic: Vector3 = m.lerp(cc, 0.8) + nn * 0.03
		body.tri_out(ia, ib, ic, col, centre)
		glow.tri_out(ia + nn * 0.02, ib + nn * 0.02, ic + nn * 0.02, col, centre)


## Lawn, croton clumps and agave round a pylon's feet.
func _gate_beds(body: Kit, c: Vector3, seed_v: int) -> void:
	body.disc(Transform3D.IDENTITY, c + Vector3(0.0, 0.04, 0.0), 5.2, 3.2, 20, LAWN)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v * 7919
	for k: int in range(14):
		var a: float = TAU * float(k) / 14.0 + rng.randf() * 0.3
		var rr: float = rng.randf_range(2.4, 4.4)
		var p: Vector3 = c + Vector3(cos(a) * rr, 0.04, sin(a) * rr * 0.6)
		if k % 3 == 2:
			for j: int in range(6):
				var b: float = TAU * float(j) / 6.0
				var tip: Vector3 = p + Vector3(cos(b) * 0.55, 0.7, sin(b) * 0.55)
				body.tri(p + Vector3(cos(b + 1.4) * 0.08, 0.0, sin(b + 1.4) * 0.08), tip, p + Vector3(cos(b - 1.4) * 0.08, 0.0, sin(b - 1.4) * 0.08), AGAVE)
				body.tri(p + Vector3(cos(b - 1.4) * 0.08, 0.0, sin(b - 1.4) * 0.08), tip, p + Vector3(cos(b + 1.4) * 0.08, 0.0, sin(b + 1.4) * 0.08), AGAVE)
		else:
			body.prism(Transform3D.IDENTITY, p, 0.45, 0.3, 0.55, 6, CROTON[k % CROTON.size()], rng.randf() * PI)
