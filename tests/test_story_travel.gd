# File: res://tests/test_story_travel.gd
# Headless test of stream w7-travel (plan 2026-11-17-w7-travel.md): in story free roam the player always sees where the
# story continues, and can skip a road already ridden.
#   A. Beam and GPS line (T3), Day 1 at BE6 with the marker at the campus gate 5 km away:
#      the marker carries a beam 60-80 m tall that grows with distance; a road route to the marker exists (5-6 km), lies on
#      dry floor, and shows on the radar and the [M] map; on the bike the chevrons light up ahead; the guide is off during
#      a mission and close to the marker; leaving the line gives a new route from the new place.
#   A2. Riding into the pillar (T4): on the bike inside the ring the marker is active, the hint says to get off, [E] gets
#      off the bike and starts the beat.
#   B. A marker in the canal zone (Day 6, the shop): a 2-3 km route from BE6.
#   C. The xe ôm (T5): a zone not yet known is refused with its reason (a constructed state: in real play the story has
#      been to every zone before a free ride leads there, which part A checks on Day 1); once known the call is
#      allowed, refused while wanted, while the story is busy and close to the marker; [T] must be held (a short press does
#      nothing); the card shows a joke, the destination and the clock; after it the player stands by the marker off the
#      bike, the bike is parked beside, the clock moved on; from the phone on a bed beat the button reads "Gọi xe về BE6"
#      and the parked bike comes along; the anchor zones match the map; the texts are plain.
#   E. Two guides (review 3): with the GPS line on, a day delivery starts and shows its own route on the radar; our line
#      going off leaves that route alone; when the delivery ends ours is back.
#   F. The tip toast (review 7): not under the open phone, then once; a second time after the world is rebuilt; never a
#      third time in the same save; the count is in the story flags.
#   G. The ride calls (Wave 11 story2, RideCalls): the table is short and plain; nobody rings on foot, before 8 s, riding away
#      or close to the marker; after 8 s toward it the phone rings, one line after the other in the toast, once per beat; the
#      call ends for a mission HUD and leaves nothing in the queue; a heard call never comes again; Phúc is silent once
#      reported.
#   D. The save migration: an older save knows the zones of the beats before its step without being rewritten; a Day 0
#      save knows none; a zone ridden to is kept by the save.
# Run:  godot --headless --path . --script tests/test_story_travel.gd
extends SceneTree

var TMP: String = "user://test_story_travel_%d.cfg" % OS.get_process_id()
var fails: Array[String] = []
var sd: Node
var sm: Node
var fr: Node3D
var sr: StoryRoam
var tv: StoryTravel


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)
		print("  x ", msg)
	else:
		print("  ok ", msg)


func _initialize() -> void:
	print("--- TEST STORY TRAVEL (beam, GPS line, pillar on the bike, xe om, zones) ---")
	Engine.max_fps = 60
	sd = root.get_node("StoryDirector")
	sm = root.get_node("StageManager")
	sd.set("save_path", TMP)
	sd.set("nav_enabled", false)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP))
	_run.call_deferred()


func _frames(n: int) -> void:
	for i: int in n:
		await physics_frame


## A new story put at `beat` on `day` (as the story tests and the screenshot tool do), then FreeRoam in story mode.
func _story_at(day: int, beat: String) -> void:
	sd.call("new_story", {"female": false, "name": "Tèo", "variant": 0, "hair_style": "short", "hair_color": 0, "skin": 1})
	sd.set("day", day)
	sd.call("_enter", beat)
	sd.set("spawn", null)
	fr = (load("res://scenes/FreeRoam.tscn") as PackedScene).instantiate()
	fr.set("crowd_enabled", false)
	fr.set("mayhem_enabled", false)
	root.add_child(fr)
	sr = fr.get("story_roam")
	sr.cine_opts = {"manual": true, "music": false}
	sr.call_opts = {"manual": true}
	tv = sr.travel


## The world rebuilt on the same story state (what every return from a stage, a lair or the menu does).
func _reopen() -> void:
	if fr and is_instance_valid(fr):
		fr.queue_free()
	await _frames(3)
	fr = (load("res://scenes/FreeRoam.tscn") as PackedScene).instantiate()
	fr.set("crowd_enabled", false)
	fr.set("mayhem_enabled", false)
	root.add_child(fr)
	sr = fr.get("story_roam")
	sr.cine_opts = {"manual": true, "music": false}
	sr.call_opts = {"manual": true}
	tv = sr.travel
	tv.poll_keys = false
	await _frames(20)


func _close() -> void:
	if fr and is_instance_valid(fr):
		fr.queue_free()
	await _frames(3)
	fr = null


func _run() -> void:
	await _part_a()
	await _close()
	await _part_b()
	await _close()
	await _part_c()
	await _close()
	await _part_e()
	await _close()
	await _part_f()
	await _close()
	await _part_g()
	await _close()
	_part_d()
	_end()


