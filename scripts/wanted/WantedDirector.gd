# File: res://scripts/wanted/WantedDirector.gd
# Phase W wanted level (spec W-D6, section 4):
#   - heat comes from the weapons (WeaponDirector.mayhem -> add_heat) and from officers knocked out (+5, Task 8);
#   - 1 / 2 / 3 stars at 4 / 12 / 25 heat; stars only rise with heat (plan P4);
#   - every crime tells the officers where the player is (the search restarts there);
#   - the officers ("observers": Officer nodes from Task 8) look for the player: eyes 1.6 m, chest 1.3 m, within SIGHT_R,
#     every officer once per SIGHT_EVERY_S, one at a time round-robin (Wave 11: at most RAYS_PER_TICK a frame);
#   - while none sees the player for 12 / 20 / 30 s (by stars) the level drops one star and the heat falls to that star's
#     threshold; below one star the heat fades at IDLE_DECAY / s;
#   - ViceHUD shows the stars (3 cells; classic style: the small row under the clock), the radar shows the search circle
#     (centre = last seen point, radius SEARCH_R) while nobody sees him. Entering BE6 changes nothing.
# state: "free" | "stamp" | "cutscene" | "service" (Tasks 10-11). Time-based logic runs in tick(delta) (tests call it with
# set_physics_process(false)). Autoloads are only reached through get_node_or_null.
# Hot path (performance gate): `target` is computed once per tick and read by the officers; the officers live in a typed
# list; the line-of-sight rays reuse one query whose exclusion list is rebuilt only when bodies change (and at most once
# per maintain); with no heat and no officers tick returns at once; spawns are spread one per physics frame.
# w9-allies (spec 7.4): Perks wanted_lose (Camera phường) and wanted_search (Coi thi 5) scale LOSE_S and SEARCH_R;
# wanted_radar shows the pursuers on the radar (blips(), joined to roam.blip_sources); campus_star1_safe (Người nhà): on
# campus the first star is a telling-off, no guard comes and nobody grabs, and it fades twice as fast.
# w10-world2 (spec 10.2, 10.3), everything new on a 4 Hz slow tick (SLOW_S), never per frame:
#   - "Nhắc nhở": TELL_HEAT heat with no star: the star row blinks hollow with TELL_LABEL, the nearest near pedestrian
#     within TELL_R turns and waves with TELL_LINE over him; never a chase, never again within TELL_GAP_S;
#   - the contracts of home and sound2: change_clothes() (up to CLOTHES_STARS stars, refused while seen, CLOTHES_CD_S
#     cooldown; a change to 0 stars is an escape), in_room_decay(on) and the roam meta "in_room" (nobody sees him, the heat
#     and the lose timer run ROOM_DECAY_K times as fast), heat / stars / seen;
#   - the ways-out tips, each shown once a run ("Mẹo: ...", TIPS), one per star rise;
#   - bike heat (10.2): a pedestrian knocked down by the bike (PedestrianSpawner.pedestrian_hit "bike") at BIKE_HIT_KMH
#     or more adds BIKE_HIT_HEAT, BIKE_TRIPLE_N inside BIKE_TRIPLE_S add BIKE_TRIPLE_HEAT more; never in a mission, a
#     cinematic or within MARKER_FREE_M of a shown story marker;
#   - the catch on the bike: a pursuer bike (RoamTraffic.pursuer_near) within BIKE_CATCH_R of the riding player for
#     BIKE_CATCH_S (checked at the slow tick) blows the whistle and pulls him over: he gets off, then the catch;
#   - the ladder (10.3) on the streets: 1 star one dân phòng (RoamTraffic.Kind.DAN_PHONG, role "dan_phong") in place of
#     a police bike; a catch at 1 star (anywhere) is the FINE_CV fine when the wallet holds it (the stars clear), else the
#     bust; 2 stars the pursuing police bikes box the riding player in (police_slot: one BOX_AHEAD_M ahead, one BOX_SIDE_M
#     beside); 3 stars the cô tổ trưởng on foot (role "to_truong") and the xe loa phường (Kind.LOA_VAN): a slow observer
#     whose sight keeps the search circle on the player (not "seen": the lose timer runs) and who names the offence every
#     VAN_SAY_S (Megaphone when that script exists, else a Label3D line). The aunty and the van count toward MAX_OFFICERS.
#     The HUD line by stars: label_for(stars, campus).
class_name WantedDirector
extends Node3D

signal stars_changed(stars: int)
## w10-world2: the telling-off level starts (heat reached TELL_HEAT with no star; at most once per TELL_GAP_S).
signal told_off(at: Vector3)
signal cleared
## The stars ran out on their own (the player lost the police): peak = the most stars since the last 0. Never sent by
## clear() (a mission start, community service, tests) or after a bust.
signal escaped(peak: int)
signal busted(catcher: String)
signal service_started(on_campus: bool)
## w10-world2: a pursuer bike pulled the riding player over (vehicle index), just before the catch.
signal pulled_over(idx: int)
## w10-world2: a catch at one star paid the fine on the spot.
signal fined(amount: int)

const STAR_HEAT: Array[float] = [4.0, 12.0, 25.0]
const LOSE_S: Array[float] = [12.0, 20.0, 30.0]
const SEARCH_R: Array[float] = [30.0, 40.0, 50.0]
const OFFICER_KO_HEAT: float = 5.0
const IDLE_DECAY: float = 0.2
const SIGHT_R: float = 45.0
const RAYS_PER_TICK: int = 3
const SIGHT_EVERY_S: float = 0.25        # Wave 11 (perf margin): each officer looks for him at 4 Hz, staggered
const EYE_Y: float = 1.6
const CHEST_Y: float = 1.3
const CIRCLE_AFTER_S: float = 0.5
const LABEL_CAMPUS: String = "BẢO VỆ ĐANG TÌM"
const LABEL_STREET: String = "CẢNH SÁT ĐANG TRUY"
const LABEL_WATCH: String = "DÂN PHÒNG ĐANG TÌM"       # w10-world2: 1 star on the streets
const LABEL_MR_T: String = "MR.T ĐANG TÌM"             # 2-3 stars on campus
const LABEL_BLOCK: String = "CẢ KHU PHỐ ĐANG TÌM"      # 3 stars on the streets
const GUARDS: Array[int] = [2, 4, 6]
const SPAWN_MIN: float = 25.0
const SPAWN_MAX: float = 45.0
const DESPAWN_R: float = 110.0
const MAX_OFFICERS: int = 12
const SPAWNS_PER_MAINTAIN: int = 2
const MAINTAIN_S: float = 1.0
const GIVE_UP_DESPAWN_S: float = 20.0
const BIKES: Array[int] = [1, 2, 3]
const SECOND_WAVE_S: float = 30.0
const CATCH_R: float = 1.2
const CATCH_S: float = 1.5
const STUCK_REPLACE_S: float = 3.0       # an officer pinned this long out of view is replaced ...
const STUCK_FORCE_S: float = 8.0         # ... and after this long even in view
const BUSTED_TIMELINE: String = "res://scripts/cine/timelines/wanted_busted.gd"
const T_TOLD_OFF: String = "Chú Bảy nói giùm: bảo vệ chỉ nhắc nhở thôi"
const RADAR_RED := Color("#FF3B3B")
## w10-world2: the 4 Hz slow tick, the telling-off level, the room, change clothes, the tips.
const SLOW_S: float = 0.25
const TELL_HEAT: float = 1.5
const TELL_OFF_HEAT: float = 0.75        # the level stays until the fading heat is below this (about 4 s at IDLE_DECAY)
const TELL_R: float = 20.0
const TELL_GAP_S: float = 20.0
const TELL_SAY_S: float = 2.5
const TELL_LABEL: String = "BỊ NHẮC NHỞ"
const TELL_LINE: String = "Ê, cậu kia!"
const ROOM_DECAY_K: float = 5.0
const CLOTHES_CD_S: float = 300.0
const CLOTHES_STARS: int = 2
## [id, the fewest stars it is shown at, the line]; each once a run, the first one not yet shown on every star rise.
const TIPS: Array = [
	["lose", 1, "Mẹo: khuất tầm nhìn một lúc là mất dấu"],
	["hide", 1, "Mẹo: núp vào thùng rác xanh khi không ai thấy"],
	["pay", 1, "Mẹo: 1 sao bị bắt chỉ mất 50 Cóc Vàng"],
	["sorry", 1, "Mẹo: cúi chào xin lỗi khi mới 1 sao"],
	["clothes", 2, "Mẹo: về phòng thay đồ là hết bị nhận ra"],
	["bus", 1, "Mẹo: lên VèoBus khi không ai thấy"],
]
static var tips_shown: Dictionary = {}
const BIKE_HIT_KMH: float = 30.0
const BIKE_HIT_HEAT: float = 1.0
const BIKE_TRIPLE_N: int = 3
const BIKE_TRIPLE_S: float = 10.0
const BIKE_TRIPLE_HEAT: float = 4.0
const MARKER_FREE_M: float = 150.0
const BIKE_CATCH_R: float = 6.0
const BIKE_CATCH_S: float = 3.0
const FINE_CV: int = 50
const T_FINE: String = "Đóng phạt 50 Cóc Vàng tại chỗ"
const T_FINE_LINE: String = "Lần sau chú phạt nặng hơn đấy!"
const BOX_AHEAD_M: float = 5.0
const BOX_SIDE_M: float = 2.4
const VAN_SAY_S: float = 6.0
const VAN_SAY_SHOW_S: float = 3.5
const MEGAPHONE: String = "res://scripts/audio/Megaphone.gd"
## The van's offence lines by WantedDirector.last_cause (the rest: "").
const VAN_LINES: Dictionary = {
	"bike_hit": "Loa loa! Thanh niên chạy xe tông người đi đường, bà con chú ý!",
	"dat_xe": "Loa loa! Có bạn phóng xe trong sân, xuống dắt bộ ngay!",
	"officer": "Loa loa! Có đối tượng xô ngã cán bộ, bà con chú ý!",
	"": "Loa loa! Có đối tượng gây rối trật tự khu phố, bà con chú ý!",
}

