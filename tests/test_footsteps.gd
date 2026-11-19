# File: res://tests/test_footsteps.gd
# Headless test of the footsteps (Wave 8 stream sound, spec 15.3): the four synthesized banks (four variants each, short,
# under the peak), the surface table (building > park / pitch grass > campus tile > asphalt, the real map indexed and
# looked up cheaply), the stride accumulator of a real ThirdPersonController (one step per 0.7 / 1.1 / 1.6 m at walk /
# jog / sprint, never by time), the levels (-18 / -12 / -8 dB, +4 in stealth), never the same variant twice and plus or
# minus 1 semitone, silence while mounted, in a cinematic, in cover and hidden, the landings (a double step, the roll,
# body_fall), and the RoamExtras hook.
# Run:  bash tools/gdtest.sh tests/test_footsteps.gd
extends SceneTree

const MW: Script = preload("res://tests/support/mayhem_world.gd")
const FAKE_ROAM: String = "extends Node3D\nvar player = null\nvar md = null\nvar mounted := false\nvar cine_player = null\nvar story_roam = null\n"

var fails: Array[String] = []
var world: Node3D
var p: ThirdPersonController
var f: Footsteps
var sig: Array[String] = []


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  FAIL ", msg)
	return ok


func _initialize() -> void:
	print("== test_footsteps")
	await process_frame
	_banks()
	_surfaces()
	_real_map()
	world = Node3D.new()
	root.add_child(world)
	await physics_frame
	MW.floor_box(world)
	p = MW.player(world, Vector3(0.0, 0.1, 0.0))
	p.stepped.connect(func(sc: String) -> void: sig.append(sc))
	f = Footsteps.attach_to(p, "tile")
	for i: int in 30:
		await physics_frame
	await _strides()
	_levels_and_variants()
	await _silence()
	await _landings()
	_roam_hook()
	_cost()
	world.queue_free()
	await process_frame
	if fails.is_empty():
		print("SUCCESS test_footsteps")
		quit(0)
	else:
		print("FAILED test_footsteps: %d" % fails.size())
		quit(1)


func _banks() -> void:
	var t0: int = Time.get_ticks_usec()
	Footsteps.wait_warm()
	print("  banks built in %.1f ms (worker)" % ((Time.get_ticks_usec() - t0) / 1000.0))
	var b: Dictionary = Footsteps._banks
	for s: String in Footsteps.SURFACES:
		var arr: Array = b.get(s, [])
		if not _check(arr.size() == Footsteps.VARIANTS, "%s has %d variants" % [s, arr.size()]):
			continue
		var datas: Dictionary = {}
		for w: AudioStreamWAV in arr:
			var secs: float = w.data.size() / 2.0 / w.mix_rate
			_check(secs > 0.005 and secs < 0.1, "%s step lasts %.0f ms (short)" % [s, secs * 1000.0])
			var peak: int = 0
			for i: int in range(0, w.data.size(), 2):
				peak = maxi(peak, absi(w.data.decode_s16(i)))
			_check(peak > 8000 and peak <= 26000, "%s peak %d (0.8 full scale at most, not silent)" % [s, peak])
			datas[w.data] = true
		_check(datas.size() == Footsteps.VARIANTS, "%s: the four variants differ" % s)
	_check(b.has("land_roll"), "the roll landing is built")
	var tile: PackedFloat32Array = Footsteps.step_buffer("tile", 1)
	var grass: PackedFloat32Array = Footsteps.step_buffer("grass", 1)
	_check(_attack_ms(grass) > _attack_ms(tile) + 4.0, "grass has the slow attack (%.1f ms vs tile %.1f ms)" % [_attack_ms(grass), _attack_ms(tile)])


## ms to the first sample at half the peak.
func _attack_ms(x: PackedFloat32Array) -> float:
	var m: float = 0.0
	for v: float in x:
		m = maxf(m, absf(v))
	for i: int in x.size():
		if absf(x[i]) >= m * 0.5:
			return float(i) * 1000.0 / CineAudio.SR
	return 0.0


