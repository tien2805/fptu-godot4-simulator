# File: res://tools/audio/voice_count.gd
# How many audio players play at once at the busiest spot: test_mayhem_perf's scenario (FreeRoam at BE6 by day, the full
# crowd and traffic, 3 stars, the loa, a stink cloud, an emote) with the rain bed forced on, sampled every 6 physics
# frames. Prints the largest count and who was playing. A report tool, not a gate.
# Run:  bash tools/gdtest.sh tools/audio/voice_count.gd voices.log
extends "res://tests/test_mayhem_perf.gd"

var most: int = 0
var who: Dictionary = {}
var sum: int = 0
var n_samples: int = 0


func _on_physics() -> void:
	if frames == 120:   # the roam's systems are attached by now
		var wet := GDScript.new()
		wet.source_code = "extends RefCounted\nstatic func raining() -> bool:\n\treturn true\n"
		wet.reload()
		var amb: RoamAmbience = roam.find_child("RoamAmbience", true, false) as RoamAmbience
		if amb != null:
			amb._rain = wet
	if frames % 6 == 0 and phase in ["chase", "w1", "w2_wait", "w2"]:
		var now: Dictionary = {}
		_count(root, now)
		var n: int = 0
		for k: String in now.keys():
			n += int(now[k])
		sum += n
		n_samples += 1
		if n > most:
			most = n
			who = now
	if phase == "base_wait" and most > 0:
		print("  VOICES at the busiest moment: %d, mean %.1f over %d samples: %s" % [most, float(sum) / float(n_samples), n_samples, str(who)])
		most = -1
		sum = 0
	super._on_physics()


func _count(n: Node, into: Dictionary) -> void:
	if (n is AudioStreamPlayer or n is AudioStreamPlayer2D or n is AudioStreamPlayer3D) and bool(n.get("playing")):
		var k: String = "%s:%s" % [String(n.get("bus")), String(n.get_parent().name).rstrip("0123456789")]
		into[k] = int(into.get(k, 0)) + 1
	for c: Node in n.get_children():
		_count(c, into)
