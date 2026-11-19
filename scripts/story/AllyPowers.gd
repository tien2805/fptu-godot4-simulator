# File: res://scripts/story/AllyPowers.gd
# Chú Bảy's two free-roam abilities (Wave 9 stream allies, spec 6.2 and 7.4), a child of PrankWheel (a RoamExtras node,
# so it exists wherever the prank wheel does):
#   - "Còi gọi Lu" (Chó Lu, Chú Bảy rank 2, Perks dog_follow): a wedge of the prank wheel. A tap of the wheel's key with it
#     chosen calls Lu: the shiba trots beside the hero for LU_FOLLOW_S on foot outside missions, and the first pursuer
#     (a WantedDirector officer able to grab) who comes within BUTT_M of the hero is head-butted and stunned LU_STUN_S
#     (Officer.take_hit "stink": its STUN_S stun, no heat). LU_RECHARGE_S from the call before the next one. Lu goes home
#     early on the bike, in a mission, in a cinematic or when the hero is hidden.
#   - "Đồ nghề của chú" (Chú Bảy rank 3, Perks bike_summon): holding [F] for SUMMON_HOLD_S while the parked bike is out of
#     reach brings it beside the hero (FreeRoam.find_free_spot), when not wanted, not in a mission, not in a fight. The
#     key is read in _input without taking it (FreeRoam's own [F] runs as before).
# Work: Lu's trot is a few vector operations per frame while he is out (no allocation); the pursuer check and the
# go-home rules run at CHECK_HZ; nothing runs while Lu is home and [F] is up. Tests set manual and call step(dt).
class_name AllyPowers
extends Node

const LU_TOOL: String = "ally.lu"
const LU_ICON: int = 90
const LU_FOLLOW_S: float = 90.0
const LU_RECHARGE_S: float = 300.0
const LU_STUN_S: float = 3.0
const LU_SPEED: float = 7.5             # m/s (the hero sprints about 7)
const LU_CATCH_UP_M: float = 18.0       # further than this behind: he appears beside the hero again
const LU_BACK_M: float = 1.4
const LU_SIDE_M: float = 0.7
const BUTT_M: float = 2.2
const CHECK_HZ: float = 4.0
const SUMMON_HOLD_S: float = 1.0
const SUMMON_SIDE_M: float = 2.0
const BIKE_FLOOR_OFFSET: float = 0.13   # FreeRoam.BIKE_FLOOR_OFFSET (FreeRoam has no class_name): the bike's root under the floor

const T_LU: String = "Còi gọi Lu"
const T_LU_LOCKED: String = "Thân Chú Bảy bậc 2"
const T_LU_WAIT: String = "Lu nghỉ %d:%02d"
const T_LU_OUT: String = "Lu đang theo"
const T_LU_FOOT: String = "Lu chỉ theo khi đi bộ ngoài nhiệm vụ"
const T_LU_COME: String = "Lu tới rồi! Lu theo bạn 90 giây"
const T_LU_BONK: String = "Lu húc ngã người đuổi! Chạy lẹ!"
const T_LU_HOME: String = "Lu về với chú Bảy rồi"
const T_BIKE: String = "Chú Bảy đem xe tới rồi, bấm [F] lên xe"
const T_BIKE_WANTED: String = "Đang bị truy, chú Bảy không dám đem xe tới"
const T_BIKE_SPOT: String = "Chỗ này chật quá, chú Bảy không để xe được"

var roam: Node = null
var manual: bool = false
var lu: StoryShiba = null
var lu_left: float = 0.0
var recharge_left: float = 0.0
var butts: int = 0                      # pursuers Lu head-butted this call (one at most)
var summons: int = 0                    # bikes brought (tests)
var _check_t: float = 0.0
var _bonk_t: float = -1.0
var _hold_t: float = -1.0


func _ready() -> void:
	set_process(not manual)


func _exit_tree() -> void:
	_lu_home(false)


# ---------------------------------------------------------------------------
# Còi gọi Lu
# ---------------------------------------------------------------------------
## Why Lu cannot be called now ("" = he can): the wedge's grey text.
func lu_refusal() -> String:
	if not Perks.on("dog_follow"):
		return T_LU_LOCKED
	if lu != null:
		return T_LU_OUT
	if recharge_left > 0.0:
		var s: int = ceili(recharge_left)
		return T_LU_WAIT % [s / 60, s % 60]
	if not _on_foot_free():
		return T_LU_FOOT
	return ""


