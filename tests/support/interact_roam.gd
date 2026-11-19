# File: res://tests/support/interact_roam.gd
# A stand-in FreeRoam for tests/test_interact.gd: just the fields and the query Interact.refused and yields read.
extends Node3D

class FakeWanted extends RefCounted:
	var state: String = "free"

class FakePhone extends RefCounted:
	var open: bool = false
	func is_open() -> bool:
		return open

class FakeStory extends RefCounted:
	var active_marker: String = ""
	var phone: Object = null
	var side_activities: Object = null

var wanted: FakeWanted = FakeWanted.new()
var map_overlay: Control = null
var phone: FakePhone = FakePhone.new()
var cine_player: Object = null
var story_roam: Object = null
var mission: bool = false


func story_mission_active() -> bool:
	return mission
