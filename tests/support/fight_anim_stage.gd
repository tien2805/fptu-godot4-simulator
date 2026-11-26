# File: res://tests/support/fight_anim_stage.gd
# Wave 8 stream fight, task 9 (spec 16.5 shots): a small lit yard for the screenshot tool (tools/shots, group "w8-fight",
# scene tests/support/fight_anim_stage.tscn). pose(view, female, lib) rebuilds the player and one enemy (both men or both
# women) with the baked fight clips (AnimLibrary.enabled = lib) or without them (the clips before Wave 8), plays one moment
# through the real fight code and freezes it (the actors' processing off) for the capture:
#   jab / cross / hook  the three lights of the unarmed combo at their hit frame (PlayerCombat._start_light)
#   react_light         the enemy 0.1 s after a jab lands (Hit_Head / Hit_Chest; before: flinch / hit_b)
#   react_heavy         the enemy 0.17 s after the heavy kick lands on a staggered enemy (Hit_Knockback; before: the fall)
#   tech                (fix round, review nit) the player knocked down by a heavy hit, [Space] a little after the roll opens,
#                       TECH_HOLD frames into the roll: the 0.12 s blend from the lying Hit_Knockback pose into the Roll
#   reload              the pistol reload at 45 % (Pistol_Reload; before: the code pose)
#   headshot            the player's own camera aiming at a gunman's head, 8 frames after the shot (the row shows the HUD:
#                       the hit marker and "TRÚNG ĐẦU")
# `state` is "busy" while staging, then "frozen <view>" (also printed to the shot log). No autoload is referenced.
extends Node3D

const World: Script = preload("res://tests/support/mayhem_world.gd")
const ENEMY_AT: Vector3 = Vector3(0.0, 0.0, -1.25)
const GUNMAN_AT: Vector3 = Vector3(0.0, 0.0, -7.0)
const LIGHT_K: Dictionary = {"jab": 0, "cross": 1, "hook": 2, "react_light": 0}
const AFTER_HIT: Dictionary = {"react_light": 6, "react_heavy": 10}   # physics frames held after the hit frame
const TECH_HOLD: int = 2                     # physics frames into the tech roll (early in the blend: the lying pose shows)


## What a Gunman without AI asks of its fight.
class FightStub:
	extends Node
	var fx: WeaponFX

	func play_cue(_cue: String, _at: Vector3, _db: float = 0.0) -> void:
		pass

	func release_token(_g: Object) -> void:
		pass


var state: String = "idle"
var actors: Node3D = null
var player: ThirdPersonController = null
var combat: PlayerCombat = null
var weapons: WeaponDirector = null
var _sibs: Array = []
var _targets: Array = []
var _run: int = 0


func _ready() -> void:
	_build_yard()


func _exit_tree() -> void:
	AnimLibrary.enabled = true
	Engine.time_scale = 1.0


func _build_yard() -> void:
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
	_box(Vector3(0.0, -0.01, 0.0), Vector3(24.0, 0.02, 24.0), Color(0.5, 0.5, 0.47))
	_box(Vector3(0.0, 1.1, -9.0), Vector3(18.0, 2.2, 0.3), Color(0.66, 0.6, 0.52))
	_box(Vector3(7.0, 1.1, -2.0), Vector3(0.3, 2.2, 14.0), Color(0.58, 0.64, 0.68))
	_box(Vector3(-7.0, 1.1, -2.0), Vector3(0.3, 2.2, 14.0), Color(0.58, 0.64, 0.68))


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


func _clear() -> void:
	if actors != null and is_instance_valid(actors):
		actors.queue_free()
	actors = null
	player = null
	combat = null
	weapons = null
	_sibs = []
	_targets = []


## Stage one view (see the header) and freeze it. A later call replaces a staging still running.
func pose(view: String, female: bool, lib: bool) -> void:
	_run += 1
	var run: int = _run
	state = "busy"
	Engine.time_scale = 1.0
	_clear()
	await _phys(2)
	if run != _run:
		return
	AnimLibrary.enabled = lib
	actors = Node3D.new()
	actors.name = "Actors"
	add_child(actors)
	player = ThirdPersonController.new()
	player.name = "Player"
	player.capture_on_click = false
	player.character_opts = {"preset": "player", "rigged": true, "seed": 7 if female else 2805, "female": female, "name": "PlayerModel"}
	actors.add_child(player)
	player.teleport(Vector3.ZERO, 0.0)
	player.pitch = 0.0
	if view == "reload" or view == "headshot":
		await _gun(view, female, run)
	else:
		await _melee(view, female, run)
	if not _live(run):
		return
	actors.process_mode = Node.PROCESS_MODE_DISABLED
	state = "frozen " + view
	print("FIGHT STAGE frozen %s (%s, library %s)" % [view, "woman" if female else "man", "on" if lib else "off"])


