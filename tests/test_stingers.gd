# File: res://tests/test_stingers.gd
# Headless test of the stingers (Wave 8 stream sound, spec 15.4): the synthesized cues (short, the pea whistle's two
# 2.9 kHz blasts), RoamStingers on a fake roam (stars up a step per star and down, cleared, busted cutting the music while
# the tree is paused, the officer whistle once per officer per 6 s, two sirens at most on the nearest riding police bikes
# and off at police_arrived and in a cinematic, the horn once per 3 s only when RoamTraffic has `blocked`, the wheels with
# a tick per segment, the phone, the Progress bus), Officer.spotted on false -> true only, the StoryFail trombone and duck,
# the StoryChoice heartbeat bed and confirm, the softer scares, and the cost of the 4 Hz siren check.
# Run:  bash tools/gdtest.sh tests/test_stingers.gd
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")
const FAKE_ROAM: String = "extends Node3D\nvar player = null\nvar wanted = null\nvar traffic = null\nvar weapon_wheel = null\nvar emote_wheel = null\nvar story_roam = null\nvar mounted := false\nvar cine_player = null\nvar music_calls := 0\nfunc roam_music():\n\tmusic_calls += 1\n"
const FAKE_WANTED: String = "extends Node\nsignal stars_changed(stars: int)\nsignal cleared\nsignal busted(catcher: String)\nsignal service_started(on_campus: bool)\nvar stars: int = 0\nvar busts: int = 0\n"
const FAKE_TRAFFIC: String = "extends Node3D\nsignal police_arrived(idx: int, at: Vector3)\nsignal blocked(index: int, secs: float)\nvar vehicles: Array = []\n"
const FAKE_TRAFFIC_OLD: String = "extends Node3D\nsignal police_arrived(idx: int, at: Vector3)\nvar vehicles: Array = []\n"
const FAKE_CAR: String = "extends RefCounted\nvar body: Node3D\nvar active := true\nvar police := true\nvar police_state := \"ride\"\n"
const FAKE_PHONE: String = "extends Node\nsignal opened_changed(open: bool)\nsignal text_received(from: String, text: String)\n"

var fails: Array[String] = []
var world: Node3D
var fx: Node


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
	print("== test_stingers")
	await process_frame
	fx = root.get_node_or_null("GameFX")
	WeaponAudio.sfx_dir = TmpUser.dir("sfx_none") + "/"
	StoryAudio.sfx_dir = WeaponAudio.sfx_dir
	world = Node3D.new()
	root.add_child(world)
	_cues()
	_officer_signal()
	await _roam()
	await _story_fail()
	await _story_choice()
	world.queue_free()
	await process_frame
	WeaponAudio.sfx_dir = WeaponAudio.SFX_DIR
	StoryAudio.sfx_dir = "user://sfx/"
	TmpUser.cleanup()
	if fails.is_empty():
		print("SUCCESS test_stingers")
		quit(0)
	else:
		print("FAILED test_stingers: %d" % fails.size())
		quit(1)


func _cues() -> void:
	var t0: int = Time.get_ticks_usec()
	StingerAudio.wait_warm()
	print("  cues built in %.1f ms (worker)" % ((Time.get_ticks_usec() - t0) / 1000.0))
	for c: String in StingerAudio.CUES:
		var st: AudioStream = StingerAudio.stream(c)
		_check(st is AudioStreamWAV and st.get_length() > 0.01 and st.get_length() < 0.6, "%s is a short synthesized cue (%.2f s)" % [c, st.get_length() if st else 0.0])
	var w: PackedFloat32Array = StingerAudio.synth_samples("whistle")
	var sr: int = StingerAudio.cue_rate("whistle")   # Wave 11: 44.1 kHz
	var e1: float = _energy(w, 0.02, 0.16, sr)
	var gap: float = _energy(w, 0.19, 0.25, sr)
	var e2: float = _energy(w, 0.28, 0.42, sr)
	_check(e1 > 0.05 and e2 > 0.05 and gap < e1 * 0.01, "the whistle is two blasts (%.3f, gap %.4f, %.3f)" % [e1, gap, e2])
	var zc: int = 0
	var a: int = int(0.02 * sr)
	var b: int = int(0.16 * sr)
	for i: int in range(a + 1, b):
		if (w[i - 1] < 0.0) != (w[i] < 0.0):
			zc += 1
	var hz: float = zc / 2.0 / 0.14
	_check(absf(hz - 2900.0) < 250.0, "the whistle sits at 2.9 kHz (%.0f Hz)" % hz)
	for c2: String in StingerAudio.STORY_CUES:
		_check(StoryAudio.is_cue(c2), "%s is a StoryAudio cue" % c2)
	# softer scares
	if fx != null:
		var was: bool = bool(fx.get("reduce_scares"))
		fx.set("reduce_scares", true)
		_check(StingerAudio.scare_db("whistle") == -6.0 and StingerAudio.scare_db("alarm_siren") == -6.0 and StingerAudio.scare_db("heartbeat") == -6.0, "Giảm hù dọa softens the whistle, the siren and the heartbeat by 6 dB")
		_check(StingerAudio.scare_db("wheel_tick") == 0.0 and StingerAudio.scare_db("star_up") == 0.0, "a UI tick is not a scare")
		fx.set("reduce_scares", false)
		_check(StingerAudio.scare_db("whistle") == 0.0, "full level without Giảm hù dọa")
		fx.set("reduce_scares", was)


