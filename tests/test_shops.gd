# File: res://tests/test_shops.gd
# Headless test of the shops (Wave 9 stream shops, spec 2026-11-17-waves-8-9-master-design.md sections 12.0 to 12.2)
# on TmpUser files (never the owner's profile):
#   - data: 13 dishes priced 5 to 50 at 10 food places (9 stalls and Cóc Mart), 2 garage branches; every name from
#     StreetNames; the garage's prices (3 lines x 250 / 600 / 1 200 = 6 150; looks 3 050); every buff has its Perks row;
#     no ellipsis character in the shop texts;
#   - purchases: every dish once at its price (and with a stall discount), a short wallet costs nothing, the bag (three
#     slots, only carry dishes, a failed write costs nothing), every garage tier in order (tier n needs n - 1), every look,
#     a failed write costs nothing and unlocks nothing, an earned look cannot be bought;
#   - the world (KHÁM PHÁ CAMPUS): ShopHost attached, every place on dry floor, 45 m or more from every baked cinematic
#     point, outside BE6's keep-clear, apart; the fronts with their signs; the [E] labels (food on foot, the garage also
#     mounted); the panel blocks the controls; eating closes it and plays the eat clip; a wanted player is refused; the
#     radar blips, the map pins, the buff chips; Trà đá's "Hóng chuyện" pin;
#   - the fronts' draws (review S7): every front built unmerged and merged, the draw calls and shadow draws before and
#     after, each front in at most two meshes with a visibility range, the materials shared.
# Run:  bash tools/gdtest.sh tests/test_shops.gd
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")

var fails: Array[String] = []
var fr: Node3D
var sm: Node


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  FAIL ", msg)
	else:
		print("  ok   ", msg)
	return ok


func _initialize() -> void:
	print("== test_shops")
	for pair: Array in [["StageManager", "res://scripts/StageManager.gd"], ["GameFX", "res://scripts/GameFX.gd"],
			["StoryDirector", "res://scripts/story/StoryDirector.gd"]]:
		if not root.has_node(pair[0]):
			var n: Node = (load(pair[1]) as Script).new()
			n.name = pair[0]
			root.add_child(n)
	sm = root.get_node("StageManager")
	root.get_node("StoryDirector").set("save_path", TmpUser.file("shops_save.cfg"))
	StoryChapters.unlocks_path = TmpUser.file("shops_unlocks.cfg")
	Progress.path = TmpUser.file("shops_profile.cfg")
	Progress.reset_for_test()
	Perks.enabled = false
	call_deferred("_run")


func _wallet() -> int:
	return Progress.wallet()


func _set_wallet(n: int) -> void:
	sm.set("wallet", n)


func _run() -> void:
	_data()
	_fronts()
	_purchases()
	await _world()
	_finish()


# ---------------------------------------------------------------------------
func _fronts() -> void:
	print("-- fronts")
	var spot: Dictionary = {"pos": Vector3.ZERO, "yaw": 0.0}
	var before: Dictionary = {"draws": 0, "shadow": 0, "nodes": 0}
	var after: Dictionary = {"draws": 0, "shadow": 0, "nodes": 0, "ranged": 0}
	var meshes_ok: bool = true
	var mats: Dictionary = {}
	for p: Dictionary in ShopData.PLACES:
		ShopHost.merge_fronts = false
		var a: Node3D = ShopHost.build_front(p, spot)
		var sa: Dictionary = ShopHost.draw_stats(a)
		a.free()
		ShopHost.merge_fronts = true
		var b: Node3D = ShopHost.build_front(p, spot)
		var sb: Dictionary = ShopHost.draw_stats(b)
		var n_mesh: int = 0
		for c: Node in b.get_children():
			if c is MeshInstance3D:
				n_mesh += 1
				var am: Mesh = (c as MeshInstance3D).mesh
				for si: int in am.get_surface_count():
					mats[am.surface_get_material(si)] = true
		if n_mesh > 2 or b.find_child("Sign", true, false) == null or sb["ranged"] != sb["nodes"]:
			meshes_ok = false
		print("    %s: %d draws (%d with shadows) -> %d (%d)" % [p["id"], sa["draws"], sa["shadow"], sb["draws"], sb["shadow"]])
		b.free()
		for k: String in ["draws", "shadow", "nodes"]:
			before[k] += sa[k]
			after[k] += sb[k]
		after["ranged"] += sb["ranged"]
	print("  the fronts: %d draw calls, %d shadow-casting, %d nodes before; %d, %d, %d after; %d shared materials" % [
		before["draws"], before["shadow"], before["nodes"], after["draws"], after["shadow"], after["nodes"], mats.size()])
	_check(after["draws"] * 3 <= before["draws"] and after["shadow"] * 4 <= before["shadow"],
		"the fronts cost a third of the draws or less, a quarter of the shadow draws or less")
	_check(meshes_ok and after["ranged"] == after["nodes"], "each front is at most two meshes plus its signs, all faded out by %.0f m" % ShopHost.VIS_END_M)
	_check(ShopHost._mat(Color("#2A2233")) == ShopHost._mat(Color("#2A2233")), "the materials are shared")


