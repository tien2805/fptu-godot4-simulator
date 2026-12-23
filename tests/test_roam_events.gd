# File: res://tests/test_roam_events.gd
# Headless test of RoamEvents, the eight "Chuyện bên đường" substories (Wave 10 stream world2, spec 11.4).
# U: the table: eight unique stories, 1 350 CV in all, plain text (no emoji, "..." as three dots), every person
#    NightRoads.CINE_CLEAR + 1 m from every baked stage and 20 m from every side start; keepout() discs; the bark is a
#    synth stream.
# F (the real FreeRoam, crowd off, manual ticks): attached; nothing built far away, a person built within ACTIVE_R; the
#    hook types its two lines and marks the story heard; the gates: a scare within the shared gap (not our own mark),
#    stars, a cinematic (the people hide), a story Day 0 / a busy story, the night story by day, a play running; the side
#    starts wait while one runs; each story starts, wins once (its pay, its item, its punch line, the phone's count), is
#    then closed; the fail rules: the shipper gets away, a false start, Tí wins, the ride's time, the cart spills, a
#    missed kick, a side activity starting meanwhile; a retry reads "Thử lại"; the flyer man takes only the dép's
#    "bonk" (WeaponDirector's targets, given back after); Lu follows only on foot and stays home with pet.lu; "Giảm hù
#    dọa" softens the woman at the stop; the idle tick's cost.
# Run:  bash tools/gdtest.sh tests/test_roam_events.gd
extends SceneTree

const DT: float = 1.0 / 60.0
const ALLOWED_SYMBOLS: Array[int] = [0x2013, 0x2014, 0x2018, 0x2019, 0x201C, 0x201D]

var fails: Array[String] = []
var fr: Node3D
var ev: RoamEvents
var pl: ThirdPersonController
var bike: PlayerBike
var ended: Array = []


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)
		print("  ✗ ", msg)


func _clean(s: String) -> bool:
	for i: int in s.length():
		var c: int = s.unicode_at(i)
		if (c >= 0x2000 and not (c in ALLOWED_SYMBOLS)) or (c >= 0x1F000):
			return false
	return true


func _initialize() -> void:
	Engine.max_fps = 60
	print("--- TEST ROAM EVENTS ---")
	_run.call_deferred()


func _frames(n: int) -> void:
	for i: int in n:
		await physics_frame


func _run() -> void:
	Progress.reset_for_test()
	_part_u()
	fr = (load("res://scenes/FreeRoam.tscn") as PackedScene).instantiate() as Node3D
	fr.set("crowd_enabled", false)
	root.add_child(fr)
	await _frames(30)
	ev = RoamEvents.of(fr)
	_check(ev != null, "FreeRoam: RoamEvents attached")
	if ev == null:
		return _finish()
	ev.manual = true
	pl = fr.get("player")
	bike = fr.get("bike")
	ev.story_done.connect(func(id: String, paid: int) -> void: ended.append(["done", id, paid]))
	ev.story_failed.connect(func(id: String, why: String) -> void: ended.append(["fail", id, why]))
	RandomScares.last_any_msec = -100000000
	await _part_gates()
	await _part_wins()
	_part_cost()
	_finish()


