# File: res://scripts/story/StealthTrace.gd
# "Trace" (Anh Duy rank 1, Perks stealth_radar; Wave 9 stream allies, spec 6.2 and 7.4): in a stealth mission the guards
# show on the radar, and a guard within RIM_M carries an orange marker drawn through walls (no depth test) over his head.
# StoryMission.begin calls attach(mission): with the ability and a mission whose stealth_guards() is not empty, one node
# joins the host's blip_sources (FreeRoam asks it at the radar's rate) and checks the distances at CHECK_HZ; the markers
# are children of the guards, so they follow them with no per-frame work and go with them. Leaves blip_sources on exit.
class_name StealthTrace
extends Node

const RIM_M: float = 20.0
const CHECK_HZ: float = 4.0
const ORANGE := Color("#FF9A2E")
const MARK_Y: float = 2.3

var mission: Node = null
var focus: Node3D = null       # tests: the point the distances are measured from (default: the mission's player)
var _t: float = 0.0
var _marks: Dictionary = {}     # guard instance id -> MeshInstance3D
var _mat: StandardMaterial3D = null
var _mesh: Mesh = null
var _sources: Array = []


## Adds the trace under `m` when it applies; null otherwise.
static func attach(m: Node) -> StealthTrace:
	if m == null or not Perks.on("stealth_radar") or not m.has_method("stealth_guards"):
		return null
	if (m.call("stealth_guards") as Array).is_empty():
		return null
	var t := StealthTrace.new()
	t.name = "StealthTrace"
	t.mission = m
	m.add_child(t)
	return t


func _ready() -> void:
	var roam: Variant = mission.get("roam") if mission else null
	var bs: Variant = (roam as Object).get("blip_sources") if roam is Object and is_instance_valid(roam) else null
	if bs is Array:
		_sources = bs
		if not _sources.has(self):
			_sources.append(self)
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.no_depth_test = true
	_mat.albedo_color = ORANGE
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.render_priority = 2
	var p := PrismMesh.new()           # a small downward arrow over the head
	p.size = Vector3(0.35, 0.35, 0.08)
	_mesh = p
	check()


func _exit_tree() -> void:
	_sources.erase(self)
	for v: Variant in _marks.values():
		if is_instance_valid(v):
			(v as Node).queue_free()
	_marks.clear()


func _process(delta: float) -> void:
	_t += delta
	if _t >= 1.0 / CHECK_HZ:
		_t = 0.0
		check()


func _guards() -> Array:
	if mission == null or not is_instance_valid(mission) or String(mission.get("state")) != "running":
		return []
	return mission.call("stealth_guards")


func _player_pos() -> Vector3:
	if focus != null and is_instance_valid(focus):
		return focus.global_position
	var pl: Variant = mission.get("player") if mission else null
	return (pl as Node3D).global_position if pl is Node3D and is_instance_valid(pl) else Vector3(INF, 0.0, INF)


## Shows the marker of each guard within RIM_M, hides the others (4 Hz; tests call it).
func check() -> void:
	var p: Vector3 = _player_pos()
	var near: Dictionary = {}
	for g: Variant in _guards():
		if not (g is Node3D) or not is_instance_valid(g):
			continue
		var n: Node3D = g
		var id: int = n.get_instance_id()
		near[id] = true
		var mk: MeshInstance3D = _marks.get(id) as MeshInstance3D if _marks.has(id) else null
		if mk == null or not is_instance_valid(mk):
			mk = MeshInstance3D.new()
			mk.name = "TraceMark"
			mk.mesh = _mesh
			mk.material_override = _mat
			mk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mk.position = Vector3(0.0, MARK_Y, 0.0)
			mk.rotation = Vector3(PI, 0.0, 0.0)
			n.add_child(mk)
			_marks[id] = mk
		mk.visible = n.global_position.distance_to(p) <= RIM_M and not _down(n)
	for id2: Variant in _marks.keys():
		if not near.has(id2):
			var m2: Variant = _marks[id2]
			if is_instance_valid(m2):
				(m2 as Node3D).visible = false


static func _down(n: Node) -> bool:
	for m: String in ["is_defeated", "is_down"]:
		if n.has_method(m):
			return bool(n.call(m))
	return false


## Radar blips (FreeRoam.blip_sources): every guard still standing, orange.
func blips() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for g: Variant in _guards():
		if g is Node3D and is_instance_valid(g) and not _down(g):
			var q: Vector3 = (g as Node3D).global_position
			out.append({"pos": Vector2(q.x, q.z), "color": ORANGE, "shape": "circle"})
	return out


## Markers shown now (tests).
func shown() -> int:
	var n: int = 0
	for v: Variant in _marks.values():
		if is_instance_valid(v) and (v as Node3D).visible:
			n += 1
	return n
