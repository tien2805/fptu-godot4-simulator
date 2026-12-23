# File: res://tests/test_mix_bus.gd
# Headless test of MixBus (Wave 11 stream sound3, spec 15.8): the two effects sit on their buses, off while unused; slow
# motion is seen only after 0.25 real seconds (a hitstop never counts), slides World's low-pass to 1.2 kHz and back and
# starts gameplay cues at 0.8 pitch; the room reverb follows an interior scene in and out of the tree (two at once too),
# and the four interiors ask for it; focus_muffle keeps one owner's muffle when another lets go; the pause menu muffles the
# music, and the muffle lets go by itself when the tree runs again without resume_game.
# Run:  bash tools/gdtest.sh tests/test_mix_bus.gd
extends SceneTree

const INTERIORS: Array[String] = ["res://scripts/horror/NightBuilding.gd", "res://scripts/story/StoryBasement.gd",
	"res://scripts/story/StoryTower.gd", "res://scripts/Stage5_Canteen.gd"]

var fails: Array[String] = []
var fx: Node
var mb: MixBus
var holder: Node   # the test's own nodes hang here (GameFX resets itself for every child of the root)


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  FAIL ", msg)
	return ok


func _initialize() -> void:
	print("== test_mix_bus")
	holder = Node.new()
	root.add_child(holder)
	await process_frame
	fx = root.get_node_or_null(^"GameFX")
	mb = fx.get_node_or_null(^"MixBus") as MixBus if fx != null else null
	if _check(mb != null and fx.get("music") is MusicDirector, "GameFX made its MixBus and MusicDirector"):
		_layout()
		await _timer()
		_slow()
		_pitch()
		_rooms()
		_muffle_owners()
		await _pause()
	Engine.time_scale = 1.0
	paused = false
	if fails.is_empty():
		print("SUCCESS test_mix_bus")
		quit(0)
	else:
		print("FAILED test_mix_bus: %d" % fails.size())
		quit(1)


## [effect, enabled] of the first `cls` on bus `b`.
func _fx(b: String, cls: String) -> Array:
	var i: int = AudioServer.get_bus_index(b)
	for k: int in AudioServer.get_bus_effect_count(i):
		if AudioServer.get_bus_effect(i, k).is_class(cls):
			return [AudioServer.get_bus_effect(i, k), AudioServer.is_bus_effect_enabled(i, k), k]
	return [null, false, -1]


func _layout() -> void:
	var lp: Array = _fx("World", "AudioEffectLowPassFilter")
	var lim: Array = _fx("World", "AudioEffectHardLimiter")
	_check(lp[0] != null and not lp[1] and int(lp[2]) < int(lim[2]), "World: the low-pass sits before the limiter, off while time runs normally")
	_check(lim[1], "World's limiter stays on")
	var rv: Array = _fx("SFX", "AudioEffectReverb")
	_check(rv[0] != null and not rv[1], "SFX: a reverb, off outdoors")
	if rv[0] != null:
		var r: AudioEffectReverb = rv[0]
		_check(is_equal_approx(r.wet, 0.15) and is_equal_approx(r.dry, 1.0) and r.room_size < 0.5, "a small room, 15 %% wet (%.2f, size %.2f)" % [r.wet, r.room_size])
	for b: String in ["Voice", "World"]:
		_check(AudioServer.get_bus_send(AudioServer.get_bus_index(b)) == &"SFX", "%s reaches the reverb through SFX" % b)
	_check(_fx("MusicBed", "AudioEffectReverb")[0] == null and _fx("UI", "AudioEffectReverb")[0] == null, "music and UI stay dry")
	var n: int = AudioServer.get_bus_effect_count(AudioServer.get_bus_index("World")) + AudioServer.get_bus_effect_count(AudioServer.get_bus_index("SFX"))
	_check(MixBus.ensure(fx) == mb, "ensure makes one MixBus")
	_check(AudioServer.get_bus_effect_count(AudioServer.get_bus_index("World")) + AudioServer.get_bus_effect_count(AudioServer.get_bus_index("SFX")) == n, "and adds no effect twice")