# ---------------------------------------------------------------------------
func _part_u() -> void:
	var ids: Dictionary = {}
	var bad: Array[String] = []
	for st: Dictionary in RoamEvents.STORIES:
		ids[String(st["id"])] = true
		var texts: Array[String] = [String(st["title"]), String(st["who"]), String(st["punch"]), String(st.get("soft", "")), String(st.get("text", ""))]
		for h: Variant in st["hook"]:
			texts.append(String(h))
		for tx: String in texts:
			if not _clean(tx):
				bad.append(tx)
		var a: Vector2 = st["at"]
		var gap: float = CommunityService.cine_gap(Vector3(a.x, 0.0, a.y))
		_check(gap >= NightRoads.CINE_CLEAR + 1.0, "%s: %.0f m from the nearest baked stage" % [String(st["id"]), gap])
		for sp: Dictionary in StorySideActivities.spots():
			var b: Vector3 = sp["at"]
			_check(Vector2(b.x, b.z).distance_to(a) >= 20.0, "%s: 20 m from the side start %s" % [String(st["id"]), String(sp["id"])])
	for d: Dictionary in [RoamEvents.FAIL_LINE, RoamEvents.T_HINT]:
		for v: Variant in d.values():
			if not _clean(String(v)):
				bad.append(String(v))
	_check(ids.size() == 8 and RoamEvents.STORIES.size() == 8, "eight unique stories")
	_check(RoamEvents.pay_total() == 1350, "1 350 CV in all (%d)" % RoamEvents.pay_total())
	_check(bad.is_empty(), "plain text, no emoji, three dots %s" % [bad])
	_check(RoamEvents.keepout(null).size() == 10, "keepout: a disc per person, the drag ring and the cart's start")
	_check(RoamEvents.bark_stream() is AudioStreamWAV and RoamEvents.bark_stream().data.size() > 1000, "the bark is a synth stream")


# ---------------------------------------------------------------------------
func _walk_to(p: Vector3) -> void:
	if bool(fr.get("mounted")):
		fr.call("dismount_bike")
		await _frames(3)
	pl.call("teleport", p + Vector3(0.0, 0.1, 0.0), 0.0)
	await _frames(2)


func _ride_to(p: Vector3, yaw: float = 0.0) -> void:
	if not bool(fr.get("mounted")):
		if bool(fr.get("bike_parked")):
			bike.global_position = p
		pl.call("teleport", p + Vector3(0.0, 0.1, 0.0), yaw)
		await _frames(1)
		fr.call("mount_bike")
		await _frames(2)
	bike.global_transform = Transform3D(Basis(Vector3.UP, yaw), p + Vector3(0.0, 0.05, 0.0))
	bike.set("velocity", Vector3.ZERO)
	bike.current_speed_ms = 0.0
	await _frames(2)


func _at(id: String) -> Vector3:
	var a: Vector2 = RoamEvents.STORIES[RoamEvents.index_of(id)]["at"]
	return Vector3(a.x, 0.0, a.y)


func _adv(sec: float) -> void:
	for i: int in int(sec * 60.0):
		ev.advance(DT)
		if ev.cur < 0:
			return


func _last_end() -> Array:
	return ended[ended.size() - 1] if not ended.is_empty() else []


