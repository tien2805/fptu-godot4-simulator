# File: res://tests/test_stage6_capstone.gd
# Headless test of Màn 6 "Đồ án Capstone" (Wave 11 stream stages2, spec 8.6): TypingCore's cards, tokens and twins, the
# five levels' numbers and Dễ's, the cards (the fight stands still, [1] [2] [3], each card's effect, the first one when
# none is picked), the tokens (typable, a space inside, double damage), the decoy block, the two phone calls, the
# council's questions, the two push commands, what a mistake costs, a pass and a fail report through StageShell and the
# retry in place. Then the clean typist (tests/support/stage6_bot.gd) wins every level on Thường, and the sloppy one plays
# three fights on Thường and on Dễ.
# Run:  bash tools/gdtest.sh tests/test_stage6_capstone.gd
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")
const Bot: Script = preload("res://tests/support/stage6_bot.gd")
const DT: float = 1.0 / 60.0
enum St { INTRO, BATTLE, GIT, FINAL_PUSH, WIN, LOSE, MEMORY }

var st: Node3D
var keys: RefCounted
var fails: Array[String] = []


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  FAIL ", msg)
	return ok


func _initialize() -> void:
	print("== test_stage6_capstone")
	_run.call_deferred()


func _type(s: String) -> void:
	for ch: String in s:
		keys.call("type_char", ch)


func _tap(code: int) -> void:
	keys.call("key", code)


## The fight at level lv, at clock second `at_s`, no words in the air.
func _fight(lv: int, at_s: float = 0.0) -> void:
	st.call("restart_at", lv, at_s, 11)
	st.set("state", St.BATTLE)
	st.set("spawn_timer", 999.0)


func _word(w: String, lane: int = 0, y: float = 0.1) -> Dictionary:
	var b: Dictionary = {"word": w, "lane": lane, "y": y, "dead": false}
	b["node"] = st.call("_make_bullet_node", b)
	(st.get("bullets") as Array).append(b)
	return b


## Past the 0.5 s in which a new conflict takes no key.
func _unlock() -> void:
	for i: int in 32:
		st.call("_process", DT)


func _run() -> void:
	Progress.reset_for_test()
	Progress.path = TmpUser.file("s6_profile.cfg")
	root.get_node("StageManager").set("story_context", {})
	st = (load("res://scenes/Stage6_CapstoneBoss.tscn") as PackedScene).instantiate()
	root.add_child(st)
	st.set_process(false)
	await process_frame
	keys = Bot.new(st, 1, true)
	_core()
	_levels()
	_cards()
	_half_word()
	_digit_keys()
	_tokens()
	_phone_and_git()
	_call_dropped()
	_council()
	_ends()
	_mistakes()
	await _bot_runs()
	await _sloppy_runs()
	StageShell.force_level = 0
	Difficulty.set_easy(false)
	Progress.reset_for_test()
	TmpUser.cleanup()
	Engine.time_scale = 1.0
	if fails.is_empty():
		print("✅ SUCCESS: CARDS, TOKENS, DECOY, TWO CALLS, THE COUNCIL AND THE DOUBLE PUSH; THE CLEAN TYPIST WINS EVERY LEVEL")
	else:
		print("❌ FAILED: %d checks: %s" % [fails.size(), " | ".join(PackedStringArray(fails))])
	quit(0 if fails.is_empty() else 1)


func _core() -> void:
	for w: String in TypingCore.TOKENS:
		_check(TypingCore.typable(w) and TypingCore.is_token(w) and TypingCore.shape_k(w) == 2, "token %s can be typed" % w)
	_check(not TypingCore.typable("a[0]") and TypingCore.shape_k("bug") == 1, "no [ or ], a plain word counts once")
	for q: Dictionary in st.get_script().get_script_constant_map()["QUESTIONS"]:
		_check(TypingCore.typable(String(q["word"])) and not String(q["word"]).contains(" "), "the council's word %s can be typed" % q["word"])
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var h: Array[String] = TypingCore.deal_cards(3, ["pair"], rng)
	_check(h.size() == 3 and not h.has("pair") and h[0] != h[1] and h[1] != h[2] and h[0] != h[2], "three different cards, none taken before")
	_check(is_equal_approx(TypingCore.fall_k(["review"], 1, 1), 0.8) and is_equal_approx(TypingCore.fall_k(["review"], 2, 1), 1.0), "Code review: only the player's lane")
	_check(TypingCore.self_pops(["caffeine"], "null", 0.5) and not TypingCore.self_pops(["caffeine"], "error", 0.9) and not TypingCore.self_pops([], "null", 0.9), "Caffeine: words of 4 letters or fewer")


