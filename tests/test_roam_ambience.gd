# File: res://tests/test_roam_ambience.gd
# Headless test of RoamAmbience (Wave 10 stream sound2, spec 15.5) on a fake roam:
#   - AmbienceSynth: every bed is a seamless loop of its length, every one-shot short, none silent, built on a worker;
#   - zones from the real MapData (campus, mall, canal, residential, road) and the bed table (crickets at night
#     everywhere, cicadas on campus by day, birds in the residential blocks, water and frogs by the canal);
#   - the beds cross-fade in at 4 Hz, a level of 0 keeps a layer off, the owner layers stay silent without their files;
#   - traffic: 4 emitters at most, on the 4 nearest active vehicles inside 45 m, pitched by speed, a bus an octave down,
#     back home when the vehicles leave;
#   - silent in a cinematic, ducked 10 dB in a story mission, only the room tone inside the room (home's "in_room");
#   - Wave 11: the rain bed follows RainNight.raining() (a fake here): silent without the script, over hushed crickets
#     outdoors, faint inside the room;
#   - no user:// write; the cost of a tick.
# Run:  bash tools/gdtest.sh tests/test_roam_ambience.gd
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")
const FAKE_ROAM: String = "extends Node3D\nvar cine_player = null\nvar traffic = null\nvar md = null\nvar pedestrians = null\nvar tod_preset := \"morning\"\nvar mission := false\nvar at := Vector3.ZERO\nfunc story_mission_active() -> bool:\n\treturn mission\nfunc roam_position() -> Vector3:\n\treturn at\n"
const FAKE_TRAFFIC: String = "extends Node3D\nvar vehicles: Array = []\nfunc vehicles_near(p: Vector3, r: float) -> Array[int]:\n\tvar out: Array[int] = []\n\tfor c in vehicles:\n\t\tif c.active and c.pos.distance_to(Vector2(p.x, p.z)) <= r:\n\t\t\tout.append(c.idx)\n\treturn out\n"
const FAKE_CAR: String = "extends RefCounted\nvar body: Node3D\nvar idx := 0\nvar kind := 0\nvar speed := 8.0\nvar active := true\nvar halted := false\nvar wreck_t := -1.0\nvar pos := Vector2.ZERO\n"

var fails: Array[String] = []
var world: Node3D


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  FAIL ", msg)
	return ok


func _mk(src: String) -> Object:
	var s := GDScript.new()
	s.source_code = src
	s.reload()
	return s.new()


func _initialize() -> void:
	print("== test_roam_ambience")
	await process_frame
	var user_before: PackedStringArray = _user_files()
	WeaponAudio.sfx_dir = TmpUser.dir("sfx_none")
	world = Node3D.new()
	root.add_child(world)
	RoamAmbience.rain_script = "res://scripts/look/no_such_rain.gd"
	_synth()
	_zones()
	await _ambience()
	await _rain()
	RoamAmbience.rain_script = RoamAmbience.RAIN_SCRIPT
	world.queue_free()
	await process_frame
	WeaponAudio.sfx_dir = WeaponAudio.SFX_DIR
	_check(_user_files() == user_before, "no user:// file written (%s)" % ", ".join(_user_files()))
	TmpUser.cleanup()
	if fails.is_empty():
		print("SUCCESS test_roam_ambience")
		quit(0)
	else:
		print("FAILED test_roam_ambience: %d" % fails.size())
		quit(1)


## Every name under user:// (sub-folders too, a few levels deep), so a write anywhere shows.
func _user_files() -> PackedStringArray:
	var out := PackedStringArray()
	_list_into("user://", "", 3, out)
	out.sort()
	return out


func _list_into(root: String, rel: String, depth: int, out: PackedStringArray) -> void:
	var d: DirAccess = DirAccess.open(root + rel)
	if d == null:
		return
	for f: String in d.get_files():
		out.append(rel + f)
	for s: String in d.get_directories():
		out.append(rel + s + "/")
		if depth > 1:
			_list_into(root, rel + s + "/", depth - 1, out)


func _rms(buf: PackedFloat32Array) -> float:
	var e: float = 0.0
	for v: float in buf:
		e += v * v
	return sqrt(e / maxf(1.0, float(buf.size())))


