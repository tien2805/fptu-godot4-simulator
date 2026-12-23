# File: res://tests/test_prank_wheel.gd
# Headless test of the prank wheel and its tools (Wave 8 stream mischief, spec 9.4; plan
# docs/superpowers/plans/2026-11-17-w8-mischief.md task 10), on the stand-in roam (tests/support/mischief_roam.gd) with a
# real player, a real WantedDirector (its officers) and real Pedestrians:
#   wheel    G opens the third wheel (V when the weapon wheel uses G); a tool not owned is greyed with how to get it; a tap
#            uses the chosen tool, a hold opens the wheel and choosing does not use it; refused in a mission, on the bike
#            and while another wheel is open.
#   banana   a peel at the feet, at most three, a 2 s cooldown; a pedestrian on it falls (knocked out 2 s, gets up), an
#            officer is stunned 3 s and the officer nearby makes it 1 heat; the peel is used up; it rots after 60 s.
#   confetti people within 8 m clap, nobody 12 m away; a 6 s cooldown.
#   emotes   the world effects (EmoteEffects): Cúi chào lets him off at one star with an officer in front (not at two, not
#            with the back turned, once per 3 minutes); Bó tay / Tấn are answered within 8 / 10 m; Vẫy gọi brings people
#            over; Nằm ăn vạ gathers people who film; Ngủ gật makes people near tiptoe. A real clip emote (Bó tay) is refused
#            until owned, plays its 1.8 s and gives the player his physics back.
# Wave 11 (w11-shops2): six tools on the wheel; the four bought ones are tested in tests/test_prank_tools.gd.
# Progress points at a TmpUser file (never the owner's user://).
# Run:  bash tools/gdtest.sh tests/test_prank_wheel.gd
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")
const StubRoam: Script = preload("res://tests/support/mischief_roam.gd")
const MW: Script = preload("res://tests/support/mayhem_world.gd")


class FakePhone extends RefCounted:
	var open: bool = true

	func is_open() -> bool:
		return open


class FakeCombat extends RefCounted:
	var fight_active: bool = true


var fails: Array[String] = []
var frames: int = 0
var roam: Node3D
var tpc: ThirdPersonController
var book: MischiefBook
var pw: PrankWheel
var wanted: WantedDirector
var floor_body: StaticBody3D
var peds: Array = []
var key0: Key = KEY_TAB
var emo: EmoteDirector
var clip_t0: int = 0


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  FAIL ", msg)
	return ok


func _initialize() -> void:
	print("== test_prank_wheel")
	for pair: Array in [["StageManager", "res://scripts/StageManager.gd"], ["GameFX", "res://scripts/GameFX.gd"]]:
		if not root.has_node(pair[0]):
			var n: Node = (load(pair[1]) as Script).new()
			n.name = pair[0]
			root.add_child(n)
	key0 = UserPrefs.wheel_key


func _process(_d: float) -> bool:
	frames += 1
	if frames == 3:
		_world()
	elif frames == 6:
		_wheel()
		_banana()
		_confetti()
		_emote_fx()
		_clip_start()
	elif frames > 6:
		if emo.active and frames < 6000:
			return false
		_clip_end()
		_finish()
		return true
	return false