# ---------------------------------------------------------------------------
# A. beam and GPS line
# ---------------------------------------------------------------------------
func _part_a() -> void:
	print("-- A. beam and GPS line (Day 1, BE6 -> the campus gate)")
	_story_at(1, "d1_stakeout")
	await _frames(20)
	_check(tv != null and sr.markers.has("d1_stakeout"), "story free roam has a StoryTravel and the Day 1 marker")
	if tv == null or not sr.markers.has("d1_stakeout"):
		return
	var marker: Node3D = sr.markers["d1_stakeout"]
	var beam: MeshInstance3D = marker.get_node_or_null("Beam") as MeshInstance3D
	var bh: float = (beam.mesh as CylinderMesh).height if beam else 0.0
	_check(beam != null and bh >= 60.0 and bh <= 80.0, "the story marker has a beam %.0f m tall" % bh)
	_check(beam != null and beam.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and StoryTravel.BEAM_SHADER.contains("fog_disabled"),
		"the beam casts no shadow and ignores the depth fog")
	# the known-zone rule on a real beat: Day 1's first free ride goes to the campus, where the story has already been
	# (the Day 0 race), so the xe ôm can come although the player never rode there in free roam
	var st1: Dictionary = tv.skip_state()
	_check(not (sd.get("flags") as Dictionary).has("rode_campus") and TravelZones.story_zones("d1_stakeout").has("campus"),
		"Day 1 at BE6: no free ride to the campus yet, but the story has been there")
	_check(bool(st1["ok"]) and String(st1["reason"]) == "" and int(st1["minutes"]) == 15, "so the xe ôm to the Day 1 marker is allowed (a place already reached)")
	# no beam in a cinematic's frame: it hides while the story is busy or a cinematic plays (checked again at A2)
	sr.busy = true
	await _frames(3)
	_check(not beam.visible, "the beam is hidden while the story is busy")
	sr.busy = false
	await _frames(3)
	_check(beam.visible, "and shown again after")
	_check(tv.target == "d1_stakeout" and tv.target_dist > 3500.0, "the target is the Day 1 marker, %.0f m away" % tv.target_dist)
	_check(tv.beam_height() > 200.0 and beam.scale.x > 10.0, "from 5 km the beam is %.0f m tall and %.0f m wide" % [tv.beam_height(), beam.scale.x * 2.0 * StoryTravel.BEAM_R])
	_check(tv.route != null and tv.route.length > 5000.0 and tv.route.length < 6300.0, "a road route to the marker: %.0f m" % (tv.route.length if tv.route else 0.0))
	tv.tick()   # the busy toggle above may have left the last tick (every TICK_S) inside the busy frames
	_check(tv.guide.active and not tv.guide.hud.visible, "the guide is on, its turn panel stays off")
	var vh: ViceHUD = fr.get("vice_hud")
	_check(vh.radar.guide_route.size() > 100, "the radar carries the route (%d points)" % vh.radar.guide_route.size())
	var map: Control = fr.get("map_overlay")
	_check((map.get("guide") as PackedVector2Array).size() > 50, "the [M] map carries the route")
	if tv.route == null:
		return
	# the route lies on dry road
	var wet: int = 0
	var miss: int = 0
	var n: int = 0
	var s: float = 0.0
	var space: PhysicsDirectSpaceState3D = fr.get_world_3d().direct_space_state
	while s < tv.route.length:
		var p: Vector2 = tv.route.point(s)
		var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 40.0, p.y), Vector3(p.x, -3.0, p.y))
		q.collide_with_areas = false
		var hit: Dictionary = space.intersect_ray(q)
		n += 1
		if hit.is_empty():
			miss += 1
		elif hit.get("collider") == fr.get("water_floor") or (hit["position"] as Vector3).y < MapBuilder.WATER_Y + 0.12:
			wet += 1
			print("    wet at s = %.0f %s" % [s, str(p)])
		s += 40.0
	_check(wet == 0 and miss == 0, "the route stays on dry floor (%d samples, %d over water, %d with no floor)" % [n, wet, miss])
	# on the bike the chevrons light up ahead
	fr.call("mount_bike")
	await _frames(60)
	_check(bool(fr.get("mounted")) and tv.guide.active, "on the bike the guide stays on")
	_check(tv.guide.lit >= 5 and tv.guide.lit_near >= StoryTravel.CHEV_NEAR_M - 0.1 and tv.guide.lit_near <= 9.5 and tv.guide.lit_far <= RouteGuide.CHEV_FAR + 0.1,
		"chevrons lit ahead of the bike (%d, from %.0f to %.0f m)" % [tv.guide.lit, tv.guide.lit_near, tv.guide.lit_far])
	# a mission, a cinematic or the trip card turn the guide off
	sr.busy = true
	tv.tick()
	_check(not tv.guide.active and vh.radar.guide_route.is_empty(), "the guide and its radar route are off while the story is busy")
	sr.busy = false
	tv.tick()
	_check(tv.guide.active and vh.radar.guide_route.size() > 100, "and back on after")
	# leaving the line: a new route from the new place
	var before: int = tv.reroutes
	var bike: PlayerBike = fr.get("bike")
	var far: Vector2 = tv.route.point(tv.route.length * 0.5)
	var off: Vector2 = tv.nav.nearest(far + Vector2(0.0, 220.0))
	if off.distance_to(far) < 60.0:
		off = tv.nav.nearest(far + Vector2(220.0, 0.0))
	bike.global_position = Vector3(off.x, 0.3, off.y)
	await _frames(100)
	_check(tv.reroutes > before and tv.route != null and tv.route.point(0.0).distance_to(off) < 30.0,
		"off the line (%.0f m away): a new route starts at the bike (%d routes so far, %.0f m left)" % [off.distance_to(far), tv.reroutes, tv.route_left()])
	var stable: int = tv.reroutes
	await _frames(120)
	_check(tv.reroutes == stable, "standing on the route asks for no new route")
	# moved far along the same route (a teleport): no new route, the progress is found again and the chevrons follow
	var ahead: float = minf(tv.route.length - 150.0, 1500.0)
	var on_line: Vector2 = tv.route.point(ahead)
	bike.global_position = Vector3(on_line.x, 0.3, on_line.y)
	bike.velocity = Vector3.ZERO
	await _frames(90)
	_check(tv.reroutes == stable and absf(tv._s - ahead) < 20.0, "moved %.0f m along the line: the same route, progress %.0f m" % [ahead, tv._s])
	_check(tv.guide.lit >= 5, "the chevrons are lit at the new place (%d)" % tv.guide.lit)
	# riding straight on past a turn: a new route (the signed lateral offset is about 0 there, the real distance is not)
	var over: Array = _overshoot_spot()
	_check(not over.is_empty(), "the route has a turn of 60 degrees or more with a road going straight on")
	if not over.is_empty():
		var corner_s: float = over[1]
		var before_c: Vector2 = tv.route.point(corner_s - 25.0)
		bike.global_position = Vector3(before_c.x, 0.3, before_c.y)
		bike.velocity = Vector3.ZERO
		await _frames(60)
		var r0: int = tv.reroutes
		var past: Vector2 = over[0]
		var lateral: float = absf(tv.route.project(past, corner_s, StoryTravel.PROJECT_WINDOW).y)
		var real: float = tv.route.point(tv.route.project(past).x).distance_to(past)
		bike.global_position = Vector3(past.x, 0.3, past.y)
		await _frames(110)
		_check(tv.reroutes > r0 and tv.route != null and tv.route.point(0.0).distance_to(past) < 30.0,
			"%.0f m straight past the turn (lateral offset %.0f m, real distance %.0f m): a new route from there" % [past.distance_to(tv.route.point(0.0)) + real, lateral, real])
	# close to the marker the line is off
	var goal: Vector2 = sr.marker_pos["d1_stakeout"]
	bike.global_position = Vector3(goal.x + 12.0, 0.3, goal.y)
	await _frames(30)
	_check(not tv.guide.active and absf(tv.beam_height() - StoryTravel.BEAM_H) < 0.5, "12 m from the marker: no line, the beam at its own %.0f m" % tv.beam_height())
	_check(bool((sd.get("flags") as Dictionary).get("rode_campus", false)), "arriving at the campus marks the zone as ridden")
	# T4: riding into the pillar
	print("-- A2. riding into the pillar")
	bike.global_position = Vector3(goal.x + 3.5, 0.3, goal.y)
	bike.velocity = Vector3.ZERO
	bike.current_speed_ms = 0.0
	await _frames(30)
	_check(bool(fr.get("mounted")) and sr.active_marker == "d1_stakeout", "on the bike inside the ring the marker is active")
	_check(sr.hint_text() == "[E] Xuống xe · Nhiệm vụ: Rình bãi xe" and String(fr.call("_hint_text")) == sr.hint_text(), "the hint says to get off: %s" % sr.hint_text())
	var ek := InputEventKey.new()
	ek.physical_keycode = KEY_E
	ek.pressed = true
	sr._unhandled_input(ek)
	await _frames(5)
	_check(not bool(fr.get("mounted")) and bool(fr.get("bike_parked")), "[E] gets off the bike")
	_check(sr.busy and (sr.mission_node != null or fr.get("cine_player") != null), "and starts the beat (its intro or the mission)")
	var beam_now: MeshInstance3D = (sr.markers["d1_stakeout"] as Node).get_node_or_null("Beam") as MeshInstance3D if sr.markers.has("d1_stakeout") else null
	_check(fr.get("cine_player") != null and beam_now != null and not beam_now.visible,
		"the intro cinematic plays beside the marker with its beam hidden (cinematic %s, beam %s)" % [str(fr.get("cine_player") != null), str(beam_now)])
	tv.tick()
	_check(not tv.guide.active, "the guide is off once the beat runs")


