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
	_check(tv.target == "d1_stakeout" and tv.target_dist > 3500.0, "the target is the Day 1 marker, %.0f m away" % tv.target_dist)
	_check(tv.beam_height() > 200.0 and beam.scale.x > 10.0, "from 5 km the beam is %.0f m tall and %.0f m wide" % [tv.beam_height(), beam.scale.x * 2.0 * StoryTravel.BEAM_R])
	_check(tv.route != null and tv.route.length > 5000.0 and tv.route.length < 6300.0, "a road route to the marker: %.0f m" % (tv.route.length if tv.route else 0.0))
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
	_check(tv.guide.lit >= 5 and tv.guide.lit_near >= RouteGuide.CHEV_NEAR - 0.1 and tv.guide.lit_far <= RouteGuide.CHEV_FAR + 0.1,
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
	tv.tick()
	_check(not tv.guide.active, "the guide is off once the beat runs")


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


func _end() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP))
	if fails.is_empty():
		print("SUCCESS: test_story_travel")
	else:
		print("FAIL: %d checks" % fails.size())
		for f: String in fails:
			print("  - ", f)
	quit(0 if fails.is_empty() else 1)
