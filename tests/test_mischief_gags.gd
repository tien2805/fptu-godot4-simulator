# File: res://tests/test_mischief_gags.gd
# Headless test of the 12 gag props and the five dogs (Wave 10 stream mischief2, spec 11.5; plan
# docs/superpowers/plans/2026-11-26-w10-mischief2.md T4). On the stand-in roam (tests/support/mischief_roam.gd): every gag
# is built with the gold rim on its [E], keeps clear of the baked cinematic stages, tells its joke and marks the group
# "gag" (12); the room, the bike and a cut refuse; the dogs are tinted, take a pet and a cá viên, follow and go home;
# live_dogs() and keepout() hold their contracts. Progress points at a TmpUser file; everything is removed on exit.
# Run:  bash tools/gdtest.sh tests/test_mischief_gags.gd
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")
const StubRoam: Script = preload("res://tests/support/mischief_roam.gd")
const MW: Script = preload("res://tests/support/mayhem_world.gd")
const WATCHDOG_FRAMES: int = 3000

var fails: Array[String] = []
var frames: int = 0
var step: int = 0
var roam: Node3D
var book: MischiefBook
var gp: GagProps
var tpc: ThirdPersonController
var floor_body: StaticBody3D
var n_profile: int = 0
var sections: Array[Callable] = []
var weapons: WeaponDirector
var emotes: EmoteDirector
var wanted: WantedDirector
var traffic: RoamTraffic
var fbike: StubRoam.FakeBike


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  FAIL ", msg)
	return ok


func _initialize() -> void:
	print("== test_mischief_gags")
	for pair: Array in [["StageManager", "res://scripts/StageManager.gd"], ["GameFX", "res://scripts/GameFX.gd"]]:
		if not root.has_node(pair[0]):
			var n: Node = (load(pair[1]) as Script).new()
			n.name = pair[0]
			root.add_child(n)
	sections = [_table, _places, _use_all, _refuse, _cut, _dogs, _dog_far, _contracts]


func _process(_d: float) -> bool:
	frames += 1
	if frames > WATCHDOG_FRAMES:
		fails.append("watchdog (step %d)" % step)
		_finish()
		return true
	if frames < 3:
		return false
	if step == 0:
		_world()
		step = 1
		return false
	var i: int = step - 1
	if i >= sections.size():
		_finish()
		return true
	_fresh()
	(sections[i] as Callable).call()
	step += 1
	return false


func _world() -> void:
	floor_body = MW.floor_box(root, 6000.0)
	floor_body.global_position = Vector3(2500.0, -0.5, 0.0)
	roam = StubRoam.new()
	roam.name = "FreeRoam"
	roam.md = MapData.load_default()
	roam.pedestrians = StubRoam.FakeSpawner.new()
	roam.add_child(roam.pedestrians)
	root.add_child(roam)
	tpc = ThirdPersonController.new()
	tpc.name = "Player"
	tpc.capture_on_click = false
	roam.add_child(tpc)
	roam.player = tpc
	fbike = StubRoam.FakeBike.new()
	fbike.name = "Bike"
	roam.add_child(fbike)
	roam.bike = fbike
	weapons = WeaponDirector.new()
	roam.weapons = weapons
	emotes = EmoteDirector.new()
	roam.emotes = emotes
	wanted = WantedDirector.new()
	roam.wanted = wanted
	traffic = RoamTraffic.new()
	roam.traffic = traffic


func _fresh() -> void:
	if book and is_instance_valid(book):
		book.get_parent().remove_child(book)
		book.free()
	Progress.reset_for_test()
	n_profile += 1
	Progress.path = TmpUser.file("profile_gags_%d.cfg" % n_profile)
	roam.mission = false
	roam.cine_player = null
	roam.mounted = false
	roam.blocked = false
	if roam.has_meta(&"in_room"):
		roam.remove_meta(&"in_room")
	wanted.heat = 0.0
	wanted.stars = 0
	tpc.controls_enabled = true
	tpc.teleport(Vector3(2600.0, 0.0, 200.0), 0.0)
	fbike.global_position = tpc.global_position
	book = MischiefBook.attach(roam) as MischiefBook
	book.manual = true
	roam.add_child(book)
	gp = book.gag_props


func _steps(secs: float, dt: float = 0.05) -> void:
	for k: int in int(ceil(secs / dt)):
		book.advance(dt)


func _stand(p: Vector3) -> void:
	tpc.teleport(Vector3(p.x, 0.0, p.z), 0.0)
	fbike.global_position = tpc.global_position + Vector3(6.0, 0.0, 0.0)