func _world() -> void:
	Progress.reset_for_test()
	Progress.path = TmpUser.file("profile_wheel.cfg")
	floor_body = StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(600.0, 1.0, 600.0)
	cs.shape = bs
	floor_body.add_child(cs)
	root.add_child(floor_body)
	floor_body.global_position = BE6Site.plaza() + Vector3(0.0, -0.5, 0.0)
	roam = StubRoam.new()
	roam.name = "FreeRoam"
	roam.md = MapData.load_default()
	roam.pedestrians = StubRoam.FakeSpawner.new()
	roam.add_child(roam.pedestrians)
	root.add_child(roam)
	tpc = ThirdPersonController.new()
	tpc.name = "Player"
	tpc.capture_on_click = false
	roam.add_child(tpc)
	tpc.teleport(BE6Site.plaza(), 0.0)
	roam.player = tpc
	wanted = WantedDirector.new()
	wanted.name = "Wanted"
	wanted.spawning = false
	wanted.catch_enabled = false
	roam.add_child(wanted)
	wanted.setup({"player": tpc, "roam": roam})
	roam.wanted = wanted
	emo = EmoteDirector.new()
	emo.name = "Emotes"
	roam.add_child(emo)
	emo.setup({"player": tpc})
	roam.emotes = emo
	book = MischiefBook.attach(roam) as MischiefBook
	book.manual = true
	roam.add_child(book)
	pw = PrankWheel.attach(roam) as PrankWheel
	pw.manual = true
	roam.add_child(pw)


func _ped(at: Vector3, seed_v: int) -> Pedestrian:
	var ped: Pedestrian = MW.ped(roam, at, seed_v, tpc)
	peds.append(ped)
	(roam.pedestrians as StubRoam.FakeSpawner).list.append(ped)
	return ped


# ---------------------------------------------------------------------------
func _wheel() -> void:
	print("  wheel")
	UserPrefs.wheel_key = KEY_TAB
	_check(PrankWheel.key() == KEY_G, "the prank wheel answers G")
	UserPrefs.wheel_key = KEY_G
	_check(PrankWheel.key() == KEY_V, "with the weapon wheel on G it answers V")
	UserPrefs.wheel_key = key0
	pw.refresh_slots()
	_check(pw.wheel.slots.size() == 8 and not pw.wheel.is_enabled(0) and String(pw.wheel.slots[0]["off_text"]) == "Làm 1 trò để có",
		"not owned: Vỏ chuối greyed with how to get it")
	pw.key_down()
	_check(not pw.key_up(), "a tool not owned does nothing")
	Progress.unlock("toy.banana", true)
	Progress.unlock("toy.confetti", true)
	pw.key_down()
	_check(pw.wheel.is_enabled(0) and pw.wheel.is_enabled(1) and not pw.wheel.is_enabled(2), "owned tools light up, the bought ones not yet")
	var names: PackedStringArray = []
	for s: Dictionary in pw.wheel.slots:
		names.append(String(s["name"]))
	_check(", ".join(names) == "Vỏ chuối, Pháo giấy, Súng nước, Chổi lông gà, Bột ngứa, Máy thổi lá, %s, %s" % [AllyPowers.T_LU, RadialWheel.SOON],
		"six tools, Lu's whistle, one Sắp có (%s)" % ", ".join(names))
	_check(String(pw.wheel.slots[2]["off_text"]) == PrankTools.T_HOW_SHOP, "a tool not bought says where to buy it")
	_check(pw.key_up() and pw.tools.peels.size() == 1, "a tap drops a peel")
	pw.key_down()
	_check(not pw.key_up(), "the banana cools down 2 s")
	# a hold opens the wheel; choosing Pháo giấy does not use it
	pw.key_down()
	pw.wheel.step_real(0.2)
	_check(pw.wheel.is_open(), "a hold opens the wheel")
	pw.wheel.feed_mouse(Vector2(110.0, -110.0))          # up and right: slot 1
	var used: bool = pw.key_up()
	_check(not used and pw.tool_id == "toy.confetti" and pw.tools.bursts == 0, "choosing Pháo giấy selects it without using it")
	pw.wheel.step_real(0.2)                                # the slow motion eases back
	_check(is_equal_approx(Engine.time_scale, 1.0), "time scale back to 1 (%.2f)" % Engine.time_scale)
	pw.tool_id = "toy.banana"
	# refusals
	roam.mission = true
	pw.key_down()
	_check(not pw.key_up(), "no tool in a story mission")
	roam.mission = false
	roam.mounted = true
	pw.key_down()
	_check(not pw.key_up(), "no tool on the bike")
	roam.mounted = false
	var other := RadialWheel.new()
	other.set("_open", true)
	roam.weapon_wheel = other
	pw.key_down()
	_check(not pw.key_up(), "no tool while the weapon wheel is open")
	roam.weapon_wheel = null
	other.free()
	var ph := FakePhone.new()
	roam.phone = ph
	_check(pw.blocked(), "no wheel under the open free-roam phone")
	ph.open = false
	_check(not pw.blocked(), "the closed phone does not block")
	roam.phone = null
	var cb := FakeCombat.new()
	roam.combat = cb
	_check(pw.blocked(), "no wheel during a free-roam fight")
	cb.fight_active = false
	_check(not pw.blocked(), "no fight, no block")
	roam.combat = null


