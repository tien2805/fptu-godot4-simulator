# File: res://tests/support/mischief_roam.gd
# A stand-in FreeRoam for tests/test_mischief.gd and tests/test_prank_wheel.gd: only the fields and the queries the
# notebook, its detectors and the prank tools read (MischiefBook's accessors use roam.get(...), so real systems can be
# plugged in: a ThirdPersonController, a WeaponDirector, a WantedDirector, an EmoteDirector, Pedestrians).
extends Node3D


## The spawner's one query: the pedestrians of both tiers.
class FakeSpawner extends Node:
	var list: Array = []

	func pedestrians() -> Array:
		return list


## The bike's horn: the melody flag and the cheer counter (PlayerBike.horn_melody_playing / horn_cheers).
class FakeBike extends Node3D:
	signal near_miss(chain: int)          # PlayerBike.near_miss (w10-mischief2 sat_nut_10)
	var horn_cheers: int = 0
	var playing: bool = false
	var current_speed_ms: float = 0.0     # PlayerBike.current_speed_ms (domino, khong_dat_xe)

	func horn_melody_playing() -> bool:
		return playing


var player: Node3D = null
var bike: Node3D = null
var mounted: bool = false
var tod_preset: String = "morning"
var weapons: WeaponDirector = null
var wanted: WantedDirector = null
var emotes: EmoteDirector = null
var traffic: RoamTraffic = null
var pedestrians: Node = null
var md: MapData = null
var cine_player: Object = null
var mission: bool = false
var blocked: bool = false
var weapon_wheel: RadialWheel = null
var phone: Object = null                # the free-roam phone (world): only is_open() is read
var combat: Object = null               # FreeRoam.combat: only fight_active is read
var emote_wheel: RadialWheel = null
var campus_xf: Transform3D = FPTUCampusBuilder.real_plot_transform()   # FreeRoam.campus_xf (the campus pages)


func story_mission_active() -> bool:
	return mission


func mayhem_blocked() -> bool:
	return blocked or mounted or cine_player != null


func roam_position() -> Vector3:
	if mounted and bike:
		return bike.global_position
	return player.global_position if player else Vector3.ZERO
