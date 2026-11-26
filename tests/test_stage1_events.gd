# File: res://tests/test_stage1_events.gd
# Headless test of the Wave 2 Stage 1 set pieces (plan 2026-10-29-w2-early.md Task 2; RoadSetPieces): the real-route
# Main scene, the bike moved along the route by the test (no autopilot):
#   A layout: bus < flood < jam on the route, the flood 180 m with 4 ranks of stalled bikes each leaving a gap of at
#     least stall_gap(), the jam ranks leave the kerb squeeze and an inner gap, the warning sign;
#   B bus: blinkers flash before it moves (telegraph >= 1.2 s at 20 m/s), it pulls into the lane at bus_trigger_m() with a
#     preview cut, it is a slipstream vehicle while it drives, then back to the kerb;
#   C flood: a preview cut before the water; in it the speed is pulled down to flood_cap(), spray from the bike, a splash
#     burst on entry, the deep kerb pocket caps lower and splashes again; out of the water the spray stops;
#   D the stage music slot stays stage1_race through the events;
#   E Dễ: more time (REV.stage_time), wider gaps, a gentler water cap, the bus pulls out earlier;
#   G Wave 8 legs (spec 8.1): three legs split at the bridge gate and at the D2B gate; RaceLegs' deadlines add up to the
#     stage clock; passing a split gate starts the next leg; a time-out restarts the leg in under 2 s (the bike standing
#     at the gate, the race clock back to the leg's start, its gates re-armed); in the story the third time-out lets the
#     player through untimed (rank C), outside it the third is ABSENT;
#   H Wave 8 the real bike (spec 8.1): the owner profile with nitro, the untimed warm-up (KHỞI ĐỘNG, the parked bus at
#     the right kerb, one slow oncoming bike), the armed near-miss clusters (hidden until the player comes, then on the
#     road), the medals and the first Vàng (300 Cóc Vàng once, the jacket "Tay lái lụa" worn by the rider; Progress on a
#     temp file).
# Run:  godot --headless --path . --script tests/test_stage1_events.gd
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")

var stage: Node3D
var bike: CharacterBody3D
var road: Node3D
var ev: Node
var sp: Node
## class_name scripts that use the GameFX autoload by name are loaded at run time (after the autoload nodes exist).
var RSP: GDScript
var REV: GDScript
var curve: Curve3D
var fails: Array[String] = []
var frames: int = 0
var phase: int = 0
var off: float = 0.0
var lat: float = 2.0
var mark: Dictionary = {}
var hud: Node
var t_restart: int = 0


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)
		print("  ✗ ", msg)


func _initialize() -> void:
	print("--- TEST STAGE 1 SET PIECES (bus cut-in, flooded street, traffic jam) ---")
	Engine.max_fps = 60
	Difficulty.set_easy(false)
	for pair: Array in [["StageManager", "res://scripts/StageManager.gd"], ["GameFX", "res://scripts/GameFX.gd"]]:
		if not root.has_node(pair[0]):
			var s: Script = load(pair[1])
			var n: Node = s.new()
			n.name = pair[0]
			root.add_child(n)
	RSP = load("res://scripts/RoadSetPieces.gd")
	REV = load("res://scripts/RoadEvents.gd")



## Built on the first frame, after the autoloads' _ready (GameFX loads the owner's difficulty after _initialize).
func _build() -> void:
	Difficulty.set_easy(false)
	stage = (load("res://scenes/Main.tscn") as PackedScene).instantiate()
	root.add_child(stage)
	bike = stage.get_node("PlayerBike")
	road = stage.get_node("RoadSystem")


## Puts the bike on the route at (off, lat) facing along it, with a speed (the bike's own physics then runs one frame).
func _put(o: float, l: float, speed: float) -> void:
	var xf: Transform3D = curve.sample_baked_with_rotation(clampf(o, 0.0, curve.get_baked_length() - 0.1))
	bike.global_transform = Transform3D(xf.basis, xf.origin + xf.basis.x * l + Vector3(0.0, 0.3, 0.0))
	bike.velocity = Vector3.ZERO
	bike.set("current_speed_ms", speed)