func _banana() -> void:
	print("  banana")
	pw.tools.clear()
	book.advance(2.1)
	for k: int in 4:
		_check(pw.tools.use("toy.banana"), "peel %d drops" % (k + 1))
		book.advance(2.1)
	_check(pw.tools.peels.size() == 3, "at most three peels (%d)" % pw.tools.peels.size())
	pw.tools.clear()
	# a pedestrian on the peel
	pw.tools.use("toy.banana")
	var peel: Node3D = pw.tools.peels[0][0]
	var at: Vector3 = peel.global_position
	var ped: Pedestrian = _ped(at + Vector3(0.4, 0.0, 0.0), 700)
	var far: Pedestrian = _ped(at + Vector3(5.0, 0.0, 0.0), 701)
	pw.tools.tick()
	_check(ped.state == Pedestrian.State.KNOCKED_OUT and far.state != Pedestrian.State.KNOCKED_OUT, "a pedestrian on the peel falls, one 5 m away does not")
	_check(ped.ko_left <= PrankTools.PED_KO_S + 0.01 and int(pw.tools.slips["ped"]) == 1, "for 2 s (ko %.2f)" % ped.ko_left)
	_check(pw.tools.peels.is_empty(), "the peel is used up")
	_check(wanted.heat == 0.0, "no officer around: no heat")
	# an officer on the peel
	book.advance(2.1)
	pw.tools.use("toy.banana")
	at = (pw.tools.peels[0][0] as Node3D).global_position
	var o: Officer = wanted.spawn_officer("guard", at + Vector3(0.3, 0.0, 0.0))
	_check(o != null, "an officer is there")
	if o:
		o.global_position = at + Vector3(0.3, 0.05, 0.0)
		pw.tools.tick()
		_check(o.state == Officer.State.STUNNED and is_equal_approx(o.ko_left, PrankTools.OFFICER_STUN_S), "the officer is stunned 3 s (%s, %.2f)" % [str(o.state), o.ko_left])
		_check(int(pw.tools.slips["officer"]) == 1 and wanted.heat >= 1.0, "seen by an officer: 1 heat (%.1f)" % wanted.heat)
	# a peel rots after 60 s
	book.advance(2.1)
	pw.tools.use("toy.banana")
	book.advance(61.0)
	pw.tools.tick()
	_check(pw.tools.peels.is_empty(), "a peel rots after 60 s")
	# not armed (a mission HUD hold): the peel lies still; a cinematic starts: the peels go
	book.advance(2.1)
	pw.tools.use("toy.banana")
	at = (pw.tools.peels[0][0] as Node3D).global_position
	var holder := Node.new()
	roam.add_child(holder)                           # not under the root: GameFX themes new root children
	HudSlots.hold(holder)
	var ped2: Pedestrian = _ped(at + Vector3(0.3, 0.0, 0.0), 702)
	pw.tools.step(0.2)
	_check(ped2.state != Pedestrian.State.KNOCKED_OUT and pw.tools.peels.size() == 1, "not armed: the peel trips nobody")
	HudSlots.drop(holder)
	holder.free()
	ped2.global_position = at + Vector3(6.0, 0.0, 0.0)
	var cine := Node.new()
	roam.cine_player = cine
	book.tick_detectors()
	_check(pw.tools.peels.is_empty(), "a cinematic starts: the peels are gone")
	roam.cine_player = null
	cine.free()
	book.tick_detectors()


