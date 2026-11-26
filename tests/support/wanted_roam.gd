# File: res://tests/support/wanted_roam.gd
# A stand-in FreeRoam for the w10-world2 wanted tests (tests/test_wanted.gd): what WantedDirector, HideSpots and ZoneRules
# read of the roam (player, bike, mounted, pedestrians, story_roam, cine_player, roam_position, flash_hint,
# story_mission_active, find_free_spot) without the real world. `peds` is the PedList child (pedestrians() and the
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
