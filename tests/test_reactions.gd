# File: res://tests/test_reactions.gd
# Headless test of the world's reactions (Wave 8 stream world, spec 2026-11-17-waves-8-9-master-design.md section 10.1,
# Reactions.gd) on the small mayhem arena (tests/support/mayhem_world.gd: real Pedestrians, a real RoamTraffic) and a
# TmpUser profile:
#   - context_kind: each situation picks its pool, in the spec's order; the ambient pool by zone;
#   - the pools exist in Pedestrian.PED_LINES; the real PedestrianSpawner.request_line shows a line from the pool and
#     holds its 4 s gap; comment_step asks the right pool for the nearest pedestrian, the same pool waits, the ambient
#     line waits 40 s;
#   - a snitch: with a star and unseen, a pedestrian that sees the player for 2 s points him out (seeded roll) and calls
#     report_sighting; the real WantedDirector.report_sighting moves the search centre (and ignores it without a star);
#   - phones out: Pedestrian.film stops a flight; the film chance with a seeded generator (same seed, same filmers; the
#     rate near 15 %); the clip message a minute later, its likes in the stat clip_likes;
#   - RoamTraffic.blocked fires once after 1.5 s behind the player and not before; "Tránh ra coi!" once per 3 s;
#   - the escape: +40 Cóc Vàng per peak star, once per 5 minutes, the stat escapes; no pay after a bust, the stat busts.
# Run:  bash tools/gdtest.sh tests/test_reactions.gd
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")
const MW: Script = preload("res://tests/support/mayhem_world.gd")


class StubSpawner extends Node:
	var peds: Array = []
	var zone: int = PedWalkGraph.ZONE_CAMPUS
	var _bubble: Label3D = Label3D.new()
	var asked: Array[String] = []

	func pedestrians() -> Array:
		return peds

	func zone_at(_p: Vector3) -> int:
		return zone

	func request_line(_ped: Node, kind: String) -> bool:
		asked.append(kind)
		var lines: Array = Pedestrian.PED_LINES.get(kind, [])
		if lines.is_empty():
			return false
		_bubble.text = String(lines[asked.size() % lines.size()])
		return true

	func _exit_tree() -> void:
		_bubble.free()


class StubRoam extends Node3D:
	var mission: bool = false

	func story_mission_active() -> bool:
		return mission


class StubWeapons extends Node:
	var current: int = 0


class StubWanted extends Node:
	signal stars_changed(stars: int)
	signal cleared
	signal escaped(peak: int)
	signal busted(catcher: String)
	var stars: int = 0
	var seen: bool = false
	var state: String = "free"
	var reports: Array[Vector3] = []

	func report_sighting(p: Vector3) -> void:
		reports.append(p)


var fails: Array[String] = []
var sm: Node
var blocked_ev: Array = []


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  FAIL ", msg)
	else:
		print("  ok   ", msg)
	return ok


func _initialize() -> void:
	print("== test_reactions")
	if not root.has_node("StageManager"):
		var n: Node = (load("res://scripts/StageManager.gd") as Script).new()
		n.name = "StageManager"
		root.add_child(n)
	sm = root.get_node("StageManager")
	Progress.path = TmpUser.file("react_profile.cfg")
	Progress.reset_for_test()
	Progress.load_now()
	call_deferred("_run")


func _in_pool(kind: String, text: String) -> bool:
	return text in (Pedestrian.PED_LINES.get(kind, []) as Array)


