# File: res://tests/support/fight2_stage.gd
# Wave 10 stream fight2 (plan docs/superpowers/plans/2026-11-26-w10-fight2.md task 8): a small lit yard for the screenshot
# tool (tools/shots, group "w10-fight2", scene tests/support/fight2_stage.tscn). show_view(view) rebuilds the player, his
# PlayerCombat (the fight HUD on) and the foes of one moment, plays it through the real fight code and freezes it (the
# actors' processing off) for the capture:
#   flow       the flow full (x12 beside the HP bar on Thường) and "[E] Hạ nhanh" over the foe who is up
#   env_bin    a dazed foe in front of a trash bin: the bin's gold rim and "[E] Úp thùng rác"
#   bin_done   ... after the [E]: the foe in the bin, legs up
#   stools     a dazed foe thrown into a stool stack: the stools all over the floor
#   ground     a foe lying after a knock-down: "[E] Giáng chỏ"
#   armed      the armed foe in his red telegraph, the stool raised
#   thrower    the thrower's slipper in the air on its way to the player
#   brute      the brute beside a clone (his size)
#   grab       Wave 11: the brute holding the player, the mash prompt half filled
#   grab_env   Wave 11: a foe held for a throw in front of a bin: the gold rim and "[E] Úp thùng rác"
# `state` is "busy" while staging, then "frozen <view>" (also printed to the shot log). No autoload is referenced.
extends Node3D

const World: Script = preload("res://tests/support/mayhem_world.gd")
const FOE_AT: Vector3 = Vector3(0.0, 0.0, -1.3)

var state: String = "idle"
var actors: Node3D = null
var player: ThirdPersonController = null
var combat: PlayerCombat = null
var fin: Finishers = null
var _sibs: Array = []
var _run: int = 0


