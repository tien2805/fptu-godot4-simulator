# File: res://tests/test_police_bikes.gd
# Headless test of the Phase W police motorbikes (spec W-D7, section 4): A (RoamTraffic) a police bike (white paint, police
# rider, siren) appears on a lane heading toward the player, rides at 12 m/s, dismounts within 15 m (police_arrived beside
# the bike, the bike stays halted, the rider leaves the seat), or within 60 m once it stops getting closer; civil traffic
# counts ignore police; shooting a riding police bike makes its rider dismount; release_police parks the riders.
# B (WantedDirector on the streets) w10-world2: 1 star one dân phòng scooter (40 km/h, no siren) whose rider gets off as a
# "dan_phong" officer; 3 stars 3 police bikes, the xe loa phường van (never gets off, names the offence) and the cô tổ
# trưởng, all under MAX_OFFICERS; each arrival becomes an officer on foot with its bike index, a second wave of 3 after
# 30 s at 3 stars, and without traffic the police arrive on foot.
# Busting is off (catch_enabled = false) in A and B. C (w10-world2, spec 10.2): with the player riding, the bikes leave
# their lanes within 20 m and chase him (police_state stays "ride", nobody gets off), and a bike within 6 m for 3 s
# blows the whistle and pulls him over: he gets off, then the bust as "police"; at 2 stars the two nearest pursuing
# bikes take the box-in slots (one ahead, one beside). S5 (review): a chasing bike stops in a stop zone and below a deck
# (no sight, no pull-over from below), a wall on its way holds it out of the catch and then it gives up, and a lane bike
# never leaves its lane into a wall. D: at 1 star the dân phòng pulls him over and he pays the 50 CV
# fine (the stars clear, no bust); with less than 50 CV the same catch is the bust.
# Counts physics frames (Engine.max_fps = 60).
# Run:  godot --headless --path . --script tests/test_police_bikes.gd
extends SceneTree

const World: Script = preload("res://tests/support/mayhem_world.gd")

var fails: Array[String] = []
var frames: int = 0
var phase: String = ""
var t0: int = 0
var started: bool = false
var arena: Node3D
var player: ThirdPersonController
var traffic: RoamTraffic
var arrivals: Array = []                 # [idx, at]
var idx_a: int = -1
var wanted: WantedDirector
var wroam: Node3D
var wc: WantedDirector
var rider_bike: Node3D
var min_d: float = INF
var pulled: Array[int] = []
var box_d: float = INF
var sm: Node
var fined_n: int = 0


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)
		print("  ✗ ", msg)


func _initialize() -> void:
	Engine.max_fps = 60
	CharacterBuilder.ps2 = true
	CharacterBuilder.toon = false
	CharacterBuilder.head_scale_default = 1.0
	print("--- TEST POLICE BIKES ---")
	physics_frame.connect(_on_physics)


func _next(p: String) -> void:
	phase = p
	t0 = frames


