# File: res://tests/test_audio_jokes.gd
# Headless test of the audio jokes in the world (Wave 10 stream sound2, spec 15.7):
#   - Megaphone, the contract other streams use: attach(parent, cry) -> Megaphone under the parent, say(text), the "Loa"
#     bus (band-pass 500 to 3 000 Hz with drive), one blip per word, the cry repeated after GAP_S, a say() line first,
#     silent (and its text hidden) while the roam above it plays a cinematic or a story mission;
#   - AudioJokes (driven tick by tick on a fake RoamAmbience, a fake roam and a fake clock): the karaoke at the trà đá
#     stall (speaker and stools inside 3 m, night only, silent without the owner's file, the Karaoke echo bus, the blip
#     singer only over the song, the squeal), [E] "Đá loa" (refused under mayhem_blocked, the scratch and the trombone,
#     one star, quiet for KICK_QUIET_S), the vendor megaphone (a vendor walker by day, the longer cry on a honk, dropped
#     far away or at night), the horn's dog (a live dog when one is near, else sometimes a far bark), the school drum on
#     campus, the gecko, the far dog, the rooster at dawn, the neighbour's radio, silence in a cinematic / the room, calm
#     in a mission, the voice cap;
#   - GuardRingtone: attach(guard) once (meta), the shared 40 to 60 s schedule, the ringtone and the "reng reng..." tag
#     on the guard, none from an alerted, knocked-out or beaten guard nor in a cinematic, a ring cut when he is alerted,
#     easy_only, GUARD_RING=0, and the three stealth missions call it.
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
	await _jokes()
	await _ringtone()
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
	roam.set_meta(&"in_room", true)
	await _wait(0.4)
	var w1r: int = m.words_spoken
	await _wait(0.8)
	_check(m.words_spoken == w1r and m.quiet(), "silent in the room (home's in_room meta)")
	roam.remove_meta(&"in_room")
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


# ---------------------------------------------------------------------------
# AudioJokes
# ---------------------------------------------------------------------------
const FAKE_AMB: String = "extends Node3D\nvar roam: Node = null\nvar quiet_cine := false\nvar in_room := false\nvar ducked := false\nvar night := false\nvar zone := \"road\"\nvar test_pos := Vector3.ZERO\nvar _streams: Dictionary = {}\nfunc listener() -> Vector3:\n\treturn test_pos\n"
const FAKE_ROAM2: String = "extends Node3D\nvar cine_player = null\nvar tod_preset := \"noon\"\nvar wanted: Object = null\nvar bike: Node = null\nvar pedestrians: Node = null\nvar blocked := false\nvar hints: Array = []\nfunc story_mission_active() -> bool:\n\treturn false\nfunc mayhem_blocked() -> bool:\n\treturn blocked\nfunc flash_hint(t: String) -> void:\n\thints.append(t)\nfunc free_spot_at(p: Vector3, _y: float) -> Variant:\n\treturn p\n"
const FAKE_WANTED: String = "extends Node\nvar heat := 0.0\nvar state := \"free\"\nvar calls: Array = []\nfunc add_heat(a: float, _at: Vector3 = Vector3.ZERO, c: String = \"\") -> void:\n\tcalls.append([a, c])\n\theat += a\n"
const FAKE_PEDS: String = "extends Node\nvar list: Array = []\nfunc pedestrians() -> Array:\n\treturn list\n"
const FAKE_PED: String = "extends Node3D\nvar identity: Dictionary = {}\n"
const FAKE_BIKE: String = "extends Node3D\nvar horn_player: AudioStreamPlayer3D = null\n"

var j: AudioJokes
var amb: Node3D
var roam2: Node3D
var now_ms: int = 1000
var tick_us_max: int = 0
var tick_us_sum: int = 0
var tick_n: int = 0


func _loop_wav(secs: float, hz: float) -> AudioStreamWAV:
	var w: AudioStreamWAV = CineAudio._to_wav(CineAudio._tone(secs, hz, hz, 0.3, 0.0))
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = int(secs * float(w.mix_rate))
	return w


