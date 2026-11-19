# File: res://tests/support/extra_no_attach.gd
# A script without a static attach(roam): tests/test_roam_extras.gd checks that RoamExtras skips it.
extends Node


func attach(_roam: Node3D) -> Node:
	return Node.new()
