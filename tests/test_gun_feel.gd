# File: res://tests/test_gun_feel.gd
# Headless test of the Q2 gun feel (plan 2026-10-29-q2-feel.md T4) with a real WeaponDirector in a small arena:
#   - every shot kicks the camera back (a camera director stub gets punch(0.12 pistol / 0.3 shotgun, -aim));
#   - the muzzle light is on for the frame of the shot only; tracers are thicker and visible (a tracer transient);
#   - a shot into a wall leaves a pooled bullet-hole decal (DECAL_MAX, reused, never more);
#   - a hit on a gunman: he jolts away from the shot, the HUD hit marker shows with its tick; a knockout: the red marker
#     and the knockout tick, a finisher-tier impact, his mask flies off (up, then lying on the floor);
#   - GunFight: the last gunman's knockout gets the slow-motion orbit; a hit on the player flashes the screen edge.
#   - Wave 8 (spec 16.4): the pistol bloom (a held trigger widens the spread and the crosshair gap, taps stay accurate, it
#     settles); headshots (a level shot at a standing gunman's head knocks him out at once with the higher tick and
#     "TRÚNG ĐẦU", a body shot does 25, a shield guard's pallet still stops a head-high bullet) and the rank card's line.
# Counts physics frames (Engine.max_fps = 60).
# Run:  godot --headless --path . --script tests/test_gun_feel.gd
extends SceneTree

const World: Script = preload("res://tests/support/mayhem_world.gd")

var fails: Array[String] = []
var arena: Node3D
var player: ThirdPersonController
var dir: WeaponDirector
var targets: Array = []


class Director:
	extends Node
	var punches: Array = []

	func punch(strength: float, d: Vector3) -> void:
		punches.append([strength, d])


class FightStub:
	extends Node
	var fx: WeaponFX
	var cues: Array[String] = []

	func play_cue(cue: String, _at: Vector3, _db: float = 0.0) -> void:
		cues.append(cue)

	func release_token(_g: Object) -> void:
		pass


class RankHost:
	extends Node3D
	var player: ThirdPersonController = null
	var combat: Object = null
	var weapons: WeaponDirector = null
	var mounted: bool = false


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)
		print("  x ", msg)
	else:
		print("  ok ", msg)


func _initialize() -> void:
	Engine.max_fps = 60
	CharacterBuilder.ps2 = true
	CharacterBuilder.toon = false
	CharacterBuilder.head_scale_default = 1.0
	print("--- TEST GUN FEEL (Q2) ---")
	_run.call_deferred()


func _frames(n: int) -> void:
	for i: int in n:
		await physics_frame


## Wave 8: the first pitch of a sweep whose straight shot (spread 0, cast as _hitscan casts it) hits gunman gm between lo
## and hi metres over his root; INF = none (the older checks aim at the body: a level shot at a standing gunman is a headshot).
func _pitch_for(gm: Gunman, lo: float, hi: float) -> float:
	for pt: float in [0.08, 0.05, 0.02, 0.0, -0.02, -0.04, -0.06, -0.08, -0.1, -0.12, -0.15, -0.18]:
		player.pitch = pt
		await _frames(3)
		var o: Vector3 = dir.aim_origin() + dir.aim_dir() * (player.camera.position.z + 0.3)
		var hh: Dictionary = dir.first_hit(o, dir.aim_dir(), 80.0)
		if String(hh["kind"]) == "soft" and hh["node"] == gm:
			var rel: float = (hh["pos"] as Vector3).y - gm.global_position.y
			if rel > lo and rel < hi:
				return pt
	return INF


func _gunman(at: Vector3, mask: String, stub: FightStub) -> Gunman:
	var g := Gunman.new()
	g.name = "Guard%d" % targets.size()
	g.setup({"ai": false, "mask": mask, "seed": 3 + targets.size(), "yaw": 0.0})
	g.position = at
	arena.add_child(g)
	g.bind(stub)
	targets.append(g)
	return g


