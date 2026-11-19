# File: res://tests/test_collectibles.gd
# Headless test of the 30 lost student cards (Wave 8 stream world, spec 2026-11-17-waves-8-9-master-design.md section
# 11.3, Collectibles.gd) in KHÁM PHÁ CAMPUS, on TmpUser files (never the owner's profile):
#   - placement: all 30 on dry floor with room for a person (FreeRoam.free_spot_at), at least NightRoads.CINE_CLEAR m from
#     every baked cinematic stage point (so outside BE6Site's keep-clear circles too), at least 40 m apart, near a road
#     (RoadNav finds a route from the spawn that ends within 150 m: the campus inside has no roads); the moved ones are printed;
#   - only the cards within 150 m are built; walking through one (the 4 Hz segment check) picks it up: +25 Cóc Vàng
#     once, [done] card, the node goes, the popup "THẺ SINH VIÊN THẤT LẠC ... +25 Cóc Vàng · Thẻ 1/30"; no pickup while a
#     mission holds the HUD; a profile that cannot be written keeps the card;
#   - the radar blips with the perk on, none without;
#   - Chú Bảy: "[E] Trả thẻ cho chú Bảy" only with five cards to return, +100 Cóc Vàng a batch once, his line; all
#     thirty returned unlocks the trophy; the phone list by area.
# Run:  bash tools/gdtest.sh tests/test_collectibles.gd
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
	print("== test_collectibles")
	for pair: Array in [["StageManager", "res://scripts/StageManager.gd"], ["GameFX", "res://scripts/GameFX.gd"],
			["StoryDirector", "res://scripts/story/StoryDirector.gd"]]:
		if not root.has_node(pair[0]):
			var n: Node = (load(pair[1]) as Script).new()
			n.name = pair[0]
			root.add_child(n)
	sm = root.get_node("StageManager")
	var sd: Node = root.get_node("StoryDirector")
	sd.set("save_path", TmpUser.file("coll_save.cfg"))
	StoryChapters.unlocks_path = TmpUser.file("coll_unlocks.cfg")
	Progress.path = TmpUser.file("coll_profile.cfg")
	Progress.reset_for_test()
	fr = (load("res://scenes/FreeRoam.tscn") as PackedScene).instantiate()
	fr.set("crowd_enabled", false)
	fr.set("mayhem_enabled", false)
	root.add_child(fr)
	call_deferred("_run")


func _wallet() -> int:
	return int(sm.get("wallet"))


func _put(p: Vector3) -> void:
	var pl: Node3D = fr.get("player")
	pl.global_position = p + Vector3(0.0, 0.1, 0.0)
	if pl is CharacterBody3D:
		(pl as CharacterBody3D).velocity = Vector3.ZERO


## How many of 16 level rays from 1 m above p hit something within 25 m (16 = shut in, like the fenced pitch).
func _blocked_rays(p: Vector3) -> int:
	var space: PhysicsDirectSpaceState3D = fr.get_world_3d().direct_space_state
	var from: Vector3 = p + Vector3.UP * 1.0
	var skip: Array[RID] = []
	var pl: Node = fr.get("player")
	if pl is CollisionObject3D:
		skip.append((pl as CollisionObject3D).get_rid())
	var n: int = 0
	for k: int in 16:
		var a: float = TAU * float(k) / 16.0
		var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(cos(a), 0.0, sin(a)) * 25.0)
		q.exclude = skip
		if not space.intersect_ray(q).is_empty():
			n += 1
	return n