func _ready() -> void:
	var env := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.36, 0.52, 0.74)
	sky_mat.sky_horizon_color = Color(0.72, 0.78, 0.84)
	sky_mat.ground_horizon_color = Color(0.6, 0.6, 0.58)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.name = "Env"
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation = Vector3(deg_to_rad(-52.0), deg_to_rad(28.0), 0.0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	add_child(sun)
	World.floor_box(self, 60.0)
	_box(Vector3(0.0, -0.01, 0.0), Vector3(24.0, 0.02, 24.0), Color(0.52, 0.5, 0.46))
	_box(Vector3(0.0, 1.1, -10.0), Vector3(18.0, 2.2, 0.3), Color(0.66, 0.6, 0.52))


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _box(at: Vector3, size: Vector3, c: Color) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	mat.roughness = 0.9
	bm.material = mat
	mi.mesh = bm
	mi.position = at
	add_child(mi)


func _phys(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _live(run: int) -> bool:
	return run == _run and actors != null and is_instance_valid(actors)


func _foe(arch: String, at: Vector3, stats: Dictionary = {}) -> MeleeEnemy:
	var st: Dictionary = {"block_chance": 0.0, "dodge_chance": 0.0, "hp": 400.0, "stagger_max": 999.0}
	for k: String in stats.keys():
		st[k] = stats[k]
	var e := MeleeEnemy.new()
	e.name = "Foe%d" % _sibs.size()
	e.setup(arch, {"stats": st, "seed": 11 + _sibs.size(), "ai": false})
	e.top_level = true
	e.position = at
	actors.add_child(e)
	var to: Vector3 = player.global_position - at
	e.set_yaw(atan2(-to.x, -to.z))
	e.bind(combat, null, _sibs, combat.fx)
	_sibs.append(e)
	combat.add_enemy(e)
	return e


## Stage one view (see the header) and freeze it. A later call replaces a staging still running.
func show_view(view: String) -> void:
	_run += 1
	var run: int = _run
	state = "busy"
	Engine.time_scale = 1.0
	if actors != null and is_instance_valid(actors):
		actors.queue_free()
	actors = null
	_sibs = []
	await _phys(2)
	if run != _run:
		return
	actors = Node3D.new()
	actors.name = "Actors"
	add_child(actors)
	player = ThirdPersonController.new()
	player.name = "Player"
	player.capture_on_click = false
	player.character_opts = {"preset": "player", "rigged": true, "seed": 2805, "female": false, "name": "PlayerModel"}
	actors.add_child(player)
	player.teleport(Vector3.ZERO, 0.0)
	player.pitch = 0.0
	combat = PlayerCombat.new()
	combat.name = "Combat"
	actors.add_child(combat)
	combat.setup({"player": player})
	combat.fight_active = true
	fin = Finishers.new()
	actors.add_child(fin)
	fin.setup(combat)
	combat.env_fin = fin
	await _phys(10)
	if not _live(run):
		return
	await _stage(view, run)
	if not _live(run):
		return
	actors.process_mode = Node.PROCESS_MODE_DISABLED
	if combat.hud:
		combat.hud.visible = true            # the freeze's NOTIFICATION_DISABLED hid it (PlayerCombat._notification)
	state = "frozen " + view
	print("FIGHT2 STAGE frozen %s" % view)


func _stage(view: String, run: int) -> void:
	match view:
		"flow":
			_foe("clone", FOE_AT)
			await _phys(20)
			combat.flow.reset_fight()
			combat.flow.add(combat.flow.threshold)
			await _phys(6)
		"env_bin", "bin_done":
			var bin: Node3D = Finishers.build("bin")
			actors.add_child(bin)
			bin.global_position = FOE_AT + Vector3(0.0, 0.0, -1.0)
			fin.add_spot("bin", bin)
			var e: MeleeEnemy = _foe("clone", FOE_AT)
			await _phys(20)
			e.force_daze()
			await _phys(20)
			if view == "bin_done" and _live(run):
				combat.finisher_override = true
				await _until(func() -> bool: return combat.state == PlayerCombat.St.IDLE and e.is_ko(), 240, run)
				await _phys(30)
		"stools":
			var st: Node3D = Finishers.build("stools")
			actors.add_child(st)
			st.global_position = FOE_AT + Vector3(0.0, 0.0, -0.9)
			fin.add_spot("stools", st)
			var e2: MeleeEnemy = _foe("clone", FOE_AT)
			await _phys(20)
			e2.force_daze()
			await _phys(10)
			combat.finisher_override = true
			await _until(func() -> bool: return combat.state == PlayerCombat.St.IDLE and e2.is_ko(), 240, run)
			await _phys(40)
		"ground":
			var e3: MeleeEnemy = _foe("clone", FOE_AT)
			await _phys(20)
			e3.take_strike({"kind": "heavy", "dmg": 10.0, "stagger": 5.0, "knockdown": true, "breaks_block": true, "from": player.global_position})
			await _phys(36)
		"armed":
			var a: MeleeEnemy = _foe("armed", Vector3(0.0, 0.0, -1.9))
			await _phys(20)
			a.force_attack("heavy")
			await _phys(20)
		"thrower":
			var th: MeleeEnemy = _foe("thrower", Vector3(0.0, 0.0, -6.0))
			await _phys(20)
			th.force_attack("throw")
			await _until(func() -> bool: return th.slip_on, 60, run)
			await _phys(14)
		"brute":
			_foe("brute", Vector3(-0.8, 0.0, -1.7))
			_foe("clone", Vector3(0.8, 0.0, -1.7))
			await _phys(30)
		"grab":
			var gb: MeleeEnemy = _foe("brute", FOE_AT)
			_foe("clone", Vector3(1.5, 0.0, -0.6))
			await _phys(20)
			gb.force_attack("grab")
			await _until(func() -> bool: return combat.held_by == gb, 90, run)
			await _phys(20)
			for i: int in combat.mash_left / 2:
				if _live(run):
					combat.light_override = true
				await _phys(4)
			await _phys(6)
		"grab_env":
			var gbin: Node3D = Finishers.build("bin")
			actors.add_child(gbin)
			gbin.global_position = FOE_AT + Vector3(0.0, 0.0, -1.2)
			fin.add_spot("bin", gbin)
			var ge: MeleeEnemy = _foe("clone", FOE_AT)
			await _phys(20)
			ge.force_stagger(5.0)
			await _phys(4)
			combat.finisher_override = true
			await _until(func() -> bool: return combat.state == PlayerCombat.St.THROW, 30, run)
			await _phys(20)


func _until(cond: Callable, max_frames: int, run: int) -> void:
	var k: int = 0
	while _live(run) and not bool(cond.call()) and k < max_frames:
		await get_tree().physics_frame
		k += 1