## Advances the fake clock by secs in RoamAmbience's 4 Hz steps, ticking the jokes.
func _run(secs: float) -> void:
	var n: int = int(round(secs / RoamAmbience.POLL_S))
	for i: int in n:
		now_ms += int(RoamAmbience.POLL_S * 1000.0)
		j.test_now_ms = now_ms
		var t0: int = Time.get_ticks_usec()
		j.tick()
		var dt: int = Time.get_ticks_usec() - t0
		tick_us_max = maxi(tick_us_max, dt)
		tick_us_sum += dt
		tick_n += 1


func _jokes() -> void:
	DialogueVoice.warm(["generic", "hero_f", Megaphone.VOICE])
	for v: String in ["generic", "hero_f", Megaphone.VOICE]:
		while not DialogueVoice.is_built(v):
			await process_frame
	roam2 = _mk(FAKE_ROAM2) as Node3D
	world.add_child(roam2)
	var wd: Node = _mk(FAKE_WANTED) as Node
	world.add_child(wd)
	roam2.set("wanted", wd)
	var peds: Node = _mk(FAKE_PEDS) as Node
	world.add_child(peds)
	roam2.set("pedestrians", peds)
	var bike: Node3D = _mk(FAKE_BIKE) as Node3D
	world.add_child(bike)
	var horn := AudioStreamPlayer3D.new()
	horn.stream = _loop_wav(1.0, 600.0)
	bike.add_child(horn)
	bike.set("horn_player", horn)
	roam2.set("bike", bike)
	amb = _mk(FAKE_AMB) as Node3D
	amb.set("roam", roam2)
	amb.set("_streams", AmbienceSynth.build(AmbienceSynth.SHOTS))   # what RoamAmbience's worker adopts
	world.add_child(amb)
	j = AudioJokes.make(amb) as AudioJokes
	j.test_now_ms = now_ms
	j.test_dogs = func() -> Array: return []
	amb.add_child(j)
	await process_frame
	_check(j.pool.size() == AudioJokes.POOL and j.amb == amb and j.roam == roam2, "make(amb): a pool of %d one-shot players under the ambience" % AudioJokes.POOL)
	await _karaoke(wd)
	await _vendor(peds)
	await _horn_dogs(horn)
	_drum_animals()
	_neighbor()
	_voices()
	var iid: int = j._interact_id
	amb.queue_free()
	await process_frame
	_check(not Interact._entries.has(iid), "the [E] entry goes with the jokes")
	ShopHost._placed.erase(roam2.get_instance_id())
	roam2.queue_free()
	await process_frame


