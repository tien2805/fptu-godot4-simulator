# File: res://scripts/story/SideDelivery.gd
# Free-roam delivery runs (plan 2026-11-01-w4-endings.md T5c): pick the order up at the start spot, then ride it to each
# drop in turn (a tall beam over the next drop, the HUD with the time, the drop count, the distance and the direction in
# words). Within DROP_M of a drop: delivered, a customer's line as a toast. Every crash of the bike spills the order:
# +CRASH_PENALTY_S. Rank against the par (the straight-line legs at PAR_SPEED m/s plus PAR_EXTRA_S) x RANK_K; past
# LIMIT_K x par the customers cancel (given up). Roads only: the drops sit on the measured Day 2 roads.
#   giao_com  "Cơm tấm giao tận nơi": from the Đỗ Thế Diện plaza, two drops (Đường số 20, the Y junction).
#   giao_dem  "Bánh mì nửa đêm": from the south end of the Rạch Hầm bridge, three drops up Nguyễn Xiển and into the loop.
# API: like SideRace: setup({"roam", "id"}), start(), advance(dt) (auto_tick false in tests), stop(); target(), leg;
#   signals started(id), finished(id, result {"rank", "time", "raw", "crashes"}), failed(id, reason "time").
# w5-side T2 (plan 2026-11-03-w5-side.md): guided like the Day 2 chase: route_course(id) is a DriftCourse on the measured
# roads from the start through every drop (ROUTE_PTS), a RouteGuide shows its chevrons on the road, the next-turn panel and
# the route on the radar; each drop gets a low gold ring with a parcel over it (no tall beam); the HUD reads the distance
# along the route ("Còn 240 m") instead of compass words. drop_s[i] = the route's s at drop i; s_p = the player on it.
# w10-world2 (spec 11.1): two more runs at the two ends of the map.
#   giao_tra_sua  "Trà sữa cho cả tầng": from the VinMall plaza (its kerb on Đường Hải Đăng in front of the entrance,
#                 (3578.1, -113.9): the spec's (3568, -231) is inside the mall's footprint) to the kerb before the BE6, BE7 and BE2
#                 lobbies (the road point nearest each of BE6Site.intercoms(), measured; in this order the route never turns
#                 back, and BE2's kerb is the end of its cul-de-sac, so the run ends there); the route is RoadNav's, leg by
#                 leg, resampled every DENSE_M (a long straight between two corners bowed 6 m off the road into the verge
#                 palms on the spline), and the par runs x the run's par_k (its roads go round the towers).
#   giao_campus   "Chạy tài liệu cho thầy": on foot from the canteen to room 311's courtyard face, the Lab 402 door and the
#                 main gate along CAMPUS_PATH (campus plot u, v through FPTUCampusBuilder.real_plot_transform(), measured
#                 clear of the courtyard's toad, the lobby desk and the gate booth); par at the run's par_speed (the
#                 sprint, the stamina and the jog between); mounting the bike fails it ("on_bike"). The gate drop sits 2.7 m
#                 inside the gate so its ring stays clear of the cine_d1_intro stage box (it reached 1.4 m into it).
# Thường (w10-world2, the side bar: the sloppy bot fails at least 0.7 times before a delivered run; the bike bot rode
# every old run at about half the par without a crash, so no time limit could do it): the order on the bike rides loose.
# `cargo` (the HUD's "Hàng 80%") starts at 1; a hard corner (the bike's lateral acceleration, speed x yaw rate, past
# LAT_SAFE m/s2) and a hard stop (past BRAKE_SAFE) slosh it away at SLOSH_K x the run's "slosh" per m/s2 above per
# second, a crash takes CRASH_SPILL; at 0 the order is spilled ("spilled"). Take the corners gently and it arrives whole.
# "slosh" is how loose each order rides, tuned on tests/sim_side_delivery.gd so that a rider who brakes late from about
# 27 m/s spills it (the wide night roads of giao_dem ask little braking, the long milk-tea route a lot). The foot run carries
# papers (no cargo) against the exam: on Thường its deadline is LIMIT_K_FOOT_NORMAL x par (the HUD's "Hạn 0:48"), drawn in
# by foot_perk() for the sprint perks: they make the sloppy runner about 2.2 % quicker (time / par 1.066 -> 1.043 over
# 16 seeds with no deadline) and the deadline sits on his time, so the whole perk term made every perks-on run fail and
# none of it nearly halved the fails (1.31 off, 0.44 on); FOOT_PERK_K puts the perks-on deadline on the same share.
# Dễ: no cargo, LIMIT_K.
class_name SideDelivery
extends Node3D

