# File: res://tests/sim_stage5_canteen.gd
# Tuning harness for Màn 5 "Ca phụ căn tin" (Wave 11 stream stages2, spec 8.5). Not a regression test: the bot of
# tests/support/stage5_bot.gd plays N shifts at each level on one built hall (shell_retry's start_session()).
# "fails" = fails per pass (lost shifts / won shifts). Perks: the headless default is off, PERKS_ALL=1 every perk on.
#   GODOT=.../godot_args.sh SIM_ARGS="normal 1 16 [level 1..5, 0 = all] [clean]" bash tools/gdtest.sh tests/sim_stage5_canteen.gd LOG
extends SceneTree

const Bot: Script = preload("res://tests/support/stage5_bot.gd")
const DT: float = 1.0 / 60.0
const STEPS: int = 12                    # stage steps per physics frame
const CAP_S: float = 260.0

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
	print("--- SIM MÀN 5 (%s bot, %s, perks %s, seeds %d..%d) ---" % ["clean" if clean else "sloppy", "Dễ" if easy else "Thường", "on" if Perks.enabled else "off", seed0, seed0 + runs - 1])
	StageShell.force_level = maxi(1, only)
	st = (load("res://scenes/Stage5_Canteen.tscn") as PackedScene).instantiate()
	root.add_child(st)
	st.set_process(false)
	for i: int in 3:
		await physics_frame
	var bot: RefCounted = Bot.new(st, 1, clean)
	bot.call("build_grid")
	for lv: int in range(1, 6):
		if only > 0 and lv != only:
			continue
		StageShell.force_level = lv
		var won: int = 0
		var scores: Array[int] = []
		var ranks: Dictionary = {}
		var why: Dictionary = {}
		var sums: Dictionary = {"spills": 0, "bumps": 0, "lost": 0, "wrongs": 0}
		var left: float = 0.0
		for r: int in runs:
			var sd: int = (seed0 + r) * 7919 + lv * 31 + (17 if easy else 0)
			(st.get("rng") as RandomNumberGenerator).seed = sd
			st.call("start_session")
			bot.call("restart", sd + 5)
			var t: float = 0.0
			var shop_left: float = -1.0
			while not bool(st.get("is_stage_ended")) and t < CAP_S:
				for k: int in STEPS:
					if bool(st.get("is_stage_ended")):
						break
					bot.call("step", DT)
					if shop_left < 0.0 and int(st.get("phase")) == 1:
						shop_left = float(st.get("time_left"))
					st.call("_process", DT)
					t += DT
				if String(bot.get("unreachable")) != "":
					print("  unreachable: %s" % bot.get("unreachable"))
					break
				await physics_frame
				Engine.time_scale = 1.0
			for key: String in sums:
				sums[key] = int(sums[key]) + int(st.get(key))
			var res: Dictionary = StageShell.last
			if bool(st.get("has_won")):
				won += 1
				left += shop_left
				scores.append(int(res["score"]))
				ranks[res["rank"]] = int(ranks.get(res["rank"], 0)) + 1
			else:
				var w: String = String(res.get("detail", "cap")).left(22)
				why[w] = int(why.get(w, 0)) + 1
			if is_instance_valid(StageShell.last_card):
				StageShell.last_card.queue_free()
		scores.sort()
		print("SIM5 level %d: won %d/%d, fails per pass %.2f, scores %s, ranks %s, time left at the end of the shift %.1f s, per shift %s, fails %s" % [lv, won, runs,
			float(runs - won) / maxf(1.0, float(won)), str([scores[0], scores[scores.size() / 2], scores[-1]]) if won > 0 else "-", str(ranks), left / maxf(1.0, float(won)),
			", ".join(PackedStringArray(sums.keys().map(func(k: String) -> String: return "%s %.1f" % [k, float(sums[k]) / float(runs)]))), str(why)])
	StageShell.force_level = 0
	Difficulty.set_easy(false)
	print("SUCCESS: sim done")
	quit(0)
