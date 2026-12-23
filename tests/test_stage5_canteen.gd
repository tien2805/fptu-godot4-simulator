# File: res://tests/test_stage5_canteen.gd
# Headless test of Màn 5 "Ca phụ căn tin" (Wave 11 stream stages2, spec 8.5): the tray rule (tilt_rate: only the player's
# speed and bumps, standing levels, [Shift] holds, soup x2, a stack x1.5), the five levels' numbers and Dễ's, the board
# of three tickets, the walkers' tell (stand, look, floor arrow, then go), the noted trays, the stack of two, Mr.T's
# ticket, the level 5 shop puzzle (exactly two baskets), the lunch in the bag (a class only, a full bag refuses), the
# key path (WASD, [Shift], [Space] through Input), a pass and a fail report through StageShell and the retry in place.
# Then the clean bot (tests/support/stage5_bot.gd) wins every level on Thường, and every goal is reachable on its grid; the
# sloppy one plays three shifts on Thường and on Dễ.
# Run:  bash tools/gdtest.sh tests/test_stage5_canteen.gd
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")
const Bot: Script = preload("res://tests/support/stage5_bot.gd")
const DT: float = 1.0 / 60.0

var st: Node3D
var S: Script
var sm: Node
var fails: Array[String] = []


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  FAIL ", msg)
	return ok


func _initialize() -> void:
	print("== test_stage5_canteen")
	_run.call_deferred()


func _level(lv: int, sd: int = 5) -> void:
	st.call("restart_at", lv, sd)


func _steps(n: int) -> void:
	for i: int in n:
		st.call("_process", DT)


func _run() -> void:
	Progress.reset_for_test()
	Progress.path = TmpUser.file("s5_profile.cfg")
	sm = root.get_node("StageManager")
	sm.set("story_context", {})
	st = (load("res://scenes/Stage5_Canteen.tscn") as PackedScene).instantiate()
	S = st.get_script()
	root.add_child(st)
	st.set_process(false)
	for i: int in 3:
		await physics_frame
	_rules()
	_levels()
	_tell()
	_notes_and_stack()
	_tickets()
	_way()
	_hold()
	_shop()
	_digit_keys()
	_counter_keys()
	await _keys()
	await _bot_runs()
	await _sloppy_runs()
	StageShell.force_level = 0
	Difficulty.set_easy(false)
	sm.set("story_context", {})
	Progress.reset_for_test()
	TmpUser.cleanup()
	Engine.time_scale = 1.0
	if fails.is_empty():
		print("✅ SUCCESS: THE TRAY, THE BOARD, FIVE LEVELS, THE SHOP AND THE BAG; THE CLEAN BOT WINS EVERY LEVEL")
	else:
		print("❌ FAILED: %d checks: %s" % [fails.size(), " | ".join(PackedStringArray(fails))])
	quit(0 if fails.is_empty() else 1)


func _rules() -> void:
	StageShell.force_level = 1
	var walk: float = st.call("tilt_rate", 1.0, 1.0)
	_check(walk > 0.0 and float(st.call("tilt_rate", 0.0, 1.0)) < 0.0, "walking tips the tray, standing levels it")
	_check(float(st.call("tilt_rate", 0.5, 2.0)) <= 0.0, "[Shift] holds even the soup")
	_check(float(st.call("tilt_rate", 0.0, 1.0, true)) < float(st.call("tilt_rate", 0.0, 1.0)), "[Space] levels faster than standing")
	_check(is_equal_approx(float(st.call("tilt_rate", 1.0, st.call("load_factor", 1, true))), walk * 2.0), "the soup tips twice as fast")
	_check(is_equal_approx(float(st.call("load_factor", 2, false)), 1.5), "two trays tip half as fast again")
	_check(int(st.call("tip_for", 3, 0.5, false)) > int(st.call("tip_for", 1, 0.5, false)), "the tip grows with the chain")
	# standing with a tray for 5 s: level, whatever the clock does (the old drift timer is gone)
	_level(1)
	st.call("_take_tray", (st.get("board") as Array)[0], true)
	for n: Dictionary in st.get("npcs"):
		(n["node"] as Node3D).position = Vector3(12.0, 0.0, 10.0)
		n["pause"] = 60.0
	_steps(300)
	_check(absf(float(st.get("tilt"))) < 0.01, "standing still the tray stays level (tilt %.1f)" % float(st.get("tilt")))
	# a bump tips it further, away from the walker
	st.set("tilt", 20.0)
	var w: Node3D = (st.get("npcs") as Array)[0]["node"]
	w.position = (st.get("player") as Node3D).position + Vector3(0.5, 0.0, 0.0)
	st.call("_bump", w)
	_check(absf(float(st.get("tilt"))) > 20.0 and int(st.get("bumps")) == 1, "a bump always tips it further")