func _energy(x: PackedFloat32Array, t0: float, t1: float, sr: int = StingerAudio.SR) -> float:
	var s: float = 0.0
	var n: int = 0
	for i: int in range(int(t0 * sr), mini(int(t1 * sr), x.size())):
		s += x[i] * x[i]
		n += 1
	return s / maxf(1.0, float(n))


func _officer_signal() -> void:
	var o := Officer.new()
	var n: Array[int] = [0]
	o.spotted.connect(func(_x: Officer) -> void: n[0] += 1)
	o.sees_player = true
	o.sees_player = true
	_check(n[0] == 1 and o.sees_player, "Officer.spotted fires once on false -> true (%d)" % n[0])
	o.sees_player = false
	o.sees_player = true
	_check(n[0] == 2, "and again after losing him (%d)" % n[0])
	o.free()


func _cars(tr: Node3D, at: Array) -> Array:
	var out: Array = []
	for x: float in at:
		var c: Object = _mk(FAKE_CAR)
		var b := Node3D.new()
		tr.add_child(b)
		b.global_position = Vector3(x, 0.0, 0.0)
		c.set("body", b)
		out.append(c)
	return out


func _roam() -> void:
	var r: Node3D = _mk(FAKE_ROAM)
	world.add_child(r)
	var pl := Node3D.new()
	world.add_child(pl)
	r.set("player", pl)
	var wanted: Node = _mk(FAKE_WANTED)
	world.add_child(wanted)
	r.set("wanted", wanted)
	var tr: Node3D = _mk(FAKE_TRAFFIC)
	world.add_child(tr)
	r.set("traffic", tr)
	var cars: Array = _cars(tr, [30.0, 10.0, 60.0, 5.0])
	cars[3].set("police_state", "parked")
	tr.set("vehicles", cars)
	var n: Node = RoamExtras.attach_one(r, "res://scripts/audio/RoamStingers.gd")
	_check(RoamExtras.PATHS.has("res://scripts/audio/RoamStingers.gd") and n is RoamStingers, "RoamExtras attaches RoamStingers")
	if not (n is RoamStingers):
		return
	var s: RoamStingers = n
	s.test_now_ms = 100000
	# stars
	StingerAudio.played.clear()
	for st: int in [1, 2, 3]:
		wanted.set("stars", st)
		wanted.emit_signal("stars_changed", st)
	_check(StingerAudio.played == ["star_up", "star_up", "star_up"], "a blip per star gained (%s)" % str(StingerAudio.played))
	_check(is_equal_approx(s._sfx[(s._sfx_next + 1) % 2].pitch_scale, pow(RoamStingers.SEMI, 4.0)), "the third star is two steps higher than the second (%.3f)" % s._sfx[(s._sfx_next + 1) % 2].pitch_scale)
	wanted.emit_signal("stars_changed", 2)
	_check(StingerAudio.played.back() == "star_down", "a falling blip when a star drops")
	wanted.emit_signal("stars_changed", 0)
	wanted.emit_signal("cleared")
	_check(StingerAudio.played.slice(-2) == ["star_down", "success"], "cleared: the falling blip and success (%s)" % str(StingerAudio.played.slice(-3)))
	# officer whistle
	var o1 := Node3D.new()
	var o2 := Node3D.new()
	world.add_child(o1)
	world.add_child(o2)
	StingerAudio.played.clear()
	s._on_spotted(o1)
	s._on_spotted(o1)
	s.test_now_ms += 5000
	s._on_spotted(o1)
	s._on_spotted(o2)
	_check(StingerAudio.played.count("whistle") == 2 and s.whistles == 2, "one whistle per officer per 6 s (%d)" % StingerAudio.played.count("whistle"))
	s.test_now_ms += 1100
	s._on_spotted(o1)
	_check(StingerAudio.played.count("whistle") == 3, "the same officer whistles again after 6 s")
	# sirens
	s._poll_sirens()
	_check(s.sirens_playing() == 2, "two sirens at most (%d)" % s.sirens_playing())
	_check(s.sirens.size() == 2 and s.sirens[0].get_parent() == cars[1].body and s.sirens[1].get_parent() == cars[0].body,
		"the sirens ride on the two nearest riding bikes (not the parked one)")
	_check(is_equal_approx(s.sirens[0].pitch_scale, RoamStingers.SIREN_PITCH), "the siren is alarm_siren pitched up")
	tr.emit_signal("police_arrived", 1, Vector3.ZERO)
	_check(s.sirens_playing() == 1, "off when the rider gets off (%d)" % s.sirens_playing())
	cars[1].set("police_state", "parked")
	s._poll_sirens()
	_check(s.sirens_playing() == 2 and 2 in s.siren_on, "the next riding bike takes the free siren (%s)" % str(s.siren_on))
	r.set("cine_player", Node.new())
	s._poll_sirens()
	_check(s.sirens_playing() == 0, "no siren in a cinematic")
	StingerAudio.played.clear()
	wanted.emit_signal("stars_changed", 1)
	_check(StingerAudio.played.is_empty(), "every stinger is silent in a cinematic")
	(r.get("cine_player") as Node).free()
	r.set("cine_player", null)
	s._poll_sirens()
	# horn
	StingerAudio.played.clear()
	tr.emit_signal("blocked", 0, 2.0)
	tr.emit_signal("blocked", 2, 2.0)
	_check(s.horns == 1 and StingerAudio.played == ["horn"], "the horn on blocked, once per 3 s (%d)" % s.horns)
	s.test_now_ms += 3100
	tr.emit_signal("blocked", 2, 2.0)
	_check(s.horns == 2, "and again after 3 s")
	var pitch: float = s._p3[(s._p3_next + 2) % 3].pitch_scale
	_check(pitch >= 0.85 and pitch <= 1.2, "the horn at a random pitch (%.2f)" % pitch)
	var r2: Node3D = _mk(FAKE_ROAM)
	var tr2: Node3D = _mk(FAKE_TRAFFIC_OLD)
	world.add_child(tr2)
	r2.set("traffic", tr2)
	var s2 := RoamStingers.new()
	s2.roam = r2
	world.add_child(r2)
	r2.add_child(s2)
	_check(not tr2.has_signal("blocked") and tr2.is_connected("police_arrived", s2._on_police_arrived), "a RoamTraffic without `blocked` hooks the rest")
	r2.free()   # with s2: one RoamStingers listens from here on
	# busted while paused
	s._poll_sirens()
	StingerAudio.played.clear()
	paused = true
	wanted.set("busts", 1)
	wanted.emit_signal("busted", "guard")
	_check(StingerAudio.played.slice(0, 2) == ["toang_sting", "record_scratch"] and s.sirens_playing() == 0, "busted: the stamp slam, the scratch, the sirens off (%s)" % str(StingerAudio.played))
	_check(s._sfx[0].can_process() and s._ui[0].can_process(), "the stinger players run while the tree is paused")
	paused = false
	# the busted cinematic did not start: community service starts with the bed still cut -> roam music comes back
	var gmd: Variant = fx.get("music") if fx != null else null
	if gmd is MusicDirector:
		wanted.emit_signal("service_started", true)
		_check(int(r.get("music_calls")) == 1, "the roam music comes back when the service starts with the bed cut")
		(gmd as MusicDirector).target_gain = 1.0   # the cinematic's path: the roam music is already playing
		wanted.emit_signal("service_started", true)
		(gmd as MusicDirector).target_gain = 0.0
		_check(int(r.get("music_calls")) == 1, "a playing bed is left alone")
	StingerAudio.played.clear()
	wanted.emit_signal("stars_changed", 0)
	wanted.emit_signal("cleared")
	_check(not StingerAudio.played.has("success"), "the clear at the end of community service plays no success jingle (%s)" % str(StingerAudio.played))
	wanted.set("stars", 1)
	wanted.emit_signal("stars_changed", 1)
	wanted.emit_signal("stars_changed", 0)
	StingerAudio.played.clear()
	wanted.emit_signal("cleared")
	_check(StingerAudio.played.has("success"), "a later real escape still plays success")
	# wheels: one found on the roam, one built later (node_added)
	var w1 := WeaponWheel.new()
	w1.manual = true
	world.add_child(w1)
	await process_frame
	StingerAudio.played.clear()
	w1.open()
	_check(StingerAudio.played == ["wheel_open"], "the wheel opens with a soft whoosh (%s)" % str(StingerAudio.played))
	w1.highlight = 3
	s._process(0.016)
	_check(StingerAudio.played.back() == "wheel_tick" and is_equal_approx(s._ui[(s._ui_next + 2) % 3].pitch_scale, pow(RoamStingers.SEMI, 3.0)), "a tick per segment, pitched by segment")
	var nt: int = StingerAudio.played.count("wheel_tick")
	s._process(0.016)
	_check(StingerAudio.played.count("wheel_tick") == nt, "no tick while the segment stays")
	w1.close(false)
	_check(StingerAudio.played.back() == "wheel_close" and not s.is_processing(), "the wheel closes softly and the segment watch stops")
	w1.cycled.emit(1)
	_check(StingerAudio.played.back() == "wheel_tick", "scrolling the weapons ticks")
	w1.open()
	_check(s.is_processing(), "an open wheel is watched")
	w1.free()   # freed while open: it never sends closed
	s._process(0.016)
	_check(not s.is_processing() and s._open_wheels.is_empty(), "a freed open wheel stops the per-frame watch")
	Engine.time_scale = 1.0
	# phone
	var ph: Node = _mk(FAKE_PHONE)
	world.add_child(ph)
	s.hook_phone(ph)
	StingerAudio.played.clear()
	ph.emit_signal("opened_changed", true)
	ph.emit_signal("text_received", "Phúc", "ê")
	ph.emit_signal("opened_changed", false)
	_check(StingerAudio.played == ["phone_open", "phone_text", "phone_close"], "the phone opens, a message, closes (%s)" % str(StingerAudio.played))
	# Progress bus
	var bus: Node = Progress.bus()
	await process_frame
	StingerAudio.played.clear()
	bus.emit_signal("marked", "prank", "p1")
	bus.emit_signal("marked", "card", "c1")
	bus.emit_signal("marked", "milestone", "m1")
	bus.emit_signal("leveled", "class.vovinam", 2)
	bus.emit_signal("leveled", "ally.linh", 2)
	bus.emit_signal("earned", 10, "test")
	_check(StingerAudio.played == ["stamp", "card_flip", "drum", "cash"], "prank stamp, card flip, class drum, cash (%s)" % str(StingerAudio.played))
	# cost of the 4 Hz siren check with a full street
	var many: Array = _cars(tr, range(40).map(func(i: int) -> float: return 100.0 + i * 7.0))
	for c: Object in many:
		c.set("police", false)
	(tr.get("vehicles") as Array).append_array(many)
	var t0: int = Time.get_ticks_usec()
	for i2: int in 200:
		s._poll_sirens()
	var us: float = float(Time.get_ticks_usec() - t0) / 200.0
	print("  siren check: %.1f us at 4 Hz over %d vehicles" % [us, (tr.get("vehicles") as Array).size()])
	_check(us < 400.0, "the 4 Hz siren check stays cheap (%.1f us)" % us)
	s.queue_free()
	await process_frame


