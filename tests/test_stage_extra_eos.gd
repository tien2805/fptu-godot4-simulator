# File: res://tests/test_stage_extra_eos.gd
# Test headless Extra: bot bật/tắt CCTV, chụp bằng chứng đúng lúc "tell" đang diễn ra, soi máy,
# lập biên bản; cố tình ép biên bản 1 sinh viên vô tội để kiểm tra trừ uy tín; chụp 1 ảnh rỗng.
# Wave 7 (plan 2026-11-17-w7-input.md), with real key and mouse events through Input: next to a desk [S] takes no photo
# (it only walks back), [F] takes one (the empty photo of this test); in the CCTV view a left click on the hovered desk
# takes one, a left click on foot takes none; every prompt names [F] and none names [S] as the photo key; "Chế độ Dễ"
# gives 10 photos and tells 30 % longer, Thường keeps 8 and 1.
# Kỳ vọng: không lỗi script, bắt đủ 5 thánh tool, thắng với uy tín 65.
# Chạy:  godot --headless --path . --script tests/test_stage_extra_eos.gd
extends SceneTree

var stage: Node3D
var frames: int = 0
var started: bool = false
var wrong_done: bool = false
var cctv_toggled: int = 0
var fails: Array[String] = []
var photos0: int = 0
var key_station: int = -1
const MAX_FRAMES: int = 60 * 60 * 3


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)
		print("  ✗ ", msg)


func _initialize() -> void:
	for pair: Array in [["StageManager", "res://scripts/StageManager.gd"], ["GameFX", "res://scripts/GameFX.gd"]]:
		if not root.has_node(pair[0]):
			var s: Script = load(pair[1])
			var n: Node = s.new()
			n.name = pair[0]
			root.add_child(n)
	var packed: PackedScene = load("res://scenes/StageExtra_EOSExam.tscn")
	stage = packed.instantiate()
	root.add_child(stage)
	# (through the instance: the stage's class uses the GameFX autoload, so a --script test cannot name the class itself)
	Difficulty.set_easy(true)
	# Wave 9 fix round: free play keeps the old tuning (tells x1.0, five cheats); the interim levels apply in a class
	_check(int(stage.call("max_photos")) == 10 and is_equal_approx(float(stage.call("tell_scale")), 1.3), "Dễ: 10 photos, tells 30 % longer")
	Difficulty.set_easy(false)
	_check(int(stage.call("max_photos")) == 8 and is_equal_approx(float(stage.call("tell_scale")), 1.0), "Thường free play: 8 photos, tells unchanged")
	_check(int(stage.call("need_caught")) == 5 and int(stage.call("cheat_count")) == 6 and String(stage.call("card_title")) == "Trợ giảng coi thi", "free play: five cheats of six, no shift number")
	StageShell.force_level = 1
	_check(is_equal_approx(float(stage.call("tell_scale")), 1.3) and int(stage.call("need_caught")) == 4, "class level 1: tells x1.3, four cheats")
	StageShell.force_level = 5
	_check(is_equal_approx(float(stage.call("tell_scale")), 0.8) and int(stage.call("need_caught")) == 6 and int(stage.call("cheat_count")) == 7, "class level 5: tells x0.8, six cheats of seven in the room")
	StageShell.force_level = 0
	var consts: Dictionary = (stage.get_script() as Script).get_script_constant_map()
	_check(int(consts.get("PHOTO_KEY", 0)) == KEY_F, "the photo key is [F], not the walk-back key [S]")
	Engine.time_scale = 3.0
	print("--- TEST EXTRA: GIÁM THỊ EOS – BẰNG CHỨNG, CCTV, BẮT OAN, PHÍM CHỤP ---")
	started = true


