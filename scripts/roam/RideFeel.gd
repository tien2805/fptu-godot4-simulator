# File: res://scripts/roam/RideFeel.gd
# Speed and near misses outside Màn 1 (Wave 8 stream ride, spec 2026-11-17-waves-8-9-master-design.md 16.2). A RoamExtras
# system: FreeRoam (free play and story roam) attaches it once through RoamExtras.attach_all.
#   - speed lines: the FxPool kind "speed_lines" in front of the bike's chase camera above SPEED_LINES_U of the profile's
#     top speed and while the nitro burns (the pool's budget of two emitters; one spawn per tick);
#   - near misses (PlayerBike.near_miss): the centre popup "SÁT NÚT xN", a chain counter with the bike's 6 s window (a
#     tween drains the bar, no per-frame code), a pulse on the nitro gauge, a BOOST_S boost at every BOOST_EVERY of the
#     chain (PlayerBike.boost_for: the slipstream path), and Cóc Vàng at x5 and x10 (PAY) through Progress.earn, at most
#     PAY_CAP per PAY_WINDOW_S. The cap outlives the node: a static log on Time.get_ticks_msec() (a free-roam rebuild
#     builds a new RideFeel) and the window's start and total in Progress (unix seconds, stats ride_pay_window_start /
#     ride_pay_window_cv), so neither a trip into a stage nor a reload resets it;
#   - stats: best_chain (Progress.max_stat on every near miss) and km_ridden (the bike's ground distance, 1 Hz).
# The popup, the counter, the boost and the pay stay out while a mission or a side activity holds the HUD
# (HudSlots.quiet(): the chase and the duel show their own popup), during a cinematic and while the bike is parked.
# Wave 11 stream move (spec 16.8): this node answers the bike's two questions (PlayerBike.wheelie_fn, bail_fn).
#   - wheelie_ok(): in free roam and in a side race (never in a mission, a fight on the road, a substory, a cinematic);
#   - the bail: free roam only (bail_ok()). The rider gets off (FreeRoam.dismount_bike) at the seat and the real on-foot body
#     flies (ThirdPersonController.fling: walls stop it, it lands in the harmless SPLAT), low where water is near, so he
#     never passes over the bank wall. [F], or BAIL_BACK_S after the landing, puts him back on the bike where it stopped.
#     A mission, a cinematic, a trip or a bust meanwhile ends it: the bike stands up again, parked. The phone, the map, a
#     shop panel, a card or a fade on the screen holds the remount; up on his feet by then, the bike stays parked.
# Updates on its own 4 Hz timer and on the bike's signal; nothing per frame, except _physics_process during a bail. No GameFX identifier (class_name scripts
# compile before the autoloads in --script tests): the popup goes through /root/GameFX.
class_name RideFeel
extends Node

const TICK_S: float = 0.25
const KM_EVERY_S: float = 1.0
const KM_JUMP_M: float = 80.0              # a step longer than this in one second is a teleport (travel, respawn): not ridden
const SPEED_LINES_U: float = 0.75
const LINES_AHEAD_M: float = 12.0          # the emitter sits this far ahead of the camera (the lines stream back past it)
const BOOST_EVERY: int = 5
const BOOST_S: float = 1.0
## Chain -> Cóc Vàng (spec 3.2: "x5: 10, x10: 25"); at most PAY_CAP in any PAY_WINDOW_S.
const PAY: Dictionary = {5: 10, 10: 25}
const PAY_CAP: int = 100
const PAY_WINDOW_S: float = 600.0
const COL_POP := Color("#00D2D3")
const COL_HOT := Color("#FF9F43")
const COL_GOLD := Color("#FFD32A")
const T_CHAIN_HINT: String = "lách sát xe trong 6 s để giữ chuỗi"
const BAIL_BACK_S: float = 2.0
const BAIL_MAX_S: float = 7.0
const BAIL_FLY_K: float = 0.45           # the rider keeps this much of the speed
const BAIL_FLY_MIN: float = 5.0
const BAIL_FLY_MAX: float = 10.0
const BAIL_UP: float = 8.5             # over a parked car
const BAIL_UP_LOW: float = 3.6           # near water: the feet stay under 1.4 m
const BAIL_WATER_M: float = 16.0
const T_BAIL: String = "Văng khỏi xe · [F] lên xe ngay"
const STAT_WIN_START: String = "ride_pay_window_start"
const STAT_WIN_CV: String = "ride_pay_window_cv"

