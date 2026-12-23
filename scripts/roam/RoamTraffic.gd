# File: res://scripts/roam/RoamTraffic.gd
# Xe chạy trong FreeRoam (spec vice-people-and-movement, "Amendment 2026-10-22"): mặc định 25 xe ban ngày (đêm 30 %) –
# xe máy có người lái bake (người PS2 ở Vice City), vài ô tô và xe buýt – chạy theo làn bên phải lòng đường MapData
# (lanes > 0; bỏ đường nội bộ "service", cầu và lô campus), xuất hiện cách người chơi 40-150 m (ngoài tầm camera trước),
# ra ngoài 200 m thì cất đi rồi dùng lại thân xe ở chỗ khác (không dựng lại). Hết làn thì rẽ sang một làn đi ngang trong
# 9 m (đường cong Bezier bậc hai, 60 % tốc độ), không có thì quay đầu sang làn kia của chính đường đó, không có nữa thì lấy
# ứng viên bị loại tốt nhất (ngược chiều gắt / gần hết làn), không có nữa thì cất xe. Nhìn trước: giảm tốc và dừng cách
# STOP_GAP sau xe khác, người đi đường, người chơi hoặc xe người chơi (kích thước vật cản theo hướng của nó). Hàng xe nối
# đuôi chỉ chờ; chỉ vòng xe chờ nhau (kẹt ngã tư) mới bỏ qua xe khác 2 s; chờ người / xe người chơi quá STUCK_S mà ngoài
# tầm camera thì cất xe. Chỗ xuất hiện tránh xe khác, người đi đường, người chơi và xe người chơi. Thân AnimatableBody3D
# nhóm "traffic_obstacle" (xe buýt thêm "slipstream_vehicle"): PlayerBike tông vào thì dùng xử lý va chạm sẵn có. Không
# dùng autoload ở đây.
# Phase W (spec section 3): hit_vehicle – bullets stop a vehicle for good and its rider / driver flees (fleer_fn,
# PedestrianSpawner.spawn_fleer); a rocket launches it, flips it onto its roof with a smoke column. Halted and wrecked
# vehicles stay as obstacles and are recycled after HALT_RECYCLE_S out of view. Stop zones (sầu riêng stink clouds) stop
# every vehicle inside them for a while. Queries for analytic ray tests: active_indices, vehicles_near, vehicle_box.
# w10-world2 (spec 10.2): while the player rides, a police bike within PURSUE_M leaves its lane and chases him off the lane
# (pursuing, still police_state "ride": sirens and counts unchanged) toward police_slot_fn's point (the box-in slots) or a
# point PURSUE_GAP_M behind him; it never gets off while he rides; he gets off: the rider gets off too; outrun beyond
# PURSUE_LOSE_M: the bike stops (WantedDirector sends a fresh one). pursuer_near() is WantedDirector's catch query.
# The chase (review S5): it leaves its lane only with a clear line to him, it stops in a stop zone (a stink cloud, a
# banana) and while he is more than PURSUE_DY_M above or below the road (a deck, a bridge: it rides at ROAD_Y, and
# pursuer_near ignores him there); one ray to its goal at 4 Hz: a wall stops it at once, PURSUE_WALL_S of it and it gives
# up (stops, a fresh bike comes on the lanes), and a bike held by a wall is out of the catch.
# w10-world2 (spec 10.3) the ladder's vehicles, all "pursuers" (pursuer, counted by POLICE_MAX, never civil traffic):
# Kind.DAN_PHONG (a green-yellow scooter at DAN_PHONG_SPEED, a green-uniform rider with a red armband; chases and gets off
# like a police bike, no siren) and Kind.LOA_VAN (the car body with a roof loudspeaker at LOA_VAN_SPEED; never chases,
# never gets off: WantedDirector's observer). spawn_police(kind). Only Kind.POLICE has the siren (police).
class_name RoamTraffic
extends Node3D

enum Kind { MOTO, CAR, BUS, POLICE, DAN_PHONG, LOA_VAN }

const KIND_COUNT: Array[int] = [20, 3, 2]          # mặc định: 20 xe máy, 3 ô tô, 2 xe buýt
const KIND_SIZE: Array = [Vector3(0.7, 1.4, 1.9), Vector3(1.7, 1.5, 3.9), Vector3(2.5, 3.0, 7.5), Vector3(0.7, 1.4, 1.9),
	Vector3(0.7, 1.4, 1.9), Vector3(1.7, 1.5, 3.9)]
const NIGHT_FACTOR: float = 0.3
const SPAWN_MIN: float = 40.0
const SPAWN_MAX: float = 150.0
const INITIAL_MIN: float = 20.0
const DESPAWN: float = 200.0
const LANE_STEP: float = 6.0
const MIN_LANE_LEN: float = 15.0
const EXIT_R: float = 9.0
const EXIT_MIN_LEFT: float = 8.0
const TURN_R: float = 4.0                         # rẽ bắt đầu ~TURN_R m trước điểm vào, vào làn mới TURN_R / 2 m sau nó
const PLOT_GROW: float = 3.0
const SEG_CELL: float = 16.0
const SPAWN_CELL: float = 32.0
const SPAWN_STEP: float = 10.0
const SPAWN_END_CLEAR: float = 8.0
const SPAWN_GAP: float = 14.0
const SPAWN_PEOPLE_GAP: float = 10.0               # chỗ xuất hiện: không người / xe người chơi trong 10 m trước mũi xe
const FALLBACK_SHORT: float = 100.0               # phạt xếp hạng lối ra dự phòng vào làn còn < EXIT_MIN_LEFT m
const WAIT_CHAIN: int = 8                         # số bước tối đa dò chuỗi xe chờ nhau tìm vòng kẹt
const SPAWNS_PER_CHECK: int = 3
const CHECK_EVERY: float = 0.5
const LOOK_EVERY: int = 3
const LOOK_BASE: float = 6.0
const LOOK_PER_MS: float = 1.6
const LAT_PAD: float = 0.5
const STOP_GAP: float = 3.0
const ACCEL: float = 2.5
const BRAKE: float = 7.0
const TURN_FACTOR: float = 0.6
const STUCK_S: float = 5.0
const GHOST_S: float = 2.0
const VIEW_R: float = 160.0
const SPEED_BY_CLASS: Dictionary = {"motorway": 13.0, "primary": 11.0, "secondary": 10.0, "tertiary": 9.0}
const SPEED_DEFAULT: float = 6.5
const BUS_CLASSES: Array[String] = ["motorway", "primary", "secondary", "tertiary"]
# W11 look3 (spec 14.8): what the scooters carry, by their order of building: 7 of 20 (35 %) loaded, two in five an
# underbone. The cars go round CAR_LOOKS every time one comes back into the traffic. Looks only: the kinds, their counts,
# their boxes and the traffic's own random sequence (_rng) do not change.
const MOTO_LOAD_CYCLE: Array[String] = ["box", "", "", "pillion", "", "", "crates", "", "", "jugs", "", "", "tree", "", "glass", "", "", "family", "", ""]
const UNDERBONE_CYCLE: Array[bool] = [false, true, false, false, true]
const CAR_LOOKS: Array[String] = ["taxi", "hatch", "bagac", "van", "hatch"]
const VAN_PAINT := Color("#F3F1EA")
const VAN_STRIPE := Color("#2E9E5B")
const PILLION_LOOK: int = 3                 # SeatedPeople.LOOKS: the student on her phone
const FAMILY_LOOKS: Vector2i = Vector2i(2, 5)   # ... the mother eating behind, the child (a small one) in front
const PILLION_AT := Vector3(0.0, 0.6, 0.62)
const CAR_PAINTS: Array[Color] = [Color("#F4A6C0"), Color("#7FD8D2"), Color("#FFF1B5"), Color("#AFCBFF"), Color("#F2F4F5"), Color("#3A3F44"), Color("#E57373")]
const HELMETS: Array[Color] = [Color("#E74C3C"), Color("#F1C40F"), Color("#FFFFFF"), Color("#0984E3"), Color("#2C3E50")]
const HALT_RECYCLE_S: float = 8.0      # Phase W: a halted / wrecked vehicle out of view this long is recycled
const WRECK_UP: float = 7.0            # Phase W: flipped by an explosion – initial upward speed (m/s)
const WRECK_G: float = 20.0
const RIDER_SIDE_M: float = 1.3        # the rider jumps off this far to the side

