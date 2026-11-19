# File: res://tests/test_look_switch.gd
# Headless test of LookSwitch (Wave 8 city, spec 14.5): the night sets set ViceStyle's window and sign energies and
# relight the lit facade materials at once; the ground sets retint the region ground materials and the FreeRoam plane
# (vice art style); unknown picks are refused; headless nothing is written to user:// (SaveFile.user_files_ok); attach
# stays out of the story and gives the key node in free roam; [F10] cycles the night sets at night and the ground sets by
# day, shows the label, and is silent while a cinematic plays. The state is put back at the end.
# Run:  bash tools/gdtest.sh tests/test_look_switch.gd
extends SceneTree

## Stand-in for FreeRoam: the three fields LookSwitch reads.
class FakeRoam extends Node3D:
	var story_mode: bool = false
	var cine_player: Object = null
	var tod_preset: String = "night"


var fails: int = 0
var done: bool = false


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails += 1
		print("  FAIL ", msg)
	return ok


func _initialize() -> void:
	print("== test_look_switch")
	LookSwitch.ensure_loaded()
	_check(LookSwitch.night_set == LookSwitch.NIGHT_DEFAULT, "default night set B (got %s)" % LookSwitch.night_set)
	_check(is_equal_approx(ViceStyle.window_energy, 0.8) and is_equal_approx(ViceStyle.sign_energy, 1.6), "set B: windows 0.8, signs 1.6")

	# night sets relight a lit facade material at once
	var tower: StandardMaterial3D = MapBuilder._mat_for_style("tower")
	var shop: StandardMaterial3D = MapBuilder._mat_for_style("shophouse")
	ViceStyle._window_light(tower, 1.0)
	ViceStyle._window_light(shop, 1.0)
	_check(tower.emission_enabled and is_equal_approx(tower.emission_energy_multiplier, 0.8), "tower lit at 0.8 (got %.2f)" % tower.emission_energy_multiplier)
	_check(LookSwitch.pick("night", "C", true), "pick night C")
	_check(is_equal_approx(tower.emission_energy_multiplier, 1.1) and is_equal_approx(shop.emission_energy_multiplier, 2.0), "set C relights: tower 1.1, shop signs 2.0 (got %.2f / %.2f)" % [tower.emission_energy_multiplier, shop.emission_energy_multiplier])
	_check(LookSwitch.describe("night") == "LOOK · đêm C · cửa sổ 1,1 · biển 2,0", "night label: %s" % LookSwitch.describe("night"))
	_check(not LookSwitch.pick("night", "Z") and not LookSwitch.pick("sky", "A"), "unknown picks are refused")
	_check(not FileAccess.file_exists(LookSwitch.CFG_PATH), "headless: no user://look.cfg written")

	# ground sets retint the region materials and the FreeRoam plane (vice art style)
	var m: Dictionary = MapBuilder.materials()
	MapBuilder._apply_ground_style(m)
	var roam_mat: StandardMaterial3D = MapBuilder.roam_ground_material()
	_check(LookSwitch.pick("ground", "B", false), "pick ground B")
	if MapBuilder.vice_ground():
		var b: Dictionary = MapBuilder.GROUND_SETS["B"]
		_check((m["ground"] as StandardMaterial3D).albedo_color.is_equal_approx(b["ground"]), "region ground tinted by set B")
		_check((m["park"] as StandardMaterial3D).albedo_color.is_equal_approx(b["park"]), "parks tinted by set B")
		_check(roam_mat.albedo_color.is_equal_approx(b["roam"]), "FreeRoam plane tinted by set B")
		_check((m["ground"] as StandardMaterial3D).uv1_scale.is_equal_approx(Vector3.ONE / MapBuilder.GROUND_VICE_TILE_M), "vice ground: the 8 m calm tile")
		_check(LookSwitch.describe("ground") == "LOOK · nền B · xanh dịu", "ground label: %s" % LookSwitch.describe("ground"))
	else:
		print("  classic art style: ground tint checks skipped")



## The key node needs the tree running (a viewport, _ready): first frame.
func _process(_d: float) -> bool:
	if done:
		return false
	done = true
	# the key node: out of the story, F10 cycles, silent in a cinematic
	var story := FakeRoam.new()
	story.story_mode = true
	_check(LookSwitch.attach(story) == null, "attach stays out of the story")
	story.free()
	var fake := FakeRoam.new()
	root.add_child(fake)
	var node: Node = LookSwitch.attach(fake)
	if _check(node != null, "attach gives a node in free roam"):
		fake.add_child(node)
		var ls: LookSwitch = node as LookSwitch
		LookSwitch.pick("night", "B", false)
		ls._unhandled_input(_f10())
		_check(LookSwitch.night_set == "C" and ls.label.visible and ls.label.text.contains("đêm C"), "F10 at night: B -> C, label shown (%s)" % ls.label.text)
		ls._unhandled_input(_f10())
		_check(LookSwitch.night_set == "A", "F10 at night: C -> A")
		fake.cine_player = RefCounted.new()
		ls._unhandled_input(_f10())
		_check(LookSwitch.night_set == "A", "F10 silent while a cinematic plays")
		fake.cine_player = null
		fake.tod_preset = "morning"
		var g0: String = MapBuilder.ground_set
		ls._unhandled_input(_f10())
		if MapBuilder.vice_ground():
			_check(MapBuilder.ground_set != g0 and LookSwitch.night_set == "A", "F10 by day cycles the ground set (%s -> %s)" % [g0, MapBuilder.ground_set])
	fake.queue_free()

	# put the state back
	LookSwitch.pick("night", LookSwitch.NIGHT_DEFAULT, false)
	LookSwitch.pick("ground", MapBuilder.GROUND_SET_DEFAULT, false)
	_check(not FileAccess.file_exists(LookSwitch.CFG_PATH), "still no user://look.cfg")
	if fails == 0:
		print("✅ SUCCESS: LOOK SWITCH OK (night sets relight facades, ground sets retint, F10 cycles, no user file headless)")
		quit(0)
	else:
		print("FAILED: %d problem(s)" % fails)
		quit(1)
	return false


func _f10() -> InputEventKey:
	var ev := InputEventKey.new()
	ev.pressed = true
	ev.physical_keycode = KEY_F10
	return ev