func _levels() -> void:
	var gap: float = INF
	for lv: int in range(1, 6):
		_fight(lv)
		_check(float(st.call("gap_k")) < gap, "level %d spawns faster" % lv)
		gap = st.call("gap_k")
		_check(is_equal_approx((st.call("rank_thresholds") as Vector3).x, roundf(2600.0 * (1.0 + 0.08 * (lv - 1)))) , "level %d: S at %d" % [lv, int((st.call("rank_thresholds") as Vector3).x)])
		_check(int(st.call("conflict_count")) == (4 if lv >= 4 else 3) and bool(st.call("has_decoy")) == (lv >= 4) and int(st.call("phone_calls")) == (2 if lv >= 4 else 1), "level %d: conflicts, decoy, calls" % lv)
		_check(bool(st.call("has_cards")) == (lv >= 2) and bool(st.call("has_tokens")) == (lv >= 3) and int(st.call("question_count")) == (2 if lv >= 5 else 0), "level %d: cards, tokens, questions" % lv)
		var normal: Array = [st.call("gap_k"), st.call("fall_k"), st.call("time_k")]
		Difficulty.set_easy(true)
		_check(float(st.call("gap_k")) > float(normal[0]) and float(st.call("fall_k")) > float(normal[1]) and float(st.call("time_k")) > float(normal[2]), "level %d: Dễ spawns, falls and runs slower" % lv)
		Difficulty.set_easy(false)
	_check(is_equal_approx(float(st.call("boss_max_hp")), 2000.0), "level 5: the boss has 2 000 HP")
	_check((st.get("council") as Node3D).visible, "level 5: the council stands by the boss")


func _cards() -> void:
	_fight(1, 31.0)
	st.call("_process", DT)
	_check((st.get("hand") as Array).is_empty(), "level 1: no cards")
	_fight(2, 30.1)
	var w: Dictionary = _word("deadlock")
	_type("dea")
	st.call("_process", DT)
	_check((st.get("hand") as Array).size() == 3 and (st.get("card_panel") as Control).visible, "level 2: three cards at 30 s")
	var left: float = st.get("time_left")
	var y: float = w["y"]
	_type("x")
	for i: int in 60:
		st.call("_process", DT)
	_check(is_equal_approx(left, float(st.get("time_left"))) and is_equal_approx(y, float(w["y"])) and int(st.get("typos")) == 0 and st.get("typed") == "dea", "the fight stands still, letters wait")
	for i: int in 70:
		st.call("_process", DT)
	_check(float(st.get("time_left")) < left and (st.get("hand") as Array).size() == 3 and not (st.get("card_panel") as Control).visible, "after 2 s it goes on, the cards still open")
	_type("dlock")
	_check(bool(w["dead"]), "the half typed word is finished")
	st.set("hand", ["review", "extension", "pair"] as Array[String])
	left = st.get("time_left")
	_tap(KEY_2)
	_check((st.get("cards") as Array) == ["extension"] and is_equal_approx(float(st.get("time_left")), left + 5.0) and (st.get("hand") as Array).is_empty(), "[2] takes the second card: +5 s")
	# not picked: the first one
	st.set("hand", ["caffeine", "review", "pair"] as Array[String])
	st.set("card_hold", 0.01)
	st.call("_process", DT)
	_check((st.get("cards") as Array).has("caffeine"), "no pick: the first card")
	var c: Dictionary = _word("null", 3, 0.6)
	var hp: float = st.get("boss_hp")
	st.call("_process", DT)
	_check(bool(c["dead"]) and float(st.get("boss_hp")) < hp, "Caffeine: a short word blows up by itself")
	# Pair programming: two lanes, one word clears both
	st.set("hand", ["pair"] as Array[String])
	_tap(KEY_1)
	var lanes: Array = st.get("pair_lanes")
	_check(lanes.size() == 2 and absi(int(lanes[0]) - int(lanes[1])) == 1, "Pair programming: two neighbouring lanes")
	var a: Dictionary = _word("segfault", lanes[0])
	var b: Dictionary = _word("segfault", lanes[1])
	_type("segfault")
	_check(bool(a["dead"]) and bool(b["dead"]), "typed once, both words go")
	st.set("time_left", float(st.get("battle_len")) - 60.1)
	st.call("_process", DT)
	_check((st.get("hand") as Array).size() == 1 and int(st.get("cards_dealt")) == 2, "a second hand at 60 s, only cards not taken")
	# a digit in a word is a letter while something is typed
	_fight(3)
	st.set("hand", ["review", "extension", "pair"] as Array[String])
	_word("x=1")
	_type("x=1")
	_check((st.get("cards") as Array).is_empty() and int(st.get("words_destroyed")) == 1, "a digit inside a word does not pick a card")