func _on_physics() -> void:
	frames += 1
	if not started:
		started = true
		arena = Node3D.new()
		root.add_child(arena)
		World.floor_box(arena, 600.0)
		player = World.player(arena, Vector3(0.0, 0.0, 12.0), 0.0)
		traffic = World.traffic(arena, player, 0.0)
		for i: int in 2:
			var c: RoamTraffic.Vehicle = traffic.vehicles[i]
			World.place_vehicle(traffic, i, -95.0 if i == 0 else 95.0)
			c.halted = true                 # parked civil traffic at the road ends: nothing in the police lanes
		traffic.police_target_fn = func() -> Vector3: return player.global_position
		traffic.police_arrived.connect(func(i: int, at: Vector3) -> void: arrivals.append([i, at]))
		_next("spawn")
		return
	var t: int = frames - t0
	match phase:
		"spawn":
			if t == 2:
				idx_a = traffic.spawn_police()
				_check(idx_a >= 0, "a police bike spawns on a lane")
				if idx_a < 0:
					_finish()
					return
				var c: RoamTraffic.Vehicle = traffic.vehicles[idx_a]
				var rider: Node3D = c.body.get_node_or_null("Rider") as Node3D
				_check(c.police and c.police_state == "ride" and c.kind == RoamTraffic.Kind.POLICE, "police kind, riding")
				_check(rider != null and rider.visible and c.body.get_node_or_null("SirenR") != null, "police rider and siren lights")
				_check(is_equal_approx(c.cruise, RoamTraffic.POLICE_SPEED), "rides at 12 m/s")
				var d: float = c.pos.distance_to(Vector2(player.global_position.x, player.global_position.z))
				_check(d >= RoamTraffic.SPAWN_MIN - 0.5 and d <= RoamTraffic.SPAWN_MAX, "appears 40-150 m away (%.1f m)" % d)
				_check(traffic._civil_count() == 2, "civil traffic counts ignore police bikes")
			if t > 2 and not arrivals.is_empty():
				var c2: RoamTraffic.Vehicle = traffic.vehicles[idx_a]
				var at: Vector3 = arrivals[0][1]
				_check(int(arrivals[0][0]) == idx_a and WeaponMath.flat(at, player.global_position) <= RoamTraffic.POLICE_DISMOUNT_M + RoamTraffic.RIDER_SIDE_M + 0.5, "the rider dismounts within 15 m (%.1f m)" % WeaponMath.flat(at, player.global_position))
				var rider2: Node3D = c2.body.get_node_or_null("Rider") as Node3D
				_check(c2.halted and c2.police_state == "parked" and not rider2.visible, "the bike stays parked, the rider left the seat")
				arrivals.clear()
				_next("shot")
			elif t == 720:
				_check(false, "the police bike never arrived")
				_next("shot")
		"shot":
			if t == 2:
				var i2: int = traffic.spawn_police()
				_check(i2 >= 0 and traffic.hit_vehicle(i2, "bullet", player.global_position), "a bullet hits a riding police bike")
				_check(arrivals.size() == 1 and int(arrivals[0][0]) == i2, "... and its rider dismounts at once to chase on foot")
				arrivals.clear()
				var i3: int = traffic.spawn_police()
				traffic.release_police()
				_check(i3 >= 0 and not traffic.is_police_riding(i3) and arrivals.is_empty(), "release_police parks the riding bikes without officers")
				player.teleport(Vector3(0.0, 0.0, 50.0), 0.0)
			if t == 4:
				idx_a = traffic.spawn_police()
			if t > 4 and not arrivals.is_empty():
				var d2: float = WeaponMath.flat(arrivals[0][1], player.global_position)
				_check(d2 > RoamTraffic.POLICE_DISMOUNT_M and d2 <= RoamTraffic.POLICE_NEAR_M + RoamTraffic.RIDER_SIDE_M + 0.5, "off the road: dismounts within 60 m once it stops getting closer (%.1f m)" % d2)
				arrivals.clear()
				_start_b()
			elif t == 900:
				_check(false, "the no-progress dismount never happened")
				_start_b()
		"b":
			_part_b(t)
		"c":
			_part_c(t)
		"s5":
			_part_s5(t)
		"d":
			_part_d(t)


func _start_b() -> void:
	traffic.release_police()
	player.teleport(Vector3(0.0, 0.0, 12.0), 0.0)
	wanted = WantedDirector.new()
	wanted.name = "Wanted"
	arena.add_child(wanted)
	wanted.setup({"player": player, "traffic": traffic, "is_campus_fn": func(_p: Vector3) -> bool: return false})
	wanted.catch_enabled = false
	_next("b")