func _music_slot() -> String:
	var fx: Node = root.get_node_or_null("GameFX")
	var md: Node = fx.get("music") if fx else null
	return String(md.get("slot")) if md else ""


func _process(_d: float) -> bool:
	frames += 1
	if frames > 60 * 120:
		_check(false, "timeout in phase %d" % phase)
		return _end()
	if stage == null:
		_build()
		return false
	match phase:
		0:
			if frames < 4:
				return false
			curve = (road.get_node("RoadTrack/RoadPath") as Path3D).curve
			ev = road.get("road_events")
			sp = ev.get("set_pieces") if ev else null
			_check(sp != null, "RoadEvents built the set pieces")
			if sp == null:
				return _end()
			for a: String in ["gas", "brake", "steer_left", "steer_right", "drift"]:
				Input.action_release(a)
			_real_bike()
			_layout()
			off = sp.bus_at - 130.0
			lat = 1.8
			phase = 1
		1:   # B: the bus
			off += 20.0 / 60.0
			_put(off, lat, 20.0)
			if sp.bus_state == "blink" and not mark.has("blink_at"):
				mark["blink_at"] = off
			if sp.bus_state == "blink" and sp._blinkers[0].visible:
				mark["blink_seen"] = true
			if sp.bus_state == "pull" and not mark.has("pull_at"):
				mark["pull_at"] = off
				mark["lat0"] = sp.bus_lat
				_check(sp.cuts == 1, "a preview cut on the bus as it pulls out (cuts %d)" % sp.cuts)
				var d: CameraDirector = CameraDirector.live()
				_check(d == null or d.cutting() or d.cuts >= 1, "the camera director ran the cut")
			if sp.bus_state == "drive" and not mark.has("drive"):
				mark["drive"] = true
				_check(sp.bus.is_in_group("slipstream_vehicle"), "the bus is a slipstream vehicle while it drives")
				_check(sp.bus_lat < float(mark.get("lat0", 99.0)) - 1.2 and sp.bus_lat < 0.5, "the bus moved across the right lane (%.1f -> %.1f m)" % [float(mark.get("lat0", 0.0)), sp.bus_lat])
				off = sp.bus_s - 25.0   # follow it a bit (slipstream distance)
			if mark.has("drive"):
				off = sp.bus_s - 25.0
				lat = sp.bus_lat
			if sp.bus_state == "done" or frames > 60 * 40:
				_check(sp.bus_state == "done", "the bus went back to the kerb (%s)" % sp.bus_state)
				var tsp: Node = stage.get_node_or_null("TrafficSpawner")
				_check(tsp != null and int(tsp.get("armed_started")) >= 2, "the 1 300 m cluster was sent out as the bike came (%d started)" % (int(tsp.get("armed_started")) if tsp else -1))
				var tele_m: float = float(mark.get("pull_at", 0.0)) - float(mark.get("blink_at", 0.0))
				_check(mark.has("blink_seen") and tele_m / 20.0 >= 1.2, "blinkers flash %.1f s before it moves (>= 1.2 s at 20 m/s)" % (tele_m / 20.0))
				_check(absf((sp.bus_at - float(mark.get("pull_at", 0.0))) - RSP.bus_trigger_m()) < 1.0, "it pulls out %.0f m ahead (Thường %.0f)" % [sp.bus_at - float(mark.get("pull_at", 0.0)), RSP.bus_trigger_m()])
				off = sp.flood_from - 140.0
				lat = float(sp.ranks[0]["gap"])
				mark["cuts_before_flood"] = sp.cuts
				phase = 2
				frames = 0
		2:   # C: the flood, through the first gap
			if RadialWheel.scale_owner == null:
				Engine.time_scale = 1.0
			var v: float = 22.0 if off < sp.flood_from else float(bike.get("current_speed_ms"))
			off += maxf(v, 4.0) / 60.0
			_put(off, lat, v)
			if off > sp.flood_from - 1.0 and not mark.has("cut_flood"):
				mark["cut_flood"] = true
				_check(sp.cuts == int(mark["cuts_before_flood"]) + 1, "a preview cut before the water (cuts %d)" % sp.cuts)
				_check(_music_slot() == "stage1_race", "the stage music keeps playing (%s)" % _music_slot())
			if off > sp.flood_from + 25.0 and not mark.has("in_water"):
				mark["in_water"] = true
				_check(sp.in_flood and not sp.deep, "in the water, in the shallow middle")
				_check(float(bike.get("speed_cap")) <= sp.flood_cap(false) + 0.6, "the bike's own speed cap holds the water speed (%.1f)" % float(bike.get("speed_cap")))
				_check(float(bike.get("current_speed_ms")) <= sp.flood_cap(false) + 0.6, "the water pulls the speed down to the cap (%.1f <= %.1f m/s)" % [float(bike.get("current_speed_ms")), sp.flood_cap(false)])
				_check(sp.spray.emitting and sp.flood_entries == 1, "spray behind the bike, one entry splash")
				var hw: float = float(road.call("half_width_at", off))
				lat = hw - 0.6   # into the deep kerb pocket
			if off > sp.flood_from + 28.0 and not mark.has("deep"):
				if sp.deep:
					mark["deep"] = true
					_check(sp.deep_splashes >= 1, "the deep pocket splashes")
					_check(sp.flood_cap(true) < sp.flood_cap(false) - 2.0, "the deep pocket caps lower (%.1f < %.1f)" % [sp.flood_cap(true), sp.flood_cap(false)])
					lat = float(sp.ranks[1]["gap"])
			if off > sp.flood_to + 12.0:
				_check(mark.has("deep"), "reached a deep pocket")
				_check(not sp.in_flood and not sp.spray.emitting, "out of the water: no spray")
				phase = 3
		3:   # F: review round: traffic keeps out of the set pieces, one crash per body per 1.5 s, the score on the base clock
			var spawner: Node = stage.get_node_or_null("TrafficSpawner")
			var inside: int = 0
			var ranges: Array = sp.blocked_ranges()
			for a: Variant in (spawner.get("active_buses") as Array) if spawner else []:
				var prog: float = float((a.follower as PathFollow3D).progress)
				for r: Vector2 in ranges:
					if prog > r.x + 0.5 and prog < r.y - 0.5:
						inside += 1
			_check(spawner != null and ranges.size() >= 2 and inside == 0, "no traffic follower inside the jam / flood / bus spans (%d inside)" % inside)
			_check(RSP.bus_speed() >= 11.0, "the cut-in bus rolls at %.1f m/s (overtake or draft)" % RSP.bus_speed())
			var crashes: Array[int] = [0]
			bike.crash_occurred.connect(func() -> void: crashes[0] += 1)
			var car: Node = get_nodes_in_group("jam_car")[0]
			for k: int in 5:
				bike.set("current_speed_ms", 15.0)
				bike.call("_on_obstacle_hit", car)
			_check(crashes[0] == 1, "scraping one car five times in a row counts one crash (%d)" % crashes[0])
			_check(is_inf(float(bike.get("speed_cap"))), "the water cap is off out of the flood")
			phase = 4
		4:   # E: Dễ
			Difficulty.set_easy(true)
			var st: float = float((road.get_script() as Script).get_script_constant_map()["STAGE_TIME"])
			_check(is_equal_approx(REV.stage_time(st), st * 1.15), "Dễ: %.0f s on the clock (x1.15 of %.0f s)" % [REV.stage_time(st), st])
			_check(RSP.stall_gap() > 2.4 and RSP.jam_squeeze() > 1.8 and RSP.water_k() > 0.6 and RSP.bus_trigger_m() > 50.0,
				"Dễ: wider gaps, a gentler cap, the bus earlier")
			Difficulty.set_easy(false)
			_check(is_equal_approx(REV.stage_time(st), st * 0.98), "Thường: %.0f s on the clock (x0.98 of %.0f s)" % [REV.stage_time(st), st])
			_legs_static()
			_medals()
			hud = stage.get_node("HUD")
			_check(hud.leg_tally.has(0), "the end of the warm-up records what leg 1 starts with")
			# the set-piece phases rode past the bridge gate: a fresh clock, the gates from the bridge on armed again
			hud.legs = RaceLegs.new(hud.stage_duration_sec)
			for i: int in ev.checkpoints.size():
				ev.checkpoints[i]["done"] = i < int(REV.get_script_constant_map()["SPLIT_GATES"][0])
			off = ev.leg_end(0) - 30.0
			lat = 2.0
			phase = 5
		5:   # G: ride over the bridge gate: leg 2 begins
			off += 20.0 / 60.0
			_put(off, lat, 20.0)
			if off > ev.leg_end(0) + 3.0:
				_check(hud.legs.leg == 1 and hud.elapsed_sec - hud.legs.entry[1] >= 0.0 and hud.elapsed_sec - hud.legs.entry[1] < 3.0, "over the bridge gate: leg 2 starts at %.1f s (leg %d, clock %.1f s)" % [hud.legs.entry[1], hud.legs.leg, hud.elapsed_sec])
				_check(String(hud.clock_label.text).contains("CHẶNG 2/3"), "the clock shows the leg (%s)" % hud.clock_label.text)
				ev.checkpoints[2]["done"] = true   # pretend the NVT gate was passed: the restart re-arms it
				mark["entry1"] = hud.legs.entry[1]
				mark["tally1"] = (hud.leg_tally[1] as Array).duplicate()
				_check((mark["tally1"] as Array).size() == 5, "the bridge gate records what leg 2 starts with %s" % str(mark["tally1"]))
				# what the failed try earns does not count: near misses, crashes, drift boosts, the longest chain, the nitro charge
				hud.near_miss_count += 5
				hud.crashes += 2
				hud.drift_boosts += 1
				bike.set("longest_near_miss_chain", int(mark["tally1"][3]) + 7)
				bike.set("drift_charge", 80.0)
				hud.elapsed_sec = hud.legs.deadline() + 0.01
				t_restart = frames
				phase = 6
		6:   # G: the time-out restarts leg 2
			if hud.restarting and not mark.has("fading"):
				mark["fading"] = true
				_check(absf(float(bike.get("current_speed_ms"))) < 0.5, "the time-out stops the bike (%.1f m/s)" % float(bike.get("current_speed_ms")))
				ev.emit_signal("leg_reached", 2)   # a gate crossed in the fade does not move the leg on
				_check(hud.legs.leg == 1, "a gate during the restart is ignored (leg %d)" % (hud.legs.leg + 1))
			if hud.restarting or hud.leg_restarts == 0:
				return false
			if not mark.has("restart_done"):
				mark["restart_done"] = true
				var secs: float = float(frames - t_restart) / 60.0
				_check(hud.leg_restarts == 1 and hud.legs.leg == 1 and hud.legs.fails[1] == 1, "the time-out restarted leg 2 (restarts %d)" % hud.leg_restarts)
				_check(secs < 2.0, "the restart took %.2f s (< 2 s)" % secs)
				_check(hud.call("_tally") == mark["tally1"], "the restart puts near misses, crashes, drift boosts, the longest chain and the charge back to the leg's start (%s)" % str(hud.call("_tally")))
				_check(hud.elapsed_sec - float(mark["entry1"]) < 0.8, "the race clock went back to the leg's start (%.1f -> %.1f s)" % [float(mark["entry1"]), hud.elapsed_sec])
				var bo: float = float(road.call("offset_at", bike.global_position)) if road.has_method("offset_at") else ev.leg_start(1)
				var gate_p: Vector3 = curve.sample_baked(ev.leg_start(1))
				_check(Vector2(bike.global_position.x - gate_p.x, bike.global_position.z - gate_p.z).length() < 4.0, "the bike stands at the bridge gate (%.1f m off, offset %.0f)" % [Vector2(bike.global_position.x - gate_p.x, bike.global_position.z - gate_p.z).length(), bo])
				_check(not bool(bike.get("is_controls_locked")) and float(bike.get("current_speed_ms")) < 3.0, "the bike rides again from a standstill")
				_check(not bool(ev.checkpoints[2]["done"]), "the leg's gates are re-armed")
				_check(not hud.leg_fade.visible, "the fade is gone")
				# the second time-out restarts again, the third (outside the story) is ABSENT
				hud.elapsed_sec = hud.legs.deadline() + 0.01
				return false
			if hud.leg_restarts == 2 and not mark.has("third"):
				mark["third"] = true
				hud.elapsed_sec = hud.legs.deadline() + 0.01
				return false
			if mark.has("third") and frames > t_restart + 600 or hud.is_game_ended:
				_check(hud.is_game_ended and hud.leg_restarts == 2 and String(StageShell.last.get("result", "")) == "fail" and String(StageShell.last.get("detail", "")) == "absent", "outside the story the third time-out on one leg is ABSENT")
				return _end()
	return false


