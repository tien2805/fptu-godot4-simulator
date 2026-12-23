# File: res://tests/test_wanted.gd
# Headless test of the Phase W wanted level (spec W-D6, section 4, section 7 "Wanted"): heat -> stars at 4 / 12 / 25, only
# rising with heat; with nobody seeing the player the level drops one star after 12 / 20 / 30 s and the heat falls to that
# star's threshold; every crime restarts the search; below one star the heat fades; an observer with line of sight keeps
# the level, a wall breaks the sight; the radar search circle (centre = last seen, radius 30 / 40 / 50 m) shows only while
# nobody sees the player and is drawn; ViceHUD shows 3-cell stars with the campus / street label; busted / service ignore
# heat. Part B (FreeRoam, crowd off): WeaponDirector.mayhem feeds the level, the HUD has 3 star cells, campus vs streets,
# the wheel is blocked while the wanted state is not "free".
# Uses WantedDirector.tick(delta) directly (physics process off) for the long timers; counts physics frames otherwise.
# Run:  godot --headless --path . --script tests/test_wanted.gd
extends SceneTree

const World: Script = preload("res://tests/support/mayhem_world.gd")

var fails: Array[String] = []
var frames: int = 0
var phase: String = ""
var t0: int = 0
var started: bool = false
var arena: Node3D
var player: ThirdPersonController
var wanted: WantedDirector
var vh: ViceHUD
var classic: ViceStars
var campus: bool = false
var changes: Array[int] = []
var cleared_n: int = 0
var escapes: Array[int] = []
var roam: Node3D


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)
		print("  ✗ ", msg)


func _initialize() -> void:
	Engine.max_fps = 60
	CharacterBuilder.ps2 = true
	CharacterBuilder.toon = false
	CharacterBuilder.head_scale_default = 1.0
	print("--- TEST WANTED LEVEL ---")
	_check(WantedDirector.stars_for(3.9) == 0 and WantedDirector.stars_for(4.0) == 1 and WantedDirector.stars_for(11.9) == 1, "1 star at 4 heat")
	_check(WantedDirector.stars_for(12.0) == 2 and WantedDirector.stars_for(25.0) == 3 and WantedDirector.stars_for(100.0) == 3, "2 stars at 12, 3 at 25, never more")
	physics_frame.connect(_on_physics)


func _ticks(n: int) -> void:
	for i: int in n:
		wanted.tick(1.0)


func _next(p: String) -> void:
	phase = p
	t0 = frames


func _on_physics() -> void:
	frames += 1
	if not started:
		started = true
		arena = Node3D.new()
		root.add_child(arena)
		World.floor_box(arena)
		player = World.player(arena, Vector3.ZERO, 0.0)
		vh = ViceHUD.new()
		vh.name = "ViceHUD"
		arena.add_child(vh)
		var layer := CanvasLayer.new()
		arena.add_child(layer)
		classic = ViceStars.new()
		classic.cells = 3
		layer.add_child(classic)
		wanted = WantedDirector.new()
		wanted.name = "Wanted"
		arena.add_child(wanted)
		wanted.setup({"player": player, "vice_hud": vh, "classic_stars": classic, "is_campus_fn": func(_p: Vector3) -> bool: return campus})
		wanted.spawning = false
		wanted.set_physics_process(false)
		wanted.stars_changed.connect(func(s: int) -> void: changes.append(s))
		wanted.cleared.connect(func() -> void: cleared_n += 1)
		wanted.escaped.connect(func(pk: int) -> void: escapes.append(pk))
		_next("a")
		return
	var t: int = frames - t0
	match phase:
		"a":
			if t == 2:
				_part_a()
				World.wall(arena, Vector3(0.0, 1.5, -5.0), Vector3(6.0, 3.0, 0.5))
				_next("b")
		"b":
			if t == 3:
				_part_b()
			if t == 12:
				_check(vh.radar.search_draws > 0, "the radar draws the search circle")
				_part_w10()
				_start_freeroam()
		"c":
			if t == 60:
				_part_c()