## A road point about 75 m straight on past a turn of the current route (60 degrees or more), away from the route:
## [point, the turn's route distance], or [] when the route has none.
func _overshoot_spot() -> Array:
	var r: BikeRoute = tv.route
	var s: float = 80.0
	while s < r.length - 120.0:
		var t0: Vector2 = r.tangent(s - 14.0)
		var t1: Vector2 = r.tangent(s + 14.0)
		if absf(rad_to_deg(t0.angle_to(t1))) >= 60.0:
			var p: Vector2 = r.point(s) + t0 * 75.0
			var q: Vector2 = tv.nav.nearest(p)
			if q.x != INF and q.distance_to(p) < 6.0 and r.point(r.project(q).x).distance_to(q) > 50.0:
				return [q, s]
		s += 8.0
	return []


# ---------------------------------------------------------------------------
# B. the canal zone
# ---------------------------------------------------------------------------
func _part_b() -> void:
	print("-- B. a marker in the canal zone (Day 6, the shop)")
	_story_at(6, "d6_shop")
	await _frames(20)
	_check(sr.markers.has("d6_shop") and tv.target == "d6_shop", "the Day 6 marker is the target")
	_check(tv.route != null and tv.route.length > 2000.0 and tv.route.length < 3000.0, "BE6 -> the shop: %.0f m of road" % (tv.route.length if tv.route else 0.0))
	_check(not tv.nav.last_open, "a one-way-legal route")


