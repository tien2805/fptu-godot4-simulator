# File: res://tests/test_audio_jokes.gd
# Headless test of the audio jokes in the world (Wave 10 stream sound2, spec 15.7):
#   - Megaphone, the contract other streams use: attach(parent, cry) -> Megaphone under the parent, say(text), the "Loa"
#     bus (band-pass 500 to 3 000 Hz with drive), one blip per word, the cry repeated after GAP_S, a say() line first,
#     silent (and its text hidden) while the roam above it plays a cinematic or a story mission;
# Never reads or writes the owner's user:// files (owner files are looked up in empty temp folders).
# Run:  bash tools/gdtest.sh tests/test_audio_jokes.gd
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")
const FAKE_ROAM: String = "extends Node3D\nvar cine_player = null\nvar mission := false\nfunc story_mission_active() -> bool:\n\treturn mission\n"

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
	print("== test_audio_jokes")
	await process_frame
	WeaponAudio.sfx_dir = TmpUser.dir("sfx_none")
	StoryAudio.sfx_dir = WeaponAudio.sfx_dir
	world = Node3D.new()
	root.add_child(world)
	await _megaphone()
	world.queue_free()
	await process_frame
	WeaponAudio.sfx_dir = WeaponAudio.SFX_DIR
	StoryAudio.sfx_dir = "user://sfx/"
	TmpUser.cleanup()
	if fails.is_empty():
		print("SUCCESS test_audio_jokes")
		quit(0)
	else:
		print("FAILED test_audio_jokes: %d" % fails.size())
		quit(1)


func _wait(secs: float) -> void:
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(secs * 1000.0):
		await process_frame


# ---------------------------------------------------------------------------
# Megaphone
# ---------------------------------------------------------------------------
func _megaphone() -> void:
	var roam: Node3D = _mk(FAKE_ROAM) as Node3D
	world.add_child(roam)
	var cart := Node3D.new()
	roam.add_child(cart)
	DialogueVoice.warm([Megaphone.VOICE])
	while not DialogueVoice.is_built(Megaphone.VOICE):   # (finish_all trips over its own waited task ids)
		await process_frame
	var cry: String = "Bánh mì Sài Gòn đặc biệt thơm bơ"
	var m: Megaphone = Megaphone.attach(cart, cry)
	_check(m != null and m.get_parent() == cart and m.cry == cry, "attach(parent, cry) puts a Megaphone under the parent")
	await process_frame
	_check(m.player is AudioStreamPlayer3D and m.player.bus == &"Loa", "it speaks in 3D on the Loa bus")
	var idx: int = AudioServer.get_bus_index("Loa")
	var hp: float = 0.0
	var lp: float = 0.0
	var drive: bool = false
	for i: int in AudioServer.get_bus_effect_count(idx):
		var e: AudioEffect = AudioServer.get_bus_effect(idx, i)
		if e is AudioEffectHighPassFilter:
			hp = (e as AudioEffectHighPassFilter).cutoff_hz
		elif e is AudioEffectLowPassFilter:
			lp = (e as AudioEffectLowPassFilter).cutoff_hz
		elif e is AudioEffectDistortion:
			drive = true
	_check(idx >= 0 and is_equal_approx(hp, 500.0) and is_equal_approx(lp, 3000.0) and drive, "the Loa bus is band-passed 500 to 3 000 Hz with drive")
	_check(AudioServer.get_bus_send(idx) == WeaponAudio.bus(), "the Loa bus sends to the World bus")
	# the cry: one blip per word, then a gap, then the cry again
	var nw: int = DialogueVoice.new_words(cry, 0, cry.length()).size()
	await _wait(0.2 + Megaphone.WORD_S * 1.5 * float(nw) + 0.6)
	_check(m.lines_done >= 1 and m.words_spoken >= nw, "the cry is spoken word by word (%d words, %d blips)" % [nw, m.words_spoken])
	_check(not m.speaking() or m.lines_done >= 1, "a gap after the cry")
	var done0: int = m.lines_done
	await _wait(Megaphone.GAP_S + Megaphone.WORD_S * 1.5 * float(nw) + 0.6)
	_check(m.lines_done > done0, "the cry repeats after the %.0f s gap" % Megaphone.GAP_S)
	# say(): a one-off line first, shown over the emitter
	m.say("Bánh mì đây bánh mì nóng giòn thơm phức đây")
	await _wait(0.15)
	_check(m.line.begins_with("Bánh mì đây") and m.label.visible and m.label.text == m.line, "say() speaks its line at once, the text over the emitter")
	# silent in a cinematic: no blips, the text hidden
	roam.set("cine_player", Node.new())
	await _wait(0.4)
	var w0: int = m.words_spoken
	await _wait(0.8)
	_check(m.words_spoken == w0 and not m.label.visible, "silent while the roam plays a cinematic")
	(roam.get("cine_player") as Node).free()
	roam.set("cine_player", null)
	roam.set("mission", true)
	await _wait(0.4)
	var w1: int = m.words_spoken
	await _wait(0.8)
	_check(m.words_spoken == w1, "silent during a story mission")
	roam.set("mission", false)
	m.crying = false
	await _wait(Megaphone.GAP_S + 1.5)
	var w2: int = m.words_spoken
	await _wait(1.0)
	_check(m.words_spoken == w2, "crying = false: quiet between say() lines")
	var orphan: Megaphone = Megaphone.attach(null, "x")
	_check(orphan != null and orphan.get_parent() == null, "attach(null, cry) returns a free emitter")
	orphan.free()
	roam.queue_free()
	await process_frame
