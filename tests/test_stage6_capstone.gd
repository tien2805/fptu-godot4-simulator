# File: res://tests/test_stage6_capstone.gd
# Test headless Màn 6: bot gõ chữ (có cố tình gõ sai 1 lần), đổi người bằng Tab, dùng skill,
# gọi dậy bạn seen không rep (mash Space), resolve 3 git conflict (1 lần sai), gõ lệnh push cuối.
# Kỳ vọng: không lỗi script, kết thúc THẮNG (Cóc Vàng).
# Wave 9 fix round (spec 8.6): then the tuning bot, a typist at 45 words a minute (0.27 s a character) with 5 % typos,
# who reads a conflict in 1.5 s and picks the right block 80 % of the time, uses the skills and wakes the sleeper. It
# plays SIM_RUNS shifts per level, 1 to 5, on Thường and Dễ, stepped by hand (the stage's _process is called with a
# fixed step), and prints "SIM6 ..." lines: wins, the mean final score (with the time bonus) and the ranks against the
# level's thresholds. Bounds: level 1 Thường is won most of the time, Dễ is no harder than Thường.
# Chạy:  godot --headless --path . --script tests/test_stage6_capstone.gd
extends SceneTree

var stage: Node3D
var frames: int = 0
var started: bool = false
var typo_done: bool = false
var wrong_conflict_done: bool = false
var last_state: int = -1
var type_cooldown: int = 0
const MAX_FRAMES: int = 60 * 60 * 5

func _initialize() -> void:
	for pair: Array in [["StageManager", "res://scripts/StageManager.gd"], ["GameFX", "res://scripts/GameFX.gd"]]:
		if not root.has_node(pair[0]):
			var s: Script = load(pair[1])
			var n: Node = s.new()
			n.name = pair[0]
			root.add_child(n)
	var packed: PackedScene = load("res://scenes/Stage6_CapstoneBoss.tscn")
	stage = packed.instantiate()
	root.add_child(stage)
	Engine.time_scale = 2.0
	print("--- TEST MÀN 6: BULLET-HELL TYPING + GIT CONFLICT ---")
	started = true

func _key(keycode: int, unicode: int = 0) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	ev.keycode = keycode
	ev.unicode = unicode
	ev.pressed = true
	stage.call("_unhandled_input", ev)

func _type_string(s: String) -> void:
	for ch: String in s:
		if ch == " ":
			_key(KEY_SPACE, 32)
		else:
			_key(KEY_A, ch.unicode_at(0))

func _bot_battle() -> void:
	var st: int = stage.get("state")
	var bullets: Array = stage.get("bullets")
	var typed: String = stage.get("typed")
	var members: Array = stage.get("members")
	# Gọi dậy bạn ngủ: chọn member 3 + Enter rồi mash Space
	if stage.get("phone_active"):
		if frames % 2 == 0:
			_key(KEY_SPACE, 32)
		return
	if not members[3]["awake"] and float(stage.get("phone_cd")) <= 0.0 and frames % 40 == 0:
		stage.call("_select_member", 3)
		_key(KEY_ENTER)
		return
	# Dùng skill của người đang chọn mỗi ~3s, rồi Tab sang người khác
	if frames % 180 == 0:
		_key(KEY_ENTER)
		_key(KEY_TAB)
	# Gõ chữ: nếu đang khóa viên đạn thì gõ tiếp ký tự kế; nếu không, chọn viên thấp nhất
	if type_cooldown > 0:
		type_cooldown -= 1
		return
	if st == 3 and not stage.get("final_bullet").is_empty():
		var fb: Dictionary = stage.get("final_bullet")
		var word: String = fb["word"]
		if typed.length() < word.length() and word.begins_with(typed):
			var ch: String = word[typed.length()]
			_type_string(ch)
			type_cooldown = 1
			return
	var target: Dictionary = {}
	var locked: Dictionary = stage.get("locked")
	if not locked.is_empty() and not locked.get("dead", false):
		target = locked
	else:
		var best_y: float = -1.0
		for b: Dictionary in bullets:
			if not b.get("dead", false) and float(b["y"]) > best_y:
				best_y = float(b["y"])
				target = b
	if target.is_empty():
		return
	var word: String = str(target["word"]).to_lower()
	if not word.begins_with(typed):
		_key(KEY_ESCAPE)
		return
	if typed.length() < word.length():
		var ch: String = word[typed.length()]
		if not typo_done and frames > 200:
			typo_done = true
			ch = "z" if ch != "z" else "q"
		_type_string(ch)
		type_cooldown = 2

