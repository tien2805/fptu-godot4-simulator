# File: res://tests/test_stage_extra_eos.gd
# Test headless Extra: bot bật/tắt CCTV, chụp bằng chứng đúng lúc "tell" đang diễn ra, soi máy,
# lập biên bản; cố tình ép biên bản 1 sinh viên vô tội để kiểm tra trừ uy tín; chụp 1 ảnh rỗng.
# Wave 7 (plan 2026-11-17-w7-input.md), with real key and mouse events through Input: next to a desk [S] takes no photo
# (it only walks back), [F] takes one (the empty photo of this test); in the CCTV view a left click on the hovered desk
# takes one, a left click on foot takes none; every prompt names [F] and none names [S] as the photo key; "Chế độ Dễ"
# gives 10 photos and tells 30 % longer, Thường keeps 8 and 1.
# Kỳ vọng: không lỗi script, bắt đủ 5 thánh tool, thắng với uy tín 65.
# Wave 11 (spec 8.7), after that exam, on the same stage with StageShell.force_level: each of the five shifts starts with its
# rule (desks, kinds, need, tell length, the sheet's new line, the strip), a pass and a fail go through StageShell; the
# booking payoff (a director cut, the exam clock waits, the head on the desk, the stamp), the wrongful one (the heads turn);
# the dossier card and strip; the CCTV battery; [Tab]; the seat swap by [Q], the typing error, the decoy at double cost; a
# screen is clean again after its Alt+Tab; Dễ's numbers; the sloppy bot (tests/support/exam_bot.gd) on Thường and Dễ.
# Chạy:  godot --headless --path . --script tests/test_stage_extra_eos.gd
extends SceneTree

const Bot: Script = preload("res://tests/support/exam_bot.gd")
const SIM_SEEDS: int = 48
const KINDS: Array = [[], [1], [1, 2], [1, 2, 3, 4], [1, 2, 3, 4, 5], [1, 2, 3, 4, 5]]   # Tell values per shift (5 = SWAP)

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
	# Free play is the old mixed exam (tells x1.0, five cheats of six), with longer waits between two tells since Wave 11
	# (SHIFTS[0]["gap"], decided by the integrator: Thường stays hard there too); the five shifts are for a class
	_check(int(stage.call("max_photos")) == 10 and is_equal_approx(float(stage.call("tell_scale")), 1.3), "Dễ: 10 photos, tells 30 % longer")
	Difficulty.set_easy(false)
	_check(int(stage.call("max_photos")) == 8 and is_equal_approx(float(stage.call("tell_scale")), 1.0), "Thường free play: 8 photos, tells unchanged")
	_check(int(stage.call("need_caught")) == 5 and int(stage.call("cheat_count")) == 6 and String(stage.call("card_title")) == "Trợ giảng coi thi", "free play: five cheats of six, no shift number")
	StageShell.force_level = 1
	_check(is_equal_approx(float(stage.call("tell_scale")), 1.3) and int(stage.call("need_caught")) == 5, "class level 1: tells x1.3, five cheats")
	StageShell.force_level = 5
	_check(is_equal_approx(float(stage.call("tell_scale")), 0.8) and int(stage.call("need_caught")) == 6 and int(stage.call("cheat_count")) == 7, "class level 5: tells x0.8, six cheats of seven in the room")
	Difficulty.set_easy(true)
	_check(int(stage.call("need_caught")) == 5 and is_equal_approx(float(stage.call("tell_scale")), 1.04) and is_equal_approx(float(stage.call("cctv_max")), 30.0), "Dễ, level 5: five cheats, tells x1.3, 30 s of CCTV")
	Difficulty.set_easy(false)
	_check(is_equal_approx(float(stage.call("cctv_max")), 20.0), "Thường: 20 s of CCTV")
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
		started = false
		_wave11()
		return false
	if frames >= MAX_FRAMES:
		print("❌ FAILED: timeout (caught %d)" % stage.get("caught"))
		quit(1)
		return true
	return false


var mark_z: float = 0.0
var mark_click: Vector2 = Vector2.ZERO
var mark_hover_forced: bool = false


# ===========================================================================
# WAVE 11: THE FIVE SHIFTS
# ===========================================================================
func _shift(lv: int, seed_v: int = 5) -> void:
	if is_instance_valid(StageShell.last_card):
		StageShell.last_card.free()
	StageShell.last = {}
	StageShell.force_level = lv
	stage.rng.seed = seed_v
	stage.shell_retry()
	for i: int in 2:
		await process_frame


