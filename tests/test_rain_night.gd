# File: res://tests/test_rain_night.gd
# Wave 11 look3 (spec 14.10, 14.11), headless, on a stub roam (the real one is in test_free_roam):
#   A: the [T] step: refused by day, in story mode and in classic; at night it rains, the next press lets the cycle go on
#      and it dries with the next time of day.
#   B: rain on: the wet materials, the lamps' specular, the look, the closed sky, streaks under every lamp, puddles on the
#      road; off: every value is back as it was (also after the node leaves the tree, and on the way to classic).
#   C: gone on the first frame of a cinematic and during a story mission; back after.
#   D: the story: only day 2 and day 6 beats with tod "night".
#   E: LookFade: never headless; its layer goes under the HUD; gone on the first frame of a cinematic, when the tree
#      pauses and when a story mission starts (laid by hand here, so it is tested headless too).
# Run:  godot --headless --path . --script tests/test_rain_night.gd
extends SceneTree


class StubRoam:
	extends Node3D
	signal cinematic_finished(slot: String, skipped: bool)
	var tod_preset: String = "noon"
	var story_mode: bool = false
	var cine_player: Node = null
	var night_roads: NightRoads = null
	var tod_label: Label = Label.new()
	var mission: bool = false
	var hint: String = ""

	func flash_hint(t: String) -> void:
		hint = t

	func story_mission_active() -> bool:
		return mission

	func set_tod(k: String) -> void:
		tod_preset = k
		ViceStyle.apply(self, k, 2, true)
		LookPresets.set_base(self, LookPresets.for_roam_tod(k))


class StubStory:
	extends Node
	var active: bool = true
	var b: Dictionary = {}

	func beat() -> Dictionary:
		return b


var failed: bool = false
var frames: int = 0
var roam: StubRoam
var rain: RainNight
var before: Array = []


func _initialize() -> void:
	process_frame.connect(_on_frame)


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		print("❌ FAILED: " + msg)
		failed = true
	return ok


static func _state() -> Array:
	var out: Array = []
	for e: Array in RainNight.wet_materials():
		var m: BaseMaterial3D = e[0]
		out.append([m, m.roughness, m.specular_mode, m.metallic_specular])
	return out


func _on_frame() -> void:
	frames += 1
	if frames == 1:
		_setup()
	elif frames == 4:
		_a_b()
		_c()
		_d()
		_e()
		_leave()
		if not failed:
			print("✅ SUCCESS: RAIN NIGHT")
		quit(1 if failed else 0)


func _setup() -> void:
	roam = StubRoam.new()
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = Environment.new()
	roam.add_child(we)
	roam.add_child(DirectionalLight3D.new())
	roam.add_child(roam.tod_label)
	root.add_child(roam)
	# one box per wet material, so ViceStyle finds and stylizes them as in the world
	MapBuilder.materials()
	for e: Array in RainNight.wet_materials():
		var mi := MeshInstance3D.new()
		mi.mesh = BoxMesh.new()
		mi.material_override = e[0]
		roam.add_child(mi)
	var nr := NightRoads.new()
	roam.night_roads = nr
	roam.add_child(nr)
	var md: MapData = MapData.load_default()
	nr.build(md, ["corridor"])
	roam.set_tod("noon")
	var dome: Node = SkyDome.attach(roam)
	roam.add_child(dome)
	rain = RainNight.attach(roam) as RainNight
	roam.add_child(rain)


func _a_b() -> void:
	_check(not rain.active and not RainNight.raining() and rain.streaks == null, "dry, nothing built")
	_check(not RainNight.cycle_step(roam), "no rain by day")
	roam.set_tod("night")
	roam.night_roads.set_night(true)
	before = _state()
	_check(before.size() >= 6 and float(before[0][1]) >= 0.85, "%d wet materials, dry before" % before.size())
	roam.story_mode = true
	_check(not RainNight.cycle_step(roam), "the story drives its own weather")
	roam.story_mode = false
	_check(RainNight.cycle_step(roam) and RainNight.raining(), "[T] at night: Đêm mưa")
	for e: Array in RainNight.wet_materials():
		var m: BaseMaterial3D = e[0]
		_check(is_equal_approx(m.roughness, e[1]) and m.specular_mode == BaseMaterial3D.SPECULAR_SCHLICK_GGX, "a wet material")
	_check(is_equal_approx((MapBuilder._mats["asphalt"] as BaseMaterial3D).roughness, 0.35), "asphalt 0.35")
	_check(LookPresets.active(roam) == "rain_night" and is_equal_approx(roam.night_roads.lights[0].light_specular, 1.0), "the look and the lamps' specular")
	var env: Environment = (roam.get_node("WorldEnvironment") as WorldEnvironment).environment
	_check(env.fog_depth_end <= 320.0, "fog to about 300 m")
	_check(float(SkyDome.sky_of(roam).get_shader_parameter(&"overcast")) == 1.0, "a closed sky")
	_check(roam.tod_label.text.begins_with("Đêm mưa"), "label: " + roam.tod_label.text)
	_check(roam.hint.begins_with("Đêm mưa"), "the key strip says it too (the chip is hidden in Xavalo City)")
	var nr: NightRoads = roam.night_roads
	_check(rain.streaks.multimesh.instance_count >= nr.lamp_count() and nr.lamp_count() > 50, "%d streaks for %d lamps" % [rain.streaks.multimesh.instance_count, nr.lamp_count()])
	var n: int = rain.puddles.multimesh.instance_count
	_check(n > 500 and n < 6000, "%d puddles" % n)
	for xf: Transform3D in RainNight.puddle_spots():
		if not _check(MapBuilder._near_carriageway(Vector2(xf.origin.x, xf.origin.z), 0.0) and xf.basis.y.is_equal_approx(Vector3.UP) and xf.basis.determinant() > 0.0, "a puddle on the road, face up"):
			break
	_check(rain.find_children("*", "CollisionObject3D", true, false).is_empty() and rain.find_children("*", "GeometryInstance3D", true, false).size() == 3, "three draw calls, no collider")
	# the next press: on to the next time of day
	_check(not RainNight.cycle_step(roam), "the second press goes on")
	roam.set_tod("dawn")
	roam.night_roads.set_night(false)
	_check(not RainNight.raining() and _state() == before and not rain.streaks.visible and not rain.sheet.visible, "dry again: every material as before")
	_check(is_equal_approx(nr.lights[0].light_specular, 0.3) and LookPresets.active(roam) == "", "the lamps and the look too")
	_check(float(SkyDome.sky_of(roam).get_shader_parameter(&"overcast")) == 0.0, "an open sky")
	roam.set_tod("night")
	_check(not RainNight.raining(), "a new night starts dry")