func _karaoke(wd: Node) -> void:
	# ShopHost has not placed its carts yet: no karaoke (and no spot computed here)
	amb.set("night", true)
	amb.set("test_pos", BE6Site.stall_tra_da() + Vector3(4.0, 0.0, 0.0))
	_run(1.0)
	_check(not j.placed and not j.karaoke.visible and not ShopHost._placed.has(roam2.get_instance_id()),
		"no karaoke before ShopHost placed the trà đá cart (its placement is not computed early)")
	amb.set("night", false)
	# the real cart (ShopHost's cache): across the road, far from the BE6 anchor
	var cart := Vector3(5200.0, 0.0, 5300.0)
	var face := Vector3(0.6, 0.0, -0.8)
	ShopHost._placed[roam2.get_instance_id()] = {"tra_da": {"pos": cart, "yaw": atan2(-face.x, -face.z), "front": cart + face * ShopHost.FRONT_M}}
	_run(0.5)
	var stall: Vector3 = cart
	_check(j.placed and j.karaoke.global_position.distance_to(cart) < 0.01, "the karaoke stands at the real trà đá cart (ShopHost.place_all)")
	var sd: float = j.speaker.global_position.distance_to(cart)
	var reach: float = Vector2(j.speaker.global_position.x, j.speaker.global_position.z).distance_to(Vector2(j.cart_front.x, j.cart_front.z))
	var stools: int = 0
	var by_cart: bool = true
	var cine_ok: bool = not Collectibles.near_cine(j.speaker.global_position)
	for c: Node in j.karaoke.get_children():
		if c.name.begins_with("Stool"):
			stools += 1
			var sp: Vector3 = (c as Node3D).global_position
			by_cart = by_cart and sp.distance_to(cart) < 7.0 and Vector2(sp.x, sp.z).distance_to(Vector2(j.cart_front.x, j.cart_front.z)) > ShopHost.USE_M
			cine_ok = cine_ok and not Collectibles.near_cine(sp)
	_check(sd > 3.0 and sd < 6.0 and reach > ShopHost.USE_M + AudioJokes.KICK_R, "the speaker beside the cart (%.1f m), its [E] outside the cart's (%.1f m from the customer spot)" % [sd, reach])
	_check(stools == AudioJokes.STOOLS and by_cart and cine_ok, "%d stools by the cart, off its customer spot, none near a cine stage" % AudioJokes.STOOLS)
	var fwd_ok: bool = (j.speaker.global_transform.basis * Vector3(0.0, 0.0, -1.0)).dot(face) > 0.95
	_check(fwd_ok, "the speaker faces the road like the cart")
	amb.set("test_pos", stall + Vector3(8.0, 0.0, 0.0))
	_run(1.0)
	_check(not j.karaoke.visible and not j.song.playing, "by day: no karaoke")
	amb.set("night", true)
	_run(1.0)
	_check(j.karaoke.visible and j.song.stream == null and not j.song.playing and not j.singer.playing,
		"at night without the owner's loa file: the set is there, silent (no buzz, no singer)")
	j.song.stream = _loop_wav(2.0, 330.0)
	_run(1.0)
	_check(j.song.playing and j.song.bus == &"Karaoke", "with the owner's file the song plays on the Karaoke bus")
	var ki: int = AudioServer.get_bus_index("Karaoke")
	var echo: bool = false
	for i: int in AudioServer.get_bus_effect_count(ki):
		var e: AudioEffect = AudioServer.get_bus_effect(ki, i)
		if e is AudioEffectDelay:
			var d := e as AudioEffectDelay
			echo = is_equal_approx(d.tap1_delay_ms, 180.0) and d.feedback_active and is_equal_approx(d.feedback_delay_ms, 180.0)
	_check(ki >= 0 and echo and AudioServer.get_bus_send(ki) == WeaponAudio.bus(), "the Karaoke bus: a 0.18 s echo with feedback, sent to World")
	var sung: bool = false
	var p_lo: float = 9.0
	var p_hi: float = 0.0
	for i: int in 24:
		_run(RoamAmbience.POLL_S)
		sung = sung or j.singer.playing
		p_lo = minf(p_lo, j.singer.pitch_scale)
		p_hi = maxf(p_hi, j.singer.pitch_scale)
	_check(sung and p_hi - p_lo > 0.01 and p_lo >= 0.819 and p_hi <= 1.121, "the blip singer sings over it, sliding off pitch (%.2f..%.2f)" % [p_lo, p_hi])
	var sq0: int = j.squeals
	_run(AudioJokes.SQUEAL_GAP.y + 1.0)
	_check(j.squeals > sq0 and StingerAudio.played.has("squeal"), "a feedback squeal now and then")
	var lab: Callable = Interact._entries[j._interact_id]["label_fn"]
	_check(String(lab.call()) == "Đá loa" and not bool(Interact._entries[j._interact_id]["mounted"]), "[E] \"Đá loa\" on foot while it plays")
	roam2.set("blocked", true)
	j.kick()
	_check(j.kicks == 0 and j.song.playing and (wd.get("calls") as Array).is_empty(), "refused under mayhem_blocked()")
	roam2.set("blocked", false)
	StingerAudio.played.clear()
	j.kick()
	_check(j.kicks == 1 and not j.song.playing and StingerAudio.played.has("record_scratch"), "the kick: the record scratch, the song stops")
	_check(WantedDirector.stars_for(float(wd.get("heat"))) == 1 and String((wd.get("calls") as Array)[0][1]) == "karaoke", "the kick gives one star")
	_run(1.5)
	_check(StingerAudio.played.has("sad_trombone"), "then the sad trombone")
	_check(String(lab.call()) == "" and not j.song.playing, "quiet after the kick (no [E])")
	_run(AudioJokes.KICK_QUIET_S + 1.0)
	_check(j.song.playing and String(lab.call()) == "Đá loa", "the song is back after %.0f s" % AudioJokes.KICK_QUIET_S)
	amb.set("quiet_cine", true)
	_run(0.5)
	_check(not j.song.playing and not j.singer.playing, "silent in a cinematic")
	amb.set("quiet_cine", false)
	amb.set("in_room", true)
	_run(0.5)
	_check(not j.song.playing, "silent in the room")
	amb.set("in_room", false)
	amb.set("test_pos", stall + Vector3(AudioJokes.KARAOKE_R + 5.0, 0.0, 0.0))
	_run(0.5)
	_check(not j.song.playing, "off beyond %.0f m" % AudioJokes.KARAOKE_R)
	amb.set("night", false)
	_run(0.5)