func _find(f: Callable) -> int:
	for s: Dictionary in stage.stations:
		if f.call(s):
			return s["idx"]
	return -1


func _payoff_over() -> void:
	var t0: int = Time.get_ticks_msec()
	while not (stage.payoff as Dictionary).is_empty() and Time.get_ticks_msec() - t0 < 8000:
		await process_frame


func _press(k: Key) -> void:
	_key(k, true)
	await process_frame
	await process_frame
	_key(k, false)
	await process_frame


func _head_q(i: int) -> Quaternion:
	var sk: Skeleton3D = (stage.stations[i]["student"] as Node3D).get_meta("skeleton", null)
	return sk.get_bone_pose_rotation(sk.find_bone("Head")) * sk.get_bone_pose_rotation(sk.find_bone("Torso"))


func _sheet_text() -> String:
	var out: String = ""
	for n: Node in (stage.sheet as Node).find_children("*", "Label", true, false):
		if not n.is_queued_for_deletion():
			out += (n as Label).text + "\n"
	return out


func _wave11() -> void:
	await _payoff_over()
	for lv: int in range(1, 6):
		await _shift(lv)
		var cfg: Dictionary = stage.rules()
		var kinds: Array = []
		var swaps: Array = []
		var typos: Array = []
		var decoys: Array = []
		for s: Dictionary in stage.stations:
			if s["is_cheater"] and not kinds.has(s["tell"]):
				kinds.append(s["tell"])
			var bad_name: bool = s["name"] != s["list_name"]
			var bad_code: bool = s["code"] != s["list_code"]
			if bad_name and bad_code:
				swaps.append(s)
			elif bad_name or bad_code:
				typos.append(s)
			if s["decoy"]:
				decoys.append(s)
		kinds.sort()
		var cheats: int = (stage.stations as Array).filter(func(s: Dictionary) -> bool: return s["is_cheater"]).size()
		_check((stage.stations as Array).size() == (12 if lv == 1 else 16) and cheats == int(stage.cheat_count()) and cheats >= int(stage.need_caught()), "shift %d: %d desks, %d cheats" % [lv, stage.stations.size(), cheats])
		_check(kinds == KINDS[lv], "shift %d: its kinds of cheating %s" % [lv, str(kinds)])
		_check(is_equal_approx(float(stage.tell_scale()), [1.3, 1.15, 1.0, 0.9, 0.8][lv - 1]), "shift %d: its tell length" % lv)
		_check(swaps.size() == (2 if lv >= 4 else 0) and typos.size() == (1 if lv >= 4 else 0) and decoys.size() == (1 if lv == 5 else 0), "shift %d: swaps %d, typing errors %d, decoys %d" % [lv, swaps.size(), typos.size(), decoys.size()])
		if lv >= 4:
			_check(swaps[0]["name"] == swaps[1]["list_name"] and swaps[1]["code"] == swaps[0]["list_code"] and swaps[0]["is_cheater"] and not typos[0]["is_cheater"], "shift %d: the two sit in each other's seats; the typing error is innocent" % lv)
		if lv == 5:
			_check(not decoys[0]["is_cheater"], "the decoy is innocent")
		_check((stage.sheet as Control).visible and _sheet_text().contains(String(cfg["rule"])) and _sheet_text().contains("CA %d" % lv) and _sheet_text().contains("DANH SÁCH") == (lv >= 4), "shift %d: the sheet shows itself with the new rule" % lv)
		# a pass: every cheat booked until the shift has enough
		for s: Dictionary in stage.stations:
			if s["is_cheater"] and int(stage.caught) < int(stage.need_caught()):
				stage._book(int(s["idx"]), false, int(s["tell"]) == 5)
		_check(not stage.is_stage_ended, "shift %d: the last booking plays before the card" % lv)
		await _payoff_over()
		_check(stage.is_stage_ended and String(StageShell.last.get("result", "")) == "win" and int(StageShell.last.get("level", 0)) == lv and int(stage.reputation) == 100, "shift %d: a pass through StageShell (%s)" % [lv, str(StageShell.last.get("result", ""))])
		# a fail: innocents booked until the Uy tín is gone
		await _shift(lv)
		_check(not stage.is_stage_ended and int(stage.caught) == 0 and int(stage.reputation) == 100 and is_equal_approx(float(stage.cctv_left), 20.0), "shift %d: shell_retry starts it again" % lv)
		for s: Dictionary in stage.stations:
			if not s["is_cheater"] and not s["decoy"] and int(stage.reputation) > 0:
				stage._book(int(s["idx"]), true)
		await _payoff_over()
		_check(stage.is_stage_ended and String(StageShell.last.get("result", "")) == "fail" and int(stage.wrong_books) == 3, "shift %d: a fail through StageShell after three wrongful bookings" % lv)
	await _payoff_checks()
	await _hud_checks()
	await _swap_and_decoy()
	await _sims()
	_finish()