signal started(id: String)
signal delivered(id: String, index: int)
signal finished(id: String, result: Dictionary)
signal failed(id: String, reason: String)

const GameFXScript = preload("res://scripts/GameFX.gd")
const RUNS: Dictionary = {
	"giao_com": {"title": "Cơm tấm giao tận nơi", "at": Vector2(1736.0, 48.6), "night": false, "slosh": 1.55,
		"drops": [Vector2(1932.0, -159.0), Vector2(2034.0, -155.0)],
		"lines": ["Khách: Cơm tấm sườn bì chả, thêm mỡ hành. Cảm ơn em nha!", "Khách: Ủa sao tới nhanh vậy? Đánh giá năm sao!"]},
	"giao_dem": {"title": "Bánh mì nửa đêm", "at": Vector2(2134.5, 193.0), "night": true, "slosh": 4.1,
		"drops": [Vector2(2081.7, 12.8), Vector2(1976.0, -107.0), Vector2(1825.0, 24.0)],
		"lines": ["Khách: Bánh mì lúc nửa đêm là chân ái.", "Khách: Thêm pate không em? À giao rồi hả, thôi khỏi.",
			"Khách: Chạy deadline mà có bánh mì là sống rồi!"]},
	"giao_tra_sua": {"title": "Trà sữa cho cả tầng", "at": Vector2(3578.1, -113.9), "night": false, "nav": true, "par_k": 1.4, "slosh": 0.85,
		"drops": [Vector2(3885.2, -433.2), Vector2(4036.5, -450.2), Vector2(3963.2, -330.7)],
		"lines": ["Khách BE6: Trà sữa trân châu đường đen, ít đá. Cả tầng cảm ơn em!", "Khách BE7: Ủa sao có một ly? À, còn tầng bên BE2 nữa hả.",
			"Khách BE2: Ly cuối nè! Năm sao, kèm một lời khen."]},
	"giao_campus": {"title": "Chạy tài liệu cho thầy", "night": false, "foot": true, "par_speed": 5.7,
		"lines": ["Cô giám thị: Đề phòng 311 đây rồi, cảm ơn em.", "Anh trợ giảng: Tài liệu Lab tới kịp, chạy nhanh ghê.",
			"Chú Bảy: Giấy của thầy hả? Để chú đưa liền, giỏi lắm con."]},
}
const ORDER: Array[String] = ["giao_com", "giao_dem", "giao_tra_sua", "giao_campus"]
## giao_campus: the path in the campus plot (u, v), the start in the canteen; CAMPUS_DROPS its indices of the drops.
const CAMPUS_PATH: Array[Vector2] = [Vector2(102.0, 29.5), Vector2(106.0, 32.0), Vector2(121.5, 31.5), Vector2(136.0, 35.0),
	Vector2(145.0, 68.9), Vector2(100.0, 40.0), Vector2(98.0, 33.0), Vector2(85.5, 33.0), Vector2(85.5, 28.5), Vector2(82.0, 26.0),
	Vector2(82.0, 19.5), Vector2(85.5, 18.0), Vector2(85.5, 12.0), Vector2(60.0, 8.0), Vector2(12.0, 8.0), Vector2(8.7, 4.1)]