## H: the owner's bike, the warm-up and its traffic, the armed clusters waiting.
func _real_bike() -> void:
	var h: Node = stage.get_node("HUD")
	_check(is_equal_approx(float(bike.get("max_speed_ms")), 33.3) and bool(bike.get("nitro_enabled")) and (bike.get("steer_curve") as PackedVector2Array).size() == 5,
		"Màn 1 rides the owner's bike: 33.3 m/s, the nitro, the steering curve")
	_check(bool(h.get("warmup")) and String(h.clock_label.text).contains("KHỞI ĐỘNG") and is_zero_approx(float(h.get("elapsed_sec"))), "the warm-up: no clock yet (%s)" % h.clock_label.text)
	_check(String(h.notice_label.text) == "[W] GA", "the first warm-up prompt: [W] GA (%s)" % h.notice_label.text)
	var tsp: Node = stage.get_node_or_null("TrafficSpawner")
	var bus_ok: bool = false
	var waiting: int = 0
	for a: Variant in (tsp.get("active_buses") as Array) if tsp else []:
		if bool(a.parked):
			var lat: float = float(a.follower.h_offset)
			bus_ok = absf(float(a.follower.progress) - 90.0) < 0.5 and lat > 0.5 and lat + 1.25 <= float(road.call("half_width_at", 90.0)) + 0.05
		if bool(a.waiting) and not (a.body as Node3D).visible:
			waiting += 1
	_check(bus_ok, "a bus parked at the right kerb at 90 m")
	_check(waiting == 9, "9 armed oncoming bikes wait out of sight (%d)" % waiting)


