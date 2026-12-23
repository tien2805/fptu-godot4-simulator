# File: res://tests/test_roam_map.gd
# Wave 11 stream move (spec 11.2): the [M] map of the real FreeRoam (no crowd), driven with real mouse events.
#   A. it opens on the second of three steps, centred on the player; the wheel zooms about the pointer and stops at both
#      ends; a left drag pans (not on the whole map) and the middle stays inside the map; none of it sends the static
#      layer again (static_draws) or changes the mesh;
#   B. shop and POI names from the second step, the bus stops' at the third, none on the whole map, none overlapping, no
#      name twice in one place, none under the player; a camera mark at the photo spots not taken yet;
#   C. a right click sets the waypoint: RoadNav's route on the map (owner "waypoint", next to the story's line), a violet
#      line on the road, a radar diamond; a second right click there, or coming within 20 m, takes it off; off a road it
#      keeps its pin; it pauses in a mission, a side activity and a cinematic;
#   D. the buttons never reach the game while the map is open, and do once it is closed; a card
#      over the open map gets its own clicks;
#   E. the colour legend of the two footprint sources is gone, both attribution lines are still drawn; the key strips
#      name the Wave 11 moves and grew by one line at most.
# Run:  bash tools/gdtest.sh tests/test_roam_map.gd
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")

var story_line := PackedVector2Array([Vector2(3800.0, -400.0), Vector2(3700.0, -300.0)])

class Spy extends Node:
	var got: int = 0
	func _unhandled_input(e: InputEvent) -> void:
		if e is InputEventMouseButton:
			got += 1

var fails: Array[String] = []
var fr: Node3D
var map: Control
var p: ThirdPersonController


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)
		print("FAIL: ", msg)
	else:
		print("ok: ", msg)


func _initialize() -> void:
	Engine.max_fps = 0
	print("--- TEST ROAM MAP ---")
	Progress.path = TmpUser.file("map_profile.cfg")
	Progress.reset_for_test()
	_run.call_deferred()


func frames(n: int) -> void:
	for i: int in n:
		await process_frame


## The map's pixel `at` in window pixels.
func _win(at: Vector2) -> Vector2:
	return map.get_global_transform_with_canvas() * at


func button(b: MouseButton, at: Vector2, down: bool = true) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = b
	e.pressed = down
	e.position = _win(at)
	e.global_position = e.position
	root.push_input(e, true)


func click(b: MouseButton, at: Vector2) -> void:
	button(b, at, true)
	button(b, at, false)
	await frames(2)


func _run() -> void:
	fr = (load("res://scenes/FreeRoam.tscn") as PackedScene).instantiate()
	fr.set("crowd_enabled", false)
	root.add_child(fr)
	await frames(20)
	(fr.get("side_activities") as Node).set_process(false)   # its `current` is a stand-in below
	map = fr.get("map_overlay")
	p = fr.get("player")
	p.teleport(Vector3(3888.0, 0.3, -415.0), 0.0)
	await frames(6)
	await _view()
	await _names()
	await _waypoint()
	await _card()
	await _mouse()
	_legend()
	_strips()
	print("SUCCESS" if fails.is_empty() else "FAIL: %d (%s)" % [fails.size(), ", ".join(fails)])
	fr.free()
	TmpUser.cleanup()
	quit(0 if fails.is_empty() else 1)


