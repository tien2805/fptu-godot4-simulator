# File: res://tests/test_look_switch.gd
# Headless test of LookSwitch (Wave 8 city, spec 14.5): the night sets set ViceStyle's window and sign energies and
# relight the lit facade materials at once; the ground sets retint the region ground materials and the FreeRoam plane
# (vice art style); unknown picks are refused; headless nothing is written to user:// (SaveFile.user_files_ok); attach
# stays out of the story and gives the key node in free roam; [F10] cycles the night sets at night and the ground sets by
# day, shows the label, and is silent while a cinematic plays and under the CinePreview dev scene; in the classic art
# style it shows the "only in Xavalo City" note and changes nothing. The open look rows (add_row): the [Shift+F10]
# order tự động -> tòa -> phố -> cây đèn, [F10] per row, labels, saved keys look/<key>. The saved pick reads back (a temp file, SaveFile
# forced to "script_sandbox"), and nothing is written when the guard says no. The state is put back at the end.
# Run:  bash tools/gdtest.sh tests/test_look_switch.gd
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")

## Stand-in for GameFX: the art style MapBuilder.vice_ground() reads.
class FakeFX extends Node:
	var art_style: String = "classic"


## Stand-in for FreeRoam: the three fields LookSwitch reads.
class FakeRoam extends Node3D:
	var story_mode: bool = false
	var cine_player: Object = null
	var tod_preset: String = "night"


## A free roam with the owner on the bike: roam_position() is the bike, the walking `player` stays hidden where he
## mounted (FreeRoam.roam_position, phố thật parks S1).
class BikeRoam extends FakeRoam:
	var bike_pos := Vector3.ZERO
	var player := Node3D.new()

	func _init() -> void:
		add_child(player)

	func roam_position() -> Vector3:
		return bike_pos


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
	_check_load_path()
	_check_rows()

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
		# classic art style (the GameFX autoload's plain field, or a stand-in): the note, nothing changes
		var gfx: Node = root.get_node_or_null("GameFX")
		var fx: FakeFX = null
		var style0: String = ""
		if gfx:
			style0 = String(gfx.get("art_style"))
			gfx.set("art_style", "classic")
		else:
			fx = FakeFX.new()
			fx.name = "GameFX"
			root.add_child(fx)
		_check(not MapBuilder.vice_ground(), "classic art style seen")
		for tod: String in ["night", "morning"]:
			fake.tod_preset = tod
			var n1: String = LookSwitch.night_set
			var g1: String = MapBuilder.ground_set
			ls._unhandled_input(_f10())
			_check(LookSwitch.night_set == n1 and MapBuilder.ground_set == g1 and ls.label.text == LookSwitch.NOTE_CLASSIC, "F10 in classic (%s): the note, no change (%s)" % [tod, ls.label.text])
		_check(ls.label.text.contains("Xavalo City") and not ls.label.text.contains("Vice"), "the note names Xavalo City")
		if gfx:
			gfx.set("art_style", style0)
		else:
			fx.free()
	fake.queue_free()
	# under the CinePreview dev scene F10 stays its debug key
	var host := Node3D.new()
	host.set_script(load(LookSwitch.CINE_PREVIEW))
	var pr := FakeRoam.new()
	host.add_child(pr)
	var pn: LookSwitch = LookSwitch.attach(pr) as LookSwitch
	if _check(pn != null, "attach under CinePreview gives the node"):
		var n0: String = LookSwitch.night_set
		pn._unhandled_input(_f10())
		_check(LookSwitch.night_set == n0, "F10 silent under CinePreview")
		pn.free()
	host.free()

	_check_bike_at_light_park()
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