var heat: float = 0.0
var stars: int = 0
var peak_stars: int = 0                  # the most stars since the level was last 0
var last_clear: String = ""             # "escape" (the stars ran out), "clear" (clear()) or "fine", set before cleared
var state: String = "free"
var player: ThirdPersonController
var roam: Node
var md: MapData
var traffic: RoamTraffic
var vice_hud: ViceHUD
var classic_stars: ViceStars
var is_campus_fn: Callable
var campus_poly: PackedVector2Array = PackedVector2Array()
var observers: Array = []
var last_seen: Vector3 = Vector3.ZERO
var seen: bool = false
var seen_t: float = 0.0
## Officer spawning (Tasks 8-9). Tests of the heat / decay logic switch it off.
var spawning: bool = true
## Tests: (role: String, near: Vector3) -> Variant (Vector3 or null) replaces the ring search for spawn points.
var spawn_fn: Callable
## false = officers never bust the player (Task 10 implements busting; tests and the performance gate switch it off).
var catch_enabled: bool = true
var officers_spawned: int = 0
var _maintain_t: float = 0.0
var _give_up_t: float = 0.0
var _rng := RandomNumberGenerator.new()
var three_star_t: float = 0.0
var second_wave: bool = false
var pending_bikes: Array[int] = []       # police bikes on their way (RoamTraffic indices)
var bikes_sent: int = 0
var catch_t: float = 0.0
var busts: int = 0
var catcher: String = ""
var bust_on_campus: bool = false
var cine_opts: Dictionary = {}           # extra play_cinematic opts (tests: {"manual": true, "music": false})
var stamp: BustedStamp = null
var stamp_manual: bool = false           # tests drive the stamp with stamp.step_real()
var service: CommunityService = null
## w10-world2 (spec 10.3 "Punishments"): the busts' punishments alternate, the chore first, then "Bản kiểm điểm"
## (ApologyNote), per director (a fresh FreeRoam starts with the chore). bust_at: where the catch happened (the chore
## goes to the nearest verge of it).
var note: ApologyNote = null
var punishments: int = 0
var punishment: String = ""              # "chore" or "note" while state is "service"
var bust_at: Vector3 = Vector3.ZERO
var _ray_i: int = 0
var _ray_due: float = 0.0                # rays owed to the round robin (SIGHT_EVERY_S)
var _box_d := PackedFloat32Array([INF, INF])   # _box_step's two nearest bikes, reused
var _sees: Dictionary = {}               # observer instance id -> latest line-of-sight result
## Where the officers look for the player this tick (target_pos() once per tick).
var target: Vector3 = Vector3.ZERO
var _officers: Array[Officer] = []
var _ex: Array[RID] = []
var _ex_dirty: bool = true
var _rq := PhysicsRayQueryParameters3D.new()
var _spawn_budget: int = 0
var _was_campus: int = -1                # -1 unknown, 0 street, 1 campus (HUD label)
var _catch_o: Officer = null
var officers_replaced: int = 0           # stuck officers replaced (tests)
## FreeRoam: the map is open (the classic star row hides like the ViceHUD).
var hud_hidden: bool = false
## w10-world2: seconds since setup (every tick, idle or not: the cooldowns run on it).
var clock: float = 0.0
## The telling-off level is on (heat >= TELL_HEAT, no star); tell_offs counts the reactions shown.
var telling_off: bool = false
var tell_offs: int = 0
var tell_ped: Node3D = null
var room_decay: bool = false
## The roam meta "in_room" at the last slow tick (home's room; a missing meta is false).
var in_room: bool = false
## HideSpots: the player is hidden (nobody sees him); hide_k is the lose timer's speed while hidden (3 when he got in
## unseen, 1 when seen going in).
var hidden: bool = false
var hide_k: float = 1.0
var clothes_ready_at: float = -INF
var clothes_changes: int = 0
## The cause of the latest heat ("bike_hit", "officer", "dat_xe", a weapon cause, ...): the van's offence line.
var last_cause: String = ""
## Tests: the tips go to this list instead of roam.flash_hint when set (the line, in order).
var tip_log: Array[String] = []
var _slow_t: float = 0.0
var _tell_at: float = -INF
var _blink: bool = true
var _tell_bubble: Label3D = null
var _tell_left: float = 0.0
## Bike heat: the hits that counted, their clock times inside BIKE_TRIPLE_S; the catch on the bike.
var bike_hits: int = 0
var _hit_times: Array[float] = []
var bike_catch_t: float = 0.0
var bike_catches: int = 0
## The ladder: fines paid, the van (RoamTraffic index, -1 none) and whether it sees him, the box-in slots (vehicle
## indices: [ahead, beside]).
var fines: int = 0
var van_idx: int = -1
var van_sees: bool = false
var van_says: int = 0
var van_line: String = ""
var box: Array[int] = []
## A pursuer bike chasing the riding player off its lane (within SIGHT_R) sees him: the lose timer waits (slow tick).
var chase_sees: bool = false
var _van_t: float = 0.0
var _van_label: Label3D = null
var _van_mega: Object = null
var _van_label_left: float = 0.0
var _bike_node: Node3D = null