signal rider_fled(idx: int, at: Vector3, away_from: Vector3)
const POLICE_PAINT := Color("#F4F6F8")
const POLICE_SPEED: float = 12.0
const POLICE_DISMOUNT_M: float = 15.0       # the rider gets off within this distance of the player
const POLICE_NEAR_M: float = 60.0           # ... or within this one once he stops getting closer (player off the road)
const POLICE_NO_PROGRESS_S: float = 2.0
const POLICE_GIVE_UP_S: float = 20.0        # a bike that has not got closer for this long (looping far away) stops
const POLICE_MAX: int = 8
const PURSUE_M: float = 20.0                # w10-world2: a riding player this close: the bike leaves its lane and chases
const PURSUE_LOSE_M: float = 45.0           # ... outrun beyond this: it stops
const PURSUE_SPEED: float = 15.0            # 54 km/h off the lane (the player bike tops 22.5 m/s)
const PURSUE_DY_M: float = 1.5              # review S5: the player this far above / below the road (a deck, a bridge): no chase
const PURSUE_CHECK_S: float = 0.25          # the 4 Hz wall check of a chasing bike (one ray to its goal)
const PURSUE_WALL_S: float = 2.0            # its way blocked this long: it gives up (stops; a fresh bike comes on the lanes)
const PURSUE_RAY_Y: float = 0.8
const PURSUE_GAP_M: float = 3.5             # no slot: a point this far behind-beside the player
const PURSUE_TURN: float = 3.0              # rad / s
const PURSUE_ACCEL: float = 6.0
const DAN_PHONG_SPEED: float = 11.1         # 40 km/h, on the lanes and in the chase
const DAN_PHONG_PAINT := Color("#B9C93C")
const LOA_VAN_SPEED: float = 6.0
const LOA_VAN_PAINT := Color("#E9E4CF")
const SIREN_MS: int = 166                   # red / blue swap
# OB-D6: traffic lamps. Dark presets light the shared lamp materials (PropBuilder.set_traffic_lamps); cars and buses also
# get a soft additive light pool on the road ahead, drawn only within LAMP_POOL_RANGE of the camera (visibility range).
const DARK_PRESETS: Array[String] = ["night", "sunset", "dawn"]
const LAMP_POOL_RANGE: float = 40.0
const LAMP_POOL_FADE: float = 5.0
const LAMP_POOL_COLOR := Color(1.0, 0.93, 0.76, 0.32)
const LAMP_POOL: Dictionary = {Kind.CAR: [Vector2(3.0, 6.5), -5.3], Kind.BUS: [Vector2(3.4, 7.0), -7.3]}   # [size, centre z]
static var _pool_mat: StandardMaterial3D = null
static var _car_looks: Dictionary = {}      # W11 look3: "look|paint|style" -> PackedScene
var _motos: int = 0
var _car_look: int = 0
static var _pool_meshes: Dictionary = {}

signal police_arrived(idx: int, at: Vector3)
## w8-world (spec 10.1): vehicle index has waited BLOCKED_S behind the player or the bike (once per wait). Reactions shows
## "Tránh ra coi!"; stream sound plays the horn.
signal blocked(index: int, secs: float)
const BLOCKED_S: float = 1.5


class Vehicle:
	var body: AnimatableBody3D
	var idx: int = 0                     # chỉ số trong vehicles
	var kind: int = 0
	var lane: int = -1
	var s: float = 0.0
	var speed: float = 0.0
	var cruise: float = 8.0
	var limit: float = 99.0
	var half_len: float = 1.0
	var half_w: float = 0.4
	var exit: Array = []                 # lối ra đã chọn của làn hiện tại: [làn, s_vào, back]
	var turn_at: float = 0.0             # s bắt đầu rẽ = độ dài làn - back
	var conn: PackedVector2Array = PackedVector2Array()   # Bezier bậc hai [p0, điểm điều khiển, p2] khi đang rẽ
	var conn_t: float = 0.0
	var conn_len: float = 1.0
	var next_lane: int = -1
	var next_s: float = 0.0
	var active: bool = false
	var pos: Vector2 = Vector2.ZERO
	var dir: Vector2 = Vector2(0.0, -1.0)
	var blocked_by: String = ""      # "car" | "ped" | "player" | "bike" | ""
	var blocker: int = -1            # chỉ số xe đang chặn (blocked_by "car"), -1 = không (chỉ số, không giữ tham chiếu vòng)
	var stuck_t: float = 0.0
	var ghost_t: float = 0.0
	var halted: bool = false             # Phase W: shot -> stopped for good, the rider ran away
	var wreck_t: float = -1.0            # Phase W: >= 0 flipped by an explosion, seconds since
	var wreck_from: Transform3D = Transform3D.IDENTITY
	var wreck_roll: float = 1.0          # roll direction (+1 / -1)
	var rider_gone: bool = false
	var idle_t: float = 0.0              # seconds halted / wrecked while out of view
	var police: bool = false             # Phase W police bike (Kind.POLICE): the siren
	var pursuer: bool = false            # w10-world2: any wanted vehicle (POLICE, DAN_PHONG, LOA_VAN): never civil traffic
	var police_state: String = ""        # "ride" toward the player | "parked" (rider got off) | ""
	var pursuing: bool = false           # w10-world2: off the lane, chasing the riding player (police_state stays "ride")
	var wall: bool = false               # review S5: the 4 Hz ray to its goal hit the static world (it waits, then gives up)
	var wall_t: float = 0.0
	var ray_t: float = 0.0
	var best_d: float = INF              # closest distance to the player so far (no-progress dismount)
	var no_prog_t: float = 0.0
	var siren_r: Node3D = null           # cached siren lamps (police)
	var siren_b: Node3D = null
	var look: String = ""                # W11 look3: the scooter's load ("" none) / the car's look (CAR_LOOKS)
	var paint: Color = Color.WHITE
	var used: bool = false
	var pool: MeshInstance3D = null      # OB-D6 light pool (CAR / BUS), null for scooters


var md: MapData
var player: Node3D
var bike: Node3D
var roam: Node
var peds_fn: Callable
var vehicles: Array = []                 # Array[Vehicle]
var lane_pts: Array = []                 # Array[PackedVector2Array]
var lane_cum: Array = []                 # Array[PackedFloat32Array] (độ dài cộng dồn tại mỗi đỉnh)
var lane_len := PackedFloat32Array()
var lane_speed := PackedFloat32Array()
var lane_kinds := PackedByteArray()      # bit 1 << Kind
var lane_road := PackedInt32Array()
var lane_exits: Array = []               # Array của Array[[lane, s]]
var recycled: int = 0
var night: bool = false
var lamps_on: bool = false               # OB-D6: lamps lit (dark time-of-day preset)
var _spawn_hash: Dictionary = {}         # Vector2i -> Array[[lane, s]]
var _rng := RandomNumberGenerator.new()
var _check_t: float = 0.0
var _frame: int = 0
var _rot: int = 0
var stop_zones: Array = []               # Phase W: [Vector2 centre, float radius, float seconds left] (stink clouds)
var fleer_fn: Callable                   # Phase W: (at: Vector3, away_from: Vector3) -> Pedestrian (spawn_fleer)
var police_target_fn: Callable           # Phase W: -> Vector3 where police bikes ride to (WantedDirector.target_pos)
var police_slot_fn: Callable             # w10-world2: (idx) -> Vector2 or null, where a pursuing bike rides (the box-in)
var pursue_starts: int = 0               # w10-world2: tests
var extra_obstacles_fn: Callable         # Phase C: -> Array of look-ahead obstacles (BikeChase bikers, kind "biker")


func setup(map_data: MapData, player_node: Node3D, opts: Dictionary = {}) -> void:
	md = map_data
	player = player_node
	bike = opts.get("bike", null)
	roam = opts.get("roam", null)
	peds_fn = opts.get("peds_fn", Callable())
	_rng.seed = int(opts.get("seed", 77))
	_build_lanes(opts.get("plot", _campus_plot()))
	if lane_pts.is_empty():
		push_warning("RoamTraffic: không có làn xe nào, tắt xe chạy")
		set_physics_process(false)
		return
	var kinds: Array = opts.get("kinds", [])
	if kinds.is_empty():
		for k: int in range(KIND_COUNT.size()):
			for i: int in range(KIND_COUNT[k]):
				kinds.append(k)
	lamps_on = roam != null and is_dark_preset(String(roam.get("tod_preset")))
	for kind: Variant in kinds:
		vehicles.append(_make_vehicle(int(kind)))
	set_night_lamps(lamps_on)
	night = _is_night()
	_fill_initial()


func bodies() -> Array:
	return vehicles.map(func(v: Vehicle) -> AnimatableBody3D: return v.body)


func active_count() -> int:
	return vehicles.filter(func(v: Vehicle) -> bool: return v.active).size()


func lane_count() -> int:
	return lane_pts.size()


static func _campus_plot() -> PackedVector2Array:
	var xf: Transform3D = FPTUCampusBuilder.real_plot_transform()
	var pr: Rect2 = FPTUCampusBuilder.plot_rect().grow(PLOT_GROW)
	var out := PackedVector2Array()
	for c: Vector2 in [pr.position, Vector2(pr.end.x, pr.position.y), pr.end, Vector2(pr.position.x, pr.end.y)]:
		var w: Vector3 = xf * Vector3(c.x, 0.0, c.y)
		out.append(Vector2(w.x, w.z))
	return out