func _bot_git() -> void:
	var conflicts: Array = stage.get("conflicts")
	var idx: int = stage.get("conflict_idx")
	if idx >= conflicts.size():
		return
	if float(stage.get("conflict_timer")) > 7.0:
		return
	var correct: int = int(conflicts[idx]["correct"])
	if not wrong_conflict_done:
		wrong_conflict_done = true
		correct = KEY_RIGHT if correct == KEY_LEFT else KEY_LEFT
	_key(correct)

func _process(_delta: float) -> bool:
	if not started or stage == null:
		return false
	frames += 1
	var state: int = stage.get("state")
	if state != last_state:
		last_state = state
		print("  frame %d: state -> %d (boss %d, score %d, words %d, typos %d, hits %d)" % [frames, state, stage.get("boss_hp"), stage.get("score"), stage.get("words_destroyed"), stage.get("typos"), stage.get("hits_taken")])
	match state:
		1, 3: _bot_battle()
		2: _bot_git()
	if frames % 600 == 0:
		var members: Array = stage.get("members")
		print("  frame %d: time_left %.1f boss %d words %d combo %d hp=[%d,%d,%d,%d] awake4=%s" % [frames, stage.get("time_left"), stage.get("boss_hp"), stage.get("words_destroyed"), stage.get("combo"), members[0]["hp"], members[1]["hp"], members[2]["hp"], members[3]["hp"], str(members[3]["awake"])])
	if state == 4 or state == 5:
		# Wave 9: the result is the shell's card (StageShell.last), shown after the win animation
		var title: String = String(StageShell.last.get("headline", ""))
		if title == "" and state == 4:
			return false # chờ thẻ thắng hiện sau animation
		_check_shell(state == 4)
		print("  Kết thúc sau %d frame: %s" % [frames, title])
		print("  words=%d typos=%d hits=%d conflicts_right=%d awake4=%s" % [stage.get("words_destroyed"), stage.get("typos"), stage.get("hits_taken"), stage.get("conflicts_right"), str((stage.get("members") as Array)[3]["awake"])])
		if shell_ok and state == 4 and int(stage.get("typos")) >= 1 and int(stage.get("conflicts_right")) == 2:
			started = false
			_sims()
			return false              # keep the tree running: the sims quit when done
		else:
			print("❌ FAILED: unexpected ending (state %d)" % state)
			quit(1)
		return true
	if frames >= MAX_FRAMES:
		print("❌ FAILED: timeout in state %d" % state)
		quit(1)
		return true
	return false


var shell_ok: bool = true

## Wave 9: the win shows the shell card: QUA MÔN!, level 1 thresholds, MÀN TIẾP to the Extra.
func _check_shell(won: bool) -> void:
	var last: Dictionary = StageShell.last
	var texts: String = " | ".join(PackedStringArray(last.get("texts", [])))
	print("  shell card: %s" % texts)
	if not won or String(last.get("result", "")) != "win" or String(last.get("headline", "")) != "QUA MÔN!" or not texts.contains("Nộp lúc") or not (last.get("actions", []) as Array).has("[Enter] MÀN TIẾP"):
		shell_ok = false
		print("  ✗ shell card %s" % str(last))
	if not is_equal_approx(float(stage.call("gap_k")), 1.0) or not is_equal_approx((stage.call("rank_thresholds") as Vector3).x, 2600.0):
		shell_ok = false
		print("  ✗ level 1: spawn gap x1.0, S at 2600")