func _vendor(peds: Node) -> void:
	var at: Vector3 = Vector3(500.0, 0.0, 500.0)
	amb.set("test_pos", at)
	amb.set("zone", "residential")
	var plain: Node3D = _mk(FAKE_PED) as Node3D
	plain.set("identity", {"preset": "sinh_vien", "seed": 7})
	world.add_child(plain)
	plain.global_position = at + Vector3(3.0, 0.0, 0.0)
	var seller: Node3D = _mk(FAKE_PED) as Node3D
	seller.set("identity", {"preset": "ganh_hang", "seed": 3})
	world.add_child(seller)
	seller.global_position = at + Vector3(12.0, 0.0, 0.0)
	_check(j.is_vendor(seller) and not j.is_vendor(plain), "a vendor preset is a vendor")
	var by_seed: Node3D = _mk(FAKE_PED) as Node3D
	by_seed.set("identity", {"preset": "", "seed": AudioJokes.VENDOR_EVERY * 4})
	_check(j.is_vendor(by_seed), "else one walker in %d by its seed, only with no preset at all" % AudioJokes.VENDOR_EVERY)
	by_seed.set("identity", {"preset": "student", "seed": AudioJokes.VENDOR_EVERY * 4})
	var taxi: bool = j.is_vendor(by_seed)
	by_seed.set("identity", {"preset": "xe_om", "seed": 3})
	_check(not taxi and not j.is_vendor(by_seed), "a student or a xe om driver never cries bánh mì")
	by_seed.free()
	(peds.get("list") as Array).append_array([plain, seller])
	_run(0.5)
	_check(j.megaphone != null and j.megaphone.get_parent() == seller and j.megaphone.cry == AudioJokes.CRY_BANH_MI,
		"by day the vendor walker carries the megaphone with the bánh mì cry")
	j.on_horn(now_ms, at)
	await _wait(0.15)
	_check(j.megaphone != null and j.megaphone.line == AudioJokes.CRY_BANH_MI_LONG, "honk at the vendor: the longer cry")
	var mg: Megaphone = j.megaphone
	_run(0.5)
	_check(j.megaphone == mg, "one megaphone at a time, kept while near")
	# the cry rests: three cries, then 30 to 60 s quiet, then the cry again
	await _wait(0.1)
	while mg.speaking():
		await process_frame
	mg.lines_done = j._cry_base + AudioJokes.CRIES_PER_SPELL
	_run(0.5)
	_check(not mg.crying and j._rest_until > now_ms, "after %d cries the vendor rests" % AudioJokes.CRIES_PER_SPELL)
	var wr: int = mg.words_spoken
	await _wait(Megaphone.GAP_S + 0.6)
	_check(mg.words_spoken == wr, "quiet while it rests")
	_run(AudioJokes.CRY_REST.y + 1.0)
	await _wait(0.15)
	_check(mg.crying and mg.line == mg.cry, "the cry comes back after the rest")
	# no vendor cries on campus
	amb.set("zone", "campus")
	_run(0.5)
	_check(j.megaphone == null, "no vendor megaphone on campus")
	amb.set("zone", "residential")
	_run(0.5)
	_check(j.vendor == seller, "off campus: the vendor again")
	seller.global_position = at + Vector3(AudioJokes.VENDOR_DROP_R + 5.0, 0.0, 0.0)
	_run(0.5)
	_check(j.vendor != seller, "dropped beyond %.0f m" % AudioJokes.VENDOR_DROP_R)
	seller.global_position = at + Vector3(10.0, 0.0, 0.0)
	_run(0.5)
	_check(j.vendor == seller, "picked again when back in reach")
	amb.set("ducked", true)
	_run(0.5)
	_check(j.megaphone == null, "no megaphone during a story mission")
	amb.set("ducked", false)
	_run(0.5)
	amb.set("night", true)
	_run(0.5)
	_check(j.megaphone == null, "no vendor cries at night")
	amb.set("night", false)
	_run(0.5)
	(peds.get("list") as Array).clear()
	plain.queue_free()
	seller.queue_free()
	await process_frame
	_run(0.5)
	_check(j.megaphone == null, "a freed walker takes its megaphone away")