func _part_b(t: int) -> void:
	if t == 2:
		wanted.add_heat(4.0)
	if t == 6:
		var dp: bool = wanted.pending_bikes.size() == 1 and traffic.vehicles[wanted.pending_bikes[0]].kind == RoamTraffic.Kind.DAN_PHONG
		_check(dp and wanted.count_role("police") == 0, "1 star on the streets: one dân phòng on his way, no police bike")
		if dp:
			var c: RoamTraffic.Vehicle = traffic.vehicles[wanted.pending_bikes[0]]
			_check(is_equal_approx(c.cruise, RoamTraffic.DAN_PHONG_SPEED) and c.pursuer and not c.police and c.body.get_node_or_null("SirenR") == null
				and c.body.get_node_or_null("Armband") == null, "the dân phòng scooter: 40 km/h, a pursuer, no siren, street's dan_phong rider (one band)")
			_check(WantedDirector.label_for(1, false) == WantedDirector.LABEL_WATCH, "the HUD line: DÂN PHÒNG ĐANG TÌM")
	if t > 6 and t < 900 and wanted.count_role("dan_phong") == 1 and not has_meta("b1"):
		set_meta("b1", true)
		var o: Officer = wanted.officers()[0]
		_check(o.role == "dan_phong" and o.bike_idx >= 0 and traffic.vehicles[o.bike_idx].kind == RoamTraffic.Kind.DAN_PHONG, "the arrival becomes a dân phòng on foot, linked to his scooter")
		wanted.add_heat(21.0)
		set_meta("t3", t)
		arrivals.clear()
	if has_meta("t3") and t == int(get_meta("t3")) + 200:
		var pol: int = wanted.count_role("police") + wanted._pending_of(RoamTraffic.Kind.POLICE)
		_check(wanted.stars == 3 and pol == 3, "3 stars: 3 police (bikes on the way + on foot) (%d)" % pol)
		var vi: int = wanted.van_idx
		_check(vi >= 0 and traffic.vehicles[vi].kind == RoamTraffic.Kind.LOA_VAN and traffic.is_police_riding(vi) and traffic.vehicles[vi].body.get_node_or_null("Loa0") != null,
			"3 stars: the xe loa phường rides (the car body, the roof loudspeaker)")
		_check(wanted.count_role("to_truong") == 1, "3 stars: the cô tổ trưởng comes on foot")
		_check(wanted.van_says >= 1 and wanted.van_line == String(WantedDirector.VAN_LINES[""]), "the van names the offence (%d)" % wanted.van_says)
		var lbl: Label3D = traffic.vehicles[vi].body.get_node_or_null("VanLine") as Label3D if vi >= 0 else null
		_check(ResourceLoader.exists(WantedDirector.MEGAPHONE) or (lbl != null and lbl.text == wanted.van_line), "no Megaphone yet: the Label3D line over the van")
		if ResourceLoader.exists(WantedDirector.MEGAPHONE):
			var mg: Object = wanted._van_mega
			_check(mg != null and is_instance_valid(mg) and String(mg.get("cry")) == "" and (mg as Node).get_parent() == traffic.vehicles[vi].body,
				"the van's Megaphone has no cry of its own: it speaks only the offence lines (say)")
		_check(wanted.officer_load() <= WantedDirector.MAX_OFFICERS, "the aunty and the van count toward MAX_OFFICERS")
		wanted.three_star_t = WantedDirector.SECOND_WAVE_S - 0.01
	if has_meta("t3") and t == int(get_meta("t3")) + 340:
		var pol2: int = wanted.count_role("police") + wanted._pending_of(RoamTraffic.Kind.POLICE)
		_check(wanted.second_wave and pol2 == 6, "a second wave of 3 after 30 s at 3 stars (%d)" % pol2)
		var van_off: bool = false
		for a: Array in arrivals:
			if int(a[0]) == wanted.van_idx:
				van_off = true
		_check(wanted.van_idx >= 0 and not van_off, "the van never gets off")
		var mg2: Object = wanted._van_mega
		wanted.stars = 2
		wanted._van_step()
		_check(wanted.van_idx < 0 and wanted._van_mega == null and (mg2 == null or not is_instance_valid(mg2) or (mg2 as Node).is_queued_for_deletion()),
			"down to 2 stars the van is released and its Megaphone freed: no more lines")
		wanted.stars = 3
		_check(wanted.officer_load() <= WantedDirector.MAX_OFFICERS and traffic._police_count() <= RoamTraffic.POLICE_MAX, "under the caps (%d officers, %d bodies)" % [wanted.officer_load(), traffic._police_count()])
		var w2 := WantedDirector.new()
		w2.name = "WantedNoTraffic"
		arena.add_child(w2)
		w2.setup({"player": player, "is_campus_fn": func(_p: Vector3) -> bool: return false})
		w2.catch_enabled = false
		w2.spawn_fn = func(_r: String, near: Vector3) -> Variant: return near + Vector3(30.0, 0.0, 0.0)
		w2.add_heat(4.0)
		set_meta("w2", w2)
	if has_meta("t3") and t == int(get_meta("t3")) + 345:
		var w3: WantedDirector = get_meta("w2")
		_check(w3.count_role("dan_phong") == 1 and w3.pending_bikes.is_empty(), "without traffic the 1-star dân phòng arrives on foot (plan P9)")
		_start_c()
	if t == 900 and not has_meta("b1"):
		_check(false, "no police officer arrived in part B")
		_finish()