## opts: player, roam (FreeRoam: roam_position, find_free_spot, play_cinematic, bike), md (MapData: campus plot), traffic,
## vice_hud, classic_stars, is_campus_fn (tests: Vector3 -> bool). Call after add_child.
func setup(opts: Dictionary) -> void:
	player = opts.get("player")
	roam = opts.get("roam")
	md = opts.get("md")
	traffic = opts.get("traffic")
	if traffic:
		traffic.police_target_fn = target_pos
		traffic.police_slot_fn = police_slot    # w10-world2: the box-in
		traffic.police_arrived.connect(_on_police_arrived)
	vice_hud = opts.get("vice_hud")
	classic_stars = opts.get("classic_stars")
	is_campus_fn = opts.get("is_campus_fn", Callable())
	if md:
		var lm: Variant = md.landmark("campus_plot")
		if lm is Array:
			campus_poly = MapData.poly(lm)
	_rq.collide_with_areas = false
	target = target_pos()
	refresh_hud()
	var bs: Variant = roam.get("blip_sources") if roam else null
	if bs is Array and not (bs as Array).has(self):
		(bs as Array).append(self)        # w9-allies: wanted_radar blips
	var sp: Variant = roam.get("pedestrians") if roam else null
	if sp is Object and is_instance_valid(sp) and (sp as Object).has_signal("pedestrian_hit"):
		(sp as Object).connect("pedestrian_hit", _on_ped_hit)   # w10-world2: bike heat


func _exit_tree() -> void:
	if state == "stamp":
		_set_cine_flag(false)            # FreeRoam left during the stamp: do not leave the pause menu locked


## Where the officers look for the player: the bike while riding (FreeRoam.roam_position), else the player.
func target_pos() -> Vector3:
	if roam and roam.has_method("roam_position"):
		return roam.call("roam_position")
	return player.global_position if player else Vector3.ZERO


func is_campus(p: Vector3) -> bool:
	if is_campus_fn.is_valid():
		return bool(is_campus_fn.call(p))
	return campus_poly.size() >= 3 and Geometry2D.is_point_in_polygon(Vector2(p.x, p.z), campus_poly)


static func stars_for(h: float) -> int:
	var n: int = 0
	for i: int in STAR_HEAT.size():
		if h >= STAR_HEAT[i] - 1e-6:
			n = i + 1
	return n


## Heat from mayhem (WeaponDirector.mayhem). Ignored while busted / in community service. Every crime restarts the search
## at the player's position.
func add_heat(amount: float, _at: Vector3 = Vector3.ZERO, _cause: String = "") -> void:
	if state != "free" or amount <= 0.0:
		return
	heat += amount
	if _cause != "":
		last_cause = _cause
	last_seen = target_pos()
	seen_t = 0.0
	var n: int = stars_for(heat)
	if n > stars:
		stars = n
		_on_stars_changed()
	elif stars == 0:
		_tell_check()                        # w10-world2: the telling-off level at once, not at the next slow tick


func add_observer(n: Node3D) -> void:
	if not observers.has(n):
		observers.append(n)
		_ex_dirty = true


func remove_observer(n: Node3D) -> void:
	observers.erase(n)
	_sees.erase(n.get_instance_id())
	_ex_dirty = true


func _physics_process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	clock += delta
	if state != "free":
		return
	if stars == 0 and heat <= 0.0 and observers.is_empty() and not telling_off:
		return                               # idle (most of the game): nothing to do
	target = target_pos()
	_prune()
	_slow_t -= delta
	if _slow_t <= 0.0:
		_slow_t = SLOW_S
		_slow_tick()
	if stars == 0:
		heat = maxf(0.0, heat - IDLE_DECAY * delta * (ROOM_DECAY_K if room_now() else 1.0))
		seen = false
		_retire(delta)
		_update_search()
		return
	_give_up_t = 0.0
	if stars == 3:
		three_star_t += delta
		second_wave = second_wave or three_star_t >= SECOND_WAVE_S
	else:
		three_star_t = 0.0
		second_wave = false
	_maintain_t -= delta
	if _maintain_t <= 0.0:
		_maintain_t = MAINTAIN_S
		_maintain()
	if _spawn_budget > 0:
		_spawn_one()
	if hidden or room_now():
		seen = false                         # w10-world2: in a hide spot or the room nobody sees him (no rays)
		if not _sees.is_empty():
			_blind()
	else:
		_los_step(delta)
		seen = seen or chase_sees            # w10-world2: the bike chasing him sees him
	if seen:
		seen_t = 0.0
		last_seen = target
	else:
		seen_t += delta * lose_k()
		if seen_t >= lose_s():
			_drop_star()
	if stars > 0 and not star1_safe():
		_check_catch(delta)
	_update_search()


func _los_step(delta: float) -> void:
	var n: int = observers.size()
	if n == 0:
		seen = false
		return
	_ray_due = minf(_ray_due + float(n) * delta / SIGHT_EVERY_S, float(RAYS_PER_TICK))
	if _ray_due < 1.0 and _sees.size() >= n:
		seen = _any_sees()
		return
	_refresh_ex()
	var chest: Vector3 = target + Vector3(0.0, CHEST_Y, 0.0)
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if _sees.size() < n:                     # somebody new: his first look is now
		for nw: Node3D in observers:
			if not _sees.has(nw.get_instance_id()):
				_look(nw, chest, space)
	for k: int in mini(int(_ray_due), n):
		_ray_i = (_ray_i + 1) % n
		_look(observers[_ray_i], chest, space)
	_ray_due -= floorf(_ray_due)
	seen = _any_sees()


## The shared query's exclusions, rebuilt only when somebody came or went (_ex_dirty).
func _refresh_ex() -> void:
	if _ex_dirty or _ex.is_empty():
		_ex = _ray_exclusions()
		_rq.exclude = _ex
		_ex_dirty = false


func _look(o: Node3D, chest: Vector3, space: PhysicsDirectSpaceState3D) -> void:
	var v: bool = _sight(o, chest, space)
	_sees[o.get_instance_id()] = v
	if o is Officer:
		(o as Officer).sees_player = v
	elif "sees_player" in o:
		o.set("sees_player", v)


func _any_sees() -> bool:
	for id: int in _sees:
		if _sees[id]:
			return true
	return false


## One line-of-sight ray of the round robin (the shared query, its exclusions already set).
func _sight(o: Node3D, chest: Vector3, space: PhysicsDirectSpaceState3D) -> bool:
	if o is Officer:
		if (o as Officer).is_down():
			return false
	elif o.has_method("is_down") and bool(o.call("is_down")):
		return false
	var eye: Vector3 = o.global_position + Vector3(0.0, EYE_Y, 0.0)
	if eye.distance_squared_to(chest) > SIGHT_R * SIGHT_R:
		return false
	_rq.from = eye
	_rq.to = chest
	return space.intersect_ray(_rq).is_empty()


## Line of sight from an observer's eyes to the player's chest within SIGHT_R (a knocked-out officer sees nothing). The
## officers, the player, the bike and the traffic do not block it; buildings and people do.
func can_see(o: Node3D, ex: Array[RID] = []) -> bool:
	if o.has_method("is_down") and bool(o.call("is_down")):
		return false
	var eye: Vector3 = o.global_position + Vector3(0.0, EYE_Y, 0.0)
	var chest: Vector3 = target_pos() + Vector3(0.0, CHEST_Y, 0.0)
	if eye.distance_to(chest) > SIGHT_R or not is_inside_tree():
		return false
	var rq := PhysicsRayQueryParameters3D.create(eye, chest)
	rq.exclude = ex if not ex.is_empty() else _ray_exclusions()
	rq.collide_with_areas = false
	return get_world_3d().direct_space_state.intersect_ray(rq).is_empty()