func _surfaces() -> void:
	var md := MapData.new()
	md.data = {
		"buildings": [{"outer": [[10, 10], [20, 10], [20, 20], [10, 20]]}],
		"areas": [
			{"kind": "park", "outer": [[0, 0], [40, 0], [40, 40], [0, 40]]},
			{"kind": "pitch", "outer": [[100, 0], [140, 0], [140, 40], [100, 40]]},
			{"kind": "campus", "outer": [[-200, -200], [-50, -200], [-50, -50], [-200, -50]]},
			{"kind": "parking", "outer": [[-40, 0], [-10, 0], [-10, 30], [-40, 30]]},
			{"kind": "campus", "outer": [[0, 0], [200, 0], [200, 200], [0, 200]]},
		]}
	var fs := Footsteps.new()
	fs.index_map(md)
	for c: Array in [[Vector3(15, 0, 15), "tile", "a building inside a park"], [Vector3(5, 0, 5), "grass", "a park inside the campus"],
			[Vector3(120, 0, 20), "grass", "a pitch"], [Vector3(-100, 0, -100), "tile", "the campus"],
			[Vector3(-25, 0, 15), "asphalt", "a parking lot"], [Vector3(-500, 0, 500), "asphalt", "nowhere"],
			[Vector3(150, 0, 150), "tile", "a second campus area"]]:
		_check(fs.surface_at(c[0]) == c[1], "%s is %s (got %s)" % [c[2], c[1], fs.surface_at(c[0])])
	_check(fs._cache.size() == 7, "each lookup cached once per 4 m cell (%d)" % fs._cache.size())
	fs.free()