func _part_gates() -> void:
	var i_ship: int = RoamEvents.index_of("shipper")
	_check(not ev.built.has(true), "nothing built at the spawn (all spots far)")
	await _walk_to(_at("shipper") + Vector3(6.0, 0.0, 0.0))
	ev.tick()
	_check(ev.built[i_ship] and ev.people[i_ship].visible and ev.bubbles[i_ship].visible, "the shipper is built within ACTIVE_R, his bubble up")
	_check(ev.near_i == i_ship and ev.hook_panel.visible and ev.texts()[1].begins_with("Anh shipper: ") and ev.texts()[2].begins_with("Bạn: "),
		"within HOOK_R the two-line hook (%s / %s)" % [ev.texts()[1], ev.texts()[2]])
	_check(RoamEvents.heard("shipper") and not RoamEvents.done("shipper"), "heard, not done")
	_check(ev._label(i_ship) == RoamEvents.T_ACCEPT % "Shipper rớt hàng", "the [E] label")
	# a scare within the shared gap: not offered; our own mark does not count
	RandomScares.mark_shared()
	_check(not ev.available(i_ship), "a scare within the shared gap: no story")
	RoamEvents._mark()
	_check(ev.available(i_ship), "our own mark does not hold back a story")
	RandomScares.last_any_msec = -100000000
	var w: WantedDirector = fr.get("wanted")
	w.add_heat(4.0)
	_check(not ev.available(i_ship), "with stars: no story")
	w.clear()
	await _frames(2)
	_check(ev.available(i_ship), "the stars gone: offered again")
	var cp := CinePlayer.new()
	fr.set("cine_player", cp)
	ev.tick()
	_check(not ev.people[i_ship].visible and not ev.available(i_ship), "a cinematic: the people hide, no story")
	fr.set("cine_player", null)
	cp.free()
	ev.tick()
	_check(ev.people[i_ship].visible, "after the cinematic the people are back")
	# Wave 11 (world2 M2): a real cut (the tree pauses inside play_cinematic, the 4 Hz tick never sees it)
	var tl: CineTimeline = (load("res://scripts/cine/timelines/wanted_busted.gd") as GDScript).new()
	tl.set("catcher", "guard")
	tl.build()
	var rp: Variant = fr.call("play_cinematic", tl, {"xf": Transform3D(Basis.IDENTITY, pl.global_position + Vector3(0.0, 0.0, 8.0)), "music": false, "fade": false})
	_check(rp is CinePlayer and paused, "a real cinematic plays (the tree paused)")
	_check(not ev.people[i_ship].visible and not ev.hook_panel.visible and ev.near_i < 0, "on its first frame the people and the hook are hidden")
	if rp is CinePlayer:
		(rp as CinePlayer).force_skip_hold = true
		for k: int in 240:
			if fr.get("cine_player") == null:
				break
			await process_frame
	_check(fr.get("cine_player") == null and not paused, "the cinematic is over")
	ev.tick()
	_check(ev.people[i_ship].visible, "after the real cinematic the people are back")
	var sr: Variant = fr.get("story_roam")
	if sr is Object and is_instance_valid(sr):
		(sr as Object).set("busy", true)
		_check(not ev.available(i_ship), "a busy story layer: no story")
		(sr as Object).set("busy", false)
	fr.call("set_time_of_day", "day")
	_check(not ev.available(RoamEvents.index_of("nguoi_doi_xe")), "the night story waits by day")
	# a play runs: one at a time, the side starts wait
	await _ride_to(_at("shipper") + Vector3(4.0, 0.0, 0.0))
	ev.tick()
	_check(ev.accept(i_ship) and ev.cur == i_ship and RoamEvents.running(fr), "the shipper's story starts on the bike")
	var zr: ZoneRules = ZoneRules.of(fr)
	var wd: WantedDirector = fr.get("wanted")
	_check(ZoneRules.busy(fr) and not ZoneRules.busy(fr, false) and (zr == null or zr.off("be6")) and (wd == null or not wd.bike_heat_ok()),
		"a running story is busy for the zone rule and the bike heat (no \"Dắt xe\" at a punchline), not for itself")
	_check(not ev.available(RoamEvents.index_of("tre_xe_buyt")), "one story at a time")
	var sa: StorySideActivities = fr.get("side_activities")
	if sa:
		_check(not sa.can_start("giao_tra_sua"), "a side start waits while a story runs")
	var m0: int = RandomScares.last_any_msec
	await _frames(2)
	ev.tick()
	_check(RandomScares.last_any_msec >= m0 and not RandomScares.shared_ok() and RoamEvents.scare_ok(), "a running play marks the shared gap (ours)")
	# he gets away: the course runs out
	ev.mover_s = ev.course.length - 0.5
	_adv(0.2)
	_check(_last_end() == ["fail", "shipper", "lost"] and ev.cur < 0 and not RoamEvents.running(fr), "his route ends: lost (%s)" % str(_last_end()))
	ev.tick()
	_check(ev._label(i_ship) == RoamEvents.T_RETRY % "Shipper rớt hàng", "the retry label")
	# a side activity starting meanwhile ends the play
	_check(ev.accept(i_ship), "the shipper again")
	var dummy := Node.new()
	if sa:
		sa.current = dummy
		ev.advance(DT)
		sa.current = null
		_check(_last_end() == ["fail", "shipper", "busy"], "a side activity meanwhile: busy (%s)" % str(_last_end()))
	dummy.free()
	# the chase won: beside him for CATCH_S
	_check(ev.accept(i_ship), "the shipper, third try")
	var coins0: int = Progress.wallet()
	for k: int in int(60.0 * (RoamEvents.CATCH_S + 1.0)):
		if ev.cur < 0:
			break
		ev.advance(DT)
		if ev.mover:
			bike.global_position = ev.mover.global_position + ev.mover.global_basis.x * 1.5
	_check(_last_end() == ["done", "shipper", 150] and Progress.wallet() - coins0 == 150 and RoamEvents.done("shipper"),
		"beside him for CATCH_S: won, 150 CV (%s)" % str(_last_end()))
	_check(Progress.count("road") == 1 and ev.toasts.has(RoamEvents.punch_line("shipper")), "the phone's count, the punch line")
	ev.tick()
	_check(not ev.available(i_ship) and not ev.bubbles[i_ship].visible, "won: closed, the bubble gone")
	var found: bool = false
	for g: Dictionary in Progress.groups():
		found = found or (String(g["id"]) == "road" and int(g["total"]) == 8)
	_check(found, "the profile group \"road\" (8)")


