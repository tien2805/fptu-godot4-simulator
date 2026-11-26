# File: res://tests/test_bus_stops.gd
# Headless test of VèoBus (Wave 9 stream shops, spec 2026-11-17-waves-8-9-master-design.md section 12.3,
# scripts/shops/BusStops.gd) in KHÁM PHÁ CAMPUS (mayhem on, so the real WantedDirector runs), on TmpUser files:
#   - 33 stops (the bus_stop POIs plus the two landmarks not already a POI), unique ids and names;
#   - a stop is found by passing within 25 m ([done] stop, the hint); [E] "Đi VèoBus" only at a found stop, on foot and
#     on the bike; the panel lists the other found stops nearest first;
#   - the fare: a short wallet refuses and costs nothing; a ride costs 10 Cóc Vàng, shows the card, puts the player at
#     the other stop (FreeRoam.travel_to) with the bike parked beside it, gives the controls back, moves the clock on;
#   - rides start from the panel ([Enter] on a row): the panel closes and the controls stay off through the card and
#     the dismount (on foot and on the bike), an [E] under the card does nothing, the controls come back with the card;
#   - refused while a mission holds the HUD and at two stars; at one star a seen player is refused, an unseen one rides
#     and loses the star.
# Run:  bash tools/gdtest.sh tests/test_bus_stops.gd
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
	print("== test_bus_stops")
	for pair: Array in [["StageManager", "res://scripts/StageManager.gd"], ["GameFX", "res://scripts/GameFX.gd"],
			["StoryDirector", "res://scripts/story/StoryDirector.gd"]]:
		if not root.has_node(pair[0]):
			var n: Node = (load(pair[1]) as Script).new()
			n.name = pair[0]
			root.add_child(n)
	sm = root.get_node("StageManager")
	root.get_node("StoryDirector").set("save_path", TmpUser.file("bus_save.cfg"))
	StoryChapters.unlocks_path = TmpUser.file("bus_unlocks.cfg")
	Progress.path = TmpUser.file("bus_profile.cfg")
	Progress.reset_for_test()
	Perks.enabled = false
	fr = (load("res://scenes/FreeRoam.tscn") as PackedScene).instantiate()
	fr.set("crowd_enabled", false)
	root.add_child(fr)
	call_deferred("_run")


func _wait(ms: int) -> void:
	var t: int = Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < t:
		await process_frame


func _put(p: Vector3) -> void:
	var pl: ThirdPersonController = fr.get("player")
	pl.global_position = p + Vector3(0.0, 0.3, 0.0)
	pl.velocity = Vector3.ZERO


## Selects the panel row titled name.
func _select(host: ShopHost, name: String) -> bool:
	var ui: ShopUI = host.ui()
	for i: int in ui.rows.size():
		if String(ui.rows[i].get("title", "")) == name:
			ui.sel = i
			return true
	return false


