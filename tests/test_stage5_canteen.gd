# File: res://tests/test_stage5_canteen.gd
# Test headless Màn 5: bot đi bằng phím WASD (parse_input_event) tới quầy lấy khay, bưng tới bàn bạn,
# cân khay bằng Space khi nghiêng, giao 2 đơn, đi tới Cóc Mart và giải combo đúng ngân sách rồi thanh toán.
# Kỳ vọng: không lỗi script, kết thúc THẮNG.
# Wave 9 fix round: the same bot then plays levels 3, 4 and 5 (3 / 3 / 4 tickets in 52 / 48 / 44 s): each must be won
# (reachability), and the rank thresholds rise with the tickets.
# Chạy:  godot --headless --path . --script tests/test_stage5_canteen.gd
extends SceneTree

var stage: Node3D
var frames: int = 0
var started: bool = false
var keys_down: Dictionary = {}
var last_pos: Vector3 = Vector3.ZERO
var stall_frames: int = 0
var sidestep_frames: int = 0
var sidestep_dir: int = 1
var side_tries: int = 0
var free_frames: int = 0
var shop_started: bool = false
const MAX_FRAMES: int = 60 * 60 * 5

func _initialize() -> void:
	for pair: Array in [["StageManager", "res://scripts/StageManager.gd"], ["GameFX", "res://scripts/GameFX.gd"]]:
		if not root.has_node(pair[0]):
			var s: Script = load(pair[1])
			var n: Node = s.new()
			n.name = pair[0]
			root.add_child(n)
	var packed: PackedScene = load("res://scenes/Stage5_Canteen.tscn")
	stage = packed.instantiate()
	root.add_child(stage)
	# Wave 9 interim levels (spec 8.5): tickets 2/2/3/3/4, 60/56/52/48/44 s, Dễ +25 %; free play is level 1
	var lv_ok: bool = int(stage.call("tickets")) == 2 and is_equal_approx(float(stage.call("serve_time")), 60.0)   # the orders themselves: "Giao đơn: 2/2" on the card
	StageShell.force_level = 5
	lv_ok = lv_ok and int(stage.call("tickets")) == 4 and is_equal_approx(float(stage.call("serve_time")), 44.0)
	Difficulty.set_easy(true)
	lv_ok = lv_ok and is_equal_approx(float(stage.call("serve_time")), 55.0)
	Difficulty.set_easy(false)
	lv_ok = lv_ok and is_equal_approx((stage.call("rank_thresholds") as Vector3).x, 1850.0)
	StageShell.force_level = 0
	lv_ok = lv_ok and is_equal_approx((stage.call("rank_thresholds") as Vector3).x, 1250.0)
	if not lv_ok:
		print("❌ FAILED: the interim level numbers")
		quit(1)
		return
	Engine.time_scale = 2.5
	print("--- TEST MÀN 5: BƯNG KHAY OVERCOOKED + CÓC MART COMBO ---")
	started = true

func _set_key(code: int, down: bool) -> void:
	if keys_down.get(code, false) == down:
		return
	keys_down[code] = down
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = down
	Input.parse_input_event(ev)

func _release_all() -> void:
	for code: int in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_SPACE]:
		_set_key(code, false)

func _walk_towards(target: Vector3) -> float:
	var player: CharacterBody3D = stage.get("player")
	var to: Vector3 = target - player.global_position
	to.y = 0.0
	var dist: float = to.length()
	# Chống kẹt: nếu đứng yên quá lâu thì đi ngang 25 frame
	if player.global_position.distance_to(last_pos) < 0.02:
		stall_frames += 1
		free_frames = 0
	else:
		stall_frames = 0
		free_frames += 1
		if free_frames > 240:
			side_tries = 0           # moving freely again: the next block starts with a short sidestep
	last_pos = player.global_position
	if stall_frames > 25 and sidestep_frames <= 0:
		# Wave 9: a growing sidestep, alternating sides (a column or a standing crowd needs more than 0.7 m)
		side_tries += 1
		sidestep_frames = 60 * side_tries
		sidestep_dir = -sidestep_dir
		stall_frames = 0
	var dir: Vector3 = to.normalized()
	if sidestep_frames > 0:
		sidestep_frames -= 1
		dir = Vector3(-dir.z, 0.0, dir.x) * float(sidestep_dir)
	_set_key(KEY_W, dir.z < -0.3)
	_set_key(KEY_S, dir.z > 0.3)
	_set_key(KEY_A, dir.x < -0.3)
	_set_key(KEY_D, dir.x > 0.3)
	return dist