func _part_a() -> void:
	wanted.add_heat(3.9)
	_check(wanted.stars == 0, "3.9 heat: no star")
	wanted.add_heat(0.1)
	_check(wanted.stars == 1 and changes.size() == 1 and changes[0] == 1, "4 heat: 1 star (stars_changed)")
	_check(vh.stars.filled == 1 and vh.stars.visible and vh.stars_label.text == WantedDirector.LABEL_WATCH, "ViceHUD shows 1 star, the street label (w10: DÂN PHÒNG ĐANG TÌM)")
	_check(not classic.visible, "the classic star row stays hidden in vice style")
	wanted.add_heat(8.0)
	_check(wanted.stars == 2, "12 heat: 2 stars")
	wanted.add_heat(13.0)
	wanted.add_heat(50.0)
	_check(wanted.stars == 3, "25+ heat: 3 stars, never more")
	_ticks(1)
	var sa: Vector3 = wanted.search_area()
	_check(is_equal_approx(sa.z, 50.0) and vh.radar.search.is_equal_approx(sa), "nobody sees him: search circle 50 m at 3 stars on the radar")
	_ticks(28)
	_check(wanted.stars == 3, "3 stars kept for 29 s")
	_ticks(1)
	_check(wanted.stars == 2 and is_equal_approx(wanted.heat, 12.0), "after 30 s unseen: 2 stars, heat 12")
	_ticks(19)
	_check(wanted.stars == 2, "2 stars kept for 19 s")
	_ticks(1)
	_check(wanted.stars == 1 and is_equal_approx(wanted.heat, 4.0), "after 20 s more: 1 star, heat 4")
	_ticks(12)
	_check(wanted.stars == 0 and wanted.heat == 0.0 and cleared_n == 1, "after 12 s more: cleared")
	_check(escapes == [3] and wanted.last_clear == "escape", "the stars ran out: escaped(3) (the peak), last_clear escape")
	_check(not vh.stars.visible and wanted.search_area() == Vector3.ZERO, "no stars, no search circle")
	wanted.add_heat(4.0)
	_ticks(8)
	wanted.add_heat(0.5)
	_ticks(8)
	_check(wanted.stars == 1, "a new crime restarts the 12 s search")
	_ticks(4)
	_check(wanted.stars == 0, "12 s after the last crime: cleared")
	wanted.add_heat(13.0)
	wanted.clear()
	_check(escapes == [3, 1] and wanted.stars == 0 and wanted.last_clear == "clear" and wanted.peak_stars == 0,
		"clear() (a mission start, community service) sends cleared but never escaped")
	wanted.add_heat(3.0)
	_ticks(5)
	_check(absf(wanted.heat - 2.0) < 0.01, "below one star the heat fades 0.2 / s (%.2f)" % wanted.heat)
	var o := Node3D.new()
	o.name = "Observer"
	arena.add_child(o)
	o.global_position = Vector3(0.0, 0.0, -10.0)
	wanted.add_observer(o)
	wanted.add_heat(2.5)
	_ticks(15)
	_check(wanted.stars == 1 and wanted.seen and wanted.search_area() == Vector3.ZERO, "an observer with line of sight keeps the level, no search circle")


func _part_b() -> void:
	_ticks(1)
	_check(not wanted.seen, "the wall breaks the line of sight")
	var sa: Vector3 = wanted.search_area()
	_check(is_equal_approx(sa.z, 30.0) and Vector2(sa.x, sa.y).length() < 0.5, "search circle 30 m around the last seen point (%s)" % sa)
	_ticks(10)
	_check(wanted.stars == 1, "1 star kept for 11 s behind the wall")
	_ticks(1)
	_check(wanted.stars == 0, "lost after 12 s")
	campus = true
	wanted.add_heat(4.0)
	_check(vh.stars_label.text == WantedDirector.LABEL_CAMPUS, "campus label")
	wanted.state = "service"
	wanted.add_heat(30.0)
	_check(wanted.stars == 1, "heat is ignored while busted / in community service")
	wanted.state = "free"
	_ticks(1)
	campus = false
	_ticks(2)
	_check(vh.stars_label.text == WantedDirector.LABEL_WATCH, "leaving the campus with a star: the label switches to the street one within 1 s (R4-I2)")


