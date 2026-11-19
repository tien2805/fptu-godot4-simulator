# File: res://tests/support/ride_roam.gd
# A stand-in FreeRoam for the bike-feel tests (test_ride_feel): the members RideFeel reads.
extends Node3D

var bike: PlayerBike = null
var mounted: bool = false
var cine_player: Node = null
var story_mode: bool = false
var tod_preset: String = "morning"
