# File: res://scripts/home/BE6Home.gd
# BE6 is home (Wave 10 stream home, spec 2026-11-17-waves-8-9-master-design.md sections 13.1, 13.2): a RoamExtras system
# (RoamExtras.PATHS lists it). attach(roam) builds the outside of BE6 once (BE6Builder) under a node "BE6Home" of the
# free-roam scene, in every mode (story, KHÁM PHÁ CAMPUS), and ticks its systems at TICK_HZ: the regulars (BE6Regulars)
# and Phòng 0611 with its lift trip (HomeRoom).
# Numbers: build_ms (the whole build, wall clock; the regulars build lazily near BE6, see BE6Regulars.build_ms).
# No autoload identifiers (compiled before the autoloads in tests).
class_name BE6Home
extends Node3D

var roam: Node3D = null
var podium: MeshInstance3D = null
var glow: MeshInstance3D = null
var regulars: BE6Regulars = null
var room: HomeRoom = null
var build_ms: float = 0.0
var tick_timer: Timer = null

const TICK_HZ: float = 4.0


static func attach(r: Node3D) -> Node:
	if r == null or r.get("player") == null or r.get("md") == null:
		return null
	var h := BE6Home.new()
	h.name = "BE6Home"
	h.roam = r
	r.add_child(h)
	h._build()
	return h


func _build() -> void:
	var t0: int = Time.get_ticks_usec()
	var pd: Dictionary = BE6Builder.build(self, roam)
	podium = pd["mesh"]
	glow = pd["glow"]
	regulars = BE6Regulars.new()
	add_child(regulars)
	regulars.setup(roam)
	room = HomeRoom.new()
	add_child(room)
	room.setup(roam)
	tick_timer = Timer.new()
	tick_timer.name = "Tick"
	tick_timer.wait_time = 1.0 / TICK_HZ
	tick_timer.autostart = true
	tick_timer.timeout.connect(_tick)
	add_child(tick_timer)
	build_ms = float(Time.get_ticks_usec() - t0) / 1000.0


## TICK_HZ: the regulars, the room.
func _tick() -> void:
	if regulars:
		regulars.tick(1.0 / TICK_HZ)
	if room:
		room.tick()
