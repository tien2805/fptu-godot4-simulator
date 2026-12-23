# File: res://tests/support/wear_stage.gd
# Wave 11 stream shops2: a lit floor for the screenshot tool (tools/shots, group "w11-outfits", scene
# tests/support/wear_stage.tscn). foot(slot, female, back) stands one hero per outfit (or accessory) of Outfits in a row,
# facing the camera or turned away; bikes(slot, female, from, to) parks one PlayerBike per outfit with its rider built
# from the profile, as in the game. The profile is a TmpUser file. No autoload is referenced.
extends Node3D

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")
const STEP_M: float = 1.05

var row: Node3D = null


func _ready() -> void:
	Progress.reset_for_test()
	Progress.path = TmpUser.file("wear_stage.cfg")
	var env := Environment.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.36, 0.52, 0.74)
	sm.sky_horizon_color = Color(0.72, 0.78, 0.84)
	sm.ground_horizon_color = Color(0.6, 0.6, 0.58)
	var sky := Sky.new()
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-48.0), deg_to_rad(200.0), 0.0)
	sun.shadow_enabled = true
	add_child(sun)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.55, 0.56, 0.58)
	CharacterBuilder._box(self, Vector3(0.0, -0.05, 0.0), Vector3(40.0, 0.1, 20.0), fm)


func _exit_tree() -> void:
	Progress.reset_for_test()
	Progress.path = Progress.PATH
	TmpUser.cleanup()


func _new_row() -> void:
	if row:
		remove_child(row)
		row.queue_free()
	row = Node3D.new()
	add_child(row)


func foot(slot: String, female: bool, back: bool = false) -> void:
	_new_row()
	var ids: Array = [""] + Outfits.table(slot).keys()
	for i: int in ids.size():
		var m: Node3D = CharacterBuilder.build({"preset": "player", "rigged": true, "seed": 2805, "female": female, "hair_style": "long" if female else "spiky"})
		row.add_child(m)
		m.position = Vector3((float(i) - float(ids.size() - 1) * 0.5) * STEP_M, 0.0, 0.0)
		m.rotation.y = 0.35 if not back else PI + 0.35
		Outfits.apply_player(m, ids[i] if slot == "outfit" else "", ids[i] if slot == "hat" else "")


func bikes(slot: String, female: bool, from: int, to: int) -> void:
	_new_row()
	var ids: Array = Outfits.table(slot).keys().slice(from, to)
	for i: int in ids.size():
		Progress.unlock(ids[i], true)
		Progress.equip("outfit", ids[i] if slot == "outfit" else "")
		Progress.equip("hat", ids[i] if slot == "hat" else "")
		var b: Node3D = (load("res://scenes/PlayerBike.tscn") as PackedScene).instantiate()
		b.set_physics_process(false)
		row.add_child(b)
		b.position = Vector3((float(i) - float(ids.size() - 1) * 0.5) * 1.9, 0.0, 0.0)
		b.rotation.y = 0.9
		var old: Node3D = b.get("rider_node")
		if female:
			var ro: Dictionary = b.call("_rider_opts")
			ro["female"] = true
			var r: Node3D = CharacterBuilder.build(ro)
			old.get_parent().add_child(r)
			r.transform = old.transform
			old.visible = false
			old = r
		b.process_mode = Node.PROCESS_MODE_DISABLED
		old.process_mode = Node.PROCESS_MODE_ALWAYS          # the seated pose plays