func _payoff_checks() -> void:
	await _shift(1)
	var alt: int = _find(func(s: Dictionary) -> bool: return s["is_cheater"])
	var st: Dictionary = stage.stations[alt]
	var m: StandardMaterial3D = st["monitor_mat"]
	var tex: Texture2D = m.albedo_texture
	stage._set_tell_visual(st, true)
	_check(m.albedo_texture == null and m.albedo_color.g > m.albedo_color.r, "Alt+Tab: the screen turns green")
	stage._set_tell_visual(st, false)
	_check(m.albedo_texture == tex and (tex == null or m.emission == Color.BLACK), "after the Alt+Tab the screen looks like everybody's again")
	StingerAudio.played.clear()
	var cuts: int = stage.payoff_cuts
	var q0: Quaternion = _head_q(alt)
	stage._book(alt, false)
	var left: float = stage.time_left
	_check(int(stage.payoff_cuts) == cuts + 1 and CameraDirector.live() != null and CameraDirector.live().cutting() and Engine.time_scale < 0.9, "a booking: the director's push-in in slow motion")
	var stamped: bool = false
	var f: int = 0
	while not (stage.payoff as Dictionary).is_empty() and f < 2000:
		stamped = stamped or (stage.stamp_label as Label).visible
		_check(is_equal_approx(float(stage.time_left), left), "the exam clock waits") if f % 20 == 0 else null
		await process_frame
		f += 1
	_check(stamped and StingerAudio.played.has("stamp") and (stage.stamp_label as Label).text == "ĐÌNH CHỈ", "... with the stamp")
	_check(q0.angle_to(_head_q(alt)) > 0.4, "... and the head goes down on the desk (%.2f rad)" % q0.angle_to(_head_q(alt)))
	_check(is_equal_approx(Engine.time_scale, 1.0) and (stage.walk_cam as Camera3D).current, "then normal time and the patrol camera")
	_check((stage.card_panel as Control).visible and (stage.card_title_label as Label).text == "THỦ ĐOẠN: Alt+Tab", "the first catch of a kind shows its card")
	var chips: String = ""
	for n: Node in (stage.strip_row as Node).get_children():
		chips += "" if n.is_queued_for_deletion() else (n as Label).text + "|"
	_check(chips == "THỦ ĐOẠN:|Alt+Tab|" and (stage.strip as Control).visible, "... and stays in the strip (%s)" % chips)
	stage._tick_hud(1.6)
	_check(not (stage.card_panel as Control).visible, "the card leaves after 1.5 s")
	stage._book(_find(func(s: Dictionary) -> bool: return s["is_cheater"] and not s["booked"]), false)
	await _payoff_over()
	_check(not (stage.card_panel as Control).visible, "a second catch of the kind shows no card")
	# fix round M1: still at that desk, the prompt comes back after the booking, and after the CCTV closes
	stage.proctor.global_position = (stage.stations[alt]["node"] as Node3D).global_position + Vector3(0.0, 0.85, 0.7)
	for back: String in ["a booking", "the CCTV"]:
		if back == "a booking":
			stage._payoff_begin(stage.stations[alt], true, Callable())
			await _payoff_over()
		else:
			stage._toggle_cctv()
			stage._toggle_cctv()
		await process_frame
		await process_frame
		_check((stage.prompt_panel as Control).visible and int(stage.current_idx) == alt and (stage.prompt_label as Label).text.contains("ĐÃ LẬP BIÊN BẢN"), "the desk's prompt is back after %s" % back)
	# wrongful: the room looks
	var bad: int = _find(func(s: Dictionary) -> bool: return not s["is_cheater"])
	var other: int = _find(func(s: Dictionary) -> bool: return not s["is_cheater"] and s["idx"] != bad and absf((s["node"] as Node3D).position.x) > 2.0)
	stage.proctor.global_position = Vector3(0.0, 0.85, 0.0)
	q0 = _head_q(other)
	stage._book(bad, true)
	for i: int in 5000:
		if (stage.payoff as Dictionary).is_empty() or q0.angle_to(_head_q(other)) > 0.5:
			break
		await process_frame
	_check(q0.angle_to(_head_q(other)) > 0.5, "a wrongful booking: the room turns to look")
	await _payoff_over()