func _horn_dogs(horn: AudioStreamPlayer3D) -> void:
	var at: Vector3 = Vector3(-300.0, 0.0, 300.0)
	amb.set("test_pos", at)
	amb.set("zone", "residential")
	var dog := Node3D.new()
	world.add_child(dog)
	dog.global_position = at + Vector3(20.0, 0.0, 0.0)
	j.test_dogs = func() -> Array: return [dog]
	var h0: int = j.honks
	var b0: int = j.barks
	horn.play()
	await process_frame
	_run(RoamAmbience.POLL_S)
	_run(1.0)
	_check(j.honks == h0 + 1, "the bike horn is heard once on its rising edge")
	var from_dog: bool = false
	for p: AudioStreamPlayer3D in j.pool:
		from_dog = from_dog or p.global_position.distance_to(dog.global_position) < 1.0
	_check(j.barks == b0 + 1 and from_dog, "the nearest live dog barks back from where it stands")
	horn.stop()
	_run(0.5)
	dog.global_position = at + Vector3(AudioJokes.DOG_R + 10.0, 0.0, 0.0)
	var b1: int = j.barks
	for i: int in 30:
		j.on_horn(now_ms, at)
		_run(1.0)
	var far: int = j.barks - b1
	_check(far > 3 and far < 25, "no dog near: a far bark answers sometimes (%d of 30)" % far)
	dog.queue_free()
	j.test_dogs = Callable()
	_check(ResourceLoader.exists(AudioJokes.GAG_PROPS) or j._nearest_dog(at) == null, "without GagProps.gd there is no live dog to ask")


func _drum_animals() -> void:
	amb.set("zone", "campus")
	amb.set("test_pos", Vector3.ZERO)
	var d0: int = j.drums
	_run(AudioJokes.DRUM_FIRST_S + 0.5)
	_check(j.drums == d0 + 1 and StingerAudio.played.has("school_drum"), "the school drum on campus after %.0f s" % AudioJokes.DRUM_FIRST_S)
	_run(AudioJokes.CLASS_GAP_S * 0.5)
	_check(j.drums == d0 + 1, "not again before the class change")
	_run(AudioJokes.CLASS_GAP_S * 0.5 + 0.5)
	_check(j.drums == d0 + 2, "again at the class change (%.0f s of campus time)" % AudioJokes.CLASS_GAP_S)
	amb.set("zone", "residential")
	_run(AudioJokes.CLASS_GAP_S + 1.0)
	_check(j.drums == d0 + 2, "no drum off campus")
	amb.set("ducked", true)
	amb.set("zone", "campus")
	_run(AudioJokes.CLASS_GAP_S + 1.0)
	_check(j.drums == d0 + 2, "no drum during a story mission")
	amb.set("ducked", false)
	amb.set("zone", "residential")
	var g0: int = j.geckos
	_run(AudioJokes.GECKO_GAP.y + 1.0)
	_check(j.geckos == g0, "no gecko by day")
	amb.set("night", true)
	var b0: int = j.barks
	_run(maxf(AudioJokes.GECKO_GAP.y, AudioJokes.DOG_GAP.y) + 1.0)
	_check(j.geckos > g0 and j.barks > b0, "a gecko and a far dog at night (%d, %d)" % [j.geckos - g0, j.barks - b0])
	var gp: AudioStreamPlayer3D = null
	for p: AudioStreamPlayer3D in j.pool:
		if p.stream == j.shot_stream("gecko"):
			gp = p
	var gd: float = Vector2(gp.global_position.x, gp.global_position.z).length() if gp != null else 0.0
	_check(gp != null and gd > 8.0 and gd < 15.0, "the gecko calls from 8 to 15 m away (%.1f m)" % gd)
	amb.set("night", false)
	var r0: int = j.roosters
	roam2.set("tod_preset", "dawn")
	_run(6.0)
	_check(j.roosters == r0 + 2, "the rooster crows twice at dawn")
	_run(10.0)
	_check(j.roosters == r0 + 2, "only once a dawn")
	roam2.set("tod_preset", "noon")
	_run(0.5)