func _label() -> String:
	return String(Interact.best(tpc.global_position, false, roam).get("label", ""))


func _cine_gap(q: Vector2) -> float:
	var best: float = INF
	for c: Vector2 in NightRoads.cine_clear_points():
		best = minf(best, c.distance_to(q))
	return best


func _symbols(text: String) -> String:
	var bad: String = ""
	for i: int in range(text.length()):
		var c: int = text.unicode_at(i)
		if c >= 0x1F000 or (c >= 0x2600 and c <= 0x27BF) or (c >= 0x2B00 and c <= 0x2BFF) or (c >= 0x2300 and c <= 0x23FF) \
				or c == 0xFE0F or c == 0x2026:
			bad += char(c)
	return bad


# ---------------------------------------------------------------------------
## Twelve gags with their meshes, the gold rim on each [E] and a fade distance; the completion group "Trò vặt" (12).
func _table() -> void:
	print("  table")
	var ids: Dictionary = {}
	var bad: String = ""
	for g: Dictionary in GagProps.GAGS:
		ids[String(g["id"])] = true
		bad += _symbols(String(g["title"])) + _symbols(String(g["label"]))
	_check(GagProps.GAGS.size() == 12 and ids.size() == 12, "12 gags, 12 ids (%d)" % ids.size())
	_check(bad == "", "no emoji in the gag texts: %s" % bad)
	var grp: Dictionary = {}
	for g: Dictionary in Progress.groups():
		if String(g["id"]) == "gag":
			grp = g
	_check(int(grp.get("total", 0)) == 12 and String(grp.get("title", "")) == "Trò vặt", "the completion group Trò vặt, 12 (%s)" % str(grp))
	_check(gp != null and gp in book.extras and gp.gags.size() == 12, "the book holds the gags (in extras)")
	var no_rim: Array[String] = []
	var no_vis: Array[String] = []
	for i: int in gp.gags.size():
		var g: Dictionary = gp.gags[i]
		var id: String = String(GagProps.GAGS[i]["id"])
		var e: Dictionary = Interact._entries.get(int(g["entry"]), {})
		var rim: Variant = e.get("rim", null)
		if id == "bang_tin" and GagProps.home_board():
			continue                                   # home's board: rimmed once its NoticeBoard node is found
		if not (rim is Node3D) or (rim as Node3D).find_children("*", "MeshInstance3D", true, false).is_empty():
			no_rim.append(id)
		var n: Node3D = g["node"]
		for c: Node in n.find_children("*", "GeometryInstance3D", true, false):
			if (c as GeometryInstance3D).visibility_range_end <= 0.0:
				no_vis.append(id)
				break
		if not is_equal_approx(float(e.get("radius", 0.0)), GagProps.USE_R):
			no_rim.append(id + " (radius)")
	_check(no_rim.is_empty(), "every gag's [E] carries the gold rim, radius 2.5: %s" % str(no_rim))
	_check(no_vis.is_empty(), "every gag mesh fades out: %s" % str(no_vis))
	_check(gp.get_node_or_null("Gag_khoan/Sign") is Label3D and (gp.get_node("Gag_khoan/Sign") as Label3D).text.contains("09xx.xxx.xxx"),
		"gag 9: its own KHOAN pole, a parody number")


## Every gag and dog keeps clear of the baked cinematic stages: 8 m at BE6 and on campus, 45 m elsewhere; the BE6 ones out
## of BE6Site's keep-clear circles.
func _places() -> void:
	print("  places")
	var cxf: Transform3D = CampusDetectors.xf(book)
	var close: Array[String] = []
	for i: int in GagProps.GAGS.size():
		var g: Dictionary = GagProps.GAGS[i]
		var p: Vector3 = GagProps.gag_point(g, cxf)
		var local: bool = String(g["where"]) in ["be6", "board", "toad"]
		var need: float = GagProps.MIN_CINE_M if local else GagProps.FAR_CINE_M
		if String(g["id"]) == "bang_tin" and GagProps.home_board():
			continue                                   # home's board: home's own placement
		var gap: float = _cine_gap(Vector2(p.x, p.z))
		if gap < need or (String(g["where"]) in ["be6", "board"] and BE6Site.in_keep_clear(p)):
			close.append("%s %.1f" % [String(g["id"]), gap])
		var built: Vector3 = (gp.gags[i]["node"] as Node3D).global_position
		if Vector2(built.x, built.z).distance_to(Vector2(p.x, p.z)) > 0.01:
			close.append("%s moved" % String(g["id"]))
	for k: int in GagProps.DOGS.size():
		var d: Array = GagProps.DOGS[k]
		var q: Vector3 = GagProps.dog_point(d, cxf)
		var need: float = GagProps.MIN_CINE_M if String(d[1]) in ["be6", "canteen"] else GagProps.FAR_CINE_M
		var gap: float = _cine_gap(Vector2(q.x, q.z))
		if gap < need or (String(d[1]) == "be6" and BE6Site.in_keep_clear(q)):
			close.append("dog %s %.1f" % [String(d[0]), gap])
	_check(close.is_empty(), "gags and dogs clear of the cinematic stages: %s" % str(close))
	var tw: Vector3 = cxf * CampusDetectors.toad_local()
	_check(MischiefBook.flat(gp.gags[GagProps.gag_index("coc_vang")]["pos"], tw) < 0.01, "gag 12: [E] at the Cóc Vàng statue")
	_check(CampusDetectors.on_campus(book, tw) and CampusDetectors.on_campus(book, gp.dogs[3]["home"]), "the toad and the canteen dog on campus")