## [[seconds (ticks), amount], ...] of the pay inside the window, kept across RideFeel nodes (free-roam rebuilds).
static var pay_log: Array = []
## Tests: seconds added to both clocks (the ticks and the unix time) to step past the window.
static var test_skew_s: float = 0.0

var roam: Node3D
var bike: PlayerBike
var pool: FxPool
## Seconds of this node's own clock (the 4 Hz timer), for the km count.
var clock: float = 0.0
var lines_spawned: int = 0
var popups: int = 0
var last_popup: String = ""
var boosts: int = 0
var paid_total: int = 0
var km_session: float = 0.0
var layer: CanvasLayer
var panel: PanelContainer
var chain_label: Label
var chain_bar: ProgressBar
var bails: int = 0
## The bail that runs: "" none, "fly" in the air, "down" after the landing.
var bail_state: String = ""
var _bail_t: float = 0.0
var _down_t: float = 0.0
var _bail_from: Vector3 = Vector3.ZERO
var _timer: Timer
var _km_t: float = 0.0
var _last_pos: Vector3 = Vector3.ZERO
var _has_pos: bool = false
var _bar_tw: Tween
var _hide_tw: Tween


## RoamExtras entry: null without a bike (a stub roam, a test world).
static func attach(r: Node3D) -> Node:
	if r == null:
		return null
	var b: Variant = r.get("bike")
	if not (b is PlayerBike) or not is_instance_valid(b):
		return null
	var rf := RideFeel.new()
	rf.name = "RideFeel"
	rf.roam = r
	rf.bike = b
	return rf


## Popup text of a near miss (the chase and the duel use it too).
static func popup_text(chain: int) -> String:
	return "SÁT NÚT!" if chain <= 1 else "SÁT NÚT x%d" % chain


## Cóc Vàng a chain earns when it reaches `chain` (0 for the others).
static func pay_for(chain: int) -> int:
	return int(PAY.get(chain, 0))


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_build_counter()
	if bike and not bike.near_miss.is_connected(_on_near_miss):
		bike.near_miss.connect(_on_near_miss)
	if bike:
		bike.wheelie_fn = wheelie_ok
		bike.bail_fn = _on_bail
	set_physics_process(false)
	set_process_unhandled_input(false)
	_timer = Timer.new()
	_timer.name = "Tick"
	_timer.wait_time = TICK_S
	_timer.timeout.connect(tick.bind(TICK_S))
	add_child(_timer)
	_timer.start()


func _exit_tree() -> void:
	if bike and is_instance_valid(bike) and bike.near_miss.is_connected(_on_near_miss):
		bike.near_miss.disconnect(_on_near_miss)
	if bike and is_instance_valid(bike) and bike.bail_fn == Callable(self, "_on_bail"):
		bike.wheelie_fn = Callable()
		bike.bail_fn = Callable()


## The bike is being ridden in the open world (mounted, processing, its chase camera on).
func riding() -> bool:
	if bike == null or not is_instance_valid(bike) or roam == null or not is_instance_valid(roam):
		return false
	if not bool(roam.get("mounted")) or bike.parked or not bike.can_process():
		return false
	return bike.chase_cam != null and bike.chase_cam.current


## The popup, the counter, the boost and the pay are allowed now (not during a mission / side activity hold or a cinematic).
func feedback_on() -> bool:
	if not riding():
		return false
	if roam.get("cine_player") != null:
		return false
	return not HudSlots.quiet()


## Riding with nothing scripted running; the side activity that runs, if any, is left to the caller.
func _open_ride() -> bool:
	if not riding() or roam.get("cine_player") != null:
		return false
	if roam.has_method("story_mission_active") and bool(roam.call("story_mission_active")):
		return false
	var ev: Node = roam.get_node_or_null(^"RoamEvents")
	return ev == null or not ("cur" in ev) or int(ev.get("cur")) < 0


func _activity() -> Node:
	return ThirdPersonController.activity_in(roam)


func wheelie_ok() -> bool:
	if not _open_ride():
		return false
	var a: Node = _activity()
	return a is SideRace or (a == null and not HudSlots.quiet())


func bail_ok() -> bool:
	if not _open_ride() or _activity() != null or HudSlots.quiet() or bail_state != "":
		return false
	if str(roam.get("dismount_refusal")) not in ["", "<null>"]:
		return false
	var w: Variant = roam.get("wanted")
	return not is_instance_valid(w) or str(w.get("state")) == "free"