## w10-world2 (spec 10.3): the telling-off level, the room decay (the call and home's roam meta), change clothes, the tips.
func _part_w10() -> void:
	_check(not wanted.tip_log.is_empty() and wanted.tip_log[0] == String(WantedDirector.TIPS[0][2]), "the first star rise showed the first way-out tip")
	var obs: Node = arena.get_node_or_null("Observer")
	if obs != null:
		wanted.remove_observer(obs as Node3D)
		obs.free()
	wanted.clear()
	var stub: Node3D = (load("res://tests/support/wanted_roam.gd") as Script).new()
	arena.add_child(stub)
	stub.set("player", player)
	var ped: Pedestrian = World.ped(arena, Vector3(6.0, 0.0, 3.0), 11, player)
	var far_ped: Pedestrian = World.ped(arena, Vector3(30.0, 0.0, 0.0), 12, player)
	(stub.get("pedestrians") as Node).set("list", [far_ped, ped])
	wanted.roam = stub
	var told: Array[Vector3] = []
	wanted.told_off.connect(func(at: Vector3) -> void: told.append(at))
	wanted.clock += WantedDirector.TELL_GAP_S        # part A's fading 3 heat was a telling-off already
	var tn: int = wanted.tell_offs
	wanted.add_heat(1.4)
	_check(not wanted.telling_off and told.is_empty() and not vh.stars.visible, "1.4 heat: no telling-off")
	wanted.add_heat(0.1)
	_check(wanted.telling_off and wanted.stars == 0 and told.size() == 1 and wanted.tell_offs == tn + 1, "1.5 heat, no star: the telling-off level (told_off)")
	_check(vh.stars.visible and vh.stars.filled == 0 and vh.stars_label.visible and vh.stars_label.text == WantedDirector.TELL_LABEL,
		"ViceHUD: hollow cells, \"%s\"" % WantedDirector.TELL_LABEL)
	_check(wanted.tell_ped == ped and ped.state == Pedestrian.State.REACT and ped.react_kind == "shout", "the nearest pedestrian within 20 m turns and waves")
	_check(far_ped.state != Pedestrian.State.REACT, "a pedestrian 30 m away does not react")
	var bub: Label3D = wanted.get_node_or_null("TellOff")
	_check(bub != null and bub.visible and bub.text == WantedDirector.TELL_LINE, "the line over him: \"%s\"" % WantedDirector.TELL_LINE)
	var vis: Array[bool] = []
	for i: int in 4:
		wanted.tick(WantedDirector.SLOW_S)
		vis.append(vh.stars.visible)
	_check(vis.has(true) and vis.has(false) and vh.stars_label.visible, "the hollow row blinks at the slow tick, the label stays (%s)" % [vis])
	_check(wanted.officers_spawned == 0 and wanted.stars == 0, "the telling-off never sends anyone")
	for i: int in 20:
		wanted.tick(WantedDirector.SLOW_S)
	_check(not wanted.telling_off and not vh.stars.visible and not vh.stars_label.visible, "the heat faded below 0.75: the level ends, the HUD row hides")
	_check(bub != null and not bub.visible, "the line is gone after %.1f s" % WantedDirector.TELL_SAY_S)
	wanted.add_heat(1.2)
	_check(wanted.telling_off and told.size() == 1 and wanted.tell_offs == tn + 1, "on again within 20 s: the level shows, nobody reacts again")
	wanted.clear()
	_check(not wanted.telling_off, "clear() ends the telling-off level")
	wanted.clock += WantedDirector.TELL_GAP_S
	wanted.add_heat(1.5)
	_check(told.size() == 2, "20 s later: a new reaction")
	wanted.clear()
	# The room: the call and home's roam meta.
	wanted.add_heat(3.0)
	wanted.in_room_decay(true)
	wanted.tick(1.0)
	_check(absf(wanted.heat - 2.0) < 0.01, "in_room_decay(true): the heat fades five times as fast (%.2f)" % wanted.heat)
	wanted.in_room_decay(false)
	wanted.clear()
	WantedDirector.tips_shown.clear()
	wanted.tip_log.clear()
	wanted.add_heat(13.0)
	_check(wanted.stars == 2 and wanted.tip_log.size() == 1, "2 stars: one tip")
	wanted.in_room_decay(true)
	_ticks(3)
	_check(wanted.stars == 2 and not wanted.seen, "in the room nobody sees him; 3 s x5 = 15 s of the 20 s")
	_ticks(1)
	_check(wanted.stars == 1, "the lose timer runs five times as fast: 2 stars dropped after 4 s")
	wanted.in_room_decay(false)
	wanted.clear()
	stub.set_meta(&"in_room", true)
	wanted.add_heat(3.0)
	wanted.tick(WantedDirector.SLOW_S)
	_check(wanted.in_room and wanted.room_now(), "the roam meta in_room is read at the slow tick")
	wanted.tick(1.0)
	_check(absf(wanted.heat - 1.75) < 0.01, "the meta: five times the fade (3 - 1.25 s x 1 = %.2f)" % wanted.heat)
	# review S6: an officer right under him (flat 0.5 m) never catches him in his room
	wanted.add_heat(4.0)
	var under: Officer = wanted.spawn_officer("guard", player.global_position + Vector3(0.5, 0.0, 0.0))
	if under:
		under.state = Officer.State.CHASE
	var b_room: int = wanted.busts
	wanted.call("_check_catch", 2.0)
	_check(under != null and under.can_catch() and wanted.busts == b_room and wanted.catch_t == 0.0 and wanted.state == "free",
		"in his room nobody catches him (an officer 0.5 m flat below, 2 s)")
	stub.remove_meta(&"in_room")
	wanted.tick(WantedDirector.SLOW_S)
	wanted.catch_t = 0.0
	wanted.call("_check_catch", 0.5)
	_check(absf(wanted.catch_t - 0.5) < 0.01, "out of the room the same officer starts the catch (%.2f s)" % wanted.catch_t)
	wanted.catch_t = 0.0
	if under:
		wanted.call("_despawn", under)
	stub.set_meta(&"in_room", true)
	wanted.tick(WantedDirector.SLOW_S)
	stub.remove_meta(&"in_room")
	wanted.tick(WantedDirector.SLOW_S)
	_check(not wanted.in_room, "the meta gone: the room is off")
	wanted.clear()
	# Change clothes.
	_check(not wanted.change_clothes(), "change_clothes with no star: refused")
	wanted.add_heat(30.0)
	wanted.seen = true
	_check(not wanted.change_clothes() and wanted.stars == 3, "change_clothes while seen: refused")
	wanted.seen = false
	var esc0: int = escapes.size()
	_check(wanted.change_clothes() and wanted.stars == 1 and is_equal_approx(wanted.heat, 4.0), "change_clothes: 3 stars -> 1 (heat 4)")
	_check(escapes.size() == esc0, "3 -> 1 is no escape")
	_check(not wanted.change_clothes() and wanted.stars == 1 and wanted.clothes_cooldown() > 299.0, "again at once: refused (5 min cooldown)")
	wanted.clock += WantedDirector.CLOTHES_CD_S
	var cl0: int = cleared_n
	_check(wanted.change_clothes() and wanted.stars == 0 and wanted.heat == 0.0, "after 5 min: 1 star -> 0")
	_check(escapes.size() == esc0 + 1 and escapes[-1] == 3 and wanted.last_clear == "escape" and cleared_n == cl0 + 1,
		"a change to 0 stars is an escape (escaped(peak 3), then cleared)")
	_check(wanted.clothes_changes == 2, "two changes counted")
	wanted.state = "service"
	wanted.clothes_ready_at = -INF
	wanted.add_heat(5.0)
	_check(not wanted.change_clothes(), "change_clothes outside the free state: refused")
	wanted.state = "free"
	wanted.clear()
	_part_van()
	_part_fine()
	_part_punish()
	wanted.roam = null
	_part_bike_heat(stub, ped)
	stub.queue_free()


