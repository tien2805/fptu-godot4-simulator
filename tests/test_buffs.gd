# File: res://tests/test_buffs.gd
# Headless test of the street food's buffs and the bag (Wave 9 stream shops, spec 2026-11-17-waves-8-9-master-design.md
# section 12.1, scripts/shops/Buffs.gd) on a TmpUser profile (never the owner's):
#   - three slots: a fourth replaces the oldest (its Perks source let go), the same buff refreshes and becomes the newest;
#   - the timers count down at 4 Hz on the Ticker under /root, stand still while the tree is paused or a cinematic runs,
#     and an expired buff lets go of its Perks source; Perks.mul sees a held buff (+10 %) only while it lasts;
#   - duration x Perks.mul("buff_time"); heal x Perks.mul("food_heal"), -1 = full health, never above the maximum;
#   - eating ticks "Thực đơn" and the stat "meals";
#   - the bag: three slots in [equip], only carry dishes, eaten from the Hồ sơ section (the slot empties first), never
#     while a mission holds the HUD or a story mission runs;
#   - the texts: "Đang có: ..." and the chips "Name m:ss";
#   - a menu scene (main menu, chapter select, character creator) drops every buff; a lair scene keeps them.
# Run:  bash tools/gdtest.sh tests/test_buffs.gd
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")

var fails: Array[String] = []
var sm: Node


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  FAIL ", msg)
	else:
		print("  ok   ", msg)
	return ok


func _initialize() -> void:
	print("== test_buffs")
	for pair: Array in [["StageManager", "res://scripts/StageManager.gd"], ["GameFX", "res://scripts/GameFX.gd"]]:
		if not root.has_node(pair[0]):
			var n: Node = (load(pair[1]) as Script).new()
			n.name = pair[0]
			root.add_child(n)
	sm = root.get_node("StageManager")
	Progress.path = TmpUser.file("buffs_profile.cfg")
	Progress.reset_for_test()
	Perks.enabled = false
	call_deferred("_run")


func _fake(src: String) -> Object:
	var s := GDScript.new()
	s.source_code = src
	s.reload()
	return s.new()


func _wait_ms(ms: int) -> void:
	var t: int = Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < t:
		await process_frame