const CAMPUS_DROPS: Array[int] = [2, 4, 15]
## The rule changes on Thường (Dễ keeps LIMIT_K and no cargo).
const LIMIT_K_NORMAL: float = 2.6
const LIMIT_K_FOOT_NORMAL: float = 1.06
const FOOT_PERK_K: float = 0.05          # the share of the sprint perks (sprint_time x stamina_regen) the foot deadline takes
const DENSE_M: float = 12.0              # a nav route's points at most this far apart (the spline hugs the road)
const T_DEADLINE: String = "Hạn %s"
const LAT_SAFE: float = 7.0
const BRAKE_SAFE: float = 9.0
const SLOSH_K: float = 0.012
const CRASH_SPILL: float = 0.35
const ACC_SMOOTH: float = 8.0           # the accelerations are low-passed at this rate (1/s): no single-frame spike
const T_CARGO: String = "Hàng %d%%"
const T_CARGO_HINT: String = "Hàng dễ đổ: vào cua và phanh nhẹ tay thôi."
const DROP_M: float = 6.0
const PAR_SPEED: float = 14.0
const PAR_EXTRA_S: float = 8.0
const RANK_K: Dictionary = {"S": 1.0, "A": 1.3, "B": 1.7}
const LIMIT_K: float = 2.6
const CRASH_PENALTY_S: float = 5.0
const DIRS: Array[String] = ["Bắc", "Đông Bắc", "Đông", "Đông Nam", "Nam", "Tây Nam", "Tây", "Tây Bắc"]
const GOLD := Color("#F1C40F")
const DROP_PIN_M: float = 4.0
## The road route of each run (map points, x east / z south) and the half width per point: the start, then every drop in
## order on the Day 2 measured roads (DriftCourse's named points and loop).
static var _route_cache: Dictionary = {}
static var _pts_cache: Dictionary = {}       # w10-world2: the computed start and drops of the nav and foot runs

const HUD_S: float = 0.1
var _hud_t: float = 0.0   # HUD refresh countdown (_hud_tick)
var id: String = ""
var roam: Node = null
var auto_tick: bool = true
## idle | running | done | failed
var state: String = "idle"
var t: float = 0.0
var leg: int = 0
var crashes: int = 0
var par_t: float = 0.0
var result: Dictionary = {}
## The drop marker (a gold ring on the road with a parcel over it).
var beacon: Node3D = null
var course: DriftCourse = null
var guide: RouteGuide = null
var use_guide: bool = true
var drop_s := PackedFloat32Array()
var s_p: float = 0.0
var d_p: float = 0.0
var _ray_q := PhysicsRayQueryParameters3D.new()
var hud: CanvasLayer = null
var top_label: Label = null
var _bike: Node = null
## w10-world2: the order on the bike (1 whole, 0 spilled; Thường bike runs only, see the header), its slosh so far.
var cargo: float = 1.0
var sloshed: float = 0.0
var _v_prev: float = 0.0
var _yaw_prev: float = 0.0
var _acc_init: bool = false
var a_lat: float = 0.0
var a_brake: float = 0.0


static func title(rid: String) -> String:
	return String((RUNS.get(rid, {}) as Dictionary).get("title", rid))


static func start_at(rid: String) -> Vector2:
	if rid == "giao_campus":
		return foot_path(rid)[0]
	return (RUNS.get(rid, {}) as Dictionary).get("at", Vector2.ZERO)


static func drops(rid: String) -> Array:
	if rid == "giao_campus":
		var fp: Array[Vector2] = foot_path(rid)
		var out2: Array = []
		for i: int in CAMPUS_DROPS:
			out2.append(fp[i])
		return out2
	return (RUNS.get(rid, {}) as Dictionary).get("drops", [])


## A run on foot (no bike: mounting fails it).
static func is_foot(rid: String) -> bool:
	return bool((RUNS.get(rid, {}) as Dictionary).get("foot", false))


## giao_campus: CAMPUS_PATH on the map (x, z); [] for the other runs.
static func foot_path(rid: String) -> Array[Vector2]:
	var out: Array[Vector2] = []
	if rid != "giao_campus":
		return out
	var key: String = rid + "_path"
	if not _pts_cache.has(key):
		var xf: Transform3D = FPTUCampusBuilder.real_plot_transform()
		for l: Vector2 in CAMPUS_PATH:
			var w: Vector3 = xf * Vector3(l.x, 0.0, l.y)
			out.append(Vector2(w.x, w.z))
		_pts_cache[key] = out
	return _pts_cache[key]


## The Thường / Dễ time limit (x par); a foot run's Thường deadline (see the header).
static func limit_k(rid: String = "") -> float:
	if is_foot(rid) and not Difficulty.easy:
		return LIMIT_K_FOOT_NORMAL / foot_perk()
	return float(Difficulty.pick(LIMIT_K_NORMAL, LIMIT_K))


## The foot deadline's perk term: 1 with the perks off, about 1.023 with every sprint perk.
static func foot_perk() -> float:
	return 1.0 + FOOT_PERK_K * (Perks.mul("sprint_time") * Perks.mul("stamina_regen") - 1.0)