func _start_c() -> void:
	for w: Variant in [wanted, get_meta("w2", null)]:
		if w is WantedDirector:
			(w as WantedDirector).clear()
			(w as WantedDirector).queue_free()
	traffic.release_police()
	for c: RoamTraffic.Vehicle in traffic.vehicles:
		if c.police:
			traffic._park(c)
	wroam = (load("res://tests/support/wanted_roam.gd") as Script).new()
	arena.add_child(wroam)
	rider_bike = Node3D.new()
	rider_bike.name = "RiderBike"
	arena.add_child(rider_bike)
	rider_bike.global_position = Vector3(0.0, 0.0, 2.0)
	wroam.set("player", player)
	wroam.set("bike", rider_bike)
	wroam.set("mounted", true)
	player.visible = false
	traffic.roam = wroam
	wc = WantedDirector.new()
	wc.name = "WantedRider"
	arena.add_child(wc)
	wc.setup({"player": player, "roam": wroam, "traffic": traffic, "is_campus_fn": func(_p: Vector3) -> bool: return false})
	wc.stamp_manual = true
	wc.catch_enabled = false                 # first the box-in, then the catch
	wc.pulled_over.connect(func(i: int) -> void: pulled.append(i))
	wc.fined.connect(func(_a: int) -> void: fined_n += 1)
	arrivals.clear()
	_next("c")


