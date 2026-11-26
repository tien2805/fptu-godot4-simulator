# File: res://tests/test_world_free.gd
# Headless test of the open world outside the story (Wave 8 stream world, plan 2026-11-17-w8-world.md), on the real
# KHÁM PHÁ CAMPUS world (StoryDirector inactive):
#   T1  the phone in every mode (spec 2.3): FreeRoam builds a StoryPhone with mode "free"; only pages of order 5 to 8
#       show; [P] opens and closes it on foot, the roam HUD hides under it, mayhem is blocked; the number keys open the
#       page of that number; the "+N Cóc Vàng" toast (Payouts.Toast, TOP_RIGHT) shows a line queued by Progress.earn,
#       and waits while a mission holds the HUD.
#   T2  SideHost (spec 11.1): the side activities exist without a story (FreeRoam.side_activities, under SideHost), the
#       Day rule is off, night-only starts follow [T]; all nine start and finish with no story (the fallbacks: the toast
#       through flash_hint, never busy); the hint at a start; Interact yields to a side spot; the radar blips.
#   T3  the [M] map has one square pin per start with its one-word label and best rank (night-only ones dimmed by day)
#       and the legend row; the phone's "Việc phụ" page lists every start with "Chỉ đường"; a press draws the road route
#       (SideHost's RouteGuide, the map line), closes the phone; arriving takes the route off.
# Progress uses a TmpUser file (never the owner's profile).
# Run:  bash tools/gdtest.sh tests/test_world_free.gd
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")
const WATCHDOG_FRAMES: int = 6000

const STORY_LINE: PackedVector2Array = [Vector2(0.0, 0.0), Vector2(60.0, 0.0), Vector2(60.0, 40.0)]
var fails: Array[String] = []
var fr: Node3D
var sd: Node
var phase: int = 0
var frames: int = 0
var total: int = 0
var hold_owner: RefCounted = null
var sa: StorySideActivities = null
var side_i: int = 0
var done_ev: Array = []


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  FAIL ", msg)
	else:
		print("  ok   ", msg)
	return ok


func _initialize() -> void:
	print("== test_world_free")
	for pair: Array in [["StageManager", "res://scripts/StageManager.gd"], ["GameFX", "res://scripts/GameFX.gd"],
			["StoryDirector", "res://scripts/story/StoryDirector.gd"]]:
		if not root.has_node(pair[0]):
			var n: Node = (load(pair[1]) as Script).new()
			n.name = pair[0]
			root.add_child(n)
	sd = root.get_node("StoryDirector")
	sd.set("save_path", TmpUser.file("world_free_save.cfg"))
	sd.call("reset_state")
	StoryChapters.unlocks_path = TmpUser.file("world_free_unlocks.cfg")
	Progress.path = TmpUser.file("world_free_profile.cfg")
	Progress.reset_for_test()
	fr = (load("res://scenes/FreeRoam.tscn") as PackedScene).instantiate()
	fr.set("crowd_enabled", false)
	fr.set("mayhem_enabled", false)
	root.add_child(fr)


func _end() -> bool:
	if hold_owner != null:
		HudSlots.drop(hold_owner)
	if fr != null and is_instance_valid(fr):
		fr.queue_free()
	Progress.reset_for_test()
	Progress.path = Progress.PATH
	StoryChapters.unlocks_path = StoryChapters.UNLOCKS_PATH
	TmpUser.cleanup()
	if fails.is_empty():
		print("SUCCESS test_world_free")
		quit(0)
	else:
		print("FAIL test_world_free: %d failure(s)" % fails.size())
		quit(1)
	return true


func _next(p: int) -> void:
	phase = p
	frames = 0


func _key(code: Key) -> InputEventKey:
	var k := InputEventKey.new()
	k.physical_keycode = code
	k.pressed = true
	return k


