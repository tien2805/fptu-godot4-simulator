# File: res://tests/test_stage3_classroom.gd
# Headless test of Màn 3 "Lớp học" (Wave 9 stream class, spec 8.3), stepped by hand (stage.manual):
#  1. the five levels: request count, request time, lives (Dễ: four lives and 20 % more time; late: one life less), the
#     boss last, every verb of the level at least once, the 20 questions well formed;
#  2. the verbs one by one: a right input passes, a wrong one fails (a wrong character only clears the input), a grey
#     "ĐỪNG" banner fails on its key, the free miss forgives one failure;
#  3. a careful bot wins level 1 to 5 with rank S and the card comes from StageShell (QUA MÔN!, the lines); a bot that
#     answers everything wrong fails (TRƯỢT MÔN) at zero patience;
#  4. the sloppy bot (reaction 0.35 s, 10 % wrong input) on Thường and Dễ, SIMS sessions per level: mean lives lost,
#     fail rate, ranks. Printed as "SIM ..." lines; the bounds below hold the tuning (spec 8.3: the sloppy bot loses about
#     two lives at level 1 on Thường).
# Run:  bash tools/gdtest.sh tests/test_stage3_classroom.gd <log>
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")
const DT: float = 1.0 / 60.0
const SIMS: int = 40

var fails: Array[String] = []
var sm: Node
## Untyped: the stage script needs the autoloads, which a --script run adds at runtime (no static type here).
var st
var K: Dictionary = {}     # the stage script's constants
var REQ: int = 2
var GAP: int = 1
var rng := RandomNumberGenerator.new()


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  FAIL ", msg)
	return ok


func _initialize() -> void:
	print("== test_stage3_classroom")
	for pair: Array in [["StageManager", "res://scripts/StageManager.gd"], ["GameFX", "res://scripts/GameFX.gd"], ["StoryDirector", "res://scripts/story/StoryDirector.gd"]]:
		if not root.has_node(pair[0]):
			var s: Script = load(pair[1])
			var n: Node = s.new()
			n.name = pair[0]
			root.add_child(n)
	call_deferred("_run")


func _run() -> void:
	Progress.reset_for_test()
	Progress.path = TmpUser.file("s3_profile.cfg")
	sm = root.get_node("StageManager")
	sm.set("story_context", {})
	Difficulty.easy = false
	var packed: PackedScene = load("res://scenes/Stage3_ClassroomFAP.tscn")
	K = (load("res://scripts/Stage3_ClassroomFAP.gd") as Script).get_script_constant_map()
	REQ = int(K["Phase"]["REQ"])
	GAP = int(K["Phase"]["GAP"])
	st = packed.instantiate()
	st.manual = true
	st.sim = true
	st.rng_seed = 11
	root.add_child(st)
	await process_frame
	_check(bool(sm.get("typing_mode")), "typing_mode on during the class (no [M] hub)")
	_test_levels()
	_test_verbs()
	_test_careful_wins()
	await _test_card()
	_sims()
	st.queue_free()
	await process_frame
	StageShell.force_level = 0
	Difficulty.easy = false
	_end()


func _session(level: int, easy: bool, seed_v: int, ctx: Dictionary = {}) -> void:
	StageShell.force_level = level
	Difficulty.easy = easy
	sm.set("story_context", ctx)
	st.rng_seed = seed_v
	st.start_session()