## Wave 11 (world2 M8, M4): the van's sight stops while he hides or is in his room (last_seen stays where they lost
## him); the guard outfit's star1_lose shortens the lose timer at one star only.
func _part_van() -> void:
	var tv := VanTraffic.new()
	var v := RoamTraffic.Vehicle.new()
	v.body = AnimatableBody3D.new()
	arena.add_child(v.body)
	v.body.global_position = player.global_position + Vector3(12.0, 0.0, 12.0)
	tv.vehicles.append(v)
	wanted.traffic = tv
	wanted.add_heat(26.0)
	wanted.van_idx = 0
	wanted.seen = false
	var lost_at := Vector3(77.0, 0.0, 77.0)
	wanted.target = wanted.target_pos()
	wanted.last_seen = lost_at
	wanted.hidden = true
	wanted.call("_van_step")
	_check(wanted.van_idx == 0 and not wanted.van_sees and wanted.last_seen == lost_at, "hidden: the van does not see him, the search circle stays")
	wanted.hidden = false
	wanted.in_room_decay(true)
	wanted.call("_van_step")
	_check(not wanted.van_sees and wanted.last_seen == lost_at, "in his room: the van does not see him")
	wanted.in_room_decay(false)
	wanted.call("_van_step")
	_check(wanted.van_sees and wanted.last_seen == wanted.target, "out in the open the van keeps the circle on him")
	wanted.van_idx = -1
	wanted.clear()
	wanted.traffic = null
	v.body.queue_free()
	tv.free()
	var on0: bool = Perks.enabled
	Perks.enabled = true
	wanted.add_heat(4.0)
	var one: float = wanted.lose_s()
	Perks.hold("test_outfit", {"star1_lose": 0.8})
	_check(is_equal_approx(wanted.lose_s(), one * maxf(0.8, 1.0 - Perks.CAP)), "star1_lose: one star fades sooner (%.1f -> %.1f s)" % [one, wanted.lose_s()])
	wanted.add_heat(9.0)
	var two: float = wanted.lose_s()
	Perks.release("test_outfit")
	_check(wanted.stars == 2 and is_equal_approx(wanted.lose_s(), two), "two stars: star1_lose does nothing")
	Perks.enabled = on0
	wanted.clear()


