# File: res://tests/support/stage5_bot.gd
# The bots of Màn 5 (scripts/Stage5_Canteen.gd), used by tests/test_stage5_canteen.gd and tests/sim_stage5_canteen.gd.
#   var bot := Bot.new(stage, seed, clean)     after two physics frames (the hall's bodies are in the space)
#   bot.unreachable_goals() -> String          "" when the counter, every table of the shift and Cóc Mart can be reached
#   each step:  bot.step(dt); stage._process(dt)
# The bot walks on paths, not straight lines: a walk grid of the hall from the physics world (a 0.42 m capsule query per
# 0.3 m cell: tables, stools, the standing crowds, the campus columns and walls) and BFS paths on it; a stall marks the
# cell ahead blocked and plans again. It presses nothing: stage.bot carries the direction, [Shift] and [Space].
# The sloppy bot (Q6 standard): sees the tray's tilt late (at 60 to 92 of 100, 0.3 s to react), sees 55 % of the walkers
# in its way, reads a note right 85 % of the time, takes 0.25 to 0.6 s at every counter and table, walks carefully with
# soup or a stack on half of its trips, takes a second tray 70 % of the time, solves the shop in 16 to 36 s (level 5: 24
# to 48 s). The clean bot makes none of these mistakes.
extends RefCounted

const CELL: float = 0.3
const GX0: float = -14.4
const GZ0: float = -10.8
const BOT_R: float = 0.42

var st: Node3D
var C: Dictionary = {}                   # the stage's constants (its script is not named: it needs the autoloads)
var clean: bool = false
var rng := RandomNumberGenerator.new()
var gw: int = 0
var gh: int = 0
var blocked: PackedByteArray = PackedByteArray()
var _grid0: PackedByteArray = PackedByteArray()   # as built; a run may block cells it got stuck at
var path: PackedVector3Array = PackedVector3Array()
var path_i: int = 0
var path_goal: Vector3 = Vector3(INF, 0.0, INF)
var last_pos: Vector3 = Vector3.ZERO
var stall: float = 0.0
var wanted_move: bool = false
var unreachable: String = ""
var _wait: float = 0.0
var _brace_at: float = 75.0
var _brace_to: float = 20.0
var _react: float = 0.0
var _bracing: bool = false
var _seen: Dictionary = {}                # walker index -> [bool seen, float until]
var _dodge: float = 0.0
var _careful: bool = false
var _second: bool = false
var _trip: int = -1
var _shop_t: float = -1.0
var t: float = 0.0


func _init(stage: Node3D, seed_v: int, clean_v: bool = false) -> void:
	st = stage
	C = (st.get_script() as Script).get_script_constant_map()
	clean = clean_v
	rng.seed = seed_v
	last_pos = (st.get("player") as Node3D).position


## A new attempt on the same hall (the grid is kept).
func restart(seed_v: int) -> void:
	rng.seed = seed_v
	blocked = _grid0.duplicate()
	path = PackedVector3Array()
	path_goal = Vector3(INF, 0.0, INF)
	stall = 0.0
	wanted_move = false
	unreachable = ""
	_wait = 0.0
	_bracing = false
	_react = 0.0
	_seen.clear()
	_dodge = 0.0
	_trip = -1
	_shop_t = -1.0
	t = 0.0


func build_grid() -> void:
	gw = int(round(-GX0 * 2.0 / CELL)) + 1
	gh = int(round(-GZ0 * 2.0 / CELL)) + 1
	blocked = PackedByteArray()
	blocked.resize(gw * gh)
	var space: PhysicsDirectSpaceState3D = st.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = BOT_R
	cap.height = 1.4
	q.shape = cap
	q.collide_with_areas = false
	q.exclude = [(st.get("player") as CharacterBody3D).get_rid()]
	for z: int in gh:
		for x: int in gw:
			q.transform = Transform3D(Basis.IDENTITY, Vector3(GX0 + x * CELL, 0.9, GZ0 + z * CELL))
			blocked[z * gw + x] = 0 if space.intersect_shape(q, 1).is_empty() else 1
	_grid0 = blocked.duplicate()


