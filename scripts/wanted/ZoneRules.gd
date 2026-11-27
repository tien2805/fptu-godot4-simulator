# File: res://scripts/wanted/ZoneRules.gd
# The zone rule "Dắt xe" (Wave 10 stream world2, spec 2026-11-17-waves-8-9-master-design.md 10.3): riding above
# SPEED_KMH within BE6_R of BE6Site.door() ("be6") or inside the campus courtyard (FPTUCampusBuilder
# .ring_courtyard_rect() through the roam's campus_xf, "campus") brings a guard's "Xuống xe dắt bộ!" (the nearest
# officer says it when one is within SAY_R, else the HUD hint; the whistle) and HEAT every EVERY_S until the player slows
# or leaves. Off during a story mission or a side activity, a cinematic, while the wanted state is not "free", in the
# room (WantedDirector.room_now()), with a shown story marker in the zone, and for the outfit "Đồ shipper"
# (Progress.equipped("outfit") == "outfit.shipper").
# A child of HideSpots; ZoneRules.of(roam). zone_heat: the heat this rule added in the current stay of each zone (reset
# when the player enters that zone again, kept after he leaves): mischief2's khong_dat_xe reads zone_heat["campus"].
# Driven by HideSpots' 4 Hz tick (tick()); nothing per frame.
class_name ZoneRules
extends Node

signal dat_xe(zone: String, heat: float)

const SPEED_KMH: float = 15.0
const BE6_R: float = 25.0
const HEAT: float = 1.5
const EVERY_S: float = 3.0
const TICK_S: float = 0.25
const SAY_R: float = 40.0
const SHIPPER: String = "outfit.shipper"
const T_LINE: String = "Xuống xe dắt bộ!"
const T_HINT: String = "Bảo vệ: \"Xuống xe dắt bộ!\""
const CAUSE: String = "dat_xe"

var roam: Node = null
var wanted: WantedDirector = null
var zone: String = ""                    # the zone the player is in now ("" outside both)
var zone_heat: Dictionary = {"be6": 0.0, "campus": 0.0}
var warnings: int = 0
var _cd: float = 0.0
var _door := Vector2.ZERO
var _court_xf_inv := Transform3D.IDENTITY
var _court := Rect2()
## Tests: the outfit read (default Progress.equipped("outfit")).
var outfit_fn: Callable = Callable()


## The rule node of a roam (HideSpots' child), or null.
static func of(r: Node) -> ZoneRules:
	if r == null:
		return null
	return r.get_node_or_null("HideSpots/ZoneRules") as ZoneRules


## A story mission, a side activity or a cinematic is running in the roam; with road, also a roadside story
## (RoamEvents asks without it: its own play is not "busy" for itself).
static func busy(r: Node, road: bool = true) -> bool:
	if r == null:
		return false
	if r.get("cine_player") != null:
		return true
	if road and RoamEvents.running(r):
		return true                          # no "Dắt xe" at the ghost ride's punchline by the BE6 door
	if r.has_method("story_mission_active") and bool(r.call("story_mission_active")):
		return true
	var sa: Variant = r.get("side_activities")
	return sa is Object and is_instance_valid(sa) and (sa as Object).get("current") != null


func setup(r: Node, w: WantedDirector) -> void:
	roam = r
	wanted = w
	var d: Vector3 = BE6Site.door()
	_door = Vector2(d.x, d.z)
	var cx: Variant = r.get("campus_xf") if r != null else null
	var xf: Transform3D = cx if cx is Transform3D and cx != Transform3D.IDENTITY else FPTUCampusBuilder.real_plot_transform()
	_court_xf_inv = xf.affine_inverse()
	_court = FPTUCampusBuilder.ring_courtyard_rect()


## The zone at a map point: "be6", "campus" or "".
func zone_at(p: Vector3) -> String:
	if Vector2(p.x, p.z).distance_to(_door) <= BE6_R:
		return "be6"
	var l: Vector3 = _court_xf_inv * Vector3(p.x, 0.0, p.z)
	if _court.has_point(Vector2(l.x, l.z)):
		return "campus"
	return ""


## The rule is off: busy, not free, in the room, the shipper outfit, or a shown story marker inside `z`.
func off(z: String) -> bool:
	if busy(roam) or wanted == null or wanted.state != "free" or wanted.room_now():
		return true
	var outfit: String = String(outfit_fn.call()) if outfit_fn.is_valid() else Progress.equipped("outfit")
	if outfit == SHIPPER:
		return true
	return _marker_in(z)


func _marker_in(z: String) -> bool:
	var sr: Variant = roam.get("story_roam") if roam else null
	if not (sr is Object) or not is_instance_valid(sr):
		return false
	var mp: Variant = (sr as Object).get("marker_pos")
	if not (mp is Dictionary):
		return false
	for v: Variant in (mp as Dictionary).values():
		if v is Vector2 and zone_at(Vector3((v as Vector2).x, 0.0, (v as Vector2).y)) == z:
			return true
	return false


func _speed_kmh() -> float:
	var b: Variant = roam.get("bike")
	if not (b is Object) or not is_instance_valid(b):
		return 0.0
	return absf(float((b as Object).get("current_speed_ms"))) * 3.6


## The 4 Hz step (HideSpots.tick; tests call it).
func tick() -> void:
	_cd = maxf(0.0, _cd - TICK_S)
	if roam == null or wanted == null:
		return
	var p: Vector3 = roam.call("roam_position") if roam.has_method("roam_position") else Vector3.ZERO
	var z: String = zone_at(p)
	if z != zone:
		zone = z
		if z != "":
			zone_heat[z] = 0.0               # a new stay in this zone: the first warning comes at once
			_cd = 0.0
	if z == "" or not bool(roam.get("mounted")) or _speed_kmh() <= SPEED_KMH:
		return
	if _cd > 0.0 or off(z):
		return
	_cd = EVERY_S
	warnings += 1
	zone_heat[z] = float(zone_heat[z]) + HEAT
	wanted.add_heat(HEAT, p, CAUSE)
	_say(p)
	dat_xe.emit(z, HEAT)


func _say(p: Vector3) -> void:
	var best: Officer = null
	var bd: float = SAY_R
	for v: Variant in wanted.officers():
		var o: Officer = v
		var d: float = o.global_position.distance_to(p)
		if d < bd:
			bd = d
			best = o
	if best != null:
		best.say(T_LINE)
	elif roam.has_method("flash_hint"):
		roam.call("flash_hint", T_HINT)
	StingerAudio.one_shot(self, "whistle", -4.0)