func _bot_serve() -> void:
	var has_tray: bool = stage.get("has_tray")
	var tilt: float = stage.get("tilt")
	if has_tray and absf(tilt) > 55.0:
		# Dừng lại cân khay
		_set_key(KEY_W, false); _set_key(KEY_S, false); _set_key(KEY_A, false); _set_key(KEY_D, false)
		_set_key(KEY_SPACE, true)
		return
	_set_key(KEY_SPACE, false)
	if not has_tray:
		var d: float = _walk_towards(Vector3(-8.0, 0.0, -4.6))
		if d < 1.2:
			stage.call("_interact")
	else:
		var table: Vector3 = stage.call("_current_table")
		# Giao khay từ phía gần (mặt nam bàn) – game chấp nhận trong 2.4 m quanh tâm bàn; bạn bè vẫy ở mặt bắc
		# Wave 9: the back-row tables (z 10, levels 3 to 5) are reached like a player does: along the outer lane beside
		# the rows (x = table.x -/+ 3, between the outer and the inner tables), then in from the side
		var goal: Vector3 = table + Vector3(0.0, 0.0, -2.1)
		var at_table: bool = true
		if table.z >= 9.0:
			var player: CharacterBody3D = stage.get("player")
			var pp: Vector3 = player.global_position
			var lane_x: float = table.x + (-3.0 if table.x < 0.0 else 3.0)
			goal = Vector3(table.x + (-1.9 if table.x < 0.0 else 1.9), 0.0, table.z)
			if pp.z < 9.0:
				at_table = false
				goal = Vector3(lane_x, 0.0, pp.z if absf(pp.x - lane_x) > 0.7 else table.z)
		var d: float = _walk_towards(goal)
		if d < (0.5 if table.z >= 9.0 else 1.0) and at_table:
			stage.call("_interact")

func _bot_to_shop() -> void:
	var d: float = _walk_towards(Vector3(8.0, 0.0, -4.4))
	if d < 1.2:
		stage.call("_interact")

func _bot_shop() -> void:
	if shop_started:
		return
	shop_started = true
	_release_all()
	var budget: int = stage.get("budget")
	var items: Array = stage.get("SHOP_ITEMS")
	var by_id: Dictionary = {}
	for it: Dictionary in items:
		by_id[it["id"]] = it
	var plan: Array[String] = []
	match budget:
		30: plan = ["indomie", "banh_bao", "sting", "tra"]
		40: plan = ["indomie", "banh_bao", "sting", "tra", "keo"]
		_: plan = ["indomie", "banh_bao", "monster"]
	# Thử thêm món vượt ngân sách để kiểm tra từ chối
	stage.call("add_to_basket", by_id["monster"])
	stage.call("add_to_basket", by_id["monster"])
	stage.call("add_to_basket", by_id["monster"])
	var basket: Array = stage.get("basket")
	while basket.size() > 0:
		stage.call("remove_from_basket", 0)
		basket = stage.get("basket")
	# Mua HOÀN TOÀN BẰNG PHÍM: di chuyển con trỏ lưới 4x2 tới từng món, Enter; Backspace thử bỏ 1 món rồi thêm lại; Space trả tiền
	var ids: Array[String] = []
	for it: Dictionary in items:
		ids.append(String(it["id"]))
	for id: String in plan:
		_shop_move_to(ids.find(id))
		_tap_key(KEY_ENTER)
	_tap_key(KEY_BACKSPACE)
	_shop_move_to(ids.find(plan[plan.size() - 1]))
	_tap_key(KEY_ENTER)
	var pay: Button = stage.get("pay_btn")
	print("  budget=%dk plan=%s (bằng phím) pay_enabled=%s totals=%s" % [budget, str(plan), str(not pay.disabled), (stage.get("totals_label") as Label).text])
	_tap_key(KEY_SPACE)