func unreachable_goals() -> String:
	var start: Vector3 = (st.get("player") as Node3D).position
	var goals: Array = [[C["COUNTER_FRONT"], 2.3], [C["SHOP_FRONT"], 2.4]]
	for no: int in C["TABLES"]:
		goals.append([st.call("table_pos", no), 2.0])
	for g: Array in goals:
		if _plan(start, g[0], g[1]).is_empty():
			return "%s cannot be reached" % str(g[0])
	return ""


func _cell_of(p: Vector3) -> int:
	return clampi(int(round((p.z - GZ0) / CELL)), 0, gh - 1) * gw + clampi(int(round((p.x - GX0) / CELL)), 0, gw - 1)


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
	if out.is_empty():
		out.append(_cell_pos(found))
	out.reverse()
	return out


## The direction to walk towards a goal area (a circle of `radius` around `goal`).
func _dir_to(goal: Vector3, radius: float, dt: float) -> Vector3:
	var pp: Vector3 = (st.get("player") as Node3D).position
	stall = stall + dt if wanted_move and float(st.get("_mop_t")) <= 0.0 and pp.distance_to(last_pos) < 0.3 * dt else 0.0
	last_pos = pp
	if stall > 0.4 and path_i < path.size():
		blocked[_cell_of(path[path_i])] = 1        # the grid let a corner through that the capsule cannot pass
		path = PackedVector3Array()
		stall = 0.0
	if path.is_empty() or not goal.is_equal_approx(path_goal):
		path = _plan(pp, goal, radius)
		path_i = 0
		path_goal = goal
		if path.is_empty():
			unreachable = "no path from (%.1f, %.1f) to (%.1f, %.1f)" % [pp.x, pp.z, goal.x, goal.z]
			return Vector3.ZERO
	while path_i < path.size() - 1 and Vector2(path[path_i].x - pp.x, path[path_i].z - pp.z).length() < 0.25:
		path_i += 1
	var to := Vector3(path[path_i].x - pp.x, 0.0, path[path_i].z - pp.z)
	return to.normalized() if to.length() > 0.08 else Vector3.ZERO


func _near(goal: Vector3, r: float) -> bool:
	return (st.get("player") as Node3D).position.distance_to(goal) < r


func _pause() -> void:
	_wait = 0.05 if clean else rng.randf_range(0.25, 0.6)


func step(dt: float) -> void:
	t += dt
	var move: Vector3 = Vector3.ZERO
	var brace: bool = false
	var careful: bool = false
	match int(st.get("phase")):
		0:
			var carry: Array = st.get("carry")
			if float(st.get("_cut_t")) > 0.0:
				pass
			elif _wait > 0.0:
				_wait -= dt
				if _wait <= 0.0:
					_act()
			else:
				var goal: Vector3 = C["COUNTER_FRONT"]
				var r: float = 2.3
				if _delivering():
					goal = st.call("table_pos", int((_next_drop()["t"] as Dictionary)["no"]))
					r = 2.0
				if carry.is_empty() and (st.call("_wanted") as Dictionary).is_empty():
					pass                               # nothing to fetch: wait for the next ticket at the counter
				elif _near(goal, r + 0.2):
					_pause()
				else:
					move = _dir_to(goal, r, dt)
			if not carry.is_empty():
				brace = _brace(dt)
				careful = _careful and absf(float(st.get("tilt"))) > 35.0
				if move != Vector3.ZERO and _walker_ahead(move, dt):
					brace = true
		1:
			if _near(C["SHOP_FRONT"], 2.7):
				st.call("_interact")
			else:
				move = _dir_to(C["SHOP_FRONT"], 2.4, dt)
		2:
			if _shop_t < 0.0:
				_shop_t = t + (6.0 if clean else (rng.randf_range(24.0, 48.0) if StageShell.level() >= 5 else rng.randf_range(16.0, 36.0)))
			elif t >= _shop_t:
				buy()
	wanted_move = move != Vector3.ZERO and not brace
	st.set("bot", {"dir": move, "careful": careful, "brace": brace})


## Out with what is carried, unless a second tray is worth waiting for at the counter.
func _delivering() -> bool:
	var carry: Array = st.get("carry")
	if carry.is_empty():
		return false
	if carry.size() < int(st.call("stack_max")) and _second and not (st.call("_wanted") as Dictionary).is_empty() and _near(C["COUNTER_FRONT"], 2.7):
		return false
	return true