# ---------------------------------------------------------------------------
func _synth() -> void:
	var t0: int = Time.get_ticks_usec()
	var all: Dictionary = AmbienceSynth.build(AmbienceSynth.BEDS + AmbienceSynth.SHOTS)
	print("  synth bank built in %.0f ms (on the worker in game)" % ((Time.get_ticks_usec() - t0) / 1000.0))
	for b: String in AmbienceSynth.BEDS:
		var w: AudioStreamWAV = all.get(b)
		var want: float = float(AmbienceSynth.BED_S[b]) - AmbienceSynth.XFADE_S
		_check(w != null and w.loop_mode == AudioStreamWAV.LOOP_FORWARD and absf(w.get_length() - want) < 0.05,
			"bed %s loops over %.2f s (%.2f)" % [b, want, w.get_length() if w else 0.0])
		var buf: PackedFloat32Array = AmbienceSynth.samples(b)
		_check(_rms(buf) > 0.005, "bed %s is not silent (rms %.4f)" % [b, _rms(buf)])
		# seamless: the last sample runs into the first without a jump bigger than the bed's own steps
		var jump: float = absf(buf[0] - buf[buf.size() - 1])
		var step: float = 0.0
		for j: int in range(1, buf.size()):
			step = maxf(step, absf(buf[j] - buf[j - 1]))
		_check(jump <= step + 0.001, "bed %s loops without a click (seam %.3f, largest step inside %.3f)" % [b, jump, step])
	for s: String in AmbienceSynth.SHOTS:
		var w2: AudioStreamWAV = all.get(s)
		_check(w2 != null and w2.loop_mode == AudioStreamWAV.LOOP_DISABLED and w2.get_length() > 0.2 and w2.get_length() < 6.0,
			"one-shot %s is short (%.2f s)" % [s, w2.get_length() if w2 else 0.0])
	# the crickets ring at 4.5 kHz: count zero crossings inside one pulse
	var cr: PackedFloat32Array = AmbienceSynth._sine_pulse(0.022, 4500.0, 0.3)
	var zc: int = 0
	for i: int in range(1, cr.size()):
		if (cr[i - 1] < 0.0) != (cr[i] < 0.0):
			zc += 1
	_check(absf(float(zc) / 2.0 / 0.022 - 4500.0) < 400.0, "a cricket pulse is a 4.5 kHz sine (%.0f Hz)" % (float(zc) / 2.0 / 0.022))
	_check(AmbienceSynth.samples("no_such").is_empty(), "an unknown cue builds nothing")


func _zones() -> void:
	var idx: Dictionary = RoamAmbience.index_map(MapData.load_default())
	_check((idx["canal"] as Dictionary).size() > 50, "the canal cells come from the map's water (%d)" % (idx["canal"] as Dictionary).size())
	var cases: Array = [[Vector2(0.0, 0.0), "campus"], [Vector2(3568.0, -231.0), "mall"], [Vector2(1707.01, 305.55), "canal"],
		[Vector2(3910.58, -409.06), "residential"], [Vector2(1500.0, 0.0), "road"]]
	for c: Array in cases:
		var z: String = RoamAmbience.zone_at(idx, c[0])
		_check(z == String(c[1]), "zone at %s is %s (%s)" % [str(c[0]), c[1], z])
	for z2: String in RoamAmbience.ZONES:
		_check(float(RoamAmbience.bed_targets(z2, true)["crickets"]) > 0.0, "crickets at night in the %s zone" % z2)
		_check(float(RoamAmbience.bed_targets(z2, false)["crickets"]) == 0.0, "no crickets by day in the %s zone" % z2)
		_check(float(RoamAmbience.bed_targets(z2, false, 0.0, false)["amb_city_day"]) == 0.0, "no city wash without the owner file (%s)" % z2)
	_check(float(RoamAmbience.bed_targets("campus", false)["cicadas"]) == 1.0, "cicadas on campus by day")
	_check(float(RoamAmbience.bed_targets("residential", false)["birds"]) == 1.0, "birds in the residential blocks by day")
	var cn: Dictionary = RoamAmbience.bed_targets("canal", true)
	_check(float(cn["water"]) > 0.0 and float(cn["frogs"]) > 0.0, "water and frogs by the canal")
	_check(float(RoamAmbience.bed_targets("road", false, 1.0)["amb_walla"]) == 1.0, "the walla scales with the people nearby")