func _neighbor() -> void:
	var win: Vector3 = j.neighbor.global_position
	_check(win.y > BE6Site.door().y + 8.0 and j.neighbor.bus == &"SmallRadio", "the neighbour's radio sits in a BE6 window, on the SmallRadio bus")
	amb.set("test_pos", win + Vector3(10.0, -9.0, 0.0))
	_run(0.5)
	_check(j.neighbor.stream == null and not j.neighbor.playing, "silent without the owner's neighbor_radio file")
	j.neighbor.stream = _loop_wav(2.0, 440.0)
	_run(0.5)
	_check(j.neighbor.playing, "with the file it plays by day near BE6")
	amb.set("night", true)
	_run(0.5)
	_check(not j.neighbor.playing, "off at night")
	amb.set("night", false)
	_run(0.5)
	amb.set("ducked", true)
	_run(0.5)
	_check(not j.neighbor.playing, "off during a story mission")
	amb.set("ducked", false)
	_run(0.5)
	_check(j.neighbor.playing, "back on after the mission")
	amb.set("quiet_cine", true)
	_run(0.5)
	_check(not j.neighbor.playing, "off in a cinematic")
	amb.set("quiet_cine", false)
	amb.set("test_pos", win + Vector3(AudioJokes.NEIGHBOR_R + 10.0, 0.0, 0.0))
	_run(0.5)
	_check(not j.neighbor.playing, "off beyond %.0f m" % AudioJokes.NEIGHBOR_R)


func _voices() -> void:
	var n: int = j.find_children("*", "AudioStreamPlayer3D", true, false).size()
	# the pool, the song, the singer, the neighbour's radio (+ one megaphone when a vendor is near)
	_check(n == AudioJokes.POOL + 3, "the jokes own %d 3D players (the pool, the song, the singer, the radio)" % n)
	print("  jokes voices: %d (+1 megaphone near a vendor)" % n)
	print("  jokes tick cost: mean %d us, max %d us over %d ticks" % [tick_us_sum / maxi(tick_n, 1), tick_us_max, tick_n])


# ---------------------------------------------------------------------------
# GuardRingtone
# ---------------------------------------------------------------------------
const FAKE_GUARD: String = "extends Node3D\nvar is_alerted := false\nvar down := false\nvar beaten := false\nfunc is_down() -> bool:\n\treturn down\nfunc is_defeated() -> bool:\n\treturn beaten\n"


var ring_ms: int = 5000
var ring_rs: Array[GuardRingtone] = []


func _step(secs: float) -> void:
	for k: int in int(round(secs / GuardRingtone.POLL_S)):
		ring_ms += int(GuardRingtone.POLL_S * 1000.0)
		GuardRingtone.test_now_ms = ring_ms
		for r: GuardRingtone in ring_rs:
			r.tick()