## The cargo rule runs: Thường, a bike run.
static func cargo_on(rid: String) -> bool:
	return not Difficulty.easy and not is_foot(rid)


## The raw route points and half widths of a run: [Array[Vector2], Array[float]].
static func route_points(rid: String) -> Array:
	var pts: Array[Vector2] = []
	var w: Array[float] = []
	match rid:
		"giao_com":
			# the Đỗ Thế Diện plaza, round the hairpin, up Đỗ Thế Diện to Đường số 20 (drop 1), down Đường số 20 to Nguyễn Văn
			# Tăng, east to the Y junction (drop 2)
			var lp: Array[Vector2] = DriftCourse.LOOP_PTS
			for i: int in range(lp.find(start_at(rid)), lp.find(DriftCourse.P_B) + 1):
				pts.append(lp[i])
				w.append(DriftCourse.HW_MAIN if i < DriftCourse.LOOP_SIDE_FROM else DriftCourse.HW_SIDE)
			for p: Vector2 in [Vector2(1954.0, -133.0), DriftCourse.P_LAP, DriftCourse.P_Y]:
				pts.append(p)
				w.append(DriftCourse.HW_SIDE if p.x < 1960.0 else DriftCourse.HW_MAIN)
		"giao_dem":
			# the south end of the Rạch Hầm bridge, north over the deck, up Nguyễn Xiển (drop 1 at Đường Số 21), the Y
			# junction, Nguyễn Văn Tăng to Đường số 20 (drop 2), on into the loop (drop 3)
			for p2: Vector2 in [DriftCourse.RUNOFF_PTS[1], DriftCourse.RUNOFF_PTS[0], DriftCourse.P_GRID, DriftCourse.P_BRIDGE_N]:
				pts.append(p2)
				w.append(DriftCourse.HW_DECK)
			for p3: Vector2 in [DriftCourse.P_J1, DriftCourse.P_Y, DriftCourse.P_LAP, DriftCourse.LOOP_PTS[0], DriftCourse.LOOP_PTS[1],
					DriftCourse.LOOP_PTS[2]]:
				pts.append(p3)
				w.append(DriftCourse.HW_MAIN)
		"giao_tra_sua":
			# RoadNav leg by leg: the plaza, its nearest road, every lobby's kerb in turn
			pts.append(start_at(rid))
			w.append(3.0)
			var nav: RoadNav = RoadNav.of(MapData.load_default())
			var from: Vector2 = start_at(rid)
			for q: Vector2 in drops(rid):
				var leg: PackedVector2Array = nav.route(from, q) if nav else PackedVector2Array([from, q])
				for lp: Vector2 in leg:
					if pts[pts.size() - 1].distance_to(lp) > 0.5:
						pts.append(lp)
						w.append(3.0)
				if pts[pts.size() - 1].distance_to(q) > 0.5:
					pts.append(q)
					w.append(3.0)
				else:
					pts[pts.size() - 1] = q      # the drop itself is the vertex (the DROP_PIN points below find it)
				from = q
			var dense: Array = _dense(pts, w)
			pts = dense[0]
			w = dense[1]
		"giao_campus":
			for fp: Vector2 in foot_path(rid):
				pts.append(fp)
				w.append(1.5)
	# a drop at a junction: points DROP_PIN_M before and after it along the roads, so the route runs through the drop itself
	# (DriftCourse keeps a vertex between short segments as it is) instead of a racing line cutting the corner (giao_campus
	# too: its room 311 drop is the tip of an out-and-back spur, rounded 5.8 m short without the pins)
	var ds: Array = drops(rid)
	var i2: int = pts.size() - 2
	while i2 >= 1:
		if ds.has(pts[i2]):
			var a: Vector2 = pts[i2 - 1]
			var b: Vector2 = pts[i2]
			var e: Vector2 = pts[i2 + 1]
			pts.insert(i2 + 1, b + (e - b).normalized() * minf(DROP_PIN_M, b.distance_to(e) * 0.4))
			w.insert(i2 + 1, w[i2])
			pts.insert(i2, b + (a - b).normalized() * minf(DROP_PIN_M, b.distance_to(a) * 0.4))
			w.insert(i2, w[i2])
		i2 -= 1
	return [pts, w]


