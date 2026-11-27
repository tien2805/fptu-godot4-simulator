# File: res://tests/support/fight_roam_stub.gd
# Wave 10 fight2 test stub of a FreeRoam for MeleeFight.free_roam_fight(): off the bike, no story phone, and
# story_mission_active() as the test sets it.
extends Node

var mounted: bool = false
var story_roam: Object = null
var mission: bool = false


func story_mission_active() -> bool:
	return mission