# ---------------------------------------------------------------------------
# C. the xe ôm
# ---------------------------------------------------------------------------
static func _plain(t: String) -> bool:
	for i: int in t.length():
		if t.unicode_at(i) >= 0x2190 or t.unicode_at(i) == 0x2026:   # arrows, symbols, dingbats, emoji, the ellipsis sign
			return false
	return true


## true when the floor under p is dry ground (not the water floor, above the water level).
func _dry(p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, p.y + 2.0, p.z), Vector3(p.x, p.y - 3.0, p.z))
	q.collide_with_areas = false
	q.exclude = [(fr.get("player") as CollisionObject3D).get_rid(), (fr.get("bike") as CollisionObject3D).get_rid()]
	var hit: Dictionary = fr.get_world_3d().direct_space_state.intersect_ray(q)
	return not hit.is_empty() and hit.get("collider") != fr.get("water_floor") and (hit["position"] as Vector3).y > MapBuilder.WATER_Y + 0.12


## A point inside a water body at least 16 m from its bank (null when the map has none).
func _lake_point() -> Variant:
	for poly: PackedVector2Array in MapBuilder._water_polygons(fr.get("md")):
		if poly.size() < 3:
			continue
		var bb := Rect2(poly[0], Vector2.ZERO)
		for v: Vector2 in poly:
			bb = bb.expand(v)
		if bb.size.x < 40.0 or bb.size.y < 40.0:
			continue
		var x: float = bb.position.x + 20.0
		while x < bb.end.x - 20.0:
			var y: float = bb.position.y + 20.0
			while y < bb.end.y - 20.0:
				var c := Vector2(x, y)
				if Geometry2D.is_point_in_polygon(c, poly):
					var near: float = INF
					for i: int in poly.size():
						near = minf(near, Geometry2D.get_closest_point_to_segment(c, poly[i], poly[(i + 1) % poly.size()]).distance_to(c))
					if near >= 16.0:
						return c
				y += 10.0
			x += 10.0
	return null


func _key(code: Key, down: bool) -> InputEventKey:
	var k := InputEventKey.new()
	k.physical_keycode = code
	k.pressed = down
	return k