func _part_wins() -> void:
	# 2 the drag: a false start, Tí first, then a win
	var i: int = RoamEvents.index_of("ti_net_po")
	await _ride_to(_at("ti_net_po"))
	ev.tick()
	_check(ev.accept(i) and ev.state == "run", "the drag starts")
	var rp: Vector2 = ev.ring_pos()
	var yaw: float = ev.course.yaw_at(1.0)
	await _ride_to(Vector3(rp.x, 0.0, rp.y), yaw)
	ev.advance(DT)
	_check(ev.state == "count", "stopped in the ring: the count")
	bike.global_position += Vector3(6.0, 0.0, 0.0)
	ev.advance(DT)
	_check(ev.state == "run" and ev.toasts.has(RoamEvents.T_FALSE), "moved in the count: a false start")
	await _ride_to(Vector3(rp.x, 0.0, rp.y), yaw)
	ev.advance(DT)
	_adv(3.1)
	_check(ev.state == "go", "the count runs out: go")
	_adv(30.0)
	_check(_last_end() == ["fail", "ti_net_po", "lose"], "standing still: Tí crosses first (%s)" % str(_last_end()))
	await _ride_to(_at("ti_net_po"))
	ev.tick()
	ev.accept(i)
	await _ride_to(Vector3(rp.x, 0.0, rp.y), yaw)
	ev.advance(DT)
	_adv(3.1)
	var e: Vector2 = ev.course.point(ev.course.length)
	bike.global_position = Vector3(e.x, bike.global_position.y, e.y)
	ev.s_p = ev.course.length - 4.0
	ev.advance(DT)
	_check(_last_end()[1] == "ti_net_po" and _last_end()[0] == "done" and Progress.has("decor.po_do"), "across first: won, decor.po_do (%s)" % str(_last_end()))
	# 3 the late student: the time, then a win
	i = RoamEvents.index_of("tre_xe_buyt")
	await _ride_to(_at("tre_xe_buyt") + Vector3(3.0, 0.0, 0.0))
	ev.tick()
	_check(ev.accept(i) and ev.state == "pick", "the late student: pick her up")
	ev.advance(DT)
	_check(ev.state == "ride" and ev.rider != null and ev.rider.get_parent() == bike and ev.limit == RoamEvents.BUS_S[0], "on the pillion, the limit from the pick-up")
	_adv(RoamEvents.BUS_S[0] + 1.0)
	_check(_last_end() == ["fail", "tre_xe_buyt", "time"] and ev.rider == null, "too slow: the time (%s)" % str(_last_end()))
	await _ride_to(_at("tre_xe_buyt") + Vector3(3.0, 0.0, 0.0))
	ev.tick()
	ev.accept(i)
	ev.advance(DT)
	var g: Vector2 = ev.course.point(ev.course.length)
	bike.global_position = Vector3(g.x, bike.global_position.y, g.y)
	ev.advance(DT)
	_check(_last_end() == ["done", "tre_xe_buyt", 200] and ev.toasts.has(String(RoamEvents.STORIES[i]["text"])), "at the gate: won, the text from thầy T")
	# 4 the flyer man: only the dép's bonk counts
	i = RoamEvents.index_of("to_roi")
	await _ride_to(_at("to_roi") + Vector3(4.0, 0.0, 0.0))
	ev.tick()
	_check(not ev.accept(i) and ev.toasts.has(RoamEvents.T_FOOT), "the flyer: not from the bike")
	await _walk_to(_at("to_roi") + Vector3(3.0, 0.0, 0.0))
	ev.tick()
	var wd: WeaponDirector = fr.get("weapons")
	var tf0: Callable = wd.targets_fn if wd else Callable()
	_check(ev.accept(i), "the flyer starts on foot")
	var proxy: Node3D = null
	if wd:
		for n: Variant in wd.soft_targets():
			if n is RoamEvents.FlyerTarget:
				proxy = n
	_check(proxy != null, "the flyer man is among the weapon targets")
	if proxy:
		_check(String(proxy.call("take_hit", {"kind": "punch"})) == "none" and ev.hits == 0, "a punch does not count")
		_check(String(proxy.call("take_hit", {"kind": "bonk"})) == "stumble" and ev.hits == 1, "a dép bonk counts")
		_check(String(proxy.call("take_hit", {"kind": "bonk"})) == "none" and ev.hits == 1, "not twice while he stumbles")
		for k: int in 2:
			_adv(0.7)
			proxy.call("take_hit", {"kind": "bonk"})
	_check(_last_end() == ["done", "to_roi", 150] and (wd == null or wd.targets_fn == tf0), "three hits: won, the targets given back")
	# 5 Lu: on foot, fed, he follows, home
	i = RoamEvents.index_of("lu_di_lac")
	await _walk_to(_at("lu_di_lac") + Vector3(2.0, 0.0, 0.0))
	ev.tick()
	_check(ev.accept(i) and ev.lu_node != null and ev.lu() == null and not ev.lu_node.is_in_group("lu"), "Lu's story: Lu lost (not yet a pet, not in the group \"lu\")")
	await _walk_to(ev.lu_node.global_position + Vector3(1.5, 0.0, 0.0))
	_check(ev.feed() and ev.fed, "[E] at Lu: fed")
	var home: Vector3 = ev.spots[i]
	var start: Vector3 = ev.lu_node.global_position
	for k: int in 60 * 100:
		if ev.cur < 0:
			break
		var to: Vector3 = home - pl.global_position
		to.y = 0.0
		if to.length() > 0.5 and pl.global_position.distance_to(ev.lu_node.global_position) < 6.0:   # he waits for Lu's sniffs
			pl.global_position += to.normalized() * minf(to.length(), 5.0 * DT)
		ev.advance(DT)
	_check(_last_end() == ["done", "lu_di_lac", 200] and Progress.has("pet.lu") and ev.lu() != null and start.distance_to(home) > 50.0,
		"walked home with Lu: won, pet.lu, Lu stays (%s)" % str(_last_end()))
	# review S3: the home Lu is in the group "lu" (GagProps.live_dogs, sound2's barks) and has one [E], his own pet
	var lu_home: Node3D = ev.lu()
	if lu_home:
		pl.global_position = lu_home.global_position + Vector3(1.0, 0.0, 0.0)
		ev.tick()                            # the 4 Hz tick: the won story no longer takes the [E]
		var e_lu: Dictionary = Interact.best(pl.global_position, false, fr)
		_check(lu_home.is_in_group("lu") and GagProps.live_dogs().has(lu_home) and String(e_lu.get("label", "")) == RoamEvents.T_PET,
			"the home Lu: in the group \"lu\", a live dog, [E] %s (%s)" % [RoamEvents.T_PET, String(e_lu.get("label", ""))])
	# 6 the cart: a spill, then a careful push
	i = RoamEvents.index_of("xe_banh_mi")
	await _walk_to(_at("xe_banh_mi") + Vector3(2.0, 0.0, 0.0))
	ev.tick()
	_check(ev.accept(i) and not pl.controls_enabled, "the cart: the player holds it")
	ev.bot_push = true
	ev.tilt = 99.9
	ev.drift_dir = 1.0
	ev.drift_t = 5.0
	_adv(0.5)
	_check(_last_end() == ["fail", "xe_banh_mi", "spill"] and pl.controls_enabled, "a full tilt spills it, the controls back")
	ev.tick()
	ev.accept(i)
	for k: int in 60 * 120:
		if ev.cur < 0:
			break
		ev.bot_steady = absf(ev.tilt) > 40.0 or (ev.bot_steady and absf(ev.tilt) > 8.0)
		ev.advance(DT)
	ev.bot_push = false
	ev.bot_steady = false
	_check(_last_end() == ["done", "xe_banh_mi", 150] and pl.controls_enabled, "pushed with care: won (%s)" % str(_last_end()))
	# 8 the bench: a miss, then 20 kicks
	i = RoamEvents.index_of("ghe_da")
	await _walk_to(_at("ghe_da") + Vector3(0.0, 0.0, 2.0))
	ev.tick()
	_check(ev.accept(i), "the keep-up starts")
	_check(not ev.kick() and _last_end() == ["fail", "ghe_da", "miss"], "a kick far too early: a miss")
	ev.tick()
	ev.accept(i)
	for k: int in 60 * 40:
		if ev.cur < 0:
			break
		ev.advance(DT)
		if ev.cur >= 0 and ev.kick_due() <= 0.0:
			ev.kick()
	_check(_last_end() == ["done", "ghe_da", 150] and Progress.has("toy.da_cau"), "twenty kicks on time: won, toy.da_cau (%s)" % str(_last_end()))
	# 7 the woman at the stop: night only, the ticket, the soft line
	i = RoamEvents.index_of("nguoi_doi_xe")
	fr.call("set_time_of_day", "night")
	await _ride_to(_at("nguoi_doi_xe") + Vector3(3.0, 0.0, 0.0))
	ev.tick()
	_check(ev.accept(i), "the night story by night")
	ev.advance(DT)
	var d: Vector2 = ev.course.point(ev.course.length)
	bike.global_position = Vector3(d.x, bike.global_position.y, d.y)
	ev.advance(DT)
	_check(_last_end() == ["done", "nguoi_doi_xe", 200] and bike.get_node_or_null("BusTicket") != null and Progress.has("decor.ve_xe_buyt"),
		"at BE6: the empty seat, the ticket (%s)" % str(_last_end()))
	var fx: Node = root.get_node_or_null("GameFX")
	if fx:
		var old: Variant = fx.get("reduce_scares")
		fx.set("reduce_scares", true)
		_check(RoamEvents.punch_line("nguoi_doi_xe") == String(RoamEvents.STORIES[i]["soft"]), "Giảm hù dọa: she waves and walks in")
		fx.set("reduce_scares", old)
	fr.call("set_time_of_day", "day")
	_check(Progress.count("road") == 8 and Progress.wallet() >= 1350, "all eight: the phone's count 8 (%d)" % Progress.count("road"))


func _part_cost() -> void:
	ev.tick()
	var t0: int = Time.get_ticks_usec()
	for k: int in 400:
		ev.tick()
	var us: float = float(Time.get_ticks_usec() - t0) / 400.0
	print("  RoamEvents.tick (idle, eight spots): %.1f us at 4 Hz = %.2f us per 60 Hz frame" % [us, us * 4.0 / 60.0])
	_check(us < 400.0, "the idle tick is cheap (%.1f us)" % us)


func _finish() -> void:
	if fails.is_empty():
		print("✅ SUCCESS: ROAM EVENTS (eight stories, the gates, the wins and the fail rules, the rewards)")
		quit(0)
	else:
		print("❌ FAIL: %d checks" % fails.size())
		quit(1)
