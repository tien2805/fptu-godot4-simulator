# File: res://tests/support/extra_probe.gd
# A RoamExtras system for tests/test_roam_extras.gd: attach() builds one node and records the roam it was given.
extends Node

static var attached_to: Array = []


static func attach(roam: Node3D) -> Node:
	attached_to.append(roam)
	var n: Node = (load("res://tests/support/extra_probe.gd") as Script).new()
	n.set_meta("story_mode", bool(roam.get("story_mode")) if "story_mode" in roam else false)
	return n