## Wave "phố thật" (S8): the open look rows. "tòa" is built in; street and parks register "street" and "tree" from
## their own files (stand-ins here, added in the wrong order on purpose): [Shift+F10] goes tự động -> tòa -> phố -> cây
## đèn -> tự động, [F10] under each drive changes only its row and saves it under look/<key>, the labels, a saved pick
## reaches a row registered after the file was read, the module's default is kept, unknown ids are refused.
func _check_rows() -> void:
	var got: Dictionary = {"street": [], "tree": []}
	LookSwitch.add_row("tree", "cây đèn", {"A": "1,6", "B": "2,4", "C": "3,2"}, func(id: String) -> void: (got["tree"] as Array).append(id), "B")
	LookSwitch.add_row("street", "phố", {"thua": "phố thưa", "dong": "phố đông"}, func(id: String) -> void: (got["street"] as Array).append(id), "dong", false)
	_check(LookSwitch.row_keys() == ["toa", "street", "tree"], "row order tòa, phố, cây đèn (got %s)" % str(LookSwitch.row_keys()))
	_check(got["tree"] == ["B"] and got["street"] == ["dong"], "add_row after loading applies the module's default once (%s)" % str(got))
	_check(LookSwitch.extra_set("street") == "dong" and LookSwitch.extra_set("tree") == "B" and LookSwitch.extra_set("toa") == "A", "defaults kept")
	LookSwitch.drive = LookSwitch.DRIVE_AUTO
	var order: Array = []
	for i: int in range(4):
		order.append(LookSwitch.next_drive())
	_check(order == ["toa", "street", "tree", LookSwitch.DRIVE_AUTO], "Shift+F10 order (got %s)" % str(order))
	_check(LookSwitch.describe("street") == "LOOK · phố đông", "street label (got %s)" % LookSwitch.describe("street"))
	_check(LookSwitch.describe("tree") == "LOOK · cây đèn B · 2,4", "tree label (got %s)" % LookSwitch.describe("tree"))
	_check(LookSwitch.describe("toa") == "LOOK · tòa A · đúng màu", "tòa label (got %s)" % LookSwitch.describe("toa"))
	_check(not LookSwitch.pick("street", "B", false) and not LookSwitch.pick("tree", "dong", false), "unknown row sets are refused")
	# F10 under each drive changes only its row and saves it under its key
	var p: String = TmpUser.file("look_rows.cfg")
	LookSwitch.cfg_path = p
	SaveFile.force_mode = "script_sandbox"
	var fake := FakeRoam.new()
	var ls := LookSwitch.new()
	ls.roam = fake
	var n0: String = LookSwitch.night_set
	for kind: String in ["street", "tree", "toa"]:
		var before: Dictionary = {"street": LookSwitch.extra_set("street"), "tree": LookSwitch.extra_set("tree"), "toa": LookSwitch.extra_set("toa")}
		LookSwitch.drive = kind
		ls.cycle()
		var changed: Array = []
		for k: String in before.keys():
			if LookSwitch.extra_set(k) != before[k]:
				changed.append(k)
		_check(changed == [kind] and LookSwitch.night_set == n0, "F10 driving %s changes only that row (changed %s)" % [kind, str(changed)])
		var cfg := ConfigFile.new()
		_check(cfg.load(p) == OK and String(cfg.get_value("look", kind, "")) == LookSwitch.extra_set(kind), "%s saved under look/%s" % [kind, kind])
	_check((got["street"] as Array).back() == "thua" and (got["tree"] as Array).back() == "C", "the rows' apply_fn got the picks (%s)" % str(got))
	# a row registered after the file was read gets its saved pick
	LookSwitch.remove_row("tree")
	LookSwitch.extra.erase("street")
	LookSwitch._saved = {}
	LookSwitch._loaded = false
	LookSwitch.ensure_loaded()
	_check(LookSwitch.extra_set("street") == "thua", "the saved street pick reads back (%s)" % LookSwitch.extra_set("street"))
	var late: Array = []
	LookSwitch.add_row("tree", "cây đèn", {"A": "1,6", "B": "2,4", "C": "3,2"}, func(id: String) -> void: late.append(id), "B")
	_check(late == ["C"] and LookSwitch.extra_set("tree") == "C", "a row added later gets its saved pick (%s)" % str(late))
	ls.free()
	fake.free()
	LookSwitch.remove_row("street")
	LookSwitch.remove_row("tree")
	LookSwitch.pick("toa", "A", false)
	LookSwitch.drive = LookSwitch.DRIVE_AUTO
	SaveFile.force_mode = ""
	LookSwitch.cfg_path = LookSwitch.CFG_PATH
	TmpUser.cleanup()
	_check(LookSwitch.row_keys() == ["toa"], "only the built-in row left (%s)" % str(LookSwitch.row_keys()))