func _confetti() -> void:
	print("  confetti")
	var near: Pedestrian = _ped(tpc.global_position + Vector3(4.0, 0.0, 3.0), 710)
	var away: Pedestrian = _ped(tpc.global_position + Vector3(12.0, 0.0, 0.0), 711)
	_check(pw.tools.use("toy.confetti"), "confetti pops")
	_check(near.react_kind == "clap" and away.react_kind != "clap", "people within 8 m clap, 12 m away do not (%s / %s)" % [near.react_kind, away.react_kind])
	_check(not pw.tools.use("toy.confetti"), "the confetti cools down 6 s")
	book.advance(6.1)
	_check(pw.tools.use("toy.confetti") and pw.tools.bursts == 2, "and pops again after it")


## Frees every test pedestrian.
func _clear_peds() -> void:
	for v: Variant in peds:
		if is_instance_valid(v):
			(v as Node).free()
	peds.clear()
	(roam.pedestrians as StubRoam.FakeSpawner).list.clear()


## Every pedestrian back to its normal state (reactions of the sections before end).
func _calm() -> void:
	for v: Variant in peds:
		if is_instance_valid(v):
			(v as Pedestrian).end_react()
			(v as Pedestrian).state = Pedestrian.State.IDLE


func _emote_fx() -> void:
	print("  emote effects")
	var p: Vector3 = tpc.global_position
	# cui_chao: one star, an officer in front within 5 m: forgiven; two stars: not
	EmoteEffects.forgive_ms = -1
	wanted.clear()
	tpc.model.rotation.y = 0.0                          # the model faces -Z
	for x: Officer in wanted.officers():                # the banana section's officer would stand behind him
		x.free()
	var o: Officer = wanted.spawn_officer("guard", p + Vector3(0.0, 0.0, -3.0))
	if _check(o != null, "cui_chao: an officer in front"):
		o.global_position = p + Vector3(0.0, 0.05, -3.0)
		wanted.add_heat(12.0)
		_check(wanted.stars == 2 and not EmoteEffects.forgive(book), "cui_chao: no pardon at two stars")
		(book.detector("cat_duoi") as PrankDetectors.CatDuoi).seen = false   # this test clear is no getaway
		wanted.clear()
		wanted.add_heat(4.0)
		_check(wanted.stars == 1, "test setup: one star")
		tpc.model.rotation.y = PI                         # back turned
		_check(not EmoteEffects.forgive(book), "cui_chao: not with the back to him")
		tpc.model.rotation.y = 0.0
		EmoteEffects.started(book, "cui_chao")
		_check(wanted.stars == 0 and wanted.heat == 0.0 and o.bubble.visible and o.bubble.text == EmoteEffects.FORGIVE_LINE,
			"cui_chao: the officer lets him off (%d stars)" % wanted.stars)
		wanted.add_heat(4.0)
		_check(not EmoteEffects.forgive(book) and wanted.stars == 1, "cui_chao: once per 3 minutes")
		_check(not book.has_meta("forgive_t"), "cui_chao: the cooldown is not kept on the book (a rebuild keeps it)")
		EmoteEffects.skew_ms += 181000
		_check(EmoteEffects.forgive(book), "cui_chao: again after 3 minutes")
		o.free()
	# bo_tay / tan: people near answer
	_calm()
	var near: Array = []
	for k: int in 3:
		near.append(_ped(p + Vector3(3.0 + float(k), 0.0, 2.0), 720 + k))
	var far: Pedestrian = _ped(p + Vector3(20.0, 0.0, 0.0), 730)
	EmoteEffects.started(book, "bo_tay")
	_check(int(book.get_meta("emote_answers", 0)) >= 3 and (near[0] as Pedestrian).react_kind == "look" and far.react_kind != "look",
		"bo_tay: people within 8 m facepalm back (%d), 20 m away do not" % int(book.get_meta("emote_answers", 0)))
	_calm()
	EmoteEffects.started(book, "tan")
	_check(int(book.get_meta("emote_answers", 0)) >= 3, "tan: people within 10 m bow (%d)" % int(book.get_meta("emote_answers", 0)))
	# vay_goi: people within 15 m walk over and stand round (a fresh crowd: the six nearest come)
	_clear_peds()
	near.clear()
	for k: int in 3:
		near.append(_ped(p + Vector3(3.0 + float(k), 0.0, 2.0), 750 + k))
	far = _ped(p + Vector3(20.0, 0.0, 0.0), 760)
	_calm()
	var caller: Pedestrian = _ped(p + Vector3(10.0, 0.0, -6.0), 740)
	EmoteEffects.started(book, "vay_goi")
	for k: int in 100:
		book.advance(0.1)
	_check(MischiefBook.flat(caller.global_position, p) < EmoteEffects.CALL_RING + 0.6, "vay_goi: a man 12 m away walked over (%.1f m)" % MischiefBook.flat(caller.global_position, p))
	_check(far.react_kind == "" or MischiefBook.flat(far.global_position, p) > 15.0, "vay_goi: nobody from 20 m")
	# an_va: bystanders gather and film
	_calm()
	EmoteEffects.started(book, "an_va")
	for k: int in 100:
		book.advance(0.1)
	var films: int = 0
	for v: Variant in peds:
		if is_instance_valid(v) and (v as Pedestrian).react_kind == "film":
			films += 1
	_check(films >= 3, "an_va: bystanders gather and film (%d)" % films)
	# ngu_gat: pedestrians near slow to a tiptoe while he sleeps, back after
	_calm()
	var walker: Pedestrian = near[1]
	walker.global_position = p + Vector3(3.0, 0.05, 0.0)
	var v0: float = walker.walk_speed
	emo.active = true
	emo.emote_id = "ngu_gat"
	book.tick_detectors()
	_check(is_equal_approx(walker.walk_speed, v0 * EmoteEffects.TIPTOE_K), "ngu_gat: people near tiptoe (%.2f -> %.2f)" % [v0, walker.walk_speed])
	emo.active = false
	EmoteEffects.finished(book, "ngu_gat")
	_check(is_equal_approx(walker.walk_speed, v0), "ngu_gat: back to their pace after")
	emo.emote_id = ""
	_calm()