## A real key press / release through Input (dispatched to _input on the next frame).
static func _key(code: Key, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = down
	Input.parse_input_event(ev)


static func _click(at: Vector2, down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = down
	ev.position = at
	ev.global_position = at
	Input.parse_input_event(ev)


## Every label of the stage's HUD, joined (the prompts the player reads).
func _hud_text() -> String:
	var out: String = ""
	for n: Node in (stage.get("hud") as Node).find_children("*", "Label", true, false):
		out += (n as Label).text + "\n"
	return out


func _innocent() -> Dictionary:
	for st: Dictionary in stage.get("stations"):
		if not st["is_cheater"] and not st["booked"]:
			return st
	return {}


func _process(_delta: float) -> bool:
	if not started or stage == null:
		return false
	frames += 1
	var stations: Array = stage.get("stations")
	var proctor: CharacterBody3D = stage.get("proctor")
	var keys_busy: bool = frames >= 100 and frames <= 150     # the bot waits while the key checks run
	if frames == 30 or frames == 90:
		stage.call("_toggle_cctv")
		cctv_toggled += 1
	# ----- Wave 7: [S] walks, [F] takes the photo (on foot, next to an innocent's desk: the empty photo) -----
	if frames == 100:
		var st: Dictionary = _innocent()
		key_station = int(st["idx"])
		proctor.global_position = (st["node"] as Node3D).global_position + Vector3(0.0, 0.85, 2.6)
	if frames == 104:
		_check(int(stage.get("current_idx")) != -1 and not bool(stage.get("is_cctv")), "test setup: on foot next to a desk (%d)" % int(stage.get("current_idx")))
		var txt: String = _hud_text()
		_check(txt.contains("[F]") and not txt.contains("[S]"), "the prompts name [F] for the photo and never [S]")
		photos0 = int(stage.get("photos_used"))
		mark_z = proctor.global_position.z
		_key(KEY_S, true)
	if frames == 110:
		_check(int(stage.get("photos_used")) == photos0, "[S] next to a desk takes no photo (%d)" % (int(stage.get("photos_used")) - photos0))
		_check(absf(proctor.global_position.z - mark_z) > 0.05 or absf(proctor.velocity.length()) > 0.5, "[S] still walks")
		_key(KEY_S, false)
		_click(Vector2(400.0, 300.0), true)
	if frames == 112:
		_click(Vector2(400.0, 300.0), false)
		_check(int(stage.get("photos_used")) == photos0, "a left click on foot takes no photo")
		var st2: Dictionary = stations[key_station]
		proctor.global_position = (st2["node"] as Node3D).global_position + Vector3(0.0, 0.85, 2.6)
	if frames == 116:
		_key(KEY_F, true)
	if frames == 119:
		_key(KEY_F, false)
		_check(int(stage.get("photos_used")) == photos0 + 1, "[F] takes the photo (%d)" % (int(stage.get("photos_used")) - photos0))
		_check(int((stations[key_station] as Dictionary)["evidence"]) == 0, "... of a student doing nothing: no evidence, one photo spent")
	# ----- in the CCTV view a left click on the hovered desk takes the photo -----
	if frames == 122:
		stage.call("_toggle_cctv")
		cctv_toggled += 1
		var cam: Camera3D = stage.get("cctv_cam")
		var st3: Dictionary = _innocent()
		mark_click = cam.unproject_position((st3["node"] as Node3D).global_position)
		var mm := InputEventMouseMotion.new()
		mm.position = mark_click
		mm.global_position = mark_click
		Input.parse_input_event(mm)
		Input.warp_mouse(mark_click)
	if frames == 126:
		photos0 = int(stage.get("photos_used"))
		if int(stage.get("cctv_hover_idx")) == -1:
			# headless has no pointer to move: hover the desk by hand and keep it (the stage reads the real mouse each frame)
			mark_hover_forced = true
			stage.set_process(false)
			stage.set("cctv_hover_idx", int(_innocent()["idx"]))
		_click(mark_click, true)
	if frames == 129:
		_click(mark_click, false)
		_check(int(stage.get("photos_used")) == photos0 + 1, "CCTV: a left click on the hovered desk takes the photo (%d, hover forced: %s)" % [int(stage.get("photos_used")) - photos0, str(mark_hover_forced)])
		stage.set_process(true)
		stage.call("_toggle_cctv")
		cctv_toggled += 1
	if frames == 200 and not wrong_done:
		wrong_done = true
		for st: Dictionary in stations:
			if not st["is_cheater"] and not st["booked"]:
				stage.call("_inspect_station", int(st["idx"]))
				stage.call("_on_force_book")
				break
	# Bot: thấy tell đang diễn ra -> chụp -> soi -> lập biên bản
	if not keys_busy and not (stage.get("inspect_panel") as Control).visible:
		for st: Dictionary in stations:
			if st["is_cheater"] and st["tell_active"] and not st["booked"] and int(st["evidence"]) == 0 and int(stage.get("photos_used")) < 8:
				proctor.global_position = (st["node"] as Node3D).global_position + Vector3(0.0, 0.85, 3.0)
				stage.call("_take_photo", int(st["idx"]))
				stage.call("_inspect_station", int(st["idx"]))
				stage.call("_on_confiscate_pressed")
				break
	if frames % 300 == 0:
		print("  frame %d: time_left %.1f caught %d wrong %d photos %d rep %d cctv=%s" % [frames, stage.get("time_left"), stage.get("caught"), stage.get("wrong_books"), stage.get("photos_used"), stage.get("reputation"), str(stage.get("is_cctv"))])
	if stage.get("is_stage_ended"):
		var title: String = String(StageShell.last.get("headline", ""))   # Wave 9: the shell's card
		print("  shell card: %s" % " | ".join(PackedStringArray(StageShell.last.get("texts", []))))
		print("  Kết thúc sau %d frame: %s" % [frames, title])
		print("  caught=%d wrong=%d photos=%d rep=%d cctv_toggles=%d" % [stage.get("caught"), stage.get("wrong_books"), stage.get("photos_used"), stage.get("reputation"), cctv_toggled])
		_check(title == "QUA MÔN!" and int(stage.get("caught")) == 5 and int(stage.get("wrong_books")) == 1 and int(stage.get("reputation")) == 65 and cctv_toggled == 4, "the exam is won with reputation 65 after one wrongful booking (%s)" % title)
		_check(int(stage.get("photos_used")) == 7, "5 evidence photos, the [F] photo and the CCTV click: 7 of 8 (%d)" % int(stage.get("photos_used")))
		Engine.time_scale = 1.0
		if fails.is_empty():
			print("✅ SUCCESS: EVIDENCE WORKFLOW, CCTV TOGGLE, WRONGFUL-BOOKING PENALTY AND THE PHOTO KEY ALL WORK")
			quit(0)
		else:
			print("❌ FAILED: %d issues" % fails.size())
			quit(1)
		return true
	if frames >= MAX_FRAMES:
		print("❌ FAILED: timeout (caught %d)" % stage.get("caught"))
		quit(1)
		return true
	return false


var mark_z: float = 0.0
var mark_click: Vector2 = Vector2.ZERO
var mark_hover_forced: bool = false