## Points inserted along every segment longer than DENSE_M (the originals kept exactly: the drops stay vertices).
static func _dense(pts: Array[Vector2], w: Array[float]) -> Array:
	var op: Array[Vector2] = [pts[0]]
	var ow: Array[float] = [w[0]]
	for i: int in range(1, pts.size()):
		var a: Vector2 = pts[i - 1]
		var b: Vector2 = pts[i]
		var n: int = ceili(a.distance_to(b) / DENSE_M)
		for k: int in range(1, n):
			op.append(a.lerp(b, float(k) / float(n)))
			ow.append(w[i])
		op.append(b)
		ow.append(w[i])
	return [op, ow]


## The run's road route (a DriftCourse from the start to the last drop; built once per run id).
static func route_course(rid: String) -> DriftCourse:
	if _route_cache.has(rid):
		return _route_cache[rid]
	var rw: Array = route_points(rid)
	var pts: Array[Vector2] = rw[0]
	if pts.size() < 2:
		return null
	var c := DriftCourse.new()
	c.build(pts, rw[1], [0, pts.size() - 1] as Array[int], pts.size() - 1)
	_route_cache[rid] = c
	return c


## The route's s at each drop, in order (each searched from the previous one to the end of the route).
static func drops_s(rid: String) -> PackedFloat32Array:
	var c: DriftCourse = route_course(rid)
	var out := PackedFloat32Array()
	var hint: float = 0.0
	for q: Vector2 in drops(rid):
		if c:
			hint = c.project_near(q, (hint + c.total) * 0.5, (c.total - hint) * 0.5 + 4.0).x
		out.append(hint)
	return out


## The par time: the straight-line legs from the start through every drop at PAR_SPEED (a run's "par_speed" on foot),
## plus PAR_EXTRA_S, x the run's "par_k" (1 when it has none).
static func par(rid: String) -> float:
	var p: Vector2 = start_at(rid)
	var d: float = 0.0
	for q: Vector2 in drops(rid):
		d += p.distance_to(q)
		p = q
	var r: Dictionary = RUNS.get(rid, {})
	return (d / float(r.get("par_speed", PAR_SPEED)) + PAR_EXTRA_S) * float(r.get("par_k", 1.0))


static func rank_for(sec: float, par_s: float) -> String:
	for l: String in ["S", "A", "B"]:
		if sec <= par_s * float(RANK_K[l]):
			return l
	return "C"


## The direction from `from` to `to` in words (x east, z south).
static func dir_word(from: Vector2, to: Vector2) -> String:
	var d: Vector2 = to - from
	var ang: float = rad_to_deg(atan2(d.x, -d.y))   # 0 = north (-z), 90 = east (+x)
	var i: int = int(round(fposmod(ang, 360.0) / 45.0)) % 8
	return DIRS[i]


func setup(opts: Dictionary) -> void:
	roam = opts.get("roam", null)
	id = String(opts.get("id", "giao_com"))
	use_guide = bool(opts.get("guide", true))
	name = "SideDelivery_" + id


func start() -> void:
	if not RUNS.has(id) or roam == null:
		_fail("no_course")
		return
	state = "running"
	t = 0.0
	leg = 0
	crashes = 0
	cargo = 1.0
	sloshed = 0.0
	_acc_init = false
	a_lat = 0.0
	a_brake = 0.0
	par_t = par(id)
	_bike = roam.get("bike")
	if _bike and _bike.has_signal("crash_occurred"):
		_bike.connect("crash_occurred", _on_crash)
	course = route_course(id)
	drop_s = drops_s(id)
	s_p = 0.0
	d_p = 0.0
	_follow()
	if use_guide and course != null and _bike is PlayerBike:
		guide = RouteGuide.new()
		guide.name = "DeliveryGuide"
		add_child(guide)
		guide.setup({"path": course, "bike": _bike, "roam": roam, "s_fn": func() -> float: return s_p, "end_s": course.length,
			"floor_fn": floor_at})
		guide.set_active(true)
	_build_hud()
	_place_beacon()
	started.emit(id)


func target() -> Vector2:
	var ds: Array = drops(id)
	return ds[mini(leg, ds.size() - 1)]


func _focus() -> Node3D:
	if bool(roam.get("mounted")):
		return roam.get("bike") as Node3D
	return roam.get("player") as Node3D