# ===========================================================================
# XE
# ===========================================================================
func _make_vehicle(kind: int) -> Vehicle:
	var c := Vehicle.new()
	c.idx = vehicles.size()
	c.kind = kind
	var size: Vector3 = KIND_SIZE[kind]
	c.half_len = size.z * 0.5
	c.half_w = size.x * 0.5
	var b := AnimatableBody3D.new()
	b.name = "Vehicle_%d" % vehicles.size()
	b.add_to_group("traffic_obstacle")
	if kind == Kind.BUS:
		b.add_to_group("slipstream_vehicle")
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.position = Vector3(0.0, size.y * 0.5, 0.0)
	b.add_child(cs)
	match kind:
		Kind.MOTO:
			var paint: Color = FPTUCampusBuilder.BIKE_PAINTS[_rng.randi() % FPTUCampusBuilder.BIKE_PAINTS.size()]
			c.look = MOTO_LOAD_CYCLE[_motos % MOTO_LOAD_CYCLE.size()]
			var under: bool = UNDERBONE_CYCLE[_motos % UNDERBONE_CYCLE.size()]
			_motos += 1
			var sc: MeshInstance3D = PropBuilder.build_scooter(b, Vector3.ZERO, 0.0, paint, {"baked": true, "name": "Scooter", "traffic_lamps": true, "underbone": under})["root"]
			var ro: Dictionary = {"seed": _rng.randi(), "helmet_color": HELMETS[_rng.randi() % HELMETS.size()]}
			if _rng.randf() < 0.3 and c.look == "":
				ro["backpack"] = true
			var rider: MeshInstance3D = CharacterBuilder.build_baked_rider(b, Vector3(0.0, 0.32, 0.12), ro)
			if c.look != "":
				var lr := RandomNumberGenerator.new()
				lr.seed = 1100 + _motos
				PropBuilder.add_moto_load(sc, c.look, lr)
				_add_passengers(rider, c.look)
		Kind.CAR:
			c.paint = CAR_PAINTS[_rng.randi() % CAR_PAINTS.size()]
		Kind.BUS:
			PropBuilder.build_bus(b, _rng.randf() < 0.5, true)
		Kind.POLICE:
			c.police = true
			c.pursuer = true
			PropBuilder.build_scooter(b, Vector3.ZERO, 0.0, POLICE_PAINT, {"baked": true, "name": "Scooter", "traffic_lamps": true})
			CharacterBuilder.build_baked_rider(b, Vector3(0.0, 0.32, 0.12), {"preset": "cop", "seed": _rng.randi()})
			_add_siren(b)
		Kind.DAN_PHONG:
			c.pursuer = true
			PropBuilder.build_scooter(b, Vector3.ZERO, 0.0, DAN_PHONG_PAINT, {"baked": true, "name": "Scooter", "traffic_lamps": true})
			CharacterBuilder.build_baked_rider(b, Vector3(0.0, 0.32, 0.12), {"preset": "dan_phong", "seed": _rng.randi()})   # street's preset
		Kind.LOA_VAN:
			c.pursuer = true
			PropBuilder.build_van(b, LOA_VAN_PAINT, Color("#C4161C"), "", true)
			_add_loudspeaker(b)
	if LAMP_POOL.has(kind):
		c.pool = _add_lamp_pool(b, kind)
	add_child(b)
	c.body = b
	if kind == Kind.CAR:
		_dress_car(c)
		for look: String in CAR_LOOKS:
			_car_scene(look, c.paint)        # every look behind the load: no bake while the player rides
	BlobShadow.under(b, Vector2(size.x, size.z))  # W10 street
	_park(c)
	return c


## W11 look3: the people behind (and in front of) the rider, hung under his node, so they leave with him when he flees.
## The seated crowd looks (two or three surfaces each, baked once by CrowdImpostors.bake_variant).
func _add_passengers(rider: MeshInstance3D, load: String) -> void:
	var seats: Array = []
	match load:
		"pillion":
			seats = [[PILLION_LOOK, PILLION_AT, 1.0]]
		"family":
			seats = [[FAMILY_LOOKS.x, PILLION_AT + Vector3(0.0, 0.0, -0.04), 1.0], [FAMILY_LOOKS.y, Vector3(0.0, 0.62, -0.3), 0.55]]
	for e: Array in seats:
		var lk: Array = SeatedPeople.prepare(int(e[0]))
		var mi := MeshInstance3D.new()
		mi.name = "Passenger%d" % rider.get_child_count()
		mi.mesh = lk[0]
		mi.transform = rider.transform.affine_inverse() * Transform3D(Basis.from_scale(Vector3.ONE * float(e[2])), e[1]) * (lk[1] as Transform3D)
		mi.visibility_range_end = SeatedPeople.VIS_M
		rider.add_child(mi)


## W11 look3: gives a parked car the next look of CAR_LOOKS. The meshes are baked once per look (the hatchback once per
## paint) and shared, so a car coming back into the traffic costs a few nodes.
func _dress_car(c: Vehicle) -> void:
	var look: String = CAR_LOOKS[_car_look % CAR_LOOKS.size()]
	_car_look += 1
	if look == c.look and c.body.get_node_or_null("CarLook") != null:
		return
	c.look = look
	var old: Node = c.body.get_node_or_null("CarLook")
	if old:
		c.body.remove_child(old)
		old.free()
	var inst: Node3D = _car_scene(look, c.paint).instantiate() as Node3D
	inst.name = "CarLook"
	c.body.add_child(inst)


## The baked car of one look (static cache, built once per look, paint and art style).
static func _car_scene(look: String, paint: Color) -> PackedScene:
	var key: String = "%s|%s|%s|%s" % [look, paint.to_html(false) if look == "hatch" else "", str(CharacterBuilder.ps2), str(CharacterBuilder.toon)]
	if _car_looks.has(key):
		return _car_looks[key]
	var made := Node3D.new()
	match look:
		"taxi":
			PropBuilder.build_taxi(made, StreetNames.DRINKS[2])
		"van":
			PropBuilder.build_van(made, VAN_PAINT, VAN_STRIPE, "%s · %s" % [StreetNames.BUS, StreetNames.BUS_SLOGAN])
		"bagac":
			PropBuilder.build_ba_gac(made)
			CharacterBuilder.build_baked_rider(made, PropBuilder.BA_GAC_SEAT, {"seed": 4117, "preset": "cong_nhan", "name": "Driver"})
		_:
			PropBuilder.build_car(made, paint, true)
	_own_children(made, made)
	var ps := PackedScene.new()
	ps.pack(made)
	made.free()
	_car_looks[key] = ps
	return ps


static func _own_children(n: Node, top: Node) -> void:
	for ch: Node in n.get_children():
		ch.owner = top
		_own_children(ch, top)


## Cất xe: ẩn, tắt xử lý (thân bị gỡ khỏi không gian vật lý), đặt xa dưới đất.
func _park(c: Vehicle) -> void:
	c.active = false
	c.speed = 0.0
	c.blocked_by = ""
	c.blocker = -1
	c.halted = false
	c.wreck_t = -1.0
	c.rider_gone = false
	c.idle_t = 0.0
	c.police_state = ""
	c.pursuing = false
	c.wall = false
	c.wall_t = 0.0
	c.ray_t = 0.0
	var rider: Node3D = c.body.get_node_or_null("Rider") as Node3D
	if rider:
		rider.visible = true
	var smoke: Node = c.body.get_node_or_null("Smoke")
	if smoke:
		c.body.remove_child(smoke)
		smoke.queue_free()
	if c.pool:
		c.pool.visible = lamps_on
	c.body.visible = false
	c.body.process_mode = Node.PROCESS_MODE_DISABLED
	c.body.position = Vector3(0.0, -200.0, 0.0)


func _activate(c: Vehicle, l: int, s: float) -> void:
	if c.kind == Kind.CAR and c.used:
		_dress_car(c)                       # W11 look3: another car than the one that left
	c.used = true
	c.lane = l
	c.s = s
	c.conn = PackedVector2Array()
	_choose_exit(c)
	var f: float = _rng.randf_range(0.85, 1.15) if c.kind == Kind.MOTO else (_rng.randf_range(0.9, 1.05) if c.kind == Kind.CAR else 0.8)
	c.cruise = lane_speed[l] * f
	c.speed = c.cruise * 0.6
	c.limit = 99.0
	c.stuck_t = 0.0
	c.ghost_t = 0.0
	c.blocked_by = ""
	c.blocker = -1
	c.active = true
	c.body.process_mode = Node.PROCESS_MODE_INHERIT
	c.body.visible = true
	_place(c, 1.0)


func _fill_initial() -> void:
	var c3: Vector3 = _center()
	var c2 := Vector2(c3.x, c3.z)
	var target: int = roundi(float(vehicles.size()) * (NIGHT_FACTOR if night else 1.0))
	var active: int = 0
	var people: Array = []
	_append_people(people)
	for c: Vehicle in vehicles:
		if active >= target:
			break
		var spot: Array = _random_spot(c2, INITIAL_MIN, SPAWN_MAX, c.kind, false, people)
		if spot.is_empty():
			continue
		_activate(c, int(spot[0]), float(spot[1]))
		active += 1