## H: the medals and the first Vàng.
func _medals() -> void:
	var h: Node = stage.get_node("HUD")
	var md: Dictionary = h.get("MEDALS") if h.get("MEDALS") != null else (h.get_script() as GDScript).get_script_constant_map()["MEDALS"]
	_check(String(md.get("S", "")) == "VÀNG" and String(md.get("A", "")) == "BẠC" and String(md.get("B", "")) == "ĐỒNG" and not md.has("C"), "medals: Vàng / Bạc / Đồng = S / A / B")
	var sm: Node = root.get_node_or_null("StageManager")
	var wallet0: int = int(sm.get("wallet")) if sm else 0
	Progress.reset_for_test()
	Progress.path = TmpUser.file("profile_stage1_gold.cfg")
	StoryChapters.unlocks_path = TmpUser.file("unlocks_stage1_gold.cfg")
	_check(not SideRewards.is_unlocked("jacket", "tay_lai_lua", 99), "'Tay lái lụa' is shut before the first Vàng (any S count)")
	var w0: int = Progress.wallet()
	h.call("_first_gold")
	_check(int(h.get("gold_paid")) == 300 and Progress.wallet() == w0 + 300, "the first Vàng pays 300 Cóc Vàng (%d)" % int(h.get("gold_paid")))
	_check(SideRewards.is_unlocked("jacket", "tay_lai_lua") and SideRewards.chosen("jacket") == "tay_lai_lua", "... and opens and wears the jacket 'Tay lái lụa' (the wardrobe)")
	var rows: Array = SideRewards.rows().filter(func(r: Array) -> bool: return r[1] == "jacket")
	var tl: Array = rows.filter(func(r: Array) -> bool: return r[2] == "tay_lai_lua")
	var dflt: Array = rows.filter(func(r: Array) -> bool: return r[2] == "mac_dinh")
	_check(tl.size() == 1 and bool(tl[0][3]) and String(tl[0][0]) == "Tay lái lụa (đang dùng)" and not String(dflt[0][0]).contains("đang dùng"), "Tủ đồ lists it as worn, the default not (%s / %s)" % [str(tl), str(dflt)])
	h.call("_first_gold")
	_check(int(h.get("gold_paid")) == 0 and Progress.wallet() == w0 + 300, "a second Vàng pays nothing more")
	var ro: Dictionary = bike.call("_rider_opts")
	_check(ro.get("shirt_color") == Color("#B0123F"), "the rider wears it")
	_check(SideRewards.choose("jacket", "mac_dinh") and not (bike.call("_rider_opts") as Dictionary).has("shirt_color"), "the Tủ đồ can go back to the default jacket")
	_check(SideRewards.is_unlocked("jacket", "tay_lai_lua"), "... and 'Tay lái lụa' stays open")
	StoryChapters.unlocks_path = StoryChapters.UNLOCKS_PATH
	Progress.reset_for_test()
	Progress.path = Progress.PATH
	_best_record(sm)
	if sm:
		sm.set("wallet", wallet0)
	TmpUser.cleanup()