func _data() -> void:
	print("-- data")
	_check(ShopData.DISHES.size() == 13 and ShopData.DISH_ORDER.size() == 13, "thirteen dishes")
	var price_ok: bool = true
	for id: String in ShopData.DISHES.keys():
		var p: int = int(ShopData.DISHES[id]["price"])
		if p < 5 or p > 50:
			price_ok = false
	_check(price_ok, "every dish costs 5 to 50 Cóc Vàng")
	var food: int = 0
	var kinds: Dictionary = {}
	var sold: Dictionary = {}
	var names_ok: bool = true
	for p: Dictionary in ShopData.PLACES:
		if String(p["kind"]) == "food":
			food += 1
			for d: Variant in p["sells"]:
				sold[String(d)] = true
		kinds[p["kind"]] = int(kinds.get(p["kind"], 0)) + 1
		if not ShopData.name_ok(String(p["name"])):
			names_ok = false
			print("    not a StreetNames name: ", p["name"])
	_check(food == 10 and kinds["garage"] == 2, "ten food places and two garage branches")
	_check(kinds.get("clothes", 0) == 1 and kinds.get("booth", 0) == 1 and kinds.get("toys", 0) == 1 and ShopData.PLACES.size() == 15,
		"Wave 11: the clothes shop, its booth and the toy stall")
	_check(sold.size() == 13, "every dish is sold somewhere (%d)" % sold.size())
	_check(names_ok, "every shop name comes from StreetNames")
	var tiers: int = 0
	var tier_sum: int = 0
	var looks: int = 0
	var look_sum: int = 0
	for it: Dictionary in ShopData.GARAGE:
		if String(it["id"]) == "" or bool(it.get("earned", false)):
			continue
		if String(it["kind"]) == "tier":
			tiers += 1
			tier_sum += int(it["price"])
		else:
			looks += 1
			look_sum += int(it["price"])
	_check(tiers == 9 and tier_sum == 6150, "three lines of three tiers, 6 150 in all (%d, %d)" % [tiers, tier_sum])
	_check(looks == 12 and look_sum == 3050, "4 underglows, 3 horns, 5 paints, 3 050 in all (%d, %d)" % [looks, look_sum])
	var rows_ok: bool = true
	for b: String in ShopData.BUFFS.keys():
		if not Perks.TABLE.has(ShopData.buff_source(b)):
			rows_ok = false
	for it2: Dictionary in ShopData.GARAGE:
		if String(it2["kind"]) == "tier" and not Perks.TABLE.has(String(it2["id"])):
			rows_ok = false
	_check(rows_ok, "every buff and every tier has its Perks.TABLE row")
	var dots: PackedStringArray = []
	for f: String in ["ShopData", "ShopHost", "ShopUI", "Buffs", "BusStops", "Garage", "Outfits"]:
		var t: String = FileAccess.get_file_as_string("res://scripts/shops/%s.gd" % f)
		if t.find("…") >= 0:
			dots.append(f)
	_check(dots.is_empty(), "no ellipsis character in the shop scripts %s" % str(dots))


