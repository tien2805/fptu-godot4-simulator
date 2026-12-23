# File: res://tests/sim_stage6_capstone.gd
# Tuning harness for Màn 6 "Đồ án Capstone" (Wave 11 stream stages2, spec 8.6). Not a regression test: the typing bot of
# tests/support/stage6_bot.gd plays N fights at each level in one built lab (shell_retry's start_session()).
# "fails" = fails per pass (lost fights / won fights). Perks: the headless default is off, PERKS_ALL=1 every perk on.
#   GODOT=.../godot_args.sh SIM_ARGS="normal 1 16 [level 1..5, 0 = all] [clean]" bash tools/gdtest.sh tests/sim_stage6_capstone.gd LOG
extends SceneTree

const Bot: Script = preload("res://tests/support/stage6_bot.gd")
const DT: float = 1.0 / 60.0

var st: Node3D


func _initialize() -> void:
	Engine.max_fps = 0
	_run.call_deferred()


func _run() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var easy: bool = a.size() >= 1 and a[0] == "easy"
	var seed0: int = int(a[1]) if a.size() >= 2 else 1
	var runs: int = int(a[2]) if a.size() >= 3 else 16
	var only: int = int(a[3]) if a.size() >= 4 else 0
	var clean: bool = a.size() >= 5 and a[4] == "clean"
	Difficulty.set_easy(easy)
	print("--- SIM MÀN 6 (%s bot, %s, perks %s, seeds %d..%d) ---" % ["clean" if clean else "sloppy", "Dễ" if easy else "Thường", "on" if Perks.enabled else "off", seed0, seed0 + runs - 1])
	StageShell.force_level = maxi(1, only)
	st = (load("res://scenes/Stage6_CapstoneBoss.tscn") as PackedScene).instantiate()
	root.add_child(st)
	st.set_process(false)
	await process_frame
	for lv: int in range(1, 6):
		if only > 0 and lv != only:
			continue
		StageShell.force_level = lv
		var won: int = 0
		var scores: Array[int] = []
		var ranks: Dictionary = {}
		var why: Dictionary = {}
		var left: float = 0.0
		var sums: Dictionary = {"typos": 0, "hits_taken": 0, "words_destroyed": 0, "mem_right": 0}
		var th: Vector3 = Vector3.ZERO
		for r: int in runs:
			var sd: int = (seed0 + r) * 7919 + lv * 31 + (17 if easy else 0)
			(st.get("rng") as RandomNumberGenerator).seed = sd
			st.call("start_session")
			th = st.call("rank_thresholds")
			var bot: RefCounted = Bot.new(st, sd + 5, clean)
			var steps: int = 0
			while int(st.get("state")) != 4 and int(st.get("state")) != 5 and steps < 60 * 240:
				bot.call("step", DT)
				st.call("_process", DT)
				steps += 1
				if steps % 60 == 0:
					await process_frame
			Engine.time_scale = 1.0                    # the win's slow motion
			for key: String in sums:
				sums[key] = int(sums[key]) + int(st.get(key))
			if int(st.get("state")) == 4:
				won += 1
				var total: int = int(st.get("score")) + int(st.call("time_bonus_now"))
				scores.append(total)
				left += float(st.get("time_left"))
				var rank: String = root.get_node("GameFX").call("rank_for", float(total), th.x, th.y, th.z)
				ranks[rank] = int(ranks.get(rank, 0)) + 1
			else:
				var w: String = "deadline" if float(st.get("time_left")) <= 0.0 else ("team down" if int(st.call("_down_count")) >= 2 else "cap")
				w += " (state git %s, boss %d%%)" % [str(int(bot.get("git_idx")) >= 0), int(round(float(st.get("boss_hp")) / float(st.get("boss_max")) * 10.0)) * 10]
				why[w] = int(why.get(w, 0)) + 1
			if is_instance_valid(StageShell.last_card):
				StageShell.last_card.queue_free()
		scores.sort()
		print("SIM6 level %d: won %d/%d, fails per pass %.2f, scores %s (S %d, A %d, B %d), ranks %s, time left %.1f s, per fight %s, fails %s" % [lv, won, runs,
			float(runs - won) / maxf(1.0, float(won)), str([scores[0], scores[scores.size() / 2], scores[-1]]) if won > 0 else "-", int(th.x), int(th.y), int(th.z), str(ranks), left / maxf(1.0, float(won)),
			", ".join(PackedStringArray(sums.keys().map(func(k: String) -> String: return "%s %.1f" % [k, float(sums[k]) / float(runs)]))), str(why)])
	StageShell.force_level = 0
	Difficulty.set_easy(false)
	print("SUCCESS: sim done")
	quit(0)