func _process(_d: float) -> bool:
	frames += 1
	total += 1
	if total > WATCHDOG_FRAMES:
		_check(false, "watchdog in phase %d" % phase)
		return _end()
	match phase:
		0:
			if frames < 5:
				return false
			_check(fr.get_node_or_null("Reactions") is Reactions and fr.get_node_or_null("Collectibles") is Collectibles
				and fr.get_node_or_null("SideHost") is SideHost, "SideHost, Collectibles and Reactions attach in KHÁM PHÁ CAMPUS")
			_phone_part()
			Progress.earn(10, "thử")
			_next(1)
		1:
			if frames < 3:
				return false
			var t: Payouts.Toast = fr.get("coin_toast")
			_check(t != null and t.shown.has("+10 Cóc Vàng · thử") and t.visible, "the coin toast shows the earned line")
			hold_owner = RefCounted.new()
			HudSlots.hold(hold_owner)
			Progress.earn(5, "chờ")
			_next(2)
		2:
			var t2: Payouts.Toast = fr.get("coin_toast")
			if t2.visible and frames < 3000:
				return false   # the first line's SHOW_S
			if frames < 20:
				return false
			_check(not t2.shown.has("+5 Cóc Vàng · chờ"), "the coin toast waits while a mission holds the HUD")
			HudSlots.drop(hold_owner)
			hold_owner = null
			_next(3)
		3:
			var t3: Payouts.Toast = fr.get("coin_toast")
			if not t3.shown.has("+5 Cóc Vàng · chờ") and frames < 600:
				return false
			_check(t3.shown.has("+5 Cóc Vàng · chờ"), "... and shows once the hold ends")
			if not _side_setup():
				return _end()
			_next(10)
		10:
			if frames < 3:
				return false
			if side_i >= StorySideActivities.spots().size():
				_check(done_ev.size() == StorySideActivities.spots().size(), "all nine side activities finished with no story (%d)" % done_ev.size())
				_map_and_page_part()
				_next(20)
				return false
			_side_start(StorySideActivities.spots()[side_i])
			_next(11)
		11:
			if frames < 3:
				return false
			_side_finish(StorySideActivities.spots()[side_i])
			side_i += 1
			_next(10)
		20:
			if frames < 3:
				return false
			var host: SideHost = sa.get_parent() as SideHost
			var sp: Dictionary = StorySideActivities.spot(host.guiding())
			if sp.is_empty():
				_check(false, "a guide is up")
				return _end()
			(fr.get("player") as Node).call("teleport", (sp["at"] as Vector3) + Vector3(4.0, 0.5, 0.0), 0.0)
			_next(21)
		21:
			if frames < 3:
				return false
			var host2: SideHost = sa.get_parent() as SideHost
			host2.tick()
			var map2: Control = fr.get("map_overlay")
			_check(host2.guiding() == "" and not host2.guide.active and map2.call("guide_of", "side").is_empty(),
				"arriving takes the route off")
			_check((map2.get("guide") as PackedVector2Array) == STORY_LINE, "... and keeps the story's line (the other owner)")
			fr.call("set_map_guide", PackedVector2Array())
			return _end()
	return false


func _phone_part() -> void:
	var ph: StoryPhone = fr.get("phone")
	if not _check(ph != null and ph.mode == "free" and fr.get("story_roam") == null, "KHÁM PHÁ CAMPUS has a free phone"):
		return
	var orders: Array[int] = []
	for p: Dictionary in ph.visible_pages():
		orders.append(int(p["order"]))
	_check(not orders.is_empty() and orders.min() >= 5, "only the pages 5 to 8 show outside the story (%s)" % str(orders))
	_check(String(fr.call("_hint_text")).contains("[P] điện thoại"), "the key strip names [P]")
	fr.call("_unhandled_input", _key(KEY_P))
	_check(ph.is_open() and bool(fr.call("phone_open")), "[P] opens the phone")
	_check(bool(fr.call("mayhem_blocked")), "no weapons under the open phone")
	var vh: ViceHUD = fr.get("vice_hud")
	_check(vh == null or vh.suppressed, "the roam HUD hides under the phone")
	_check(String(fr.call("_hint_text")) == "", "the key strip hides under the phone")
	ph._input(_key(KEY_7))
	_check(ph.page == "wardrobe", "[7] opens Tủ đồ (%s)" % ph.page)
	ph._input(_key(KEY_1))
	_check(ph.page == "wardrobe", "[1] does nothing outside the story")
	ph._input(_key(KEY_P))
	_check(not ph.is_open() and (vh == null or not vh.suppressed), "[P] in the phone closes it and the HUD returns")
	fr.call("mount_bike")
	fr.call("_unhandled_input", _key(KEY_P))
	_check(not ph.is_open(), "no phone on the bike")
	fr.call("dismount_bike")