func _levels() -> void:
	var want: Array = [[3, 14], [4, 14], [4, 14], [5, 21], [5, 21]]
	for lv: int in range(1, 6):
		_level(lv, 40 + lv)
		var q: Array = st.get("queue")
		_check(q.size() == int(want[lv - 1][0]) and (st.get("npcs") as Array).size() == int(want[lv - 1][1]), "level %d: %d tickets, %d walkers" % [lv, q.size(), (st.get("npcs") as Array).size()])
		_check((st.get("board") as Array).size() == 3, "level %d: three tickets on the board at once" % lv)
		var soup: int = q.filter(func(t: Dictionary) -> bool: return bool(t["soup"])).size()
		var notes: int = q.filter(func(t: Dictionary) -> bool: return String(t["note"]) != "").size()
		var vip: int = q.filter(func(t: Dictionary) -> bool: return bool(t["vip"])).size()
		_check(soup == (1 if lv >= 2 else 0) and notes == (3 if lv >= 3 else 0) and vip == (1 if lv >= 5 else 0), "level %d: soup %d, notes %d, Mr.T %d" % [lv, soup, notes, vip])
		_check(int(st.call("stack_max")) == (2 if lv >= 4 else 1), "level %d: trays at once" % lv)
		var normal: Array = [st.call("serve_time"), st.call("patience", 0), st.call("bump_tilt"), st.call("tilt_rate", 1.0, 1.0), st.call("shop_time"), st.call("lost_allowed")]
		Difficulty.set_easy(true)
		var easy: Array = [st.call("serve_time"), st.call("patience", 0), st.call("bump_tilt"), st.call("tilt_rate", 1.0, 1.0), st.call("shop_time"), st.call("lost_allowed")]
		Difficulty.set_easy(false)
		_check(easy[0] > normal[0] and easy[1] > normal[1] and easy[2] < normal[2] and easy[3] < normal[3] and easy[4] > normal[4] and easy[5] > normal[5], "level %d: Dễ gives more time and a calmer tray" % lv)
		if lv > 1:
			StageShell.force_level = lv - 1
			var below: Vector3 = st.call("rank_thresholds")
			StageShell.force_level = lv
			_check((st.call("rank_thresholds") as Vector3).x >= below.x, "level %d: the S score does not fall" % lv)
	StageShell.force_level = 5
	_check(is_equal_approx(float(st.call("patience", 0, true)), 20.0), "Mr.T's ticket is 20 s")
	StageShell.force_level = 4
	_check(is_equal_approx(float(int(st.call("walkers"))), 14.0 * 1.5), "rush hour: half as many walkers again")


## A walker stands, turns the head and shows the arrow for at least tell_s() before the first step.
func _tell() -> void:
	_level(1, 77)
	(st.get("player") as Node3D).position = Vector3(0.0, 0.0, 10.5)
	var told: Dictionary = {}
	var short_s: float = INF
	var starts: int = 0
	var npcs: Array = st.get("npcs")
	for i: int in 1200:
		var was: Array = npcs.map(func(n: Dictionary) -> Vector3: return (n["node"] as Node3D).position)
		st.call("_process_npcs", DT)
		for k: int in npcs.size():
			var n: Dictionary = npcs[k]
			var moved: bool = (n["node"] as Node3D).position.distance_to(was[k]) > 0.001
			if moved and told.has(k):
				starts += 1
				short_s = minf(short_s, float(i - int(told[k])) * DT)
				told.erase(k)
			elif not moved and (n["arrow"] as Node3D).visible and not told.has(k):
				told[k] = i
			elif moved and not (n["arrow"] as Node3D).visible:
				told.erase(k)
	_check(starts > 10 and short_s >= float(st.call("tell_s")) - 0.05, "every start is told %.2f s before (%d starts)" % [short_s, starts])