## w10-world2: every observer loses sight of him at once (he hid or went into the room).
func _blind() -> void:
	for o: Node3D in observers:
		if "sees_player" in o:
			o.set("sees_player", false)
	_sees.clear()


## w10-world2 (HideSpots): somebody has line of sight to him within r m right now (an observer's latest ray, or a
## pursuing bike while it sees him).
func seen_within(r: float) -> bool:
	if not seen:
		return false
	var p: Vector3 = target_pos()
	for o: Node3D in observers:
		if bool(_sees.get(o.get_instance_id(), false)) and WeaponMath.flat(o.global_position, p) <= r:
			return true
	return chase_sees and traffic != null and traffic.pursuer_near(p, r) >= 0


func _ray_exclusions() -> Array[RID]:
	var ex: Array[RID] = []
	for ob: Variant in observers:
		if ob is CollisionObject3D:
			ex.append((ob as CollisionObject3D).get_rid())
	if player:
		ex.append(player.get_rid())
	if roam and roam.get("bike") is CollisionObject3D:
		ex.append((roam.get("bike") as CollisionObject3D).get_rid())
	if traffic:
		for b: Variant in traffic.bodies():
			ex.append((b as CollisionObject3D).get_rid())
	return ex


func _drop_star() -> void:
	stars -= 1
	heat = STAR_HEAT[stars - 1] if stars > 0 else 0.0
	seen_t = 0.0
	_on_stars_changed()
	if stars == 0:
		var pk: int = peak_stars
		peak_stars = 0
		last_clear = "escape"
		escaped.emit(pk)
		cleared.emit()


## The seconds unseen before a star drops (LOSE_S with Perks wanted_lose; halved by Người nhà's telling-off; at one star
## x Perks star1_lose, the guard outfit: Wave 11, world2 M4).
func lose_s() -> float:
	return LOSE_S[clampi(stars, 1, 3) - 1] * Perks.mul("wanted_lose") * (0.5 if star1_safe() else 1.0) \
		* (Perks.mul("star1_lose") if stars == 1 else 1.0)


## w10-world2: how fast the lose timer runs: ROOM_DECAY_K in the room, hide_k in a hide spot, else 1.
func lose_k() -> float:
	if room_now():
		return ROOM_DECAY_K
	return hide_k if hidden else 1.0


## w10-world2: the room's decay is on (in_room_decay(true) or the roam meta "in_room", read at the slow tick).
func room_now() -> bool:
	return room_decay or in_room


## w10-world2 (home's contract): Phòng 0611: heat and the lose timer run ROOM_DECAY_K times as fast, nobody sees him.
func in_room_decay(on: bool) -> void:
	room_decay = on


## w10-world2 (home's contract, spec 10.3 "Thay đồ"): clears up to CLOTHES_STARS stars. Refused (false) outside "free",
## with no star, while seen, and within CLOTHES_CD_S of the last change. A change down to 0 stars is an escape.
func change_clothes() -> bool:
	if state != "free" or stars <= 0 or seen or clock < clothes_ready_at:
		return false
	clothes_ready_at = clock + CLOTHES_CD_S
	clothes_changes += 1
	set_stars(maxi(0, stars - CLOTHES_STARS), true)
	return true


## Seconds left before change_clothes() works again (0 = ready).
func clothes_cooldown() -> float:
	return maxf(0.0, clothes_ready_at - clock)


## Puts the level at n stars (below the current only): the heat to that star's threshold, the lose timer restarts. At 0:
## escaped(peak) when as_escape (a way out: change clothes), then cleared.
func set_stars(n: int, as_escape: bool = false) -> void:
	n = clampi(n, 0, stars)
	if n == stars:
		return
	stars = n
	heat = STAR_HEAT[stars - 1] if stars > 0 else 0.0
	seen_t = 0.0
	_on_stars_changed()
	if stars == 0:
		var pk: int = peak_stars
		peak_stars = 0
		last_clear = "escape" if as_escape else "clear"
		if as_escape:
			escaped.emit(pk)
		cleared.emit()


# ---------------------------------------------------------------------------
# w10-world2: the slow tick (4 Hz), the telling-off level, the tips
# ---------------------------------------------------------------------------
func _slow_tick() -> void:
	in_room = roam != null and bool(roam.get_meta(&"in_room", false))
	_bike_catch_step()
	_box_step()
	_van_step()
	_tell_check()
	if telling_off:
		_blink = not _blink
		refresh_hud()
	if _tell_left > 0.0:
		_tell_left -= SLOW_S
		_tell_follow()


## The telling-off level follows the heat: on at TELL_HEAT with no star, off at a star or once the heat fades below
## TELL_OFF_HEAT.
func _tell_check() -> void:
	var lim: float = TELL_OFF_HEAT if telling_off else TELL_HEAT
	var on: bool = state == "free" and stars == 0 and heat >= lim - 1e-6
	if on == telling_off:
		return
	telling_off = on
	_blink = true
	refresh_hud()
	if on and clock - _tell_at >= TELL_GAP_S:
		_tell_at = clock
		tell_offs += 1
		_tell_off_reaction()
		told_off.emit(target_pos())


## The nearest pedestrian on his feet within TELL_R turns and waves at the player, TELL_LINE over his head. Nobody near:
## only the HUD line.
func _tell_off_reaction() -> void:
	var p: Vector3 = target_pos()
	var best: Node3D = null
	var bd: float = TELL_R
	var sp: Variant = roam.get("pedestrians") if roam else null
	if sp != null and is_instance_valid(sp) and (sp as Object).has_method("pedestrians"):
		for v: Variant in (sp as Object).call("pedestrians"):
			if not is_instance_valid(v) or not (v is Pedestrian):
				continue
			var ped: Pedestrian = v
			if not ped.can_react_emote():
				continue
			var d: float = WeaponMath.flat(ped.global_position, p)
			if d < bd:
				bd = d
				best = ped
	if best == null:
		return
	(best as Pedestrian).react_emote("shout", p, TELL_SAY_S)
	tell_ped = best
	if _tell_bubble == null:
		_tell_bubble = Label3D.new()
		_tell_bubble.name = "TellOff"
		_tell_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_tell_bubble.font_size = 40
		_tell_bubble.pixel_size = 0.005
		_tell_bubble.outline_size = 10
		_tell_bubble.outline_modulate = Color(0.08, 0.04, 0.12, 0.95)
		_tell_bubble.no_depth_test = true
		_tell_bubble.top_level = true
		add_child(_tell_bubble)
	_tell_bubble.text = TELL_LINE
	_tell_bubble.visible = true
	_tell_left = TELL_SAY_S
	_tell_follow()


func _tell_follow() -> void:
	if _tell_bubble == null:
		return
	if _tell_left <= 0.0 or tell_ped == null or not is_instance_valid(tell_ped):
		_tell_bubble.visible = false
		tell_ped = null
		return
	_tell_bubble.global_position = tell_ped.global_position + Vector3(0.0, 2.25, 0.0)


## The player rides his bike (FreeRoam.mounted).
func mounted() -> bool:
	return roam != null and bool(roam.get("mounted"))


# ---------------------------------------------------------------------------
# w10-world2: bike heat and the catch on the bike (spec 10.2)
# ---------------------------------------------------------------------------
func _on_ped_hit(_ped: Node, kind: String) -> void:
	if kind != "bike":
		return
	var b: Variant = roam.get("bike") if roam else null
	if not (b is Object) or not is_instance_valid(b):
		return
	# PedestrianSpawner keeps BIKE_SPEED_KEEP of the speed before it sends the signal
	bike_hit(float((b as Object).get("current_speed_ms")) / PedestrianSpawner.BIKE_SPEED_KEEP * 3.6)


