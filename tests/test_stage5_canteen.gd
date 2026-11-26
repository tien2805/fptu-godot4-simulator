# File: res://tests/test_stage5_canteen.gd
# Test headless Màn 5: bot đi bằng phím WASD (parse_input_event) tới quầy lấy khay, bưng tới bàn bạn,
# cân khay bằng Space khi nghiêng, giao 2 đơn, đi tới Cóc Mart và giải combo đúng ngân sách rồi thanh toán.
# Kỳ vọng: không lỗi script, kết thúc THẮNG.
# Wave 9 fix round: the same bot then plays levels 3, 4 and 5 (3 / 3 / 4 tickets in 52 / 48 / 44 s): each must be won
# (reachability), and the rank thresholds rise with the tickets.
# The bot walks on paths, not straight lines: at each level it builds a walk grid of the hall from the physics world (a
# 0.42 m capsule query per 0.3 m cell: tables, stools, the standing crowds, the campus columns and walls) and walks a BFS
# path to the counter, the table and Cóc Mart; a stall marks the cell ahead blocked and plans again. Every goal must be
# reachable on that grid (a player can always get there). The stage is stepped by hand, one fixed step per physics tick
# (its own _process is off), with the global RNG seeded per level, so the run does not depend on the machine's load.
# Chạy:  godot --headless --path . --script tests/test_stage5_canteen.gd
extends SceneTree

var stage: Node3D
var frames: int = 0
var started: bool = false
var keys_down: Dictionary = {}
var last_pos: Vector3 = Vector3.ZERO
var stall_frames: int = 0
var shop_started: bool = false
const MAX_FRAMES: int = 60 * 60 * 5
# the walk grid (hall coordinates; the hall sits at the origin, as the stage's own distance checks assume)
const CELL: float = 0.3
const GX0: float = -14.4
const GZ0: float = -10.8
const BOT_R: float = 0.42
var gw: int = 0
var gh: int = 0
var blocked: PackedByteArray = PackedByteArray()
var grid_wait: int = 2                 # physics ticks before the grid is built (the bodies are in the space)
var path: PackedVector3Array = PackedVector3Array()
var path_i: int = 0
var path_goal: Vector3 = Vector3(INF, 0.0, INF)
var replans: int = 0
var wanted_move: bool = false          # the bot held a direction last tick (a stall only counts then)
var unreachable: String = ""

func _initialize() -> void:
	for pair: Array in [["StageManager", "res://scripts/StageManager.gd"], ["GameFX", "res://scripts/GameFX.gd"]]:
		if not root.has_node(pair[0]):
			var s: Script = load(pair[1])
			var n: Node = s.new()
			n.name = pair[0]
			root.add_child(n)
	var packed: PackedScene = load("res://scenes/Stage5_Canteen.tscn")
	seed(5501)
	stage = packed.instantiate()
	root.add_child(stage)
	stage.set_process(false)                # stepped by _physics_process, one fixed step a tick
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
	Input.flush_buffered_events()           # the stage reads Input.is_key_pressed in the same tick

func _release_all() -> void:
	for code: int in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_SPACE]:
		_set_key(code, false)

## The walk grid from the physics world: a cell is blocked when a BOT_R capsule (0.2 to 1.6 m high, above the floor)
## there touches a static body other than the player.
func _build_grid() -> void:
	gw = int(round(-GX0 * 2.0 / CELL)) + 1
	gh = int(round(-GZ0 * 2.0 / CELL)) + 1
	blocked = PackedByteArray()
	blocked.resize(gw * gh)
	var space: PhysicsDirectSpaceState3D = stage.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = BOT_R
	cap.height = 1.4
	q.shape = cap
	q.collide_with_areas = false
	q.exclude = [(stage.get("player") as CharacterBody3D).get_rid()]
	var n_blocked: int = 0
	for z: int in gh:
		for x: int in gw:
			q.transform = Transform3D(Basis.IDENTITY, Vector3(GX0 + x * CELL, 0.9, GZ0 + z * CELL))
			var hit: bool = not space.intersect_shape(q, 1).is_empty()
			blocked[z * gw + x] = 1 if hit else 0
			n_blocked += 1 if hit else 0
	print("  walk grid %dx%d, %d of %d cells blocked" % [gw, gh, n_blocked, gw * gh])