## Mỗi CHECK_EVERY: cất xe ra ngoài DESPAWN, đêm thì cất xe xa nhất cho còn 30 %, thiếu thì đưa xe đang cất ra (tối đa
## SPAWNS_PER_CHECK, xoay vòng điểm bắt đầu để mọi loại xe đều được dùng). Phase W: police bikes are not civil traffic –
## never counted, trimmed or spawned here (only parked beyond DESPAWN).
func _maintain() -> void:
	var c3: Vector3 = _center()
	var c2 := Vector2(c3.x, c3.z)
	night = _is_night()
	var target: int = roundi(float(_civil_count()) * (NIGHT_FACTOR if night else 1.0))
	var live: Array = []
	for c: Vehicle in vehicles:
		if not c.active:
			continue
		if c.pos.distance_to(c2) > DESPAWN:
			_park(c)
			recycled += 1
		elif not c.pursuer:
			live.append(c)
	if live.size() > target:
		live.sort_custom(func(a: Vehicle, b: Vehicle) -> bool: return a.pos.distance_to(c2) > b.pos.distance_to(c2))
		for i: int in range(live.size() - target):
			_park(live[i])
			recycled += 1
		return
	var n: int = vehicles.size()
	var active: int = live.size()
	var made: int = 0
	var people: Array = []
	if active < target:
		_append_people(people)
	for k: int in range(n):
		if active >= target or made >= SPAWNS_PER_CHECK:
			break
		var c: Vehicle = vehicles[(_rot + k) % n]
		if c.active or c.pursuer:
			continue
		var spot: Array = _random_spot(c2, SPAWN_MIN, SPAWN_MAX, c.kind, true, people)
		if spot.is_empty():
			continue
		_activate(c, int(spot[0]), float(spot[1]))
		active += 1
		made += 1
	_rot = (_rot + 7) % maxi(1, n)


func _physics_process(delta: float) -> void:
	_frame += 1
	_tick_stop_zones(delta)
	_check_t -= delta
	if _check_t <= 0.0:
		_check_t = CHECK_EVERY
		_maintain()
	var obs: Array = []
	var gathered: bool = false
	for i: int in range(vehicles.size()):
		var c: Vehicle = vehicles[i]
		if not c.active:
			continue
		if c.halted or c.wreck_t >= 0.0:
			_idle_vehicle(c, delta)
			continue
		if c.pursuing:
			_pursue(c, delta)
			continue
		if (_frame + i) % LOOK_EVERY == 0:
			if not gathered:
				obs = _obstacles()
				gathered = true
			c.limit = _look_ahead(c, obs)
		var target: float = minf(c.cruise * (TURN_FACTOR if c.conn.size() == 3 else 1.0), c.limit)
		if not stop_zones.is_empty() and _in_stop_zone(c.pos):
			target = 0.0
		c.speed = move_toward(c.speed, target, (ACCEL if target > c.speed else BRAKE) * delta)
		if c.speed < 0.2 and _held(c):
			var was_t: float = c.stuck_t
			c.stuck_t += delta
			if was_t < BLOCKED_S and c.stuck_t >= BLOCKED_S and (c.blocked_by == "player" or c.blocked_by == "bike"):
				blocked.emit(c.idx, c.stuck_t)
			if c.stuck_t > STUCK_S:
				if c.blocked_by == "car":
					c.ghost_t = GHOST_S       # vòng xe chờ nhau ở ngã tư: bỏ qua xe khác 2 s (vẫn dừng trước người)
					c.stuck_t = 0.0
				elif not _in_view(Vector3(c.pos.x, 1.0, c.pos.y)):
					_park(c)                  # chờ người / xe người chơi quá lâu, ngoài tầm camera: cất xe
					recycled += 1
					continue
		else:
			c.stuck_t = 0.0
		c.ghost_t = maxf(0.0, c.ghost_t - delta)
		_advance(c, c.speed * delta)
		if c.active:
			_place(c, delta)
		if c.active and c.police_state == "ride":
			_police_progress(c, delta)


## Vật cản cho nhìn trước: [vị trí, nửa dài, nửa rộng, loại, xe, hướng]; hướng ZERO = vật cản tròn bán kính nửa dài.
func _obstacles() -> Array:
	var out: Array = []
	for c: Vehicle in vehicles:
		if c.active:
			out.append([c.pos, c.half_len, c.half_w, "car", c, c.dir])
	_append_people(out)
	if extra_obstacles_fn.is_valid():
		out.append_array(extra_obstacles_fn.call())
	return out


## Vật cản không phải xe: người đi đường, người chơi (đi bộ; khi đang lái là xe người chơi), xe người chơi đang đỗ.
func _append_people(out: Array) -> void:
	if peds_fn.is_valid():
		for p: Variant in peds_fn.call():
			if is_instance_valid(p) and (p as Node3D).is_inside_tree():
				var pn: Node3D = p
				out.append([Vector2(pn.global_position.x, pn.global_position.z), 0.3, 0.3, "ped", null, Vector2.ZERO])
	var mounted: bool = roam != null and bool(roam.get("mounted"))
	var who: Node3D = bike if mounted else player
	if who != null and who.is_inside_tree():
		out.append([Vector2(who.global_position.x, who.global_position.z), 1.0 if mounted else 0.4, 0.45 if mounted else 0.4, "player", null, _heading(who) if mounted else Vector2.ZERO])
	if not mounted and bike != null and bike.visible and bike.is_inside_tree():
		out.append([Vector2(bike.global_position.x, bike.global_position.z), 1.0, 0.45, "bike", null, _heading(bike)])   # xe người chơi đang đỗ


## Hướng mặt trước (-Z) của nút trên mặt phẳng (x, z).
static func _heading(n: Node3D) -> Vector2:
	var z: Vector3 = n.global_transform.basis.z
	var h := Vector2(-z.x, -z.z)
	return h.normalized() if h.length_squared() > 0.0001 else Vector2(0.0, -1.0)


## Xe đứng chờ có tính giờ kẹt không: chờ người / xe người chơi thì có; chờ xe khác chỉ khi chuỗi xe chờ nhau quay về chính
## nó (kẹt vòng ở ngã tư). Hàng xe nối đuôi thường (chuỗi dừng ở một xe đang chạy / một người) không tính, nên xe sau không
## bao giờ bỏ qua xe trước mà chồng lên nó.
func _held(c: Vehicle) -> bool:
	if c.blocked_by == "ped" or c.blocked_by == "player" or c.blocked_by == "bike":
		return true
	if c.blocked_by != "car":
		return false
	var b: int = c.blocker
	for k: int in range(WAIT_CHAIN):
		if b < 0:
			return false
		var o: Vehicle = vehicles[b]
		if o == c:
			return true
		if not o.active or o.blocked_by != "car":
			return false
		b = o.blocker
	return false


## Tốc độ cho phép theo khoảng hở tới vật cản gần nhất trong dải phía trước (dừng hẳn khi khe <= STOP_GAP). Vật cản có
## hướng (xe, xe người chơi) chiếm theo hình chữ nhật xoay: xe buýt đi ngang chắn bằng nửa dài 3,75 m chứ không phải nửa rộng.
func _look_ahead(c: Vehicle, obs: Array) -> float:
	var look: float = LOOK_BASE + c.speed * LOOK_PER_MS
	if c.conn.size() != 3 and not c.exit.is_empty():
		look = minf(look, maxf(c.turn_at - c.s, 0.0) + LOOK_BASE)   # sắp rẽ: không nhìn thẳng qua ngã tư tới lề bên kia
	var reach2: float = (look + 8.0) * (look + 8.0)
	var best: float = INF
	c.blocked_by = ""
	c.blocker = -1
	for o: Array in obs:
		if o[4] == c or (c.ghost_t > 0.0 and String(o[3]) == "car") or (c.pursuer and String(o[3]) == "player"):
			continue
		var rel: Vector2 = (o[0] as Vector2) - c.pos
		if rel.length_squared() > reach2:
			continue
		var fwd: float = rel.dot(c.dir)
		if fwd <= 0.0:
			continue
		var u: Vector2 = o[5]
		var ud: float = 1.0           # |hướng vật cản · hướng xe|, vật cản tròn: 1
		var uc: float = 0.0           # |hướng vật cản x hướng xe|, vật cản tròn: 0
		if u != Vector2.ZERO:
			ud = absf(u.dot(c.dir))
			uc = absf(u.cross(c.dir))
		var gap: float = fwd - c.half_len - (float(o[1]) * ud + float(o[2]) * uc)
		if gap > look:
			continue
		if absf(rel.cross(c.dir)) > c.half_w + float(o[1]) * uc + float(o[2]) * ud + LAT_PAD:
			continue
		if gap < best:
			best = gap
			c.blocked_by = String(o[3])
			c.blocker = (o[4] as Vehicle).idx if o[4] != null else -1
	if best == INF:
		return 99.0
	if best <= STOP_GAP:
		return 0.0
	return sqrt(BRAKE * (best - STOP_GAP))


func _advance(c: Vehicle, dist: float) -> void:
	if c.conn.size() == 3:
		c.conn_t += dist / c.conn_len
		if c.conn_t < 1.0:
			return
		dist = (c.conn_t - 1.0) * c.conn_len
		c.lane = c.next_lane
		c.s = c.next_s
		c.conn = PackedVector2Array()
		_choose_exit(c)
	var s0: float = c.s
	c.s += dist
	if c.s < c.turn_at:
		return
	if c.exit.is_empty():
		_park(c)
		recycled += 1
		return
	var ts: float = maxf(c.turn_at, s0)   # vào làn đã quá điểm bắt đầu rẽ (lối ra dự phòng vào gần cuối làn): rẽ ngay, không lùi
	var over: float = c.s - ts
	var nl: int = int(c.exit[0])
	var ns: float = float(c.exit[1])
	var p0: Vector2 = _lane_point(c.lane, ts)
	var d0: Vector2 = _lane_dir(c.lane, ts)
	var p2: Vector2 = _lane_point(nl, ns)
	var d2: Vector2 = _lane_dir(nl, ns)
	var chord: float = p0.distance_to(p2)
	var ctrl: Vector2 = p0 + d0 * chord * 0.5
	var den: float = d0.cross(d2)
	if absf(den) > 0.2:
		var a: float = (p2 - p0).cross(d2) / den   # giao của tia ra (p0, d0) và tia vào (p2, -d2)
		if a > 0.0 and a < chord * 1.5:
			ctrl = p0 + d0 * a
	c.conn = PackedVector2Array([p0, ctrl, p2])
	c.conn_len = maxf(0.5, (chord + p0.distance_to(ctrl) + ctrl.distance_to(p2)) * 0.5)
	c.conn_t = over / c.conn_len
	c.next_lane = nl
	c.next_s = ns


