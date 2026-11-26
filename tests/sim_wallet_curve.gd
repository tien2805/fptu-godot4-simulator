# File: res://tests/sim_wallet_curve.gd
# The balance check of Wave 9 stream shops (spec 2026-11-17-waves-8-9-master-design.md section 3.4): the wallet at each
# bed beat of a sloppy first run, main path only, with the real pay table (Payouts.pay_story through Progress.pay_once,
# on a TmpUser profile). tests/soak_story.gd is a memory soak (scenes and cinematics, no ranks), so this sim walks the
# 31 ranked beats of StoryRank.MISSIONS day by day instead, at the spec's first-run mix (8 C, 14 B, 7 A, 2 S, spread so
# every day gets its share; the band is judged on the expected pay of each day, the sample run is printed), and spends
# a sloppy player's food (a cheap dish before each fight day's hard beats, about 300 CV over the run, spec 3.4). Target: 300 to 500 CV a day; outside 200 to 700 on a full day the
# mission table needs scaling (the prices do not move). Day 7 has no bed beat (the night runs into the ending); its
# total is printed for the record. Perks off (the baseline).
# Run:  bash tools/gdtest.sh tests/sim_wallet_curve.gd
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")
## The first-run mix of the spec (8 C, 14 B, 7 A, 2 S), in an order that gives every day a few of each.
const MIX: Array[String] = ["B", "C", "B", "A", "B", "C", "B", "B", "A", "C", "B", "S", "B", "C", "A", "B", "C", "B",
	"A", "B", "C", "B", "A", "C", "B", "S", "B", "A", "C", "B", "A"]
const FOOD_PER_DAY: int = 45                 # a Bánh mì and a Trà đá, a Cơm tấm on the hard days: ~300 over a run
const LOW: int = 200
const HIGH: int = 700

var sm: Node


func _initialize() -> void:
	print("== sim_wallet_curve")
	if not root.has_node("StageManager"):
		var n: Node = (load("res://scripts/StageManager.gd") as Script).new()
		n.name = "StageManager"
		root.add_child(n)
	sm = root.get_node("StageManager")
	Progress.path = TmpUser.file("wallet_curve_profile.cfg")
	Progress.reset_for_test()
	Perks.enabled = false
	call_deferred("_run")


func _run() -> void:
	sm.set("wallet", 0)
	var mix_n: Dictionary = {}
	for r: String in MIX:
		mix_n[r] = int(mix_n.get(r, 0)) + 1
	var ok: bool = MIX.size() == StoryRank.MISSIONS.size() and mix_n == {"B": 14, "C": 8, "A": 7, "S": 2}
	print("  mix %s over %d ranked beats" % [str(mix_n), StoryRank.MISSIONS.size()])
	var mean: float = 0.0
	for r2: String in MIX:
		mean += float(Payouts.MISSION[r2])
	mean /= float(MIX.size())
	print("  mean pay of a ranked beat at the mix: %.1f CV" % mean)
	var i: int = 0
	var bad: PackedStringArray = []
	var total: int = 0
	for day: int in range(1, 8):
		var earned: int = 0
		var beats: PackedStringArray = []
		for id: String in StoryRank.MISSIONS.keys():
			if id.begins_with("d%d_" % day):
				earned += Payouts.pay_story(id, MIX[i % MIX.size()])
				beats.append("%s %s" % [id, MIX[i % MIX.size()]])
				i += 1
		var spent: int = FOOD_PER_DAY if Progress.spend(FOOD_PER_DAY, "ăn vặt") else 0
		total += earned
		var bed: String = "bed beat" if day < 7 else "no bed beat (the ending)"
		print("  Day %d: +%d from %d missions, -%d food, wallet %d at the %s" % [day, earned, beats.size(), spent, Progress.wallet(), bed])
		# the judged number: the expected pay of the day at the spec's mix (one run's luck moves a 3-mission day by +-60)
		var expect: int = int(round(float(beats.size()) * mean))
		print("         expected at the mix: %d CV" % expect)
		if day < 7 and (expect < LOW or expect > HIGH):
			bad.append("Day %d %d" % [day, expect])
	print("  main path total %d CV (spec 3.4 says about 2 390 at this mix); tier 1 of a bike line costs 250" % total)
	TmpUser.cleanup()
	if ok and bad.is_empty() and total == 2390:
		print("  every full day earns %d to %d CV: the mission table stays as it is" % [LOW, HIGH])
		print("SUCCESS sim_wallet_curve")
		quit(0)
	else:
		print("FAIL sim_wallet_curve: mix ok %s, outside the band %s, total %d" % [ok, str(bad), total])
		quit(1)