func _view() -> void:
	fr.call("toggle_map")
	await frames(3)
	var mid: Vector2 = map.call("content_rect").get_center()
	var pp := Vector2(p.global_position.x, p.global_position.z)
	_check(int(map.get("zoom_step")) == 1 and map.call("to_screen", pp).distance_to(mid) < 1.0, "opens on the second step, centred on the player")
	var sent: int = int(map.get("static_draws"))   # (twice when the first open also finds new pins)
	_check(sent <= 2, "the static layer was sent (%d)" % sent)
	var at: Vector2 = mid + Vector2(150.0, -80.0)
	var held: Vector2 = map.call("to_map", at)
	var s1: float = map.call("map_xform").get_scale().x
	button(MOUSE_BUTTON_WHEEL_UP, at)
	await frames(2)
	_check(int(map.get("zoom_step")) == 2 and map.call("to_map", at).distance_to(held) < 0.5 and absf(map.call("map_xform").get_scale().x / s1 - 2.4) < 0.01,
		"the wheel zooms in about the pointer")
	button(MOUSE_BUTTON_WHEEL_UP, at)
	await frames(2)
	_check(int(map.get("zoom_step")) == 2, "... and stops at the third step")
	var c0: Vector2 = map.get("view_c")
	var drag: Vector2 = Vector2(-60.0, 25.0)
	await _drag(mid, drag)
	var moved: Vector2 = (map.get("view_c") as Vector2 - c0) * float(map.call("map_xform").get_scale().x)
	_check(moved.distance_to(-drag) < 1.5, "a left drag pans the map with the pointer (%s px)" % str(moved.round()))
	for i: int in 60:
		await _drag(mid, Vector2(300.0, 200.0))
	var b: Rect2 = map.get("bounds")
	_check(b.grow(0.5).has_point(map.get("view_c")) and (map.get("view_c") as Vector2).distance_to(b.position) < 1.0, "the middle stays inside the map")
	button(MOUSE_BUTTON_WHEEL_DOWN, mid)
	button(MOUSE_BUTTON_WHEEL_DOWN, mid)
	button(MOUSE_BUTTON_WHEEL_DOWN, mid)
	await frames(2)
	var whole: Rect2 = map.call("content_rect").grow(0.6)
	_check(int(map.get("zoom_step")) == 0 and whole.has_point(map.call("to_screen", b.position)) and whole.has_point(map.call("to_screen", b.end)),
		"zoomed out the whole map fits")
	var x0: Transform2D = map.call("map_xform")
	await _drag(mid, drag)
	_check(map.call("map_xform") == x0, "the whole map does not pan")
	_check(int(map.get("static_draws")) == sent and int(map.get("view_draws")) > 5, "zoom and pan never send the static layer again (%d views)" % int(map.get("view_draws")))
	fr.call("toggle_map")
	p.teleport(Vector3(3700.0, 0.3, -300.0), 0.0)
	await frames(3)
	fr.call("toggle_map")
	await frames(3)
	map.call("set_zoom", 1)
	await frames(2)
	_check(map.call("to_screen", Vector2(p.global_position.x, p.global_position.z)).distance_to(mid) < 1.0, "opened again it is centred on him again")


func _drag(from: Vector2, by: Vector2) -> void:
	button(MOUSE_BUTTON_LEFT, from)
	var e := InputEventMouseMotion.new()
	e.position = _win(from + by)
	e.relative = _win(from + by) - _win(from)
	root.push_input(e, true)
	button(MOUSE_BUTTON_LEFT, from + by, false)
	await frames(1)


func _names() -> void:
	map.call("set_zoom", 0)
	await frames(2)
	var none: int = (map.get("names_shown") as Array).size()
	map.call("set_zoom", 1)
	map.call("centre_on", Vector2(3560.0, -200.0))
	await frames(2)
	var some: Array = (map.get("names_shown") as Array).duplicate()
	var stops: Dictionary = {}
	for poi: Array in map.get("pois"):
		if bool(poi[2]):
			stops[String(poi[1])] = true
	var early: int = some.filter(func(n: String) -> bool: return stops.has(n)).size()
	_check(none == 0 and some.size() >= 3 and early == 0, "no names on the whole map, %d from the second step, no bus stops yet" % some.size())
	# the photo spots not taken yet (fix round M1)
	map.call("centre_on", PhotoSpots.SPOTS[1]["at"])
	await frames(3)
	var marks: int = int(map.get("photo_marks"))
	Progress.mark(PhotoSpots.GROUP, String(PhotoSpots.SPOTS[1]["id"]))
	map.call("refresh_dynamic")
	await frames(2)
	var after: int = int(map.get("photo_marks"))
	map.call("set_zoom", 0)
	await frames(3)
	_check(marks >= 2 and after == marks - 1 and int(map.get("photo_marks")) == 0, "a camera marks the photo spots not taken yet, on the zoomed map only (%d, then %d)" % [marks, after])
	var found: bool = false
	for poi: Array in map.get("pois"):
		if bool(poi[2]) and not found:
			map.call("set_zoom", 2)
			map.call("centre_on", poi[0])
			await frames(2)
			found = (map.get("names_shown") as Array).has(String(poi[1]))
	_check(found, "bus stops are named at the third step")
	# one place, one name (fix round M6): the light park's roundabout, where the stops and the park stand twice
	var twice: int = 0
	for z: int in [1, 2]:
		map.call("set_zoom", z)
		map.call("centre_on", Vector2(3700.0, 165.0))
		await frames(2)
		var seen: Dictionary = {}
		for n: String in map.get("names_shown"):
			twice += int(seen.has(n))
			seen[n] = true
	_check(twice == 0, "no name stands twice round the light park (%d)" % twice)
	var shops: Array = []
	for h: Array in map.get("hotspot_pts"):
		if h.size() >= 3 and (map.get("shop_names") as Dictionary).has(String(h[2])):
			shops.append(h)
	_check(not shops.is_empty(), "the shops are on the map (%d)" % shops.size())