# ---------------------------------------------------------------------------
# THE TUNING BOT (spec 8.6): 45 wpm, 5 % typos
# ---------------------------------------------------------------------------
const SIM_RUNS: int = 3
const SIM_DT: float = 1.0 / 60.0
const CHAR_S: float = 60.0 / (45.0 * 5.0)
const TYPO: float = 0.05
const GIT_READ_S: float = 1.5
const GIT_RIGHT: float = 0.8


class Typist:
	var st
	var rng := RandomNumberGenerator.new()
	var next_key: float = 0.0
	var next_skill: float = 3.0
	var git_seen: float = -1.0
	var git_idx: int = -1
	var t: float = 0.0

	func _init(stage_node: Variant, seed_v: int) -> void:
		st = stage_node
		rng.seed = seed_v

	func _key(keycode: int, unicode: int = 0) -> void:
		var ev := InputEventKey.new()
		ev.physical_keycode = keycode
		ev.keycode = keycode
		ev.unicode = unicode
		ev.pressed = true
		st.call("_unhandled_input", ev)

	func _char(ch: String) -> void:
		if ch == " ":
			_key(KEY_SPACE, 32)
		else:
			_key(KEY_A, ch.unicode_at(0))

	func step(dt: float) -> void:
		t += dt
		var state: int = st.get("state")
		if state == 2:
			var idx: int = st.get("conflict_idx")
			if idx != git_idx:
				git_idx = idx
				git_seen = t
			if t - git_seen >= GIT_READ_S:
				var c: Dictionary = (st.get("conflicts") as Array)[idx]
				var pick: int = int(c["correct"])
				if rng.randf() >= GIT_RIGHT:
					pick = KEY_RIGHT if pick == KEY_LEFT else KEY_LEFT
				git_seen = t + 100.0
				_key(pick)
			return
		if state != 1 and state != 3:
			return
		if bool(st.get("phone_active")):
			if t >= next_key:
				next_key = t + 0.125              # mashing [Space] at 8 a second
				_key(KEY_SPACE, 32)
			return
		var members: Array = st.get("members")
		if t >= next_skill:
			next_skill = t + 4.0
			if not bool(members[3]["awake"]) and float(st.get("phone_cd")) <= 0.0 and not bool(members[3]["down"]):
				st.call("_select_member", 3)
			_key(KEY_ENTER)
			_key(KEY_TAB)
			next_key = maxf(next_key, t + 0.3)
			return
		if t < next_key:
			return
		next_key = t + CHAR_S
		var typed: String = st.get("typed")
		var target: Dictionary = {}
		if state == 3 and not (st.get("final_bullet") as Dictionary).is_empty():
			target = st.get("final_bullet")
		var locked: Dictionary = st.get("locked")
		if target.is_empty() and not locked.is_empty() and not bool(locked.get("dead", false)):
			target = locked
		if target.is_empty():
			var best_y: float = -1.0
			for b: Dictionary in st.get("bullets"):
				if not bool(b.get("dead", false)) and float(b["y"]) > best_y:
					best_y = float(b["y"])
					target = b
		if target.is_empty():
			return
		var word: String = str(target["word"]).to_lower()
		if not word.begins_with(typed):
			_key(KEY_ESCAPE)
			return
		if typed.length() >= word.length():
			return
		var ch: String = word[typed.length()]
		if rng.randf() < TYPO:
			ch = "q" if ch != "q" else "j"
		_char(ch)