## w10-world2 (spec 10.3): the HUD line by stars; a catch at one star is the 50 CV fine when he can pay (the stars clear,
## no escape, no bust), else the bust; at two stars it is always the bust.
func _part_fine() -> void:
	_check(WantedDirector.label_for(1, true) == WantedDirector.LABEL_CAMPUS and WantedDirector.label_for(1, false) == WantedDirector.LABEL_WATCH
		and WantedDirector.label_for(2, true) == WantedDirector.LABEL_MR_T and WantedDirector.label_for(2, false) == WantedDirector.LABEL_STREET
		and WantedDirector.label_for(3, true) == WantedDirector.LABEL_MR_T and WantedDirector.label_for(3, false) == WantedDirector.LABEL_BLOCK,
		"the HUD lines: BẢO VỆ / DÂN PHÒNG, MR.T / CẢNH SÁT, MR.T / CẢ KHU PHỐ")
	wanted.add_heat(13.0)
	_check(vh.stars_label.text == WantedDirector.LABEL_STREET, "2 stars on the streets: CẢNH SÁT ĐANG TRUY")
	wanted.add_heat(13.0)
	_check(vh.stars_label.text == WantedDirector.LABEL_BLOCK, "3 stars on the streets: CẢ KHU PHỐ ĐANG TÌM")
	wanted.clear()
	var sm: Node = root.get_node_or_null("StageManager")
	if sm == null:
		sm = (load("res://scripts/StageManager.gd") as Script).new()
		sm.name = "StageManager"
		root.add_child(sm)
	sm.set("wallet", 70)
	var fines: Array[int] = []
	wanted.fined.connect(func(a: int) -> void: fines.append(a))
	var b0: int = wanted.busts
	var e0: int = escapes.size()
	var why_at_cleared: Array[String] = []
	var on_cleared := func() -> void: why_at_cleared.append(wanted.last_clear)
	wanted.cleared.connect(on_cleared)
	wanted.add_heat(4.0)
	wanted.call("_caught", "dan_phong", null)
	wanted.cleared.disconnect(on_cleared)
	_check(why_at_cleared == ["fine"], "the fine's cleared already reads last_clear \"fine\" (%s)" % str(why_at_cleared))
	_check(fines == [WantedDirector.FINE_CV] and wanted.fines == 1 and int(sm.get("wallet")) == 20 and wanted.stars == 0 and wanted.busts == b0,
		"a catch at 1 star: the 50 CV fine on the spot, the stars clear, no bust (wallet %d)" % int(sm.get("wallet")))
	_check(wanted.last_clear == "fine" and escapes.size() == e0, "the fine is no escape")
	wanted.stamp_manual = true
	wanted.add_heat(4.0)
	wanted.call("_caught", "dan_phong", null)
	_check(fines.size() == 1 and wanted.busts == b0 + 1 and wanted.state == "stamp" and int(sm.get("wallet")) == 20, "under 50 CV: the bust")
	_release_bust()
	sm.set("wallet", 500)
	wanted.add_heat(13.0)
	wanted.call("_caught", "police", null)
	_check(fines.size() == 1 and wanted.busts == b0 + 2 and int(sm.get("wallet")) == 500, "a catch at 2 stars is always the bust")
	_release_bust()
	wanted.stamp_manual = false
	sm.set("wallet", 0)