## The wedge of the prank wheel.
func lu_slot() -> Dictionary:
	var why: String = lu_refusal()
	return {"name": T_LU, "icon": LU_ICON, "enabled": why == "" or why == T_LU_FOOT, "off_text": why}


## A tap of the wheel's key with Lu chosen. true = Lu came.
func whistle() -> bool:
	var why: String = lu_refusal()
	if why != "":
		_flash(why if why == T_LU_FOOT else "")
		return false
	var pl: Node3D = _player()
	lu = StoryShiba.new()
	lu.name = "LuFollower"
	(roam as Node).add_child(lu)
	lu.global_position = pl.global_position + _side(pl) * LU_SIDE_M * 2.0
	lu.play("walk")
	lu_left = LU_FOLLOW_S
	recharge_left = LU_RECHARGE_S
	butts = 0
	_bonk_t = -1.0
	_check_t = 0.0
	_flash(T_LU_COME)
	return true


func _lu_home(say: bool) -> void:
	if lu != null and is_instance_valid(lu):
		lu.queue_free()
		if say:
			_flash(T_LU_HOME)
	lu = null
	lu_left = 0.0


## The 4 Hz part while Lu is out: the time, the go-home rules, the first pursuer.
func _lu_check() -> void:
	if lu_left <= 0.0 or not _on_foot_free():
		_lu_home(true)
		return
	if butts > 0:
		return
	var w: Variant = roam.get("wanted") if roam else null
	if not (w is WantedDirector) or (w as WantedDirector).stars == 0:
		return
	var p: Vector3 = _player().global_position
	for o: Officer in (w as WantedDirector)._officers:
		if is_instance_valid(o) and o.can_catch() and WeaponMath.flat(o.global_position, p) <= BUTT_M:
			lu.global_position = o.global_position + WeaponMath.flat_dir(p - o.global_position) * 0.7
			lu.look_at(Vector3(o.global_position.x, lu.global_position.y, o.global_position.z), Vector3.UP)   # -Z toward him, as the shiba faces
			lu.play("bonk")
			_bonk_t = StoryShiba.BONK_DUR
			o.take_hit({"kind": "stink", "from": lu.global_position})
			butts += 1
			_flash(T_LU_BONK)
			return


## Lu trots to a point behind and beside the hero (every frame while he is out; vectors only).
func _lu_move(dt: float) -> void:
	if _bonk_t > 0.0:
		_bonk_t -= dt
		if _bonk_t <= 0.0:
			lu.play("walk")
		return
	var pl: Node3D = _player()
	if pl == null:
		return
	var f: Vector3 = (pl as ThirdPersonController).facing_dir() if pl is ThirdPersonController else -pl.global_transform.basis.z
	var goal: Vector3 = pl.global_position - f * LU_BACK_M + _side(pl) * LU_SIDE_M
	var at: Vector3 = lu.global_position
	var d := Vector3(goal.x - at.x, 0.0, goal.z - at.z)
	var dist: float = d.length()
	if dist > LU_CATCH_UP_M:
		lu.global_position = goal
		return
	var step_m: float = minf(dist, LU_SPEED * dt)
	if dist > 0.05:
		at += d / dist * step_m
		lu.rotation.y = atan2(-d.x, -d.z)
	at.y = pl.global_position.y
	lu.global_position = at
	lu.play("walk" if dist > 0.3 else "idle")


# ---------------------------------------------------------------------------
# Đồ nghề của chú
# ---------------------------------------------------------------------------
func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var k: InputEventKey = event
	if k.physical_keycode != KEY_F or k.echo:
		return
	if k.pressed:
		_hold_t = 0.0 if Perks.on("bike_summon") else -1.0
	else:
		_hold_t = -1.0


## [F] went down / up (tests; _input does the same).
func hold_f(down: bool) -> void:
	_hold_t = 0.0 if down and Perks.on("bike_summon") else -1.0