func _run() -> void:
	await _frames(1)
	arena = Node3D.new()
	arena.name = "Arena"
	root.add_child(arena)
	World.floor_box(arena)
	World.wall(arena, Vector3(0.0, 1.5, -12.0), Vector3(10.0, 3.0, 0.3))
	player = World.player(arena, Vector3.ZERO, 0.0)
	dir = World.director(arena, player, targets)
	var dirn := Director.new()
	dirn.name = "CamDirector"
	dirn.add_to_group("camera_director")
	arena.add_child(dirn)
	await _frames(3)
	dir.equip(WeaponData.Slot.PISTOL)
	await _frames(3)
	var fx: WeaponFX = dir.fx
	# ----- a shot into the wall -----
	var lf0: int = fx.light_flashes
	dir.try_fire()
	_check(fx.light_flashes == lf0 + 1 and fx.muzzle_light.visible, "the shot lights the muzzle")
	_check(fx.transient_count("tracer") >= 1, "a visible tracer")
	_check(dirn.punches.size() == 1 and is_equal_approx(float(dirn.punches[0][0]), WeaponDirector.RECOIL["hitscan"]) and (dirn.punches[0][1] as Vector3).dot(dir.aim_dir()) < -0.9,
		"pistol recoil: the camera kicks back (%s)" % str(dirn.punches))
	_check(fx.decal_count() == 1, "a bullet hole on the wall")
	await physics_frame
	_check(fx.muzzle_light.visible, "the muzzle light is still on the next frame")
	await physics_frame
	await physics_frame
	await physics_frame
	_check(not fx.muzzle_light.visible, "the muzzle light is off after ~50 ms (%d frames)" % WeaponFX.MUZZLE_LIGHT_FRAMES)
	# ----- Wave 8 (spec 16.5 batch 1): the pistol stance of the library (AnimLibrary.GunLayer) -----
	var gl: AnimLibrary.GunLayer = dir.gun_layer
	_check(gl != null, "Wave 8: the pistol gives the player's body the library's gun stance")
	if gl != null:
		_check(gl.shots >= 1, "the wall shot played the recoil (%d)" % gl.shots)
		await _frames(50)
		_check(gl.aim_w < 0.05 and gl.idle_w > 0.5, "standing with the gun out: the ready stance, not the aim (aim %.2f, idle %.2f)" % [gl.aim_w, gl.idle_w])
		dir.aim_override = true
		await _frames(20)
		_check(gl.aim_w > 0.95 and gl.writes > 0, "aiming: the aim stance (w %.2f)" % gl.aim_w)
		dir.aim_override = null
		var am: PackedInt32Array = dir.ammo
		am[WeaponData.Slot.PISTOL] = 1
		dir.ammo = am
		dir.start_reload()
		await _frames(30)
		_check(gl.reload_w > 0.9 and gl.reload_u > 0.0 and gl.reload_u < 1.0, "a reload plays Pistol_Reload over the reload time (u %.2f)" % gl.reload_u)
		await _frames(90)
		_check(gl.reload_u < 0.0 and dir.reload_left <= 0.0, "the reload ends with the stance back")
		dir.equip(WeaponData.Slot.UNARMED)
		await _frames(40)
		_check(not gl.active(), "fists: the stance eases out")
		dir.equip(WeaponData.Slot.PISTOL)
		await _frames(5)
	# ----- Wave 8 (spec 16.4): the pistol bloom (spread_scale is 0 here: the bloom is counted, the shots stay straight) -----
	await _frames(60)
	dir.aim_override = true
	await _frames(5)
	var gap0: float = dir.hud.spread_px
	_check(is_zero_approx(dir.bloom_deg) and is_equal_approx(gap0, 4.0), "Wave 8: no bloom at rest, the aimed crosshair gap 4 (%.2f, %.1f)" % [dir.bloom_deg, gap0])
	for k: int in 6:                         # a held trigger: a shot every 0.25 s (15 frames)
		dir.cooldown = 0.0
		dir.try_fire()
		if k < 5:
			await _frames(15)
	var held_b: float = dir.bloom_deg
	_check(held_b > 0.6 and held_b < 1.0, "a held trigger blooms (6 shots: %.2f degrees, about 0.4 + 5 x 0.1)" % held_b)
	await _frames(2)
	_check(dir.hud.spread_px > gap0 + held_b * WeaponDirector.BLOOM_PX * 0.8, "the crosshair gap opens with it (%.1f px)" % dir.hud.spread_px)
	await _frames(45)
	_check(is_zero_approx(dir.bloom_deg) and is_equal_approx(dir.hud.spread_px, gap0), "it settles back within a second (%.2f, %.1f px)" % [dir.bloom_deg, dir.hud.spread_px])
	for k2: int in 3:                        # taps half a second apart: each starts from no bloom
		dir.cooldown = 0.0
		dir.try_fire()
		if k2 < 2:
			await _frames(30)
	_check(absf(dir.bloom_deg - WeaponDirector.BLOOM_SHOT_DEG) < 0.01, "taps half a second apart stay accurate (%.2f)" % dir.bloom_deg)
	dir.aim_override = null
	var am2: PackedInt32Array = dir.ammo
	am2[WeaponData.Slot.PISTOL] = WeaponData.mag_of(WeaponData.Slot.PISTOL)
	dir.ammo = am2
	await _frames(45)
	for i: int in WeaponFX.DECAL_MAX + 6:
		fx.decal(Vector3(float(i) * 0.1, 1.5, -11.84), Vector3(0.0, 0.0, 1.0))
	_check(fx.decal_count() == WeaponFX.DECAL_MAX, "bullet holes are pooled (%d, max %d)" % [fx.decal_count(), WeaponFX.DECAL_MAX])
	# ----- the shotgun's recoil -----
	await _frames(30)
	dir.equip(WeaponData.Slot.SHOTGUN)
	await _frames(30)
	dir.try_fire()
	_check(is_equal_approx(float(dirn.punches.back()[0]), WeaponDirector.RECOIL["pellets"]), "shotgun recoil 0.3")
	dirn.queue_free()
	await _frames(40)
	# ----- a gunman: hit, then knockout -----
	dir.equip(WeaponData.Slot.PISTOL)
	await _frames(40)
	var stub := FightStub.new()
	stub.name = "FightStub"
	stub.fx = fx
	arena.add_child(stub)
	var g: Gunman = _gunman(Vector3(0.0, 0.0, -6.0), "wolf", stub)
	await _frames(5)
	var clock: Impact = Impact.clock(dir)
	var bp: float = await _pitch_for(g, 0.6, 1.3)   # Wave 8: aim at his body
	_check(bp != INF, "test setup: a pitch that hits his body (%.2f)" % bp)
	player.pitch = bp if bp != INF else -0.08
	await _frames(3)
	var hp0: float = g.hp
	var m0: int = dir.hud.markers_shown
	dir.try_fire()
	await physics_frame
	_check(g.hp < hp0 and g.jolts == 1 and g.jolt_t > 0.0 and absf(g.body.rotation.x) > 0.02, "a hit jolts him away from the shot (lean %.2f)" % g.body.rotation.x)
	_check(dir.hud.markers_shown == m0 + 1 and not dir.hud.marker_ko and dir.hud.marker.visible and clock.cue_log.has("hit_tick"), "the hit marker and its tick")
	await _frames(25)
	_check(is_zero_approx(g.body.rotation.x) and is_zero_approx(g.body.rotation.z), "the jolt settles")
	_check(not dir.hud.marker.visible, "the marker fades")
	await _frames(30)
	g.hp = 1.0
	var mask: Node3D = g.body.find_child("*Mask", true, false) as Node3D
	_check(mask != null, "test setup: he wears a wolf mask")
	_check(Readability.rimmed_count(g.body) > 0, "integration: a standing gunman has the Q3 rim")
	dir.try_fire()
	var top: float = -99.0
	for i2: int in 90:
		await physics_frame
		if g.flying_hat:
			top = maxf(top, g.flying_hat.global_position.y)
	_check(g.st == Gunman.St.KO and dir.hud.marker_ko and clock.cue_log.has("ko_tick"), "a knockout: the red marker and the knockout tick")
	_check(Readability.rimmed_count(g.body) == 0 and Readability.rimmed_count(mask) == 0, "integration: the knockout drops the Q3 rim, the flying mask carries none")
	_check(String(clock.last_hit.get("tier", "")) == "finisher", "a gunshot knockout is a finisher-tier impact")
	_check(g.flying_hat == mask and top > 2.0 and absf(mask.global_position.y - 0.06) < 0.05, "the mask flies off (%.1f m up) and lies on the floor" % top)
	# ----- Wave 8 (spec 16.4): headshots -----
	var am3: PackedInt32Array = dir.ammo
	am3[WeaponData.Slot.PISTOL] = WeaponData.mag_of(WeaponData.Slot.PISTOL)
	dir.ammo = am3
	dir.reload_left = 0.0
	var gh: Gunman = _gunman(Vector3(0.0, 0.0, -8.0), "none", stub)
	await _frames(5)
	var gp: Vector3 = gh.global_position
	_check(gh.is_head_point(gp + Vector3(0.0, 1.6, 0.0)) and not gh.is_head_point(gp + Vector3(0.0, 1.3, 0.0)), "Wave 8: the head is the hit capsule above %.2f m" % GunData.HEAD_Y)
	var hp_pitch: float = await _pitch_for(gh, 1.5, 1.78)
	var bd_pitch: float = await _pitch_for(gh, 0.6, 1.3)
	_check(hp_pitch != INF and bd_pitch != INF, "test setup: a pitch for his head (%.2f) and one for his body (%.2f)" % [hp_pitch, bd_pitch])
	var extra: Array[Node] = [gh]
	if hp_pitch != INF and bd_pitch != INF:
		var hs0: int = dir.headshots
		var hm0: int = dir.hud.heads_shown
		player.pitch = hp_pitch
		await _frames(3)
		dir.cooldown = 0.0
		dir.try_fire()
		await physics_frame
		_check(gh.st == Gunman.St.KO and gh.headshots_taken == 1 and dir.headshots == hs0 + 1, "one pistol headshot knocks out a 60 HP gunman (hp %.0f)" % gh.hp)
		_check(dir.hud.heads_shown == hm0 + 1 and dir.hud.marker_head and dir.hud.marker_ko and clock.cue_log.has("counter_tick"), "the headshot: the higher tick and TRÚNG ĐẦU under the marker")
		var gb: Gunman = _gunman(Vector3(0.0, 0.0, -8.0), "none", stub)
		extra.append(gb)
		await _frames(5)
		player.pitch = bd_pitch
		await _frames(3)
		dir.cooldown = 0.0
		dir.try_fire()
		await physics_frame
		_check(is_equal_approx(gb.hp, GunData.GUNMAN_HP - 25.0) and gb.headshots_taken == 0 and dir.headshots == hs0 + 1 and not dir.hud.marker_head, "a body shot does 25 and is no headshot (hp %.0f)" % gb.hp)
		var gs := Gunman.new()
		gs.name = "ShieldGuard"
		gs.setup({"ai": false, "kind": "shield", "mask": "none", "seed": 11, "yaw": PI})
		gs.position = Vector3(3.0, 0.0, -8.0)
		arena.add_child(gs)
		gs.bind(stub)
		targets.append(gs)
		extra.append(gs)
		await _frames(5)
		var b0: int = gs.blocked_hits
		dir._resolve_bullet({"kind": "soft", "node": gs, "pos": gs.global_position + Vector3(0.0, 1.6, 0.0)}, Vector3(0.0, 0.0, -1.0), 0.0)
		_check(gs.shield_up and gs.blocked_hits == b0 + 1 and is_equal_approx(gs.hp, GunData.GUNMAN_HP) and dir.headshots == hs0 + 1, "a shield guard's pallet still stops a head-high bullet from the front")
	player.pitch = 0.0
	# ----- GunFight: the last gunman -----
	targets.clear()
	g.queue_free()
	for x: Node in extra:
		x.queue_free()
	stub.queue_free()
	await _frames(3)
	var combat := PlayerCombat.new()
	combat.name = "Combat"
	arena.add_child(combat)
	combat.setup({"player": player, "weapons": dir})
	var fight := GunFight.new()
	fight.name = "Fight"
	arena.add_child(fight)
	fight.setup({"player": player, "combat": combat, "weapons": dir, "cover_root": arena, "force_loadout": false})
	fight.add_wave([{"at": Vector3(-1.0, 0.0, -6.0), "opts": {"ai": false, "mask": "fox", "hp": 1.0}},
		{"at": Vector3(1.0, 0.0, -6.0), "opts": {"ai": false, "mask": "none", "hp": 1.0}}])
	fight.start()
	await _frames(5)
	var o0: int = clock.orbit_count
	var gs: Array = fight.gunmen.duplicate()
	(gs[0] as Gunman).take_hit({"kind": "bullet", "from": player.global_position})
	await _frames(20)
	_check(clock.orbit_count == o0, "not the last one: no orbit")
	(gs[1] as Gunman).take_hit({"kind": "bullet", "from": player.global_position})
	await _frames(2)
	_check(clock.orbit_count == o0 + 1 and clock.slowmo_active(), "the last gunman's knockout: the slow-motion orbit")
	_check((gs[1] as Gunman).flying_hat != null and String((gs[1] as Gunman).flying_hat.name) == "FlyingCap", "no mask: a cap flies off")
	await _frames(60)
	var e0: int = clock.edge_flashes
	combat.receive_attack(gs[0] as Node3D, {"damage": 10.0, "unblockable": true})   # a bullet (the fight is won: hit_player is off)
	_check(clock.edge_flashes == e0 + 1, "a bullet on the player flashes the screen edge")
	fight.stop()
	# ----- Wave 8 (spec 16.4): the rank card's headshot line (a weight-0 line: the letter does not move) -----
	var host := RankHost.new()
	host.name = "RankHost"
	host.weapons = dir
	arena.add_child(host)
	var sm := StoryMission.new()
	sm.armed = true
	sm.setup(host, {"id": "d3_gunfight"}, {"manual": true})
	host.add_child(sm)
	sm.begin()
	dir.headshots += 2
	sm.advance(20.0)
	sm.finish({})
	var hl: Array = []
	for l: Variant in sm.rank_eval.get("lines", []):
		if String((l as Dictionary).get("key", "")) == "headshots":
			hl.append(l)
	_check(hl.size() == 1 and String(hl[0]["value"]) == "2" and float(hl[0]["weight"]) == 0.0 and String(hl[0]["label"]) == StoryMission.T_HEADSHOTS
		and int(sm.stats.get("headshots", 0)) == 2, "Wave 8: the rank card shows the run's headshots (%s)" % str(hl))
	_check(is_equal_approx(float(sm.rank_eval.get("score", -1.0)), float(StoryRank.evaluate("d3_gunfight", sm.stats)["score"])), "the line does not move the score")
	_finish()


func _finish() -> void:
	Engine.time_scale = 1.0
	RadialWheel.scale_owner = null
	if arena and is_instance_valid(arena):
		arena.free()
	if fails.is_empty():
		print("SUCCESS: GUN FEEL (recoil, muzzle light, tracers, decals, jolt, hit markers, flying mask, last-enemy orbit, bloom, headshots)")
		quit(0)
	else:
		print("FAILED: %d issues" % fails.size())
		quit(1)