# ---------------------------------------------------------------------------
func _test_levels() -> void:
	var want_n: Array[int] = [10, 12, 12, 14, 16]
	var want_t: Array[float] = [3.5, 3.3, 3.0, 2.8, 2.6]
	for lv: int in range(1, 6):
		_session(lv, false, 100 + lv)
		_check(st.queue.size() == want_n[lv - 1], "level %d has %d requests (%d)" % [lv, want_n[lv - 1], st.queue.size()])
		_check(is_equal_approx(float(st.cfg["time"]), want_t[lv - 1]), "level %d request time %.1f" % [lv, want_t[lv - 1]])
		_check(String(st.queue[-1]["verb"]) == "boss", "level %d ends on the boss" % lv)
		_check(st.lives == 3 and st.max_lives == 3, "level %d: three lives on Thường" % lv)
		var seen: Dictionary = {}
		for r: Dictionary in st.queue:
			for p: Variant in r["parts"]:
				seen[String(p)] = true
		for v: Variant in st.cfg["verbs"]:
			_check(seen.has(String(v)), "level %d uses %s" % [lv, String(v)])
		var nod_k: float = st._part_dur("code")
		_check(is_equal_approx(nod_k, want_t[lv - 1]), "level %d: a code request lasts the level's time" % lv)
	_session(1, true, 7)
	_check(st.lives == 4, "Dễ: four lives")
	_check(is_equal_approx(st._part_dur("code"), 3.5 * 1.2), "Dễ: 20 % more time")
	_check(is_equal_approx(st._part_dur("boss"), 8.0 * 1.2), "Dễ: boss 9,6 s")
	_session(1, false, 7, {"class": "lop_hoc", "level": 1, "late": true, "free_misses": 1})
	_check(st.lives == 2, "late: one life less")
	_check(st.free_left >= 1, "free miss from the run")
	_session(2, false, 8)
	_check(st.queue.any(func(r: Dictionary) -> bool: return r["verb"] == "boss") and int(st.cfg["boss_len"]) == 6, "level 2 boss code of 6")
	_session(3, false, 9)
	var dont_n: int = 0
	for s: int in 10:
		_session(3, false, 200 + s)
		dont_n += st.queue.filter(func(r: Dictionary) -> bool: return bool(r["dont"])).size()
	_check(dont_n > 0, "level 3 has grey banners")
	var combo_n: int = 0
	for s: int in 10:
		_session(4, false, 300 + s)
		combo_n += st.queue.filter(func(r: Dictionary) -> bool: return (r["parts"] as Array).size() > 1).size()
	_check(combo_n > 0, "level 4 has combos")
	_check(K["QUESTIONS"].size() == 20, "20 questions")
	for q: Variant in K["QUESTIONS"]:
		var a: Array = q
		_check(a.size() == 4 and String(a[0]).ends_with("?"), "question well formed: %s" % str(a))
		for x: Variant in a:
			_check(not String(x).contains("…"), "no ellipsis character")


# ---------------------------------------------------------------------------
## Puts the stage on a request of verb v (the first of the queue), with no grey banner.
func _force(v: String, level: int = 2, dont: bool = false) -> void:
	_session(level, false, 555)
	st.queue[0] = {"verb": v, "dont": dont, "parts": [v]}
	_run_until(func() -> bool: return st.phase == REQ, 5.0)


func _run_until(cond: Callable, max_s: float) -> bool:
	var t: float = 0.0
	while t < max_s:
		if cond.call():
			return true
		st._tick(DT)
		t += DT
	return cond.call()


func _tick_s(s: float) -> void:
	var t: float = 0.0
	while t < s:
		st._tick(DT)
		t += DT


func _key(k: int) -> void:
	st.bot_key(k, true)
	st.bot_key(k, false)


func _type(code: String) -> void:
	for c: String in code:
		_key(c.unicode_at(0))