## The cards come by the clock, so a word is often half typed: a digit still takes the card and the word goes on.
func _half_word() -> void:
	for in_pause: bool in [true, false]:
		_fight(2, 30.1)
		var w: Dictionary = _word("deadlock")
		_type("dea")
		st.set("combo", 10)
		st.call("_process", DT)
		if not in_pause:
			for i: int in 130:
				st.call("_process", DT)
			_check(float(st.get("card_pause")) <= 0.0 and (st.get("hand") as Array).size() == 3, "the fight goes on, the cards are open")
		var id: String = (st.get("hand") as Array)[1]
		_tap(KEY_2)
		var where: String = "in the pause" if in_pause else "after the pause"
		_check((st.get("cards") as Array) == [id] and st.get("typed") == "dea" and int(st.get("typos")) == 0 and int(st.get("combo")) == 10, "\"dea\" typed, [2] %s takes the card, no typo" % where)
		_type("dlock")
		_check(bool(w["dead"]), "the half typed word is finished after the pick %s" % where)


## [1] [2] [3] by the key's place: the letter does not matter, and a release without a press counts (an input tool
## swallowed the press). A normal press and release count once.
func _digit_keys() -> void:
	var held: Array[int] = []
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_KP_2
	ev.keycode = KEY_UNKNOWN
	ev.unicode = 233
	ev.pressed = true
	_check(TypingCore.digit_key(ev, held) == 1, "the keypad's 2, whatever letter comes with it")
	ev.pressed = false
	_check(TypingCore.digit_key(ev, held) == -1 and TypingCore.digit_key(ev, held) == 1, "a release after its press is nothing, one without is the press")
	_fight(2)
	st.set("hand", ["review", "extension", "pair"] as Array[String])
	st.get("_held").clear()
	ev.physical_keycode = KEY_3
	st.call("_unhandled_input", ev)
	_check((st.get("cards") as Array) == ["pair"], "a swallowed [3] still takes the third card")


func _tokens() -> void:
	_fight(3, 61.0)
	st.set("cards_dealt", 2)
	var plain: int = 0
	var tokens: int = 0
	for i: int in 400:
		st.call("_spawn_bullet", 3)
		var b: Dictionary = (st.get("bullets") as Array).pop_back()
		(b["node"] as Node).free()
		if TypingCore.is_token(String(b["word"])):
			tokens += 1
		else:
			plain += 1
	st.call("_process", DT)
	st.call("_process", DT)
	_check((st.get("log_lines") as Array).filter(func(l: String) -> bool: return l.contains("sát thương x2")).size() == 1, "wave 3 says once what a blue word does")
	_check(absf(float(tokens) / 400.0 - 0.3) < 0.08, "wave 3: %d of 400 words are tokens" % tokens)
	var hp: float = st.get("boss_hp")
	_word("git rebase -i")
	_type("git rebase -i")
	var hit: float = hp - float(st.get("boss_hp"))
	_check(is_equal_approx(hit, 2.0 * float(TypingCore.damage("git rebase -i", true, 1))), "a token is typed with its spaces, double damage (%d)" % int(hit))


func _phone_and_git() -> void:
	_fight(4)
	for call_n: int in 2:
		st.set("phone_cd", 0.0)
		st.call("_select_member", 3)
		_tap(KEY_ENTER)
		_check(bool(st.get("phone_active")), "call %d rings" % (call_n + 1))
		for i: int in 14:
			_tap(KEY_SPACE)
		_check(bool((st.get("members") as Array)[3]["awake"]) == (call_n == 1), "call %d: awake only after the second" % (call_n + 1))
	st.call("_start_git_phase")
	var cs: Array = st.get("conflicts")
	_check(cs.size() == 5 and cs.filter(func(c: Dictionary) -> bool: return int(c["correct"]) == KEY_DOWN).size() == 1, "four conflicts and a decoy")
	var hp: float = st.get("boss_hp")
	for ch: int in [KEY_A, KEY_D, KEY_S, KEY_LEFT]:
		_tap(ch)
	_check(int(st.get("conflict_idx")) == 0, "a conflict that just opened takes no key")
	_unlock()
	_tap(KEY_S)
	_check(int(st.get("conflict_idx")) == 0, "[S] is a letter, it never skips")
	for c: Dictionary in cs:
		_unlock()
		if int(c["correct"]) == KEY_DOWN:
			_check(c["head"] == c["theirs"], "both sides of the decoy are the same")
			hp = st.get("boss_hp")
			_tap(KEY_DOWN)
			_check(is_equal_approx(hp, float(st.get("boss_hp"))), "[↓] skips the decoy")
		else:
			_tap(int(c["correct"]))
	_check(int(st.get("conflicts_right")) == 5 and int(st.get("state")) == St.FINAL_PUSH, "all right: the push")
	_type("git push origin main")
	_check(int(st.get("state")) == St.WIN, "level 4: one command wins")


