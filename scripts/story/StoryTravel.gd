# File: res://scripts/story/StoryTravel.gd
# Getting to the story marker in story free roam (plan 2026-11-17-w7-travel.md; owner: "phải có chỉ đường dễ nhìn hơn hoặc
# đường trên map"). A child of StoryRoam; StoryRoam keeps the markers and their [E], this node adds:
#   - the beam: add_beam(marker) (called by StoryRoam._make_marker for the story marker, not for side markers) puts a
#     BEAM_H m light shaft over the pink pillar: alpha fading upward, a bright core, no depth fog (the night fog ends at
#     550-650 m), no shadow. While it is the current target the beam grows wider and taller with the player's distance
#     (BEAM_WIDE_* / BEAM_TALL_*), so it stays a visible line from kilometres away and is the plain 70 m shaft up close;
#   - the GPS line: a RoadNav route from the player to the marker as a BikeRoute, shown by a RouteGuide (chevrons on the
#     road, the route on the radar) and on the [M] map (FreeRoam.set_map_guide). Asked for when the target changes and
#     again when the player's nearest road point is more than OFF_ROUTE_M from the line (at most every REROUTE_S). Shown
#     while the marker is farther than ARRIVE_M on the bike or FOOT_MIN_M on foot; off during missions, side activities,
#     cinematics, the call and the trip card. The turn panel of RouteGuide stays off here (set_hud_visible(false)): its
#     top-left spot belongs to the free-roam HUD layout;
#   - the ridden zones (ZONES): be6 (home, always known), campus, canal. A zone becomes known when the player is inside it
#     in story free roam; kept in the story save as flags "rode_<zone>" (migrate_flags marks them for older saves).
# Cost: _process sets the beam scale (one distance, no allocation); the checks run every TICK_S; RouteGuide's own
# per-frame work is its chevron pool (20 instances) and one BikeRoute.project over a PROJECT_WINDOW m window.
class_name StoryTravel
extends Node

const PINK := Color("#FF4FA3")
const BEAM_H: float = 70.0
const BEAM_R: float = 0.9
const BEAM_WIDE_PER_M: float = 1.0 / 300.0     # width factor = distance x this, from 1 to BEAM_WIDE_MAX
const BEAM_WIDE_MAX: float = 20.0
const BEAM_TALL_PER_M: float = 1.0 / 1200.0    # height factor, from 1 to BEAM_TALL_MAX
const BEAM_TALL_MAX: float = 4.0
const TICK_S: float = 0.25
const OFF_ROUTE_M: float = 35.0
const REROUTE_S: float = 1.5
const ARRIVE_M: float = 30.0
const FOOT_MIN_M: float = 120.0
const ROUTE_HALF_W: float = 6.0
const PROJECT_WINDOW: float = 80.0
const MIN_ROUTE_M: float = 12.0
## Zone centre (map plane) and radius: where the story's markers are.
const ZONES: Dictionary = {"be6": [Vector2(3900.0, -415.0), 300.0], "campus": [Vector2(0.0, 30.0), 330.0],
	"canal": [Vector2(2150.0, 160.0), 260.0]}
const HOME_ZONE: String = "be6"
const CAMPUS_ANCHORS: Array[String] = ["room311", "campus_gate", "chase_start", "west_gate", "corridor", "locker", "bench",
	"canteen", "lobby"]