## Chọn lối ra của làn vừa vào (theo loại xe); rẽ bắt đầu ở turn_at = độ dài làn - back (không có lối ra: cuối làn).
func _choose_exit(c: Vehicle) -> void:
	c.exit = _pick_exit(c)
	c.turn_at = lane_len[c.lane] - (float(c.exit[2]) if not c.exit.is_empty() else 0.0)


func _pick_exit(c: Vehicle) -> Array:
	var opts: Array = []
	for ex: Array in lane_exits[c.lane]:
		if lane_kinds[int(ex[0])] & _lane_bit(c.kind):
			opts.append(ex)
	if opts.is_empty():
		return []
	if c.pursuer and c.police_state == "ride" and police_target_fn.is_valid():
		# police: greedy toward the player – the exit whose lane, 15 m in, is closest to him
		var t3: Vector3 = police_target_fn.call()
		var t2 := Vector2(t3.x, t3.z)
		var best: Array = opts[0]
		var best_d: float = INF
		for ex2: Array in opts:
			var l2: int = int(ex2[0])
			var d: float = _lane_point(l2, minf(float(ex2[1]) + 15.0, lane_len[l2])).distance_to(t2)
			if d < best_d:
				best_d = d
				best = ex2
		return best
	return opts[_rng.randi_range(0, opts.size() - 1)]


func _place(c: Vehicle, delta: float) -> void:
	if c.conn.size() == 3:
		var t: float = clampf(c.conn_t, 0.0, 1.0)
		var u: float = 1.0 - t
		c.pos = c.conn[0] * u * u + c.conn[1] * 2.0 * u * t + c.conn[2] * t * t
		var dv: Vector2 = (c.conn[1] - c.conn[0]) * 2.0 * u + (c.conn[2] - c.conn[1]) * 2.0 * t
		if dv.length_squared() > 0.0001:
			c.dir = dv.normalized()
	else:
		c.pos = _lane_point(c.lane, c.s)
		c.dir = _lane_dir(c.lane, c.s)
	var yaw: float = lerp_angle(c.body.rotation.y, atan2(-c.dir.x, -c.dir.y), minf(1.0, delta * 10.0))
	c.body.global_transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(c.pos.x, MapBuilder.ROAD_Y, c.pos.y))
	if c.police:
		_siren(c)


# ===========================================================================
# PHASE W: TRÚNG ĐẠN / NỔ / VÙNG MÙI
# ===========================================================================
## Weapon hit on vehicle idx (Phase W). kind "bullet" / "pellet": the vehicle stops for good and its rider (or driver)
## flees; "blast": it is launched, flips onto its roof and smokes, the rider is thrown off and flees. false = nothing new.
func hit_vehicle(idx: int, kind: String, from: Vector3) -> bool:
	if idx < 0 or idx >= vehicles.size():
		return false
	var c: Vehicle = vehicles[idx]
	if not c.active or c.wreck_t >= 0.0:
		return false
	var dismounted: bool = false
	if c.pursuer and c.kind != Kind.LOA_VAN and c.police_state == "ride":
		police_dismount(idx)                 # a police rider under fire gets off and chases on foot
		dismounted = true
	if kind == "blast":
		c.wreck_t = 0.0
		c.halted = true
		c.speed = 0.0
		c.wreck_from = c.body.global_transform
		var rel := Vector2(from.x, from.z) - c.pos
		c.wreck_roll = 1.0 if rel.cross(c.dir) >= 0.0 else -1.0
		if c.pool:
			c.pool.visible = false           # no light pool flipping through the air
		_add_smoke(c)
		_rider_flees(c, from)
		return true
	if c.halted:
		return dismounted
	c.halted = true
	c.speed = 0.0
	_rider_flees(c, from)
	return true


func _rider_flees(c: Vehicle, from: Vector3) -> void:
	if c.rider_gone:
		return
	c.rider_gone = true
	var rider: Node3D = c.body.get_node_or_null("Rider") as Node3D
	if rider:
		rider.visible = false
	var side := Vector2(-c.dir.y, c.dir.x)
	if side.dot(Vector2(from.x, from.z) - c.pos) > 0.0:
		side = -side                       # jump off on the side away from the shooter
	var at := Vector3(c.pos.x + side.x * RIDER_SIDE_M, MapBuilder.ROAD_Y, c.pos.y + side.y * RIDER_SIDE_M)
	rider_fled.emit(c.idx, at, from)
	if fleer_fn.is_valid():
		fleer_fn.call(at, from)


## Halted / wrecked vehicle: no driving; the wreck plays its flip; recycled after HALT_RECYCLE_S out of view.
func _idle_vehicle(c: Vehicle, delta: float) -> void:
	c.speed = 0.0
	if c.wreck_t >= 0.0:
		c.wreck_t += delta
		_wreck_pose(c)
	if _in_view(Vector3(c.pos.x, 1.0, c.pos.y)):
		c.idle_t = 0.0
		return
	c.idle_t += delta
	if c.idle_t >= HALT_RECYCLE_S:
		_park(c)
		recycled += 1


## Flip as a pure function of wreck_t: a ballistic hop of WRECK_UP m/s while rolling 180° about the long (-Z) axis; the
## origin rises by the body height so the vehicle ends resting on its roof.
func _wreck_pose(c: Vehicle) -> void:
	var t: float = c.wreck_t
	var flight: float = 2.0 * WRECK_UP / WRECK_G
	var u: float = smoothstep(0.0, flight, t)
	var h: float = maxf(0.0, WRECK_UP * t - 0.5 * WRECK_G * t * t)
	var size: Vector3 = KIND_SIZE[c.kind]
	var roll := Basis(Vector3(0.0, 0.0, -1.0), PI * u * c.wreck_roll)
	c.body.global_transform = Transform3D(c.wreck_from.basis * roll, c.wreck_from.origin + Vector3(0.0, h + size.y * u, 0.0))