## PlayerBike.bail_fn: a head-on hit. true = the rider is in the air and the bike slides.
func _on_bail(dir: Vector3, speed: float, normal: Vector3) -> bool:
	if not bail_ok():
		return false
	var p: ThirdPersonController = roam.get("player") as ThirdPersonController
	if p == null:
		return false
	var seat: Variant = _seat_spot(p, dir)
	if seat == null or not bool(roam.call("dismount_bike", seat)):
		return false
	bails += 1
	bail_state = "fly"
	_bail_t = 0.0
	_down_t = 0.0
	_bail_from = bike.global_position
	p.add_collision_exception_with(bike)
	if p.cam_ray:
		p.cam_ray.add_exception(bike)            # the bike lies between him and the camera
	bike.process_mode = Node.PROCESS_MODE_INHERIT
	bike.start_bail_slide(dir, speed, normal)
	p.fling(dir * clampf(speed * BAIL_FLY_K, BAIL_FLY_MIN, BAIL_FLY_MAX) + Vector3.UP * (BAIL_UP_LOW if _water_ahead(dir) else BAIL_UP))
	if roam.has_method("flash_hint"):
		roam.call("flash_hint", T_BAIL)
	set_physics_process(true)
	set_process_unhandled_input(true)
	return true


## Where the rider leaves the seat: the first spot over (or a little behind) the bike his capsule fits in, null = none.
func _seat_spot(p: ThirdPersonController, dir: Vector3) -> Variant:
	var c := CapsuleShape3D.new()
	c.radius = 0.4
	c.height = ThirdPersonController.BODY_H
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = c
	q.exclude = [bike.get_rid(), p.get_rid()]
	for off: Vector2 in [Vector2(0.0, 0.7), Vector2(0.4, 0.7), Vector2(0.8, 0.7), Vector2(0.4, 0.4), Vector2(1.2, 0.4)]:
		var at: Vector3 = bike.global_position - dir * off.x + Vector3.UP * off.y
		q.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * (c.height * 0.5))
		if bike.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			return at
	return null


func _water_ahead(dir: Vector3) -> bool:
	var md: Variant = roam.get("md")
	if not (md is MapData):
		return false
	var a := Vector2(bike.global_position.x, bike.global_position.z)
	var b: Vector2 = a + Vector2(dir.x, dir.z) * BAIL_WATER_M
	for poly: PackedVector2Array in MapBuilder._water_polygons(md):
		if Geometry2D.is_point_in_polygon(b, poly):
			return true
		for i: int in poly.size():
			var c: Vector2 = poly[i]
			var d: Vector2 = poly[(i + 1) % poly.size()]
			if Geometry2D.segment_intersects_segment(a, b, c, d) != null or Geometry2D.get_closest_point_to_segment(b, c, d).distance_to(b) < 6.0 \
					or Geometry2D.get_closest_point_to_segment(a, c, d).distance_to(a) < 6.0:
				return true
	return false


func _physics_process(delta: float) -> void:
	_bail_t += delta
	var p: ThirdPersonController = roam.get("player") as ThirdPersonController if is_instance_valid(roam) else null
	if p == null or not is_instance_valid(bike):
		bail_state = ""
		set_physics_process(false)
		return
	if bool(roam.get("mounted")) or not (p.move_state == "FLY" or p.move_state == "SPLAT") or not _bail_goes_on():
		_end_bail(p)                             # someone else moved him: a trip, a mission, a scene
		return
	if bail_state == "fly" and p.move_state == "SPLAT":
		bail_state = "down"
	if bail_state == "down":
		_down_t += delta
	if (_down_t >= BAIL_BACK_S or _bail_t >= BAIL_MAX_S) and not _screen_taken():
		remount()


## Something else has the player: the phone, the map, a shop panel, a card (its curtain moves the HUD away), a bus trip or
## the room's fade. No bike under it: the bail waits, and once he is on his feet it ends with the bike parked.
func _screen_taken() -> bool:
	if roam.has_method("phone_open") and bool(roam.call("phone_open")):
		return true
	var map: Variant = roam.get("map_overlay")
	if map is CanvasItem and is_instance_valid(map) and (map as CanvasItem).visible:
		return true
	var h: Variant = roam.get("hud")
	if h is CanvasLayer and is_instance_valid(h) and (h as CanvasLayer).offset != Vector2.ZERO:
		return true
	var shops: ShopHost = roam.get_node_or_null(^"ShopHost") as ShopHost
	if shops != null and (shops.ui().is_open() or shops.bus.riding):
		return true
	if bool(roam.get_meta(&"in_room", false)):
		return true
	var room: Node = roam.get_node_or_null(^"BE6Home/HomeRoom")
	return room != null and bool(room.get("busy"))


