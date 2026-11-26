# File: res://scripts/home/BE6Home.gd
# BE6 is home (Wave 10 stream home, spec 2026-11-17-waves-8-9-master-design.md sections 13.1, 13.2): a RoamExtras system
# (RoamExtras.PATHS lists it). attach(roam) builds the outside of BE6 once (BE6Builder) under a node "BE6Home" of the
# free-roam scene, in every mode (story, KHÁM PHÁ CAMPUS), and ticks its systems at TICK_HZ: the regulars (BE6Regulars)
# and Phòng 0611 with its lift trip (HomeRoom).
# keepout(m): the discs StreetLayer keeps free (the podium front with its canopy, planters and benches, the lift annex
# with both lift posts, the guard booth with its barrier, the playground with the jogger's loop).
# Numbers: build_ms (the build, wall clock, without the regulars' character builds), people_ms (those builds: in attach
# when the player starts near BE6, else one per tick later; per regular in BE6Regulars.build_ms).
# The tick timer runs while the tree is paused (PROCESS_MODE_ALWAYS): a cinematic pauses the tree, and the paused tick
# only hides (the regulars always, the room while a cinematic plays, cutting a lift trip short) and does nothing else.
# No autoload identifiers (compiled before the autoloads in tests).
class_name BE6Home
extends Node3D

var roam: Node3D = null
var podium: MeshInstance3D = null
var glow: MeshInstance3D = null
var regulars: BE6Regulars = null
var room: HomeRoom = null
var build_ms: float = 0.0
var people_ms: float = 0.0
var tick_timer: Timer = null

const TICK_HZ: float = 4.0
const PODIUM_DISCS_R: Array[float] = [-18.0, -9.0, 0.0, 9.0, 18.0]


## [Vector2 centre (x, z), float radius] discs over what BE6Home builds on the ground (the StreetLayer keep-out contract,
## like Landmarks.keepout): pure, from m's spawn frame and BE6Site.OFFSETS, no scene.
static func keepout(m: MapData) -> Array:
	if m == null:
		return []
	var sp: Transform3D = m.spawn_transform()
	var fw: Vector3 = -sp.basis.z
	var rt: Vector3 = sp.basis.x
	var door: Vector3 = sp.origin - fw * BE6Site.DOOR_BACK_M
	var at: Callable = func(r: float, f: float) -> Vector2:
		var q: Vector3 = door + rt * r + fw * f
		return Vector2(q.x, q.z)
	var out: Array = []
	for r: float in PODIUM_DISCS_R:   # the podium front: planters, benches, the face row
		out.append([at.call(r, 2.0), 5.0])
	out.append([at.call(0.0, 3.0), 5.5])                                     # the lobby canopy
	out.append([at.call(12.2, 2.5), 4.2])                                    # the lift annex, both lift posts
	var gb: Array = BE6Site.OFFSETS["guard_booth"]
	out.append([at.call(float(gb[2]) - 0.5, float(gb[1]) - BE6Builder.BOOTH_BACK + 0.2), 3.0])   # the booth, its barrier
	var pg: Array = BE6Site.OFFSETS["playground"]
	out.append([at.call(float(pg[2]), float(pg[1])), 10.0])                 # the pad and the jogger's loop
	return out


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
	tick_timer.process_mode = Node.PROCESS_MODE_ALWAYS
	tick_timer.timeout.connect(_tick)
	add_child(tick_timer)
	for v: Variant in regulars.build_ms.values():
		people_ms += float(v)
	build_ms = float(Time.get_ticks_usec() - t0) / 1000.0 - people_ms


## TICK_HZ: the regulars, the room. Paused (a cinematic, the pause menu): hide only.
func _tick() -> void:
	if get_tree().paused:
		if regulars:
			regulars.hide_all()
		if room and roam != null and roam.get("cine_player") != null:
			room.hide_for_cine()
		return
	if regulars:
		regulars.tick(1.0 / TICK_HZ)
	if room:
		room.tick()