## The real thing once: the 10 Hz timer runs in real time while the game is slowed.
func _timer() -> void:
	Engine.time_scale = 0.3
	var t0: int = Time.get_ticks_msec()
	while not MixBus.slow and Time.get_ticks_msec() - t0 < 3000:
		await process_frame
	var took: int = Time.get_ticks_msec() - t0
	_check(MixBus.slow and took >= 240 and took < 1500, "at 0.3x the timer sees slow motion in real time (%d ms)" % took)
	Engine.time_scale = 1.0
	t0 = Time.get_ticks_msec()
	while MixBus.slow and Time.get_ticks_msec() - t0 < 3000:
		await process_frame
	_check(not MixBus.slow and Time.get_ticks_msec() - t0 < 1000, "and its end (%d ms)" % (Time.get_ticks_msec() - t0))
	(mb.get_node("Tick") as Timer).stop()   # from here on the test's own clock
	mb._process(10.0)


func _slow() -> void:
	mb.tick(10000)
	Engine.time_scale = 0.05              # a hitstop of 0.12 s
	mb.tick(10100)
	mb.tick(10200)
	_check(not MixBus.slow, "a hitstop is not slow motion")
	Engine.time_scale = 1.0
	mb.tick(10300)
	Engine.time_scale = 0.05              # the next hit's hitstop: the count starts over
	mb.tick(10400)
	mb.tick(10500)
	_check(not MixBus.slow, "two hitstops in a row are not slow motion either")
	Engine.time_scale = 0.92
	mb.tick(10600)
	mb.tick(11600)
	_check(not MixBus.slow, "0.92x is not slow")
	Engine.time_scale = 0.35
	mb.tick(20000)
	mb.tick(20200)
	_check(not MixBus.slow, "0.20 s of slow motion: not yet")
	mb.tick(20300)
	_check(MixBus.slow, "0.30 s of slow motion: slow")
	var lp: Array = _fx("World", "AudioEffectLowPassFilter")
	_check(lp[1], "the low-pass is switched on")
	mb._process(0.35 * 0.05)              # 0.05 real seconds at 0.35x
	var mid: float = (lp[0] as AudioEffectLowPassFilter).cutoff_hz
	_check(mid < 19000.0 and mid > 1300.0, "it slides (%.0f Hz after 0.05 real s)" % mid)
	mb._process(0.35 * 0.12)
	_check(is_equal_approx((lp[0] as AudioEffectLowPassFilter).cutoff_hz, 1200.0), "to 1.2 kHz (%.0f)" % (lp[0] as AudioEffectLowPassFilter).cutoff_hz)
	_check(not mb.is_processing(), "nothing runs per frame once it is there")
	Engine.time_scale = 0.05              # a hitstop inside the slow motion changes nothing
	mb.tick(20400)
	_check(MixBus.slow, "a hitstop inside slow motion keeps it")


func _pitch() -> void:
	_check(is_equal_approx(MixBus.cue_pitch(), 0.8), "cues start at 0.8 while slow")
	var p := AudioStreamPlayer3D.new()
	SfxVary.reset(5)
	SfxVary.apply(p, "hit_tick")
	_check(is_equal_approx(p.pitch_scale, 0.8), "an unvaried cue plays at 0.8 (%.3f)" % p.pitch_scale)
	SfxVary.apply(p, "horn", 1.3)
	_check(is_equal_approx(p.pitch_scale, 1.04), "on top of the asked pitch (%.3f)" % p.pitch_scale)
	Engine.time_scale = 1.0
	mb.tick(20500)
	_check(not MixBus.slow, "normal time ends it at once")
	SfxVary.apply(p, "hit_tick")
	_check(is_equal_approx(p.pitch_scale, 1.0), "the next cue is back at 1.0")
	p.free()
	mb._process(0.2)
	var lp: Array = _fx("World", "AudioEffectLowPassFilter")
	_check(not lp[1] and (lp[0] as AudioEffectLowPassFilter).cutoff_hz > 19000.0, "the low-pass opens and is switched off")