## A pedestrian knocked down by the bike at `kmh` (the speed before the hit): BIKE_HIT_HEAT at BIKE_HIT_KMH or more, and
## BIKE_TRIPLE_HEAT more for the BIKE_TRIPLE_N-th inside BIKE_TRIPLE_S. false = it did not count.
func bike_hit(kmh: float) -> bool:
	if kmh < BIKE_HIT_KMH - 1e-3 or state != "free" or not bike_heat_ok():
		return false
	bike_hits += 1
	while not _hit_times.is_empty() and clock - _hit_times[0] > BIKE_TRIPLE_S:
		_hit_times.remove_at(0)
	_hit_times.append(clock)
	add_heat(BIKE_HIT_HEAT, target_pos(), "bike_hit")
	if _hit_times.size() >= BIKE_TRIPLE_N:
		_hit_times.clear()
		add_heat(BIKE_TRIPLE_HEAT, target_pos(), "bike_hit")
	return true


## Bike heat counts: no story mission, no cinematic, no shown story marker within MARKER_FREE_M (the commute is free).
func bike_heat_ok() -> bool:
	if roam == null:
		return true
	if roam.has_method("story_mission_active") and bool(roam.call("story_mission_active")):
		return false
	if roam.get("cine_player") != null:
		return false
	if RoamEvents.running(roam):
		return false                         # a roadside story's chase or drag is a small mission
	return not near_story_marker(target_pos(), MARKER_FREE_M)


## A shown story marker (StoryRoam.marker_pos, the map plane) within r of p.
func near_story_marker(p: Vector3, r: float) -> bool:
	var sr: Variant = roam.get("story_roam") if roam else null
	if not (sr is Object) or not is_instance_valid(sr):
		return false
	var mp: Variant = (sr as Object).get("marker_pos")
	if not (mp is Dictionary):
		return false
	var p2 := Vector2(p.x, p.z)
	for v: Variant in (mp as Dictionary).values():
		if v is Vector2 and (v as Vector2).distance_to(p2) <= r:
			return true
	return false


## At the slow tick: a pursuer bike within BIKE_CATCH_R of the riding player; BIKE_CATCH_S in all (any pursuer) pulls
## him over.
func _bike_catch_step() -> void:
	if stars == 0 or state != "free" or not catch_enabled or traffic == null or not mounted() or star1_safe() or room_now():
		bike_catch_t = 0.0
		return
	var idx: int = traffic.pursuer_near(target_pos(), BIKE_CATCH_R)
	if idx < 0:
		bike_catch_t = 0.0
		return
	bike_catch_t += SLOW_S
	if bike_catch_t >= BIKE_CATCH_S - 1e-6:
		_pull_over(idx)


## The whistle, the rider gets off beside his bike (a free spot near when the side is blocked), then the catch. Nowhere
## to get off: tried again at the next slow tick.
func _pull_over(idx: int) -> void:
	var ok: bool = roam.has_method("dismount_bike") and bool(roam.call("dismount_bike"))
	if not ok and roam.has_method("find_free_spot"):
		var t: Vector3 = target_pos()
		var spot: Variant = roam.call("find_free_spot", t, t.y, 4)
		ok = spot is Vector3 and bool(roam.call("dismount_bike", spot))
	if not ok or mounted():
		bike_catch_t = BIKE_CATCH_S - SLOW_S
		return
	bike_catch_t = 0.0
	bike_catches += 1
	StingerAudio.one_shot(self, "whistle", -2.0)
	pulled_over.emit(idx)
	var dp: bool = idx < traffic.vehicles.size() and (traffic.vehicles[idx] as RoamTraffic.Vehicle).kind == RoamTraffic.Kind.DAN_PHONG
	_caught("dan_phong" if dp else "police", null)


## A catch by `role` (o = the officer, null for a pursuer bike): at one star the fine when he can pay, else the bust.
func _caught(role: String, o: Officer) -> void:
	if stars == 1 and pay_fine(o):
		return
	if o != null:
		bust(o)
	else:
		bust_as(role)


## The 1-star fine (spec 10.3): FINE_CV from the wallet on the spot, the catcher's line, the stars clear (no escape).
## false (the bust instead) when the wallet is short.
func pay_fine(o: Officer = null) -> bool:
	if state != "free" or not Progress.spend(FINE_CV, "phạt"):
		return false
	fines += 1
	catch_t = 0.0
	bike_catch_t = 0.0
	if o != null and is_instance_valid(o):
		o.say(T_FINE_LINE)
	if roam != null and roam.has_method("flash_hint"):
		roam.call("flash_hint", T_FINE)
	fined.emit(FINE_CV)
	clear("fine")                            # "fine" is set before cleared: no getaway (mischief2's CatDuoi reads it)
	return true


# ---------------------------------------------------------------------------
# w10-world2: the box-in and the xe loa phường (spec 10.3)
# ---------------------------------------------------------------------------
## RoamTraffic.police_slot_fn: where pursuing bike idx rides: the box-in slots at 2+ stars (one BOX_AHEAD_M ahead of the
## riding player, one BOX_SIDE_M to his right), null for the rest (RoamTraffic's point behind him).
func police_slot(idx: int) -> Variant:
	var k: int = box.find(idx)
	if k < 0:
		return null
	if _bike_node == null or not is_instance_valid(_bike_node):
		var b: Variant = roam.get("bike") if roam else null
		_bike_node = b as Node3D if b is Node3D else null
		if _bike_node == null:
			return null
	var xf: Transform3D = _bike_node.global_transform
	var fwd := Vector3(-xf.basis.z.x, 0.0, -xf.basis.z.z)
	fwd = fwd.normalized() if fwd.length_squared() > 1e-6 else Vector3(0.0, 0.0, -1.0)
	var p: Vector3 = xf.origin + (fwd * BOX_AHEAD_M if k == 0 else Vector3(-fwd.z, 0.0, fwd.x) * BOX_SIDE_M)
	return Vector2(p.x, p.z)


## At the slow tick: the box-in slots go to the two nearest pursuing police bikes (2+ stars, riding, streets); a bike
## chasing him off its lane within SIGHT_R sees him (chase_sees), never through a wall (its 4 Hz ray) or up to a deck.
func _box_step() -> void:
	box.clear()
	chase_sees = false
	if stars == 0 or traffic == null or not mounted() or state != "free":
		return
	var t2 := Vector2(target.x, target.z)
	var lvl: bool = RoamTraffic.level_ok(target.y)
	var a: int = -1                          # the nearest and the second nearest (no arrays, no sort)
	var b: int = -1
	_box_d[0] = INF
	_box_d[1] = INF
	for v: Variant in traffic.vehicles:
		var c: RoamTraffic.Vehicle = v
		if not c.active or not c.pursuing:
			continue
		var d: float = c.pos.distance_to(t2)
		chase_sees = chase_sees or (lvl and not c.wall and d <= SIGHT_R)
		if c.kind == RoamTraffic.Kind.POLICE and stars >= 2:
			if d < _box_d[0]:
				_box_d[1] = _box_d[0]
				b = a
				_box_d[0] = d
				a = c.idx
			elif d < _box_d[1]:
				_box_d[1] = d
				b = c.idx
	if a >= 0:
		box.append(a)
	if b >= 0:
		box.append(b)