func _sims() -> void:
	Engine.time_scale = 1.0
	var packed: PackedScene = load("res://scenes/Stage6_CapstoneBoss.tscn")
	var win_rate: Dictionary = {}
	for easy: bool in [false, true]:
		for lv: int in range(1, 6):
			StageShell.force_level = lv
			Difficulty.set_easy(easy)
			var wins: int = 0
			var score_sum: float = 0.0
			var left_sum: float = 0.0
			var ranks: Dictionary = {"S": 0, "A": 0, "B": 0, "C": 0, "fail": 0}
			var why: Dictionary = {}
			var th: Vector3 = Vector3.ZERO
			for r: int in SIM_RUNS:
				seed(9000 + lv * 37 + r * 101 + (5000 if easy else 0))
				if is_instance_valid(stage):
					stage.queue_free()
					await process_frame
				stage = packed.instantiate()
				root.add_child(stage)
				await process_frame
				stage.set_process(false)
				th = stage.call("rank_thresholds")
				var bot := Typist.new(stage, 77 + lv * 13 + r)
				var steps: int = 0
				while int(stage.get("state")) != 4 and int(stage.get("state")) != 5 and steps < 60 * 200:
					bot.step(SIM_DT)
					stage.call("_process", SIM_DT)
					steps += 1
					if steps % 120 == 0:
						await process_frame
				var state: int = stage.get("state")
				Engine.time_scale = 1.0           # the win's slow motion
				if state == 4:
					wins += 1
					var final: int = int(stage.get("score")) + int(maxf(0.0, float(stage.get("time_left"))) / float(stage.call("time_k")) * 15.0)
					score_sum += float(final)
					left_sum += float(stage.get("time_left"))
					ranks[root.get_node("GameFX").call("rank_for", float(final), th.x, th.y, th.z)] += 1
				else:
					ranks["fail"] += 1
					var reason: String = "deadline" if float(stage.get("time_left")) <= 0.0 else ("down" if int(stage.call("_down_count")) >= 2 else "timeout")
					why[reason] = int(why.get(reason, 0)) + 1
					print("SIM6   fail: %s, boss HP %d/%d, git reached %s" % [reason, int(stage.get("boss_hp")), int(stage.get("boss_max")), str(bot.git_idx >= 0)])
			var key: String = "%s/%d" % ["de" if easy else "thuong", lv]
			win_rate[key] = float(wins) / float(SIM_RUNS)
			print("SIM6 %s level %d: won %d/%d, mean score %d, mean time left %.1f s, ranks %s (S %d, A %d, B %d), fails %s" % ["Dễ" if easy else "Thường", lv,
				wins, SIM_RUNS, int(score_sum / maxf(1.0, float(wins))), left_sum / maxf(1.0, float(wins)), str(ranks), int(th.x), int(th.y), int(th.z), str(why)])
	StageShell.force_level = 0
	Difficulty.set_easy(false)
	if is_instance_valid(stage):
		stage.queue_free()
	# Dễ no harder over the five levels. Three shifts a level are noisy and the runs are not bit-repeatable (other nodes
	# draw from the global RNG between frames): one shift of slack in the 15. Before Dễ's 25 % longer clock (time_k) the
	# Dễ losses were all deadlines in the Git phase / final push (14, 13 and 12 of 15 against Thường 15).
	var de_sum: float = 0.0
	var th_sum: float = 0.0
	for lv: int in range(1, 6):
		de_sum += float(win_rate["de/%d" % lv]) * float(SIM_RUNS)
		th_sum += float(win_rate["thuong/%d" % lv]) * float(SIM_RUNS)
	var ok: bool = float(win_rate["thuong/1"]) >= 0.6 and float(win_rate["de/1"]) >= 0.6 and de_sum >= th_sum - 1.0
	if ok:
		print("✅ SUCCESS: TYPING BATTLE, PHONE WAKE-UP, GIT CONFLICTS AND FINAL PUSH ALL WORK; TUNING BOT RUN")
		quit(0)
	else:
		print("❌ FAILED: tuning bot bounds (level 1 Thường won most of the time, Dễ no harder): %s" % str(win_rate))
		quit(1)