func _call_dropped() -> void:
	for ask: bool in [false, true]:
		_fight(5)
		st.call("_select_member", 3)
		_tap(KEY_ENTER)
		_check(bool(st.get("phone_active")), "the phone rings")
		if ask:
			st.call("_ask_memory", func() -> void: st.set("state", St.BATTLE))
		else:
			st.call("_start_git_phase")
		_check(not bool(st.get("phone_active")) and not (st.get("phone_panel") as Control).visible and float(st.get("phone_cd")) <= 0.0, "the call ends when the %s opens" % ("question" if ask else "Git phase"))
	# and the push's spaces are typed
	st.call("_start_final_push")
	_type("git push")
	_check(st.get("typed") == "git push" and int(st.get("typos")) == 0, "[Space] types in the push")


func _council() -> void:
	_fight(5, 20.1)
	st.call("_process", DT)
	_check(int(st.get("state")) == St.MEMORY and (st.get("mem_panel") as Control).visible, "level 5: a question at 20 s")
	var word: String = String((st.get("mem") as Dictionary)["word"])
	_check((st.get("mem_word") as Label).text == word, "the word shows")
	_type("abc")
	_check(st.get("mem_typed") == "", "nothing can be typed while it shows")
	for i: int in 125:
		st.call("_process", DT)
	_check(not (st.get("mem_word") as Label).text.contains(word), "after 2 s it is gone")
	var hp: float = st.get("boss_hp")
	_type(word)
	_check(int(st.get("mem_right")) == 1 and int(st.get("state")) == St.BATTLE and float(st.get("boss_hp")) < hp, "typed from memory: right, the fight goes on")
	# the right answer submits by itself: the [Enter] after it does nothing, a later one is the skill again
	_check(not (st.get("mem_ask") as Label).text.contains("[Enter]"), "the question does not ask for [Enter]")
	var leader: Dictionary = (st.get("members") as Array)[0]
	_tap(KEY_ENTER)
	_check(int(st.get("active_idx")) == 0 and float(leader["cd_left"]) <= 0.0, "[Enter] right after the answer fires no skill")
	for i: int in 40:
		st.call("_process", DT)
	_tap(KEY_ENTER)
	_check(float(leader["cd_left"]) > 0.0, "[Enter] 0.6 s later is the skill again")
	st.call("_start_git_phase")
	for c: Dictionary in st.get("conflicts"):
		_unlock()
		_tap(int(c["correct"]))
	_check(int(st.get("state")) == St.MEMORY, "the question not reached is asked before the push")
	for i: int in 125:
		st.call("_process", DT)
	var team: float = (st.get("members") as Array)[0]["hp"]
	_type("sai")
	_tap(KEY_ENTER)
	_check(int(st.get("mem_right")) == 1 and float((st.get("members") as Array)[0]["hp"]) < team and int(st.get("state")) == St.FINAL_PUSH, "a wrong answer hurts the team, then the push")
	_type("git push origin main")
	_check(int(st.get("state")) == St.FINAL_PUSH and int(st.get("final_idx")) == 1, "the first command is not enough")
	st.call("_next_final")
	_type("git tag v1.0")
	_check(int(st.get("state")) == St.WIN, "the second command wins")


func _ends() -> void:
	_fight(1)
	st.set("time_left", 0.001)
	st.call("_process", DT)
	_check(int(st.get("state")) == St.LOSE and String(StageShell.last.get("result", "")) == "fail", "23:59 fails through StageShell")
	st.call("shell_retry")
	_check(int(st.get("state")) == St.INTRO and is_equal_approx(float(st.get("boss_hp")), float(st.call("boss_max_hp"))) and (st.get("bullets") as Array).is_empty() and root.get_node("StageManager").get("typing_mode"), "the retry starts the fight in place")
	# Linh's free miss
	st.set("state", St.BATTLE)
	st.set("free_left", 1)
	st.call("_bullet_hits_bottom", _word("bug", 1))
	_check(int(st.get("hits_taken")) == 0, "Linh's free miss: the first word that lands does nothing")
	st.call("_bullet_hits_bottom", _word("bug", 1))
	_check(int(st.get("hits_taken")) == 1, "the second one hurts")