## The best record keeps the better rank first, then the higher score: an old 900-point S (the old scale) is not replaced
## by a new 2 500-point B. In memory only (a test never writes the real progress file); put back afterwards.
func _best_record(sm: Node) -> void:
	if sm == null:
		return
	var sid: int = int((sm.get_script() as Script).get_script_constant_map()["StageID"]["STAGE_1_RACE"])
	var best: Dictionary = sm.get("best_stats")
	var keep: Dictionary = best.duplicate(true)
	var keep_run: Dictionary = (sm.get("run_stats") as Dictionary).duplicate(true)
	best[sid] = {"score": 900, "rank": "S", "wins": 1, "plays": 1}
	sm.call("report_stage_result", sid, {"result": "win", "score": 2500, "rank": "B", "detail": ""})
	var b: Dictionary = (sm.get("best_stats") as Dictionary)[sid]
	_check(String(b["rank"]) == "S" and int(b["score"]) == 900 and int(b["wins"]) == 2, "an old 900-point S stays the best over a new 2 500-point B (%s)" % str(b))
	sm.call("report_stage_result", sid, {"result": "win", "score": 4500, "rank": "S", "detail": ""})
	b = (sm.get("best_stats") as Dictionary)[sid]
	_check(String(b["rank"]) == "S" and int(b["score"]) == 4500, "a new S with more points replaces it (%s)" % str(b))
	sm.call("report_stage_result", sid, {"result": "win", "score": 5000, "rank": "A", "detail": ""})
	b = (sm.get("best_stats") as Dictionary)[sid]
	_check(String(b["rank"]) == "S" and int(b["score"]) == 4500, "an A with more points does not (%s)" % str(b))
	sm.set("best_stats", keep)
	sm.set("run_stats", keep_run)