func _run() -> void:
	Buffs.paused_override = true
	Buffs.clear()
	# --- slots
	for id: String in ["hang_mau", "tinh_tao", "mat_nguoi"]:
		Buffs.add(id)
	_check(Buffs.active.size() == 3 and Perks.held.has("buff.hang_mau"), "three buffs held, each a Perks runtime source")
	Buffs.add("chac_bung")
	_check(Buffs.active.size() == 3 and not Buffs.has("hang_mau") and not Perks.held.has("buff.hang_mau") and Buffs.has("chac_bung"),
		"a fourth replaces the oldest and lets go of its source")
	Buffs.tick(30.0)
	Buffs.add("tinh_tao")
	_check(String(Buffs.active.back()["id"]) == "tinh_tao" and is_equal_approx(Buffs.left("tinh_tao"), 240.0),
		"the same buff refreshes its timer and becomes the newest")
	_check(Buffs.names()[0] == "Mát người", "the oldest is first: %s" % ", ".join(Buffs.names()))
	_check(not Buffs.add("nope") and Buffs.active.size() == 3, "an unknown buff does nothing")
	# --- texts
	_check(Buffs.start_line() == "Đang có: Mát người, Chắc bụng, Tỉnh táo", "the start line: %s" % Buffs.start_line())
	_check(Buffs.chip_texts()[2] == "Tỉnh táo 4:00" and Buffs.chip_texts()[0] == "Mát người 2:30", "the chips: %s" % "  ".join(Buffs.chip_texts()))
	# --- expiry
	Buffs.tick(150.0)
	_check(not Buffs.has("mat_nguoi") and not Perks.held.has("buff.mat_nguoi") and Buffs.active.size() == 2,
		"an expired buff goes and lets go of its source")
	Buffs.clear()
	_check(Buffs.active.is_empty() and Perks.held.is_empty() and Buffs.start_line() == "", "clear() drops everything")
	# --- Perks
	Perks.enabled = true
	Buffs.add("hang_mau")
	_check(is_equal_approx(Perks.mul("melee_dmg"), 1.1), "Hăng máu: melee x1.1 while it lasts")
	Buffs.tick(181.0)
	_check(is_equal_approx(Perks.mul("melee_dmg"), 1.0), "and x1.0 after it ran out")
	Perks.hold("test.long", {"buff_time": 1.1})
	Buffs.add("mat_nguoi")
	_check(is_equal_approx(Buffs.left("mat_nguoi"), 198.0), "buff_time x1.1 lengthens a buff (%.1f s)" % Buffs.left("mat_nguoi"))
	Perks.release("test.long")
	Buffs.clear()
	# --- eating
	var roam: Object = _fake("extends Node\nvar combat: Object\nvar mission: bool = false\nfunc story_mission_active() -> bool:\n\treturn mission\n")
	var cb: Object = _fake("extends RefCounted\nvar hp: float = 50.0\nvar max_hp: float = 100.0\n")
	roam.set("combat", cb)
	root.add_child(roam as Node)
	var r: Dictionary = Buffs.eat("che", roam)
	_check(is_equal_approx(float(cb.get("hp")), 90.0) and is_equal_approx(float(r["heal"]), 40.0) and r["buff"] == "giai_khat" and Buffs.has("giai_khat"),
		"Chè heals 40 and gives the short Giải khát")
	Buffs.eat("banh_mi", roam)
	_check(is_equal_approx(float(cb.get("hp")), 100.0) and Buffs.has("no_bung"), "Bánh mì never heals above the maximum, No bụng starts")
	cb.set("hp", 10.0)
	Buffs.eat("bun_bo", roam)
	_check(is_equal_approx(float(cb.get("hp")), 100.0), "Bún bò heals to full")
	cb.set("hp", 10.0)
	Perks.hold("test.heal", {"food_heal": 1.1})
	Buffs.eat("ca_vien", roam)
	_check(is_equal_approx(float(cb.get("hp")), 37.5), "food_heal x1.1: Cá viên chiên heals 27.5 (hp %.1f)" % float(cb.get("hp")))
	Perks.release("test.heal")
	Perks.enabled = false
	_check(Progress.done("dish", "che") and Progress.done("dish", "bun_bo") and Progress.stat("meals") >= 4.0, "eating ticks Thực đơn and counts the meals")
	Buffs.clear()
	# --- the bag
	_check(not Buffs.bag_add("che") and Buffs.bag_free() == 3, "only carry dishes go in the bag")
	_check(Buffs.bag_add("banh_bao") and Buffs.bag_add("quai_thu") and Buffs.bag_add("banh_mi") and not Buffs.bag_add("banh_bao"),
		"three slots, then full")
	_check(Progress.equipped("bag_2") == "quai_thu", "the bag is kept in [equip] bag_1..bag_3")
	roam.set("mission", true)
	_check(Buffs.eat_from_bag(1, roam) == Buffs.T_BAG_BUSY and Buffs.bag_free() == 0, "a story mission refuses the bag")
	roam.set("mission", false)
	var holder := Node.new()
	root.add_child(holder)
	HudSlots.hold(holder)
	_check(Buffs.eat_from_bag(1, roam) == Buffs.T_BAG_BUSY, "a mission HUD refuses the bag")
	HudSlots.drop(holder)
	_check(Buffs.eat_from_bag(1, roam) == "" and Buffs.has("hang_mau") and Buffs.bag()[1] == "" and Buffs.bag_free() == 1,
		"eating from the bag empties the slot and starts Hăng máu")
	_check(Buffs.eat_from_bag(1, roam) == Buffs.T_BAG_EMPTY, "an empty slot has nothing to eat")
	var list := VBoxContainer.new()
	Buffs.bag_section(list, null)
	_check(list.get_node_or_null("BagEat_0") != null and list.get_node_or_null("BagEat_2") != null and list.get_node_or_null("BagEat_1") == null,
		"the Hồ sơ section has one \"Ăn ...\" button per dish in the bag")
	list.free()
	Buffs.clear()
	# --- the Ticker (real time)
	Buffs.paused_override = false
	Buffs.add("tang_dong")
	var t: int = Time.get_ticks_msec() + 1100
	while Time.get_ticks_msec() < t:
		await process_frame
	var l1: float = Buffs.left("tang_dong")
	_check(root.get_node_or_null("ShopBuffs") != null and l1 < 179.5 and l1 > 177.5, "the Ticker counts down at 4 Hz (%.2f s left)" % l1)
	paused = true
	t = Time.get_ticks_msec() + 700
	while Time.get_ticks_msec() < t:
		await process_frame
	_check(is_equal_approx(Buffs.left("tang_dong"), l1) or Buffs.left("tang_dong") > l1 - 0.3, "the timers stand still while the tree is paused")
	paused = false
	sm.set("cinematic_active", true)
	var l2: float = Buffs.left("tang_dong")
	t = Time.get_ticks_msec() + 700
	while Time.get_ticks_msec() < t:
		await process_frame
	_check(Buffs.left("tang_dong") > l2 - 0.3, "and while a cinematic runs (%.2f left)" % Buffs.left("tang_dong"))
	sm.set("cinematic_active", false)
	# --- the menu scenes end the buffs (a new game, a load, a rewind pass through them); a lair keeps them
	var scene0: Node = current_scene
	var lair := Node.new()
	lair.scene_file_path = "res://scenes/Stage3_ClassroomFAP.tscn"
	root.add_child(lair)
	current_scene = lair
	await _wait_ms(400)
	_check(Buffs.has("tang_dong"), "a lair scene keeps the buffs")
	var menus: Array[Node] = []
	for path: String in Buffs.MENU_SCENES:
		Buffs.add("hang_mau")
		var menu := Node.new()
		menu.scene_file_path = path
		root.add_child(menu)
		menus.append(menu)
		current_scene = menu
		await _wait_ms(400)
		_check(Buffs.active.is_empty() and not Perks.held.has("buff.hang_mau"), "%s drops every buff and its Perks source" % path.get_file())
	current_scene = scene0
	Buffs.clear()
	(roam as Node).queue_free()
	holder.queue_free()
	_finish()


func _finish() -> void:
	Buffs.clear()
	Perks.reset()
	TmpUser.cleanup()
	if fails.is_empty():
		print("SUCCESS test_buffs")
		quit(0)
	else:
		print("FAIL test_buffs: %d" % fails.size())
		for f: String in fails:
			print("  - ", f)
		quit(1)