## w10-world2 (spec 10.3 "Punishments"): the busts' punishments alternate: the chore, "Bản kiểm điểm", the chore.
func _part_punish() -> void:
	var kinds: Array[String] = []
	for i: int in 3:
		wanted.state = "cutscene"
		wanted.bust_at = Vector3(5.0, 0.0, 5.0)
		wanted.call("_start_service")
		kinds.append(wanted.punishment)
		if wanted.punishment == "chore":
			_check(wanted.service != null and wanted.note == null and wanted.state == "service", "bust %d: the chore (CommunityService)" % (i + 1))
			wanted.service.finish()
		else:
			var n: ApologyNote = wanted.note
			_check(n != null and wanted.service == null and wanted.state == "service" and not player.controls_enabled and n.get_parent() == wanted,
				"bust %d: \"Bản kiểm điểm\" (ApologyNote), the controls off" % (i + 1))
			wanted.add_heat(5.0)
			_check(wanted.heat == 0.0, "no heat during the note")
			for k: int in ApologyNote.LINES_N:
				n.type_text(ApologyNote.LINES[k])
		_check(wanted.state == "free" and wanted.punishment == "" and wanted.service == null and wanted.note == null and player.controls_enabled,
			"bust %d: done, free again" % (i + 1))
		player.teleport(Vector3.ZERO, 0.0)
	_check(kinds == ["chore", "note", "chore"] and wanted.punishments == 3, "the punishments alternate %s" % [kinds])


func _release_bust() -> void:
	if wanted.stamp != null:
		wanted.stamp.queue_free()
		wanted.stamp = null
	paused = false
	wanted.call("_set_cine_flag", false)
	wanted.state = "free"
	wanted.clear()


## w10-world2 (spec 10.2): bike heat through PedestrianSpawner.pedestrian_hit (connected in setup), the 30 km/h line, the
## triple inside 10 s, the mission / cinematic / story marker gates.
func _part_bike_heat(stub: Node3D, ped: Pedestrian) -> void:
	var bk := BikeStub.new()
	arena.add_child(bk)
	stub.set("bike", bk)
	var story := StoryStub.new()
	arena.add_child(story)
	stub.set("story_roam", story)
	var w := WantedDirector.new()
	w.name = "WantedBikeHeat"
	arena.add_child(w)
	w.setup({"player": player, "roam": stub, "is_campus_fn": func(_p: Vector3) -> bool: return false})
	w.spawning = false
	w.set_physics_process(false)
	var peds: Node = stub.get("pedestrians")
	bk.current_speed_ms = 29.0 / 3.6 * PedestrianSpawner.BIKE_SPEED_KEEP
	peds.emit_signal("pedestrian_hit", ped, "bike")
	_check(w.heat == 0.0 and w.bike_hits == 0, "a pedestrian knocked down at 29 km/h: no heat")
	bk.current_speed_ms = 31.0 / 3.6 * PedestrianSpawner.BIKE_SPEED_KEEP
	peds.emit_signal("pedestrian_hit", ped, "sprint")
	_check(w.heat == 0.0, "a sprint bump: no bike heat")
	peds.emit_signal("pedestrian_hit", ped, "bike")
	_check(is_equal_approx(w.heat, WantedDirector.BIKE_HIT_HEAT) and w.bike_hits == 1 and w.last_cause == "bike_hit",
		"at 31 km/h (the speed before the hit): 1 heat, cause bike_hit (%.2f)" % w.heat)
	w.tick(4.0)
	_check(w.bike_hit(45.0) and w.stars == 0, "a second hit 4 s later: still no star")
	w.tick(4.0)
	w.bike_hit(45.0)
	_check(w.stars == 1 and w.bike_hits == 3, "three inside 10 s add 4 more: a star (heat %.2f)" % w.heat)
	w.clear()
	for i: int in 3:
		w.bike_hit(40.0)
		w.tick(5.5)
	_check(w.stars == 0, "three hits 5.5 s apart (not inside 10 s): no star (heat %.2f)" % w.heat)
	w.clear()
	stub.set("mission", true)
	_check(not w.bike_hit(50.0) and w.heat == 0.0, "never during a story mission")
	stub.set("mission", false)
	stub.set("cine_player", RefCounted.new())
	_check(not w.bike_hit(50.0) and w.heat == 0.0, "never in a cinematic")
	stub.set("cine_player", null)
	story.marker_pos["b_test"] = Vector2(player.global_position.x + 140.0, player.global_position.z)
	_check(not w.bike_hit(50.0) and w.heat == 0.0, "never with a story marker within 150 m (the commute is free)")
	story.marker_pos["b_test"] = Vector2(player.global_position.x + 160.0, player.global_position.z)
	_check(w.bike_hit(50.0) and w.heat > 0.0, "a marker 160 m away does not stop it")
	w.clear()
	w.queue_free()
	stub.set("bike", null)
	stub.set("story_roam", null)
	bk.queue_free()
	story.queue_free()