## RaceLegs alone: the deadlines, the carry-over of saved time, the restart clock, the third time-out in and out of the story.
func _legs_static() -> void:
	var L := RaceLegs.new(200.0, [0.5, 0.3, 0.2] as Array[float])
	_check(L.count() == 3 and is_equal_approx(L.deadlines[0], 100.0) and is_equal_approx(L.deadlines[2], 200.0), "legs: deadlines 100 / 160 / 200 s")
	L.next_leg(80.0, 3.0, 1.0)
	_check(L.leg == 1 and is_equal_approx(L.time_left(90.0), 70.0) and is_equal_approx(L.times[0], 80.0), "a leg done 20 s early carries the time into the next")
	_check(L.on_timeout(true) == "restart" and is_equal_approx(L.restart_elapsed(), 80.0) and is_equal_approx(L.entry_bonus[1], 3.0), "a time-out restarts the leg at its own start")
	_check(L.on_timeout(true) == "restart" and L.on_timeout(true) == "pass_late" and L.untimed and is_inf(L.time_left(500.0)) and not L.timed_out(500.0), "story: the third time-out lets the player through, untimed")
	var M := RaceLegs.new(200.0)
	M.on_timeout(false)
	M.on_timeout(false)
	_check(M.on_timeout(false) == "absent" and M.restarts == 2, "outside the story the third time-out is absent")
	var wm: float = float((road.get_script() as Script).get_script_constant_map()["WARMUP_M"])
	_check(is_equal_approx(ev.leg_start(0), wm), "leg 1 restarts at the end of the warm-up (%.0f m)" % ev.leg_start(0))
	_check(ev.leg_count() == 3 and ev.leg_start(1) > ev.leg_end(0) and ev.leg_end(1) > ev.leg_start(1) and absf(ev.leg_end(0) - (float(road.route_marks.get("bridge_end", 795.0)) + 25.0)) < 0.5,
		"the legs split at the bridge gate (%.0f m) and at the D2B gate (%.0f m)" % [ev.leg_end(0), ev.leg_end(1)])