func _bail_goes_on() -> bool:
	if roam.get("cine_player") != null or HudSlots.quiet() or _activity() != null:
		return false
	if roam.has_method("story_mission_active") and bool(roam.call("story_mission_active")):
		return false
	var w: Variant = roam.get("wanted")
	return not is_instance_valid(w) or str(w.get("state")) == "free"


func _unhandled_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if bail_state != "" and k and k.pressed and not k.echo and k.physical_keycode == KEY_F and _bail_goes_on() and not _screen_taken():
		get_viewport().set_input_as_handled()
		remount()


## Back on the bike, where it lies.
func remount() -> void:
	var p: ThirdPersonController = roam.get("player") as ThirdPersonController
	if bail_state == "" or p == null:
		return
	if bike.global_position.y < _bail_from.y - 3.0:
		bike.global_position = _bail_from        # it fell off something
	_end_bail(p)
	p.teleport(bike.global_position + Vector3.UP * 0.5, bike.rotation.y)   # within reach: mount_bike hides him at once
	roam.call("mount_bike")


func _end_bail(p: ThirdPersonController) -> void:
	bail_state = ""
	set_physics_process(false)
	set_process_unhandled_input(false)
	p.remove_collision_exception_with(bike)
	if p.cam_ray:
		p.cam_ray.remove_exception(bike)
	bike.end_bail()
	if not bool(roam.get("mounted")):
		bike.process_mode = Node.PROCESS_MODE_DISABLED   # parked, as after every dismount


## One step of the 4 Hz timer (tests call it with their own dt).
func tick(dt: float) -> void:
	clock += dt
	_km_t += dt
	if _km_t >= KM_EVERY_S:
		_count_km()
		_km_t = 0.0
	if not riding() or roam.get("cine_player") != null:
		return
	var u: float = absf(bike.current_speed_ms) / maxf(bike.max_speed_ms, 0.1)
	if u > SPEED_LINES_U or bike.nitro_active():
		_speed_lines()


func _count_km() -> void:
	if bike == null or not is_instance_valid(bike):
		return
	if not riding():
		_has_pos = false
		return
	var p: Vector3 = bike.global_position
	if _has_pos:
		var d: float = Vector2(p.x - _last_pos.x, p.z - _last_pos.z).length()
		if d > 0.05 and d < KM_JUMP_M:
			km_session += d / 1000.0
			Progress.add_stat("km_ridden", d / 1000.0)
	_last_pos = p
	_has_pos = true


func _speed_lines() -> void:
	if pool == null or not is_instance_valid(pool):
		pool = FxPool.find(get_tree()) if is_inside_tree() else null
		if pool == null:
			return
	if bike.cam_rig and bike.cam_rig.behind:
		return   # [C] looks behind: no lines streaming toward the lens
	var cam: Camera3D = bike.chase_cam
	var fwd: Vector3 = -bike.global_basis.z   # along the ride, not the free-look camera
	if pool.spawn("speed_lines", cam.global_position + fwd * LINES_AHEAD_M, fwd, 1.0):
		lines_spawned += 1


func _on_near_miss(chain: int) -> void:
	Progress.max_stat("best_chain", float(chain))
	if not feedback_on():
		return
	last_popup = popup_text(chain)
	popups += 1
	var fx: Node = get_node_or_null("/root/GameFX")
	if fx:
		fx.call("popup", last_popup, COL_POP if chain < 3 else COL_HOT, 30 if chain <= 1 else 36, 0.6)
	_show_counter(chain)
	if bike.nitro_gauge:
		bike.nitro_gauge.pulse()
	if chain >= BOOST_EVERY and chain % BOOST_EVERY == 0:
		bike.boost_for(BOOST_S)
		boosts += 1
	var amount: int = pay_for(chain)
	if amount > 0:
		_pay(amount, chain)


## Pays up to the room left under PAY_CAP in the last PAY_WINDOW_S; returns what was paid.
func _pay(amount: int, chain: int) -> int:
	var paid: int = mini(amount, room_left())
	if paid <= 0:
		return 0
	pay_log.append([_ticks_s(), paid])
	var start: float = Progress.stat(STAT_WIN_START)
	var now: float = _unix_s()
	if _window_over(start, now):
		_set_stat(STAT_WIN_START, now)
		_set_stat(STAT_WIN_CV, float(paid))
	else:
		_set_stat(STAT_WIN_CV, Progress.stat(STAT_WIN_CV) + float(paid))
	paid_total += paid
	Progress.earn(paid, "Chuỗi sát nút x%d" % chain)
	Progress.flush()   # the window goes to disk with the pay
	return paid