func _ambience() -> void:
	var roam: Node3D = _mk(FAKE_ROAM) as Node3D
	var tr: Node3D = _mk(FAKE_TRAFFIC) as Node3D
	roam.add_child(tr)
	roam.set("traffic", tr)
	roam.set("md", MapData.load_default())
	world.add_child(roam)
	var a: RoamAmbience = RoamAmbience.attach(roam) as RoamAmbience
	_check(a != null, "attach returns the ambience")
	roam.add_child(a)
	await process_frame
	(a.get_node("Tick") as Timer).stop()
	_check(a.adopt(true) and a._streams.size() == AmbienceSynth.BEDS.size() + AmbienceSynth.SHOTS.size() and a._streams.has("gecko"), "the beds and the jokes' one-shots come from the worker (%d)" % a._streams.size())
	_check(not a._streams.has("amb_city_day") and not a._streams.has("amb_walla"), "no owner layer without the owner's files")
	# campus by day: cicadas fade in
	roam.set("at", Vector3(0.0, 0.0, 0.0))
	for i: int in 10:
		a.tick()
	_check(a.zone == "campus" and "cicadas" in a.playing_layers() and not ("crickets" in a.playing_layers()), "campus by day: cicadas (%s)" % str(a.playing_layers()))
	_check(float(a.gain["cicadas"]) >= 1.0, "the bed fades in over %.0f s" % RoamAmbience.FADE_S)
	# night: crickets fade in, cicadas out
	roam.set("tod_preset", "night")
	a.tick()
	_check(float(a.gain["cicadas"]) > 0.0 and float(a.gain["cicadas"]) < 1.0, "the change of time cross-fades (no cut)")
	for i2: int in 10:
		a.tick()
	_check("crickets" in a.playing_layers() and not ("cicadas" in a.playing_layers()), "campus at night: crickets (%s)" % str(a.playing_layers()))
	# a layer at level 0 stays off
	RoamAmbience.levels["crickets"] = 0.0
	a.tick()
	_check(not ("crickets" in a.playing_layers()), "a layer with level 0 is off")
	RoamAmbience.levels = RoamAmbience.LEVELS_DEFAULT.duplicate()
	a.tick()
	# by the canal at night
	roam.set("at", Vector3(1707.01, 0.0, 305.55))
	for i3: int in 10:
		a.tick()
	_check("water" in a.playing_layers() and "frogs" in a.playing_layers(), "the canal at night: water and frogs (%s)" % str(a.playing_layers()))
	# mission: ducked 10 dB
	var db0: float = (a.beds["crickets"] as AudioStreamPlayer).volume_db
	roam.set("mission", true)
	a.tick()
	var db1: float = (a.beds["crickets"] as AudioStreamPlayer).volume_db
	_check(absf(db1 - (db0 + RoamAmbience.MISSION_DUCK_DB)) < 0.01, "a story mission ducks the beds 10 dB (%.1f -> %.1f)" % [db0, db1])
	roam.set("mission", false)
	# traffic: six vehicles, the four nearest get an engine
	roam.set("at", Vector3(1500.0, 0.0, 0.0))
	var cars: Array = []
	for k: int in 7:
		var c: Object = _mk(FAKE_CAR)
		var b := Node3D.new()
		b.name = "Car%d" % k
		tr.add_child(b)
		var d: float = 4.0 + 6.0 * float(k) if k < 6 else 70.0
		b.global_position = Vector3(1500.0 + d, 0.0, 0.0)
		c.set("body", b)
		c.set("idx", k)
		c.set("pos", Vector2(1500.0 + d, 0.0))
		c.set("kind", 2 if k == 1 else 0)
		c.set("speed", 8.0)
		cars.append(c)
	tr.set("vehicles", cars)
	a.tick()
	_check(a.traffic_playing() == RoamAmbience.TRAFFIC_EMITTERS, "four engines play (%d)" % a.traffic_playing())
	var on: Array[String] = []
	for e: AudioStreamPlayer3D in a.emitters:
		on.append(String(e.get_parent().name))
	on.sort()
	_check(on == ["Car0", "Car1", "Car2", "Car3"], "the engines ride the four nearest vehicles (%s)" % str(on))
	var bike_p: float = 0.0
	var bus_p: float = 0.0
	for e2: AudioStreamPlayer3D in a.emitters:
		if e2.get_parent().name == "Car0":
			bike_p = e2.pitch_scale
		elif e2.get_parent().name == "Car1":
			bus_p = e2.pitch_scale
		_check(absf(e2.volume_db - RoamAmbience.TRAFFIC_DB) < 0.01 and is_equal_approx(e2.max_distance, RoamAmbience.TRAFFIC_RANGE_M),
			"an engine plays at %.0f dB over %.0f m" % [RoamAmbience.TRAFFIC_DB, RoamAmbience.TRAFFIC_RANGE_M])
	_check(absf(bus_p - bike_p * 0.5) < 0.01, "a bus sounds an octave below a motorbike (%.2f vs %.2f)" % [bus_p, bike_p])
	cars[0].set("speed", 15.0)
	a.tick()
	var fast: float = 0.0
	for e3: AudioStreamPlayer3D in a.emitters:
		if e3.get_parent().name == "Car0":
			fast = e3.pitch_scale
	_check(fast > bike_p, "the pitch follows the speed (%.2f -> %.2f)" % [bike_p, fast])
	cars[0].set("active", false)
	cars[2].set("halted", true)
	a.tick()
	on.clear()
	for e4: AudioStreamPlayer3D in a.emitters:
		if e4.playing:
			on.append(String(e4.get_parent().name))
	on.sort()
	_check(on == ["Car1", "Car3", "Car4", "Car5"], "a parked or halted vehicle drops its engine for the next nearest (%s)" % str(on))
	# cinematic: everything stops
	roam.set("cine_player", Node.new())
	a.tick()
	_check(a.playing_layers().is_empty() and a.traffic_playing() == 0, "silent in a cinematic (%s, %d engines)" % [str(a.playing_layers()), a.traffic_playing()])
	for e5: AudioStreamPlayer3D in a.emitters:
		_check(e5.get_parent() == a, "the engines come home in a cinematic")
	(roam.get("cine_player") as Node).free()
	roam.set("cine_player", null)
	a.tick()
	_check(a.traffic_playing() == RoamAmbience.TRAFFIC_EMITTERS, "the engines come back after it")
	# the room: only the room tone
	roam.set_meta(&"in_room", true)
	for i4: int in 10:
		a.tick()
	_check(a.playing_layers() == ["room"] and a.traffic_playing() == 0, "inside the room: only the room tone (%s)" % str(a.playing_layers()))
	roam.set_meta(&"in_room", false)
	for i5: int in 10:
		a.tick()
	_check(not ("room" in a.playing_layers()) and "crickets" in a.playing_layers(), "out of the room: the night again")
	print("  tick cost: last %d us, max %d us over %d ticks; %d voices playing" % [a.tick_us_last, a.tick_us_max, a.ticks, RoamAmbience.voices(roam)])
	_check(a.tick_us_max < 3000, "a tick stays cheap (%d us)" % a.tick_us_max)
	_check(RoamAmbience.voices(roam) <= 4 + 3, "the voices stay few (%d)" % RoamAmbience.voices(roam))
	roam.queue_free()
	await process_frame