func _add_smoke(c: Vehicle) -> void:
	var p := CPUParticles3D.new()
	p.name = "Smoke"
	p.amount = 28
	p.lifetime = 2.6
	p.local_coords = false
	p.position = Vector3(0.0, (KIND_SIZE[c.kind] as Vector3).y * 0.5, 0.0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.4
	p.direction = Vector3.UP
	p.spread = 12.0
	p.gravity = Vector3(0.0, 1.2, 0.0)
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 1.6
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	p.mesh = CineFX._particle_mesh(false)
	p.color_ramp = CineFX._ramp([Color(0.22, 0.22, 0.24, 0.75), Color(0.4, 0.4, 0.42, 0.0)], PackedFloat32Array([0.0, 1.0]))
	c.body.add_child(p)
	p.emitting = true


## Phase W: every vehicle inside this circle stops for `secs` (sầu riêng stink cloud).
func add_stop_zone(center: Vector3, r: float, secs: float) -> void:
	stop_zones.append([Vector2(center.x, center.z), r, secs])


func _tick_stop_zones(delta: float) -> void:
	for i: int in range(stop_zones.size() - 1, -1, -1):
		var z: Array = stop_zones[i]
		z[2] = float(z[2]) - delta
		if float(z[2]) <= 0.0:
			stop_zones.remove_at(i)


func _in_stop_zone(p: Vector2) -> bool:
	for z: Array in stop_zones:
		if p.distance_to(z[0]) <= float(z[1]):
			return true
	return false


## Phase W queries: indices of the active vehicles.
func active_indices() -> Array[int]:
	var out: Array[int] = []
	for c: Vehicle in vehicles:
		if c.active:
			out.append(c.idx)
	return out


## Active vehicles whose centre is within r (+ their half length) of p.
func vehicles_near(p: Vector3, r: float) -> Array[int]:
	var out: Array[int] = []
	var p2 := Vector2(p.x, p.z)
	for c: Vehicle in vehicles:
		if c.active and c.pos.distance_to(p2) <= r + c.half_len:
			out.append(c.idx)
	return out


## Box of vehicle idx for analytic ray tests: [Transform3D (orthonormal, origin at the box centre), Vector3 half extents].
func vehicle_box(idx: int) -> Array:
	var c: Vehicle = vehicles[idx]
	var size: Vector3 = KIND_SIZE[c.kind]
	var xf: Transform3D = c.body.global_transform
	return [Transform3D(xf.basis.orthonormalized(), xf * Vector3(0.0, size.y * 0.5, 0.0)), size * 0.5]


func vehicle_of(body: Node) -> int:
	for c: Vehicle in vehicles:
		if c.body == body:
			return c.idx
	return -1


## Phase W police motorbike (spec section 4): a lane spot 40-120 m from police_target_fn(), preferring lanes heading toward
## it; reuses a parked police body or builds one (at most POLICE_MAX); rides at POLICE_SPEED with greedy exits. Returns the
## vehicle index, or -1 when no lane spot is found. w10-world2: `kind` POLICE, DAN_PHONG (DAN_PHONG_SPEED) or LOA_VAN
## (LOA_VAN_SPEED); the bodies are reused per kind and all count toward POLICE_MAX.
func spawn_police(kind: int = Kind.POLICE) -> int:
	var tgt: Vector3 = police_target_fn.call() if police_target_fn.is_valid() else _center()
	var c2 := Vector2(tgt.x, tgt.z)
	var spot: Array = []
	var people: Array = []
	_append_people(people)
	for k: int in 6:
		var s: Array = _random_spot(c2, SPAWN_MIN, SPAWN_MAX * 0.8, kind, k < 4, people)
		if s.is_empty():
			continue
		spot = s
		if _lane_dir(int(s[0]), float(s[1])).dot(c2 - _lane_point(int(s[0]), float(s[1]))) > 0.0:
			break
	if spot.is_empty():
		return -1
	var c: Vehicle = null
	for v: Vehicle in vehicles:
		if v.pursuer and not v.active and v.kind == kind:
			c = v
			break
	if c == null:
		if _police_count() >= POLICE_MAX:
			return -1
		c = _make_vehicle(kind)
		vehicles.append(c)
		_exclude_from_cameras(c.body)
	c.police_state = "ride"
	_activate(c, int(spot[0]), float(spot[1]))
	c.cruise = pursuer_speed(kind)
	c.speed = c.cruise * 0.6
	c.best_d = INF
	c.no_prog_t = 0.0
	return c.idx


func _police_progress(c: Vehicle, delta: float) -> void:
	var t3: Vector3 = police_target_fn.call() if police_target_fn.is_valid() else _center()
	var d: float = c.pos.distance_to(Vector2(t3.x, t3.z))
	if d < c.best_d - 0.5:
		c.best_d = d
		c.no_prog_t = 0.0
	else:
		c.no_prog_t += delta
	if c.kind == Kind.LOA_VAN:
		if c.no_prog_t >= POLICE_GIVE_UP_S:  # the van never chases nor gets off: it rides round him, stops when lost
			c.police_state = ""
			c.halted = true
			c.speed = 0.0
		return
	if target_mounted():
		if d <= PURSUE_M and level_ok(t3.y) and _clear_at_4hz(c, Vector2(t3.x, t3.z), delta):
			c.pursuing = true                # w10-world2: he rides: chase him off the lane, never get off
			c.wall = false
			c.wall_t = 0.0
			pursue_starts += 1
			if c.kind == Kind.POLICE:
				c.cruise = PURSUE_SPEED
		elif c.no_prog_t >= POLICE_GIVE_UP_S:
			c.police_state = ""
			c.halted = true
			c.speed = 0.0
		return
	if d <= POLICE_DISMOUNT_M or (d <= POLICE_NEAR_M and c.no_prog_t >= POLICE_NO_PROGRESS_S):
		police_dismount(c.idx)
	elif c.no_prog_t >= POLICE_GIVE_UP_S:
		# lost far away: the bike stops (recycled out of view); WantedDirector drops it and sends a fresh one
		c.police_state = ""
		c.halted = true
		c.speed = 0.0


## The police rider gets off beside his bike; the bike stays as a halted obstacle (recycled out of view) and
## police_arrived(idx, at) asks WantedDirector for an officer on foot there.
func police_dismount(idx: int) -> void:
	var c: Vehicle = vehicles[idx]
	if not c.pursuer or c.kind == Kind.LOA_VAN or c.police_state != "ride":
		return
	c.police_state = "parked"
	c.pursuing = false
	c.halted = true
	c.speed = 0.0
	c.rider_gone = true
	var rider: Node3D = c.body.get_node_or_null("Rider") as Node3D
	if rider:
		rider.visible = false
	var side := Vector2(-c.dir.y, c.dir.x)
	police_arrived.emit(idx, Vector3(c.pos.x + side.x * RIDER_SIDE_M, MapBuilder.ROAD_Y, c.pos.y + side.y * RIDER_SIDE_M))


## Wanted level over / busted: riding police bikes stop where they are (recycled out of view), no officer gets off.
func release_police() -> void:
	for c: Vehicle in vehicles:
		if c.pursuer and c.active and c.police_state == "ride":
			c.police_state = ""
			c.pursuing = false
			c.halted = true
			c.speed = 0.0


## w10-world2: the player rides his bike (the police chase him off the lanes and never get off).
func target_mounted() -> bool:
	return roam != null and bool(roam.get("mounted"))


## w10-world2: a pursuing bike: steers (PURSUE_TURN) and speeds toward its slot (police_slot_fn) or a point PURSUE_GAP_M
## behind-beside the player, off the lanes. He got off: the rider gets off; outrun beyond PURSUE_LOSE_M: the bike stops.
func _pursue(c: Vehicle, delta: float) -> void:
	var t3: Vector3 = police_target_fn.call() if police_target_fn.is_valid() else _center()
	var t2 := Vector2(t3.x, t3.z)
	var d: float = c.pos.distance_to(t2)
	if not target_mounted():
		police_dismount(c.idx)
		return
	if d > PURSUE_LOSE_M:
		c.pursuing = false
		c.police_state = ""
		c.halted = true
		c.speed = 0.0
		return
	var goal: Vector2 = t2 + (c.pos - t2).normalized() * PURSUE_GAP_M if d > 0.01 else t2
	if police_slot_fn.is_valid():
		var g: Variant = police_slot_fn.call(c.idx)
		if g is Vector2:
			goal = g
	c.ray_t -= delta
	if c.ray_t <= 0.0:
		c.ray_t = PURSUE_CHECK_S
		c.wall = _wall_between(c.pos, goal)
		c.wall_t = c.wall_t + PURSUE_CHECK_S if c.wall else 0.0
		if c.wall:
			c.speed = 0.0                    # stop at once: braking at 15 m/s would carry it into the wall
		if c.wall_t >= PURSUE_WALL_S - 1e-6:
			c.pursuing = false               # no way through: it stops (recycled out of view) and a fresh one comes
			c.police_state = ""
			c.halted = true
			c.speed = 0.0
			return
	var to: Vector2 = goal - c.pos
	var gd: float = to.length()
	if gd > 0.05:
		var a: float = c.dir.angle_to(to / gd)
		c.dir = c.dir.rotated(clampf(a, -PURSUE_TURN * delta, PURSUE_TURN * delta))
	var want: float = minf(c.cruise, gd * 2.0)
	if c.dir.dot(to) < 0.0:
		want = 0.0                           # the slot is behind: brake and turn
	if c.wall or not level_ok(t3.y) or (not stop_zones.is_empty() and _in_stop_zone(c.pos)):
		want = 0.0                           # a wall ahead, he is up on a deck, or a stink cloud / banana (Phase W)
	c.speed = move_toward(c.speed, want, (PURSUE_ACCEL if want > c.speed else BRAKE) * delta)
	c.pos += c.dir * c.speed * delta
	c.body.global_transform = Transform3D(Basis(Vector3.UP, atan2(-c.dir.x, -c.dir.y)), Vector3(c.pos.x, MapBuilder.ROAD_Y, c.pos.y))
	if c.police:
		_siren(c)


## w10-world2: the nearest pursuer (a police bike riding at the player, on or off its lane) within r of p; -1 = none.
## Never through a wall (a chasing bike whose ray is blocked) or with p up on a deck (the bikes ride at ROAD_Y).
func pursuer_near(p: Vector3, r: float) -> int:
	if not level_ok(p.y):
		return -1
	var p2 := Vector2(p.x, p.z)
	var best: float = r
	var out: int = -1
	for c: Vehicle in vehicles:
		if c.pursuer and c.kind != Kind.LOA_VAN and c.active and c.police_state == "ride" and not (c.pursuing and c.wall):
			var d: float = c.pos.distance_to(p2)
			if d <= best:
				best = d
				out = c.idx
	return out


## review S5: the pursuers ride at ROAD_Y: a target this far above or below it (a deck, a bridge) is out of their reach.
static func level_ok(y: float) -> bool:
	return absf(y - MapBuilder.ROAD_Y) <= PURSUE_DY_M


## One ray at PURSUE_RAY_Y from a to b against the world: the traffic, the player and his bike do not count.
func _wall_between(a: Vector2, b: Vector2) -> bool:
	if not is_inside_tree() or a.distance_squared_to(b) < 0.01:
		return false
	var rq := PhysicsRayQueryParameters3D.create(Vector3(a.x, MapBuilder.ROAD_Y + PURSUE_RAY_Y, a.y),
		Vector3(b.x, MapBuilder.ROAD_Y + PURSUE_RAY_Y, b.y))
	var ex: Array[RID] = []
	for v: Vehicle in vehicles:
		if v.body:
			ex.append(v.body.get_rid())
	for n: Node3D in [player, bike]:
		if n is CollisionObject3D:
			ex.append((n as CollisionObject3D).get_rid())
	rq.exclude = ex
	rq.collide_with_areas = false
	return not get_world_3d().direct_space_state.intersect_ray(rq).is_empty()


## The lane bike may leave its lane: a clear line to the player, checked at 4 Hz (false between the checks).
func _clear_at_4hz(c: Vehicle, goal: Vector2, delta: float) -> bool:
	c.ray_t -= delta
	if c.ray_t > 0.0:
		return false
	c.ray_t = PURSUE_CHECK_S
	return not _wall_between(c.pos, goal)


func is_police_riding(idx: int) -> bool:
	return idx >= 0 and idx < vehicles.size() and vehicles[idx].active and vehicles[idx].police_state == "ride"


func _police_count() -> int:
	var n: int = 0
	for v: Vehicle in vehicles:
		if v.pursuer:
			n += 1
	return n


## w10-world2: the lane and chase speed of a pursuer kind.
static func pursuer_speed(kind: int) -> float:
	match kind:
		Kind.DAN_PHONG:
			return DAN_PHONG_SPEED
		Kind.LOA_VAN:
			return LOA_VAN_SPEED
	return POLICE_SPEED


## w10-world2: one riding pursuer stops where it is (the van when the level drops below 3 stars).
func release_vehicle(idx: int) -> void:
	if idx < 0 or idx >= vehicles.size():
		return
	var c: Vehicle = vehicles[idx]
	if c.pursuer and c.active and c.police_state == "ride":
		c.police_state = ""
		c.pursuing = false
		c.halted = true
		c.speed = 0.0


func _civil_count() -> int:
	return vehicles.size() - _police_count()


## Police bikes and dân phòng use the motorbike lanes, the van the car lanes.
func _lane_bit(kind: int) -> int:
	if kind == Kind.POLICE or kind == Kind.DAN_PHONG:
		return 1 << Kind.MOTO
	if kind == Kind.LOA_VAN:
		return 1 << Kind.CAR
	return 1 << kind


## Bodies built after FreeRoam._build_traffic: the player camera ray and the bike spring arm look through them too.
func _exclude_from_cameras(body: CollisionObject3D) -> void:
	if player and player.get("cam_ray"):
		(player.get("cam_ray") as RayCast3D).add_exception(body)
	if bike and bike.get("spring_arm"):
		(bike.get("spring_arm") as SpringArm3D).add_excluded_object(body.get_rid())


## w10-world2: the van's roof loudspeaker: a post and two horns, front and back (one shared mesh set).
static var _horn_mesh: CylinderMesh = null
static var _post_mesh: BoxMesh = null


func _add_loudspeaker(b: Node3D) -> void:
	if _horn_mesh == null:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("#D8D8D2")
		m.metallic = 0.3
		m.roughness = 0.5
		_horn_mesh = CylinderMesh.new()
		_horn_mesh.top_radius = 0.05
		_horn_mesh.bottom_radius = 0.2
		_horn_mesh.height = 0.36
		_horn_mesh.radial_segments = 10
		_horn_mesh.rings = 1
		_horn_mesh.material = m
		_post_mesh = BoxMesh.new()
		_post_mesh.size = Vector3(0.08, 0.32, 0.08)
		_post_mesh.material = m
	var top: float = PropBuilder.VAN_TOP
	var post := MeshInstance3D.new()
	post.name = "LoaPost"
	post.mesh = _post_mesh
	post.position = Vector3(0.0, top + 0.16, 0.2)
	b.add_child(post)
	for k: int in 2:
		var h := MeshInstance3D.new()
		h.name = "Loa%d" % k
		h.mesh = _horn_mesh
		h.position = Vector3(0.0, top + 0.36, 0.2 + (-0.2 if k == 0 else 0.2))
		h.rotation = Vector3(PI * 0.5 if k == 0 else -PI * 0.5, 0.0, 0.0)   # the wide mouths face front (-Z) and back
		b.add_child(h)


func _add_siren(b: Node3D) -> void:
	for k: int in 2:
		var mi := MeshInstance3D.new()
		mi.name = "SirenR" if k == 0 else "SirenB"
		var bm := BoxMesh.new()
		bm.size = Vector3(0.09, 0.07, 0.09)
		mi.mesh = bm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color("#FF2E3C") if k == 0 else Color("#2E6BFF")
		m.set_meta("vice_done", true)
		mi.material_override = m
		mi.position = Vector3(-0.06 + 0.12 * float(k), 1.2, 0.75)
		b.add_child(mi)


# ===========================================================================
# ĐÈN XE BAN ĐÊM (OB-D6)
# ===========================================================================
static func is_dark_preset(preset: String) -> bool:
	return DARK_PRESETS.has(preset)


## Lamps on (dark preset) / off (day, dim as before). Called once per time-of-day change (FreeRoam.set_time_of_day) and at
## setup: switches the shared lamp materials and shows / hides the few light pools; no per-frame or per-material cost.
func set_night_lamps(on: bool) -> void:
	lamps_on = on
	PropBuilder.set_traffic_lamps(on)
	for v: Vehicle in vehicles:
		if v.pool:
			v.pool.visible = on and v.wreck_t < 0.0


func _exit_tree() -> void:
	PropBuilder.set_traffic_lamps(false)     # static state: Stage 1 / the menu keep the daytime look


func _add_lamp_pool(b: Node3D, kind: int) -> MeshInstance3D:
	var spec: Array = LAMP_POOL[kind]
	var mi := MeshInstance3D.new()
	mi.name = "LampPool"
	mi.mesh = _lamp_pool_mesh(kind, spec[0])
	mi.material_override = _lamp_pool_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = LAMP_POOL_RANGE
	mi.visibility_range_end_margin = LAMP_POOL_FADE
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF   # fade out, no pop from the fast bike
	mi.position = Vector3(0.0, 0.06, float(spec[1]))
	mi.visible = lamps_on
	b.add_child(mi)
	return mi


static func _lamp_pool_mesh(kind: int, size: Vector2) -> PlaneMesh:
	if _pool_meshes.has(kind):
		return _pool_meshes[kind]
	var pm := PlaneMesh.new()
	pm.size = size
	_pool_meshes[kind] = pm
	return pm


## Unshaded additive quad, code-built radial falloff brightest at the bumper end (+Z = UV v 1). Tagged vice_done so the
## art-style pass leaves it alone.
static func _lamp_pool_material() -> StandardMaterial3D:
	if _pool_mat:
		return _pool_mat
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	g.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 64
	tex.height = 64
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 1.0)
	tex.fill_to = Vector2(0.5, 0.0)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.albedo_color = LAMP_POOL_COLOR
	m.albedo_texture = tex
	m.set_meta("vice_done", true)
	_pool_mat = m
	return m