func _c() -> void:
	_check(RainNight.cycle_step(roam) and RainNight.raining(), "rain again")
	var p := CinePlayer.new()
	roam.add_child(p)
	_check(not RainNight.raining() and _state() == before, "gone on the first frame of a cinematic")
	roam.cine_player = p
	rain.refresh()
	_check(not RainNight.raining(), "... and it stays away")
	roam.remove_child(p)
	p.free()
	roam.cine_player = null
	roam.cinematic_finished.emit("x", false)
	_check(RainNight.raining(), "back after it")
	roam.mission = true
	rain.refresh()
	_check(not RainNight.raining(), "a story mission is dry")
	roam.mission = false
	rain.refresh()
	_check(RainNight.raining(), "and rain after it")
	# the mission node itself: dry at once, before its begin() touches the environment (MissionBridge's bank fog)
	var m := StoryMission.new()
	roam.mission = true
	roam.add_child(m)
	var we: WorldEnvironment = roam.get_node("WorldEnvironment")
	var env_m: Environment = we.environment
	_check(not RainNight.raining() and LookPresets.active(roam) != RainNight.LOOK, "dry on the mission's first frame")
	rain.refresh()
	_check(we.environment == env_m, "and the mission keeps the environment it started with")
	roam.remove_child(m)
	m.free()
	roam.mission = false
	rain.refresh()
	# an art-style change empties the caches the wet materials come from: the world keeps wearing them (cross review M1)
	var n_wet: int = rain._remember().size()
	var mats: Dictionary = MapBuilder._mats
	MapBuilder._mats = {}
	_check(n_wet > 0 and rain._remember().size() == n_wet, "the wet materials are remembered (%d)" % n_wet)
	MapBuilder._mats = mats
	# classic: the materials get their own values back, and no rain there
	ViceStyle.unstylize_materials(roam)
	_check(not RainNight.raining() and rain._saved.is_empty(), "classic: dry")
	_check(not RainNight.cycle_step(roam), "classic: no rainy night")
	ViceStyle.apply(roam, "night", 2, true)
	_check(not RainNight.raining() and _state() == before, "back in Xavalo City: the dry values")


func _d() -> void:
	var sd := StubStory.new()
	for t: Array in [[2, "night", true], [6, "night", true], [2, "morning", false], [6, "sunset", false], [1, "night", false], [3, "night", false], [7, "night", false]]:
		sd.b = {"day": t[0], "tod": t[1]}
		_check(RainNight.story_rain(sd) == bool(t[2]), "story day %d %s" % [t[0], t[1]])
	sd.b = {"day": 2, "tod": "night", "auto": true}
	_check(not RainNight.story_rain(sd), "no rain between two missions that follow at once")
	sd.b = {"day": 2, "tod": "night"}
	sd.active = false
	_check(not RainNight.story_rain(sd), "no story, no story rain")
	_check(not RainNight.story_rain(null), "no director")
	sd.free()


func _e() -> void:
	_check(LookFade.cross(roam) == null and roam.get_node_or_null("LookFade") == null, "no cross-fade headless")
	var f: LookFade = LookFade.lay(roam, PlaceholderTexture2D.new())
	_check(f.layer < 0 and f.picture.mouse_filter == Control.MOUSE_FILTER_IGNORE, "the old frame lies under the HUD")
	_check(_shown(f), "it stays while nothing happens")
	var p := CinePlayer.new()
	roam.add_child(p)
	_check(not _shown(f), "gone on the first frame of a cinematic")
	roam.remove_child(p)
	p.free()
	roam.cinematic_finished.emit("x", false)
	f = LookFade.lay(roam, PlaceholderTexture2D.new())
	paused = true
	_check(not _shown(f), "gone when the tree pauses")
	paused = false
	f = LookFade.lay(roam, PlaceholderTexture2D.new())
	var m := StoryMission.new()
	roam.add_child(m)
	_check(not _shown(f), "gone when a story mission starts")
	roam.remove_child(m)
	m.free()
	f = LookFade.lay(roam, PlaceholderTexture2D.new())
	var g: LookFade = LookFade.lay(roam, PlaceholderTexture2D.new())
	_check(not _shown(f) and _shown(g), "a second change replaces the first picture")


static func _shown(f: LookFade) -> bool:
	return f.visible and not f.is_queued_for_deletion()


func _leave() -> void:
	RainNight.cycle_step(roam)
	_check(RainNight.raining(), "rain before the scene goes")
	roam.free()
	_check(not RainNight.raining() and _state() == before, "the scene is gone: the shared materials are dry")
	LookSwitch.remove_row("may")