func _part_c(t: int) -> void:
	if t == 2:
		wc.add_heat(13.0)
	if t > 2 and not wc.catch_enabled:
		if wc.box.size() == 2:
			var sl: Variant = wc.police_slot(wc.box[0])
			if sl is Vector2:
				box_d = minf(box_d, traffic.vehicles[wc.box[0]].pos.distance_to(sl))
			var sl2: Variant = wc.police_slot(wc.box[1])
			if box_d < 2.5 and sl2 is Vector2 and traffic.vehicles[wc.box[1]].pos.distance_to(sl2) < 2.5:
				set_meta("boxed", true)
		if has_meta("boxed") or t == 1200:
			_check(has_meta("boxed"), "2 stars: the pursuing bikes box him in, one ahead, one beside (closest to the ahead slot %.1f m)" % box_d)
			var ahead: Vector2 = Vector2(rider_bike.global_position.x, rider_bike.global_position.z) + Vector2(0.0, -WantedDirector.BOX_AHEAD_M)
			_check(wc.police_slot(wc.box[0]) is Vector2 and (wc.police_slot(wc.box[0]) as Vector2).distance_to(ahead) < 0.01 if wc.box.size() > 0 else false,
				"the ahead slot is 5 m in front of the bike")
			wc.catch_enabled = true
	if t > 2 and wc.catch_enabled and wc.busts == 0:
		var i: int = traffic.pursuer_near(rider_bike.global_position, 100.0)
		if i >= 0:
			min_d = minf(min_d, traffic.vehicles[i].pos.distance_to(Vector2(rider_bike.global_position.x, rider_bike.global_position.z)))
		if not arrivals.is_empty() and not has_meta("off_early"):
			set_meta("off_early", true)
			_check(false, "a police rider got off while the player rides")
	if t > 2 and wc.catch_enabled and wc.busts == 1 and not has_meta("c_done"):
		set_meta("c_done", true)
		_check(traffic.pursue_starts >= 1, "the bikes leave their lanes and chase the riding player (%d)" % traffic.pursue_starts)
		_check(min_d <= WantedDirector.BIKE_CATCH_R, "a pursuer came within 6 m (%.1f m)" % min_d)
		_check(pulled.size() == 1 and wc.bike_catches == 1 and int(wroam.get("dismounts")) == 1 and not bool(wroam.get("mounted")) and player.visible,
			"3 s within 6 m: pulled over, the rider got off")
		_check(wc.state == "stamp" and wc.catcher == "police" and paused, "then the bust as police (the stamp)")
		paused = false
		wc.state = "free"
		wc.stamp.queue_free()
		wc.stamp = null
		wc.clear()
		_start_s5()
	if t == 2400 and not has_meta("c_done"):
		_check(false, "the riding player was never pulled over (closest %.1f m, pursue starts %d)" % [min_d, traffic.pursue_starts])
		_finish()


## Review S5: a wall for the ray (built a frame ahead so the physics space has it), then the checks in one frame.
func _start_s5() -> void:
	var wall := StaticBody3D.new()
	wall.name = "S5Wall"
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.6, 4.0, 8.0)
	cs.shape = bs
	wall.add_child(cs)
	arena.add_child(wall)
	wall.global_position = Vector3(6.0, 2.0, 2.0)
	set_meta("s5_wall", wall)
	_next("s5")


## A chasing bike stops in a stop zone (a stink cloud, a banana) and while he is up on a deck, where it can neither see
## nor pull him over; a wall on its way (the 4 Hz ray) holds it, keeps it out of the catch, then it gives up; a lane
## bike never leaves its lane into a wall.
func _part_s5(t: int) -> void:
	if t != 3:
		return
	traffic.release_police()
	wroam.set("mounted", true)
	player.visible = false
	rider_bike.global_position = Vector3(0.0, 0.0, 2.0)
	var idx: int = traffic.spawn_police()
	var c: RoamTraffic.Vehicle = traffic.vehicles[idx] if idx >= 0 else null
	if c == null:
		_check(false, "S5: no police bike to test")
		_start_d()
		return
	var arm := func(at: Vector2) -> void:
		c.halted = false
		c.police_state = "ride"
		c.pursuing = true
		c.wall = false
		c.wall_t = 0.0
		c.ray_t = 0.0
		c.pos = at
		c.dir = (Vector2(0.0, 2.0) - at).normalized()
		c.speed = 10.0
	var run := func(n: int) -> void:
		for k: int in n:
			traffic._pursue(c, 1.0 / 60.0)
	# a stop zone (Phase W) on its way
	arm.call(Vector2(-10.0, 2.0))
	traffic.add_stop_zone(Vector3(-10.0, 0.0, 2.0), 20.0, 5.0)
	run.call(120)
	_check(c.pursuing and c.speed < 0.01, "a chasing bike stops in a stink cloud or at a banana (speed %.2f)" % c.speed)
	traffic.stop_zones.clear()
	# he is up on a deck: it stops below, it does not see him, nobody pulls him over
	arm.call(Vector2(-10.0, 2.0))
	rider_bike.global_position = Vector3(0.0, 3.0, 2.0)
	run.call(120)
	wc.add_heat(13.0)
	wc.target = wc.target_pos()
	wc._box_step()
	var deck_ok: bool = c.speed < 0.01 and traffic.pursuer_near(rider_bike.global_position, 100.0) < 0 and not wc.chase_sees
	rider_bike.global_position = Vector3(0.0, 0.0, 2.0)
	wc.target = wc.target_pos()
	wc._box_step()
	_check(deck_ok and traffic.pursuer_near(rider_bike.global_position, 100.0) == c.idx and wc.chase_sees,
		"3 m up on a deck: the bike below stops, cannot see him, cannot pull him over; back on the road it can")
	# a wall between the bike and its goal
	arm.call(Vector2(10.0, 2.0))
	run.call(1)
	_check(c.wall and traffic.pursuer_near(rider_bike.global_position, 100.0) < 0, "a wall on its way: it holds and is out of the catch")
	run.call(150)
	_check(not c.pursuing and c.halted and c.police_state == "", "blocked for %.1f s it gives up (a fresh bike comes on the lanes)" % RoamTraffic.PURSUE_WALL_S)
	c.ray_t = 0.0
	_check(not traffic._clear_at_4hz(c, Vector2(3.5, 2.0), 1.0 / 60.0), "a lane bike does not leave its lane into a wall")
	wc.clear()
	traffic.release_police()
	(get_meta("s5_wall") as Node).queue_free()
	_start_d()