func _siren(c: Vehicle) -> void:
	var on: bool = (Time.get_ticks_msec() / SIREN_MS) % 2 == 0
	if c.siren_r == null:
		c.siren_r = c.body.get_node_or_null("SirenR") as Node3D
		c.siren_b = c.body.get_node_or_null("SirenB") as Node3D
	if c.siren_r and c.siren_b and c.siren_r.visible != on:
		c.siren_r.visible = on
		c.siren_b.visible = not on


# ===========================================================================
# LÀN XE
# ===========================================================================
func _build_lanes(plot: PackedVector2Array) -> void:
	var road_i: int = 0
	for r: Dictionary in md.roads():
		road_i += 1
		var cls: String = String(r.get("class", ""))
		if int(r.get("lanes", 2)) <= 0 or bool(r.get("bridge", false)) or cls == "service":
			continue
		var pts: PackedVector2Array = MapData.poly(r.get("points", []))
		if pts.size() < 2:
			continue
		cls = String(MapBuilder.CLASS_ALIAS.get(cls, cls))
		var w: float = float(r.get("width", 6.0))
		var sp: float = float(SPEED_BY_CLASS.get(cls, SPEED_DEFAULT))
		var kinds: int = 1 << Kind.MOTO
		if w >= 6.0:
			kinds |= 1 << Kind.CAR
		if w >= 7.0 and BUS_CLASSES.has(cls):
			kinds |= 1 << Kind.BUS
		if bool(r.get("oneway", false)):
			_add_lane(pts, plot, sp, kinds, road_i)
		else:
			_add_lane(PedWalkGraph._offset(pts, w * 0.25), plot, sp, kinds, road_i)
			var rev: PackedVector2Array = pts.duplicate()
			rev.reverse()
			_add_lane(PedWalkGraph._offset(rev, w * 0.25), plot, sp, kinds, road_i)
	_link_lanes()
	_index_spawn_points()


## Lấy mẫu làn mỗi LANE_STEP m, cắt làn ở chỗ đi vào lô campus (mỗi đoạn ngoài lô thành một làn riêng).
func _add_lane(pts: PackedVector2Array, plot: PackedVector2Array, speed: float, kinds: int, road: int) -> void:
	var piece := PackedVector2Array()
	for i: int in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var n: int = maxi(1, ceili(a.distance_to(b) / LANE_STEP))
		for k: int in range(0 if i == 0 else 1, n + 1):
			var p: Vector2 = a.lerp(b, float(k) / float(n))
			if plot.size() >= 3 and Geometry2D.is_point_in_polygon(p, plot):
				_commit_lane(piece, speed, kinds, road)
				piece = PackedVector2Array()
				continue
			piece.append(p)
	_commit_lane(piece, speed, kinds, road)