func _notes_and_stack() -> void:
	_level(4, 12)
	var p: Node3D = st.get("player")
	p.position = S.get_script_constant_map()["COUNTER_FRONT"]
	var noted: Dictionary = {}
	var i: int = 0
	for t: Dictionary in st.get("board"):
		if String(t["note"]) != "" and noted.is_empty():
			noted = t
			i = (st.get("board") as Array).find(t)
	if noted.is_empty():
		_check(false, "a noted ticket is on the board")
		return
	st.call("_number", i)
	st.call("_interact")
	var choice: Dictionary = st.get("choice")
	_check(not choice.is_empty() and (choice["opts"] as Array).size() == 3 and not String(choice["opts"][int(choice["right"])]).contains(String(noted["note"])), "three trays, the right one lacks the note")
	st.call("_number", (int(choice["right"]) + 1) % 3)
	_check((st.get("carry") as Array).size() == 1 and (st.get("choice") as Dictionary).is_empty(), "a tray is picked")
	p.position = st.call("table_pos", int(noted["no"]))
	st.call("_interact")
	_check(int(st.get("wrongs")) == 1 and int(st.get("orders_done")) == 0 and (st.get("carry") as Array).is_empty() and int(noted["state"]) == 1, "the wrong tray is refused, the ticket stays")
	# two trays at once
	p.position = S.get_script_constant_map()["COUNTER_FRONT"]
	var line: String = ""
	for k: int in 3:
		st.call("_interact")
		choice = st.get("choice")
		if not choice.is_empty():
			st.call("_number", int(choice["right"]))
		if (st.get("carry") as Array).size() == 2 and line == "":
			line = (st.get("prompt_label") as Label).text
	_check((st.get("carry") as Array).size() == 2 and float(st.call("load_k")) >= 1.5, "two trays at once, never three")
	_check(line.contains("chỉ bàn %d trước" % int((st.call("_next_drop") as Dictionary)["t"]["no"])), "two trays: the line says which table the arrow means")
	st.set("tilt", 99.9)
	st.set("bot", {"dir": Vector3.RIGHT})
	st.call("_spill")
	_check((st.get("carry") as Array).is_empty() and int(st.get("spills")) == 1 and int(st.get("chain")) == 0, "a spill drops both trays and the chain")


func _tickets() -> void:
	# each ticket has its own timer; one may run out on Thường, the second one fails the shift
	_level(1, 3)
	var b: Array = (st.get("board") as Array).duplicate()
	_check(float(b[0]["left"]) < float(b[1]["left"]) and float(b[1]["left"]) < float(b[2]["left"]), "three timers")
	b[0]["left"] = 0.01
	st.call("_process_tickets", DT)
	_check(int(st.get("lost")) == 1 and not bool(st.get("is_stage_ended")), "one ticket may run out")
	b[1]["left"] = 0.01
	st.call("_process_tickets", DT)
	_check(bool(st.get("is_stage_ended")) and String(StageShell.last.get("result", "")) == "fail" and " | ".join(PackedStringArray(StageShell.last["texts"])).contains("Giao đơn"), "the second fails the shift through StageShell")
	st.call("shell_retry")
	_check(not bool(st.get("is_stage_ended")) and int(st.get("lost")) == 0 and (st.get("board") as Array).size() == 3, "the retry starts the shift in place")
	# Linh's free miss: the first ticket is not counted
	sm.set("story_context", {"class": "ca_phu", "level": 1, "free_misses": 1})
	StageShell.force_level = 0
	st.call("start_session")
	(st.get("board") as Array)[0]["left"] = 0.01
	st.call("_process_tickets", DT)
	_check(int(st.get("lost")) == 0, "Linh's free miss: the first lost ticket is not counted")
	sm.set("story_context", {})
	# two trays delivered at once: both places on the board fill again
	_level(4, 9)
	for k: int in 2:
		var top: Dictionary = (st.get("board") as Array)[0]
		st.call("_take_tray", top, true)
		st.call("_deliver", (st.get("carry") as Array)[0])
	_check((st.get("board") as Array).size() == 1, "two tickets closed at once")
	for k: int in 110:
		st.call("_process_tickets", DT)
	_check((st.get("board") as Array).size() == 3, "both places fill again")
	# Mr.T: opens after the first delivery, the clocks stand still while the camera shows him, his loss fails at once
	_level(5, 9)
	var first: Dictionary = (st.get("board") as Array)[0]
	st.call("_take_tray", first, true)
	st.call("_deliver", (st.get("carry") as Array)[0])
	_check(int(st.get("orders_done")) == 1 and int(st.get("tips")) > 0, "a delivery pays a tip")
	for k: int in 60:
		st.call("_process_tickets", DT)
	_check(float(st.get("_cut_t")) > 0.0, "Mr.T sits down: the camera cut")
	var before: float = st.get("time_left")
	st.call("_process", DT)
	_check(is_equal_approx(before, float(st.get("time_left"))), "the clocks stand still in the cut")
	for t: Dictionary in (st.get("board") as Array).duplicate():
		if bool(t["vip"]):
			t["left"] = 0.01
	st.call("_process_tickets", DT)
	_check(bool(st.get("is_stage_ended")) and String(StageShell.last.get("result", "")) == "fail", "Mr.T may not wait")


