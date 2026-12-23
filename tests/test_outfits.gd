# File: res://tests/test_outfits.gd
# Headless test of the outfits (Wave 11 stream shops2, spec 2026-11-17-waves-8-9-master-design.md section 12.4) on
# TmpUser files (never the owner's profile):
#   - data: eight outfits for 5 000, six accessories for 800, two lines each, no ellipsis character;
#   - buying: the price once, worn at once, a short wallet and a failed write cost nothing, the two locked outfits are
#     refused until Vovinam level 1 / ending A or F, the milestone's coat is not sold;
#   - the look: every outfit on a man's and a woman's body in place: the animator, the skeleton, the head and the hand
#     pivots stay, the hero's own clothes hide, nothing is left after taking it off; every accessory; the rider;
#   - the perks: held while worn, released on a change; the police change (booth and wardrobe) with its reasons;
#   - the phone's wardrobe section.
# Run:  bash tools/gdtest.sh tests/test_outfits.gd
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")

var fails: Array[String] = []
var sm: Node
var stage: Node3D = Node3D.new()     # GameFX themes new children of the root: the bodies go under this


class StubWanted extends Node:
	var stars: int = 2
	var state: String = "free"
	var seen: bool = false
	var cd: float = 0.0
	func change_clothes() -> bool:
		if state != "free" or stars <= 0 or seen or cd > 0.0:
			return false
		stars -= 1
		cd = 120.0
		return true
	func clothes_cooldown() -> float:
		return cd


class StubRoam extends Node:
	var wanted: Node = null
	var player: Node = null
	var bike: Node = null
	var hint: String = ""
	func flash_hint(t: String) -> void:
		hint = t


class StubPhone extends RefCounted:
	var roam: Node = null
	var n: int = 0
	func refresh() -> void:
		n += 1


class StubPlayer extends Node:
	var model: Node3D = null


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  FAIL ", msg)
	else:
		print("  ok   ", msg)
	return ok


func _initialize() -> void:
	print("== test_outfits")
	for pair: Array in [["StageManager", "res://scripts/StageManager.gd"], ["GameFX", "res://scripts/GameFX.gd"],
			["StoryDirector", "res://scripts/story/StoryDirector.gd"]]:
		if not root.has_node(pair[0]):
			var n: Node = (load(pair[1]) as Script).new()
			n.name = pair[0]
			root.add_child(n)
	sm = root.get_node("StageManager")
	root.add_child(stage)
	root.get_node("StoryDirector").set("save_path", TmpUser.file("outfits_save.cfg"))
	StoryChapters.unlocks_path = TmpUser.file("outfits_unlocks.cfg")
	Progress.path = TmpUser.file("outfits_profile.cfg")
	Progress.reset_for_test()
	Outfits.test_endings = []
	call_deferred("_run")


func _run() -> void:
	CharacterBuilder.ps2 = true
	_data()
	_buying()
	_looks()
	_rider()
	_perks()
	_police()
	_page()
	_classic()
	_finish()


func _data() -> void:
	print("-- data")
	var sum: Dictionary = {}
	var ok: bool = true
	for slot: String in ["outfit", "hat"]:
		sum[slot] = 0
		for id: String in Outfits.sold(slot):
			sum[slot] += int(Outfits.item(id)["price"])
		for id2: String in Outfits.table(slot).keys():
			var it: Dictionary = Outfits.item(id2)
			if not id2.begins_with(slot + ".") or String(it["desc"]).contains("…") or (it["look"] as Dictionary).is_empty():
				ok = false
			if slot == "outfit" and ((it["lines"] as Array).size() != 2 or Outfits.line(id2, 0) == Outfits.line(id2, 1)):
				ok = false
	_check(Outfits.sold("outfit").size() == 8 and sum["outfit"] == 5000, "eight outfits, 5 000 together (%d)" % sum["outfit"])
	_check(Outfits.sold("hat").size() == 6 and sum["hat"] == 800, "six accessories, 800 together (%d)" % sum["hat"])
	_check(ok, "ids, descriptions, looks and two lines per outfit")