func _story_fail() -> void:
	var f := StoryFail.new()
	root.add_child(f)
	await process_frame
	var shown: Array[String] = []
	f.fail_shown.connect(func(t: String) -> void: shown.append(t))
	StingerAudio.played.clear()
	f.show_fail("TOANG!", "test")
	_check(shown == ["TOANG!"], "StoryFail emits fail_shown")
	_check(StingerAudio.played.has("sad_trombone"), "the fail card plays sad_trombone")
	var md: Variant = fx.get("music") if fx != null else null
	if md is MusicDirector:
		var req: Array = (md as MusicDirector).duck_requests.get(StoryFail.DUCK_KEY, [])
		_check(req.size() == 3 and float(req[0]) == StoryFail.FAIL_DUCK_DB, "the music is ducked while the card shows (MusicDirector.duck_request)")
	f.press_leave()
	if md is MusicDirector:
		var req2: Array = (md as MusicDirector).duck_requests.get(StoryFail.DUCK_KEY, [0.0])
		_check(float(req2[0]) == 0.0, "the duck is released when the card closes")
	f.queue_free()
	await process_frame


func _story_choice() -> void:
	var def: Dictionary = {"id": "t", "prompt": "?", "options": [{"key": "a", "label": "A"}, {"key": "b", "label": "B"}], "honest": "a", "record": false}
	StingerAudio.played.clear()
	var c: StoryChoice = StoryChoice.open(root, def, true)
	var bed: AudioStreamPlayer = null
	for i: int in 60:   # the bed starts once its cue is built (never synthesized on the main thread)
		bed = c.get_node_or_null("Stinger_heartbeat") as AudioStreamPlayer
		if bed != null:
			break
		await process_frame
	_check(bed != null and bed.playing and StingerAudio.played.has("heartbeat"), "a heartbeat bed plays while the choice is open")
	_check(c.has_signal("choice_opened"), "StoryChoice has choice_opened")
	var got: Array[String] = []
	c.chosen.connect(func(k: String, _t: bool) -> void: got.append(k))
	c.step(1.0 / 60.0)
	c.pick(1)
	c.step(1.0)
	_check(got == ["b"] and StingerAudio.played.back() == "choice_confirm", "the pick plays the heavy confirm (%s)" % str(StingerAudio.played))
	await process_frame
	await process_frame
	paused = false