# ---------------------------------------------------------------------------
func _purchases() -> void:
	print("-- purchases")
	_set_wallet(0)
	_check(ShopHost.purchase_dish("banh_mi", false, null) == ShopUI.T_SHORT and _wallet() == 0 and not Buffs.has("no_bung"),
		"a short wallet: \"Không đủ Cóc Vàng\", nothing eaten")
	_set_wallet(1000)
	var each_ok: bool = true
	for id: String in ShopData.DISH_ORDER:
		var w0: int = _wallet()
		var res: String = ShopHost.purchase_dish(id, false, null)
		if res != "" or w0 - _wallet() != int(ShopData.DISHES[id]["price"]) or not Progress.done("dish", id):
			each_ok = false
			print("    %s: %s, paid %d" % [id, res, w0 - _wallet()])
	_check(each_ok, "every dish eaten once at its price ticks \"Thực đơn\" (%d/13)" % Progress.count("dish"))
	_check(Buffs.active.size() == Buffs.SLOTS, "three buff slots after eating everything")
	var buff_ok: bool = true
	for id2: String in ShopData.DISH_ORDER:
		var bid: String = String(ShopData.DISHES[id2]["buff"])
		var row: Dictionary = Perks.TABLE.get(ShopData.buff_source(bid), {})
		if bid == "" or row.is_empty() or not ShopHost.dish_text(id2).contains("\"%s\"" % String(ShopData.buff(bid)["name"])) \
				or not ShopHost.dish_text(id2).contains(String(ShopData.buff(bid)["desc"])):
			buff_ok = false
			print("    %s: buff \"%s\", text %s" % [id2, bid, ShopHost.dish_text(id2)])
	_check(buff_ok, "every dish gives a buff with its Perks row, and the menu text names it and what it does (review S10)")
	Buffs.clear()
	Perks.enabled = true
	Perks.hold("test.discount", {"stall_price": 0.9})
	var w1: int = _wallet()
	_check(ShopUI.price(30, "stall") == 27 and ShopHost.purchase_dish("banh_mi", false, null) == "" and w1 - _wallet() == 27,
		"a stall discount of 10 %: Bánh mì 27")
	_check(ShopUI.price(250, "garage") == 250, "the stall discount does not reach the garage")
	Perks.release("test.discount")
	Perks.enabled = false
	Buffs.clear()
	# the bag
	var w2: int = _wallet()
	_check(ShopHost.purchase_dish("che", true, null) != "" and _wallet() == w2, "a dish that is not \"mang đi\" cannot be carried")
	Progress.fail_writes = true
	_check(ShopHost.purchase_dish("banh_bao", true, null) == ShopUI.T_NOSAVE and _wallet() == w2 and Buffs.bag_free() == 3,
		"a profile that cannot be written: nothing carried, nothing spent")
	Progress.fail_writes = false
	# a write that fails after the check (writable() said yes): the bag in memory is put back too
	ShopUI.assume_writable = true
	Progress.fail_writes = true
	_check(ShopHost.purchase_dish("banh_bao", true, null) == ShopUI.T_NOSAVE and _wallet() == w2 and Buffs.bag_free() == 3
		and Progress.equipped(Buffs.bag_slot(0)) == "", "the bag write fails after the check: rolled back, nothing spent")
	Progress.fail_writes = false
	ShopUI.assume_writable = false
	_check(Buffs.bag_free() == 3 and Progress.equipped(Buffs.bag_slot(0)) == "", "and the next good write saves no free dish")
	for d: String in ["banh_bao", "banh_mi", "quai_thu"]:
		ShopHost.purchase_dish(d, true, null)
	_check(Buffs.bag_free() == 0 and w2 - _wallet() == 15 + 30 + 35 and Buffs.active.is_empty(),
		"three carried dishes fill the bag, paid, not eaten")
	var w3: int = _wallet()
	_check(ShopHost.purchase_dish("banh_bao", true, null) == Buffs.T_BAG_FULL and _wallet() == w3, "a full bag refuses a fourth")
	# the garage
	_set_wallet(20000)
	var t2: Dictionary = ShopData.garage_item("bike.po_2")
	var w4: int = _wallet()
	_check(Garage.buy(t2).begins_with("Cần") and _wallet() == w4 and not Progress.has("bike.po_2"), "tier 2 needs tier 1 first")
	Progress.fail_writes = true
	_check(Garage.buy(ShopData.garage_item("bike.po_1")) == ShopUI.T_NOSAVE and _wallet() == w4 and not Progress.has("bike.po_1"),
		"a failed write: no money moves, nothing unlocked")
	Progress.fail_writes = false
	ShopUI.assume_writable = true
	Progress.fail_writes = true
	_check(Garage.buy(ShopData.garage_item("bike.po_1")) == ShopUI.T_NOSAVE and _wallet() == w4 and not Progress.has("bike.po_1")
		and Progress.level("bike.po") == 0, "the unlock write fails after the check: rolled back, no tier, nothing spent")
	Progress.fail_writes = false
	ShopUI.assume_writable = false
	Progress.mark("stall", "test_write")      # the next good write of anything
	_check(not Progress.has("bike.po_1") and not ShopUI.kept("bike.po_1"), "and the next good write does not save the tier for free")
	var tier_ok: bool = true
	for line: String in ["po", "nitro", "lop"]:
		for n: int in [1, 2, 3]:
			var it: Dictionary = ShopData.garage_item("bike.%s_%d" % [line, n])
			var wb: int = _wallet()
			var r: String = Garage.buy(it)
			if r != "" or wb - _wallet() != int(it["price"]) or Garage.tier_of(line) != n:
				tier_ok = false
				print("    %s: %s" % [it["id"], r])
			if Garage.buy(it) == "" or _wallet() != wb - int(it["price"]):
				tier_ok = false
				print("    %s bought twice" % it["id"])
	_check(tier_ok and Progress.count("garage") == 9 and w4 - _wallet() == 6150,
		"every tier once at its price, in order, 6 150 in all, \"Tiệm sửa xe\" 9/9")
	_check(Progress.level("bike.po") == 3 and Progress.level("bike.nitro") == 3, "the levels follow the tiers")
	var look_ok: bool = true
	var w5: int = _wallet()
	for it3: Dictionary in ShopData.GARAGE:
		if String(it3["kind"]) == "tier" or String(it3["id"]) == "" or bool(it3.get("earned", false)):
			continue
		var wb2: int = _wallet()
		if Garage.buy(it3) != "" or wb2 - _wallet() != int(it3["price"]) or Garage.worn(String(it3["kind"])) != String(it3["id"]):
			look_ok = false
			print("    look ", it3["id"])
	_check(look_ok and w5 - _wallet() == 3050, "every look bought at its price and worn at once")
	var w6: int = _wallet()
	var first_paint: Dictionary = ShopData.garage_item("bike.paint_do_ot")
	_check(Garage.buy(first_paint) == "" and _wallet() == w6 and Garage.worn("paint") == "bike.paint_do_ot",
		"an owned look is worn again for free")
	var gold: Dictionary = ShopData.garage_item("bike.paint_gold")
	_check(not gold.is_empty() and Garage.buy(gold) != "" and _wallet() == w6, "the earned gold paint cannot be bought")
	_check(Garage.rows(Callable()).size() > 0, "the garage panel has rows")