func _test_verbs() -> void:
	# code: a wrong character fails, the right code passes; the boss only clears on a wrong character
	_force("code")
	_key(KEY_Z if String(st.cur["code"])[0] != "Z" else KEY_Y)
	_check(st.lives == 2 and st.fails[-1] == "Gõ sai mã", "code: a wrong character fails")
	_force("boss", 1)
	_key(KEY_Z if String(st.cur["code"])[0] != "Z" else KEY_Y)
	_check(String(st.cur["typed"]) == "" and st.lives == 2 and st.phase == REQ, "boss on Thường: the first wrong character clears and costs one life")
	_key(KEY_Z if String(st.cur["code"])[0] != "Z" else KEY_Y)
	_check(String(st.cur["typed"]) == "" and st.lives == 2, "boss: later wrong characters only clear")
	_type(String(st.cur["code"]))
	_check(st.won and st.is_stage_ended, "boss: the right code wins the session")
	_force("code")
	_type(String(st.cur["code"]))
	_check(st.passed == 1 and st.phase == GAP, "code: passes")
	# Dễ: a wrong code character only clears, the roll call costs no life, the beat window is wider
	_session(2, true, 555)
	st.queue[0] = {"verb": "code", "dont": false, "parts": ["code"]}
	_run_until(func() -> bool: return st.phase == REQ, 5.0)
	_key(KEY_Z if String(st.cur["code"])[0] != "Z" else KEY_Y)
	_check(st.lives == 4 and st.phase == REQ and String(st.cur["typed"]) == "", "Dễ: a wrong code character only clears")
	_session(1, true, 556)
	st.queue[0] = {"verb": "boss", "dont": false, "parts": ["boss"]}
	_run_until(func() -> bool: return st.phase == REQ, 5.0)
	_key(KEY_Z if String(st.cur["code"])[0] != "Z" else KEY_Y)
	_check(st.lives == 4, "Dễ: the roll call's wrong character costs no life")
	_check(is_equal_approx(st._beat_window(), float(K["BEAT_WINDOW_EASY"])) and float(K["BEAT_WINDOW_EASY"]) > float(K["BEAT_WINDOW"]), "Dễ: wider beat window")
	# level 1 draws: weighted after the bag, never three in a row
	var counts: Dictionary = {}
	var triple: bool = false
	for sd: int in 30:
		_session(1, false, 4000 + sd)
		for i: int in st.queue.size() - 1:
			var v: String = String(st.queue[i]["verb"])
			counts[v] = int(counts.get(v, 0)) + 1
			if i >= 2 and v == String(st.queue[i - 1]["verb"]) and v == String(st.queue[i - 2]["verb"]):
				triple = true
	_check(not triple, "level 1: never the same verb three in a row")
	_check(int(counts.get("code", 0)) > int(counts.get("answer", 0)) and int(counts.get("answer", 0)) > int(counts.get("hide", 0)), "level 1: NHẬP MÃ drawn most, GIẤU least (%s)" % str(counts))
	# code: time out costs a life
	_force("code")
	_tick_s(4.0)
	_check(st.lives == 2 and st.fails[-1] == "Hết giờ", "code: time out loses a life")
	# nod on the beats
	_force("nod")
	var bl: float = st._beat_len()
	for k: int in range(1, 4):
		_run_until(func() -> bool: return float(st.cur.get("t", 0.0)) >= float(k) * bl, 3.0)
		_key(KEY_SPACE)
	_check(st.passed == 1, "nod: three beats pass")
	_force("nod")
	_tick_s(0.3)
	_key(KEY_SPACE)
	_tick_s(0.1)
	_key(KEY_SPACE)
	_check(st.lives == 2, "nod: two off-beat nods fail")
	# nod: the drum and the dots fall on the targets (count-in at 0, dot k at k beats), a press on dot 1 is good
	_force("nod")
	_run_until(func() -> bool: return st.drum_at.size() >= 5 or st.phase != REQ, 6.0)
	var drum_ok: bool = st.drum_at.size() == 5
	for k: int in st.drum_at.size():
		drum_ok = drum_ok and st.drum_at[k] >= float(k) * bl - 0.0001 and st.drum_at[k] <= float(k) * bl + DT + 0.0001
	_check(drum_ok, "nod: drums on the beat targets (%s, beat %.3f)" % [str(st.drum_at), bl])
	_force("nod")
	_run_until(func() -> bool: return st.drum_at.size() >= 2, 3.0)
	_key(KEY_SPACE)
	_check(int(st.cur["good"]) == 1 and int(st.cur["bad"]) == 0, "nod: a press when dot 1 lights is on the beat")
	# hide before the turn / too late
	_force("hide")
	_key(KEY_F)
	_check(st.passed == 1, "hide: [F] passes")
	_force("hide")
	_tick_s(float(st.cur["turn_at"]) + 0.7)
	_check(st.lives == 2, "hide: no [F] before she turns fails")
	# answer
	_force("answer")
	var right: int = int(st.cur["right"])
	_key([KEY_LEFT, KEY_UP, KEY_RIGHT][right])
	_check(st.passed == 1, "answer: the right option passes")
	_force("answer")
	_key([KEY_LEFT, KEY_UP, KEY_RIGHT][(int(st.cur["right"]) + 1) % 3])
	_check(st.lives == 2, "answer: a wrong option fails")
	# eat: hold only while her back is turned
	_force("eat")
	var careful: bool = _run_until(func() -> bool:
		st.bot_key(KEY_B, st.watch == "board")
		return st.passed == 1 or st.lives < 3, 8.0)
	st.bot_key(KEY_B, false)
	_check(careful and st.passed == 1, "eat: holding [B] only while she faces the board passes")
	_force("eat")
	st.bot_key(KEY_B, true)
	_run_until(func() -> bool: return st.lives < 3 or st.passed > 0, 8.0)
	st.bot_key(KEY_B, false)
	var held_ok: bool = st.passed == 1 and float(st.cur["faces"][0][0]) > K["EAT_NEED"]
	_check(st.lives == 2 or held_ok, "eat: holding through her turn fails (unless eaten before it)")
	# ring: own phone
	_force("ring")
	st.cur["mine"] = true
	_key(KEY_X)
	_check(st.passed == 0 and st.lives == 3, "ring: [X] before the ring does nothing")
	_run_until(func() -> bool: return bool(st.cur.get("rung", false)), 4.0)
	_key(KEY_X)
	_check(st.passed == 1, "ring: [X] on your ring passes")
	_force("ring")
	st.cur["mine"] = false
	_run_until(func() -> bool: return bool(st.cur.get("rung", false)), 4.0)
	_key(KEY_X)
	_check(st.lives == 2, "ring: [X] on the decoy fails")
	_force("ring")
	st.cur["mine"] = false
	_run_until(func() -> bool: return st.phase != REQ, 6.0)
	_check(st.passed == 1 and st.lives == 3, "ring: leaving the decoy alone passes")
	# relay
	_force("relay", 3)
	_type(String(st.cur["code"]))
	_check(st.passed == 1, "relay: typing the mouthed code passes")
	# copy
	_force("copy", 4)
	for i: int in 3:
		_key(KEY_A)
		_key(KEY_A)
	_check(st.passed == 0 and int(st.cur["presses"]) == 1, "copy: the same key twice counts once")
	for i: int in 5:
		_key(KEY_D if i % 2 == 0 else KEY_A)
	_check(st.passed == 1, "copy: six alternating presses pass")
	# grey banner
	_force("nod", 3, true)
	_key(KEY_SPACE)
	_check(st.lives == 2, "ĐỪNG GẬT ĐẦU: [Space] fails")
	_force("hide", 3, true)
	_run_until(func() -> bool: return st.phase != REQ, 6.0)
	_check(st.passed == 1 and st.lives == 3, "ĐỪNG GIẤU ĐIỆN THOẠI: doing nothing passes")
	# free miss
	_session(1, false, 555, {"class": "lop_hoc", "level": 1, "free_misses": 1})
	st.queue[0] = {"verb": "answer", "dont": false, "parts": ["answer"]}
	_run_until(func() -> bool: return st.phase == REQ, 5.0)
	_key([KEY_LEFT, KEY_UP, KEY_RIGHT][(int(st.cur["right"]) + 1) % 3])
	_check(st.lives == 3 and st.free_left == 0 and st.fails.size() == 1, "free miss forgives one failure")
	# combo: two parts in one timer
	_force("code", 4)
	st.queue[1] = {"verb": "code", "dont": false, "parts": ["code", "hide"]}
	_type(String(st.cur["code"]))
	_run_until(func() -> bool: return st.phase == REQ, 3.0)
	_type(String(st.cur["code"]))
	_check(String(st.cur["verb"]) == "hide" and st.phase == REQ, "combo: the second part follows")
	_key(KEY_F)
	_check(st.passed == 2, "combo: both parts pass as one request")
	# keys of verbs the level has not shown do nothing (level 1 has no [X] ring, no [B] eat)
	_force("hide", 1)
	_key(KEY_X)
	_key(KEY_B)
	_check(st.lives == 3 and st.phase == REQ and st.fails.is_empty(), "level 1: [X] and [B] do nothing")
	# combo: the second part gets its own time, not the leftover of the first
	_force("code", 4)
	st.queue[1] = {"verb": "code", "dont": false, "parts": ["code", "ring"]}
	_type(String(st.cur["code"]))
	_run_until(func() -> bool: return st.phase == REQ, 3.0)
	_tick_s(2.0)
	_type(String(st.cur["code"]))
	_check(String(st.cur["verb"]) == "ring" and is_equal_approx(float(st.cur["dur"]), st._part_dur("ring") * float(K["COMBO_K"])), "combo: the second part has its own time (%.2f)" % float(st.cur.get("dur", 0.0)))
	_check(float(st.cur["ring_at"]) + float(K["RING_WINDOW"]) <= float(st.cur["dur"]), "combo: the ring and its window fit in the part")
	# a failed roll call fails the class, lives left or not
	_force("boss", 1)
	_run_until(func() -> bool: return st.is_stage_ended, 14.0)
	_check(st.is_stage_ended and not st.won and st.lives == 2 and st.boss_failed, "boss: a timed-out roll call fails the class (lives %d)" % st.lives)
	# level 5: typing while her gaze is on the desk fails
	_force("code", 5)
	st.gaze_state = "on"
	st.gaze_t = 0.0
	_key(String(st.cur["code"]).unicode_at(0))
	_check(st.lives == 2 and st.fails[-1] == "Cô đang nhìn đúng bàn bạn", "level 5: a quiet action under her gaze fails")
	sm.set("story_context", {})