func _buying() -> void:
	print("-- buying")
	sm.set("wallet", 499)
	_check(Outfits.buy("outfit.pijama") == ShopUI.T_SHORT and Progress.wallet() == 499 and Outfits.current() == "", "a short wallet buys nothing")
	sm.set("wallet", 20000)
	ShopUI.assume_writable = true
	Progress.fail_writes = true
	_check(Outfits.buy("outfit.pijama") == ShopUI.T_NOSAVE and Progress.wallet() == 20000 and not Progress.has("outfit.pijama"), "a failed write costs nothing")
	Progress.fail_writes = false
	ShopUI.assume_writable = false
	_check(Outfits.buy("outfit.vo_phuc") == Outfits.T_LOCK_VOVINAM and Outfits.buy("outfit.lo_academy") == Outfits.T_LOCK_ENDING
		and Progress.wallet() == 20000, "the two locked outfits are refused, with their reason")
	_check(Outfits.buy("outfit.huyen_thoai") != "" and not Progress.has("outfit.huyen_thoai"), "the milestone's coat is not sold")
	Progress.set_level("class.vovinam", 1)
	Outfits.test_endings = ["B"]
	_check(Outfits.locked("outfit.lo_academy") != "", "ending B does not open the vest")
	Outfits.test_endings = ["F"]
	var w: int = Progress.wallet()
	var all_ok: bool = true
	for slot: String in ["outfit", "hat"]:
		for id: String in Outfits.sold(slot):
			if Outfits.buy(id) != "" or Progress.equipped(slot) != id or w - Progress.wallet() != int(Outfits.item(id)["price"]):
				all_ok = false
				print("    ", id)
			w = Progress.wallet()
	_check(all_ok and w == 20000 - 5800, "every piece bought once at its price and worn at once (%d left)" % w)
	_check(Outfits.buy("outfit.pijama") == "" and Progress.wallet() == w and Outfits.current() == "outfit.pijama", "an owned outfit is only worn")
	Progress.reload_file()
	_check(Outfits.current() == "outfit.pijama" and Outfits.hat() == "hat.trung", "the worn pieces come back from the file")
	var rows: Array[Dictionary] = Outfits.rows(func() -> Node: return null)
	_check(rows.size() == 8 + 6 + 2 and String(rows[0]["title"]) == Outfits.T_OWN, "the shop's rows: own clothes, 8, no hat, 6 (%d)" % rows.size())
	_check(Outfits.wear("outfit", "") == "" and Outfits.current() == "" and Outfits.wear("outfit", "outfit.huyen_thoai") != "", "take off; a piece not owned is refused")
	Progress.equip("outfit", "outfit.zz")
	_check(Outfits.current() == "" and Outfits.look("outfit.zz").is_empty(), "an unknown id in the profile reads as his own clothes")
	Progress.equip("outfit", "")


func _hero(female: bool, extra: Dictionary = {}) -> Node3D:
	var o: Dictionary = {"preset": "player", "rigged": true, "seed": 2805, "female": female, "hair_style": "long" if female else "spiky"}
	o.merge(extra, true)
	var m: Node3D = CharacterBuilder.build(o)
	stage.add_child(m)
	return m


func _visible_meshes(m: Node3D) -> int:
	var n: int = 0
	for mi: MeshInstance3D in CharacterBuilder._mesh_instances(m):
		if mi.is_visible_in_tree():
			n += 1
	return n


func _nodes(m: Node3D) -> int:
	return m.find_children("*", "", true, false).size()


