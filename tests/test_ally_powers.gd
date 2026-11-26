# File: res://tests/test_ally_powers.gd
# Headless test of Chú Bảy's free-roam abilities (Wave 9 stream allies, AllyPowers):
#   - "Còi gọi Lu": the prank wheel's wedge after the tools, greyed "Thân Chú Bảy bậc 2" without the ability; chosen, a
#     call brings Lu, who trots behind the hero, head-butts the first pursuer within reach (stunned 3 s, once), goes home
#     after 90 s or on the bike, and needs 5 minutes before the next call;
#   - "Đồ nghề của chú": [F] held one second brings the far parked bike beside the hero, never while wanted, in a mission
#     or with the bike in reach, and nothing without the ability.
# The host is a stand-in built from source (the members AllyPowers and PrankWheel read), no FreeRoam.
# Run:  bash tools/gdtest.sh tests/test_ally_powers.gd
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")
const ROAM_SRC: String = """extends Node3D
var player: Node3D = null
var mounted: bool = false
var wanted: WantedDirector = null
var cine_player: Node = null
var bike: Node3D = null
var bike_parked: bool = true
var combat: PlayerCombat = null
var mission: bool = false
var hints: Array[String] = []
var blip_sources: Array[Node] = []
func can_mount() -> bool:
	return not bike_parked or player.global_position.distance_to(bike.global_position) <= 2.5
func story_mission_active() -> bool:
	return mission
func mayhem_blocked() -> bool:
	return mounted
func find_free_spot(c: Vector3, _y: float, _r: int) -> Variant:
	return c
func flash_hint(t: String) -> void:
	hints.append(t)
"""

var fails: Array[String] = []
var frames: int = 0
var _n: int = 0


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  FAIL ", msg)
	return ok


func _initialize() -> void:
	print("== test_ally_powers")


func _process(_d: float) -> bool:
	frames += 1
	if frames < 2:
		return false
	_run()
	Perks.reset()
	Perks.enabled = false
	Progress.path = Progress.PATH
	Progress.reset_for_test()
	TmpUser.cleanup()
	if fails.is_empty():
		print("SUCCESS: ALLY POWERS (Còi gọi Lu: wedge, follow, head-butt, home, recharge; Đồ nghề của chú: [F] held brings the bike)")
		quit(0)
	else:
		print("FAILED: %d issues" % fails.size())
		quit(1)
	return true


func _own(src: String) -> void:
	Progress.reset_for_test()
	_n += 1
	Progress.path = TmpUser.file("ally_powers_%d.cfg" % _n)
	Perks.reset()
	Perks.enabled = true
	if src != "":
		Progress.unlock(src, true)


func _roam() -> Node3D:
	var gs := GDScript.new()
	gs.source_code = ROAM_SRC
	gs.reload()
	var r := Node3D.new()
	r.set_script(gs)
	root.add_child(r)
	var pl := Node3D.new()
	pl.name = "Player"
	r.add_child(pl)
	r.set("player", pl)
	var bk := Node3D.new()
	bk.name = "Bike"
	r.add_child(bk)
	bk.global_position = Vector3(60.0, 0.0, 0.0)
	r.set("bike", bk)
	var w := WantedDirector.new()
	r.add_child(w)
	w.set_physics_process(false)
	w.setup({})
	r.set("wanted", w)
	return r


func _run() -> void:
	_wedge()
	_lu()
	_bike()


func _wedge() -> void:
	var r: Node3D = _roam()
	_own("")
	var pw := PrankWheel.new()
	pw.roam = r
	pw.manual = true
	r.add_child(pw)
	var lu_i: int = PrankTools.TOOLS.size()
	var s: Dictionary = pw.wheel.slots[lu_i]
	_check(String(s["name"]) == "Còi gọi Lu" and not bool(s["enabled"]) and String(s["off_text"]) == AllyPowers.T_LU_LOCKED, "the wedge after the tools, greyed with what it needs")
	_check(pw.wheel.slots.size() == 8, "still eight wedges")
	pw._on_selected(lu_i)
	_check(pw.tool_id != AllyPowers.LU_TOOL, "a greyed Lu cannot be chosen")
	_own("ally.bay_2")
	pw.refresh_slots()
	_check(bool(pw.wheel.slots[lu_i]["enabled"]), "with Chó Lu the wedge is open")
	pw._on_selected(lu_i)
	_check(pw.tool_id == AllyPowers.LU_TOOL and pw.wheel.current == lu_i, "Lu chosen")
	_check(pw.powers != null and pw.powers.whistle() and pw.powers.lu != null, "a call brings Lu")
	pw.refresh_slots()
	_check(not bool(pw.wheel.slots[lu_i]["enabled"]) and String(pw.wheel.slots[lu_i]["off_text"]) == AllyPowers.T_LU_OUT, "while Lu is out the wedge says so")
	r.queue_free()