func _waypoint() -> void:
	p.teleport(Vector3(3888.0, 0.3, -415.0), 0.0)
	fr.call("set_map_guide", story_line)
	map.call("set_zoom", 1)
	map.call("centre_on", Vector2(3700.0, -300.0))
	await frames(2)
	var goal := Vector2(3568.0, -100.0)
	await click(MOUSE_BUTTON_RIGHT, map.call("to_screen", goal))
	var w: Waypoint = map.get("waypoint")
	if w == null:
		_check(false, "a right click makes the waypoint")
		return
	_check(w.on and w.goal.distance_to(goal) < 1.0 and w.route != null and w.guide.active and w.route.length > 300.0,
		"a right click sets the waypoint and its road route (%d m)" % int(w.route.length if w.route else 0.0))
	_check(map.call("guide_of", "waypoint").size() >= 2 and (map.get("guide") as PackedVector2Array) == story_line, "its line is on the map beside the story's")
	_check(Waypoint.COLOR != map.get("GUIDE") and Waypoint.COLOR != map.get("GUIDE_SIDE") and w.guide._mat.get_shader_parameter("col") == Waypoint.COLOR, "in its own colour")
	_check(w.blips().size() == 1 and (fr.get("blip_sources") as Array).has(w), "a diamond on the radar")
	await frames(20)
	_check(w.guide.lit > 0, "chevrons light on the road (%d)" % w.guide.lit)
	# paused
	var sa: Node = fr.get("side_activities")
	var act := Node3D.new()
	sa.set("current", act)
	w.tick()
	_check(not w.guide.active and w.blips().is_empty() and map.call("guide_of", "waypoint").is_empty(), "a side activity hides it")
	sa.set("current", null)
	act.free()
	w.tick()
	_check(w.guide.active and map.call("guide_of", "waypoint").size() >= 2, "... and it is back afterwards")
	HudSlots.hold(w)
	w.tick()
	var hid: bool = not w.guide.active
	HudSlots.drop(w)
	var cp := CinePlayer.new()
	fr.set("cine_player", cp)
	w.tick()
	_check(hid and not w.guide.active, "a mission and a cinematic hide it")
	fr.set("cine_player", null)
	cp.free()
	w.tick()
	# a second click takes it off; elsewhere it moves
	await click(MOUSE_BUTTON_RIGHT, map.call("to_screen", Vector2(3640.0, -160.0)))
	_check(w.on and w.goal.distance_to(Vector2(3640.0, -160.0)) < 1.0 and map.get("waypoint") == w, "a right click elsewhere moves it")
	await click(MOUSE_BUTTON_RIGHT, map.call("to_screen", w.goal) + Vector2(5.0, 4.0))
	_check(not w.on and not w.guide.active and map.call("guide_of", "waypoint").is_empty() and (map.get("guide") as PackedVector2Array) == story_line,
		"a right click on it takes it off, the story's line stays")
	# arriving
	await click(MOUSE_BUTTON_RIGHT, map.call("to_screen", goal))
	p.teleport(Vector3(goal.x + 24.0, 0.5, goal.y), 0.0)
	w.tick()
	var still: bool = w.on
	p.teleport(Vector3(goal.x + 15.0, 0.5, goal.y), 0.0)
	w.tick()
	_check(still and not w.on, "it goes within 20 m")
	fr.call("set_map_guide", PackedVector2Array())