func _looks() -> void:
	print("-- looks")
	for female: bool in [false, true]:
		var who: String = "woman" if female else "man"
		var m: Node3D = _hero(female)
		var rig: Dictionary = m.get_meta("rig")
		var an: Node = CharacterBuilder.get_animator(m)
		var sk: Skeleton3D = m.get_meta("skeleton")
		var keep: Array = [an, sk, rig["head"], rig["hand_r"], rig["hand_l"], rig["face_mesh"], CharacterBuilder.head_top(m)]
		var bare_n: int = _nodes(m)
		var bare_v: int = _visible_meshes(m)
		var weapon := Node3D.new()
		(rig["hand_r"] as Node3D).add_child(weapon)
		var bad: PackedStringArray = []
		var most: int = 0
		for id: String in Outfits.LIST.keys():
			if not Outfits.apply_player(m, id):
				bad.append(id + " refused")
				continue
			var own_seen: int = 0
			var wear_n: int = 0
			for c: Node in sk.get_children():
				if c is MeshInstance3D and (c as MeshInstance3D).visible:
					if String(c.name).begins_with("Wear_"):
						wear_n += 1
						for si: int in (c as MeshInstance3D).mesh.get_surface_count():
							if (c as MeshInstance3D).get_surface_override_material(si) == null:
								bad.append("%s %s surface %d has no cloth" % [id, c.name, si])
						if (c as MeshInstance3D).get_node_or_null((c as MeshInstance3D).skeleton) != sk:
							bad.append(id + " is not on the hero's skeleton")
					else:
						own_seen += 1
			if own_seen != 0 or wear_n != 3:
				bad.append("%s: %d own meshes seen, %d worn" % [id, own_seen, wear_n])
			for k: Variant in keep:
				if not is_instance_valid(k):
					bad.append(id + " lost a node")
			if not is_instance_valid(weapon) or not weapon.is_inside_tree():
				bad.append(id + " lost the weapon")
			most = maxi(most, _visible_meshes(m))
		_check(bad.is_empty(), "%s: every outfit goes on in place (%s)" % [who, "; ".join(bad.slice(0, 5))])
		print("    visible meshes: own %d, dressed at most %d" % [bare_v, most])
		var arm: Dictionary = {}
		Outfits.apply_player(m, "outfit.ba_lo")
		arm["ba_lo"] = _skin_tris(sk)
		Outfits.apply_player(m, "outfit.ninja")
		arm["ninja"] = _skin_tris(sk)
		_check(int(arm["ba_lo"]) > int(arm["ninja"]) + 300, "%s: the tank top shows arms and legs, the sun jacket covers them (%d, %d skin triangles)" % [who, arm["ba_lo"], arm["ninja"]])
		_check(m.find_child("Skirt", true, false) != null, "%s: the wrap skirt on foot" % who)
		Outfits.apply_player(m, "outfit.ao_mua")
		_check(m.find_child("Poncho", true, false) != null, "%s: the see-through poncho" % who)
		var hats_bad: PackedStringArray = []
		var head: Node3D = rig["head"]
		for hid: String in Outfits.HATS.keys():
			Outfits.apply_player(m, "", hid)
			var hat_node: Node = head.get_node_or_null(^"WearHat")
			var is_hat: bool = (Outfits.HATS[hid]["look"] as Dictionary).has("hat")
			if (hat_node != null) != is_hat or (is_hat and hat_node.get_child_count() == 0):
				hats_bad.append(hid)
			if (head.get_node(^"Hair") as Node3D).visible == is_hat:
				hats_bad.append(hid + " hair")
			if hid == "hat.khau_trang" and head.get_node_or_null(^"Mask") == null:
				hats_bad.append("mask")
			if not is_hat and head.get_child_count() <= 4:
				hats_bad.append(hid + " adds nothing")
		_check(hats_bad.is_empty(), "%s: every accessory (%s)" % [who, ", ".join(hats_bad)])
		Outfits.apply_player(m, "outfit.bao_ve", "hat.non_la")
		_check(head.find_child("NonLa", true, false) != null and head.find_child("Visor", true, false) == null, "%s: an accessory replaces the outfit's own cap" % who)
		weapon.free()
		Outfits.apply_player(m, "")
		_check(_nodes(m) == bare_n and _visible_meshes(m) == bare_v and not WearKit.dressed(m), "%s: taking it off leaves the hero as he was (%d nodes, %d seen)" % [who, _nodes(m), _visible_meshes(m)])
		m.free()