## No table is on screen at the counter: the arrow at the feet, the pick-up line and the board say where to go.
func _way() -> void:
	_level(1, 3)
	var p: Node3D = st.get("player")
	p.position = S.get_script_constant_map()["COUNTER_FRONT"]
	var arrow: Node3D = st.get("way_arrow")
	_steps(1)
	_check(not arrow.visible, "no tray, no arrow")
	for no: int in S.get_script_constant_map()["TABLES"]:
		if no == 1:
			continue                         # Mr.T comes at level 5 only
		var t: Dictionary = {}
		for q: Dictionary in S.get_script_constant_map()["ORDERS"]:
			if int(q["no"]) == no:
				t = q.duplicate()
		t.merge({"left": 60.0, "patience": 60.0, "state": 1, "note": "", "vip": false})
		(st.get("board") as Array).assign([t])
		(st.get("carry") as Array).clear()
		st.call("_take_tray", t, true)
		_steps(1)
		var to: Vector3 = (st.call("table_pos", no) as Vector3) - p.position
		_check(arrow.visible and (-arrow.global_basis.z).normalized().dot(to.normalized()) > 0.99, "table %d: the arrow points to it" % no)
		var side: String = "bên phải" if (st.call("table_pos", no) as Vector3).x > 0.0 else "bên trái"
		_check((st.get("prompt_label") as Label).text.contains(side) and (((st.get("board_rows") as Array)[0] as Dictionary)["note"] as Label).text.contains(side), "table %d: the line and the board say %s" % [no, side])
	_steps(90)
	_check((st.get("camera") as Camera3D).is_position_in_frustum(p.global_position + Vector3(0.0, 0.1, 2.8)), "with a tray the camera shows 2.8 m of the way back (1.2 m without)")
	# a campus column behind the player: the camera goes past it, the arrow stays above the tray panel
	p.position = Vector3(-5.0, 0.0, -4.4)
	_steps(120)
	var cam: Camera3D = st.get("camera")
	var feet: Vector2 = cam.unproject_position(p.global_position)
	_check(cam.global_position.distance_to(p.global_position) > 5.0 and feet.y / cam.get_viewport().get_visible_rect().size.y < 0.77, "beside a column: camera %.1f m away, feet at %.2f of the screen" % [cam.global_position.distance_to(p.global_position), feet.y / cam.get_viewport().get_visible_rect().size.y])


## The clocks wait for the first key, 4 s at most; the mission line says how many tickets may be lost.
func _hold() -> void:
	for with_key: bool in [true, false]:
		st.call("start_session")
		var left: float = st.get("time_left")
		var t: Dictionary = (st.get("board") as Array)[0]
		_steps(120)
		_check(is_equal_approx(left, float(st.get("time_left"))) and is_equal_approx(float(t["left"]), float(t["patience"])), "2 s without a key: no clock has moved")
		if with_key:
			var ev := InputEventKey.new()
			ev.physical_keycode = KEY_E
			ev.pressed = true
			st.call("_unhandled_input", ev)
			_steps(2)
		else:
			_steps(130)
		_check(float(st.get("time_left")) < left and float(t["left"]) < float(t["patience"]), "the clocks run %s" % ("from the first key" if with_key else "after 4 s"))
	_check((st.get("mission_label") as Label).text.contains("mất 0/%d phiếu" % int(st.call("lost_allowed"))), "the mission line: %s" % (st.get("mission_label") as Label).text)


