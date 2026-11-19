# File: res://tests/test_audio_mix.gd
# Headless test of the Wave 8 mix core (stream sound, spec 15.8): the bus layout (Voice and World under SFX, World's own
# limiter, MusicBed under Music with a compressor side-chained to Voice), every gameplay pool on World through
# WeaponAudio.bus(), every music player on MusicBed (the bed, CinePlayer, CineReplay, StoryVideo's clip and video,
# NightMusic), the voices on Voice, the one duck API (duck_request / duck_release faded in real time, the deepest wins,
# on top of GameFX.set_music_duck; the old duck(on) and set_music_duck unchanged), and the bed's tension filter opening
# while the bed itself is silent.
# Run:  bash tools/gdtest.sh tests/test_audio_mix.gd
extends SceneTree

const MUSIC_SITES: Array[String] = ["res://scripts/cine/CinePlayer.gd", "res://scripts/cine/CineReplay.gd",
	"res://scripts/story/StoryVideo.gd", "res://scripts/story/NightMusic.gd"]

var fails: Array[String] = []


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  FAIL ", msg)
	return ok


func _initialize() -> void:
	print("== test_audio_mix")
	await process_frame
	_buses()
	_players()
	var fx: Node = root.get_node_or_null("GameFX")
	if _check(fx != null and fx.get("music") is MusicDirector, "GameFX has its MusicDirector"):
		await _ducks(fx)
	await _filter()
	if fails.is_empty():
		print("SUCCESS test_audio_mix")
		quit(0)
	else:
		print("FAILED test_audio_mix: %d" % fails.size())
		quit(1)


func _send(b: String) -> String:
	var i: int = AudioServer.get_bus_index(b)
	return String(AudioServer.get_bus_send(i)) if i >= 0 else "(none)"


func _effect(b: String, cls: String) -> AudioEffect:
	var i: int = AudioServer.get_bus_index(b)
	if i < 0:
		return null
	for k: int in AudioServer.get_bus_effect_count(i):
		if AudioServer.get_bus_effect(i, k).is_class(cls):
			return AudioServer.get_bus_effect(i, k)
	return null


func _buses() -> void:
	for pair: Array in [["Music", "Master"], ["SFX", "Master"], ["UI", "Master"], ["Voice", "SFX"], ["World", "SFX"], ["MusicBed", "Music"]]:
		_check(_send(pair[0]) == pair[1], "%s sends to %s (got %s)" % [pair[0], pair[1], _send(pair[0])])
	for b: String in ["Voice", "World"]:
		_check(AudioServer.get_bus_index(b) > AudioServer.get_bus_index("SFX"), "%s comes after SFX (a send goes left)" % b)
	var lim: AudioEffect = _effect("World", "AudioEffectHardLimiter")
	_check(lim != null and float(lim.get("ceiling_db")) <= -3.99, "World has its own limiter at -4 dB (%s)" % (str(lim.get("ceiling_db")) if lim else "none"))
	var comp: AudioEffectCompressor = _effect("MusicBed", "AudioEffectCompressor") as AudioEffectCompressor
	_check(comp != null and comp.sidechain == &"Voice" and comp.threshold == MusicDirector.SIDECHAIN_THRESHOLD_DB and comp.ratio == MusicDirector.SIDECHAIN_RATIO,
		"MusicBed has a compressor side-chained to Voice")
	_check(_effect("MusicBed", "AudioEffectLowPassFilter") != null, "MusicBed keeps its low-pass")
	var n: int = AudioServer.get_bus_effect_count(AudioServer.get_bus_index("MusicBed"))
	MusicDirector.ensure_bus()
	MusicDirector.ensure_bus()
	_check(AudioServer.get_bus_effect_count(AudioServer.get_bus_index("MusicBed")) == n, "ensure_bus adds nothing twice")
	_check(WeaponAudio.bus() == &"World", "WeaponAudio.bus() is World (every gameplay pool)")
	_check(MusicDirector.bed_bus() == &"MusicBed", "MusicDirector.bed_bus() is MusicBed")
	var fx: Node = root.get_node_or_null("GameFX")
	if fx:
		var ab: Array = (fx.get_script() as Script).get_script_constant_map().get("AUDIO_BUSES", [])
		_check(ab.has("SFX") and not ab.has("World") and not ab.has("Voice"), "Voice and World follow the SFX slider (no slider of their own)")


func _players() -> void:
	for path: String in MUSIC_SITES:
		var src: String = FileAccess.get_file_as_string(path)
		_check(src.contains("MusicDirector.bed_bus()") and not src.contains("_bus(\"Music\")"), "%s puts its music on MusicBed" % path.get_file())
	var cp: String = FileAccess.get_file_as_string("res://scripts/cine/CinePlayer.gd")
	_check(cp.contains("voice_player.bus = _bus(\"Voice\")"), "CinePlayer's voices on Voice")
	var r := StoryRadio.new()
	_check(r.player.bus == &"Voice", "StoryRadio's default bus is Voice (%s)" % r.player.bus)
	r.free()