func _side_setup() -> bool:
	sa = fr.get("side_activities")
	if not _check(sa != null and sa.get_parent() is SideHost and sa.story == null, "KHÁM PHÁ CAMPUS has the side activities (SideHost)"):
		return false
	sa.auto_tick = false
	sa.activity_done.connect(func(id: String, res: Dictionary, _nb: bool) -> void: done_ev.append([id, res]))
	fr.call("set_time_of_day", "morning")
	sa.advance(1.0)
	_check(not sa.can_start("dua_cau") and sa.can_start("td_soi") and sa.can_start("giao_com"), "by day: no race, the day ones open (no Day rule)")
	fr.call("set_time_of_day", "night")
	sa.advance(1.0)
	_check(sa.can_start("dua_cau") and sa.markers.size() == StorySideActivities.spots().size(), "at night ([T]): every ring (%d)" % sa.markers.size())
	var sp: Dictionary = StorySideActivities.spot("td_soi")
	(fr.get("player") as Node).call("teleport", (sp["at"] as Vector3) + Vector3(2.0, 0.5, 0.0), 0.0)
	return true


func _side_start(sp: Dictionary) -> void:
	var id: String = String(sp["id"])
	if bool(fr.get("mounted")):
		fr.call("dismount_bike")
	(fr.get("player") as Node).call("teleport", (sp["at"] as Vector3) + Vector3(2.0, 0.5, 0.0), 0.0)
	sa.advance(1.0)
	_check(sa.near_id == id and sa.hint_text(id).begins_with("[E] "), "%s: the start is offered near it" % id)
	if id == "td_soi":
		_check(Interact.yields(fr), "Interact yields [E] to the side spot")
		var found: bool = false
		for b: Dictionary in (fr.get("vice_hud") as ViceHUD).radar.blips if fr.get("vice_hud") else []:
			found = found or String(b.get("label", "")) != ""
		fr.call("_update_vice_hud", true)
		for b2: Dictionary in (fr.get("vice_hud") as ViceHUD).radar.blips if fr.get("vice_hud") else []:
			found = found or String(b2.get("label", "")) == "Hạ gục"
		_check(found or fr.get("vice_hud") == null, "the open starts reach the radar")
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_E
	ev.pressed = true
	sa._unhandled_input(ev)
	_check(sa.current != null and sa.current_id == id and HudSlots.quiet(), "%s: [E] starts it with no story" % id)


func _side_finish(sp: Dictionary) -> void:
	var id: String = String(sp["id"])
	if sa.current == null:
		_check(false, "%s: not running" % id)
		return
	var n: int = done_ev.size()
	sa.current.emit_signal("finished", id, {"rank": "B", "time": 75.0})
	_check(done_ev.size() == n + 1 and sa.current == null and SideRecords.best(id).get("rank", "") == "B", "%s: finished and recorded" % id)
	_check(String(fr.get("_hint_flash")).begins_with("Xong ") or String(fr.get("_hint_flash")).contains("Cóc"), "%s: the result toast through flash_hint (%s)" % [id, String(fr.get("_hint_flash"))])