# ---------------------------------------------------------------------------
# BOTS
# ---------------------------------------------------------------------------
## One bot: react (s), wrong (rate), nod_sd (s), type_s (s per character). Drive with step() every tick.
class Bot:
	var react: float
	var wrong: float
	var nod_sd: float
	var type_s: float
	var rng := RandomNumberGenerator.new()
	var st
	var REQ: int
	var quiet: Array
	var chars: String
	var key: String = ""
	var b: Dictionary = {}
	var held: bool = false
	var gaze_seen: float = -1.0

	func _init(s: Variant, k: Dictionary, r: float, w: float, sd: float, ts: float, seed_v: int) -> void:
		st = s
		REQ = int(k["Phase"]["REQ"])
		quiet = k["QUIET"]
		chars = k["CODE_CHARS"]
		react = r
		wrong = w
		nod_sd = sd
		type_s = ts
		rng.seed = seed_v

	func _press(k: int) -> void:
		st.bot_key(k, true)
		st.bot_key(k, false)

	func _hold(on: bool) -> void:
		if on != held:
			held = on
			st.bot_key(KEY_B, on)

	func _wrong_char(c: String) -> String:
		var x: String = c
		while x == c:
			x = chars[rng.randi_range(0, chars.length() - 1)]
		return x

	func step() -> void:
		if st.phase != REQ or st.cur.is_empty():
			_hold(false)
			return
		var c: Dictionary = st.cur
		var k: String = "%d/%d" % [st.req_i, int(st.req.get("part", 0))]
		var v: String = String(c["verb"])
		var t: float = float(c["t"])
		if k != key:
			key = k
			b = {"next": react, "done": false, "seen": -1.0}
			if v == "nod":
				b["at"] = []
				b["heard"] = 0
			if v == "boss" and (c["msg"] as Array).size() > 0:
				b["next"] = react + 0.6       # finding the friend's message among the decoys
			if v == "answer":
				b["next"] = react + 0.5       # reading the question
		# level 5: pause the quiet actions once the head turn is noticed
		if bool(st.cfg["aisle"]):
			if st.gaze_state == "off":
				gaze_seen = -1.0
			elif gaze_seen < 0.0:
				gaze_seen = st.clock
			var noticed: bool = st.gaze_state == "on" or (st.gaze_state == "tell" and st.clock - gaze_seen >= react)
			if noticed and quiet.has(v) and not bool(c["dont"]):
				_hold(false)
				return
		if bool(c["dont"]):
			if not bool(b["done"]) and t >= react:
				b["done"] = true
				if rng.randf() < wrong:
					match v:
						"code":
							_press(KEY_Q)
						"nod":
							_press(KEY_SPACE)
						"hide":
							_press(KEY_F)
						"ring":
							_press(KEY_X)
						"copy":
							_press(KEY_A)
			return
		match v:
			"code", "relay", "boss":
				if t >= float(b["next"]):
					var code: String = String(c["code"])
					var typed: String = String(c["typed"])
					var ch: String = code[typed.length()]
					if rng.randf() < wrong:
						ch = _wrong_char(ch)
						b["next"] = t + type_s + react   # notices the cleared input
					else:
						b["next"] = t + type_s
					_press(ch.unicode_at(0))
			"nod":
				# by ear: every drum it hears (the count-in, then dots 1 to 3) plans a press one beat later (the level's
				# tempo), with the bot's timing noise; it never reads the stage's beat targets
				var at: Array = b["at"]
				var drums: PackedFloat32Array = st.drum_at
				while int(b["heard"]) < drums.size():
					var heard: float = drums[int(b["heard"])]
					b["heard"] = int(b["heard"]) + 1
					if int(b["heard"]) > 4:
						continue
					var e: float = rng.randfn(0.0, nod_sd)
					if rng.randf() < wrong:
						e += 0.3 if rng.randf() < 0.5 else -0.3
					at.append(heard + st._beat_len() + e)
				while not at.is_empty() and t >= float(at[0]):
					at.pop_front()
					_press(KEY_SPACE)
					if st.phase != REQ or st.cur != c:
						return
			"hide":
				# a slip is a missed turn: it reads the banner too late and never hides in time
				if not b.has("slip"):
					b["slip"] = rng.randf() < wrong
				if t >= float(b["next"]) and not bool(b["slip"]):
					_press(KEY_F)
			"answer":
				if not bool(b["done"]) and t >= float(b["next"]):
					b["done"] = true
					var r: int = int(c["right"])
					if rng.randf() < wrong:
						r = (r + rng.randi_range(1, 2)) % 3
					_press([KEY_LEFT, KEY_UP, KEY_RIGHT][r])
			"eat":
				# holds once her back is seen turned, lets go `react` after her head starts to turn (late on a wrong)
				var safe: bool = st.watch == "board" if not bool(st.cfg["aisle"]) else st.gaze_state == "off"
				if safe:
					b["seen"] = -1.0
					_hold(t >= react)
				else:
					if float(b["seen"]) < 0.0:
						b["seen"] = t
						b["late"] = rng.randf() < wrong
					var let_go: float = react + (0.4 if bool(b.get("late", false)) else 0.0)
					if t - float(b["seen"]) >= let_go:
						_hold(false)
			"ring":
				if bool(c["rung"]):
					if float(b["seen"]) < 0.0:
						b["seen"] = t
						b["miss"] = rng.randf() < wrong
					if not bool(b["done"]) and t - float(b["seen"]) >= react:
						b["done"] = true
						var mine: bool = bool(c["mine"])
						if mine and not bool(b["miss"]):
							_press(KEY_X)
						elif not mine and bool(b["miss"]):
							_press(KEY_X)
			"copy":
				if t >= float(b["next"]):
					b["next"] = t + type_s
					var last: String = String(c["last_key"])
					var want: int = KEY_D if last == "A" else KEY_A
					if rng.randf() < wrong:
						want = KEY_A if last == "A" else KEY_D
					_press(want)


