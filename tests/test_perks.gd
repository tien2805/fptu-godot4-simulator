# File: res://tests/test_perks.gd
# Headless test of Perks (Wave 8 step 0, spec 2.2): off by default in a headless run (the baseline of every sim and perf
# test is "no perks"); the shipped table is empty and every key reads neutral (add 0, mul 1, on false), on or off; with a
# test table, a source is active once Progress owns it or a runtime source holds it, add sums, mul multiplies and is
# clamped to the 15 % cap, on switches; the cache follows an unlock at once; enabled = false makes everything neutral
# again.
# Run:  bash tools/gdtest.sh tests/test_perks.gd
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")

var fails: Array[String] = []


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  FAIL ", msg)
	return ok


func _initialize() -> void:
	print("== test_perks")
	call_deferred("_run")


func _neutral(tag: String) -> void:
	for k: String in ["finisher_dmg", "stall_price", "dash_in", ""]:
		_check(Perks.add(k) == 0.0 and Perks.mul(k) == 1.0 and not Perks.on(k), "%s: %s reads neutral" % [tag, k])


func _run() -> void:
	_check(not Perks.enabled, "headless: Perks.enabled is false by default")
	# Wave 9 fills the shipped table: every row carries its completion-page sentence, and no mul value is past the cap
	var rows_ok: bool = true
	for src: Variant in Perks.TABLE.keys():
		var row: Dictionary = Perks.TABLE[src]
		for meta: String in ["name", "from", "line"]:   # allies' row format (Perks.META)
			if not (row.get(meta) is String) or String(row.get(meta)) == "":
				rows_ok = false
		if String(row.get("line", "")).begins_with(String(row.get("name", "?"))):
			rows_ok = false                              # describe() prints the name: the line does not repeat it
		for k: Variant in row.keys():
			var v: Variant = row[k]
			# the food buffs and the top-speed tiers are multipliers: each within 10 % (spec 12.1, 12.2)
			var mul_row: bool = String(src).begins_with("buff.") or String(src).begins_with("bike.po_")
			if mul_row and (v is float) and k != "max_hp" and absf(float(v) - 1.0) > 0.1 + 1e-6:
				rows_ok = false
	_check(rows_ok, "every shipped row has its name, from and line; the food and top-speed multipliers are within 10 %")
	# no source is active on an empty registry: the shipped table reads neutral like an empty one
	Progress.reset_for_test()
	Progress.path = TmpUser.file("perks_profile0.cfg")
	_neutral("off")
	Perks.enabled = true
	_neutral("on, empty table")
	_check(Perks.active_sources().is_empty(), "no active source")
	# a test table on a temp registry
	Progress.reset_for_test()
	Progress.path = TmpUser.file("perks_profile.cfg")
	Perks.table = {
		"perk.a": {"finisher_dmg": 2.0, "stall_price": 0.9},
		"perk.b": {"finisher_dmg": 1.5, "stall_price": 0.8, "dash_in": true},
		"buff.tra_da": {"stamina_regen": 0.1},
	}
	_neutral("test table, nothing owned")
	Progress.unlock("perk.a")
	_check(is_equal_approx(Perks.add("finisher_dmg"), 2.0) and is_equal_approx(Perks.mul("stall_price"), 0.9), "an owned source counts at once (cache follows the unlock)")
	_check(not Perks.on("dash_in"), "a switch of a source not owned is off")
	Progress.unlock("perk.b")
	_check(is_equal_approx(Perks.add("finisher_dmg"), 3.5), "add sums the sources (%.2f)" % Perks.add("finisher_dmg"))
	_check(is_equal_approx(Perks.mul("stall_price"), 1.0 - Perks.CAP), "mul is clamped to the 15 %% cap (%.3f)" % Perks.mul("stall_price"))
	_check(Perks.on("dash_in"), "on: a true value switches on")
	_check(Perks.add("stamina_regen") == 0.0, "a runtime source is off until held")
	Perks.hold("buff.tra_da")
	_check(is_equal_approx(Perks.add("stamina_regen"), 0.1), "hold: the table's row counts")
	Perks.hold("buff.banh_mi", {"stamina_regen": 0.05})
	_check(is_equal_approx(Perks.add("stamina_regen"), 0.15), "hold with values")
	_check(Perks.active_sources() == PackedStringArray(["buff.banh_mi", "buff.tra_da", "perk.a", "perk.b"]), "active sources (%s)" % str(Perks.active_sources()))
	Perks.release("buff.tra_da")
	Perks.release("buff.banh_mi")
	_check(Perks.add("stamina_regen") == 0.0, "release turns it off")
	Perks.enabled = false
	_neutral("off with owned sources")
	_check(Perks.active_sources().is_empty(), "off: no active source")
	Perks.reset()
	Perks.enabled = false
	Progress.path = Progress.PATH
	Progress.reset_for_test()
	TmpUser.cleanup()
	if fails.is_empty():
		print("SUCCESS: PERKS (neutral by default, sources, cap, runtime holds)")
		quit(0)
	else:
		print("FAILED: %d issues" % fails.size())
		quit(1)