class VanTraffic extends RoamTraffic:
	func bodies() -> Array:
		return []

	func is_police_riding(idx: int) -> bool:
		return idx == 0

	func release_vehicle(_idx: int) -> void:
		pass

	func release_police() -> void:
		pass


class BikeStub extends Node3D:
	var current_speed_ms: float = 0.0


class StoryStub extends Node:
	var marker_pos: Dictionary = {}


func _start_freeroam() -> void:
	for pair: Array in [["StageManager", "res://scripts/StageManager.gd"], ["GameFX", "res://scripts/GameFX.gd"]]:
		if not root.has_node(pair[0]):
			var n: Node = (load(pair[1]) as Script).new()
			n.name = pair[0]
			root.add_child(n)
	arena.queue_free()
	roam = (load("res://scenes/FreeRoam.tscn") as PackedScene).instantiate()
	roam.set("crowd_enabled", false)
	root.add_child(roam)
	_next("c")


func _part_c() -> void:
	var w: WantedDirector = roam.get("wanted")
	var wd: WeaponDirector = roam.get("weapons")
	_check(w != null and wd != null, "FreeRoam builds the wanted level with the weapons")
	wd.mayhem.emit(12.0, Vector3.ZERO, "test")
	_check(w.stars == 2, "WeaponDirector.mayhem feeds the wanted level (%d stars)" % w.stars)
	var hud: ViceHUD = roam.get("vice_hud")
	_check(hud.stars.cells == 3 and hud.stars.filled == 2, "ViceHUD: 3 star cells, 2 filled")
	var md: MapData = roam.get("md")
	_check(not w.is_campus(md.spawn_transform().origin), "the BE6 spawn is on the streets")
	var cc: Vector2 = FPTUCampusBuilder.ring_courtyard_rect().get_center()
	_check(w.is_campus(FPTUCampusBuilder.real_plot_transform() * Vector3(cc.x, 0.0, cc.y)), "the campus courtyard is inside the plot")
	var ww: WeaponWheel = roam.get("weapon_wheel")
	ww.manual = true
	w.state = "service"
	ww.press()
	ww.step_real(0.2)
	_check(not ww.is_open(), "the wheel is blocked while the wanted state is not free")
	w.state = "free"
	w.clear()
	_check(w.stars == 0 and not hud.stars.visible, "clear() empties the level")
	Engine.time_scale = 1.0
	if fails.is_empty():
		print("✅ SUCCESS: WANTED LEVEL (thresholds, LOS decay 12/20/30 s, crime restarts the search, idle fade, wall breaks sight, search circle, HUD stars, FreeRoam wiring)")
		quit(0)
	else:
		print("❌ FAILED: %d issues" % fails.size())
		quit(1)
