# File: res://tests/support/interact_roam.gd
# A stand-in FreeRoam for tests/test_interact.gd: just the fields and the query Interact.refused reads.
extends Node3D

class FakeWanted extends RefCounted:
	var state: String = "free"

class FakePhone extends RefCounted:
	var open: bool = false
	func is_open() -> bool:
		return open

var wanted: FakeWanted = FakeWanted.new()
var map_overlay: Control = null
var phone: FakePhone = FakePhone.new()
var cine_player: Object = null
var story_roam: Object = null
var mission: bool = false


func story_mission_active() -> bool:
	return mission