func _run() -> void:
	await physics_frame
	# --- contexts (pure)
	var R := Reactions
	_check(R.context_kind({"mounted": true, "bike_kmh": 95.0, "bike_dist": 4.0, "footway": true}) == "c_speed", "the bike above 80 km/h within 6 m")
	_check(R.context_kind({"mounted": true, "bike_kmh": 95.0, "bike_dist": 7.5, "footway": true}) == "c_footway", "riding on a footway")
	_check(R.context_kind({"mounted": true, "bike_kmh": 70.0, "bike_dist": 2.0}) == "", "a normal ride says nothing special")
	_check(R.context_kind({"slot": "durian", "sprinting": true, "zone": 0}) == "c_durian", "holding the sầu riêng")
	_check(R.context_kind({"slot": "loa"}) == "c_loa", "holding the loa kẹo kéo")
	_check(R.context_kind({"slot": "punch", "sprinting": true, "zone": PedWalkGraph.ZONE_CAMPUS}) == "c_sprint", "sprinting on campus")
	_check(R.context_kind({"slot": "punch", "sprinting": true, "zone": PedWalkGraph.ZONE_ROAD}) == "", "sprinting off campus: nothing special")
	_check(R.context_kind({"night": true, "zone": PedWalkGraph.ZONE_RESIDENTIAL}) == "c_night", "at night in the estate")
	_check(R.ambient_kind(PedWalkGraph.ZONE_CAMPUS) == "c_amb_campus" and R.ambient_kind(PedWalkGraph.ZONE_RESIDENTIAL) == "c_amb_res"
		and R.ambient_kind(PedWalkGraph.ZONE_ROAD) == "c_amb_road", "the ambient pool by zone")
	var pools_ok: bool = true
	for k: String in ["c_footway", "c_durian", "c_loa", "c_sprint", "c_night", "c_speed", "c_snitch"]:
		pools_ok = pools_ok and (Pedestrian.PED_LINES.get(k, []) as Array).size() == 5
	for k2: String in ["c_amb_campus", "c_amb_res", "c_amb_road"]:
		pools_ok = pools_ok and (Pedestrian.PED_LINES.get(k2, []) as Array).size() == 2
	_check(pools_ok, "the pools in Pedestrian.PED_LINES (5 lines, 2 for the ambient ones)")
	var bad: bool = false
	for k3: Variant in Pedestrian.PED_LINES.keys():
		for line: String in Pedestrian.PED_LINES[k3]:
			bad = bad or line.contains("…")
	_check(not bad, "no ellipsis character in the lines")
	# --- the real bubble's gap
	var real := PedestrianSpawner.new()
	var bub := Label3D.new()
	real.set("_bubble", bub)
	real.set("_line_t", -1000.0)
	_check(bool(real.request_line(null, "c_loa")) and _in_pool("c_loa", bub.text), "the shared bubble shows a line from the pool (%s)" % bub.text)
	_check(not bool(real.request_line(null, "c_durian")) and _in_pool("c_loa", bub.text), "the 4 s gap holds")
	bub.free()
	real.free()
	# --- the arena
	var arena := Node3D.new()
	arena.name = "Arena"
	root.add_child(arena)
	MW.floor_box(arena)
	var pl: ThirdPersonController = MW.player(arena, Vector3.ZERO)
	var ped: Pedestrian = MW.ped(arena, Vector3(3.0, 0.0, 0.0), 11, pl)
	var sp := StubSpawner.new()
	arena.add_child(sp)
	sp.peds.append(ped)
	var wp := StubWeapons.new()
	arena.add_child(wp)
	var wd := StubWanted.new()
	arena.add_child(wd)
	var r := Reactions.new()
	arena.add_child(r)
	r.set_process(false)
	r.setup({"player": pl, "spawner": sp, "weapons": wp, "wanted": wd, "seed": 7})
	for i: int in 3:
		await physics_frame
	wp.current = WeaponData.Slot.DURIAN
	r.comment_step()
	_check(r.said.size() == 1 and String(r.said[0][0]) == "c_durian" and _in_pool("c_durian", String(r.said[0][1])),
		"comment_step: the durian pool for the nearest pedestrian (%s)" % str(r.said))
	r.advance(2.0)
	r.comment_step()
	_check(r.said.size() == 1, "the same pool waits 8 s")
	r.advance(7.0)
	r.comment_step()
	_check(r.said.size() == 2, "... then speaks again")
	wp.current = WeaponData.Slot.UNARMED
	r.advance(9.0)
	r.comment_step()
	_check(r.said.size() == 3 and String(r.said[2][0]) == "c_amb_campus", "nothing special: the campus ambient line")
	r.advance(10.0)
	r.comment_step()
	_check(r.said.size() == 3, "the ambient line waits 40 s")
	# --- the bought outfit (w11-shops2, spec 10.1 "wearing a bought outfit")
	Progress.unlock("outfit.pijama", true)
	Progress.equip("outfit", "outfit.pijama")
	r.comment_step()
	_check(r.said.size() == 4 and String(r.said[3][0]) == Reactions.K_OUTFIT and String(r.said[3][1]) == "Ủa ra đường mặc vậy luôn?",
		"a passer-by comments on the pyjamas (%s)" % str(r.said[r.said.size() - 1]))
	r.advance(10.0)
	r.comment_step()
	_check(r.said.size() == 4, "the outfit line waits %d s" % int(Reactions.OUTFIT_S))
	r.advance(13.0)
	r.comment_step()
	_check(r.said.size() == 5 and String(r.said[4][1]) == "Bộ đồ ngủ đẹp đó.", "... then the outfit's other line")
	wp.current = WeaponData.Slot.DURIAN
	r.advance(30.0)
	r.comment_step()
	_check(String(r.said[r.said.size() - 1][0]) == "c_durian", "what he does goes before what he wears")
	wp.current = WeaponData.Slot.UNARMED
	Progress.equip("outfit", "")
	# --- no snitch in the sun-ninja clothes
	Progress.unlock("outfit.ninja", true)
	Perks.enabled = true
	Outfits.wear("outfit", "outfit.ninja")
	wd.stars = 2
	for i0: int in 200:
		r.advance(0.5)
		r.comment_step(0.5)
	_check(wd.reports.is_empty(), "nobody snitches on the ninja (100 s in sight)")
	Outfits.wear("outfit", "")
	Perks.enabled = false
	# --- snitch
	wd.stars = 2
	var steps: int = 0
	while wd.reports.is_empty() and steps < 200:
		r.advance(0.5)
		r.comment_step(0.5)
		steps += 1
	_check(wd.reports.size() == 1 and wd.reports[0].distance_to(pl.global_position) < 0.5 and String(r.said[r.said.size() - 1][0]) == "c_snitch",
		"a pedestrian who sees the player for 2 s snitches (after %d steps of 0,5 s)" % steps)
	_check(steps >= 4, "not before 2 s of sight")
	_check(ped.react_kind == "shout", "the snitch points and shouts")
	wd.seen = true
	var n_rep: int = wd.reports.size()
	for i2: int in 40:
		r.advance(0.5)
		r.comment_step(0.5)
	_check(wd.reports.size() == n_rep, "no snitch while an officer sees the player")
	wd.seen = false
	wd.stars = 0
	var real_wd := WantedDirector.new()
	arena.add_child(real_wd)
	real_wd.report_sighting(Vector3(5.0, 0.0, 5.0))
	_check(real_wd.last_seen == Vector3.ZERO, "report_sighting without a star does nothing")
	real_wd.stars = 2
	real_wd.seen_t = 9.0
	real_wd.report_sighting(Vector3(5.0, 0.0, 5.0))
	_check(real_wd.last_seen == Vector3(5.0, 0.0, 5.0) and real_wd.seen_t == 0.0, "report_sighting moves the search centre")
	real_wd.stars = 0
	# --- phones out
	var runner: Pedestrian = MW.ped(arena, Vector3(-3.0, 0.0, 6.0), 12, pl)
	await physics_frame
	runner.flee_from(Vector3(-3.0, 0.0, 0.0), 4.0)
	_check(runner.film(Vector3(-3.0, 0.0, 0.0), 3.0) and runner.react_kind == "film", "Pedestrian.film stops a flight and films")
	var victim: Pedestrian = MW.ped(arena, Vector3(20.0, 0.0, 20.0), 13, pl)
	var crowd: Array[Pedestrian] = []
	for k4: int in 10:
		var a: float = TAU * float(k4) / 10.0
		crowd.append(MW.ped(arena, Vector3(20.0 + cos(a) * 5.0, 0.0, 20.0 + sin(a) * 5.0), 20 + k4, pl))
	sp.peds = [victim]
	sp.peds.append_array(crowd)
	await physics_frame
	var filmers: Array = []
	for rep: int in 2:
		for q: Pedestrian in crowd:
			if q.state == Pedestrian.State.REACT:
				q._end_react()
				q.state = Pedestrian.State.IDLE
		r.rng.seed = 42
		r.set("_pending", [])
		var n: int = r.knocked(victim, "durian")
		var who: Array = []
		for q2: Pedestrian in crowd:
			if q2.react_kind == "film":
				who.append(q2.name)
		filmers.append([n, who])
	_check(filmers[0] == filmers[1], "the same seed films the same bystanders (%s)" % str(filmers[0]))
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var hits: int = 0
	for i3: int in 4000:
		if rng.randf() < Reactions.FILM_CHANCE:
			hits += 1
	_check(absf(float(hits) / 4000.0 - 0.15) < 0.02, "the film chance is 15 %% (%d of 4000)" % hits)
	var seed_found: int = -1
	for s: int in range(1, 60):
		for q3: Pedestrian in crowd:
			if q3.state == Pedestrian.State.REACT:
				q3._end_react()
				q3.state = Pedestrian.State.IDLE
		r.rng.seed = s
		r.set("_pending", [])
		if r.knocked(victim, "durian") > 0:
			seed_found = s
			break
	_check(seed_found > 0 and (r.get("_pending") as Array).size() == 1, "a filmed knockout queues the clip message")
	var likes0: float = Progress.stat("clip_likes")
	r.advance(30.0)
	r.watch_step()
	_check(r.clips.is_empty(), "not before a minute")
	r.advance(31.0)
	r.watch_step()
	_check(r.clips.size() == 1 and r.clips[0].begins_with("Clip bạn ném sầu riêng được ") and r.clips[0].ends_with(" tim") and Progress.stat("clip_likes") > likes0,
		"a minute later the clip text, its likes in clip_likes (%s)" % (r.clips[0] if not r.clips.is_empty() else ""))
	_check(Reactions.likes_text(2300) == "2,3k" and Reactions.likes_text(450) == "450", "likes as 2,3k")
	# the watch sees a knockout by itself
	sp.peds = [victim]
	r.set("_down", {})
	victim.state = Pedestrian.State.KNOCKED_OUT
	r.watch_step()
	_check((r.get("_down") as Dictionary).has(victim.get_instance_id()), "the 4 Hz watch notices a knockout")
	sp.peds = []   # freed by the spawner while still down
	r.watch_step()
	_check((r.get("_down") as Dictionary).is_empty(), "a pedestrian gone while down is forgotten (_down stays bounded)")
	sp.peds = [victim]
	victim.state = Pedestrian.State.IDLE
	for k: int in Reactions.LOG_MAX + 5:
		r.send_clip("other")
	_check(r.clips.size() == Reactions.LOG_MAX, "the test logs keep the last %d entries (clips)" % Reactions.LOG_MAX)
	# --- horns: RoamTraffic.blocked
	var tr: RoamTraffic = MW.traffic(arena, pl, 60.0)
	var r2 := Reactions.new()
	arena.add_child(r2)
	r2.set_process(false)
	r2.setup({"player": pl, "traffic": tr})
	tr.blocked.connect(func(i: int, secs: float) -> void: blocked_ev.append([i, secs, Time.get_ticks_msec()]))
	var at: Vector3 = MW.place_vehicle(tr, 1, -20.0)
	var c: RoamTraffic.Vehicle = tr.vehicles[1]
	var ahead: Vector2 = c.pos + c.dir * 6.0
	pl.global_position = Vector3(ahead.x, 0.2, ahead.y)
	pl.velocity = Vector3.ZERO
	var t_start: int = Time.get_ticks_msec()
	var frames: int = 0
	var early: bool = false
	while frames < 240:
		await physics_frame
		frames += 1
		pl.global_position = Vector3(ahead.x, pl.global_position.y, ahead.y)
		if frames == 60 and not blocked_ev.is_empty():
			early = true
	_check(not early, "blocked does not fire before 1.5 s")
	_check(blocked_ev.size() == 1 and int(blocked_ev[0][0]) == 1 and float(blocked_ev[0][1]) >= RoamTraffic.BLOCKED_S,
		"blocked fires once after 1.5 s behind the player (%s, blocked_by %s)" % [str(blocked_ev), c.blocked_by])
	_check(r2.honks == 1 and r2.honk_label != null and r2.honk_label.visible and r2.honk_label.text == "Tránh ra coi!", "\"Tránh ra coi!\" over the vehicle")
	r2._on_blocked(1, 2.0)
	_check(r2.honks == 1, "one honk per 3 s")
	r2.advance(3.1)
	r2._on_blocked(1, 2.0)
	_check(r2.honks == 2, "... then the next")
	print("    (vehicle at %s)" % str(at))
	# --- escape and busts
	var w0: int = int(sm.get("wallet"))
	wd.emit_signal("stars_changed", 1)
	wd.emit_signal("stars_changed", 3)
	wd.emit_signal("stars_changed", 0)
	wd.emit_signal("cleared")          # WantedDirector.clear() (a lair fight starting): no escaped signal
	_check(int(sm.get("wallet")) == w0 and Progress.stat("escapes") == 0.0 and r.cards.is_empty(),
		"clear() (a mission start with stars) pays nothing and shows no card")
	var sr := StubRoam.new()
	arena.add_child(sr)
	sr.mission = true
	r.roam = sr
	wd.emit_signal("stars_changed", 2)
	wd.emit_signal("stars_changed", 0)
	wd.emit_signal("escaped", 2)
	wd.emit_signal("cleared")
	_check(int(sm.get("wallet")) == w0 and Progress.stat("escapes") == 0.0, "an escape during a story mission (busy) pays nothing")
	r.roam = null
	wd.emit_signal("stars_changed", 1)
	wd.emit_signal("stars_changed", 3)
	wd.emit_signal("stars_changed", 0)
	wd.emit_signal("escaped", 3)
	wd.emit_signal("cleared")
	_check(int(sm.get("wallet")) == w0 + 120 and Progress.stat("escapes") == 1.0 and r.cards.size() == 1
		and r.cards[0].begins_with("CẮT ĐUÔI THÀNH CÔNG · +40 Cóc Vàng mỗi sao"), "a real escape from 3 stars pays 120 and shows the card")
	wd.emit_signal("stars_changed", 2)
	wd.emit_signal("escaped", 2)
	wd.emit_signal("cleared")
	_check(int(sm.get("wallet")) == w0 + 120 and Progress.stat("escapes") == 1.0, "at most once per 5 minutes")
	# a FreeRoam rebuild makes a new Reactions: the cap still holds (static timestamp)
	var wd2 := StubWanted.new()
	arena.add_child(wd2)
	var r3 := Reactions.new()
	arena.add_child(r3)
	r3.set_process(false)
	r3.setup({"wanted": wd2, "seed": 3})
	wd2.emit_signal("stars_changed", 2)
	wd2.emit_signal("stars_changed", 0)
	wd2.emit_signal("escaped", 2)
	wd2.emit_signal("cleared")
	_check(int(sm.get("wallet")) == w0 + 120 and Progress.stat("escapes") == 1.0,
		"the 5-minute cap survives a new Reactions (a FreeRoam rebuild)")
	r.advance(301.0)
	wd.emit_signal("stars_changed", 2)
	wd.emit_signal("busted", "guard")
	wd.emit_signal("cleared")
	_check(int(sm.get("wallet")) == w0 + 120 and Progress.stat("busts") == 1.0, "a bust pays nothing and counts in busts")
	wd.emit_signal("stars_changed", 1)
	wd.emit_signal("stars_changed", 0)
	wd.emit_signal("escaped", 1)
	wd.emit_signal("cleared")
	_check(int(sm.get("wallet")) == w0 + 160 and Progress.stat("escapes") == 2.0, "the next escape after 5 minutes pays 40")
	arena.queue_free()
	await process_frame
	_finish()


func _finish() -> void:
	Progress.reset_for_test()
	Progress.path = Progress.PATH
	TmpUser.cleanup()
	if fails.is_empty():
		print("SUCCESS test_reactions")
		quit(0)
	else:
		print("FAIL test_reactions: %d failure(s)" % fails.size())
		quit(1)
