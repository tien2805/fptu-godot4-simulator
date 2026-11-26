# File: res://scripts/roam/SideHost.gd
# The host of the nine side activities in every mode (Wave 8 stream world, spec 2026-11-17-waves-8-9-master-design.md
# section 11.1). A RoamExtras system: attach(roam) builds one StorySideActivities under this node, in story free roam and
# in KHÁM PHÁ CAMPUS alike, and hands it to FreeRoam.side_activities and StoryRoam.side_activities (StoryRoam no longer
# creates it). Without a story the activities fall back to FreeRoam (StorySideActivities: flash_hint for the toasts, the
# roam music, never busy, no Day rule); the night-only ones follow the hour ([T] in KHÁM PHÁ CAMPUS).
# [E] precedence: a story marker, then a side spot (Interact yields: StoryRoam's own check in story mode, the
# yield_fns entry added here in KHÁM PHÁ CAMPUS), then Interact, then a stage hotspot.
# "Chỉ đường" (the phone's "Việc phụ" page, SidePage): guide_to(id) asks RoadNav for the road from the player to the start
# and shows it with a RouteGuide of its own (chevrons on the road, the radar route, the [M] map line); it goes when the
# player arrives (ARRIVE_M), when any activity starts, or on guide_to(""). Re-routed at most every REROUTE_S when the
# player leaves the line. Checked at 4 Hz.
class_name SideHost
extends Node

const TICK_S: float = 0.25
const ARRIVE_M: float = 25.0
const REROUTE_S: float = 3.0
const OFF_ROUTE_M: float = 30.0
const ROUTE_HALF_W: float = 5.0
const MIN_ROUTE_M: float = 30.0
const T_GUIDE_ON: String = "Đã vẽ đường tới %s"
const T_ARRIVED: String = "Tới nơi: %s"

static var _yield_added: bool = false

var roam: Node3D = null
var activities: StorySideActivities = null
var guide: RouteGuide = null
var route: BikeRoute = null
var target: String = ""
var nav: RoadNav = null
var _goal := Vector2.ZERO
var _s: float = 0.0
var _t: float = 0.0
var _reroute_cd: float = 0.0
var _ray: PhysicsRayQueryParameters3D = null


static func attach(r: Node3D) -> Node:
	if r == null or r.get("player") == null:
		return null
	var h := SideHost.new()
	h.name = "SideHost"
	h.roam = r
	r.add_child(h)
	h._build()
	return h


func _build() -> void:
	var sr: Node = roam.get("story_roam") as Node
	var sd: Node = get_node_or_null("/root/StoryDirector")
	activities = StorySideActivities.new()
	add_child(activities)
	activities.setup(roam, sr, sd if sr != null else null)
	if "side_activities" in roam:
		roam.set("side_activities", activities)
	if sr != null and "side_activities" in sr:
		sr.set("side_activities", activities)
	activities.activity_started.connect(_on_started)
	_add_yield()
	SidePage.ensure()   # the phone's "Việc phụ" (tab 5)
	ProfilePage.ensure()   # the phone's "Hồ sơ" (tab 8), its groups and the milestone hook


## Interact yields [E] to a side spot in KHÁM PHÁ CAMPUS (in story mode Interact reads StoryRoam's side_activities).
static func _add_yield() -> void:
	if _yield_added:
		return
	_yield_added = true
	Interact.yield_fns.append(func() -> bool:
		var r: Node = Interact.current_roam()
		if r == null or not ("side_activities" in r) or r.get("story_roam") != null:
			return false
		var sa: Variant = r.get("side_activities")
		return is_instance_valid(sa) and sa is StorySideActivities and (sa as StorySideActivities).near_id != "" \
			and (sa as StorySideActivities).current == null)


# ---------------------------------------------------------------------------
# "Chỉ đường"
# ---------------------------------------------------------------------------
func _ensure_guide() -> void:
	if guide != null:
		return
	nav = RoadNav.of(roam.get("md"))
	guide = RouteGuide.new()
	guide.name = "SideGuide"
	add_child(guide)
	_ray = PhysicsRayQueryParameters3D.new()
	_ray.collide_with_areas = false
	var ex: Array[RID] = []
	for n: String in ["player", "bike"]:
		var b: Variant = roam.get(n)
		if b is CollisionObject3D:
			ex.append((b as CollisionObject3D).get_rid())
	_ray.exclude = ex
	guide.setup({"path": null, "bike": roam.get("bike"), "roam": roam, "s_fn": _route_s, "pos_fn": _pos, "turns": false,
		"floor_fn": floor_at,
		"chev_scale": Vector2(1.6, 1.4), "chev_near": 6.0, "chev_full": 14.0})
	guide.set_hud_visible(false)


## Draws the road route to activity id's start ("" takes it off). false when there is no such start or no road to it.
func guide_to(id: String) -> bool:
	if id == "" or id == target:
		_clear_guide()
		return id == ""
	var sp: Dictionary = StorySideActivities.spot(id)
	if sp.is_empty():
		return false
	_ensure_guide()
	target = id
	var at: Vector3 = sp["at"]
	_goal = Vector2(at.x, at.z)
	route = null
	_reroute_cd = 0.0
	_reroute()
	if route == null:
		_clear_guide()
		return false
	if roam.has_method("flash_hint"):
		roam.call("flash_hint", T_GUIDE_ON % String(sp.get("title", id)))
	return true


func guiding() -> String:
	return target


func _clear_guide() -> void:
	target = ""
	route = null
	if guide != null:
		guide.set_path(null)
		guide.set_active(false)
	if roam != null and roam.has_method("set_map_guide"):
		roam.call("set_map_guide", PackedVector2Array(), "side")   # only the side line: the story's stays


func _reroute() -> void:
	_reroute_cd = REROUTE_S
	var p: Vector3 = _pos()
	var pts: PackedVector2Array = nav.route(Vector2(p.x, p.z), _goal) if nav else PackedVector2Array()
	if pts.size() < 2 or RoadNav.length_of(pts) < MIN_ROUTE_M:
		route = null
		guide.set_path(null)
		return
	route = BikeRoute.from_points(pts, ROUTE_HALF_W)
	_s = 0.0
	guide.set_path(route, route.length)
	guide.set_active(true)
	if roam.has_method("set_map_guide"):
		roam.call("set_map_guide", pts, "side")


func _pos() -> Vector3:
	if bool(roam.get("mounted")):
		return (roam.get("bike") as Node3D).global_position
	return (roam.get("player") as Node3D).global_position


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


func _on_started(_id: String) -> void:
	if target != "":
		_clear_guide()


func _process(delta: float) -> void:
	if target == "":
		return
	_reroute_cd -= delta
	_t -= delta
	if _t > 0.0:
		return
	_t = TICK_S
	tick()


## The 4 Hz check of the guide (tests call it): arrived, or off the line.
func tick() -> void:
	if target == "" or roam == null:
		return
	var p: Vector3 = _pos()
	var pp := Vector2(p.x, p.z)
	if pp.distance_to(_goal) <= ARRIVE_M:
		var title: String = String(StorySideActivities.spot(target).get("title", target))
		_clear_guide()
		if roam.has_method("flash_hint"):
			roam.call("flash_hint", T_ARRIVED % title)
		return
	if route != null and _reroute_cd <= 0.0:
		var pr: Vector2 = route.project(pp)
		if route.point(pr.x).distance_to(pp) > OFF_ROUTE_M:
			_reroute()


func _exit_tree() -> void:
	if roam != null and is_instance_valid(roam) and roam.get("side_activities") == activities:
		roam.set("side_activities", null)