func _lu() -> void:
	var r: Node3D = _roam()
	var pl: Node3D = r.get("player")
	var w: WantedDirector = r.get("wanted")
	_own("ally.bay_2")
	var ap := AllyPowers.new()
	ap.roam = r
	ap.manual = true
	r.add_child(ap)
	_check(ap.whistle() and ap.lu != null and is_equal_approx(ap.lu_left, 90.0), "Lu comes for 90 s")
	_check((r.get("hints") as Array).has(AllyPowers.T_LU_COME), "the hint says so")
	pl.global_position = Vector3(10.0, 0.0, 0.0)
	for i: int in 120:
		ap.step(1.0 / 30.0)
	var d: float = WeaponMath.flat(ap.lu.global_position, pl.global_position)
	_check(d < 2.5, "Lu trots behind the hero (%.2f m)" % d)
	_check(not ap.whistle(), "only one Lu at a time")
	# a pursuer reaches the hero
	var o := Officer.new()
	o.setup("guard", w, pl, 3)
	r.add_child(o)
	o.global_position = pl.global_position + Vector3(4.0, 0.0, 0.0)
	w._officers.append(o)
	w.stars = 1
	ap.step(0.3)
	_check(ap.butts == 0, "a pursuer still far: no head-butt")
	o.global_position = pl.global_position + Vector3(1.5, 0.0, 0.0)
	ap.step(0.3)
	_check(ap.butts == 1 and not o.can_catch() and is_equal_approx(o.ko_left, AllyPowers.LU_STUN_S), "Lu head-butts the first pursuer: stunned 3 s")
	_check(ap.lu.motion == "bonk", "with his bonk")
	var o2 := Officer.new()
	o2.setup("guard", w, pl, 4)
	r.add_child(o2)
	o2.global_position = pl.global_position + Vector3(-1.0, 0.0, 0.0)
	w._officers.append(o2)
	ap.step(0.3)
	_check(ap.butts == 1 and o2.can_catch(), "only the first one")
	# home after 90 s
	for i2: int in 95:
		ap.step(1.0)
	_check(ap.lu == null, "Lu goes home after 90 s")
	_check(not ap.whistle() and ap.lu_refusal().begins_with("Lu nghỉ"), "recharging (%s)" % ap.lu_refusal())
	for i3: int in 210:
		ap.step(1.0)
	_check(ap.lu_refusal() == "", "after 5 minutes Lu can come again")
	_check(ap.whistle(), "called again")
	r.set("mounted", true)
	ap.step(0.3)
	_check(ap.lu == null, "on the bike Lu goes home")
	r.set("mounted", false)
	_own("")
	ap.recharge_left = 0.0
	_check(not ap.whistle() and ap.lu_refusal() == AllyPowers.T_LU_LOCKED, "no Lu without the ability")
	r.queue_free()


func _bike() -> void:
	var r: Node3D = _roam()
	var pl: Node3D = r.get("player")
	var bk: Node3D = r.get("bike")
	var w: WantedDirector = r.get("wanted")
	_own("")
	var ap := AllyPowers.new()
	ap.roam = r
	ap.manual = true
	r.add_child(ap)
	ap.hold_f(true)
	for i: int in 40:
		ap.step(1.0 / 30.0)
	_check(ap.summons == 0 and bk.global_position.x > 50.0, "no bike summon without the ability")
	_own("ally.bay_3")
	ap.hold_f(true)
	for i2: int in 20:
		ap.step(1.0 / 30.0)
	_check(ap.summons == 0, "half a second is not a hold")
	ap.hold_f(false)
	ap.step(1.0)
	_check(ap.summons == 0, "let go: nothing")
	ap.hold_f(true)
	for i3: int in 32:
		ap.step(1.0 / 30.0)
	_check(ap.summons == 1 and WeaponMath.flat(bk.global_position, pl.global_position) <= 2.5 and bool(r.get("bike_parked")) and bk.visible, "[F] held one second: the bike beside the hero")
	_check((r.get("hints") as Array).has(AllyPowers.T_BIKE), "Chú Bảy says so")
	_check(ap.summon_bike() == "near", "in reach: [F] mounts by itself")
	pl.global_position = Vector3(-80.0, 0.0, 0.0)
	w.stars = 1
	_check(ap.summon_bike() == AllyPowers.T_BIKE_WANTED, "never while wanted")
	w.stars = 0
	r.set("mission", true)
	_check(ap.summon_bike() == "mission", "never in a mission")
	r.set("mission", false)
	_check(ap.summon_bike() == "" and ap.summons == 2, "and again when free")
	r.queue_free()