func _real_map() -> void:
	var md: MapData = MapData.load_default()
	var fs := Footsteps.new()
	var t0: int = Time.get_ticks_usec()
	fs.index_map(md)
	var idx_ms: float = (Time.get_ticks_usec() - t0) / 1000.0
	var counts: Dictionary = {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	t0 = Time.get_ticks_usec()
	for i: int in 2000:
		var s: String = fs._lookup(Vector2(rng.randf_range(-1500.0, 1500.0), rng.randf_range(-1500.0, 1500.0)))
		counts[s] = int(counts.get(s, 0)) + 1
	var miss_us: float = float(Time.get_ticks_usec() - t0) / 2000.0
	t0 = Time.get_ticks_usec()
	for i2: int in 2000:
		fs.surface_at(Vector3(3.0, 0.0, 3.0))
	var hit_us: float = float(Time.get_ticks_usec() - t0) / 2000.0
	print("  real map: %d polygons, %d buckets, indexed in %.1f ms; lookup %.1f us (miss) / %.2f us (cached); %s" % [fs._polys.size(), fs._buckets.size(), idx_ms, miss_us, hit_us, str(counts)])
	_check(fs._polys.size() > 2000, "the real map is indexed (%d polygons)" % fs._polys.size())
	_check(counts.size() >= 3, "the real map gives several surfaces")
	_check(idx_ms < 250.0, "indexing the real map once stays cheap (%.1f ms)" % idx_ms)
	_check(miss_us < 200.0, "an uncached lookup stays cheap (%.1f us)" % miss_us)
	fs.free()


## Walks, jogs and sprints in a straight line: the steps follow the distance.
func _strides() -> void:
	for c: Array in [["walk", 0.7], ["jog", 1.1], ["sprint", 1.6]]:
		var cls: String = c[0]
		p.walk_override = cls == "walk"
		p.sprint_override = cls == "sprint"
		p.input_override = Vector2(0.0, -1.0)
		for i: int in 40:   # up to speed
			await physics_frame
		sig.clear()
		p._stride = 0.0
		var a: Vector3 = p.global_position
		for i2: int in 120:
			await physics_frame
		var d: float = Vector2(p.global_position.x - a.x, p.global_position.z - a.z).length()
		var want: int = floori(d / float(c[1]))
		var same: int = sig.count(cls)
		print("  %s: %.2f m -> %d steps (want %d), %s" % [cls, d, sig.size(), want, str(sig.slice(0, 3))])
		_check(absi(sig.size() - want) <= 1 and same == sig.size(), "%s: one step per %.1f m (%d steps over %.2f m)" % [cls, float(c[1]), sig.size(), d])
	# a sprint's carry (up to 1.6 m) dropped straight into a walk: one step, never two a frame apart
	p.walk_override = true
	p.sprint_override = false
	for i5: int in 40:
		await physics_frame
	var at: Array[int] = []
	var cb := func(_sc: String) -> void: at.append(Engine.get_physics_frames())
	p.stepped.connect(cb)
	p._stride = 1.55
	for i6: int in 90:
		await physics_frame
	p.stepped.disconnect(cb)
	var min_gap: int = 1000
	for k: int in range(1, at.size()):
		min_gap = mini(min_gap, at[k] - at[k - 1])
	print("  sprint carry into a walk: %d steps, smallest gap %d frames" % [at.size(), min_gap])
	_check(at.size() >= 2 and min_gap >= 10, "a sprint's stride carry gives one step, not a double step (smallest gap %d frames)" % min_gap)
	p.input_override = Vector2.ZERO
	p.sprint_override = false
	p.walk_override = false
	for i4: int in 60:   # slowing down still steps
		await physics_frame
	sig.clear()
	for i3: int in 60:
		await physics_frame
	_check(sig.is_empty(), "standing still makes no step (%d)" % sig.size())


func _levels_and_variants() -> void:
	f.played.clear()
	for i: int in 24:
		f._on_step(["walk", "jog", "sprint"][i % 3])
	var ok_v: bool = true
	var ok_p: bool = true
	var ok_db: bool = true
	var lo: float = pow(2.0, -1.0 / 12.0) - 0.0001
	var hi: float = pow(2.0, 1.0 / 12.0) + 0.0001
	var seen: Dictionary = {}
	for i2: int in f.played.size():
		var e: Dictionary = f.played[i2]
		seen[e["variant"]] = true
		if i2 > 0 and int(e["variant"]) == int(f.played[i2 - 1]["variant"]):
			ok_v = false
		if float(e["pitch"]) < lo or float(e["pitch"]) > hi:
			ok_p = false
		var want: float = [-18.0, -12.0, -8.0][i2 % 3]
		if not is_equal_approx(float(e["db"]), want) or String(e["surface"]) != "tile":
			ok_db = false
	_check(f.played.size() == 24, "every step played (%d)" % f.played.size())
	_check(ok_v, "never the same variant twice in a row")
	_check(seen.size() == Footsteps.VARIANTS, "all four variants are used (%d)" % seen.size())
	_check(ok_p, "every step within plus or minus 1 semitone")
	_check(ok_db, "walk -18, jog -12, sprint -8 dB on the fixed tile surface")
	f.fixed_stealth = true
	f.played.clear()
	f._on_step("walk")
	_check(not f.played.is_empty() and is_equal_approx(float(f.played[0]["db"]), -14.0), "stealth adds 4 dB")
	f.fixed_stealth = false
	_check(Footsteps.is_stealth_script("res://scripts/story/missions/MissionSneak.gd")
		and Footsteps.is_stealth_script("res://scripts/story/missions/MissionTowerStealth.gd")
		and Footsteps.is_stealth_script("res://scripts/story/missions/MissionStakeout.gd")
		and Footsteps.is_stealth_script("res://scripts/story/missions/MissionBackroom.gd")
		and not Footsteps.is_stealth_script("res://scripts/story/missions/MissionGunfight.gd"), "the stealth missions are recognised by name")
	for m: String in ["MissionSneak", "MissionTowerStealth", "MissionStakeout", "MissionBackroom", "MissionYardSneak", "MissionBasementStealth"]:
		_check(ResourceLoader.exists("res://scripts/story/missions/%s.gd" % m), "%s exists (the stealth list stays true)" % m)


func _silence() -> void:
	var s := GDScript.new()
	s.source_code = FAKE_ROAM
	s.reload()
	var r: Node3D = s.new()
	world.add_child(r)
	f.roam = r
	for c: Array in [["mounted", true, "mounted"], ["cine_player", Node.new(), "in a cinematic"]]:
		var before: int = f.played.size()
		r.set(c[0], c[1])
		f._on_step("jog")
		_check(f.played.size() == before, "silent while %s" % c[2])
		if c[1] is Node:
			(c[1] as Node).free()
		r.set(c[0], false if c[0] == "mounted" else null)
	var n0: int = f.played.size()
	f._on_step("jog")
	_check(f.played.size() == n0 + 1, "a plain roam plays the step")
	p.move_lock = true
	f._on_step("jog")
	p.move_lock = false
	_check(f.played.size() == n0 + 1, "silent in cover (move_lock)")
	p.visible = false
	f._on_step("jog")
	p.visible = true
	_check(f.played.size() == n0 + 1, "silent while hidden")
	f.roam = null
	r.queue_free()
	await process_frame


func _landings() -> void:
	f.played.clear()
	f._on_landed("LAND_SOFT", 1.0)
	_check(f.played.size() == 1, "a soft landing plays the first step at once")
	await create_timer(0.15).timeout
	_check(f.played.size() == 2 and f.played[1]["cue"] == "step", "a soft landing is a double step (%d)" % f.played.size())
	f._on_landed("LAND_ROLL", 3.0)
	_check(f.played.back()["cue"] == "land_roll" and is_equal_approx(float(f.played.back()["db"]), -8.0), "a roll plays the rustle and thump")
	f._on_landed("SPLAT", 8.0)
	_check(f.played.back()["cue"] == "body_fall", "a splat plays body_fall")
	var n: int = f.played.size()
	f._on_landed("GROUND", 0.0)
	_check(f.played.size() == n, "a non-landing kind is quiet")
	# the real signal: a 4 m drop from a platform is a roll
	f.played.clear()
	MW.wall(world, Vector3(20.0, 2.0, 0.0), Vector3(4.0, 4.0, 4.0))
	p.teleport(Vector3(20.0, 4.2, 0.0), 0.0)
	for i: int in 20:
		await physics_frame
	f.played.clear()
	p.teleport(Vector3(24.0, 4.2, 0.0), 0.0)   # off the edge
	for i2: int in 120:
		await physics_frame
		if not f.played.is_empty():
			break
	_check(not f.played.is_empty(), "the controller's landed signal reaches the footsteps (%s)" % str(p.landings.slice(-1)))


func _roam_hook() -> void:
	_check(RoamExtras.PATHS.has("res://scripts/audio/Footsteps.gd"), "Footsteps is in RoamExtras.PATHS")
	var s := GDScript.new()
	s.source_code = FAKE_ROAM
	s.reload()
	var r: Node3D = s.new()
	world.add_child(r)
	_check(Footsteps.attach(r) == null, "no player, no footsteps")
	var p2: ThirdPersonController = MW.player(world, Vector3(40.0, 0.1, 40.0))
	r.set("player", p2)
	var md := MapData.new()
	md.data = {"areas": [{"kind": "park", "outer": [[30, 30], [50, 30], [50, 50], [30, 50]]}]}
	r.set("md", md)
	var n: Node = RoamExtras.attach_one(r, "res://scripts/audio/Footsteps.gd")
	_check(n is Footsteps and n.get_parent() == r, "RoamExtras attaches the footsteps under the roam")
	if n is Footsteps:
		var fs: Footsteps = n
		_check(fs.surface_at(p2.global_position) == "grass", "the free-roam surface comes from the MapData areas")
		fs.played.clear()
		p2.stepped.emit("walk")
		_check(fs.played.size() == 1 and fs.played[0]["surface"] == "grass", "the roam footsteps hear the stepped signal")
	_check(p.stepped.get_connections().size() >= 1 and p.landed.get_connections().size() >= 1, "attach_to listens to stepped and landed")


func _cost() -> void:
	var t0: int = Time.get_ticks_usec()
	for i: int in 500:
		f._on_step("jog")
	var us: float = float(Time.get_ticks_usec() - t0) / 500.0
	print("  cost: %.1f us per step (a step is a signal, a few per second)" % us)
	_check(us < 150.0, "a step costs under 150 us (%.1f)" % us)