## [E] at each gag: its label, its joke (a bubble, a sound, an animation), the mark; 12 of 12 at the end.
func _use_all() -> void:
	print("  use all")
	var missing: Array[String] = []
	for i: int in GagProps.GAGS.size():
		var g: Dictionary = GagProps.GAGS[i]
		var id: String = String(g["id"])
		var pos: Vector3 = gp.gags[i]["pos"]
		_stand(pos)
		if _label() != String(g["label"]):
			missing.append("%s label '%s'" % [id, _label()])
			continue
		var was: Vector3 = tpc.global_position
		if not Interact.press(tpc.global_position, false, roam):
			missing.append(id + " press")
			continue
		_check(_label() != String(g["label"]), "%s: no second [E] while it plays" % id)
		match id:
			"may_gap":
				_steps(1.0)
				var claw: Node3D = gp.get_node("Gag_may_gap/Claw")
				_check(claw.position.y < 1.5, "gag 1: the claw goes down (%.2f)" % claw.position.y)
				_steps(1.4)
				_check(book.bubbles_shown() > 0, "gag 1: Gần được rồi... rớt.")
				_steps(1.2)
				_check(is_equal_approx(claw.position.y, 1.72), "gag 1: the claw back up")
			"xe_day":
				_check(not tpc.controls_enabled, "gag 8: riding the cart, no controls")
				_steps(1.7)
				_check(MischiefBook.flat(tpc.global_position, was) > 3.5, "gag 8: the cart rolls ~5 m with the hero (%.1f)" % MischiefBook.flat(tpc.global_position, was))
				var cart: Node3D = gp.get_node("Gag_xe_day/Cart")
				_check(absf(cart.rotation.z) > 1.0, "gag 8: it tips over")
				_steps(1.5)
				_check(tpc.controls_enabled, "gag 8: the controls back after the fall")
			"ghe_mat_xa":
				_check(not tpc.controls_enabled, "gag 10: sat in the chair")
				_steps(GagProps.CHAIR_S + 0.1)
				_check(tpc.controls_enabled, "gag 10: up again after 3 s")
			_:
				_steps(1.8)                             # a line comes within 1.6 s (the ATM's slip, the chimes' dog)
				_check(book.bubbles_shown() > 0, "%s: a line" % id)
		_steps(3.5)
		if not Progress.done("gag", id):
			missing.append(id + " mark")
	_check(missing.is_empty(), "every gag: label, joke, mark: %s" % str(missing))
	_check(Progress.count("gag") == 12, "12 of 12 Trò vặt (%d)" % Progress.count("gag"))
	_check(tpc.controls_enabled, "the hero has his controls")
	# a second use plays again and adds nothing
	_stand(gp.gags[GagProps.gag_index("wifi")]["pos"])
	_check(Interact.press(tpc.global_position, false, roam) and Progress.count("gag") == 12, "a gag plays again, counted once")


## Inside the room, under mayhem_blocked and on the bike: no gag.
func _refuse() -> void:
	print("  refuse")
	var pos: Vector3 = gp.gags[GagProps.gag_index("atm")]["pos"]
	_stand(pos)
	_check(_label() == "Rút tiền", "the ATM offers [E]")
	roam.set_meta(&"in_room", true)
	_check(_label() == "" and not gp.use("atm"), "inside the room: no gag")
	roam.remove_meta(&"in_room")
	roam.blocked = true
	_check(_label() == "" and not gp.use("atm"), "mayhem_blocked: no gag")
	roam.blocked = false
	roam.mounted = true
	_check(not gp.use("atm") and not Progress.done("gag", "atm"), "on the bike: no gag")
	roam.mounted = false
	_check(gp.use("atm") and Progress.done("gag", "atm"), "on foot again: the ATM")