func _cell_of(p: Vector3) -> int:
	var x: int = clampi(int(round((p.x - GX0) / CELL)), 0, gw - 1)
	var z: int = clampi(int(round((p.z - GZ0) / CELL)), 0, gh - 1)
	return z * gw + x


func _cell_pos(c: int) -> Vector3:
	return Vector3(GX0 + float(c % gw) * CELL, 0.0, GZ0 + float(c / gw) * CELL)


## BFS on the 8-connected grid (no corner cutting) from `from` to the nearest cell within `radius` of `goal`.
func _plan(from: Vector3, goal: Vector3, radius: float) -> PackedVector3Array:
	var start: int = _cell_of(from)
	var prev := PackedInt32Array()
	prev.resize(gw * gh)
	prev.fill(-1)
	prev[start] = start
	var queue := PackedInt32Array([start])
	var head: int = 0
	var found: int = -1
	var g2 := Vector2(goal.x, goal.z)
	while head < queue.size():
		var c: int = queue[head]
		head += 1
		var cp: Vector3 = _cell_pos(c)
		if Vector2(cp.x, cp.z).distance_to(g2) <= radius and blocked[c] == 0:
			found = c
			break
		var cx: int = c % gw
		var cz: int = c / gw
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
			var nx: int = cx + d.x
			var nz: int = cz + d.y
			if nx < 0 or nz < 0 or nx >= gw or nz >= gh:
				continue
			var nc: int = nz * gw + nx
			if prev[nc] != -1 or blocked[nc] != 0:
				continue
			if d.x != 0 and d.y != 0 and (blocked[cz * gw + nx] != 0 or blocked[nz * gw + cx] != 0):
				continue
			prev[nc] = c
			queue.append(nc)
	var out := PackedVector3Array()
	if found < 0:
		return out
	var c2: int = found
	while c2 != start:
		out.append(_cell_pos(c2))
		c2 = prev[c2]
	out.reverse()
	return out


## Walks the planned path towards a goal area (a circle of `radius` around `goal`); returns the distance to `goal`.
func _walk_to(goal: Vector3, radius: float) -> float:
	var player: CharacterBody3D = stage.get("player")
	var pp: Vector3 = player.global_position
	var dist: float = Vector2(goal.x - pp.x, goal.z - pp.z).length()
	if wanted_move and pp.distance_to(last_pos) < 0.01:
		stall_frames += 1
	else:
		stall_frames = 0
	last_pos = pp
	if stall_frames > 30 and path_i < path.size():
		# the grid let a corner through that the capsule cannot pass: block the cell ahead and plan again
		blocked[_cell_of(path[path_i])] = 1
		path = PackedVector3Array()
		stall_frames = 0
		replans += 1
	if path.is_empty() or not goal.is_equal_approx(path_goal):
		path = _plan(pp, goal, radius)
		path_i = 0
		path_goal = goal
		if path.is_empty() and dist > radius:
			unreachable = "no path from (%.1f, %.1f) to (%.1f, %.1f)" % [pp.x, pp.z, goal.x, goal.z]
	while path_i < path.size() - 1 and Vector2(path[path_i].x - pp.x, path[path_i].z - pp.z).length() < 0.22:
		path_i += 1
	var target: Vector3 = path[path_i] if path_i < path.size() else goal
	var to := Vector3(target.x - pp.x, 0.0, target.z - pp.z)
	if path_i >= path.size() - 1 and to.length() < 0.12:
		to = Vector3.ZERO
	var dir: Vector3 = to.normalized()
	wanted_move = dir != Vector3.ZERO
	_set_key(KEY_W, dir.z < -0.38)
	_set_key(KEY_S, dir.z > 0.38)
	_set_key(KEY_A, dir.x < -0.38)
	_set_key(KEY_D, dir.x > 0.38)
	return dist


