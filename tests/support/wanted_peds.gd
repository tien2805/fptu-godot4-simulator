# File: res://tests/support/wanted_peds.gd
# The PedestrianSpawner part of tests/support/wanted_roam.gd: the near pedestrians (list) and the pedestrian_hit signal.
extends Node

signal pedestrian_hit(ped: Pedestrian, kind: String)

var list: Array = []


func pedestrians() -> Array:
	return list