## A story mission hides everything and stops a ride with the controls given back; a cinematic leaves the controls to it.
func _cut() -> void:
	print("  cut")
	_stand(gp.gags[GagProps.gag_index("xe_day")]["pos"])
	_check(Interact.press(tpc.global_position, false, roam) and not tpc.controls_enabled, "the cart ride starts")
	_steps(0.5)
	roam.mission = true
	_steps(0.3)
	_check(not gp.visible and gp._anims.is_empty() and tpc.controls_enabled, "a story mission: hidden, the ride stopped, controls back")
	_check(_label() == "", "no [E] during the mission")
	var cart: Node3D = gp.get_node("Gag_xe_day/Cart")
	_check(cart.position.length() < 0.01 and absf(cart.rotation.z) < 0.01, "the cart is home, standing")
	roam.mission = false
	_steps(0.3)
	_stand(gp.gags[GagProps.gag_index("xe_day")]["pos"])
	_check(gp.visible and _label() == "Đẩy xe", "the mission over: the gags are back (%s)" % _label())
	_stand(gp.gags[GagProps.gag_index("ghe_mat_xa")]["pos"])
	_check(Interact.press(tpc.global_position, false, roam) and not tpc.controls_enabled, "the massage starts")
	roam.cine_player = RefCounted.new()
	_steps(0.3)
	_check(not gp.visible and not tpc.controls_enabled, "a cinematic: hidden, the controls stay with it")
	roam.cine_player = null
	tpc.controls_enabled = true


## Five tinted dogs: [E] pets, then a cá viên (15 CV) makes one follow 60 s, then it walks home; no money, no follow.
func _dogs() -> void:
	print("  dogs")
	_check(gp.dogs.size() == 5, "five dogs (%d)" % gp.dogs.size())
	var tints: Array[String] = []
	for k: int in gp.dogs.size():
		var dog: StoryShiba = gp.dogs[k]["node"]
		var torso := dog.find_child("Torso", true, false) as MeshInstance3D
		var col: Color = (torso.material_override as StandardMaterial3D).albedo_color if torso else Color.BLACK
		if not col.is_equal_approx(GagProps.DOGS[k][3]) or col.is_equal_approx(StoryShiba.COL_FUR):
			tints.append(String(GagProps.DOGS[k][0]))
	_check(tints.is_empty(), "every dog has its own fur: %s" % str(tints))
	var lu := StoryShiba.new()                         # off the tree (a root child would be taken for a scene by GameFX)
	_check(((lu.find_child("Torso", true, false) as MeshInstance3D).material_override as StandardMaterial3D).albedo_color.is_equal_approx(StoryShiba.COL_FUR),
		"Lu keeps his own colour")
	lu.free()
	var d: Dictionary = gp.dogs[1]                     # the park dog
	var dog: StoryShiba = d["node"]
	var home: Vector3 = d["home"]
	_stand(home + Vector3(1.2, 0.0, 0.0))
	_steps(0.3)
	_check(_label() == GagProps.T_PET, "[E] Vuốt ve chó (%s)" % _label())
	_check(Interact.press(tpc.global_position, false, roam), "a pet")
	_check(_label() == GagProps.T_FEED % GagProps.FISH_PRICE, "then [E] Cho ăn cá viên · 15 Cóc Vàng (%s)" % _label())
	var sm: Node = root.get_node("StageManager")
	sm.set("wallet", 5)
	_check(Interact.press(tpc.global_position, false, roam) and String(d["state"]) == "home" and int(sm.get("wallet")) == 5,
		"5 CV: no cá viên, no follow")
	sm.set("wallet", 40)
	_check(Interact.press(tpc.global_position, false, roam) and String(d["state"]) == "follow" and int(sm.get("wallet")) == 25,
		"a cá viên: 15 CV, the dog follows")
	_check(gp.following() == 1, "one dog follows")
	tpc.teleport(home + Vector3(12.0, 0.0, 6.0), 0.0)
	_steps(3.0)
	_check(MischiefBook.flat(dog.global_position, tpc.global_position) < 3.0, "it runs after the hero (%.1f m)" % MischiefBook.flat(dog.global_position, tpc.global_position))
	tpc.teleport(home + Vector3(30.0, 0.0, 30.0), 0.0)
	_steps(0.5)
	_check(MischiefBook.flat(dog.global_position, tpc.global_position) < 3.0, "left far behind, it catches up")
	_steps(GagProps.FOLLOW_S)
	_check(String(d["state"]) != "follow", "after 60 s it goes home")
	tpc.teleport(home + Vector3(2.0, 0.0, 0.0), 0.0)
	_steps(30.0)
	_check(String(d["state"]) == "home" and MischiefBook.flat(dog.global_position, home) < 0.5, "home again (%s, %.1f m)" % [String(d["state"]), MischiefBook.flat(dog.global_position, home)])
	_check(_label() == GagProps.T_PET, "a pet again after the walk home")