func _ducks(fx: Node) -> void:
	var md: MusicDirector = fx.get("music")
	fx.call("set_music_duck", "test_old", 0.0)
	md.duck_request("a", -12.0, 0.4)
	_check(is_equal_approx(md.duck_db("a"), 0.0), "a request starts from 0 dB")
	for i: int in 12:
		md._process(1.0 / 60.0)
	var mid: float = md.duck_db("a")
	_check(mid < -4.0 and mid > -8.0, "it fades in real time (%.1f dB after 0.2 s of 0.4)" % mid)
	_check(is_equal_approx(float(fx.call("music_duck_db")), mid), "the Music bus follows the request (%.1f)" % float(fx.call("music_duck_db")))
	Engine.time_scale = 0.35
	for i2: int in 20:
		md._process(1.0 / 60.0 * 0.35)
	Engine.time_scale = 1.0
	_check(is_equal_approx(md.duck_db("a"), -12.0), "real time: a slowed game still lands the fade (%.1f)" % md.duck_db("a"))
	md.duck_request("b", -6.0, 0.0)
	_check(is_equal_approx(md.duck_db("b"), -6.0), "fade 0 ducks at once")
	_check(is_equal_approx(float(fx.call("music_duck_db")), -12.0), "the deepest request wins")
	fx.call("set_music_duck", "test_old", -20.0)
	_check(is_equal_approx(float(fx.call("music_duck_db")), -20.0), "GameFX.set_music_duck still works on top")
	fx.call("set_music_duck", "test_old", 0.0)
	md.duck_release("a", 0.2)
	for i3: int in 15:
		md._process(1.0 / 60.0)
	_check(not md.duck_requests.has("a") and is_equal_approx(float(fx.call("music_duck_db")), -6.0), "a release fades out and forgets the owner (%.1f)" % float(fx.call("music_duck_db")))
	md.duck_release("b", 0.0)
	md.duck_release("nobody", 0.3)
	_check(md.duck_requests.is_empty() and is_equal_approx(float(fx.call("music_duck_db")), 0.0), "every duck released")
	md.duck(true, 0.0)
	_check(md.duck_gain == 0.0, "the old duck(on) still fades the bed alone")
	md.duck(false, 0.0)
	# StoryFail's duck goes through the faded API
	var f := StoryFail.new()
	root.add_child(f)
	await process_frame
	f.show_fail("TOANG!", "test")
	_check(md.duck_requests.has(StoryFail.DUCK_KEY) and float((md.duck_requests[StoryFail.DUCK_KEY] as Array)[0]) == StoryFail.FAIL_DUCK_DB, "the fail card asks for its duck")
	f.press_leave()
	for i4: int in 60:
		md._process(1.0 / 60.0)
	_check(not md.duck_requests.has(StoryFail.DUCK_KEY) and is_equal_approx(float(fx.call("music_duck_db")), 0.0), "and lets it go when it closes")
	f.queue_free()
	await process_frame
	# per-frame cost of the duck step with three owners
	md.duck_request("x", -3.0, 5.0)
	md.duck_request("y", -6.0, 5.0)
	md.duck_request("z", -9.0, 5.0)
	var t0: int = Time.get_ticks_usec()
	for i5: int in 200:
		md._step_ducks(1.0 / 600.0)
	var us: float = float(Time.get_ticks_usec() - t0) / 200.0
	print("  duck step: %.1f us per frame with three fading owners" % us)
	_check(us < 100.0, "the duck step stays cheap (%.1f us)" % us)
	for k: String in ["x", "y", "z"]:
		md.duck_release(k, 0.0)


func _filter() -> void:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = 22050
	var d := PackedByteArray()
	d.resize(22050 * 2 * 4)
	w.data = d
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = 22050 * 4
	MusicDirector.test_streams = {"stage1_race": w}
	var md := MusicDirector.new()
	root.add_child(md)
	await process_frame
	md.process_mode = Node.PROCESS_MODE_DISABLED
	md.set_tension(0.0)
	md.play("stage1_race", 0.0)
	md._process(0.1)
	_check(md.filter_cutoff() < 5200.0, "a tension slot at tension 0 filters the bed (%.0f Hz)" % md.filter_cutoff())
	md.duck(true, 0.0)
	_check(is_equal_approx(md.filter_cutoff(), MusicDirector.CUTOFF_OPEN), "a ducked bed opens the filter for the other music on MusicBed")
	md.duck(false, 0.0)
	md._process(0.1)
	_check(md.filter_cutoff() < 5200.0, "back when the bed sounds again")
	md.stop(false)
	md._process(0.1)
	_check(is_equal_approx(md.filter_cutoff(), MusicDirector.CUTOFF_OPEN), "a stopped bed leaves the filter open (%.0f Hz)" % md.filter_cutoff())
	md.focus_muffle(true)
	for i: int in 30:
		md._process(1.0 / 60.0)
	_check(is_equal_approx(md.filter_cutoff(), MusicDirector.MUFFLE_CUTOFF), "the bullet-time muffle still works on a silent bed")
	md.free()
	MusicDirector.test_streams = {}