func _part_c() -> void:
	print("-- C. the xe om trip skip")
	# A constructed state (real play does not produce it: the Day 2 chase ends at the bridge and marks the canal, so the
	# race beat is never met at BE6 with the canal unknown): the marker at the Rạch Hầm bridge, the canal not known. It
	# proves the guard: a zone not yet known is refused.
	_story_at(2, "d2_drift")
	await _frames(20)
	if tv == null or not sr.markers.has("d2_drift"):
		_check(false, "story free roam at d2_drift with its marker")
		return
	tv.poll_keys = false
	var flags: Dictionary = sd.get("flags")
	var pl: ThirdPersonController = fr.get("player")
	var bike: PlayerBike = fr.get("bike")
	var goal: Vector2 = sr.marker_pos["d2_drift"]
	# the anchor zones match the map
	var wrong: Array[String] = []
	for aid: String in sr.anchors.keys():
		var ap: Vector3 = sr.anchors[aid]["pos"]
		if TravelZones.anchor_zone(aid) == "" or TravelZones.anchor_zone(aid) != TravelZones.zone_at(Vector2(ap.x, ap.z)):
			wrong.append("%s (%s / %s)" % [aid, TravelZones.anchor_zone(aid), TravelZones.zone_at(Vector2(ap.x, ap.z))])
	_check(wrong.is_empty() and sr.anchors.size() >= 20, "every story anchor lies in its zone (%d anchors) %s" % [sr.anchors.size(), str(wrong)])
	# the first ride stays
	var st: Dictionary = tv.skip_state()
	_check(not bool(st["ok"]) and String(st["reason"]) == StoryTravel.R_NEW and String(st["id"]) == "d2_drift", "a zone never ridden to: refused (%s)" % String(st["reason"]))
	_check(not tv.call_ride() and not tv.traveling and String(fr.get("_hint_flash")) == StoryTravel.R_NEW, "the refusal shows its reason as a hint")
	tv._unhandled_input(_key(KEY_T, true))
	await _frames(70)
	_check(not tv.traveling and not tv.hold_panel.visible, "holding [T] does nothing while refused")
	tv._unhandled_input(_key(KEY_T, false))
	# known zone: allowed, with the rules
	flags["rode_canal"] = true
	st = tv.skip_state()
	_check(bool(st["ok"]) and int(st["minutes"]) == 10 and float(st["road"]) > 2000.0 and float(st["road"]) < 2900.0 and not bool(st["bed"]),
		"the canal ridden once: allowed (%.0f m of road, %d minutes)" % [float(st["road"]), int(st["minutes"])])
	_check(StoryTravel.button_text(st) == "Gọi xe ôm tới: Đua với Sói Xám", "the phone button names the marker")
	var w := WantedDirector.new()
	w.stars = 1
	fr.set("wanted", w)
	_check(String(tv.skip_state()["reason"]) == StoryTravel.R_WANTED and not tv.call_ride(), "refused with a wanted star")
	fr.set("wanted", null)
	w.free()
	sr.busy = true
	_check(String(tv.skip_state()["reason"]) == StoryTravel.R_BUSY and not tv.call_ride(), "refused while the story is busy")
	sr.busy = false
	# a blocked arrival refuses before any card: no floor within reach of the return spot, then the middle of a lake
	var ret0: Transform3D = sr.anchors["bridge_road"]["return"]
	sr.anchors["bridge_road"]["return"] = Transform3D(ret0.basis, ret0.origin + Vector3(0.0, 500.0, 0.0))
	_check(not bool(tv.ride_check()["ok"]) and not tv.call_ride() and not tv.traveling and not tv.card.visible and tv.last_refusal == StoryTravel.R_NOSPOT,
		"an arrival spot with no floor in reach: refused before the card (%s)" % tv.last_refusal)
	var lake: Variant = _lake_point()
	if lake is Vector2:
		sr.anchors["bridge_road"]["return"] = Transform3D(ret0.basis, Vector3((lake as Vector2).x, 0.0, (lake as Vector2).y))
		_check(not bool(fr.call("travel_spot", sr.anchors["bridge_road"]["return"])["ok"]) and not tv.call_ride() and tv.last_refusal == StoryTravel.R_NOSPOT,
			"an arrival spot in the middle of the water at %s: refused" % str(lake))
	else:
		print("  (no water body wide enough for the lake check)")
	sr.anchors["bridge_road"]["return"] = ret0
	var plan0: Dictionary = tv.ride_check()["plan"]
	_check(bool(plan0["ok"]) and (plan0["pos"] as Vector3).distance_to(ret0.origin) < 8.0, "the real return spot has a free place (%.1f m from it)" % (plan0["pos"] as Vector3).distance_to(ret0.origin))
	# [T] must be held; the trip from the bike
	fr.call("mount_bike")
	await _frames(20)
	tv._unhandled_input(_key(KEY_T, true))
	await _frames(20)
	_check(tv.hold_panel.visible and not tv.traveling, "[T] down: the hold shows, no trip yet")
	tv._unhandled_input(_key(KEY_T, false))
	await _frames(40)
	_check(not tv.hold_panel.visible and not tv.traveling, "a short press does nothing")
	tv._unhandled_input(_key(KEY_T, true))
	await _frames(70)
	_check(tv.traveling and tv.card.visible, "[T] held %.1f s: the card is up" % StoryTravel.HOLD_S)
	_check(tv.card_joke in StoryTravel.JOKES and tv._card_to.text == "Tới: Đua với Sói Xám" and tv._card_facts.text.contains("23:00 - 23:10")
		and tv._card_facts.text.contains("km"), "the card: a joke, the destination, the facts (%s)" % tv._card_facts.text)
	_check(not tv.guide.active, "the GPS line is off under the card")
	await _frames(190)
	var pp := Vector2(pl.global_position.x, pl.global_position.z)
	_check(not tv.traveling and not tv.card.visible and tv.trips == 1, "the card is gone after %.1f s" % StoryTravel.CARD_S)
	_check(pp.distance_to(goal) < 8.0 and pp.distance_to(goal) > StoryRoam.MARKER_RADIUS, "the player stands %.1f m from the marker, outside its ring" % pp.distance_to(goal))
	_check(not bool(fr.get("mounted")) and pl.visible and pl.controls_enabled, "off the bike, in control")
	var bd: float = Vector2(bike.global_position.x, bike.global_position.z).distance_to(pp)
	_check(bool(fr.get("bike_parked")) and bike.visible and bd > 2.0 and bd < 9.0, "the bike is parked %.1f m from the player" % bd)
	_check(Vector2(bike.global_position.x, bike.global_position.z).distance_to(goal) > StoryRoam.MARKER_RADIUS, "and not inside the marker ring")
	_check(_dry(pl.global_position) and _dry(bike.global_position), "the player and the bike stand on dry floor")
	_check((bike.global_position - pl.global_position).dot(ret0.basis.z) > 1.5, "the bike is behind the player (away from the marker)")
	var vh: ViceHUD = fr.get("vice_hud")
	_check(String(fr.call("clock_text")) == "23:10" and vh.clock_label.text == "23:10" and String(fr.get("tod_preset")) == "night",
		"the clock moved on to %s, the time-of-day preset is unchanged" % String(fr.call("clock_text")))
	_check(String(tv.skip_state()["reason"]) == StoryTravel.R_NEAR, "next to the marker the call is refused: too close")
	# the clock never runs backwards: a preset switch and back (a cinematic does that) keeps the trip's minutes
	fr.call("set_time_of_day", "noon")
	_check(String(fr.call("clock_text")) == "11:30", "another preset shows its own time")
	fr.call("set_time_of_day", "night")
	_check(String(fr.call("clock_text")) == "23:10" and vh.clock_label.text == "23:10", "back at night the clock still reads 23:10")
	# a bed beat, from the phone, with the bike parked far away
	sd.call("_enter", "d2_bed")
	await _frames(30)
	_check(sr.markers.has("d2_bed") and tv.target == "d2_bed", "the bed beat's marker is the target")
	st = tv.skip_state()
	_check(bool(st["ok"]) and bool(st["bed"]) and StoryTravel.button_text(st) == "Gọi xe về BE6", "home is always known: the button reads %s" % StoryTravel.button_text(st))
	sr.phone.open()
	sr.phone.set_tab(2)
	var btn: Button = sr.phone.list.get_node_or_null("RideButton") as Button
	_check(btn != null and btn.text == "Gọi xe về BE6" and not btn.disabled, "the phone's Nhiệm vụ tab has the button")
	if btn:
		btn.pressed.emit()
	await _frames(5)
	_check(not sr.phone.is_open() and tv.traveling, "the button closes the phone and starts the trip")
	await _frames(190)
	pp = Vector2(pl.global_position.x, pl.global_position.z)
	var bed: Vector2 = sr.marker_pos["d2_bed"]
	bd = Vector2(bike.global_position.x, bike.global_position.z).distance_to(pp)
	_check(not tv.traveling and pp.distance_to(bed) < 8.0, "the player stands %.1f m from the bed marker" % pp.distance_to(bed))
	_check(bool(fr.get("bike_parked")) and bd < 9.0, "the parked bike came along (%.1f m away)" % bd)
	_check(int(fr.get("clock_offset_min")) == 20 and tv.trips == 2, "the clock adds up over two trips (%s)" % String(fr.call("clock_text")))
	var kept: Variant = (str_to_var(var_to_str(sd.call("to_dict"))) as Dictionary)["flags"].get(StoryTravel.CLOCK_FLAG)
	_check(kept is Array and kept == [2, "night", 20], "the minutes are in the story flags and survive a save round trip (%s)" % str(kept))
	await _reopen()
	_check(String(fr.call("clock_text")) == "23:20" and (fr.get("vice_hud") as ViceHUD).clock_label.text == "23:20", "the world rebuilt: the clock still reads 23:20")
	sd.call("advance_day", 3)
	_check(String(fr.call("clock_text")) == "23:00", "a new story day starts from the preset's own time")
	sd.call("advance_day", 2)
	var n_texts: int = 0
	for t: String in StoryTravel.texts():
		if not _plain(t):
			_check(false, "plain text: %s" % t)
		n_texts += 1
	_check(is_equal_approx(StoryTravel.day7_after(1500.0, 15), 1350.0) and is_equal_approx(StoryTravel.day7_after(260.0, 15), Day7Clock.WARN_S)
		and is_equal_approx(StoryTravel.day7_after(120.0, 15), 120.0), "Day 7: the countdown pays the trip, never below its warning time")
	_check(StoryTravel.km_text(5279.0) == "5,3 km" and StoryTravel.km_text(846.0) == "850 m", "distances read 5,3 km and 850 m")
	_check(StoryTravel.JOKES.size() >= 12 and n_texts >= 26, "%d driver jokes, every text plain (no emoji or symbols)" % StoryTravel.JOKES.size())