## Fix round S1: the sheet open next to a desk, on foot and in the CCTV view, the photo log full: nothing covers anything,
## the bottom panels stay at the bottom, and every desk's prompt is one line.
func _layouts(lv: int) -> void:
	await _shift(lv)
	for i: int in int(stage.max_photos()):
		stage._take_photo(i)
	var h: float = root.get_visible_rect().size.y
	for cctv: bool in [false, true]:
		if cctv:
			stage._toggle_cctv()
		var where: String = "shift %d, %s" % [lv, "CCTV" if cctv else "on foot"]
		for i: int in (stage.stations as Array).size():
			for booked: bool in [false, true]:
				stage.stations[i]["booked"] = booked
				stage.prompt_label.text = stage._desk_prompt(i, cctv)
				stage.prompt_panel.visible = true
				HudSlots.layout_now()
				_check((stage.prompt_label as Label).get_line_count() == 1, "%s: a one-line prompt (%s)" % [where, stage.prompt_label.text])
			stage.stations[i]["booked"] = false
		_check((stage.sheet as Control).visible and HudSlots.problems().is_empty(), "%s, the sheet open: no HUD piece covers another: %s" % [where, str(HudSlots.problems())])
		for c: Control in [stage.prompt_panel, stage.hint_label.get_parent()]:
			_check(HudSlots.rect_of(c).position.y > h * 0.75, "%s: %s stays at the bottom %s" % [where, c.name, str(HudSlots.rect_of(c))])
	stage._toggle_cctv()


func _hud_checks() -> void:
	await _shift(2)
	_check((stage.sheet as Control).visible, "the sheet is open at the start")
	await _press(KEY_TAB)
	_check(not (stage.sheet as Control).visible, "[Tab] closes the sheet")
	await _press(KEY_TAB)
	_check((stage.sheet as Control).visible, "[Tab] opens it")
	var modal: CanvasLayer = root.get_node("StageManager").get("modal_layer") as CanvasLayer
	for mod: Key in [KEY_CTRL, KEY_SHIFT]:
		_key(mod, true)
		await process_frame
		await _press(KEY_TAB)
		_key(mod, false)
		await process_frame
		_check((stage.sheet as Control).visible and modal != null and modal.visible, "%s+[Tab] is the stage list, not the sheet" % OS.get_keycode_string(mod))
		if modal != null and modal.visible:
			root.get_node("StageManager").call("toggle_stage_select")
	HudSlots.layout_now()
	_check(HudSlots.problems().is_empty(), "the exam's HUD pieces never cover each other: %s" % str(HudSlots.problems()))
	for lv: int in range(0, 6):
		await _layouts(lv)
	await _shift(2)
	await _press(KEY_C)
	_check(stage.is_cctv and (stage.cctv_panel as Control).visible, "[C] opens the CCTV")
	stage._inspect_station(0)
	var pin: float = stage.cctv_left
	stage.tick(0.1)
	_check(float(stage.cctv_left) < pin, "the battery drains behind an open inspect window too")
	stage._on_close_inspect()
	stage.cctv_left = 0.001
	stage.tick(0.01)
	stage._tick_hud(0.0)
	_check(not stage.is_cctv and (stage.meter_label as Label).text == "CCTV hết pin", "an empty battery closes it: CCTV hết pin")
	await _press(KEY_C)
	_check(not stage.is_cctv, "... and [C] opens nothing any more")