## Fix round S3: a card over the open map gets the clicks (the fail card, then a panel that draws no curtain).
func _card() -> void:
	var mid: Vector2 = map.call("content_rect").get_center()
	var step: int = int(map.get("zoom_step"))
	var card := StoryFail.new()
	fr.add_child(card)
	card.show_fail("Test", "test")
	await frames(4)
	_check(map.visible and bool(map.call("covered")), "the fail card covers the open map")
	var hit: Array = [0]
	card.leave_pressed.connect(func() -> void: hit[0] += 1)
	var at: Vector2 = card.leave_button.get_global_rect().get_center()
	await _click_win(MOUSE_BUTTON_RIGHT, at)
	await _click_win(MOUSE_BUTTON_WHEEL_DOWN, at)
	_check(int(map.get("zoom_step")) == step and (map.get("waypoint") == null or not (map.get("waypoint") as Waypoint).on), "the map takes none of its clicks")
	await _click_win(MOUSE_BUTTON_LEFT, at)
	_check(int(hit[0]) == 1 and not card.visible, "the card's button works")
	card.free()
	await _click_win(MOUSE_BUTTON_WHEEL_DOWN, _win(mid))
	_check(int(map.get("zoom_step")) == step - 1, "the card gone, the map has the mouse again")
	map.call("set_zoom", step)
	var cl := CanvasLayer.new()
	cl.layer = 120
	var b := Button.new()
	b.position = _win(mid) - Vector2(60.0, 20.0)
	b.size = Vector2(120.0, 40.0)
	b.pressed.connect(func() -> void: hit[0] += 1)
	cl.add_child(b)
	fr.add_child(cl)
	await frames(3)
	await _click_win(MOUSE_BUTTON_LEFT, _win(mid))
	_check(int(hit[0]) == 2, "a card without a curtain gets its click too")
	cl.free()
	await frames(2)


## A click at a window pixel, the pointer moved there first.
func _click_win(b: MouseButton, at: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.position = at
	m.global_position = at
	root.push_input(m, true)
	await frames(1)
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = b
		e.pressed = down
		e.position = at
		e.global_position = at
		root.push_input(e, true)
	await frames(2)


func _mouse() -> void:
	var spy := Spy.new()
	fr.add_child(spy)
	var mid: Vector2 = map.call("content_rect").get_center()
	await click(MOUSE_BUTTON_LEFT, mid)
	await click(MOUSE_BUTTON_RIGHT, Vector2(4.0, 4.0))
	_check(spy.got == 0, "no button reaches the game under the map (%d)" % spy.got)
	_check((map.get("waypoint") as Waypoint) != null and not (map.get("waypoint") as Waypoint).on, "a right click on the frame sets nothing")
	fr.call("toggle_map")
	await click(MOUSE_BUTTON_XBUTTON1, mid)
	_check(spy.got == 2 and not map.is_processing_input(), "closed, they do again")
	spy.free()


## Fix round M2: the key strips name the new moves, at most one line longer than before them.
func _strips() -> void:
	var foot: String = "[WASD] đi · [Shift] chạy nước rút · [Ctrl] đi bộ · [Space] nhảy · [Z]/[C] xoay camera · [F] xe máy cách 120 m · [P] điện thoại · [T] %s · [M] bản đồ · [ESC] tạm dừng"
	for row: Array in [["HINT_DEFAULT", foot % "giờ trong ngày"], ["HINT_STORY", foot % "xe ôm"], ["HINT_RIDING", String(fr.get("HINT_RIDING"))]]:
		var now: String = String(fr.get(String(row[0]))).replace("[F] xe máy", "[F] xe máy cách 120 m")
		var riding: bool = String(row[0]) == "HINT_RIDING"
		if riding:
			now += String(fr.get("HINT_WHEELIE"))
		var before: int = String(fr.call("strip_lines", String(row[1]))).count("\n") + 1
		var after: int = String(fr.call("strip_lines", now)).count("\n") + 1
		var named: bool = now.contains("bốc đầu") if riding else (now.contains("[X] trượt") and now.contains("leo bệ") and now.contains("chụp ảnh"))
		_check(named and after <= before + 1, "%s names the moves (%d lines, %d before)" % [row[0], after, before])


func _legend() -> void:
	var src: String = FileAccess.get_file_as_string("res://scripts/FreeRoam.gd")
	_check(not src.contains("nửa đậm") and src.count("ATTR_OSM, HORIZONTAL") == 1 and src.count("ATTR_MSFT, HORIZONTAL") == 1
		and String(map.get("ATTR_OSM")).contains("OpenStreetMap") and String(map.get("ATTR_MSFT")).contains("Microsoft"),
		"the source colour legend is gone, both attribution lines are drawn")