## A real clip emote through EmoteDirector: Bó tay, bought (unlocked) first.
func _clip_start() -> void:
	print("  clip emote")
	book.remove_meta("emote_answers")
	_check(not emo.play(2), "Bó tay refused before it is owned")
	Progress.unlock("emote.bo_tay", true)
	_check(emo.play(2), "Bó tay queued once owned")
	clip_t0 = frames


func _clip_end() -> void:
	_check(emo.ended_t >= 1.7 and emo.emote_id == "bo_tay" and not emo.active and emo.clip == "", "Bó tay ran its 1.8 s and ended (%.2f)" % emo.ended_t)
	_check(book.has_meta("emote_answers"), "its world effect ran on started")
	_check(tpc.is_physics_processing(), "the player's physics is back")


func _finish() -> void:
	UserPrefs.wheel_key = key0
	if pw and is_instance_valid(pw):
		pw.free()
	if book and is_instance_valid(book):
		book.free()
	for p: Variant in peds:
		if is_instance_valid(p):
			(p as Node).free()
	if roam and is_instance_valid(roam):
		roam.free()
	if floor_body and is_instance_valid(floor_body):
		floor_body.free()
	Engine.time_scale = 1.0
	Progress.reset_for_test()
	Progress.path = Progress.PATH
	TmpUser.cleanup()
	if fails.is_empty():
		print("SUCCESS: test_prank_wheel")
		quit(0)
	else:
		print("FAIL: test_prank_wheel (%d)" % fails.size())
		for f: String in fails:
			print("  - ", f)
		quit(1)