# ---------------------------------------------------------------------------
func _world() -> void:
	print("-- world")
	Buffs.clear()
	fr = (load("res://scenes/FreeRoam.tscn") as PackedScene).instantiate()
	fr.set("crowd_enabled", false)
	fr.set("mayhem_enabled", false)
	var t0: int = Time.get_ticks_msec()
	root.add_child(fr)
	print("  FreeRoam with the shops took %d ms" % (Time.get_ticks_msec() - t0))
	for i: int in 6:
		await physics_frame
	var host: ShopHost = fr.get_node_or_null("ShopHost") as ShopHost
	if not _check(host != null, "ShopHost attached through RoamExtras"):
		return
	var kept: Dictionary = ShopHost._placed.duplicate()
	ShopHost._placed.clear()
	var tp0: int = Time.get_ticks_usec()
	ShopHost.place_all(fr)                 # timed again (the fronts now stand there, so the result is thrown away)
	print("  placement of the twelve places took %.1f ms (under the loading card)" % (float(Time.get_ticks_usec() - tp0) / 1000.0))
	ShopHost._placed = kept
	var spots: Dictionary = ShopHost.place_all(fr)
	_check(spots.size() == ShopData.PLACES.size(), "every place has a spot (%d/%d)" % [spots.size(), ShopData.PLACES.size()])
	var cine: PackedVector2Array = NightRoads.cine_clear_points()
	var floor_ok: bool = true
	var cine_ok: bool = true
	var gap_ok: bool = true
	var moved: PackedStringArray = []
	var ids: Array = spots.keys()
	for i: int in ids.size():
		var s: Dictionary = spots[ids[i]]
		var p: Vector3 = s["pos"]
		var q := Vector2(p.x, p.z)
		moved.append("%s %.0f m" % [ids[i], float(s["moved"])])
		var fs: Variant = fr.call("free_spot_at", s["front"], p.y)
		if not (fs is Vector3):
			floor_ok = false
			print("    no room in front of ", ids[i])
		for k: Vector2 in cine:
			if q.distance_to(k) < NightRoads.CINE_CLEAR:
				cine_ok = false
				print("    %s is %.1f m from a cinematic point" % [ids[i], q.distance_to(k)])
		if BE6Site.in_keep_clear(p):
			cine_ok = false
		for j: int in i:
			var o: Vector3 = spots[ids[j]]["pos"]
			if q.distance_to(Vector2(o.x, o.z)) < ShopHost.GAP_M - 0.01:
				gap_ok = false
	var card_ok: bool = true
	var road_ok: bool = true
	for id2: Variant in ids:
		var s2: Dictionary = spots[id2]
		var p2: Vector3 = s2["pos"]
		for cp: Vector3 in Collectibles.positions(fr):
			if Vector2(cp.x, cp.z).distance_to(Vector2(p2.x, p2.z)) < ShopHost.CARD_GAP_M - 0.01:
				card_ok = false
				print("    %s is next to a lost card" % id2)
		if String(id2) != "coc_mart":
			var segs: Array = ShopHost._segments(fr.get("md"), Vector2(p2.x, p2.z))
			var rc: Dictionary = ShopHost._road_check(Vector2(p2.x, p2.z), segs)
			var to: Vector2 = rc.get("to", Vector2.ZERO)
			if not bool(rc["ok"]) or not ShopHost._clear_line(fr, s2["front"], Vector3(to.x, 0.0, to.y), p2.y):
				road_ok = false
				print("    %s: no open way to a road" % id2)
	_check(card_ok, "no stall stands next to a lost student card")
	_check(road_ok, "every stall faces a road it can see (no wall between)")
	print("  moved from the anchors: ", ", ".join(moved))
	_check(floor_ok, "every customer spot is free floor")
	for kid: String in ShopHost.KEEP:
		var ks: Vector3 = spots[kid]["pos"]
		var kf: Vector3 = spots[kid]["front"]
		var kc: Vector2 = ShopHost.KEEP[kid]
		_check(kc.distance_to(Vector2(ks.x, ks.z)) < 1.0 and kc.distance_to(Vector2(kf.x, kf.z)) < ShopHost.KEEP_R,
			"keepout() covers %s and its customer (stands at %.1f, %.1f)" % [kid, ks.x, ks.z])
	_check(ShopHost.keepout(null).size() == 3, "three discs for StreetLayer")
	_check(cine_ok, "every place is 45 m or more from the baked cinematic points and outside BE6's keep-clear")
	_check(gap_ok, "the places stand apart")
	var signs_ok: bool = true
	for p2: Dictionary in ShopData.PLACES:
		var n: Node = host.nodes.get(String(p2["id"]))
		var sg: Label3D = n.find_child("Sign", true, false) as Label3D if n != null else null
		if sg == null or sg.text != String(p2["name"]):
			signs_ok = false
	_check(signs_ok, "every front has its sign with the shop's name")
	# [E]
	var bm: Dictionary = spots["banh_mi"]
	var pl: ThirdPersonController = fr.get("player")
	pl.global_position = (bm["front"] as Vector3) + Vector3(0.0, 0.1, 0.0)
	var best: Dictionary = Interact.best(bm["front"], false, fr)
	_check(String(best.get("label", "")) == "Ghé Bánh Mì Ổ Bự", "[E] Ghé Bánh Mì Ổ Bự at the cart (%s)" % best.get("label", ""))
	_check(Interact.best(bm["front"], true, fr).get("label", "") != "Ghé Bánh Mì Ổ Bự", "food is not sold to the bike")
	var gg: Dictionary = spots["garage_corridor"]
	_check(String(Interact.best(gg["front"], true, fr).get("label", "")) == "Vào Tiệm Sửa Xe Tư Lốp",
		"[E] Vào Tiệm Sửa Xe Tư Lốp on the bike too")
	# the panel
	_set_wallet(500)
	var ui: ShopUI = host.ui()
	_check(host.open_place("banh_mi") and ui.is_open() and not pl.controls_enabled, "the panel opens and blocks the controls")
	_check(ui.rows.size() == 2 and String(ui.rows[0]["title"]) == "Bánh mì", "Bánh Mì Ổ Bự sells Bánh mì and Cá viên chiên")
	ui.move(1)
	ui.move(-1)
	var w0: int = _wallet()
	_check(ui.run_action("enter") == "" and w0 - _wallet() == 30 and Buffs.has("no_bung"), "Ăn ngay: 30 paid, the buff starts")
	_check(not ui.is_open() and host.eating and not pl.controls_enabled, "eating closes the panel and plays the eat clip")
	for i: int in 110:
		await process_frame
		if not host.eating:
			break
	var t_end: int = Time.get_ticks_msec() + 2500
	while host.eating and Time.get_ticks_msec() < t_end:
		await process_frame
	_check(not host.eating and pl.controls_enabled, "the controls come back after the eat clip")
	# chips
	var t_chip: int = Time.get_ticks_msec() + 800
	while Time.get_ticks_msec() < t_chip:
		await process_frame
	_check(host.chip_holder.visible and host.chip_label.text.begins_with("No bụng"), "the buff chip: %s" % host.chip_label.text)
	# wanted
	var wd: WantedDirector = fr.get("wanted")
	var stand_in: bool = wd == null
	if stand_in:
		wd = WantedDirector.new()        # mayhem is off in this test: a stand-in outside the tree
		fr.set("wanted", wd)
	wd.stars = 1
	_check(not host.open_place("banh_mi") and not ui.is_open(), "a wanted player is refused at the counter")
	_check(ShopHost.purchase_dish("tra_da", false, fr) == ShopUI.T_WANTED, "\"Đang bị truy nã, chủ quán đóng cửa rồi!\"")
	wd.stars = 0
	if stand_in:
		fr.set("wanted", null)
		wd.free()
	# the panel closes when the player walks away
	pl.global_position = (spots["ca_vien"]["front"] as Vector3) + Vector3(0.0, 0.1, 0.0)
	_check(host.open_place("ca_vien"), "Cá viên chiên's panel opens")
	pl.global_position = (spots["ca_vien"]["front"] as Vector3) + Vector3(20.0, 0.1, 0.0)
	var t_away: int = Time.get_ticks_msec() + 800
	while ui.is_open() and Time.get_ticks_msec() < t_away:
		await process_frame
	_check(not ui.is_open() and pl.controls_enabled, "walking away closes the panel and gives the controls back")
	# blips and pins
	pl.global_position = (bm["front"] as Vector3) + Vector3(0.0, 0.1, 0.0)
	var t_b: int = Time.get_ticks_msec() + 600
	while Time.get_ticks_msec() < t_b:
		await process_frame
	var near: bool = false
	for b: Dictionary in host.blips():
		if (b["pos"] as Vector2).distance_to(Vector2((bm["pos"] as Vector3).x, (bm["pos"] as Vector3).z)) < 0.5:
			near = true
	_check(near, "the cart is a radar blip nearby")
	_check(host.map_pins().size() >= ShopData.PLACES.size(), "a map pin per place (%d)" % host.map_pins().size())
	# Hóng chuyện
	var line: String = host.hong_chuyen()
	_check(host.hong_pin is Vector2 and line == (ShopHost.T_HONG_CARD_MAP if host.pin_on_map(host.hong_pin) else ShopHost.T_HONG_CARD),
		"Trà đá's \"Hóng chuyện\" pins a lost card and says where it really is (%s)" % ("map" if host.pin_on_map(host.hong_pin) else "radar only"))
	_check(not ShopHost.T_HONG_CARD.contains("bản đồ"), "the radar-only text does not promise the map")
	# Wave 11: the clothes shop, the booth and the toy stall
	for w11: Array in [["si_tuyen", "Ghé Shop Đồ Si Tuyển", 16], ["fitting_booth", "Vào phòng thử đồ", 17], ["ba_tron", "Ghé Sạp Đồ Chơi Ba Trợn", 4]]:
		var sp: Dictionary = spots[w11[0]]
		pl.global_position = (sp["front"] as Vector3) + Vector3(0.0, 0.1, 0.0)
		_check(String(Interact.best(sp["front"], false, fr).get("label", "")) == String(w11[1]), "[E] %s" % w11[1])
		_check(host.open_place(w11[0]) and ui.rows.size() == int(w11[2]), "its panel lists %d rows (%d)" % [w11[2], ui.rows.size()])
		ui.close()
	await _booth(host, ui, pl, spots["fitting_booth"]["front"])
	# the garage panel
	pl.global_position = (gg["front"] as Vector3) + Vector3(0.0, 0.1, 0.0)
	_check(host.open_place("garage_corridor") and ui.rows.size() > 9, "the garage panel lists the lines and the looks")
	ui.close()