## At the slow tick: the van rides while there are 3 stars on the streets; its sight keeps last_seen on the player (the
## search circle follows him); every VAN_SAY_S it names the offence.
func _van_step() -> void:
	if van_idx >= 0 and (traffic == null or not traffic.is_police_riding(van_idx)):
		van_idx = -1                         # stopped (lost him) or recycled: a fresh one comes at the next maintain
		_van_quiet()
	if van_idx >= 0 and (stars < 3 or state != "free" or is_campus(target)):
		traffic.release_vehicle(van_idx)
		van_idx = -1
		_van_quiet()
	van_sees = false
	if van_idx < 0:
		_van_say_tick()
		return
	var body: Node3D = traffic.vehicles[van_idx].body
	if not (hidden or room_now()) and is_inside_tree():   # Wave 11 (world2 M8): not in a hide spot or his room
		_refresh_ex()
		van_sees = _sight(body, target + Vector3(0.0, CHEST_Y, 0.0), get_world_3d().direct_space_state)
	if van_sees and not seen:
		last_seen = target
	_van_t -= SLOW_S
	if _van_t <= 0.0:
		_van_t = VAN_SAY_S
		_van_say(body)
	_van_say_tick()


func _van_say(body: Node3D) -> void:
	van_line = String(VAN_LINES.get(last_cause, VAN_LINES[""]))
	van_says += 1
	if ResourceLoader.exists(MEGAPHONE):
		if _van_mega == null or not is_instance_valid(_van_mega) or (_van_mega as Node).get_parent() != body:
			_van_quiet()
			var m: Script = load(MEGAPHONE)
			_van_mega = m.call("attach", body, "")   # no cry of its own: it speaks only the say() lines below
		if _van_mega != null:
			_van_mega.call("say", van_line)
			return
	if _van_label == null or not is_instance_valid(_van_label):
		_van_label = Label3D.new()
		_van_label.name = "VanLine"
		_van_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_van_label.font_size = 36
		_van_label.pixel_size = 0.005
		_van_label.outline_size = 10
		_van_label.outline_modulate = Color(0.08, 0.04, 0.12, 0.95)
		_van_label.modulate = Color("#FFE27A")
		_van_label.no_depth_test = true
		_van_label.width = 520.0
		_van_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if _van_label.get_parent() != body:
		if _van_label.get_parent() != null:
			_van_label.get_parent().remove_child(_van_label)
		body.add_child(_van_label)
		_van_label.position = Vector3(0.0, 2.9, 0.0)
	_van_label.text = van_line
	_van_label.visible = true
	_van_label_left = VAN_SAY_SHOW_S


## The van is gone or released: its Megaphone is freed (it would go on speaking), the fallback line hidden.
func _van_quiet() -> void:
	if _van_mega != null and is_instance_valid(_van_mega):
		(_van_mega as Node).queue_free()
	_van_mega = null
	if _van_label != null and is_instance_valid(_van_label):
		_van_label.visible = false
	_van_label_left = 0.0


func _van_say_tick() -> void:
	if _van_label_left <= 0.0:
		return
	_van_label_left -= SLOW_S
	if _van_label_left <= 0.0 and _van_label != null and is_instance_valid(_van_label):
		_van_label.visible = false


## The van and the aunty count toward MAX_OFFICERS.
func officer_load() -> int:
	return _officers.size() + (1 if van_idx >= 0 else 0)


## One way-out tip a star rise, each once a run (TIPS): the first not yet shown whose star count fits.
func _tip() -> void:
	for t: Array in TIPS:
		var id: String = String(t[0])
		if tips_shown.has(id) or stars < int(t[1]):
			continue
		if id == "pay" and stars != 1:
			continue
		tips_shown[id] = true
		var line: String = String(t[2])
		tip_log.append(line)
		if roam != null and roam.has_method("flash_hint"):
			roam.call("flash_hint", line)
		return


## Người nhà (campus_star1_safe): one star on campus is only a telling-off.
func star1_safe() -> bool:
	return stars == 1 and Perks.on("campus_star1_safe") and is_campus(target)


## Camera phường (wanted_radar): the pursuers on the radar while wanted (FreeRoam asks every blip source at the radar's rate).
func blips() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if stars == 0 or state != "free" or not Perks.on("wanted_radar"):
		return out
	for o: Officer in _officers:
		if is_instance_valid(o) and not o.is_down():
			out.append({"pos": Vector2(o.global_position.x, o.global_position.z), "color": RADAR_RED, "shape": "circle"})
	return out


func _on_stars_changed() -> void:
	var rose: bool = stars > peak_stars
	peak_stars = maxi(peak_stars, stars)
	if stars == 1 and star1_safe() and roam and roam.has_method("flash_hint"):
		roam.call("flash_hint", T_TOLD_OFF)
	elif rose and stars > 0:
		_tip()
	_tell_check()
	if stars == 0:
		three_star_t = 0.0
		second_wave = false
		_spawn_budget = 0
		catch_t = 0.0
		_release_bikes()                     # once, on the drop to 0 stars
	refresh_hud()
	stars_changed.emit(stars)


## Stars on ViceHUD (vice) or the classic row under the clock, with the campus / street label. Hidden while busted or in
## community service (state != "free") and, for the classic row, while the map is open.
func refresh_hud() -> void:
	var campus: bool = is_campus(target_pos())
	_was_campus = 1 if campus else 0
	var label: String = label_for(stars, campus)
	var shown: int = stars if state == "free" else 0
	var tell: bool = telling_off and shown == 0 and state == "free"
	if vice_hud:
		vice_hud.set_stars(shown, TELL_LABEL if tell else label)
		if tell:                                 # w10-world2: the hollow row blinks, the label stays
			vice_hud.stars.visible = _blink
			vice_hud.stars_label.visible = true
	if classic_stars:
		classic_stars.set_filled(shown)
		classic_stars.visible = (shown > 0 or (tell and _blink)) and not hud_hidden and not ViceHUD.style_active()


## w10-world2: the HUD line by stars (spec 10.3): 1 star "BẢO VỆ ĐANG TÌM" on campus, "DÂN PHÒNG ĐANG TÌM" on the streets;
## 2 stars "MR.T ĐANG TÌM" / "CẢNH SÁT ĐANG TRUY"; 3 stars "MR.T ĐANG TÌM" / "CẢ KHU PHỐ ĐANG TÌM".
static func label_for(n: int, campus: bool) -> String:
	if n <= 1:
		return LABEL_CAMPUS if campus else LABEL_WATCH
	if campus:
		return LABEL_MR_T
	return LABEL_STREET if n == 2 else LABEL_BLOCK


## The search circle (x, z, radius) while nobody has seen the player for CIRCLE_AFTER_S; ZERO otherwise.
func search_area() -> Vector3:
	if state == "free" and stars > 0 and not seen and seen_t >= CIRCLE_AFTER_S:
		return Vector3(last_seen.x, last_seen.z, search_radius())
	return Vector3.ZERO


func _update_search() -> void:
	if vice_hud and vice_hud.radar:
		vice_hud.radar.search = search_area()


func _prune() -> void:
	var gone: bool = false
	for i: int in range(observers.size() - 1, -1, -1):
		var o: Variant = observers[i]
		if not is_instance_valid(o) or not (o as Node).is_inside_tree():
			observers.remove_at(i)
			gone = true
	if not gone:
		return
	for i: int in range(_officers.size() - 1, -1, -1):
		if not is_instance_valid(_officers[i]) or not _officers[i].is_inside_tree():
			_officers.remove_at(i)
	var keep: Dictionary = {}
	for o2: Node3D in observers:
		var id: int = o2.get_instance_id()
		if _sees.has(id):
			keep[id] = _sees[id]
	_sees = keep
	_ex_dirty = true