## What a mistake costs: a typo the combo, a wrong conflict HP, two people down the fight.
func _mistakes() -> void:
	_fight(1)
	_word("deadlock")
	st.set("combo", 10)
	_type("dq")
	_check(int(st.get("combo")) == 0 and int(st.get("typos")) == 1 and st.get("typed") == "", "a typo clears the combo and the word")
	st.call("_start_git_phase")
	_unlock()
	var team: Array = st.get("members")
	var hp: float = team[0]["hp"]
	var boss: float = st.get("boss_hp")
	_tap(KEY_LEFT if int((st.get("conflicts") as Array)[0]["correct"]) == KEY_RIGHT else KEY_RIGHT)
	_check(is_equal_approx(float(team[0]["hp"]), hp - 25.0) and is_equal_approx(float(st.get("boss_hp")), boss) and int(st.get("conflicts_right")) == 0, "a wrong conflict costs the team 25 HP and the boss nothing")
	_fight(1)
	team = st.get("members")
	for lane: int in 2:
		_check(int(st.get("state")) == St.BATTLE, "the fight goes on with %d down" % lane)
		team[lane]["hp"] = 1.0
		st.call("_bullet_hits_bottom", _word("bug", lane))
	_check(int(st.get("state")) == St.LOSE and String(StageShell.last.get("result", "")) == "fail", "two people down lose the fight")


## The sloppy bot of tests/sim_stage6_capstone.gd, three short looks a difficulty: every fight ends, Dễ is no harder.
func _sloppy_runs() -> void:
	var lost: Array[int] = [0, 0]
	for easy: int in 2:
		Difficulty.set_easy(easy == 1)
		for lv: int in [1, 3, 5]:
			st.call("restart_at", lv, 0.0, 700 + lv)
			var bot: RefCounted = Bot.new(st, 80 + lv)
			var steps: int = 0
			while int(st.get("state")) != St.WIN and int(st.get("state")) != St.LOSE and steps < 60 * 200:
				bot.call("step", DT)
				st.call("_process", DT)
				steps += 1
				if steps % 120 == 0:
					await process_frame
			Engine.time_scale = 1.0
			var won: bool = int(st.get("state")) == St.WIN
			lost[easy] += 0 if won else 1
			_check(won or int(st.get("state")) == St.LOSE, "level %d: the sloppy fight ends" % lv)
			print("  SLOPPY %s level %d: %s, %d typos, %d hits, time left %.1f" % ["Dễ" if easy == 1 else "Thường", lv, "won" if won else "lost", int(st.get("typos")), int(st.get("hits_taken")), float(st.get("time_left"))])
	Difficulty.set_easy(false)
	_check(lost[1] <= lost[0] and lost[1] <= 1, "Dễ is no harder than Thường (lost %d and %d of 3)" % [lost[1], lost[0]])


func _bot_runs() -> void:
	for lv: int in range(1, 6):
		var won: bool = false
		for attempt: int in 3:
			st.call("restart_at", lv, 0.0, 500 + lv * 10 + attempt)
			StageShell.last = {}
			var bot: RefCounted = Bot.new(st, 60 + attempt, true)
			var steps: int = 0
			while int(st.get("state")) != St.WIN and int(st.get("state")) != St.LOSE and steps < 60 * 200:
				bot.call("step", DT)
				st.call("_process", DT)
				steps += 1
				if steps % 120 == 0:
					await process_frame
			won = int(st.get("state")) == St.WIN
			if won:
				var guard: int = 0
				while StageShell.last.is_empty() and guard < 3000:    # the card comes after the win animation
					guard += 1
					await process_frame
				var texts: String = " | ".join(PackedStringArray(StageShell.last.get("texts", [])))
				print("  RUN level %d.%d: %s, score %d, rank %s: %s" % [lv, attempt, StageShell.last.get("headline", ""), int(StageShell.last.get("score", 0)), StageShell.last.get("rank", ""), texts])
				_check(String(StageShell.last.get("headline", "")) == "QUA MÔN!" and texts.contains("Nộp lúc") and (StageShell.last.get("actions", []) as Array).has("[Enter] MÀN TIẾP"), "level %d: the shell card" % lv)
				break
			print("  RUN level %d.%d: lost, boss %d, time left %.1f" % [lv, attempt, int(st.get("boss_hp")), float(st.get("time_left"))])
		_check(won, "level %d: the clean typist passes" % lv)
		Engine.time_scale = 1.0