func _bot_serve() -> void:
	var has_tray: bool = stage.get("has_tray")
	var tilt: float = stage.get("tilt")
	if has_tray and absf(tilt) > 55.0:
		# Dừng lại cân khay
		_set_key(KEY_W, false); _set_key(KEY_S, false); _set_key(KEY_A, false); _set_key(KEY_D, false)
		_set_key(KEY_SPACE, true)
		wanted_move = false
		return
	_set_key(KEY_SPACE, false)
	if not has_tray:
		# the stage takes the tray within 2.8 m of COUNTER_FRONT
		if _walk_to(stage.get("COUNTER_FRONT"), 2.3) < 2.6:
			stage.call("_interact")
	else:
		# the stage takes the delivery within 2.4 m of the table's centre (any side the bot can stand on)
		if _walk_to(stage.call("_current_table"), 2.0) < 2.25:
			stage.call("_interact")

func _bot_to_shop() -> void:
	# the stage opens Cóc Mart within 3.0 m of SHOP_FRONT
	if _walk_to(stage.get("SHOP_FRONT"), 2.4) < 2.8:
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

func _physics_process(delta: float) -> bool:
	if not started or stage == null:
		return false
	if grid_wait > 0:
		grid_wait -= 1
		if grid_wait == 0:
			_build_grid()
			# every goal of the level must be reachable from the start (a player can always get there)
			var start: Vector3 = (stage.get("player") as CharacterBody3D).global_position
			var goals: Array = [[stage.get("COUNTER_FRONT"), 2.3], [stage.get("SHOP_FRONT"), 2.4]]
			for o: Dictionary in stage.get("orders"):
				goals.append([(stage.get("table_spots") as Dictionary).get(o["table"], o["table"]), 2.0])
			for gl: Array in goals:
				if _plan(start, gl[0], gl[1]).is_empty():
					print("❌ FAILED: level %d: %s cannot be reached" % [maxi(1, StageShell.force_level), str(gl[0])])
					quit(1)
					return true
		return false
	frames += 1
	var phase: int = stage.get("phase")
	match phase:
		0: _bot_serve()
		1: _bot_to_shop()
		2: _bot_shop()
	if unreachable != "":
		print("❌ FAILED: level %d: %s" % [maxi(1, StageShell.force_level), unreachable])
		quit(1)
		return true
	stage.call("_process", delta)
	if frames % 300 == 0:
		var player: CharacterBody3D = stage.get("player")
		print("  tick %d: phase %d, time_left %.1f, pos (%.1f, %.1f), tray=%s tilt=%.0f orders=%d spills=%d bumps=%d replans=%d" % [
			frames, phase, stage.get("time_left"), player.global_position.x, player.global_position.z, str(stage.get("has_tray")), stage.get("tilt"), stage.get("orders_done"), stage.get("spills"), stage.get("bumps"), replans])
	if stage.get("is_stage_ended"):
		_release_all()
		var title: String = String(StageShell.last.get("headline", ""))   # Wave 9: the shell's card
		var texts: String = " | ".join(PackedStringArray(StageShell.last.get("texts", [])))
		print("  shell card: %s" % texts)
		print("  Kết thúc sau %d tick: %s" % [frames, title])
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
	_release_all()
	keys_down.clear()
	stall_frames = 0
	wanted_move = false
	shop_started = false
	frames = 0
	path = PackedVector3Array()
	path_goal = Vector3(INF, 0.0, INF)
	replans = 0
	grid_wait = 2
	seed(5501 + lv * 97)
	stage = (load("res://scenes/Stage5_Canteen.tscn") as PackedScene).instantiate()
	root.add_child(stage)
	stage.set_process(false)
	last_pos = Vector3.ZERO