func _tap_key(code: int) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		ev.keycode = code
		ev.pressed = pressed
		stage.call("_unhandled_input", ev)

func _shop_move_to(target: int) -> void:
	var cols: int = 4
	var guard: int = 0
	while int(stage.get("shop_focus_idx")) != target and guard < 12:
		guard += 1
		var cur: int = int(stage.get("shop_focus_idx"))
		if cur / cols != target / cols:
			_tap_key(KEY_DOWN)
		elif cur % cols < target % cols:
			_tap_key(KEY_RIGHT)
		else:
			_tap_key(KEY_LEFT)

func _process(_delta: float) -> bool:
	if not started or stage == null:
		return false
	frames += 1
	var phase: int = stage.get("phase")
	match phase:
		0: _bot_serve()
		1: _bot_to_shop()
		2: _bot_shop()
	if frames % 300 == 0:
		var player: CharacterBody3D = stage.get("player")
		print("  frame %d: phase %d, time_left %.1f, pos (%.1f, %.1f), tray=%s tilt=%.0f orders=%d spills=%d bumps=%d" % [
			frames, phase, stage.get("time_left"), player.global_position.x, player.global_position.z, str(stage.get("has_tray")), stage.get("tilt"), stage.get("orders_done"), stage.get("spills"), stage.get("bumps")])
	if stage.get("is_stage_ended"):
		_release_all()
		var title: String = String(StageShell.last.get("headline", ""))   # Wave 9: the shell's card
		var texts: String = " | ".join(PackedStringArray(StageShell.last.get("texts", [])))
		print("  shell card: %s" % texts)
		print("  Kết thúc sau %d frame: %s" % [frames, title])
		var sm: Node = root.get_node_or_null("StageManager")
		var monsters: int = int(sm.call("item_count", "monster")) if sm else -1
		print("  orders=%d spills=%d bumps=%d monster_in_inventory=%d" % [stage.get("orders_done"), stage.get("spills"), stage.get("bumps"), monsters])
		var want: String = "Giao đơn: %d/%d" % [int(stage.call("tickets")), int(stage.call("tickets"))]
		var lv: int = maxi(1, StageShell.force_level)
		print("  RUN level %d: %s, %s, score %d, rank %s, time left %.1f s" % [lv, title, want, int(StageShell.last.get("score", 0)), String(StageShell.last.get("rank", "")), float(stage.get("time_left"))])
		if not (title == "QUA MÔN!" and texts.contains(want) and (StageShell.last.get("actions", []) as Array).has("[Enter] MÀN TIẾP")):
			print("❌ FAILED: unexpected ending at level %d" % lv)
			StageShell.force_level = 0
			quit(1)
			return true
		if levels_left.is_empty():
			StageShell.force_level = 0
			print("✅ SUCCESS: SERVE + SHOP LOOP COMPLETED WITH A WIN (levels 1, 3, 4, 5)")
			quit(0)
			return true
		_next_level(int(levels_left.pop_front()))
		return false
	if frames >= MAX_FRAMES:
		print("❌ FAILED: timeout in phase %d (level %d)" % [phase, maxi(1, StageShell.force_level)])
		StageShell.force_level = 0
		quit(1)
		return true
	return false


var levels_left: Array = [3, 4, 5]


## The next bot run: a fresh stage at level `lv` (its tickets and serving time), the bot's state reset.
func _next_level(lv: int) -> void:
	stage.queue_free()
	StageShell.force_level = lv
	keys_down.clear()
	stall_frames = 0
	sidestep_frames = 0
	side_tries = 0
	free_frames = 0
	shop_started = false
	frames = 0
	stage = (load("res://scenes/Stage5_Canteen.tscn") as PackedScene).instantiate()
	root.add_child(stage)
	last_pos = Vector3.ZERO