# ---------------------------------------------------------------------------
# E. two guides on one radar
# ---------------------------------------------------------------------------
func _part_e() -> void:
	print("-- E. the GPS line and a side activity's guide")
	_story_at(4, "d4_canteen")
	await _frames(30)
	var vh: ViceHUD = fr.get("vice_hud")
	var sa: StorySideActivities = sr.side_activities
	_check(tv.guide.active and vh.radar.guide_route.size() > 100, "Day 4 noon at BE6: the GPS line is on the radar (%d points)" % vh.radar.guide_route.size())
	var ours: PackedVector2Array = vh.radar.guide_route
	_check(sa.start("giao_com") and sa.current is SideDelivery, "a day delivery starts")
	if not (sa.current is SideDelivery):
		return
	var dv: SideDelivery = sa.current
	dv.auto_tick = false
	var theirs: PackedVector2Array = vh.radar.guide_route
	_check(dv.guide != null and dv.guide.active and theirs.size() >= 2 and theirs != ours, "the delivery's own route is on the radar (%d points)" % theirs.size())
	tv.tick()
	await _frames(20)
	_check(not tv.guide.active, "the GPS line is off during the delivery")
	_check(vh.radar.guide_route == theirs, "and the delivery's radar route is still there (%d points)" % vh.radar.guide_route.size())
	sa.call("_end_current")
	await _frames(40)
	_check(sa.current == null and tv.guide.active and vh.radar.guide_route.size() > 100 and vh.radar.guide_route != theirs,
		"the delivery over: the GPS line is back on the radar (%d points)" % vh.radar.guide_route.size())
	# a guide that never put a route up takes nothing down (a new guide's setup switches itself off first)
	var other := RouteGuide.new()
	fr.add_child(other)
	other.setup({"path": tv.route, "bike": fr.get("bike"), "roam": fr, "turns": false})
	_check(vh.radar.guide_route.size() > 100, "a second guide being set up leaves the radar route alone")
	other.queue_free()
	await _frames(3)
	_check(vh.radar.guide_route.size() > 100, "and so does freeing it")


# ---------------------------------------------------------------------------
# F. the tip toast
# ---------------------------------------------------------------------------
func _tips() -> int:
	return int((sd.get("flags") as Dictionary).get(StoryTravel.TIP_FLAG, 0))


