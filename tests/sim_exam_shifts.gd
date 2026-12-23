# File: res://tests/sim_exam_shifts.gd
# Tuning harness for the Extra "Trợ giảng coi thi" (Wave 11 stream stages3, spec 2026-11-17-waves-8-9-master-design.md 8.7).
# Not a regression test. The sloppy proctor (tests/support/exam_bot.gd: reaction 0.35 s, 10 % wrong reads) plays every shift
# on the real stage; per seed it tries until it passes (MAX_TRIES at most): the number is the fails before the pass.
# SIM_TRACE=1 prints, for every lost try, the cheats still free and the innocents booked.
# The exam reads no perk key, so PERKS_ALL=1 changes nothing (kept for the common command line).
# Run: GODOT=<repo>/.claude/tools/godot_args.sh SIM_ARGS="normal <seed> <seeds> [shift]" bash tools/gdtest.sh tests/sim_exam_shifts.gd LOG
extends SceneTree

const Bot: Script = preload("res://tests/support/exam_bot.gd")
const MAX_TRIES: int = 8


func _initialize() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var easy: bool = a.size() > 0 and a[0] == "easy"
	var seed0: int = int(a[1]) if a.size() > 1 else 1
	var seeds: int = int(a[2]) if a.size() > 2 else 16
	var only: int = int(a[3]) if a.size() > 3 else -1
	Difficulty.set_easy(easy)
	Perks.enabled = OS.has_environment("PERKS_ALL")
	var stage: Node = (load("res://scenes/StageExtra_EOSExam.tscn") as PackedScene).instantiate()
	root.add_child(stage)
	await process_frame
	stage.set_process(false)
	stage.sim = true
	for lv: int in range(0, 6):
		if only >= 0 and lv != only:
			continue
		StageShell.force_level = lv
		var fails: int = 0
		var tries: int = 0
		var caps: int = 0
		var out_time: int = 0
		var out_rep: int = 0
		var left: float = 0.0
		var wins: int = 0
		var short: Dictionary = {}
		var photos: int = 0
		for s: int in seeds:
			var passed: bool = false
			for k: int in MAX_TRIES:
				tries += 1
				stage.rng.seed = 7919 * (seed0 + s) + 101 * k + lv
				stage.shell_retry()
				var bot: RefCounted = Bot.new(104729 * (seed0 + s) + 13 * k + lv)
				var r: Dictionary = bot.play(stage)
				if OS.has_environment("SIM_TRACE") and not r["won"]:
					print("  lost: seed %d try %d %s" % [seed0 + s, k, str(r)])
					for x: Dictionary in stage.stations:
						if (x["is_cheater"] and not x["booked"]) or (x["booked"] and not x["is_cheater"]):
							print("    desk %d at %s: tell %d, photos %d, booked %s, suspect %s, tag read %s" % [x["idx"], str(bot._at(x["idx"])), x["tell"], x["evidence"], x["booked"], str(bot.suspects.get(x["idx"], "-")), bot.checked.has(x["idx"])])
				photos += int(r["photos"])
				if r["won"]:
					passed = true
					wins += 1
					left += float(r["left"])
					break
				fails += 1
				if int(r["rep"]) <= 0:
					out_rep += 1
				else:
					out_time += 1
					short[int(r["caught"])] = int(short.get(int(r["caught"]), 0)) + 1
			if not passed:
				caps += 1
		print("SIM exam %s shift %d: mean fails %.2f, passes per try %d%%, out of time %d (caught %s), out of Uy tín %d, never passed %d, photos %.1f, seconds left on a pass %.0f" % [
			"Dễ" if easy else "Thường", lv, float(fails) / seeds, roundi(100.0 * wins / maxf(tries, 1)), out_time, str(short), out_rep, caps, float(photos) / tries, left / maxf(wins, 1)])
	StageShell.force_level = 0
	Difficulty.set_easy(false)
	print("SUCCESS: sim_exam_shifts")
	quit(0)