func _start_d() -> void:
	sm = root.get_node_or_null("StageManager")
	if sm == null:
		sm = (load("res://scripts/StageManager.gd") as Script).new()
		sm.name = "StageManager"
		root.add_child(sm)
	sm.set("wallet", 60)
	set_meta("cv0", 60)
	_remount()
	_next("d")


func _remount() -> void:
	traffic.release_police()
	for c: RoamTraffic.Vehicle in traffic.vehicles:
		if c.pursuer:
			traffic._park(c)
	wroam.set("mounted", true)
	player.visible = false
	wc.add_heat(4.0)


func _part_d(t: int) -> void:
	if t > 2 and fined_n == 1 and not has_meta("d1"):
		set_meta("d1", true)
		_check(wc.stars == 0 and wc.busts == 1 and wc.state == "free" and int(sm.get("wallet")) == 10 and wc.last_clear == "fine",
			"1 star: the dân phòng pulls him over, he pays 50 CV on the spot, the stars clear, no bust (wallet %d)" % int(sm.get("wallet")))
		_check((wroam.get("flashes") as Array).has(WantedDirector.T_FINE), "the line: \"%s\"" % WantedDirector.T_FINE)
		_remount()
	if has_meta("d1") and wc.busts == 2 and not has_meta("d2"):
		set_meta("d2", true)
		_check(fined_n == 1 and wc.state == "stamp" and wc.catcher == "dan_phong" and int(sm.get("wallet")) == 10, "under 50 CV the dân phòng's catch is the bust")
		paused = false
		_finish()
	if t == 3000 and not has_meta("d2"):
		_check(false, "part D did not finish (fines %d, busts %d)" % [fined_n, wc.busts])
		paused = false
		_finish()


func _finish() -> void:
	Engine.time_scale = 1.0
	if fails.is_empty():
		print("✅ SUCCESS: POLICE BIKES (spawn heading to the player, 12 m/s, dismount <= 15 m or on no progress, civil counts, shot rider dismounts, release, wanted counts, second wave, foot fallback, the chase, box-in and pull-over of a riding player, stop zones, decks and walls in the chase, the dân phòng, the van, the aunty, the fine)")
		quit(0)
	else:
		print("❌ FAILED: %d issues" % fails.size())
		quit(1)
