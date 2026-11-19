# File: res://tests/test_world_free.gd
# Headless test of the open world outside the story (Wave 8 stream world, plan 2026-11-17-w8-world.md), on the real
# KHÁM PHÁ CAMPUS world (StoryDirector inactive):
#   T1  the phone in every mode (spec 2.3): FreeRoam builds a StoryPhone with mode "free"; only pages of order 5 to 8
#       show; [P] opens and closes it on foot, the roam HUD hides under it, mayhem is blocked; the number keys open the
#       page of that number; the "+N Cóc Vàng" toast (Payouts.Toast, TOP_RIGHT) shows a line queued by Progress.earn,
#       and waits while a mission holds the HUD.
# Progress uses a TmpUser file (never the owner's profile).
# Run:  bash tools/gdtest.sh tests/test_world_free.gd
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")
const WATCHDOG_FRAMES: int = 6000

var fails: Array[String] = []
var fr: Node3D
var sd: Node
var phase: int = 0
var frames: int = 0
var total: int = 0
var hold_owner: RefCounted = null


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  FAIL ", msg)
	else:
		print("  ok   ", msg)
	return ok


func _initialize() -> void:
	print("== test_world_free")
	for pair: Array in [["StageManager", "res://scripts/StageManager.gd"], ["GameFX", "res://scripts/GameFX.gd"],
			["StoryDirector", "res://scripts/story/StoryDirector.gd"]]:
		if not root.has_node(pair[0]):
			var n: Node = (load(pair[1]) as Script).new()
			n.name = pair[0]
			root.add_child(n)
	sd = root.get_node("StoryDirector")
	sd.set("save_path", TmpUser.file("world_free_save.cfg"))
	sd.call("reset_state")
	Progress.path = TmpUser.file("world_free_profile.cfg")
	Progress.reset_for_test()
	fr = (load("res://scenes/FreeRoam.tscn") as PackedScene).instantiate()
	fr.set("crowd_enabled", false)
	fr.set("mayhem_enabled", false)
	root.add_child(fr)


func _end() -> bool:
	if hold_owner != null:
		HudSlots.drop(hold_owner)
	if fr != null and is_instance_valid(fr):
		fr.queue_free()
	Progress.reset_for_test()
	Progress.path = Progress.PATH
	TmpUser.cleanup()
	if fails.is_empty():
		print("SUCCESS test_world_free")
		quit(0)
	else:
		print("FAIL test_world_free: %d failure(s)" % fails.size())
		quit(1)
	return true


func _next(p: int) -> void:
	phase = p
	frames = 0


func _key(code: Key) -> InputEventKey:
	var k := InputEventKey.new()
	k.physical_keycode = code
	k.pressed = true
	return k


func _process(_d: float) -> bool:
	frames += 1
	total += 1
	if total > WATCHDOG_FRAMES:
		_check(false, "watchdog in phase %d" % phase)
		return _end()
	match phase:
		0:
			if frames < 5:
				return false
			_phone_part()
			Progress.earn(10, "thử")
			_next(1)
		1:
			if frames < 3:
				return false
			var t: Payouts.Toast = fr.get("coin_toast")
			_check(t != null and t.shown.has("+10 Cóc Vàng · thử") and t.visible, "the coin toast shows the earned line")
			hold_owner = RefCounted.new()
			HudSlots.hold(hold_owner)
			Progress.earn(5, "chờ")
			_next(2)
		2:
			var t2: Payouts.Toast = fr.get("coin_toast")
			if t2.visible and frames < 3000:
				return false   # the first line's SHOW_S
			if frames < 20:
				return false
			_check(not t2.shown.has("+5 Cóc Vàng · chờ"), "the coin toast waits while a mission holds the HUD")
			HudSlots.drop(hold_owner)
			hold_owner = null
			_next(3)
		3:
			var t3: Payouts.Toast = fr.get("coin_toast")
			if not t3.shown.has("+5 Cóc Vàng · chờ") and frames < 600:
				return false
			_check(t3.shown.has("+5 Cóc Vàng · chờ"), "... and shows once the hold ends")
			return _end()
	return false


func _phone_part() -> void:
	var ph: StoryPhone = fr.get("phone")
	if not _check(ph != null and ph.mode == "free" and fr.get("story_roam") == null, "KHÁM PHÁ CAMPUS has a free phone"):
		return
	var orders: Array[int] = []
	for p: Dictionary in ph.visible_pages():
		orders.append(int(p["order"]))
	_check(not orders.is_empty() and orders.min() >= 5, "only the pages 5 to 8 show outside the story (%s)" % str(orders))
	_check(String(fr.call("_hint_text")).contains("[P] điện thoại"), "the key strip names [P]")
	fr.call("_unhandled_input", _key(KEY_P))
	_check(ph.is_open() and bool(fr.call("phone_open")), "[P] opens the phone")
	_check(bool(fr.call("mayhem_blocked")), "no weapons under the open phone")
	var vh: ViceHUD = fr.get("vice_hud")
	_check(vh == null or vh.suppressed, "the roam HUD hides under the phone")
	_check(String(fr.call("_hint_text")) == "", "the key strip hides under the phone")
	ph._input(_key(KEY_7))
	_check(ph.page == "wardrobe", "[7] opens Tủ đồ (%s)" % ph.page)
	ph._input(_key(KEY_1))
	_check(ph.page == "wardrobe", "[1] does nothing outside the story")
	ph._input(_key(KEY_P))
	_check(not ph.is_open() and (vh == null or not vh.suppressed), "[P] in the phone closes it and the HUD returns")
	fr.call("mount_bike")
	fr.call("_unhandled_input", _key(KEY_P))
	_check(not ph.is_open(), "no phone on the bike")
	fr.call("dismount_bike")