func _run() -> void:
	for i: int in 6:
		await physics_frame
	var c: Collectibles = fr.get_node_or_null("Collectibles") as Collectibles
	if not _check(c != null, "Collectibles attached through RoamExtras"):
		_finish()
		return
	# --- placement
	_check(Collectibles._placed_for == fr.get_instance_id() and Collectibles._placed.size() == 30 and Collectibles._mesh != null,
		"placement and the shared mesh were done in _setup (under the loading card), not on the first tick")
	var t0: int = Time.get_ticks_msec()
	var pos: Array[Vector3] = Collectibles.positions(fr)
	print("  placement took %d ms" % (Time.get_ticks_msec() - t0))
	_check(pos.size() == 30 and Collectibles.CARDS.size() == 30, "thirty cards")
	var cine: PackedVector2Array = NightRoads.cine_clear_points()
	var nav: RoadNav = RoadNav.of(fr.get("md"))
	var sp: Vector3 = (fr.get("player") as Node3D).global_position
	var moved: PackedStringArray = []
	var floor_ok: bool = true
	var cine_ok: bool = true
	var gap_ok: bool = true
	var road_ok: bool = true
	var open_ok: bool = true
	for i: int in pos.size():
		var p: Vector3 = pos[i]
		var q := Vector2(p.x, p.z)
		var pl: Vector3 = Collectibles.planned(i, fr)
		var d: float = q.distance_to(Vector2(pl.x, pl.z))
		if d > 0.5:
			moved.append("%d: %.0f m" % [i + 1, d])
		if not (fr.call("free_spot_at", p, p.y) is Vector3):
			floor_ok = false
			print("    no floor for card %d at %s" % [i + 1, str(p)])
		for k: Vector2 in cine:
			if q.distance_to(k) < NightRoads.CINE_CLEAR:
				cine_ok = false
				print("    card %d is %.1f m from a cinematic stage point" % [i + 1, q.distance_to(k)])
		if BE6Site.in_keep_clear(p):
			cine_ok = false
		for j: int in i:
			if q.distance_to(Vector2(pos[j].x, pos[j].z)) < Collectibles.MIN_GAP - 0.01:
				gap_ok = false
				print("    cards %d and %d are %.1f m apart" % [j + 1, i + 1, q.distance_to(Vector2(pos[j].x, pos[j].z))])
		var route: PackedVector2Array = nav.route(Vector2(sp.x, sp.z), q) if nav else PackedVector2Array()
		var end_d: float = route[route.size() - 1].distance_to(q) if route.size() >= 2 else INF
		if end_d > 150.0:
			road_ok = false
			print("    no road near card %d (%.0f m from the route's end)" % [i + 1, end_d])
		elif end_d > 60.0:
			print("    card %d: %.0f m on foot from the nearest road (campus or estate inside)" % [i + 1, end_d])
		var shut: int = _blocked_rays(p)
		if shut >= 16:
			open_ok = false
			print("    card %d is walled in: all 16 rays at 1 m hit within 25 m" % (i + 1))
		elif shut >= 12:
			print("    card %d: %d of 16 rays blocked within 25 m (still open)" % [i + 1, shut])
	print("  moved off the table point (45 m rule, 40 m gap, floor): ", ", ".join(moved))
	_check(floor_ok, "every card stands on dry floor with room for a person")
	_check(cine_ok, "every card is 45 m or more from every baked cinematic stage point (and outside the BE6 keep-clear)")
	_check(gap_ok, "the cards are at least 40 m apart")
	_check(open_ok, "no card is walled in (16 rays at 1 m height: not all blocked within 25 m)")
	_check(road_ok, "every card is reachable (a road route from the spawn ends within 150 m: the campus and estate insides have no roads)")
	# --- building near the player only
	var k4: int = 3   # Lê Thị Deadline, the bus stop opposite BS11
	_put(pos[k4] + Vector3(6.0, 0.0, 0.0))
	await physics_frame
	c.refresh_nodes(fr.call("roam_position"))
	var near_n: int = 0
	for i: int in pos.size():
		if Vector2(pos[i].x, pos[i].z).distance_to(Vector2(pos[k4].x, pos[k4].z)) <= Collectibles.BUILD_M - 8.0:
			near_n += 1
	_check(c.nodes.has(k4) and c.get_node_or_null("Card_c04") != null and c.nodes.size() <= near_n + 1 and c.nodes.size() >= 1,
		"only the cards near the player are built (%d)" % c.nodes.size())
	var mi: MeshInstance3D = (c.nodes[k4] as Node3D).get_child(0) as MeshInstance3D if c.nodes.has(k4) else null
	var c2: Node3D = null
	for v: Variant in c.nodes.values():
		if v != c.nodes.get(k4):
			c2 = v
	_check(mi != null and mi.material_override is ShaderMaterial and (c2 == null or (c2.get_child(0) as MeshInstance3D).mesh == mi.mesh),
		"one shared mesh and shader material")
	# --- no pickup in a mission hold
	var hold := RefCounted.new()
	HudSlots.hold(hold)
	c.tick()
	_put(pos[k4] + Vector3(-6.0, 0.0, 0.0))
	await physics_frame
	c.tick()
	_check(not Collectibles.found(k4), "no pickup while a mission holds the HUD")
	HudSlots.drop(hold)
	# --- a failed write keeps the card
	Progress.fail_writes = true
	_check(not c.pick(k4) and not Collectibles.found(k4), "a profile that cannot be written keeps the card")
	Progress.fail_writes = false
	# --- the pickup: through it at 4 Hz on the bike's step (a fresh segment start: the held ticks moved the player across)
	c.set("_last_pos", Vector3(INF, INF, INF))
	_put(pos[k4] + Vector3(5.0, 0.0, 0.0))
	await physics_frame
	c.tick()
	var w0: int = _wallet()
	_put(pos[k4] + Vector3(-5.0, 0.0, 0.0))
	await physics_frame
	c.tick()
	_check(Collectibles.found(k4) and _wallet() == w0 + 25, "passing through the card picks it up: +25 Cóc Vàng")
	_check(c.last_line.contains("THẺ SINH VIÊN THẤT LẠC") and c.last_line.contains("Lê Thị Deadline") and c.last_line.contains("+25 Cóc Vàng · Thẻ 1/30"),
		"the popup (%s)" % c.last_line.replace("\n", " / "))
	_check(c.popup != null and c.popup.visible, "the popup shows")
	_check(not c.nodes.has(k4), "the card's node goes")
	_check(not c.pick(k4) and _wallet() == w0 + 25, "a card pays once")
	# --- radar
	Perks.enabled = true
	_check(c.blips().is_empty(), "no radar blips without the perk")
	Perks.hold("test_radar", {Collectibles.RADAR_PERK: true})
	var far_ok: bool = true
	_put(pos[0] + Vector3(30.0, 0.0, 0.0))
	await physics_frame
	var bl: Array[Dictionary] = c.blips()
	for b: Dictionary in bl:
		far_ok = far_ok and (b["pos"] as Vector2).distance_to(Vector2(fr.call("roam_position").x, fr.call("roam_position").z)) <= Collectibles.RADAR_M
	_check(not bl.is_empty() and far_ok, "the perk puts the cards within 80 m on the radar (%d)" % bl.size())
	Perks.release("test_radar")
	Perks.hold("test_radar", {Collectibles.RADAR_PERK: true, "collect_radar_m": 5.0})   # w9-allies: the reach is a Perks key
	_check(c.blips().size() < bl.size(), "collect_radar_m sets the reach (%d within 5 m)" % c.blips().size())
	Perks.release("test_radar")
	Perks.enabled = false
	# --- Chú Bảy
	var booth: Vector3 = c.booth_pos()
	_put(booth)
	await physics_frame
	var best: Dictionary = Interact.best(fr.call("roam_position"), false, fr)
	_check(String(best.get("label", "")) != Collectibles.T_RETURN, "no return with one card")
	for i: int in [0, 1, 2, 4]:
		c.pick(i)
	_check(Collectibles.returnable() == 1, "five cards: one batch to return")
	best = Interact.best(fr.call("roam_position"), false, fr)
	_check(String(best.get("label", "")) == Collectibles.T_RETURN, "[E] Trả thẻ cho chú Bảy at the main gate (%s)" % str(best.get("label", "")))
	var w1: int = _wallet()
	_check(Interact.press(fr.call("roam_position"), false, fr) and _wallet() == w1 + 100 and Collectibles.returned_count() == 1
		and c.last_line.begins_with(Collectibles.RETURN_LINE), "returning pays 100 once, with Chú Bảy's line (%s)" % c.last_line)
	_check(c.return_cards() == 0 and _wallet() == w1 + 100, "nothing more to return")
	for i: int in 30:
		c.pick(i)
	var w2: int = _wallet()
	_check(c.return_cards() == 500 and _wallet() == w2 + 500 and Collectibles.returned_count() == 6 and Progress.has(Collectibles.TROPHY),
		"all thirty returned: 5 more batches and the trophy")
	_check(Progress.count("card") == 30, "the completion group counts 30")
	# --- the phone list
	var list := VBoxContainer.new()
	root.add_child(list)
	Collectibles.build_list(list, null)
	var txt: PackedStringArray = []
	for l: Node in list.get_children():
		txt.append((l as Label).text)
	var all: String = "\n".join(txt)
	_check(all.contains("BE6 và Vinhomes   10/10") and all.contains("Campus FPTU   10/10") and all.contains("Lò Văn Tèo · K17: nợ môn 9 lần"),
		"the phone list by area")
	list.queue_free()
	_finish()


func _finish() -> void:
	if fr != null and is_instance_valid(fr):
		fr.queue_free()
	Progress.reset_for_test()
	Progress.path = Progress.PATH
	StoryChapters.unlocks_path = StoryChapters.UNLOCKS_PATH
	TmpUser.cleanup()
	if fails.is_empty():
		print("SUCCESS test_collectibles")
		quit(0)
	else:
		print("FAIL test_collectibles: %d failure(s)" % fails.size())
		quit(1)