func _layout() -> void:
	var tl: float = curve.get_baked_length()
	_check(sp.bus_at > 300.0 and sp.bus_at < sp.jam_from and sp.jam_to < sp.flood_from and sp.flood_to < tl - 200.0,
		"bus %.0f < jam %.0f < flood %.0f on the %.0f m route" % [sp.bus_at, sp.jam_from, sp.flood_from, tl])
	_check(is_equal_approx(sp.flood_to - sp.flood_from, RSP.FLOOD_LEN), "the flood is 180 m")
	_check(sp.ranks.size() == 4, "4 ranks of stalled bikes")
	var bikes: Array = get_nodes_in_group("stalled_bike")
	_check(bikes.size() >= 16, "%d stalled bikes" % bikes.size())
	for r: Dictionary in sp.ranks:
		var o: float = float(r["offset"])
		var g: float = float(r["gap"])
		var nearest: float = 99.0
		for b: Node in bikes:
			var bo: float = curve.get_closest_offset((b as Node3D).global_position)
			if absf(bo - o) > 1.5:
				continue
			var xf: Transform3D = curve.sample_baked_with_rotation(bo)
			var bl: float = ((b as Node3D).global_position - xf.origin).dot(xf.basis.x)
			nearest = minf(nearest, absf(bl - g))
		_check(nearest * 2.0 - 0.7 >= RSP.stall_gap() - 0.05, "rank at %.0f: free gap %.2f m (>= %.2f)" % [o, nearest * 2.0 - 0.7, RSP.stall_gap()])
	var cars: Array = get_nodes_in_group("jam_car")
	_check(cars.size() >= 6, "%d stopped cars in the jam" % cars.size())
	for ri: int in RSP.JAM_RANKS:
		var o2: float = sp.jam_from + RSP.JAM_STEP * float(ri)
		var hw: float = float(road.call("half_width_at", o2))
		var lats: Array[float] = []
		for c: Node in cars:
			var co: float = curve.get_closest_offset((c as Node3D).global_position)
			if absf(co - o2) > 2.5:
				continue
			var xf2: Transform3D = curve.sample_baked_with_rotation(co)
			lats.append(((c as Node3D).global_position - xf2.origin).dot(xf2.basis.x))
		lats.sort()
		var squeeze: float = hw - (lats.back() + RSP.CAR_W * 0.5) if not lats.is_empty() else 99.0
		var best_gap: float = 0.0
		for i: int in range(1, lats.size()):
			best_gap = maxf(best_gap, lats[i] - lats[i - 1] - RSP.CAR_W)
		_check(squeeze >= RSP.jam_squeeze() - 0.05, "jam rank %d (half width %.1f m, %d cars): kerb squeeze %.2f m" % [ri, hw, lats.size(), squeeze])
		if int(RSP.JAM_GAP_AFTER[ri]) >= 0:
			_check(best_gap >= RSP.jam_gap() - 0.05, "jam rank %d: inner gap %.2f m" % [ri, best_gap])
		_check(lats.size() >= 2, "jam rank %d: %d cars across" % [ri, lats.size()])


func _end() -> bool:
	Difficulty.set_easy(false)
	Engine.time_scale = 1.0
	if fails.is_empty():
		print("✅ SUCCESS: STAGE 1 SET PIECES (bus cut-in with a preview cut, the flooded street, the jam, Dễ tuning)")
		quit(0)
	else:
		print("❌ FAILED: %d check(s)" % fails.size())
		quit(1)
	return true
