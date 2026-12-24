# File: res://scripts/roam/Waypoint.gd
# The player's own destination on the [M] map (Wave 11 stream move, spec 11.2). A right click on the map (FreeRoam's
# RoamMap) sets it, a right click on it or coming within ARRIVE_M takes it away. One goal at a time, not saved.
#   - The way there: RoadNav's road route from the player, drawn by a RouteGuide of its own in violet (COLOR; the story's
#     line is cyan, "Chỉ đường" of the side activities has its own), on the map as the guide of owner OWNER, and a violet
#     diamond on the radar (at its rim while far). The radar's one drawn route stays the story's or the side activity's.
#     A goal off the roads keeps its diamond and pin; the line ends where the road comes closest.
#   - Silent (no line, no diamond) while a story mission, a side activity or a cinematic runs or a mission holds the HUD; it
#     comes back afterwards. Checked at 4 Hz; the line is asked again at most every REROUTE_S when he leaves it.
# Made by the map on the first right click: attach(roam) returns the roam's one Waypoint.
class_name Waypoint
extends Node

signal changed

const OWNER: String = "waypoint"
const COLOR := Color("#C77DFF")
const TICK_S: float = 0.25
const ARRIVE_M: float = 20.0
const REROUTE_S: float = 3.0
const OFF_ROUTE_M: float = 30.0
const ROUTE_HALF_W: float = 5.0
const MIN_ROUTE_M: float = 30.0
const T_ARRIVED: String = "Tới điểm đến rồi"

var roam: Node3D = null
var on: bool = false
var goal := Vector2.ZERO
var guide: RouteGuide = null
var route: BikeRoute = null
var nav: RoadNav = null
var paused: bool = false
var _pts := PackedVector2Array()
var _s: float = 0.0
var _t: float = 0.0
var _reroute_cd: float = 0.0
var _ray: PhysicsRayQueryParameters3D = null
var _blip: Array[Dictionary] = []


static func attach(r: Node3D) -> Waypoint:
	if r == null:
		return null
	var old: Waypoint = r.get_node_or_null(^"Waypoint") as Waypoint
	if old != null:
		return old
	var w := Waypoint.new()
	w.name = "Waypoint"
	w.roam = r
	r.add_child(w)
	w.set_process(false)
	var src: Variant = r.get("blip_sources")
	if src is Array:
		(src as Array).append(w)
	return w


## A new destination (map metres).
func set_goal(p: Vector2) -> void:
	goal = p
	on = true
	route = null
	_pts = PackedVector2Array()
	_blip = [{"pos": goal, "color": COLOR, "shape": "diamond"}]
	paused = _busy()
	_reroute()
	_show()
	_t = TICK_S
	set_process(true)
	changed.emit()


func clear() -> void:
	if not on:
		return
	on = false
	route = null
	_pts = PackedVector2Array()
	_blip = []
	set_process(false)
	_show()
	changed.emit()


## FreeRoam.blip_sources.
func blips() -> Array[Dictionary]:
	var none: Array[Dictionary] = []
	return _blip if on and not paused else none


func _pos() -> Vector3:
	if roam.has_method("roam_position"):
		return roam.call("roam_position")
	return (roam.get("player") as Node3D).global_position


func _busy() -> bool:
	if HudSlots.quiet() or roam.get("cine_player") != null:
		return true
	if roam.has_method("story_mission_active") and bool(roam.call("story_mission_active")):
		return true
	var sa: Variant = roam.get("side_activities")
	return is_instance_valid(sa) and (sa as Object).get("current") != null


func _ensure_guide() -> void:
	if guide != null:
		return
	nav = RoadNav.of(roam.get("md"))
	_ray = PhysicsRayQueryParameters3D.new()
	_ray.collide_with_areas = false
	var ex: Array[RID] = []
	for n: String in ["player", "bike"]:
		var b: Variant = roam.get(n)
		if b is CollisionObject3D:
			ex.append((b as CollisionObject3D).get_rid())
	_ray.exclude = ex
	guide = RouteGuide.new()
	guide.name = "WaypointGuide"
	add_child(guide)
	# no "roam": the radar's route line stays the story's (the diamond shows this one)
	guide.setup({"path": null, "bike": roam.get("bike"), "s_fn": _route_s, "pos_fn": _pos, "turns": false,
		"floor_fn": floor_at, "chev_scale": Vector2(1.6, 1.4), "chev_near": 6.0, "chev_full": 14.0})
	guide._mat.set_shader_parameter("col", COLOR)
	guide.set_hud_visible(false)


func _reroute() -> void:
	_reroute_cd = REROUTE_S
	_ensure_guide()
	var p: Vector3 = _pos()
	_pts = nav.route(Vector2(p.x, p.z), goal) if nav else PackedVector2Array()
	if _pts.size() < 2 or RoadNav.length_of(_pts) < MIN_ROUTE_M:
		_pts = PackedVector2Array()
		route = null
	else:
		route = BikeRoute.from_points(_pts, ROUTE_HALF_W)
	_s = 0.0
	guide.set_path(route, route.length if route else -1.0)


## The line on the road and on the map, as the state says.
func _show() -> void:
	var lit: bool = on and not paused and route != null
	if guide != null:
		guide.set_active(lit)
	if roam.has_method("set_map_guide"):
		roam.call("set_map_guide", _pts if lit else PackedVector2Array(), OWNER)


func _route_s() -> float:
	if route == null or guide == null or not guide.active:
		return -1.0
	var p: Vector3 = _pos()
	_s = route.project(Vector2(p.x, p.z), _s, 120.0).x
	return _s


## RouteGuide's floor_fn: the road height under a chevron (null over water or with no floor).
func floor_at(p: Vector3) -> Variant:
	if not is_inside_tree() or _ray == null:
		return null
	_ray.from = p + Vector3(0.0, 3.0, 0.0)
	_ray.to = p - Vector3(0.0, 6.0, 0.0)
	var hit: Dictionary = roam.get_world_3d().direct_space_state.intersect_ray(_ray)
	if hit.is_empty() or (hit["normal"] as Vector3).y < 0.5 or hit.get("collider") == roam.get("water_floor"):
		return null
	return (hit["position"] as Vector3).y


func _process(delta: float) -> void:
	_reroute_cd -= delta
	_t -= delta
	if _t > 0.0:
		return
	_t = TICK_S
	tick()


## The 4 Hz step (tests call it): paused, arrived, off the line.
func tick() -> void:
	if not on or roam == null or not is_instance_valid(roam):
		return
	var busy: bool = _busy()
	if busy != paused:
		paused = busy
		if not busy:
			_reroute()
		_show()
	if busy:
		return
	var p: Vector3 = _pos()
	var pp := Vector2(p.x, p.z)
	if pp.distance_to(goal) <= ARRIVE_M:
		clear()
		if roam.has_method("flash_hint"):
			roam.call("flash_hint", T_ARRIVED)
		return
	if _reroute_cd <= 0.0 and route != null and route.point(route.project(pp).x).distance_to(pp) > OFF_ROUTE_M:
		_reroute()
		_show()


func _exit_tree() -> void:
	var src: Variant = roam.get("blip_sources") if roam != null and is_instance_valid(roam) else null
	if src is Array:
		(src as Array).erase(self)
