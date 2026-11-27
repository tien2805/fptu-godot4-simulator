# File: res://tests/support/wanted_roam.gd
# A stand-in FreeRoam for the w10-world2 wanted tests (tests/test_wanted.gd): what WantedDirector, HideSpots and ZoneRules
# read of the roam (player, bike, mounted, pedestrians, story_roam, cine_player, wanted, side_activities, campus_xf,
# roam_position, flash_hint, story_mission_active, find_free_spot, dismount_bike) without the real world (tests
# test_wanted, test_hide_spots). `peds` is the PedList child (pedestrians() and the
# pedestrian_hit signal of PedestrianSpawner).
extends Node3D

const PedList: Script = preload("res://tests/support/wanted_peds.gd")

var player: Node3D = null
var bike: Node3D = null
var mounted: bool = false
var pedestrians: Node = null
var story_roam: Node = null
var cine_player: Variant = null
var mission: bool = false
var tod_preset: String = "day"
var flashes: Array[String] = []
var wanted: Node = null
var side_activities: Node = null
var campus_xf: Transform3D = Transform3D.IDENTITY


func _init() -> void:
	name = "WantedRoam"
	pedestrians = PedList.new()
	pedestrians.name = "Peds"
	add_child(pedestrians)


func roam_position() -> Vector3:
	if mounted and bike != null and bike.is_inside_tree():
		return bike.global_position
	return player.global_position if player != null and player.is_inside_tree() else Vector3.ZERO


func flash_hint(text: String) -> void:
	flashes.append(text)


func story_mission_active() -> bool:
	return mission


func mayhem_blocked() -> bool:
	return mission or cine_player != null


func find_free_spot(centre: Vector3, _base_y: float, _max_r: int, _exclude: Array[RID] = []) -> Variant:
	return Vector3(centre.x, 0.0, centre.z)


## FreeRoam.dismount_bike: off the bike beside it (or onto `at`), the player shown again.
var dismounts: int = 0


func dismount_bike(at: Variant = null) -> bool:
	if not mounted:
		return false
	mounted = false
	dismounts += 1
	if player != null:
		player.visible = true
		var spot: Vector3 = at if at is Vector3 else (bike.global_position + Vector3(1.2, 0.0, 0.0) if bike != null else player.global_position)
		if player.has_method("teleport"):
			player.call("teleport", spot, 0.0)
	return true