func _skin_tris(sk: Skeleton3D) -> int:
	var skin: Material = CharacterBuilder._skin_mat(int(_root_of(sk).get_meta("skin_idx", 0)))
	var n: int = 0
	for c: Node in sk.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).visible and String(c.name).begins_with("Wear_"):
			for si: int in (c as MeshInstance3D).mesh.get_surface_count():
				if (c as MeshInstance3D).get_surface_override_material(si) == skin:
					n += ((c as MeshInstance3D).mesh.surface_get_arrays(si)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	return n


func _root_of(n: Node) -> Node:
	while n != null and not n.has_meta("skin_idx"):
		n = n.get_parent()
	return n


func _rider() -> void:
	print("-- the rider")
	Progress.equip("outfit", "outfit.ninja")
	Progress.equip("hat", "hat.non_la")
	for female: bool in [false, true]:
		var ro: Dictionary = {"preset": "rider", "seed": 2805, "female": female, "backpack": true, "clip": "ride", "glasses": false}
		SideRewards.apply_rider(ro)
		var r: Node3D = CharacterBuilder.build(ro)
		stage.add_child(r)
		var head: Node3D = (r.get_meta("rig") as Dictionary)["head"]
		_check(WearKit.dressed(r) and r.find_child("Skirt", true, false) == null and (head.get_node(^"HatFit") as Node3D).visible
			and head.get_node_or_null(^"WearHat") == null and head.get_node_or_null(^"Mask") != null,
			"%s: the rider wears the outfit; the helmet stays, no nón lá and no skirt" % ("woman" if female else "man"))
		r.free()
	Progress.equip("hat", "hat.trung")
	var ro2: Dictionary = {"preset": "rider", "seed": 2805, "clip": "ride"}
	SideRewards.apply_rider(ro2)
	var r2: Node3D = CharacterBuilder.build(ro2)
	stage.add_child(r2)
	var h2: Node3D = (r2.get_meta("rig") as Dictionary)["head"]
	_check(not (h2.get_node(^"HatFit") as Node3D).visible and h2.get_node_or_null(^"WearHat") != null, "the egg helmet replaces the bike helmet")
	r2.free()
	Progress.equip("outfit", "")
	Progress.equip("hat", "")
	var ro3: Dictionary = {}
	SideRewards.apply_rider(ro3)
	_check(not ro3.has("wear") and ro3.has("helmet_color"), "nothing worn: the rider's options are as before")


func _perks() -> void:
	print("-- perks")
	Perks.enabled = true
	Perks.reset()
	Outfits.wear("outfit", "outfit.ninja")
	_check(Perks.on("no_snitch") and "outfit" in Perks.active_sources(), "Ninja: no_snitch held")
	_check(Perks.describe("outfit").begins_with("Ninja chống nắng: "), "the profile page reads it (%s)" % Perks.describe("outfit"))
	Outfits.wear("outfit", "outfit.shipper")
	_check(not Perks.on("no_snitch") and is_equal_approx(Perks.mul("delivery_pay"), 1.1), "Shipper: delivery pay x1.1, no_snitch released")
	Outfits.wear("outfit", "outfit.bao_ve")
	_check(is_equal_approx(Perks.mul("star1_lose"), 0.85) and is_equal_approx(Perks.mul("delivery_pay"), 1.0), "Bảo vệ: star1_lose, capped at 0.85 as its text says")
	Outfits.wear("outfit", "outfit.pijama")
	_check(not "outfit" in Perks.active_sources(), "pyjamas: no perk held")
	Outfits.wear("outfit", "outfit.ninja")
	Perks.reset()
	Outfits.hold_perk()
	_check(Perks.on("no_snitch"), "held again at the start of a roam")
	Outfits.wear("outfit", "")
	Perks.enabled = false


func _police() -> void:
	print("-- shaking off the police")
	var r := StubRoam.new()
	stage.add_child(r)
	_check(Outfits.change_clothes(r)["text"] == Outfits.T_CHANGE_NONE, "no police: nothing to shake off")
	var w := StubWanted.new()
	r.add_child(w)
	r.wanted = w
	var fn: Callable = func() -> Node: return r
	_check(Outfits.booth_rows(fn).size() == 1, "wanted: the booth only offers the change")
	w.seen = true
	_check(Outfits.booth_change(r) == Outfits.T_CHANGE_SEEN and w.stars == 2, "refused while seen, with the reason")
	w.seen = false
	_check(Outfits.booth_change(r) == "" and w.stars == 1 and r.hint == Outfits.T_CHANGE_OK % 1, "unseen: a star less (%s)" % r.hint)
	_check(Outfits.booth_change(r) == Outfits.T_CHANGE_WAIT % 120, "again too soon: the seconds left (%s)" % Outfits.booth_change(r))
	w.stars = 0
	_check(Outfits.booth_change(r) == Outfits.T_CHANGE_NONE and Outfits.booth_rows(fn).size() == 17, "free: the booth sells everything too")
	r.free()


func _page() -> void:
	print("-- the wardrobe page")
	var list := VBoxContainer.new()
	stage.add_child(list)
	var r := StubRoam.new()
	stage.add_child(r)
	var pl := StubPlayer.new()
	r.add_child(pl)
	pl.model = _hero(false)
	r.player = pl
	var ph := StubPhone.new()
	ph.roam = r
	Outfits.fill_page(list, ph)
	var b: Button = list.find_child("Outfit_outfit_shipper", true, false) as Button
	_check(b != null and list.find_child("Outfit_hat_non_la", true, false) != null, "the owned pieces are listed")
	b.pressed.emit()
	_check(Outfits.current() == "outfit.shipper" and ph.n == 1 and WearKit.dressed(pl.model), "a click wears it on the hero at once")
	for c: Node in list.get_children():
		c.free()
	Outfits.fill_page(list, ph)
	_check((list.find_child("Outfit_outfit_shipper", true, false) as Button).text.ends_with(Outfits.T_WORN), "the page marks the worn one")
	Outfits.wear("outfit", "", r)
	_check(not WearKit.dressed(pl.model), "taking it off undresses him")
	list.free()
	pl.model.free()
	r.free()


## The classic art style: bodies and colours only, no error.
func _classic() -> void:
	print("-- classic style")
	CharacterBuilder.ps2 = false
	var m: Node3D = _hero(false)
	var ok: bool = true
	for id: String in Outfits.LIST.keys():
		ok = Outfits.apply_player(m, id, "hat.non_la") and ok
	Outfits.apply_player(m, "")
	_check(ok and not WearKit.dressed(m), "the classic hero changes clothes too")
	m.free()
	CharacterBuilder.ps2 = true


func _finish() -> void:
	Outfits.test_endings = null
	Perks.reset()
	TmpUser.cleanup()
	if fails.is_empty():
		print("SUCCESS test_outfits")
		quit(0)
	else:
		print("FAIL test_outfits: %d" % fails.size())
		for f: String in fails:
			print("  - ", f)
		quit(1)
