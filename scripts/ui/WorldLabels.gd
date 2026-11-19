# File: res://scripts/ui/WorldLabels.gd
# Wave 7 (stream hud): the world name labels (MapBuilder.LABEL_GROUP: the floating building and POI names) are free-roam
# furniture. They used to show through cinematics (inside the letterbox), behind the mission HUD and under the map.
# FreeRoam attaches one of these: it hides the whole group while a cinematic plays (host.cine_player, or
# StageManager.cinematic_active), while a mission holds the screen (HudSlots.quiet) and while the map is open, and shows
# it again after. Checked 5 times a second; the group is walked only when the answer changes. Runs while the tree is paused
# (cinematics pause it).
# Fix round: StageManager is looked up once (_ready), not in the tick; names_hidden (static) tells MapBuilder whether a label
# it builds now (a district streamed in under the map or a cinematic) must start hidden (MapBuilder.as_world_label).
class_name WorldLabels
extends Node

const CHECK_S: float = 0.2

var host: Node = null
var hidden: bool = false
var _t: float = 0.0
var _sm: Node = null
## The names are hidden right now (the live WorldLabels' answer): a label built meanwhile starts hidden.
static var names_hidden: bool = false


static func attach(to: Node) -> WorldLabels:
	var w := WorldLabels.new()
	w.name = "WorldLabels"
	w.host = to
	to.add_child(w)
	return w


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_sm = get_node_or_null("/root/StageManager")


func _exit_tree() -> void:
	names_hidden = false


## true when the names must not show now.
func want_hidden() -> bool:
	if HudSlots.quiet():
		return true
	if host != null and is_instance_valid(host):
		if host.get("cine_player") != null:
			return true
		var map: Variant = host.get("map_overlay")
		if map is CanvasItem and (map as CanvasItem).visible:
			return true
	return _sm != null and is_instance_valid(_sm) and bool(_sm.get("cinematic_active"))


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = CHECK_S
	refresh()


## Applies want_hidden() now (FreeRoam calls it when the map opens, so the names never show through it for a moment).
func refresh() -> void:
	var h: bool = want_hidden()
	if h == hidden:
		return
	hidden = h
	names_hidden = h
	for n: Node in get_tree().get_nodes_in_group(MapBuilder.LABEL_GROUP):
		if n is Node3D:
			(n as Node3D).visible = not h