func _part_g() -> void:
	print("-- G. the ride calls")
	var bad: Array[String] = []
	var ids: Dictionary = {}
	for c: Dictionary in RideCalls.CALLS:
		ids[c["id"]] = true
		if (c["lines"] as Array).size() < 2 or (c["lines"] as Array).size() > 4:
			bad.append(String(c["id"]))
		for r: Array in c["lines"]:
			if String(r[1]).length() > 60 or not _plain(String(r[1])):
				bad.append(String(r[1]))
	_check(bad.is_empty() and ids.size() == RideCalls.CALLS.size(), "the calls: 2-4 short plain lines each (%s)" % str(bad))
	var dry: Array[int] = []
	for day: int in range(1, 8):
		if RideCalls.pick(day, {"phuc": "report"}, []).is_empty():
			dry.append(day)
		_check(not bool(RideCalls.pick(day, {"phuc": "report"}, []).get("phuc", false)), "Day %d: Phúc reported does not ring" % day)
	_check(dry.is_empty() and RideCalls.pick(0, {}, []).is_empty(), "somebody rings every day but Day 0")
	_check(RideCalls.pick(3, {}, ids.keys()).is_empty(), "all heard: silence")
	_story_at(1, "d1_stakeout")
	await _frames(20)
	sr.set("_toasts", [])
	sr.set("_toast_t", 0.0)
	sr.toast_panel.visible = false
	tv.set_process(false)
	var rc: RideCalls = tv.calls
	var at := Vector2(0.0, 0.0)
	var left: float = 3000.0
	for i: int in 60:
		at.x += 4.0
		left -= 4.0
		rc.tick(StoryTravel.TICK_S, at, "d1_stakeout", left, false)
	_check(rc.calls == 0, "on foot nobody rings")
	for i: int in 60:
		at.x += 4.0
		left += 4.0
		rc.tick(StoryTravel.TICK_S, at, "d1_stakeout", left, true)
	_check(rc.calls == 0, "riding away: nobody rings")
	left = 180.0
	rc.ride_s = 0.0
	for i: int in 40:
		at.x += 4.0
		left -= 1.0
		rc.tick(StoryTravel.TICK_S, at, "d1_stakeout", left, true)
	_check(rc.calls == 0, "nearly there: nobody rings")
	# review M4: no call over a street fight, none while the phone is open (it waited in the queue and popped up later)
	left = 3000.0
	for hold: String in ["fight", "phone"]:
		rc.ride_s = 0.0
		var pc: PlayerCombat = null
		if hold == "fight":
			pc = PlayerCombat.new()              # this roam has none (mayhem off)
			pc.fight_active = true
			fr.set("combat", pc)
		else:
			sr.phone.open()
		for i: int in 60:
			at.x += 4.0
			left -= 4.0
			rc.tick(StoryTravel.TICK_S, at, "d1_stakeout", left, true)
		_check(rc.calls == 0 and (sr.get("_toasts") as Array).is_empty(), "%s: nobody rings, nothing is queued" % hold)
		fr.set("combat", null)
		if pc:
			pc.free()
		sr.phone.close()
	left = 3000.0
	rc.ride_s = 0.0
	var n: int = 0
	while rc.calls == 0 and n < 80:
		at.x += 4.0
		left -= 4.0
		rc.tick(StoryTravel.TICK_S, at, "d1_stakeout", left, true)
		n += 1
	_check(rc.calls == 1 and absf(float(n) * StoryTravel.TICK_S - RideCalls.RIDE_S) <= 0.5, "after %.1f s toward the marker the phone rings" % (n * StoryTravel.TICK_S))
	sr.roam.set_meta(&"mayhem_off", true)
	for i: int in 40:
		rc.tick(StoryTravel.TICK_S, at, "d1_stakeout", left, true)
	_check(rc.said == 1 and not rc.current.is_empty(), "behind the photo camera the call waits")
	sr.roam.remove_meta(&"mayhem_off")
	_check(rc.last_id == "phuc_fame" and sr.toast_panel.visible and sr.toast_typer.body == String(RideCalls.CALLS[0]["lines"][0][1]), "Phúc, typed in the toast (%s)" % sr.toast_label.text)
	rc.tick(StoryTravel.TICK_S, at, "d1_stakeout", left, true)
	_check(rc.said == 1 and (sr.get("_toasts") as Array).is_empty(), "the next line waits its turn, not in the queue")
	sr.set("_toast_t", 0.0)
	sr.toast_panel.visible = false
	sr.phone.open()
	rc.tick(StoryTravel.TICK_S, at, "d1_stakeout", left, true)
	_check(rc.said == 1 and not rc.current.is_empty() and (sr.get("_toasts") as Array).is_empty(), "the phone is open: the call waits")
	sr.phone.close()
	rc.tick(StoryTravel.TICK_S, at, "d1_stakeout", left, true)
	_check(rc.said == 2 and sr.toast_label.text.begins_with("Tèo: ") and sr.toast_typer.body == String(RideCalls.CALLS[0]["lines"][1][1]), "then the hero answers")
	# a mission HUD: the call is over, nothing queued
	var holder := Node.new()
	fr.add_child(holder)
	HudSlots.hold(holder)
	sr.set("_toast_t", 0.0)
	sr.toast_panel.visible = false
	rc.tick(StoryTravel.TICK_S, at, "d1_stakeout", left, true)
	_check(rc.current.is_empty() and rc.said == 2 and (sr.get("_toasts") as Array).is_empty(), "a mission HUD ends the call")
	HudSlots.drop(holder)
	holder.free()
	for i: int in 80:
		at.x += 4.0
		left -= 4.0
		rc.tick(StoryTravel.TICK_S, at, "d1_stakeout", left, true)
	_check(rc.calls == 1, "one call per beat")
	_check((sd.get("flags") as Dictionary).get(RideCalls.FLAG, []) == ["phuc_fame"] and String(RideCalls.pick(1, {}, rc.heard()).get("id", "")) == "mom_eat", "heard once, kept in the save's flags: the next one is Mẹ")
	var d: Dictionary = sd.call("to_dict")
	sd.call("from_dict", d)
	_check(rc.heard() == ["phuc_fame"], "and it survives the save")
	await _frames(5)