func _commit_lane(piece: PackedVector2Array, speed: float, kinds: int, road: int) -> void:
	if piece.size() < 2:
		return
	var cum := PackedFloat32Array([0.0])
	for i: int in range(1, piece.size()):
		cum.append(cum[i - 1] + piece[i - 1].distance_to(piece[i]))
	if cum[cum.size() - 1] < MIN_LANE_LEN:
		return
	lane_pts.append(piece)
	lane_cum.append(cum)
	lane_len.append(cum[cum.size() - 1])
	lane_speed.append(speed)
	lane_kinds.append(kinds)
	lane_road.append(road)


## Lối ra ở cuối mỗi làn: làn khác (khác đường) đi ngang trong EXIT_R, điểm vào còn >= EXIT_MIN_LEFT m, không ngược chiều
## gắt; không có thì quay đầu sang đầu làn kia của chính đường đó (ngõ cụt, mép lô campus); không có nữa thì lấy ứng viên bị
## loại gần nhất (ưu tiên loại vì ngược chiều hơn loại vì gần hết làn: đường một chiều, mép bản đồ). Mỗi lối ra [làn, s_vào, back]:
## rẽ bắt đầu back = TURN_R - (q - e)·hướng m trước cuối làn (rẽ phải ở ngã tư: q nằm SAU cuối làn vì làn OSM dừng ở tâm
## giao lộ) và vào làn mới TURN_R / 2 m sau q, nên đường cong luôn đi tới.
func _link_lanes() -> void:
	var seg_hash: Dictionary = {}
	for l: int in range(lane_pts.size()):
		var pts: PackedVector2Array = lane_pts[l]
		for i: int in range(pts.size() - 1):
			var bb := Rect2(pts[i], Vector2.ZERO).expand(pts[i + 1])
			for cx: int in range(floori(bb.position.x / SEG_CELL), floori(bb.end.x / SEG_CELL) + 1):
				for cz: int in range(floori(bb.position.y / SEG_CELL), floori(bb.end.y / SEG_CELL) + 1):
					var key := Vector2i(cx, cz)
					if not seg_hash.has(key):
						seg_hash[key] = []
					(seg_hash[key] as Array).append(Vector2i(l, i))
	var reach: int = ceili(EXIT_R / SEG_CELL)
	for l: int in range(lane_pts.size()):
		var pts: PackedVector2Array = lane_pts[l]
		var e: Vector2 = pts[pts.size() - 1]
		var de: Vector2 = (e - pts[pts.size() - 2]).normalized()
		var best: Dictionary = {}     # làn -> [s_vào, khoảng cách, back]
		var uturn: Array = []
		var fallback: Array = []      # ứng viên bị loại tốt nhất [làn, s_vào, back, hạng]; hạng = khoảng cách (+ phạt gần hết làn)
		var c0 := Vector2i(floori(e.x / SEG_CELL), floori(e.y / SEG_CELL))
		for dx: int in range(-reach, reach + 1):
			for dz: int in range(-reach, reach + 1):
				for li: Vector2i in seg_hash.get(Vector2i(c0.x + dx, c0.y + dz), []):
					var m: int = li.x
					if m == l:
						continue
					var mp: PackedVector2Array = lane_pts[m]
					var a: Vector2 = mp[li.y]
					var b: Vector2 = mp[li.y + 1]
					var q: Vector2 = Geometry2D.get_closest_point_to_segment(e, a, b)
					var d: float = q.distance_to(e)
					if d > EXIT_R:
						continue
					var back: float = clampf(TURN_R - (q - e).dot(de), 0.0, maxf(0.0, lane_len[l] - 1.0))
					var s: float = float((lane_cum[m] as PackedFloat32Array)[li.y]) + a.distance_to(q)
					var s_in: float = minf(s + TURN_R * 0.5, lane_len[m] - 1.0)
					if lane_road[m] == lane_road[l]:
						if li.y == 0 and uturn.is_empty():
							uturn = [m, s_in, back]
						continue
					var short: bool = lane_len[m] - s < EXIT_MIN_LEFT
					if short or de.dot((b - a).normalized()) < -0.3:
						var rank: float = d + (FALLBACK_SHORT if short else 0.0)
						if fallback.is_empty() or rank < float(fallback[3]):
							fallback = [m, s_in, back, rank]
						continue
					if not best.has(m) or d < float((best[m] as Array)[1]):
						best[m] = [s_in, d, back]
		var ex: Array = []
		for m: int in best.keys():
			var bm: Array = best[m]
			ex.append([m, float(bm[0]), float(bm[2])])
		if ex.is_empty() and not uturn.is_empty():
			ex.append(uturn)
		if ex.is_empty() and not fallback.is_empty():
			ex.append([int(fallback[0]), float(fallback[1]), float(fallback[2])])   # đừng biến mất ở cuối làn
		lane_exits.append(ex)


func _index_spawn_points() -> void:
	for l: int in range(lane_pts.size()):
		var s: float = 0.0
		while s < lane_len[l] - SPAWN_END_CLEAR:
			var p: Vector2 = _lane_point(l, s)
			var key := Vector2i(floori(p.x / SPAWN_CELL), floori(p.y / SPAWN_CELL))
			if not _spawn_hash.has(key):
				_spawn_hash[key] = []
			(_spawn_hash[key] as Array).append([l, s])
			s += SPAWN_STEP


func _seg_at(l: int, s: float) -> int:
	var cum: PackedFloat32Array = lane_cum[l]
	return clampi(cum.bsearch(s, true) - 1, 0, cum.size() - 2)


func _lane_point(l: int, s: float) -> Vector2:
	var pts: PackedVector2Array = lane_pts[l]
	var cum: PackedFloat32Array = lane_cum[l]
	var i: int = _seg_at(l, s)
	var seg: float = maxf(cum[i + 1] - cum[i], 0.001)
	return pts[i].lerp(pts[i + 1], clampf((s - cum[i]) / seg, 0.0, 1.0))


func _lane_dir(l: int, s: float) -> Vector2:
	var pts: PackedVector2Array = lane_pts[l]
	var i: int = _seg_at(l, s)
	return (pts[i + 1] - pts[i]).normalized()


## Chỗ xuất hiện ngẫu nhiên [làn, s] cách c2 từ r_min tới r_max (rải đều theo diện tích qua ô băm điểm mẫu), làn cho
## phép loại xe, cách xe đang chạy SPAWN_GAP, không người (people: vật cản _append_people) trong dải xe sẽ chiếm / phanh tới
## (_clear_of_people); avoid_view: 12 lần thử đầu bỏ chỗ trong tầm camera.
func _random_spot(c2: Vector2, r_min: float, r_max: float, kind: int, avoid_view: bool, people: Array = []) -> Array:
	for k: int in range(16):
		var ang: float = _rng.randf() * TAU
		var r: float = sqrt(_rng.randf_range(r_min * r_min, r_max * r_max))
		var q: Vector2 = c2 + Vector2(cos(ang), sin(ang)) * r
		var cell: Array = _spawn_hash.get(Vector2i(floori(q.x / SPAWN_CELL), floori(q.y / SPAWN_CELL)), [])
		if cell.is_empty():
			continue
		var cand: Array = cell[_rng.randi_range(0, cell.size() - 1)]
		var l: int = int(cand[0])
		if not (lane_kinds[l] & _lane_bit(kind)):
			continue
		var p: Vector2 = _lane_point(l, float(cand[1]))
		var d: float = p.distance_to(c2)
		if d < r_min or d > r_max or not _clear_of_vehicles(p, SPAWN_GAP) or not _clear_of_people(people, p, _lane_dir(l, float(cand[1])), kind):
			continue
		if avoid_view and k < 12 and _in_view(Vector3(p.x, 1.0, p.y)):
			continue
		return [l, float(cand[1])]
	return []


func _clear_of_vehicles(p: Vector2, r: float) -> bool:
	for c: Vehicle in vehicles:
		if c.active and c.pos.distance_to(p) < r:
			return false
	return true


## Không người nào (vật cản _append_people, coi như tròn bán kính nửa dài) trong dải xe loại kind sẽ chiếm khi xuất hiện ở p
## theo hướng làn d: từ sau đuôi 1 m tới trước mũi SPAWN_PEOPLE_GAP m, rộng như dải nhìn trước (người trên vỉa hè không tính).
func _clear_of_people(people: Array, p: Vector2, d: Vector2, kind: int) -> bool:
	var size: Vector3 = KIND_SIZE[kind]
	for o: Array in people:
		var r: float = float(o[1])
		var rel: Vector2 = (o[0] as Vector2) - p
		var fwd: float = rel.dot(d)
		if fwd < -size.z * 0.5 - 1.0 - r or fwd > size.z * 0.5 + SPAWN_PEOPLE_GAP + r:
			continue
		if absf(rel.cross(d)) < size.x * 0.5 + r + LAT_PAD:
			return false
	return true


func _in_view(p: Vector3) -> bool:
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	return cam != null and cam.global_position.distance_to(p) < VIEW_R and cam.is_position_in_frustum(p)


func _center() -> Vector3:
	var mounted: bool = roam != null and bool(roam.get("mounted"))
	if mounted and bike:
		return bike.global_position
	return player.global_position if player else Vector3.ZERO


func _is_night() -> bool:
	return roam != null and String(roam.get("tod_preset")) == "night"