func _rooms() -> void:
	var on: Callable = func() -> bool: return bool(_fx("SFX", "AudioEffectReverb")[1])
	var a := Node3D.new()
	MixBus.room_reverb(a)
	_check(not on.call(), "a scene outside the tree: no reverb")
	holder.add_child(a)
	_check(on.call(), "it enters the tree: the reverb is on")
	MixBus.room_reverb(a)                 # asked twice (a _ready that runs again)
	var b := Node3D.new()
	holder.add_child(b)
	MixBus.room_reverb(b)
	holder.remove_child(a)
	_check(on.call(), "one of two interiors left: still on")
	b.free()
	_check(not on.call() and not MixBus.room_on(), "the last one left: off")
	var sfx: int = AudioServer.get_bus_index("SFX")
	var at: int = int(_fx("SFX", "AudioEffectReverb")[2])
	var n_fx: int = AudioServer.get_bus_effect_count(sfx)
	var old: AudioEffectInstance = AudioServer.get_bus_effect_instance(sfx, at)
	holder.add_child(a)
	_check(on.call(), "a scene that comes back brings it back")
	_check(old != null and AudioServer.get_bus_effect_instance(sfx, at) != old and int(_fx("SFX", "AudioEffectReverb")[2]) == at
		and AudioServer.get_bus_effect_count(sfx) == n_fx, "a new entry gets a fresh reverb at the same place: nothing of the last room rings on")
	var kept: AudioEffectInstance = AudioServer.get_bus_effect_instance(sfx, at)
	var c := Node3D.new()
	holder.add_child(c)
	MixBus.room_reverb(c)
	_check(AudioServer.get_bus_effect_instance(sfx, at) == kept, "a second interior keeps the ringing reverb")
	c.free()
	a.free()
	_check(not on.call(), "freed: off")
	MixBus.room_reverb(null)
	for path: String in INTERIORS:
		var src: String = FileAccess.get_file_as_string(path)
		_check(src.count(".call(\"room_reverb\", self)") == 1, "%s asks for the room reverb" % path.get_file())


func _muffle_owners() -> void:
	var md := MusicDirector.new()
	holder.add_child(md)
	md.process_mode = Node.PROCESS_MODE_DISABLED
	md.focus_muffle(true)                 # bullet time (the old signature)
	md.focus_muffle(true, "pause")
	md.focus_muffle(false)
	_check(md.muffle_target == 1.0, "bullet time ends under the pause menu: still muffled")
	md.focus_muffle(true)
	md.focus_muffle(false, "pause")
	_check(md.muffle_target == 1.0, "the pause menu closes over bullet time: still muffled")
	md.focus_muffle(false, "nobody")
	md.focus_muffle(false)
	_check(md.muffle_target == 0.0, "every owner let go: open")
	md.free()


func _pause() -> void:
	var md: MusicDirector = fx.get("music")
	var sm: Node = root.get_node_or_null(^"StageManager")
	if not _check(sm != null and sm.get("pause_layer") != null, "StageManager has its pause menu"):
		return
	sm.call("pause_game")
	_check(paused and md.muffle_target == 1.0, "the pause menu muffles the music")
	mb.tick(30000)
	_check(md.muffle_target == 1.0, "for as long as it is open")
	md.focus_muffle(true)
	sm.call("resume_game")
	_check(not paused and md.muffle_target == 1.0, "resume lets go of its own muffle only")
	md.focus_muffle(false)
	_check(md.muffle_target == 0.0, "then the music opens")
	sm.call("pause_game")
	(sm.get("pause_layer") as CanvasLayer).visible = false   # what a scene change does
	paused = false
	mb.tick(30100)
	_check(md.muffle_target == 0.0 and not MixBus._paused, "a pause card hidden without resume_game never leaves the muffle on")
	await process_frame