func advance(dt: float) -> void:
	if state != "running":
		return
	t += dt
	if t + crashes * CRASH_PENALTY_S > par_t * limit_k(id):
		_fail("time")
		return
	if is_foot(id) and bool(roam.get("mounted")):
		_fail("on_bike")
		return
	if cargo_on(id):
		_slosh(dt)
		if cargo <= 0.0:
			_fail("spilled")
			return
	_follow()
	var f: Node3D = _focus()
	if f != null and f.is_inside_tree():
		var p := Vector2(f.global_position.x, f.global_position.z)
		if p.distance_to(target()) <= DROP_M:
			_deliver()
	_hud_tick(dt)


## The player (on the bike or on foot) on the route: progress s_p and lateral d_p (a wide search when far off the line).
func _follow() -> void:
	if course == null:
		return
	var f: Node3D = _focus()
	if f == null or not f.is_inside_tree():
		return
	var bp := Vector2(f.global_position.x, f.global_position.z)
	var pr: Vector2 = course.project_near(bp, s_p)
	if absf(pr.y) > 25.0:
		var any: Vector2 = course.project_any(bp, s_p)
		if absf(any.y) + 5.0 < absf(pr.y):
			pr = any
	s_p = pr.x
	d_p = pr.y


## Metres left to the next drop: along the route when on it, never less than the straight line.
func dist_left() -> float:
	var f: Node3D = _focus()
	var p: Vector2 = Vector2(f.global_position.x, f.global_position.z) if f and f.is_inside_tree() else target()
	var straight: float = p.distance_to(target())
	if course == null or leg >= drop_s.size() or absf(d_p) > 20.0:
		return straight
	return maxf(drop_s[leg] - s_p, straight)


## Floor height under p for the chevrons and the drop ring (a ray from `up` above to `down` below; not the bike).
func floor_at(p: Vector3, up: float = 3.0, down: float = 6.0) -> Variant:
	if not is_inside_tree():
		return null
	_ray_q.from = p + Vector3(0.0, up, 0.0)
	_ray_q.to = p - Vector3(0.0, down, 0.0)
	if _bike is CollisionObject3D and _ray_q.exclude.is_empty():
		_ray_q.exclude = [(_bike as CollisionObject3D).get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_ray_q)
	if hit.is_empty() or (hit["normal"] as Vector3).y < 0.5:
		return null
	return (hit["position"] as Vector3).y


func _deliver() -> void:
	var lines: Array = (RUNS[id] as Dictionary).get("lines", [])
	if leg < lines.size() and roam and roam.get("story_roam") != null:
		var sr: Node = roam.get("story_roam")
		if sr.has_method("toast"):
			sr.call("toast", String(lines[leg]), "phone_buzz")
	elif leg < lines.size() and roam and roam.has_method("flash_hint"):
		roam.call("flash_hint", String(lines[leg]))   # w8-world: KHÁM PHÁ CAMPUS
	delivered.emit(id, leg)
	leg += 1
	if leg >= drops(id).size():
		_finish()
	else:
		_place_beacon()


func _on_crash() -> void:
	if state == "running":
		crashes += 1
		if cargo_on(id):
			cargo = maxf(0.0, cargo - CRASH_SPILL)


## The slosh of one step on the bike: its lateral acceleration (speed x yaw rate) and its braking, low-passed.
func _slosh(dt: float) -> void:
	if dt <= 0.0 or not bool(roam.get("mounted")) or not (_bike is Node3D) or not (_bike as Node3D).is_inside_tree():
		_acc_init = false
		return
	var b: Node3D = _bike
	var v: float = absf(float(b.get("current_speed_ms")))
	var z: Vector3 = b.global_transform.basis.z
	var yaw: float = atan2(z.x, z.z)
	if not _acc_init:
		_acc_init = true
		_v_prev = v
		_yaw_prev = yaw
		return
	var yr: float = wrapf(yaw - _yaw_prev, -PI, PI) / dt
	var k: float = minf(1.0, dt * ACC_SMOOTH)
	a_lat = lerpf(a_lat, absf(v * yr), k)
	a_brake = lerpf(a_brake, maxf(0.0, (_v_prev - v) / dt), k)
	_v_prev = v
	_yaw_prev = yaw
	var loss: float = SLOSH_K * float((RUNS[id] as Dictionary).get("slosh", 1.0)) * (maxf(0.0, a_lat - LAT_SAFE) + maxf(0.0, a_brake - BRAKE_SAFE)) * dt
	sloshed += loss
	cargo = maxf(0.0, cargo - loss)


