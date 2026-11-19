# File: res://tests/support/extra_stays_out.gd
# A RoamExtras system for tests/test_roam_extras.gd that chooses to stay out (attach returns null).
extends RefCounted

static var asked: int = 0


static func attach(_roam: Node3D) -> Node:
	asked += 1
	return null