func _run() -> void:
	for i: int in 6:
		await physics_frame
	var bus: BusStops = fr.get_node_or_null("ShopHost/BusStops") as BusStops
	if not _check(bus != null, "VèoBus runs under ShopHost"):
		_finish()
		return
	var md: MapData = fr.get("md")
	var st: Array[Dictionary] = BusStops.stops(md)
	var ids: Dictionary = {}
	var names: Dictionary = {}
	for s: Dictionary in st:
		ids[String(s["id"])] = true
		names[String(s["name"])] = true
	_check(st.size() == 33 and ids.size() == 33 and names.size() == 33, "33 stops with their own ids and names (%d)" % st.size())
	# two stops far apart, a third near the first
	var a: Dictionary = st[0]
	var b: Dictionary = st[0]
	var far: float = 0.0
	for s2: Dictionary in st:
		var d: float = (s2["pos"] as Vector2).distance_to(a["pos"])
		if d > far and d < 3000.0:
			far = d
			b = s2
	var ap: Vector2 = a["pos"]
	var bp: Vector2 = b["pos"]
	var at_a: Variant = fr.call("find_free_spot", Vector3(ap.x, 0.0, ap.y), 0.0, 8)
	_check(at_a is Vector3, "a free spot at %s" % a["name"])
	var pa: Vector3 = at_a if at_a is Vector3 else Vector3(ap.x, 0.0, ap.y)
	# discovery
	_put(pa)
	var lbl: String = String(Interact.best(pa, false, fr).get("label", ""))
	_check(lbl != BusStops.T_USE, "no \"Đi VèoBus\" before the stop is found (%s)" % lbl)
	await _wait(400)
	_check(BusStops.found(String(a["id"])) and Progress.count("stop") >= 1, "passing within 25 m finds %s" % a["name"])
	_check(String(Interact.best(pa, false, fr).get("label", "")) == BusStops.T_USE, "[E] Đi VèoBus at a found stop")
	_check(String(Interact.best(pa, true, fr).get("label", "")) == BusStops.T_USE, "and on the bike")
	_check(bus.discover_at(bp) == 1 and BusStops.found(String(b["id"])), "%s found too (%.0f m away)" % [b["name"], far])
	var ds: Array[Dictionary] = bus.destinations(String(a["id"]))
	var sorted: bool = true
	for i: int in ds.size() - 1:
		if float(ds[i]["dist"]) > float(ds[i + 1]["dist"]):
			sorted = false
	var has_b: bool = false
	for d2: Dictionary in ds:
		if String(d2["id"]) == String(b["id"]):
			has_b = true
	_check(ds.size() == Progress.count("stop") - 1 and has_b and sorted, "the panel lists the other found stops, nearest first (%d)" % ds.size())
	var host: ShopHost = fr.get_node("ShopHost") as ShopHost
	_check(bus.open_panel(String(a["id"])) and host.ui().is_open() and host.ui().rows.size() == ds.size(), "the VèoBus panel opens")
	host.ui().close()
	_check(BusStops.trip_minutes(100.0) == 4 and BusStops.trip_minutes(5000.0) == 10, "trip minutes: 4 at least, 500 m a minute")
	# the fare
	sm.set("wallet", 5)
	_check(bus.ride(String(a["id"]), String(b["id"])) == ShopUI.T_SHORT and Progress.wallet() == 5 and not bus.riding,
		"5 Cóc Vàng: refused, nothing spent")
	sm.set("wallet", 100)
	# the bike out (parked next to the player) so it travels too
	var bike: PlayerBike = fr.get("bike")
	fr.set("bike_parked", true)
	bike.global_position = pa + Vector3(2.0, 0.0, 0.0)
	bike.visible = true
	var clock0: int = int(fr.get("clock_offset_min"))
	var pl: ThirdPersonController = fr.get("player")
	_check(bus.open_panel(String(a["id"])) and _select(host, String(b["name"])), "the panel at %s, the row of %s" % [a["name"], b["name"]])
	var res: String = host.ui().run_action("enter")
	_check(res == "" and Progress.wallet() == 90 and bus.riding and bus.card.visible and not pl.controls_enabled and not host.ui().is_open(),
		"a ride from the panel: 10 Cóc Vàng, the panel closed, the card, the controls off (%s)" % res)
	var why_card: String = bus.refusal()
	bus.open_panel(String(a["id"]))
	_check(why_card == BusStops.T_MISSION and not host.ui().is_open(), "an [E] under the card opens nothing")
	await _wait(1500)
	_check(bus.riding and bus.travelled and not pl.controls_enabled, "after the arrival, still under the card: the controls stay off")
	_check(bus.last_card.begins_with("VèoBus: ") and bus.last_card.find(String(b["name"]).trim_prefix("Trạm ")) > 0, "the card: %s" % bus.last_card)
	await _wait(3000)
	var q: Vector3 = pl.global_position
	_check(Vector2(q.x, q.z).distance_to(bp) < 20.0, "the player is at %s (%.1f m)" % [b["name"], Vector2(q.x, q.z).distance_to(bp)])
	var bq: Vector3 = bike.global_position
	_check(bool(fr.get("bike_parked")) and Vector2(bq.x, bq.z).distance_to(Vector2(q.x, q.z)) < 9.0, "the bike is parked beside the player")
	_check(not bus.riding and not bus.card.visible and pl.controls_enabled, "the card goes and the controls come back")
	_check(int(fr.get("clock_offset_min")) - clock0 == BusStops.trip_minutes(far), "the clock moved on by %d minutes" % BusStops.trip_minutes(far))
	# refusals
	var holder := Node.new()
	root.add_child(holder)
	HudSlots.hold(holder)
	_check(bus.ride(String(b["id"]), String(a["id"])) == BusStops.T_MISSION and Progress.wallet() == 90, "a mission HUD: no bus, nothing spent")
	HudSlots.drop(holder)
	var wd: WantedDirector = fr.get("wanted")
	if _check(wd != null, "the wanted director runs (mayhem on)"):
		wd.stars = 2
		_check(bus.ride(String(b["id"]), String(a["id"])) == BusStops.T_STARS and Progress.wallet() == 90, "two stars: refused")
		wd.stars = 1
		wd.seen = true
		_check(bus.ride(String(b["id"]), String(a["id"])) == BusStops.T_SEEN and Progress.wallet() == 90, "one star, seen: refused")
		wd.seen = false
		# this one on the bike, from the panel
		bike.global_position = pl.global_position + Vector3(1.5, -0.3, 0.0)   # within MOUNT_RANGE
		fr.call("mount_bike")
		await _wait(200)
		wd.stars = 1
		wd.seen = false                       # the director looks again every tick: unseen, right before [E]
		var why_b: String = bus.refusal()
		var opened: bool = bus.open_panel(String(b["id"]))
		_check(bool(fr.get("mounted")) and opened and host.ui().is_open() and _select(host, String(a["name"])),
			"on the bike: the panel at %s (mounted %s, refusal \"%s\", open %s)" % [b["name"], fr.get("mounted"), why_b, host.ui().is_open()])
		_check(host.ui().run_action("enter") == "" and wd.stars == 0 and Progress.wallet() == 80,
			"one star, unseen: the ride goes and the star is lost")
		_check(bus.riding and not pl.controls_enabled and bike.is_controls_locked, "on the bike: the player and the bike locked under the card")
		await _wait(1500)
		_check(bus.riding and not bool(fr.get("mounted")) and not pl.controls_enabled, "dismounted at the stop, still locked under the card")
		await _wait(1500)
		_check(not bus.riding and pl.controls_enabled and not bike.is_controls_locked, "the card goes: the controls back, the bike unlocked")
	holder.queue_free()
	_finish()


func _finish() -> void:
	Perks.reset()
	if fr != null and is_instance_valid(fr):
		fr.queue_free()
	TmpUser.cleanup()
	if fails.is_empty():
		print("SUCCESS test_bus_stops")
		quit(0)
	else:
		print("FAIL test_bus_stops: %d" % fails.size())
		for f: String in fails:
			print("  - ", f)
		quit(1)