## w8-world (spec 10.1, Reactions): a pedestrian points the player out at pos: the search centre moves there and the
## lose timer starts again (as if an officer had just seen the player). Ignored without a star or outside "free".
func report_sighting(pos: Vector3) -> void:
	if stars <= 0 or state != "free":
		return
	last_seen = pos
	seen_t = 0.0
	_update_search()


## Empty the level (end of community service; tests); why goes to last_clear before cleared ("clear", or "fine").
func clear(why: String = "clear") -> void:
	heat = 0.0
	stars = 0
	seen = false
	seen_t = 0.0
	_on_stars_changed()                      # also resets the second wave and releases the bikes
	_update_search()
	peak_stars = 0
	last_clear = why
	cleared.emit()


## A copy of the live officers (safe to iterate while despawning).
func officers() -> Array:
	var out: Array = []
	for o: Officer in _officers:
		if is_instance_valid(o):
			out.append(o)
	return out


func count_role(role: String) -> int:
	var n: int = 0
	for o: Officer in _officers:
		if is_instance_valid(o) and o.role == role:
			n += 1
	return n


func search_radius() -> float:
	return SEARCH_R[clampi(stars, 1, 3) - 1] * Perks.mul("wanted_search")


## Spawn an officer (role "guard" | "mr_t" | "police") at `at` or at a free spot 25-45 m from the player, out of view when
## possible. null when the cap is reached or no spot is found.
func spawn_officer(role: String, at: Variant = null) -> Officer:
	if officer_load() >= MAX_OFFICERS:
		return null
	var pos: Variant = at if at is Vector3 else _spawn_point(role)
	if not (pos is Vector3):
		return null
	var o := Officer.new()
	o.name = "Officer_%s_%d" % [role, officers_spawned]
	o.setup(role, self, player, 4000 + officers_spawned)
	o.position = (pos as Vector3) + Vector3(0.0, 0.05, 0.0)   # before add_child: never enter the tree at the origin
	add_child(o)
	o.knocked.connect(_on_officer_knocked)
	observers.append(o)
	_officers.append(o)
	_ex_dirty = true
	officers_spawned += 1
	if player and player.cam_ray:
		player.cam_ray.add_exception(o)
	var b: Variant = roam.get("bike") if roam else null
	if b is Node and (b as Node).get("spring_arm"):
		((b as Node).get("spring_arm") as SpringArm3D).add_excluded_object(o.get_rid())
	return o


func _on_officer_knocked(o: Officer) -> void:
	_sees[o.get_instance_id()] = false       # he sees nothing now, not at his next look
	add_heat(OFFICER_KO_HEAT, o.global_position, "officer")


func _spawn_point(role: String) -> Variant:
	var near: Vector3 = target_pos()
	if spawn_fn.is_valid():
		return spawn_fn.call(role, near)
	for k: int in 12:
		var a: float = _rng.randf() * TAU
		var r: float = _rng.randf_range(SPAWN_MIN, SPAWN_MAX)
		var q: Vector3 = near + Vector3(cos(a) * r, 0.0, sin(a) * r)
		if k < 8 and _in_view(q):
			continue
		if roam and roam.has_method("find_free_spot"):
			var s: Variant = roam.call("find_free_spot", q, near.y, 3)
			if s is Vector3:
				return s
		else:
			return q
	return null


func _in_view(p: Vector3) -> bool:
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	return cam != null and cam.global_position.distance_to(p) < 120.0 and cam.is_position_in_frustum(p + Vector3(0.0, 1.0, 0.0))


## Once per MAINTAIN_S: officers far away and out of view leave; campus (inside the plot): guards up to GUARDS[stars] and
## Mr.T from 2 stars; streets and residential: police bikes up to BIKES[stars] (+3 for the second wave after 30 s at
## 3 stars), counting the ones on their way and the officers already off their bikes. At most SPAWNS_PER_MAINTAIN per call.
## Also: officers pinned for STUCK_REPLACE_S out of view (or STUCK_FORCE_S anywhere) are replaced, the campus / street
## HUD label follows the player across the plot border, and the exclusion list of the sight rays is refreshed. The spawns
## themselves happen one per physics frame (_spawn_one) so a maintain never costs two ring searches in one frame.
func _maintain() -> void:
	var p: Vector3 = target
	_ex_dirty = true
	for o: Officer in officers():
		var far: bool = WeaponMath.flat(o.global_position, p) > DESPAWN_R
		var stuck: bool = o.can_catch() and o.stuck_s >= STUCK_REPLACE_S
		if (far or stuck) and (o.stuck_s >= STUCK_FORCE_S or not _in_view(o.global_position)):
			if stuck and not far:
				officers_replaced += 1
			_despawn(o)
	_trim_surplus()
	var campus: int = 1 if is_campus(p) else 0
	if campus != _was_campus:
		refresh_hud()
	if spawning and not star1_safe():
		_spawn_budget = SPAWNS_PER_MAINTAIN


## After a star drop: guards beyond GUARDS[stars] (and Mr.T below 2 stars) leave when out of view.
func _trim_surplus() -> void:
	var extra_g: int = count_role("guard") - GUARDS[stars - 1]
	var extra_t: int = count_role("mr_t") - (1 if stars >= 2 else 0)
	var extra_a: int = count_role("to_truong") - (1 if stars == 3 else 0)
	if extra_g <= 0 and extra_t <= 0 and extra_a <= 0:
		return
	for o: Officer in officers():
		if o.role == "guard" and extra_g > 0 and not _in_view(o.global_position):
			_despawn(o)
			extra_g -= 1
		elif o.role == "mr_t" and extra_t > 0 and not _in_view(o.global_position):
			_despawn(o)
			extra_t -= 1
		elif o.role == "to_truong" and extra_a > 0 and not _in_view(o.global_position):
			_despawn(o)
			extra_a -= 1


## One spawn of the current maintain budget: campus guards up to GUARDS[stars], then Mr.T from 2 stars; streets:
## police bikes up to BIKES[stars] (+ the second wave), never more police than the free officer slots.
func _spawn_one() -> void:
	_spawn_budget -= 1
	if is_campus(target):
		if count_role("guard") < GUARDS[stars - 1]:
			if spawn_officer("guard") == null:
				_spawn_budget = 0
		elif stars >= 2 and count_role("mr_t") == 0:
			spawn_officer("mr_t")
			_spawn_budget = 0
		else:
			_spawn_budget = 0
		return
	_prune_pending()
	if stars == 3:                           # w10-world2: the van, then the cô tổ trưởng, before the bikes
		if van_idx < 0 and traffic and officer_load() < MAX_OFFICERS:
			var vi: int = traffic.spawn_police(RoamTraffic.Kind.LOA_VAN)
			if vi >= 0:
				van_idx = vi
				_van_t = 1.0
				_ex_dirty = true
				return
		if count_role("to_truong") == 0 and officer_load() < MAX_OFFICERS:
			if spawn_officer("to_truong") != null:
				return
	var kind: int = RoamTraffic.Kind.DAN_PHONG if stars == 1 else RoamTraffic.Kind.POLICE
	var role: String = "dan_phong" if stars == 1 else "police"
	var police: int = count_role(role)
	var free_slots: int = MAX_OFFICERS - (officer_load() - police)
	var want: int = mini(BIKES[stars - 1] + (BIKES[2] if second_wave else 0), free_slots)
	if police + _pending_of(kind) < want:
		if not _send_bike(kind):
			_spawn_budget = 0
	else:
		_spawn_budget = 0