func _ringtone() -> void:
	GuardRingtone.reset()
	GuardRingtone.test_now_ms = ring_ms
	var roam: Node3D = _mk(FAKE_ROAM) as Node3D
	world.add_child(roam)
	var gs: Array[Node3D] = []
	for i: int in 3:
		var g: Node3D = _mk(FAKE_GUARD) as Node3D
		roam.add_child(g)
		g.position = Vector3(float(i) * 6.0, 0.0, 0.0)
		gs.append(g)
	var r0: GuardRingtone = GuardRingtone.attach(gs[0])
	_check(r0 != null and r0.get_parent() == gs[0] and GuardRingtone.attach(gs[0]) == r0, "attach(guard) adds one phone, once")
	_check(GuardRingtone.attach(null) == null, "attach(null) is a no-op")
	var rs: Array[GuardRingtone] = [r0, GuardRingtone.attach(gs[1]), GuardRingtone.attach(gs[2])]
	await process_frame
	_check(r0.player.bus == WeaponAudio.bus() and r0.tag.text == GuardRingtone.TAG and not r0.tag.visible and not r0.tag.no_depth_test,
		"the phone plays in 3D on the World bus, its tag hidden (and depth-tested: never through walls)")
	ring_rs = rs
	_step(GuardRingtone.GAP_S.x - 1.0)
	_check(GuardRingtone.rings == 0, "no ring before %.0f s" % GuardRingtone.GAP_S.x)
	for k: int in int((GuardRingtone.GAP_S.y - GuardRingtone.GAP_S.x + 1.5) / GuardRingtone.POLL_S):
		if GuardRingtone.rings > 0:
			break
		_step(GuardRingtone.POLL_S)
	var ringing: Array = rs.filter(func(r: GuardRingtone) -> bool: return r.ringing())
	_check(GuardRingtone.rings == 1 and ringing.size() == 1, "one guard's phone rings within %.0f s (one at a time)" % GuardRingtone.GAP_S.y)
	var rr: GuardRingtone = ringing[0] if not ringing.is_empty() else r0
	_check(rr.tag.visible and rr.player.stream != null and rr.player.stream == CineAudio.sfx(GuardRingtone.CUE),
		"the ringtone_synth cue and the \"reng reng...\" tag")
	_step(GuardRingtone.RING_S + 0.5)
	_check(not rr.ringing() and not rr.tag.visible, "the ring ends after %.1f s" % GuardRingtone.RING_S)
	_step(GuardRingtone.GAP_S.x - GuardRingtone.RING_S - 1.5)
	_check(GuardRingtone.rings == 1, "the shared gap holds for every guard")
	_step(GuardRingtone.GAP_S.y - GuardRingtone.GAP_S.x + 3.0)
	_check(GuardRingtone.rings == 2, "the next ring 40 to 60 s later")
	# alerted, knocked out, beaten: no call
	for g: Node3D in gs:
		g.set("is_alerted", true)
	_step(GuardRingtone.GAP_S.y * 2.0)
	_check(GuardRingtone.rings == 2, "no ring from an alerted guard")
	gs[0].set("is_alerted", false)
	gs[0].set("down", true)
	gs[1].set("is_alerted", false)
	gs[1].set("beaten", true)
	_step(GuardRingtone.GAP_S.y * 2.0)
	_check(GuardRingtone.rings == 2, "no ring from a knocked-out or beaten guard")
	gs[2].set("is_alerted", false)
	roam.set("cine_player", Node.new())
	_step(GuardRingtone.GAP_S.y * 2.0)
	_check(GuardRingtone.rings == 2, "no ring during a cinematic")
	(roam.get("cine_player") as Node).free()
	roam.set("cine_player", null)
	_step(1.0)
	_check(GuardRingtone.rings == 3 and rs[2].ringing(), "the free guard rings once the cinematic is over")
	gs[2].set("is_alerted", true)
	_step(GuardRingtone.POLL_S)
	_check(not rs[2].ringing() and not rs[2].tag.visible, "a ring is cut when the guard is alerted")
	gs[2].set("is_alerted", false)
	GuardRingtone.easy_only = true
	var was_easy: bool = Difficulty.easy
	Difficulty.set_easy(false)
	_step(GuardRingtone.GAP_S.y * 2.0)
	_check(GuardRingtone.rings == 3 and not GuardRingtone.enabled(), "easy_only: silent on Thường")
	Difficulty.set_easy(true)
	_step(1.0)
	_check(GuardRingtone.rings == 4, "easy_only: rings on Dễ")
	Difficulty.set_easy(was_easy)
	GuardRingtone.easy_only = false
	_check(OS.get_environment("GUARD_RING") == "0" or GuardRingtone.enabled(), "on by default (GUARD_RING=0 turns it off)")
	# the three stealth missions give their guards the phone
	for mf: String in ["MissionYardSneak", "MissionBasementStealth", "MissionTowerStealth"]:
		var src: String = FileAccess.get_file_as_string("res://scripts/story/missions/%s.gd" % mf)
		_check(src.contains("GuardRingtone.attach(") and src.contains("# W10 sound2") and src.contains("ResourceLoader.exists(\"res://scripts/audio/GuardRingtone.gd\")"),
			"%s attaches the ringtone behind ResourceLoader.exists" % mf)
	ring_rs.clear()
	roam.queue_free()
	await process_frame
	GuardRingtone.reset()