func _finish() -> void:
	state = "done"
	var score_t: float = t + crashes * CRASH_PENALTY_S
	result = {"rank": rank_for(score_t, par_t), "time": snappedf(score_t, 0.1), "raw": snappedf(t, 0.1), "crashes": crashes,
		"cargo": snappedf(cargo, 0.01)}
	_free_beacon()
	_guide_off()
	finished.emit(id, result)


func _fail(reason: String) -> void:
	if state in ["done", "failed"]:
		return
	state = "failed"
	_free_beacon()
	_guide_off()
	failed.emit(id, reason)


func _guide_off() -> void:
	if guide and is_instance_valid(guide):
		guide.set_active(false)
		guide.queue_free()
	guide = null


func stop() -> void:
	if _bike and is_instance_valid(_bike) and _bike.is_connected("crash_occurred", _on_crash):
		_bike.disconnect("crash_occurred", _on_crash)
	_free_beacon()
	_guide_off()
	if hud:
		hud.queue_free()
		hud = null
	if state == "running":
		state = "idle"


func _place_beacon() -> void:
	_free_beacon()
	if not (roam is Node3D):
		return
	beacon = Node3D.new()
	beacon.name = "DropRing"
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = DROP_M - 0.6
	tm.outer_radius = DROP_M - 0.2
	ring.mesh = tm
	ring.material_override = CineFX._glow_mat(GOLD, 2.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.scale = Vector3(1.0, 0.25, 1.0)
	ring.position.y = 0.08
	beacon.add_child(ring)
	# the parcel: a glowing box floating at head height over the drop
	CineFX._box(beacon, "Parcel", Vector3(0.6, 0.45, 0.6), Vector3(0.0, 1.9, 0.0), CineFX._glow_mat(GOLD, 1.4))
	roam.add_child(beacon)
	var tg: Vector2 = target()
	var fy: Variant = floor_at(Vector3(tg.x, (_focus().global_position.y if _focus() else 0.0) + 2.0, tg.y), 4.0, 10.0)
	beacon.global_position = Vector3(tg.x, float(fy) if fy is float else 0.0, tg.y)


func _free_beacon() -> void:
	if beacon and is_instance_valid(beacon):
		beacon.queue_free()
	beacon = null


func _build_hud() -> void:
	hud = CanvasLayer.new()
	hud.name = "DeliveryHUD"
	hud.layer = 40
	add_child(hud)
	top_label = GameFXScript.make_label("", 22, Color("#F1C40F"))
	top_label.name = "Top"
	top_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	hud.add_child(top_label)
	# Wave 7 (stream hud): a HudSlots claim of the top-centre stack, under the HP / bike panel of the activity (it used
	# to sit at y 18 on top of that panel)
	HudSlots.claim(top_label, HudSlots.TOP_CENTER, 2, {"fit": true})
	_hud_text()



## The HUD line at HUD_S (about 10 Hz), not every frame (the first call shows it at once).
func _hud_tick(dt: float) -> void:
	_hud_t -= dt
	if _hud_t > 0.0:
		return
	_hud_t = HUD_S
	_hud_text()


func _hud_text() -> void:
	if top_label == null or roam == null:
		return
	top_label.text = "%s   %s   Điểm giao %d/%d   Còn %d m" % [title(id).to_upper(), SideRace.time_text(t),
		mini(leg + 1, drops(id).size()), drops(id).size(), int(dist_left())]
	if cargo_on(id):
		top_label.text += "   " + T_CARGO % int(ceil(cargo * 100.0))
	if is_foot(id) and not Difficulty.easy:
		top_label.text += "   " + T_DEADLINE % SideRace.time_text(maxf(0.0, par_t * limit_k(id) - t))
	if crashes > 0:
		top_label.text += "   Đổ hàng x%d" % crashes


func texts() -> Array[String]:
	var out: Array[String] = []
	if top_label:
		out.append(top_label.text)
	return out


func _process(delta: float) -> void:
	if auto_tick:
		advance(delta)


func _exit_tree() -> void:
	stop()