func _rain() -> void:
	var wet: Dictionary = RoamAmbience.bed_targets("road", true, 0.0, false, true)
	_check(float(wet["rain"]) == 1.0 and is_equal_approx(float(wet["crickets"]), RoamAmbience.RAIN_HUSH), "rain at night: the rain bed over hushed crickets")
	_check(float(RoamAmbience.bed_targets("road", true)["rain"]) == 0.0, "no rain bed on a dry night")
	var roam: Node3D = _mk(FAKE_ROAM) as Node3D
	roam.set("md", MapData.load_default())
	roam.set("tod_preset", "night")
	roam.set("at", Vector3(1500.0, 0.0, 0.0))
	world.add_child(roam)
	var a: RoamAmbience = RoamAmbience.attach(roam) as RoamAmbience
	roam.add_child(a)
	await process_frame
	(a.get_node("Tick") as Timer).stop()
	a.adopt(true)
	var w: AudioStreamWAV = a._streams["rain"]
	_check(w.stereo and w.loop_end == int(w.get_length() * w.mix_rate + 0.5), "the rain is one stereo loop (%.2f s)" % w.get_length())
	for i: int in 10:
		a.tick()
	_check(a._rain == null and not a.raining and not ("rain" in a.playing_layers()), "without RainNight.gd: silent (%s)" % str(a.playing_layers()))
	# a real file, because RainNight is read by its path
	var path: String = TmpUser.file("fake_rain.gd")
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	f.store_string("extends RefCounted\nstatic var wet := false\nstatic func raining() -> bool:\n\treturn wet\n")
	f.close()
	a._rain = RoamAmbience.rain_source(path)
	if _check(a._rain != null, "a script with a static raining() is taken"):
		a.tick()
		_check(not a.raining and not ("rain" in a.playing_layers()), "a dry night: silent")
		a._rain.set("wet", true)
		a.tick()
		_check(a.raining and float(a.gain["rain"]) > 0.0 and float(a.gain["rain"]) < 1.0, "the rain fades in")
		for i2: int in 10:
			a.tick()
		_check("rain" in a.playing_layers() and float(a.gain["rain"]) >= 1.0 and is_equal_approx(float(a.gain["crickets"]), RoamAmbience.RAIN_HUSH), "it rains over quiet crickets (%s)" % str(a.playing_layers()))
		roam.set_meta(&"in_room", true)
		for i3: int in 10:
			a.tick()
		_check(is_equal_approx(float(a.gain["rain"]), RoamAmbience.RAIN_INDOORS) and "room" in a.playing_layers() and not ("crickets" in a.playing_layers()), "inside the room: faint, through the wall")
		roam.set_meta(&"in_room", false)
		a._rain.set("wet", false)
		for i4: int in 10:
			a.tick()
		_check(not ("rain" in a.playing_layers()) and is_equal_approx(float(a.gain["crickets"]), 1.0), "it stops: the crickets are back")
	_check(RoamAmbience.rain_source("res://scripts/audio/SfxVary.gd") == null, "a script without raining() is not taken")
	roam.queue_free()
	await process_frame