func _shop() -> void:
	var bot: RefCounted = Bot.new(st, 1, true)
	_check((bot.call("solutions", 50, 80, 60) as Array).size() == 2, "level 5's puzzle has exactly two baskets")
	for budget: int in [30, 40, 50]:
		_check((bot.call("solutions", budget, 50, 30) as Array).size() >= 2, "budget %dk can be solved" % budget)
	# in a class the lunch goes in the bag as real items; a full bag refuses the rest
	for full: bool in [false, true]:
		Progress.reset_for_test()
		Progress.path = TmpUser.file("s5_bag_%s.cfg" % str(full))
		sm.set("story_context", {"class": "ca_phu", "level": 5})
		StageShell.force_level = 5
		st.call("start_session")
		if full:
			for k: int in 3:
				Buffs.bag_add("banh_mi")
		st.call("_open_shop")
		_check(int(st.get("budget")) == 50 and int(st.get("target_energy")) == 80, "level 5: 50k, 80 energy")
		var sols: Array = bot.call("solutions", 50, 80, 60)
		var pick: int = 0
		for k: int in sols.size():
			for it: int in sols[k]:
				if String((S.get_script_constant_map()["SHOP_ITEMS"] as Array)[it]["id"]) == "banh_bao":
					pick = k
		bot.call("buy", pick)
		_check(bool(st.get("has_won")), "the basket is paid with the keys")
		var bag: PackedStringArray = Buffs.bag()
		if full:
			_check(not bag.has("banh_bao") and not bag.has("quai_thu") and int(st.get("bag_refused")) >= 1, "a full bag refuses the lunch")
		else:
			_check(bag.has("banh_bao") and int(st.get("bag_refused")) == 0, "the lunch is in the bag: %s" % str(bag))
		_check(" | ".join(PackedStringArray(StageShell.last.get("texts", []))).contains("Túi đồ"), "the card tells the bag")
	sm.set("story_context", {})
	StageShell.force_level = 1
	Progress.reset_for_test()
	Progress.path = TmpUser.file("s5_free.cfg")
	st.call("_pack_lunch")
	_check(Buffs.bag_free() == 3, "free play puts nothing in the bag")


## [1] [2] [3] as key events: a press, the keypad, a release whose press an input tool swallowed (VNI: [E] [1] = é).
func _digit_keys() -> void:
	_level(1, 8)
	var board: Array = st.get("board")
	for c: Array in [[KEY_2, true, 1], [KEY_2, false, 1], [KEY_KP_3, true, 2], [KEY_KP_3, false, 2], [KEY_1, false, 0]]:
		var ev := InputEventKey.new()
		ev.physical_keycode = c[0]
		ev.pressed = c[1]
		st.call("_unhandled_input", ev)
		_check(is_same(st.get("picked"), board[int(c[2])]), "key %d (%s) leaves ticket %d chosen" % [c[0], "down" if c[1] else "up", int(c[2]) + 1])


## [E] and [1] [2] [3] as key events: a ticket picked, its noted tray taken at the counter.
func _counter_keys() -> void:
	_level(3, 12)
	(st.get("player") as Node3D).position = S.get_script_constant_map()["COUNTER_FRONT"]
	var board: Array = st.get("board")
	var i: int = 0
	for k: int in board.size():
		if String(board[k]["note"]) != "":
			i = k
	_tap(KEY_1 + i)
	_tap(KEY_E)
	var choice: Dictionary = st.get("choice")
	if not _check(not choice.is_empty() and is_same(choice["t"], board[i]), "[%d] [E]: the three trays of ticket %d" % [i + 1, i + 1]):
		return
	_tap(KEY_1 + int(choice["right"]))
	var carry: Array = st.get("carry")
	_check(carry.size() == 1 and is_same(carry[0]["t"], board[i]) and bool(carry[0]["ok"]), "the digit takes the right tray")
	(st.get("player") as Node3D).position = st.call("table_pos", int(board[i]["no"]))
	_tap(KEY_E)
	_check(int(st.get("orders_done")) == 1 and carry.is_empty(), "[E] at the table delivers it")