func _play(bot: Bot, max_s: float = 200.0) -> Dictionary:
	var t: float = 0.0
	while not st.is_stage_ended and t < max_s:
		bot.step()
		st._tick(DT)
		t += DT
	bot._hold(false)
	return st.result


func _test_careful_wins() -> void:
	for lv: int in range(1, 6):
		_session(lv, false, 900 + lv)
		var bot := Bot.new(st, K, 0.2, 0.0, 0.0, 0.1, 42 + lv)
		var r: Dictionary = _play(bot)
		_check(bool(r.get("won", false)) and String(r.get("rank", "")) == "S", "careful bot wins level %d with S (%s, fails %s)" % [lv, str(r), str(st.fails)])
	sm.set("story_context", {})


func _test_card() -> void:
	# the real path: not sim, the card through StageShell
	st.sim = false
	_session(1, false, 77)
	var bot := Bot.new(st, K, 0.2, 0.0, 0.0, 0.1, 5)
	_play(bot)
	for i: int in 6:
		await process_frame
	var last: Dictionary = StageShell.last
	_check(String(last.get("result", "")) == "win" and String(last.get("headline", "")).begins_with("QUA MÔN"), "card: win through the shell (%s)" % str(last.get("headline", "")))
	var texts: String = " | ".join(PackedStringArray(last.get("texts", [])))
	_check(texts.contains("Kiên nhẫn của cô còn: 3/3"), "card: the patience line (%s)" % texts)
	_check(texts.contains("Yêu cầu đạt: 10/10"), "card: requests passed")
	_check(texts.contains("[Enter] MÀN TIẾP"), "card: next stage action")
	# [R] replays in place: the same stage node, a fresh session, no scene reload
	var before: int = st.get_instance_id()
	_check(is_instance_valid(StageShell.last_card) and StageShell.last_card.run_action("R"), "card: [R] runs")
	_check(st.get_instance_id() == before and not st.is_stage_ended and st.phase == int(K["Phase"]["INTRO"]) and st.lives == st.max_lives and st.req_i == -1, "card: [R] restarts the session in place")
	await process_frame
	# all answers wrong: fails at zero patience
	_session(1, false, 78)
	for i: int in st.queue.size():
		st.queue[i] = {"verb": "answer", "dont": false, "parts": ["answer"]}
	var guard: float = 0.0
	while not st.is_stage_ended and guard < 60.0:
		if st.phase == REQ:
			_key([KEY_LEFT, KEY_UP, KEY_RIGHT][(int(st.cur["right"]) + 1) % 3])
		st._tick(DT)
		guard += DT
	for i: int in 6:
		await process_frame
	_check(st.is_stage_ended and not st.won and st.lost == 3, "all wrong: fail after three lives")
	_check(String(StageShell.last.get("result", "")) == "fail" and String(StageShell.last.get("headline", "")) == "TRƯỢT MÔN", "card: fail TRƯỢT MÔN (%s)" % str(StageShell.last.get("headline", "")))
	if is_instance_valid(StageShell.last_card):
		StageShell.last_card.queue_free()
	await process_frame
	st.sim = true