## Cóc Vàng still allowed in this window: the smaller room of the static log and of the stored window.
static func room_left() -> int:
	var now: float = _ticks_s()
	var kept: Array = []
	var in_log: int = 0
	for e: Array in pay_log:
		if now - float(e[0]) < PAY_WINDOW_S:
			kept.append(e)
			in_log += int(e[1])
	pay_log = kept
	var stored: int = 0
	if not _window_over(Progress.stat(STAT_WIN_START), _unix_s()):
		stored = int(Progress.stat(STAT_WIN_CV))
	return maxi(0, PAY_CAP - maxi(in_log, stored))


## The stored window has run out (or never began). A clock set back before its start keeps it.
static func _window_over(start: float, now: float) -> bool:
	return start <= 0.0 or now - start >= PAY_WINDOW_S


static func _ticks_s() -> float:
	return Time.get_ticks_msec() * 0.001 + test_skew_s


static func _unix_s() -> float:
	return Time.get_unix_time_from_system() + test_skew_s


static func _set_stat(key: String, v: float) -> void:
	Progress.add_stat(key, v - Progress.stat(key))


## Tests: forget the static log and the skew (the stored window stays in Progress).
static func reset_pay_for_test() -> void:
	pay_log.clear()
	test_skew_s = 0.0


# ---------------------------------------------------------------------------
# The chain counter: a centre popup (not a HudSlots item), under the middle of the top edge, hidden at chain 0.
# ---------------------------------------------------------------------------
func _build_counter() -> void:
	layer = CanvasLayer.new()
	layer.name = "RideFeelLayer"
	layer.layer = 3
	add_child(layer)
	var holder := Control.new()
	holder.name = "BikePopup"          # a centre popup for tests/test_hud_overlap.gd (SKIP_NAMES)
	holder.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.anchor_top = 0.2
	holder.anchor_bottom = 0.2
	layer.add_child(holder)
	panel = PanelContainer.new()
	panel.name = "BikePopup"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.03, 0.12, 0.72)
	sb.border_color = COL_POP
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 6
	sb.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = Vector2(260.0, 0.0)
	panel.position = Vector2(-130.0, 0.0)
	holder.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(vb)
	chain_label = Label.new()
	chain_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chain_label.add_theme_font_size_override("font_size", 30)
	chain_label.add_theme_color_override("font_color", COL_GOLD)
	chain_label.add_theme_constant_override("outline_size", 8)
	chain_label.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.06, 0.9))
	vb.add_child(chain_label)
	chain_bar = ProgressBar.new()
	chain_bar.show_percentage = false
	chain_bar.custom_minimum_size = Vector2(0.0, 8.0)
	chain_bar.max_value = 100.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = COL_POP
	chain_bar.add_theme_stylebox_override("fill", fill)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.0, 0.0, 0.0, 0.5)
	chain_bar.add_theme_stylebox_override("background", bg)
	vb.add_child(chain_bar)
	var hint := Label.new()
	hint.text = T_CHAIN_HINT
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color("#BDC3C7"))
	vb.add_child(hint)
	layer.visible = false


## Shows the chain and drains its bar over the bike's chain window; hides itself when the window runs out.
func _show_counter(chain: int) -> void:
	if layer == null:
		return
	chain_label.text = "SÁT NÚT x%d" % chain if chain > 1 else "SÁT NÚT!"
	chain_label.add_theme_color_override("font_color", COL_GOLD if chain < 3 else COL_HOT)
	layer.visible = true
	var window: float = PlayerBike.NEAR_MISS_CHAIN_WINDOW
	chain_bar.value = 100.0
	if _bar_tw and _bar_tw.is_valid():
		_bar_tw.kill()
	if _hide_tw and _hide_tw.is_valid():
		_hide_tw.kill()
	if not is_inside_tree():
		return
	_bar_tw = create_tween()
	_bar_tw.tween_property(chain_bar, "value", 0.0, window)
	_hide_tw = create_tween()
	_hide_tw.tween_interval(window)
	_hide_tw.tween_callback(hide_counter)


func hide_counter() -> void:
	if layer:
		layer.visible = false


func counter_shown() -> bool:
	return layer != null and layer.visible