func _melee(view: String, female: bool, run: int) -> void:
	combat = PlayerCombat.new()
	combat.name = "Combat"
	actors.add_child(combat)
	combat.setup({"player": player})
	var e := MeleeEnemy.new()
	e.name = "Enemy"
	e.setup("dolly" if female else "clone", {"stats": {"block_chance": 0.0, "dodge_chance": 0.0, "hp": 400.0, "stagger_max": 999.0},
		"seed": 11, "ai": false})
	e.top_level = true
	e.position = ENEMY_AT
	actors.add_child(e)
	var to: Vector3 = player.global_position - ENEMY_AT
	e.set_yaw(atan2(-to.x, -to.z))
	e.bind(combat, null, _sibs, combat.fx)
	_sibs.append(e)
	combat.add_enemy(e)
	await _phys(30)
	if not _live(run):
		return
	if view == "tech":
		combat.receive_attack(e, {"damage": 10.0, "heavy": true})
		var k: int = 0
		while _live(run) and not player.can_tech() and k < 120:
			await get_tree().physics_frame
			k += 1
		await _phys(4)                          # a press a little after "[Space] lăn dậy" shows
		if not _live(run):
			return
		combat.try_dodge()
		await _phys(TECH_HOLD)
		return
	combat.lock = e
	if LIGHT_K.has(view):
		combat.combo_i = int(LIGHT_K[view]) - 1
		combat._start_light(true)
	else:
		e._enter(MeleeEnemy.St.STAGGER, 1.0)          # as right after a jab: the heavy kick knocks him down
		combat._start_move(combat.heavy_move, PlayerCombat.St.HEAVY)
	var n: int = 0
	while _live(run) and not combat.hit_done and n < 120:
		await get_tree().physics_frame
		n += 1
	if _live(run):
		await _phys(int(AFTER_HIT.get(view, 0)))


func _gun(view: String, female: bool, run: int) -> void:
	weapons = World.director(actors, player, _targets)
	await _phys(3)
	if not _live(run):
		return
	weapons.equip(WeaponData.Slot.PISTOL)
	if view == "reload":
		await _phys(40)
		if not _live(run):
			return
		weapons.start_reload()
		await _phys(roundi(float(WeaponData.SLOTS[WeaponData.Slot.PISTOL]["reload"]) * 0.45 * 60.0))
		return
	var stub := FightStub.new()
	stub.name = "FightStub"
	stub.fx = weapons.fx
	actors.add_child(stub)
	var g := Gunman.new()
	g.name = "Gunman"
	g.setup({"ai": false, "mask": "none", "seed": 3, "yaw": PI, "body": {"preset": "student_f", "female": true} if female else {}})
	g.position = GUNMAN_AT
	actors.add_child(g)
	g.bind(stub)
	_targets.append(g)
	weapons.aim_override = true
	player.camera.make_current()
	await _phys(20)
	if not _live(run):
		return
	# the camera sits over the right shoulder: put him on the crosshair's line at his distance
	var ao: Vector3 = weapons.aim_origin()
	var ad: Vector3 = weapons.aim_dir()
	if absf(ad.z) > 0.1:
		g.global_position = Vector3(ao.x + ad.x * (GUNMAN_AT.z - ao.z) / ad.z, GUNMAN_AT.y, GUNMAN_AT.z)
	await _phys(3)
	if not _live(run):
		return
	var heads: Array[float] = []
	for i: int in 31:
		player.pitch = 0.1 - 0.01 * float(i)
		await _phys(3)
		if not _live(run):
			return
		var o: Vector3 = weapons.aim_origin() + weapons.aim_dir() * (player.camera.position.z + 0.3)
		var hh: Dictionary = weapons.first_hit(o, weapons.aim_dir(), 80.0)
		if String(hh.get("kind", "")) == "soft" and hh.get("node") == g and g.is_head_point(hh["pos"] as Vector3):
			heads.append(player.pitch)
	if heads.is_empty():
		print("FIGHT STAGE: no pitch hits the gunman's head")
		return
	player.pitch = heads[heads.size() >> 1]
	await _phys(20)
	if not _live(run):
		return
	weapons.cooldown = 0.0
	weapons.try_fire()
	await _phys(8)