const BEAM_SHADER: String = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, blend_mix;
uniform vec4 col : source_color = vec4(1.0, 0.31, 0.64, 1.0);
uniform float energy = 2.6;
uniform float height = 70.0;
uniform float alpha = 0.7;
varying float h;
void vertex() {
	h = clamp(VERTEX.y / height + 0.5, 0.0, 1.0);
}
void fragment() {
	float core = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 2.0);
	float fade = pow(1.0 - h, 1.5);
	ALBEDO = mix(col.rgb, vec3(1.0, 0.9, 0.96), core * 0.6) * energy;
	ALPHA = alpha * fade * (0.3 + 0.7 * core);
}
"""

static var _beam_mesh: CylinderMesh = null
static var _beam_mat: ShaderMaterial = null

var roam: Node3D
var story: StoryRoam
var director: Node
var nav: RoadNav
var guide: RouteGuide
var route: BikeRoute = null
## The beat id the route leads to ("" = no story marker) and its marker spot.
var target: String = ""
var target_dist: float = 0.0
## Routes asked for so far (tests).
var reroutes: int = 0
## true while the xe ôm card is up (the guide and the markers wait).
var traveling: bool = false
var _player: ThirdPersonController
var _bike: PlayerBike
var _goal: Vector2 = Vector2.ZERO
var _marker: Node = null
var _beam: MeshInstance3D = null
var _kw: float = -1.0
var _kh: float = -1.0
var _s: float = 0.0
var _tick_t: float = 0.0
var _reroute_cd: float = 0.0
var _ray: PhysicsRayQueryParameters3D


func setup(r: Node3D, s: StoryRoam, d: Node) -> void:
	name = "StoryTravel"
	roam = r
	story = s
	director = d
	_player = roam.get("player")
	_bike = roam.get("bike")
	nav = RoadNav.of(roam.get("md"))
	_ray = PhysicsRayQueryParameters3D.new()
	_ray.collide_with_areas = false
	var ex: Array[RID] = []
	if _player:
		ex.append(_player.get_rid())
	if _bike:
		ex.append(_bike.get_rid())
	_ray.exclude = ex
	guide = RouteGuide.new()
	guide.name = "TravelGuide"
	add_child(guide)
	guide.setup({"path": null, "bike": _bike, "roam": roam, "s_fn": _route_s, "floor_fn": floor_at, "pos_fn": _pos, "turns": false})
	guide.set_hud_visible(false)


# ---------------------------------------------------------------------------
# The beam
# ---------------------------------------------------------------------------
## A BEAM_H m light shaft over a marker root (a child "Beam").
static func add_beam(root: Node3D) -> MeshInstance3D:
	if _beam_mesh == null:
		_beam_mesh = CylinderMesh.new()
		_beam_mesh.top_radius = BEAM_R
		_beam_mesh.bottom_radius = BEAM_R
		_beam_mesh.height = BEAM_H
		_beam_mesh.radial_segments = 16
		_beam_mesh.rings = 1
		_beam_mesh.cap_top = false
		_beam_mesh.cap_bottom = false
		var sh := Shader.new()
		sh.code = BEAM_SHADER
		_beam_mat = ShaderMaterial.new()
		_beam_mat.shader = sh
		_beam_mat.set_shader_parameter("col", PINK)
		_beam_mat.set_shader_parameter("height", BEAM_H)
		_beam_mat.set_meta("vice_done", true)
	var b := MeshInstance3D.new()
	b.name = "Beam"
	b.mesh = _beam_mesh
	b.material_override = _beam_mat
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.position = Vector3(0.0, BEAM_H * 0.5, 0.0)
	b.extra_cull_margin = 400.0
	root.add_child(b)
	return b


## The beam of the current target, its top above the ground now (tests).
func beam_height() -> float:
	return BEAM_H * _kh if _beam != null and is_instance_valid(_beam) and _kh > 0.0 else 0.0


func _scale_beam() -> void:
	if _beam == null or not is_instance_valid(_beam):
		return
	var p: Vector3 = _pos()
	var d: float = Vector2(p.x - _goal.x, p.z - _goal.y).length()
	var kw: float = clampf(d * BEAM_WIDE_PER_M, 1.0, BEAM_WIDE_MAX)
	var kh: float = clampf(d * BEAM_TALL_PER_M, 1.0, BEAM_TALL_MAX)
	if absf(kw - _kw) < 0.01 and absf(kh - _kh) < 0.01:
		return
	_kw = kw
	_kh = kh
	_beam.scale = Vector3(kw, kh, kw)
	_beam.position = Vector3(0.0, BEAM_H * 0.5 * kh, 0.0)


# ---------------------------------------------------------------------------
# The GPS line
# ---------------------------------------------------------------------------
## The player's position (the bike while riding).
func _pos() -> Vector3:
	if bool(roam.get("mounted")):
		return _bike.global_position
	return _player.global_position


## The current beat's marker ("" when it has none: a mission is running, a cinematic beat, a side marker only).
func target_id() -> String:
	var id: String = String(director.get("step")) if director else ""
	return id if story.marker_pos.has(id) else ""


## false while something else owns the screen or the road: a mission, a side activity, a cinematic, the call, the trip.
func guidance_allowed() -> bool:
	if traveling or story.busy or story.mission_node != null:
		return false
	if roam.get("cine_player") != null:
		return false
	var sa: StorySideActivities = story.side_activities
	return sa == null or sa.current == null


func _process(delta: float) -> void:
	if roam == null or _player == null or _bike == null:
		return
	if _reroute_cd > 0.0:
		_reroute_cd -= delta
	_tick_t -= delta
	if _tick_t <= 0.0:
		_tick_t = TICK_S
		tick()
	_scale_beam()


## The checks of every TICK_S (tests call it directly): the zone, the target, the route, the guide on or off.
func tick() -> void:
	var p: Vector3 = _pos()
	var pp := Vector2(p.x, p.z)
	note_zone(pp)
	var id: String = target_id()
	if id != target or (id != "" and story.markers.get(id) != _marker):
		_set_target(id)
	if id == "":
		_show(false)
		return
	target_dist = pp.distance_to(_goal)
	var want: bool = guidance_allowed() and target_dist > (ARRIVE_M if bool(roam.get("mounted")) else FOOT_MIN_M)
	if want and _reroute_cd <= 0.0 and (route == null or _off_route(pp)):
		_reroute(pp)
	_show(want and route != null)
	if guide.active:
		_keep_radar()


func _set_target(id: String) -> void:
	target = id
	route = null
	_marker = story.markers.get(id) if id != "" else null
	_beam = null
	_kw = -1.0
	_kh = -1.0
	_reroute_cd = 0.0
	guide.set_path(null)
	roam.call("set_map_guide", PackedVector2Array())
	if _marker == null:
		return
	_goal = story.marker_pos[id]
	_beam = (_marker as Node).get_node_or_null("Beam") as MeshInstance3D


## true when the player has left the line: the nearest road point to the player (not the player, who may stand off
## the road) is farther than OFF_ROUTE_M from the route.
func _off_route(pp: Vector2) -> bool:
	if absf(route.project(pp, _s, PROJECT_WINDOW).y) <= OFF_ROUTE_M:
		return false
	var q: Vector2 = nav.nearest(pp)
	if q.x == INF:
		return false
	var pr: Vector2 = route.project(q)
	return route.point(pr.x).distance_to(q) > OFF_ROUTE_M


func _reroute(pp: Vector2) -> void:
	_reroute_cd = REROUTE_S
	reroutes += 1
	var pts: PackedVector2Array = nav.route(pp, _goal) if nav else PackedVector2Array()
	if pts.size() < 2 or RoadNav.length_of(pts) < MIN_ROUTE_M:
		route = null
		guide.set_path(null)
		roam.call("set_map_guide", PackedVector2Array())
		return
	route = BikeRoute.from_points(pts, ROUTE_HALF_W)
	_s = 0.0
	guide.set_path(route, route.length)
	roam.call("set_map_guide", pts)


func _show(on: bool) -> void:
	if guide.active != on:
		guide.set_active(on)


## Another guide (a mission's, a side activity's) clears the radar route when it is freed: put ours back.
func _keep_radar() -> void:
	var vh: ViceHUD = roam.get("vice_hud")
	if vh != null and vh.radar != null and vh.radar.guide_route.is_empty() and route != null:
		guide.set_active(true)


## RouteGuide's s_fn: the player's progress along the route (-1 without one).
func _route_s() -> float:
	if route == null or not guide.active:
		return -1.0
	var p: Vector3 = _pos()
	_s = route.project(Vector2(p.x, p.z), _s, PROJECT_WINDOW).x
	return _s


## Metres of road left to the marker (the straight distance without a route).
func route_left() -> float:
	if route == null:
		return target_dist
	return maxf(0.0, route.length - _s)


## RouteGuide's floor_fn: the road height under a chevron (null over water or with no floor).
func floor_at(p: Vector3) -> Variant:
	if not is_inside_tree() or not roam.is_inside_tree():
		return null
	_ray.from = p + Vector3(0.0, 3.0, 0.0)
	_ray.to = p - Vector3(0.0, 6.0, 0.0)
	var hit: Dictionary = roam.get_world_3d().direct_space_state.intersect_ray(_ray)
	if hit.is_empty() or (hit["normal"] as Vector3).y < 0.5 or hit.get("collider") == roam.get("water_floor"):
		return null
	return (hit["position"] as Vector3).y


# ---------------------------------------------------------------------------
# Ridden zones
# ---------------------------------------------------------------------------
## The zone holding the map point p ("" = none).
static func zone_at(p: Vector2) -> String:
	for z: String in ZONES.keys():
		if p.distance_to(ZONES[z][0]) <= float(ZONES[z][1]):
			return z
	return ""


## The zone of a StoryRoam anchor id ("" = unknown anchor).
static func anchor_zone(id: String) -> String:
	if id.begins_with("be6_") or id == "duy_corner":
		return "be6"
	if id.begins_with("bridge_") or id.begins_with("yard_") or id == "lo_shop":
		return "canal"
	if id in CAMPUS_ANCHORS:
		return "campus"
	return ""


## true when the player has been to `zone` in this save (home is always known).
static func zone_known(flags: Dictionary, zone: String) -> bool:
	return zone == HOME_ZONE or (zone != "" and bool(flags.get("rode_" + zone, false)))


## Saves from before the trip skip (and any loaded save): the zones of the markers of every beat before `step` are
## known, because the story took the player there (a save on Day 3 has been to the campus and to the bridge).
static func migrate_flags(flags: Dictionary, step: String) -> void:
	for id: String in StoryMissions.BEATS.keys():
		if id == step:
			return
		var b: Dictionary = StoryMissions.BEATS[id]
		for key: String in ["anchor", "return"]:
			var z: String = anchor_zone(String(b.get(key, "")))
			if z != "" and z != HOME_ZONE:
				flags["rode_" + z] = true


## The player is at pp now: its zone becomes known (kept in the story flags, saved with the next autosave).
func note_zone(pp: Vector2) -> void:
	if director == null:
		return
	var z: String = zone_at(pp)
	if z == "" or z == HOME_ZONE:
		return
	var fl: Dictionary = director.get("flags")
	if not bool(fl.get("rode_" + z, false)):
		fl["rode_" + z] = true