## A dog far from the hero is hidden and does not animate.
func _dog_far() -> void:
	print("  dog far")
	var d: Dictionary = gp.dogs[4]
	var dog: StoryShiba = d["node"]
	_stand(d["home"] + Vector3(2.0, 0.0, 0.0))
	_steps(0.3)
	_check(dog.visible and dog.is_processing(), "a near dog shows and wags")
	_stand(d["home"] + Vector3(GagProps.DOG_VIS_M + 20.0, 0.0, 0.0))
	_steps(0.3)
	_check(not dog.visible and not dog.is_processing(), "a far dog is hidden and still")


## live_dogs(): the five dogs, plus Lu once pet.lu is owned and placed; keepout(): every gag, dog, row and aunty spot.
func _contracts() -> void:
	print("  contracts")
	_check(GagProps.live_dogs().size() == 5, "live_dogs: five (%d)" % GagProps.live_dogs().size())
	var lu := StoryShiba.new()
	lu.add_to_group("lu")
	roam.add_child(lu)
	_check(GagProps.live_dogs().size() == 5, "Lu placed but pet.lu not owned: still five")
	Progress.unlock("pet.lu", true)
	_check(GagProps.live_dogs().size() == 6 and GagProps.live_dogs().has(lu), "pet.lu owned and placed: six")
	lu.free()
	var t0: int = Time.get_ticks_usec()
	var ko: Array = GagProps.keepout(roam.md)
	var us: int = Time.get_ticks_usec() - t0
	_check(ko.size() == 12 + 5 + 4 + 2, "keepout: 12 gags, 5 dogs, 4 rows, 2 aunties (%d)" % ko.size())
	var bad: int = 0
	for k: Variant in ko:
		if not (k is Array) or not ((k as Array)[0] is Vector2) or float((k as Array)[1]) <= 0.0:
			bad += 1
	_check(bad == 0, "keepout: [Vector2, radius] discs")
	var uncovered: Array[String] = []
	for i: int in gp.gags.size():
		var n: Node3D = gp.gags[i]["node"]
		if n == null:
			continue
		var hit: bool = false
		for k: Array in ko:
			if Vector2(n.global_position.x, n.global_position.z).distance_to(k[0]) <= float(k[1]):
				hit = true
		if not hit:
			uncovered.append(String(GagProps.GAGS[i]["id"]))
	_check(uncovered.is_empty(), "keepout covers every built gag: %s" % str(uncovered))
	_check(us < 50000, "keepout is cheap (%d us)" % us)
	print("  keepout %d us" % us)
	# the frame cost (reported, not gated): the book's whole advance and Interact.best with everything idle at BE6
	_stand(GagProps.be6_point(4.0, 0.0))
	var n: int = 600
	var a0: int = Time.get_ticks_usec()
	for k: int in n:
		book.advance(1.0 / 60.0)
	var adv: float = float(Time.get_ticks_usec() - a0) / float(n)
	var b0: int = Time.get_ticks_usec()
	for k: int in n:
		Interact.best(tpc.global_position, false, roam)
	var bst: float = float(Time.get_ticks_usec() - b0) / float(n)
	print("  frame cost: book.advance %.1f us, Interact.best %.1f us (%d entries)" % [adv, bst, Interact._entries.size()])
	book.get_parent().remove_child(book)
	book.free()
	book = null
	_check(GagProps.live_dogs().is_empty(), "live_dogs: none once the book is gone")


func _finish() -> void:
	if book and is_instance_valid(book):
		book.free()
	for o: Variant in [weapons, emotes, wanted, traffic]:
		if is_instance_valid(o):
			(o as Node).free()
	if roam and is_instance_valid(roam):
		roam.free()
	Progress.reset_for_test()
	Progress.path = Progress.PATH
	TmpUser.cleanup()
	if fails.is_empty():
		print("SUCCESS: test_mischief_gags")
		quit(0)
	else:
		print("FAIL: test_mischief_gags (%d)" % fails.size())
		for f: String in fails:
			print("  - ", f)
		quit(1)