# ---------------------------------------------------------------------------
func _sims() -> void:
	var lost_mean: Dictionary = {}
	var fail_rate: Dictionary = {}
	for easy: bool in [false, true]:
		for lv: int in range(1, 6):
			var lost_sum: float = 0.0
			var fail_n: int = 0
			var ranks: Dictionary = {"S": 0, "A": 0, "B": 0, "C": 0, "fail": 0}
			var why: Dictionary = {}
			for s: int in SIMS:
				_session(lv, easy, 1000 * lv + s + (500 if easy else 0))
				var bot := Bot.new(st, K, 0.35, 0.10, 0.09, 0.12, 77 * s + lv)
				var r: Dictionary = _play(bot)
				lost_sum += float(st.lost)
				if not bool(r.get("won", false)):
					fail_n += 1
					ranks["fail"] += 1
				else:
					ranks[String(r["rank"])] += 1
				for f: String in st.fails:
					why[f] = int(why.get(f, 0)) + 1
			var key: String = "%s/%d" % ["de" if easy else "thuong", lv]
			lost_mean[key] = lost_sum / float(SIMS)
			fail_rate[key] = float(fail_n) / float(SIMS)
			print("SIM %s level %d: lives lost %.2f, fail %d%%, ranks %s, causes %s" % ["Dễ" if easy else "Thường", lv,
				lost_mean[key], roundi(fail_rate[key] * 100.0), str(ranks), str(why)])
	# the tuning bounds (spec 8.3 aims at two lives at level 1 on Thường; fix round 2026-11-19: weighted level 1 draws,
	# the roll call's first wrong character costs a life on Thường, measured 1.90 with fail 38 % at 40 sessions, see the
	# plan's fix round): Dễ kinder by fail rate, later levels not easier
	_check(float(lost_mean["thuong/1"]) >= 1.7 and float(lost_mean["thuong/1"]) <= 2.3, "sloppy bot loses about 2 lives at level 1 on Thường (%.2f)" % float(lost_mean["thuong/1"]))
	_check(float(fail_rate["thuong/1"]) <= 0.45, "level 1 Thường: the sloppy bot passes most sessions (%.2f)" % float(fail_rate["thuong/1"]))
	for lv: int in range(1, 6):
		_check(float(fail_rate["de/%d" % lv]) <= float(fail_rate["thuong/%d" % lv]) + 0.05, "Dễ no harder than Thường at level %d" % lv)
	_check(float(lost_mean["thuong/5"]) >= float(lost_mean["thuong/1"]), "level 5 no easier than level 1")


func _end() -> void:
	Progress.reset_for_test()
	TmpUser.cleanup()
	if fails.is_empty():
		print("SUCCESS: test_stage3_classroom")
		quit(0)
	else:
		print("FAILED: test_stage3_classroom (%d)" % fails.size())
		quit(1)