func _tap(code: int) -> void:
	for down: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		ev.pressed = down
		st.call("_unhandled_input", ev)


func _press(code: int, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


## The real keys: [D] walks, [Shift] halves the speed with a tray, [Space] stands.
func _keys() -> void:
	_level(1, 8)
	st.call("_take_tray", (st.get("board") as Array)[0], true)
	var p: CharacterBody3D = st.get("player")
	_press(KEY_W, true)
	_steps(20)
	var full: float = Vector2(p.velocity.x, p.velocity.z).length()
	_press(KEY_SHIFT, true)
	_steps(20)
	var slow: float = Vector2(p.velocity.x, p.velocity.z).length()
	_press(KEY_SPACE, true)
	_steps(20)
	var stand: float = Vector2(p.velocity.x, p.velocity.z).length()
	for code: int in [KEY_W, KEY_SHIFT, KEY_SPACE]:
		_press(code, false)
	_check(full > 2.5 and is_equal_approx(slow, full * 0.5) and stand < 0.05, "keys: walk %.1f, [Shift] %.1f, [Space] %.1f m/s" % [full, slow, stand])
	await physics_frame


## The sloppy bot of tests/sim_stage5_canteen.gd, three short looks a difficulty: every shift ends, Dễ is no harder.
func _sloppy_runs() -> void:
	var bot: RefCounted = Bot.new(st, 1)
	bot.call("build_grid")
	var lost: Array[int] = [0, 0]
	for easy: int in 2:
		Difficulty.set_easy(easy == 1)
		for lv: int in [1, 3, 5]:
			_level(lv, 400 + lv)
			bot.call("restart", 90 + lv)
			var t: float = 0.0
			while not bool(st.get("is_stage_ended")) and t < 260.0:
				for k: int in 8:
					if not bool(st.get("is_stage_ended")):
						bot.call("step", DT)
						st.call("_process", DT)
						t += DT
				await physics_frame
			lost[easy] += 0 if bool(st.get("has_won")) else 1
			_check(bool(st.get("is_stage_ended")), "level %d: the sloppy shift ends" % lv)
			print("  SLOPPY %s level %d: %s, %d spills, %d bumps, %d tickets lost" % ["Dễ" if easy == 1 else "Thường", lv, "won" if bool(st.get("has_won")) else "lost", int(st.get("spills")), int(st.get("bumps")), int(st.get("lost"))])
	Difficulty.set_easy(false)
	_check(lost[1] <= lost[0] and lost[1] <= 1, "Dễ is no harder than Thường (lost %d and %d of 3)" % [lost[1], lost[0]])


func _bot_runs() -> void:
	var bot: RefCounted = Bot.new(st, 1, true)
	bot.call("build_grid")
	for lv: int in range(1, 6):
		var won: bool = false
		for attempt: int in 4:
			_level(lv, 300 + lv * 10 + attempt)
			bot.call("restart", 60 + attempt)
			if attempt == 0:
				var no: String = bot.call("unreachable_goals")
				_check(no == "", "level %d: %s" % [lv, no])
			var t: float = 0.0
			while not bool(st.get("is_stage_ended")) and t < 260.0:
				for k: int in 8:
					if not bool(st.get("is_stage_ended")):
						bot.call("step", DT)
						st.call("_process", DT)
						t += DT
				await physics_frame
			won = bool(st.get("has_won"))
			var texts: String = " | ".join(PackedStringArray(StageShell.last.get("texts", [])))
			print("  RUN level %d.%d: %s, score %d, rank %s: %s" % [lv, attempt, StageShell.last.get("headline", ""), int(StageShell.last.get("score", 0)), StageShell.last.get("rank", ""), texts])
			if won:
				_check(String(StageShell.last["headline"]) == "QUA MÔN!" and texts.contains("Giao đơn") and (StageShell.last["actions"] as Array).has("[Enter] MÀN TIẾP"), "level %d: the shell card" % lv)
				break
		_check(won, "level %d: the clean bot passes" % lv)