## The saved pick reads back through SaveFile (forced to a sandboxed script, a temp file); the guard writes nothing.
func _check_load_path() -> void:
	var p: String = TmpUser.file("look.cfg")
	LookSwitch.cfg_path = p
	SaveFile.force_mode = "script_sandbox"
	LookSwitch.pick("night", "C", true)
	LookSwitch.pick("ground", "B", true)
	_check(FileAccess.file_exists(p), "the pick is saved to cfg_path")
	LookSwitch.night_set = LookSwitch.NIGHT_DEFAULT
	MapBuilder.ground_set = MapBuilder.GROUND_SET_DEFAULT
	LookSwitch._loaded = false
	LookSwitch.ensure_loaded()
	_check(LookSwitch.night_set == "C" and MapBuilder.ground_set == "B", "the saved pick reads back (%s / %s)" % [LookSwitch.night_set, MapBuilder.ground_set])
	_check(is_equal_approx(ViceStyle.window_energy, 1.1), "the loaded night set is applied")
	var q: String = TmpUser.file("look_guard.cfg")
	LookSwitch.cfg_path = q
	SaveFile.force_mode = "headless"
	LookSwitch.pick("night", "A", true)
	_check(not FileAccess.file_exists(q), "the guard: nothing written when user files are off")
	SaveFile.force_mode = ""
	LookSwitch.cfg_path = LookSwitch.CFG_PATH
	TmpUser.cleanup()
	LookSwitch.pick("night", LookSwitch.NIGHT_DEFAULT, false)
	LookSwitch.pick("ground", MapBuilder.GROUND_SET_DEFAULT, false)


## The "cây đèn" row (ParkLife.register_look_row through LookSwitch.add_row): [Shift+F10] reaches it after tòa and phố,
## then [F10] cycles the super-tree sets wherever the owner is, on the bike too; the city night set stays.
func _check_bike_at_light_park() -> void:
	StreetLayer.register_look_row()
	ParkLife.register_look_row()
	_check(LookSwitch.row_keys() == ["toa", "street", "tree"], "[Shift+F10] rows: tòa, phố, cây đèn (%s)" % str(LookSwitch.row_keys()))
	_check(LookSwitch.extra_set("tree") == ParkLife.TREE_DEFAULT and ParkLife.tree_set == ParkLife.TREE_DEFAULT, "cây đèn starts at B")
	var br := BikeRoam.new()
	root.add_child(br)
	var ls: LookSwitch = LookSwitch.attach(br) as LookSwitch
	if _check(ls != null, "attach gives a node for the bike roam"):
		br.add_child(ls)
		LookSwitch.pick("night", "B", false)
		LookSwitch.drive = LookSwitch.DRIVE_AUTO
		var guard: int = 0
		while LookSwitch.drive != "tree" and guard < 6:
			ls._unhandled_input(_f10(true))
			guard += 1
		_check(LookSwitch.drive == "tree" and guard == 3 and ls.label.text.contains("cây đèn"), "[Shift+F10] three times: cây đèn (%s)" % ls.label.text)
		ls._unhandled_input(_f10())
		_check(ParkLife.tree_set == "C" and LookSwitch.night_set == "B" and ls.label.text == "LOOK · cây đèn C · 3,2",
				"F10 on the cây đèn row: tree B -> C, night kept (%s)" % ls.label.text)
		_check(not LookSwitch.pick("tree", "Z", false) and ParkLife.tree_set == "C", "an unknown cây đèn set is refused")
		ls._unhandled_input(_f10(true))
		ls._unhandled_input(_f10())
		_check(LookSwitch.drive == LookSwitch.DRIVE_AUTO and LookSwitch.night_set == "C", "back on tự động: F10 at night is the city night set again")
	br.queue_free()
	LookSwitch.pick("tree", ParkLife.TREE_DEFAULT, false)
	LookSwitch.drive = LookSwitch.DRIVE_AUTO


func _f10(shift: bool = false) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.pressed = true
	ev.shift_pressed = shift
	ev.physical_keycode = KEY_F10
	return ev