func _map_and_page_part() -> void:
	fr.call("set_time_of_day", "morning")
	var pins: Array = fr.call("side_map_pins")
	var by_label: Dictionary = {}
	var dims: int = 0
	for p: Array in pins:
		by_label[String(p[2]).split(" ")[0]] = true
		if bool(p[4]):
			dims += 1
	var nights: int = 0
	for sp: Dictionary in StorySideActivities.spots():
		if bool(sp["night"]):
			nights += 1
	_check(pins.size() == StorySideActivities.spots().size() and by_label.has("Đua") and by_label.has("Giao") and by_label.has("Võ")
		and by_label.has("Dẹp") and String(pins[0][2]) == "Đua B" and String(pins[0][3]) == "square", "one map pin per start, labelled, with the rank (%s)" % str(pins[0]))
	_check(dims == nights, "by day the night-only pins are dimmed (%d of %d)" % [dims, nights])
	fr.call("toggle_map")
	var map: Control = fr.get("map_overlay")
	var squares: int = pins.size()   # the side starts, plus W9 shops' street food, garages and VèoBus stops (squares too)
	var sh: Node = fr.get_node_or_null(^"ShopHost")
	if sh:
		squares += (sh.call("map_pins") as Array).size()
	var shown: int = 0
	for h: Array in map.get("hotspot_pts"):
		if h.size() >= 4 and String(h[3]) == "square":
			shown += 1
	_check(shown == squares, "the open map holds the pins (%d of %d, %d side starts)" % [shown, squares, pins.size()])
	map.call("_ensure_static")
	var lr: Array = map.get("pin_label_rects")
	var overlap: int = 0
	for i: int in lr.size():
		for j: int in i:
			if (lr[i] as Rect2).intersects(lr[j] as Rect2):
				overlap += 1
	_check(lr.size() + int(map.get("pin_labels_skipped")) == squares and overlap == 0 and lr.size() >= squares / 2,
		"no two pin labels overlap (%d drawn, %d left out)" % [lr.size(), int(map.get("pin_labels_skipped"))])
	fr.call("toggle_map")
	var ph: StoryPhone = fr.get("phone")
	fr.call("_unhandled_input", _key(KEY_P))
	ph._input(_key(KEY_5))
	_check(ph.page == "side", "[5] opens Việc phụ")
	var rows: int = 0
	var first: String = ""
	for c: Node in ph.list.get_children():
		if String(c.name).begins_with("Side_"):
			rows += 1
			if first == "":
				first = (c.get_child(0) as Label).text
	_check(rows == StorySideActivities.spots().size(), "one row per start (%d)" % rows)
	_check(first.begins_with("Đua · ") and first.contains(" · Hạng B · ") and first.ends_with("chỉ ban đêm") and not first.contains("…"),
		"the row reads like the spec (%s)" % first)
	var target_id: String = "giao_com"
	var btn: Button = ph.list.find_child("Guide_" + target_id, true, false) as Button
	_check(btn != null and btn.text == "Chỉ đường", "the row has Chỉ đường")
	(fr.get("player") as Node).call("teleport", Vector3(3893.0, 0.5, -424.0), 0.0)   # BE6: far from the start
	if btn != null:
		btn.emit_signal("pressed")
	var host: SideHost = sa.get_parent() as SideHost
	_check(not ph.is_open() and host.guiding() == target_id and host.guide.active and host.route != null and host.route.length > 500.0,
		"Chỉ đường closes the phone and draws the road route (%s m)" % (str(int(host.route.length)) if host.route else "-"))
	_check(not map.call("guide_of", "side").is_empty(), "the [M] map shows the route")
	fr.call("set_map_guide", STORY_LINE)   # StoryTravel's call, unchanged (owner "story")
	_check(map.call("guide_of", "side").size() >= 2 and (map.get("guide") as PackedVector2Array) == STORY_LINE,
		"a story line and a side line show on the map together")
	fr.call("set_map_guide", PackedVector2Array())
	_check(map.call("guide_of", "side").size() >= 2 and (map.get("guide") as PackedVector2Array).is_empty(),
		"clearing the story line keeps the side line")
	fr.call("set_map_guide", STORY_LINE)
