# File: res://tests/test_payouts.gd
# Headless test of the Wave 8 pay tables (spec 2026-11-17-waves-8-9-master-design.md section 3.2, Payouts.gd) on a
# TmpUser profile (never the owner's): a story rank pays once, a replay of the same rank pays nothing, a better rank pays
# the difference, a worse one nothing; StoryDirector.record_rank pays through it (also for a rank the save already holds
# as better: the paid rank is the profile's, global); a side activity pays SIDE_FIRST the first time at a rank (the
# difference) and SIDE_REPEAT on a finish that pays nothing new; a failed profile write pays nothing (no repeat either);
# the money reaches the wallet and the stat cv_earned, and each payment queues its "+N Cóc Vàng" toast; the milestone
# table is ordered and its rows fit spec 4.2. (The catch-up of the first load is test_progress's; the escape cap is
# test_reactions's; the card pays are test_collectibles's.)
# Run:  bash tools/gdtest.sh tests/test_payouts.gd
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")

var fails: Array[String] = []
var sm: Node
var sd: Node


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  FAIL ", msg)
	else:
		print("  ok   ", msg)
	return ok


func _initialize() -> void:
	print("== test_payouts")
	call_deferred("_run")


func _wallet() -> int:
	return int(sm.get("wallet"))


func _run() -> void:
	for pair: Array in [["StageManager", "res://scripts/StageManager.gd"], ["StoryDirector", "res://scripts/story/StoryDirector.gd"]]:
		if not root.has_node(pair[0]):
			var n: Node = (load(pair[1]) as Script).new()
			n.name = pair[0]
			root.add_child(n)
	sm = root.get_node("StageManager")
	sd = root.get_node("StoryDirector")
	sd.set("save_path", TmpUser.file("pay_save.cfg"))
	StoryChapters.unlocks_path = TmpUser.file("pay_unlocks.cfg")
	Progress.path = TmpUser.file("pay_profile.cfg")
	Progress.reset_for_test()
	Progress.load_now()
	Progress.take_toasts()
	var w0: int = _wallet()
	# --- story ranks
	_check(Payouts.pay_story("d1_brawl", "B") == 70 and _wallet() == w0 + 70, "a story B pays 70")
	_check(Payouts.pay_story("d1_brawl", "B") == 0, "the same rank again pays nothing")
	_check(Payouts.pay_story("d1_brawl", "C") == 0, "a worse rank pays nothing")
	_check(Payouts.pay_story("d1_brawl", "S") == 90 and Progress.paid("story.d1_brawl") == "S", "a better rank pays the difference (S 160 - B 70)")
	_check(Payouts.pay_story("d1_brawl", "X") == 0 and Payouts.pay_story("", "S") == 0, "junk is refused")
	var t: PackedStringArray = Progress.take_toasts()
	_check(t.size() == 2 and t[0].begins_with("+70 Cóc Vàng") and t[1].begins_with("+90 Cóc Vàng"), "each payment queues its toast (%s)" % str(t))
	# --- through StoryDirector.record_rank
	sd.call("reset_state")
	var w1: int = _wallet()
	_check(bool(sd.call("record_rank", "d1_chase", "A")) and int(sd.get("last_pay")) == 110 and _wallet() == w1 + 110, "record_rank pays a new A (110)")
	_check(not bool(sd.call("record_rank", "d1_chase", "B")) and int(sd.get("last_pay")) == 0, "a worse rank later: not recorded, not paid")
	sd.call("reset_state")   # a new run: the save forgets the ranks, the profile does not
	_check(bool(sd.call("record_rank", "d1_chase", "A")) and int(sd.get("last_pay")) == 0, "a new run's same rank pays nothing again")
	_check(not bool(sd.call("record_rank", "d0_wake", "S")) and int(sd.get("last_pay")) == 0, "an unranked beat pays nothing")
	# --- side activities
	var w2: int = _wallet()
	_check(Payouts.pay_side("dua_cau", "B") == 180, "a side B the first time pays 180")
	_check(Payouts.pay_side("dua_cau", "B") == 45, "the same B again pays the repeat 45")
	_check(Payouts.pay_side("dua_cau", "A") == 100, "a first A pays the difference 280 - 180")
	_check(Payouts.pay_side("dua_cau", "C") == 25, "a worse finish pays the repeat 25")
	_check(Payouts.pay_side("dua_cau", "S") == 120 and Payouts.pay_side("dua_cau", "S") == 100, "S: 400 - 280, then the repeat 100")
	_check(_wallet() == w2 + 180 + 45 + 100 + 25 + 120 + 100, "the wallet got every side payment")
	_check(int(Progress.stat("cv_earned")) == 70 + 90 + 110 + 570, "cv_earned counts them all (%d)" % int(Progress.stat("cv_earned")))
	# --- a failed write pays nothing
	Progress.fail_writes = true
	var w3: int = _wallet()
	_check(Payouts.pay_side("giao_com", "A") == 0 and Payouts.pay_story("d2_drift", "S") == 0 and _wallet() == w3,
		"a profile that cannot be written pays nothing (no repeat either)")
	Progress.fail_writes = false
	# --- tables
	var last: int = -1
	var ok: bool = true
	for m: Dictionary in Payouts.MILESTONES:
		ok = ok and int(m["pct"]) > last
		last = int(m["pct"])
	_check(ok and Payouts.MILESTONES.size() == 4 and last == 100 and int(Payouts.MILESTONES[0]["cv"]) == 300 and int(Payouts.MILESTONES[3]["cv"]) == 1500,
		"the milestones 25 / 50 / 75 / 100 pay 300 ... 1500")
	_check(Payouts.next_milestone(37).get("pct", 0) == 50 and Payouts.next_milestone(100).is_empty() and Payouts.milestones_at(60).size() == 2,
		"next_milestone and milestones_at")
	_check(Payouts.MISSION["S"] == 160 and Payouts.SIDE_FIRST["S"] == 400 and Payouts.SIDE_REPEAT["C"] == 25 and Payouts.CARD == 25
		and Payouts.CARD_RETURN == 100 and Payouts.ESCAPE_PER_STAR == 40, "the tables match spec 3.2")
	_finish()


func _finish() -> void:
	Progress.reset_for_test()
	Progress.path = Progress.PATH
	StoryChapters.unlocks_path = StoryChapters.UNLOCKS_PATH
	TmpUser.cleanup()
	if fails.is_empty():
		print("SUCCESS test_payouts")
		quit(0)
	else:
		print("FAIL test_payouts: %d failure(s)" % fails.size())
		quit(1)