func _swap_and_decoy() -> void:
	# fix round S2: over 60 deals the misprint is a name about half the time, never both, and no desk keeps its name
	var by_name: int = 0
	var desk1: Dictionary = {}
	StageShell.force_level = 4
	for k: int in 60:
		stage.rng.seed = 300 + k
		stage._deal_shift()
		desk1[stage.stations[0]["list_name"]] = true
		var seen: Dictionary = {}
		for s: Dictionary in stage.stations:
			seen[s["name"]] = true
			if s["typo"]:
				_check((s["name"] != s["list_name"]) != (s["code"] != s["list_code"]) and not s["is_cheater"], "a misprint is the name or the code, not both")
				by_name += int(s["name"] != s["list_name"])
		_check(seen.size() == 16, "sixteen different names in the room")
	_check(by_name >= 18 and by_name <= 42, "the misprint is the name about half the time (%d of 60)" % by_name)
	_check(desk1.size() >= 8, "the names move with every deal (desk 1 had %d)" % desk1.size())
	await _shift(4)
	var a: int = _find(func(s: Dictionary) -> bool: return int(s["tell"]) == 5)
	stage._inspect_station(a)
	_check((stage.swap_btn as Button).visible and (stage.confiscate_btn as Button).disabled and (stage.inspect_text as Label).text.contains(String(stage.stations[a]["code"])), "the inspect window shows the tag; no photo, so only [Q]")
	await _press(KEY_Q)
	_check(int(stage.caught) == 1 and int(stage.reputation) == 100, "[Q] books the seat swap without a photo")
	await _payoff_over()
	var ty: int = _find(func(s: Dictionary) -> bool: return s["typo"])
	stage._book(ty, false, true)
	_check(int(stage.wrong_books) == 1 and int(stage.reputation) == 65, "a typing error on the list is no swap: 35 Uy tín")
	await _payoff_over()
	stage._book(_find(func(s: Dictionary) -> bool: return s["is_cheater"] and int(s["tell"]) != 5), false, true)
	_check(int(stage.caught) == 2 and int(stage.reputation) == 55, "a cheat booked for the wrong reason: 10 Uy tín")
	await _payoff_over()
	await _shift(5)
	var d: int = _find(func(s: Dictionary) -> bool: return s["decoy"])
	stage.stations[d]["tell_active"] = true
	stage._take_photo(d)
	stage._inspect_station(d)
	_check(not (stage.confiscate_btn as Button).disabled and (stage.inspect_text as Label).text.contains("không thấy điều nào cấm"), "the decoy's photo opens the booking, and says what it shows")
	stage._on_confiscate_pressed()
	_check(int(stage.wrong_books) == 1 and int(stage.reputation) == 30, "booking the decoy costs double (%d)" % int(stage.reputation))
	await _payoff_over()


## The sloppy bot: tries until it passes, the mean of the fails before the pass.
## A guard only: over 48 seeds the mean still swings by about 0.17, so the floor here is 0.5. The spec's target (at least
## 0.7 on Thường, near 0 on Dễ) is measured by tests/sim_exam_shifts.gd over 160 seeds and more.
func _sims() -> void:
	stage.set_process(false)
	stage.sim = true
	for easy: bool in [false, true]:
		Difficulty.set_easy(easy)
		for lv: int in range(1, 6):
			StageShell.force_level = lv
			var lost: int = 0
			for s: int in SIM_SEEDS:
				for k: int in 8:
					stage.rng.seed = 7919 * (1 + s) + 101 * k + lv
					stage.shell_retry()
					if Bot.new(104729 * (1 + s) + 13 * k + lv).play(stage)["won"]:
						break
					lost += 1
			var mean: float = float(lost) / SIM_SEEDS
			print("  SIM %s shift %d: mean fails %.2f" % ["Dễ" if easy else "Thường", lv, mean])
			_check(mean <= 0.2 if easy else (mean >= 0.5 and mean <= 1.8), "the sloppy bot on %s, shift %d: %.2f" % ["Dễ" if easy else "Thường", lv, mean])
	Difficulty.set_easy(false)
	StageShell.force_level = 0


func _finish() -> void:
	if fails.is_empty():
		print("✅ SUCCESS: EVIDENCE WORKFLOW, PHOTO KEY, THE FIVE SHIFTS, THE BOOKING PAYOFF, DOSSIER, CCTV BATTERY, SWAP AND DECOY ALL WORK")
		quit(0)
	else:
		print("❌ FAILED: %d issues" % fails.size())
		quit(1)
