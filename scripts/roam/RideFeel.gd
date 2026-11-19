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
# Updates on its own 4 Hz timer and on the bike's signal; nothing per frame. No GameFX identifier (class_name scripts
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
	_timer = Timer.new()
	_timer.name = "Tick"
	_timer.wait_time = TICK_S
	_timer.timeout.connect(tick.bind(TICK_S))
	add_child(_timer)
	_timer.start()


func _exit_tree() -> void:
	if bike and is_instance_valid(bike) and bike.near_miss.is_connected(_on_near_miss):
		bike.near_miss.disconnect(_on_near_miss)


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