## The carried tray with the least time left.
func _next_drop() -> Dictionary:
	var best: Dictionary = {}
	for e: Dictionary in st.get("carry"):
		if best.is_empty() or float((e["t"] as Dictionary)["left"]) < float((best["t"] as Dictionary)["left"]):
			best = e
	return best


func _act() -> void:
	var choice: Dictionary = st.get("choice")
	if not choice.is_empty():
		var right: int = int(choice["right"])
		st.call("_number", right if clean or rng.randf() < 0.85 else (right + 1 + rng.randi() % 2) % 3)
		_new_trip()
		return
	var had: int = (st.get("carry") as Array).size()
	st.call("_interact")
	if not (st.get("choice") as Dictionary).is_empty():
		_wait = 0.6 if clean else rng.randf_range(1.2, 2.4)      # reading the note and the three trays
	elif (st.get("carry") as Array).size() > had:
		_new_trip()


func _new_trip() -> void:
	var heavy: bool = float(st.call("load_k")) > 1.0
	_careful = heavy and (clean or rng.randf() < 0.5)
	_second = clean or rng.randf() < 0.7
	_brace_at = 70.0 if clean else rng.randf_range(60.0, 92.0)


## Stop and brace when the tray leans too far (seen late, 0.3 s to react).
func _brace(dt: float) -> bool:
	var tilt: float = absf(float(st.get("tilt")))
	if _bracing:
		if tilt <= _brace_to:
			_bracing = false
			_brace_at = 70.0 if clean else rng.randf_range(60.0, 92.0)
		return _bracing
	if tilt >= _brace_at:
		_react += dt
		if _react >= (0.05 if clean else 0.3):
			_react = 0.0
			_bracing = true
			_brace_to = 8.0 if clean else rng.randf_range(10.0, 40.0)
	else:
		_react = 0.0
	return _bracing


## A walker in the way within 2 m: seen 55 % of the time (then the bot stands until they pass, 1.2 s at most).
func _walker_ahead(move: Vector3, dt: float) -> bool:
	if _dodge > 0.0:
		_dodge -= dt
		return true
	var pp: Vector3 = (st.get("player") as Node3D).position
	var npcs: Array = st.get("npcs")
	for i: int in npcs.size():
		var to: Vector3 = (npcs[i]["node"] as Node3D).position - pp
		to.y = 0.0
		if to.length() > 2.0 or to.normalized().dot(move) < 0.6:
			continue
		var s: Array = _seen.get(i, [false, -1.0])
		if t > float(s[1]):
			s = [clean or rng.randf() < 0.55, t + 3.0]
			_seen[i] = s
			if bool(s[0]):
				_dodge = 0.7 if clean else rng.randf_range(0.4, 1.2)
				return true
	return false


## The cheapest basket that passes, by brute force, bought with the real keys.
func solutions(budget: int, energy: int, sanity: int) -> Array:
	var out: Array = []
	_search(0, [], budget, energy, sanity, out)
	return out


func _search(from: int, have: Array, budget: int, energy: int, sanity: int, out: Array) -> void:
	var p: int = 0
	var e: int = 0
	var s: int = 0
	for i: int in have:
		p += int(C["SHOP_ITEMS"][i]["price"])
		e += int(C["SHOP_ITEMS"][i]["energy"])
		s += int(C["SHOP_ITEMS"][i]["sanity"])
	if p > budget:
		return
	if e >= energy and s >= sanity:
		out.append(have.duplicate())
	if have.size() >= C["BASKET_MAX"]:
		return
	for i: int in range(from, C["SHOP_ITEMS"].size()):
		_search(i, have + [i], budget, energy, sanity, out)


func buy(prefer: int = 0) -> void:
	var sols: Array = solutions(int(st.get("budget")), int(st.get("target_energy")), int(st.get("target_sanity")))
	for i: int in sols[prefer]:
		_shop_move_to(i)
		_tap(KEY_ENTER)
	_tap(KEY_SPACE)


func _tap(code: int) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		ev.keycode = code
		ev.pressed = pressed
		st.call("_unhandled_input", ev)


func _shop_move_to(target: int) -> void:
	var guard: int = 0
	while int(st.get("shop_focus_idx")) != target and guard < 12:
		guard += 1
		var cur: int = int(st.get("shop_focus_idx"))
		_tap(KEY_DOWN if cur / 4 != target / 4 else (KEY_RIGHT if cur % 4 < target % 4 else KEY_LEFT))