## Brings the parked bike beside the hero. "" = done, else why not (also flashed when it is worth saying).
func summon_bike() -> String:
	if roam == null or not is_instance_valid(roam) or not Perks.on("bike_summon"):
		return "off"
	if bool(roam.get("mounted")) or (roam.has_method("can_mount") and bool(roam.call("can_mount"))):
		return "near"                    # [F] mounts by itself
	var w: Variant = roam.get("wanted")
	if w is WantedDirector and ((w as WantedDirector).stars > 0 or (w as WantedDirector).state != "free"):
		_flash(T_BIKE_WANTED)
		return T_BIKE_WANTED
	if roam.has_method("story_mission_active") and bool(roam.call("story_mission_active")):
		return "mission"
	var cb: Variant = roam.get("combat")
	if cb is PlayerCombat and (cb as PlayerCombat).fight_active:
		return "fight"
	if roam.has_method("mayhem_blocked") and bool(roam.call("mayhem_blocked")):
		return "blocked"
	var pl: Node3D = _player()
	var bike: Variant = roam.get("bike")
	if pl == null or not (bike is Node3D) or not is_instance_valid(bike):
		return "no bike"
	var p: Vector3 = pl.global_position
	var spot: Variant = roam.call("find_free_spot", p + _side(pl) * SUMMON_SIDE_M, p.y, 4) if roam.has_method("find_free_spot") else p + _side(pl) * SUMMON_SIDE_M
	if not (spot is Vector3):
		_flash(T_BIKE_SPOT)
		return T_BIKE_SPOT
	var b: Node3D = bike
	b.global_position = (spot as Vector3) - Vector3(0.0, BIKE_FLOOR_OFFSET, 0.0)
	b.rotation = Vector3(0.0, pl.rotation.y if not (pl is ThirdPersonController) else (pl as ThirdPersonController).facing_yaw(), 0.0)
	b.visible = true
	b.process_mode = Node.PROCESS_MODE_DISABLED
	roam.set("bike_parked", true)
	summons += 1
	_flash(T_BIKE)
	return ""


# ---------------------------------------------------------------------------
func _process(delta: float) -> void:
	step(delta)


func step(dt: float) -> void:
	if recharge_left > 0.0:
		recharge_left = maxf(0.0, recharge_left - dt)
	if _hold_t >= 0.0:
		_hold_t += dt
		if _hold_t >= SUMMON_HOLD_S:
			_hold_t = -1.0
			summon_bike()
	if lu == null:
		return
	if not is_instance_valid(lu):
		lu = null
		return
	lu_left -= dt
	_lu_move(dt)
	_check_t -= dt
	if _check_t <= 0.0:
		_check_t = 1.0 / CHECK_HZ
		_lu_check()


func _player() -> Node3D:
	var pl: Variant = roam.get("player") if roam and is_instance_valid(roam) else null
	return pl as Node3D if pl is Node3D and is_instance_valid(pl) else null


func _side(pl: Node3D) -> Vector3:
	var s: Vector3 = pl.global_transform.basis.x
	s.y = 0.0
	return s.normalized() if s.length_squared() > 1e-4 else Vector3.RIGHT


## On foot, visible, outside missions and cinematics, not busted.
func _on_foot_free() -> bool:
	var pl: Node3D = _player()
	if pl == null or not pl.visible or bool(roam.get("mounted")):
		return false
	if roam.get("cine_player") != null:
		return false
	if roam.has_method("story_mission_active") and bool(roam.call("story_mission_active")):
		return false
	var w: Variant = roam.get("wanted")
	return not (w is WantedDirector) or (w as WantedDirector).state == "free"


func _flash(text: String) -> void:
	if text != "" and roam and roam.has_method("flash_hint"):
		roam.call("flash_hint", text)


## The wedge's icon: a whistle (PrankWheel's icon_fn hands LU_ICON here).
static func draw_icon(ci: CanvasItem, center: Vector2, size: float, col: Color, dark: Color) -> void:
	var k: float = size * 0.5
	ci.draw_circle(center + Vector2(-0.25, 0.15) * k, 0.42 * k, col)
	ci.draw_rect(Rect2(center + Vector2(-0.05, -0.12) * k, Vector2(0.75, 0.3) * k), col)
	ci.draw_circle(center + Vector2(-0.25, 0.15) * k, 0.16 * k, dark)
	ci.draw_rect(Rect2(center + Vector2(0.55, -0.34) * k, Vector2(0.14, 0.26) * k), dark)