func _part_f() -> void:
	print("-- F. the tip toast")
	_story_at(4, "d4_canteen")
	sr.phone.open()
	await _frames(100)
	_check(_tips() == 0 and bool(tv.skip_state()["ok"]), "the xe ôm can come, but no tip under the open phone")
	sr.phone.close()
	await _frames(100)
	_check(_tips() == 1 and (sr.toast_label.text == StoryTravel.T_TIP or sr._toasts.any(func(q: Array) -> bool: return String(q[0]) == StoryTravel.T_TIP)),
		"the phone closed: the tip shows once (%d)" % _tips())
	await _frames(150)
	_check(_tips() == 1, "and not again for the same marker")
	await _reopen()
	await _frames(100)
	_check(_tips() == 2, "the world rebuilt: a second time (%d)" % _tips())
	await _reopen()
	await _frames(100)
	_check(_tips() == StoryTravel.TIP_MAX, "rebuilt again: never a third time in this save (%d)" % _tips())
	_check((str_to_var(var_to_str(sd.call("to_dict"))) as Dictionary)["flags"].get(StoryTravel.TIP_FLAG) == 2, "the count survives a save round trip")


# ---------------------------------------------------------------------------
# D. the save migration
# ---------------------------------------------------------------------------
func _zones_at(step: String) -> String:
	var keys: Array = TravelZones.story_zones(step).keys()
	keys.sort()
	return ",".join(PackedStringArray(keys))


func _part_d() -> void:
	print("-- D. the save migration")
	_check(TravelZones.known({}, "be6") and not TravelZones.known({}, "campus") and not TravelZones.known({}, ""), "home is known, the rest is not")
	_check(TravelZones.known({"rode_canal": true}, "canal") and not TravelZones.known({"rode_canal": true}, "campus"), "a ridden zone is known by its flag")
	_check(_zones_at("d0_wake") == "" and _zones_at("d0_race") == "", "Day 0 before the race: the story has been nowhere")
	_check(_zones_at("d0_exam") == "campus", "after the Day 0 race: the campus")
	_check(_zones_at("d1_stakeout") == "campus" and _zones_at("d2_chase") == "campus", "Day 1 and the start of Day 2: the campus only")
	_check(_zones_at("d2_bridge") == "campus,canal" and _zones_at("d3_sneak") == "campus,canal", "from the Day 2 race on: the canal too")
	_check(_zones_at("no_such_beat") == "", "an unknown step gives no zone")
	var missing: Array[String] = []
	for id: String in StoryMissions.BEATS.keys():
		for key: String in ["anchor", "return"]:
			var a: String = String((StoryMissions.BEATS[id] as Dictionary).get(key, ""))
			if a != "" and TravelZones.anchor_zone(a) == "":
				missing.append(a)
	_check(missing.is_empty(), "every marker anchor of the story has a zone %s" % str(missing))
	# through the director: an old save (no zone flags) is known by its step, and loading does not rewrite it
	sd.call("new_story", {"female": false, "name": "Tèo", "variant": 0, "hair_style": "short", "hair_color": 0, "skin": 1})
	sd.set("day", 3)
	sd.call("_enter", "d3_sneak")
	_check(bool(sd.call("save_game", TMP)), "an old save written (Day 3, no zone flags)")
	var before: String = var_to_str(sd.call("to_dict"))
	sd.call("reset_state")
	_check(bool(sd.call("load_game", TMP)), "loaded")
	var fl: Dictionary = sd.get("flags")
	var step: String = String(sd.get("step"))
	_check(step == "d3_sneak" and TravelZones.known(fl, "campus", step) and TravelZones.known(fl, "canal", step), "the Day 3 save knows the campus and the canal")
	_check(var_to_str(sd.call("to_dict")) == before and not fl.has("rode_campus"), "loading changes nothing in the save data")
	sd.call("new_story", {"female": false, "name": "Tèo", "variant": 0, "hair_style": "short", "hair_color": 0, "skin": 1})
	sd.call("save_game", TMP)
	sd.call("reset_state")
	sd.call("load_game", TMP)
	fl = sd.get("flags")
	step = String(sd.get("step"))
	_check(not TravelZones.known(fl, "campus", step) and not TravelZones.known(fl, "canal", step), "a fresh Day 0 save knows no zone")
	(fl as Dictionary)["rode_campus"] = true
	sd.call("save_game", TMP)
	sd.call("reset_state")
	sd.call("load_game", TMP)
	_check(TravelZones.known(sd.get("flags"), "campus", String(sd.get("step"))), "a zone ridden to is kept by the save")


func _end() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP))
	if fails.is_empty():
		print("SUCCESS: test_story_travel")
	else:
		print("FAIL: %d checks" % fails.size())
		for f: String in fails:
			print("  - ", f)
	quit(0 if fails.is_empty() else 1)