func _despawn(o: Officer) -> void:
	observers.erase(o)
	_officers.erase(o)
	_ex_dirty = true
	if _catch_o == o:
		_catch_o = null
		catch_t = 0.0
	if not is_instance_valid(o):
		return
	_sees.erase(o.get_instance_id())
	if player and player.cam_ray:
		player.cam_ray.remove_exception(o)
	var b: Variant = roam.get("bike") if roam else null
	if b is Node and (b as Node).get("spring_arm"):
		((b as Node).get("spring_arm") as SpringArm3D).remove_excluded_object(o.get_rid())
	o.queue_free()


## No stars: every officer gives up and walks away; those out of view vanish at once, the rest after GIVE_UP_DESPAWN_S.
func _retire(delta: float) -> void:
	var list: Array = officers()
	if list.is_empty():
		_give_up_t = 0.0
		return
	_give_up_t += delta
	for o: Officer in list:
		o.give_up()
		if _give_up_t >= GIVE_UP_DESPAWN_S or not _in_view(o.global_position):
			_despawn(o)


## A police bike (w10-world2: or a dân phòng) from the traffic, or (no traffic / no lane spot) the officer on foot
## (plan P9).
func _send_bike(kind: int = RoamTraffic.Kind.POLICE) -> bool:
	if traffic:
		var idx: int = traffic.spawn_police(kind)
		if idx >= 0:
			pending_bikes.append(idx)
			bikes_sent += 1
			_ex_dirty = true                     # a police body may have just been built
			return true
	return spawn_officer("dan_phong" if kind == RoamTraffic.Kind.DAN_PHONG else "police") != null


## Pending bikes of one kind.
func _pending_of(kind: int) -> int:
	var n: int = 0
	for i: int in pending_bikes:
		if traffic and i >= 0 and i < traffic.vehicles.size() and (traffic.vehicles[i] as RoamTraffic.Vehicle).kind == kind:
			n += 1
	return n


func _prune_pending() -> void:
	for i: int in range(pending_bikes.size() - 1, -1, -1):
		if traffic == null or not traffic.is_police_riding(pending_bikes[i]):
			pending_bikes.remove_at(i)


func _on_police_arrived(idx: int, at: Vector3) -> void:
	pending_bikes.erase(idx)
	if state != "free" or stars == 0:
		if traffic:
			traffic.release_police()         # arrived after the level ended: nobody gets off, the rest stop
		return
	var spot: Variant = roam.call("find_free_spot", at, at.y, 3) if roam and roam.has_method("find_free_spot") else at
	var dp: bool = traffic != null and (traffic.vehicles[idx] as RoamTraffic.Vehicle).kind == RoamTraffic.Kind.DAN_PHONG
	var o: Officer = spawn_officer("dan_phong" if dp else "police", spot if spot is Vector3 else at)
	if o:
		o.bike_idx = idx


func _release_bikes() -> void:
	pending_bikes.clear()
	van_idx = -1
	_van_quiet()
	box.clear()
	if traffic:
		traffic.release_police()


## Busted (spec section 5): an officer able to grab stays within CATCH_R of the player for CATCH_S while the player is on his
## feet, or reaches a knocked-down player (the comic tackle). Never while riding (player hidden) or with catch_enabled off.
func _check_catch(delta: float) -> void:
	if not catch_enabled or player == null or not player.visible or room_now():   # room_now: 19 m up in his room
		catch_t = 0.0
		return
	var p: Vector3 = player.global_position
	var near: Officer = null
	var best: float = CATCH_R
	for o: Officer in _officers:
		if not is_instance_valid(o) or not o.can_catch():
			continue
		var d: float = WeaponMath.flat(o.global_position, p)
		if d <= best:
			best = d
			near = o
	if near == null:
		catch_t = 0.0
		_catch_o = null
		return
	if near != _catch_o:
		_catch_o = near                      # another officer took the closest slot: his own 1.5 s
		catch_t = 0.0
	if player.is_knocked_down():
		_caught(near.role, near)
		return
	catch_t += delta
	if catch_t >= CATCH_S - 1e-6:
		_caught(near.role, near)


## Freeze, "BỊ TÓM!" stamp, then the busted cutscene (A1 CinePlayer through FreeRoam.play_cinematic), then community service.
func bust(o: Officer) -> void:
	bust_as(o.role if o else "guard")


## The bust by `role` (an Officer role; w10-world2: a pursuer bike busts as "police").
func bust_as(role: String) -> void:
	if state != "free":
		return
	state = "stamp"
	busts += 1
	catch_t = 0.0
	bike_catch_t = 0.0
	refresh_hud()                            # stars and search circle off during the stamp, cutscene and chore
	_update_search()
	catcher = role
	bust_at = target_pos()
	bust_on_campus = is_campus(bust_at)
	busted.emit(catcher)
	_set_cine_flag(true)                 # Esc must not open the pause menu during the stamp
	if is_inside_tree():
		get_tree().paused = true
	stamp = BustedStamp.new()
	stamp.name = "BustedStamp"
	stamp.manual = stamp_manual
	add_child(stamp)
	stamp.done.connect(_on_stamp_done, CONNECT_ONE_SHOT)


func _on_stamp_done() -> void:
	stamp = null
	state = "cutscene"
	var tl: CineTimeline = (load(BUSTED_TIMELINE) as GDScript).new()
	tl.set("catcher", "guard" if catcher == "dan_phong" else catcher)   # the cutscene knows guard, police, mr_t
	tl.build()
	var opts: Dictionary = cine_opts.duplicate()
	opts["xf"] = Transform3D(Basis(Vector3.UP, player.facing_yaw()), player.global_position)
	var cp: Variant = roam.call("play_cinematic", tl, opts) if roam and roam.has_method("play_cinematic") else null
	if cp == null:
		_set_cine_flag(false)
		if is_inside_tree():
			get_tree().paused = false
		_start_service()
		return
	roam.connect("cinematic_finished", _on_cine_done, CONNECT_ONE_SHOT)


func _on_cine_done(_slot: String, _skipped: bool) -> void:
	_start_service()


## Community service (spec section 5): officers leave, the chore starts where the catch happened (campus parking or,
## w10-world2, the verge nearest the bust); weapons and the bike stay locked (state "service") until it is done. Every
## second bust is "Bản kiểm điểm" instead (ApologyNote: three typed lines in 45 s where he stands).
func _start_service() -> void:
	_clear_officers()
	state = "service"
	punishments += 1
	if punishments % 2 == 0:
		punishment = "note"
		note = ApologyNote.new()
		note.name = "ApologyNote"
		add_child(note)
		note.start(player, roam, "guard" if bust_on_campus else ("guard" if catcher == "dan_phong" else "police"))
		note.completed.connect(_on_service_done, CONNECT_ONE_SHOT)
	else:
		punishment = "chore"
		service = CommunityService.new()
		service.name = "CommunityService"
		add_child(service)
		service.start(player, roam, md, bust_on_campus, null, bust_at)
		service.completed.connect(_on_service_done, CONNECT_ONE_SHOT)
	service_started.emit(bust_on_campus)


## Chore done: the wanted level is cleared, the weapons are free again, the player stands beside his bike.
func _on_service_done() -> void:
	service = null
	note = null
	punishment = ""
	state = "free"
	clear()                                  # refresh_hud: back to 0 stars shown
	if roam and roam.has_method("place_beside_bike"):
		roam.call("place_beside_bike")


func _clear_officers() -> void:
	for o: Officer in officers():
		_despawn(o)
	catch_t = 0.0
	_release_bikes()


func _set_cine_flag(on: bool) -> void:
	var sm: Node = get_node_or_null("/root/StageManager")
	if sm:
		sm.set("cinematic_active", on)