## Review S3: the booth serves a chased player, and nobody in a mission, on the map or once he is caught.
func _booth(host: ShopHost, ui: ShopUI, pl: ThirdPersonController, at: Vector3) -> void:
	pl.global_position = at + Vector3(0.0, 0.1, 0.0)
	var label: Callable = func() -> String: return String(Interact.best(at, false, fr).get("label", ""))
	var was: Variant = fr.get("wanted")
	var wd := WantedDirector.new()               # a stand-in outside the tree
	fr.set("wanted", wd)
	wd.stars = 2
	_check(label.call() == ShopHost.T_BOOTH_USE and host.open_place("fitting_booth") and ui.rows.size() == 1, "chased: the booth opens, with the change only")
	wd.state = "stamp"
	var t: int = Time.get_ticks_msec() + 1000
	while ui.is_open() and Time.get_ticks_msec() < t:
		await process_frame
	_check(not ui.is_open() and pl.controls_enabled, "caught with the panel open: it closes during the stamp")
	for st: String in ["stamp", "cutscene", "service"]:
		wd.state = st
		_check(label.call() == "" and not host.open_place("fitting_booth"), "%s: no booth" % st)
	fr.set("wanted", was)
	wd.free()
	var holder := Node.new()
	fr.add_child(holder)
	HudSlots.hold(holder)
	_check(label.call() == "", "a mission hold: no [E] at the booth")
	HudSlots.drop(holder)
	holder.free()
	fr.call("toggle_map")
	_check((fr.get("map_overlay") as CanvasItem).visible and label.call() == "", "the map open: no [E] at the booth")
	fr.call("toggle_map")
	_check(label.call() == ShopHost.T_BOOTH_USE, "and back")


func _finish() -> void:
	Buffs.clear()
	Perks.reset()
	if fr != null and is_instance_valid(fr):
		fr.queue_free()
	TmpUser.cleanup()
	if fails.is_empty():
		print("SUCCESS test_shops")
		quit(0)
	else:
		print("FAIL test_shops: %d" % fails.size())
		for f: String in fails:
			print("  - ", f)
		quit(1)
