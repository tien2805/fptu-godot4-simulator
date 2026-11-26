# File: res://scripts/story/missions/MissionForklift.gd
# Day 3 boss (spec C-D7 beat 9, C-D4): Alexander ABCXYZ on his forklift in the middle of the yard (GunFight boss wave:
# ForkliftBoss with Alexander's StoryCast body). He charges (telegraphed) and tosses crates; hit him while the forklift
# recovers or overheats; his endless-name intro refills a sliver of his bar (at most twice); at 0 the forklift topples.
# The parked forklift of the yard is hidden while he drives his own from the same spot. Down = "TOANG!", retry = the boss
# again (Wave 8, spec 17.1: from the last phase mark he reached, 66 % or 33 % of his bar; GunFight "boss_marks"). The win
# plays the beat's "after" cinematic seg_d3_boss (StoryRoam, at the yard's cine pad).
# W3 T7 (plan 2026-10-30-w3-day3.md, D3W-3): THE FORKLIFT JOUST. The player has a forklift of his own (PlayerForklift:
# [F] in / out, WASD, [Q] / [E] forks, [Chuột trái] throws the crate on the forks): a side / back ram while his forks are
# up (the yellow beacon before a toss) takes 15 % of his bar, a front ram bounces both; his tossed crates lie on the floor
# for a while: lift one and throw it back. On foot the old rules still work. The arena crane (YardCrane, one drop): a
# container on him while he is stalled = ForkliftBoss.crush(), the next phase (done info "crane"). Boss HP through
# Difficulty. Retry resets both forklifts and the crane.
# Wave 9 (stream dojo, spec 17.2): the forklift warm-up before Alexander charges (WarmUp on Drill, flag tut_forklift,
# once per save; a held [Tab] skips it; a manual run, tests, skips it unless opts "warmup"): he waits in his seat ("ai"
# false: HOLD) while one crate lies WARM_CRATE_M in front of the player's forklift (on his floor_crates: the real lift)
# and a stack of crates stands past it; FORK_PROMPTS: "Nâng thùng" (a crate on the forks), "Ném vào chồng thùng" (a
# throw); then the crate ages like his own and he starts (activate()), with his HP and the player's as they were when it
# began (a crate thrown at him in his seat, a front ram meanwhile: undone). Day 7 (MissionTowerForklift) has its own start:
# no warm-up there, the same two lines are on StoryTower's warehouse control card.
# points: start (+ start_yaw), boss_at, boss_yaw, fork_at, fork_yaw, ammo, centre, leash.
class_name MissionForklift
extends MissionLairFight

var pf: PlayerForklift = null
var crane: YardCrane = null
var crushed: bool = false
## T10: Alexander (red) and the player's forklift while on foot (yellow) stay findable; the objective line.
var markers: OffscreenMarkers = null
var _info_pct: int = -1
const FORK_PROMPTS: Array[Dictionary] = [
	{"id": "lift", "say": "Nâng thùng", "key": "[F] lên xe · [Q] hạ càng sát thùng · [E] nâng lên", "need": {"lift": 1}},
	{"id": "throw", "say": "Ném vào chồng thùng", "key": "[Chuột trái]", "need": {"throw": 1}}]
const WARM_FLAG: String = "tut_forklift"
const WARM_CRATE_M: float = 4.5
const T_WARM_TITLE: String = "Alexander còn đang nổ máy: tập trước đi!"
## w9-dojo: the warm-up while it runs, its crate and its target stack.
var warm: WarmUp = null
var warm_crate: Node3D = null
var warm_stack: Node3D = null
var _warm_throws: int = 0
var _warm_hold: bool = false                 # the boss waits for the warm-up (set before the fight starts)
var _warm_hp: Array[float] = []              # [his HP, the player's HP] when the warm-up began (N6: undone at its end)


func _init() -> void:
	armed = true
	keep_top = true


func _start() -> void:
	place_player()
	if level and level.has_method("set_parked_forklift"):
		level.call("set_parked_forklift", false)
	make_fight({"start_alerted": true, "boss_marks": true})
	var warm_on: bool = _wants_warmup()
	_warm_hold = warm_on
	var at: Vector3 = pts.get("boss_at", player.global_position + Vector3(0.0, 0.0, -12.0) if player else Vector3.ZERO)
	var o: Dictionary = {"body_fn": func(_look: Dictionary) -> Node3D: return StoryCast.build("alexander"),
		"hp": float(Difficulty.pick(GunData.BOSS_HP, GunData.BOSS_HP * 0.8)), "joust": true, "ai": not warm_on}
	fight.add_wave([{"boss": "forklift", "at": at, "yaw": float(pts.get("boss_yaw", 0.0)), "opts": o}])
	fight.start()
	if pts.has("fork_at"):
		pf = PlayerForklift.new()
		add_child(pf)
		pf.setup(fight, pts["fork_at"], float(pts.get("fork_yaw", 0.0)))
		pf.rammed.connect(_on_rammed)
	if level:
		crane = YardCrane.new()
		add_child(crane)
		crane.setup((level as Node3D).global_transform, fight, 1, 2.0, 2.0)
		crane.dropped.connect(_on_crane_dropped)
	markers = OffscreenMarkers.make(hud, player)
	if pf:
		markers.track(pf.forklift, "prompt", "Xe nâng", 2.6)
	_track_boss()
	radio("Lấy con xe nâng cắm chìa lúc nãy kìa e, F lên xe. Nó đứng hình hay giơ càng lên là húc hông nó!", "Lên xe nâng [F]. Khi nó SƠ HỞ hoặc giơ càng, húc vào hông.", 6.0)
	if warm_on:
		_begin_warmup()


## w9-dojo: the forklift warm-up plays now (once per save, the player's forklift there, not in a manual run unless asked).
func _wants_warmup() -> bool:
	if WarmUp.seen(WARM_FLAG) or not pts.has("fork_at"):
		return false
	return not manual or bool(opts.get("warmup", false))


func _begin_warmup() -> void:
	var b: ForkliftBoss = fight.boss as ForkliftBoss if fight and fight.boss else null
	if b == null or pf == null:
		_warm_hold = false
		if b:
			b.activate()
		return
	var f: Forklift = pf.forklift
	var fwd: Vector3 = f.forward()
	var c_at: Vector3 = f.global_position + fwd * WARM_CRATE_M
	warm_crate = _crate_box(Color("#B9772E"))
	add_child(warm_crate)
	warm_crate.global_position = Vector3(c_at.x, f.floor_y, c_at.z)
	b.floor_crates.append({"node": warm_crate, "t": -1.0e6})   # his floor list: the forks lift it; it never ages meanwhile
	warm_stack = Node3D.new()
	warm_stack.name = "WarmUpStack"
	add_child(warm_stack)
	var s_at: Vector3 = c_at + fwd * PlayerForklift.THROW_DIST
	warm_stack.global_position = Vector3(s_at.x, f.floor_y, s_at.z)
	for at: Vector3 in [Vector3(-0.55, 0.0, 0.0), Vector3(0.55, 0.0, 0.0), Vector3(0.0, 0.86, 0.0)]:
		var bx: Node3D = _crate_box(Color("#8E5A2B") if at.x < 0.5 else Color("#A0692F"))
		warm_stack.add_child(bx)
		bx.position = at
	_warm_throws = pf.throws
	_warm_hp = [b.hp, fight.combat.hp if fight.combat else -1.0]
	warm = WarmUp.new()
	add_child(warm)
	warm.setup({"flag": WARM_FLAG, "title": T_WARM_TITLE, "hud": hud, "prompts": FORK_PROMPTS})
	warm.finished.connect(_end_warmup, CONNECT_ONE_SHOT)
	warm.start()


## A plain wooden crate (the warm-up's: one to lift, the stack to throw at).
func _crate_box(col: Color) -> Node3D:
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.0, 0.85, 1.0)
	mi.mesh = bm
	mi.position = Vector3(0.0, 0.43, 0.0)
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	mi.material_override = m
	root.add_child(mi)
	return root


func _end_warmup(_skipped: bool) -> void:
	if warm != null and is_instance_valid(warm):
		warm.queue_free()
	warm = null
	if warm_stack != null and is_instance_valid(warm_stack):
		warm_stack.queue_free()
	warm_stack = null
	var b: ForkliftBoss = fight.boss as ForkliftBoss if fight and fight.boss else null
	if b:
		for fc: Dictionary in b.floor_crates:
			if fc["node"] == warm_crate:
				fc["t"] = 0.0                       # still on the floor: it ages like his own now
		if not _warm_hp.is_empty() and b.hp < _warm_hp[0]:
			b.hp = _warm_hp[0]                      # in HOLD only a crate from the side hurts him: the fight starts full
			b.crate_backs = 0
			b.hp_changed.emit(b.hp, b.max_hp)
		b.activate()
	var c: PlayerCombat = fight.combat if fight else null
	if c != null and _warm_hp.size() > 1 and c.hp < _warm_hp[1]:
		c.hp = _warm_hp[1]                         # a front ram on him in his seat (10 HP) does not carry into the fight
		c.hp_changed.emit(c.hp)
	_warm_hp.clear()
	warm_crate = null
	_warm_hold = false
	stats["time"] = 0.0                         # the boss fight's rank counts the fight only
	stats["dmg"] = 0.0


func _track_boss() -> void:
	var b: ForkliftBoss = fight.boss as ForkliftBoss if fight and fight.boss else null
	if markers and b:
		markers.track(b.forklift, "threat", "Alexander", 3.0)


## A retry spawns a fresh boss: the marker follows it.
func _on_wave_started(i: int) -> void:
	super._on_wave_started(i)
	_track_boss()
	var b: ForkliftBoss = fight.boss as ForkliftBoss if fight and fight.boss else null
	if b and not _warm_hold:
		b.activate()                               # a retry's fresh boss (the wave was made "ai" false for the warm-up)


func _lair_tick(dt: float) -> void:
	if warm != null and pf != null:
		if pf.carrying():
			warm.note("lift")
		if pf.throws > _warm_throws:
			_warm_throws = pf.throws
			warm.note("throw")
	# review fix: one machine at a time: no crane from the forklift seat ([E] = forks up there), no forklift while the
	# crane is in use
	if crane:
		crane.usable = pf == null or not pf.inside
	if pf:
		pf.usable = crane == null or crane.state == "idle"
		pf.step(dt)
	if crane:
		crane.step(dt)
	var h: String = pf.hint() if pf and pf.hint() != "" else (crane.hint() if crane else "")
	set_prompt(h)
	if markers and pf:
		markers.set_on(pf.forklift, not pf.inside)
	if fight and fight.boss:
		var b: ForkliftBoss = fight.boss as ForkliftBoss
		var pct: int = ceili(b.hp / maxf(b.max_hp, 1.0) * 100.0)
		if pct != _info_pct:
			_info_pct = pct
			set_info("Húc hông xe Alexander khi nó SƠ HỞ hoặc giơ càng · còn %d%%" % pct)


func _on_rammed(_target: Node3D, _power: float) -> void:
	popup("Húc hông! Trúng rồi!", 1.4)
	if has_method("add_stat"):
		call("add_stat", "rams")


## The arena crane's one container: on him while he is stalled = the next phase.
func _on_crane_dropped(_pos: Vector3, _kos: int) -> void:
	var b: ForkliftBoss = fight.boss as ForkliftBoss if fight and fight.boss else null
	if b == null or not crane.footprint_has(b.forklift.global_position):
		return
	if b.crush():
		crushed = true
		popup("Container đè xe nâng! Qua phase!", 2.0)
		radio("Ủa alo? Container rơi trúng đầu luôn, nerf quá nerf.", "Thả trúng rồi!", 3.5)
		if has_method("add_stat"):
			call("add_stat", "crane_kos")


func _on_fight_won() -> void:
	if pf:
		pf.leave()
	if crane:
		crane.leave()
	won_info = {"ko": fight.ko_total, "crane": crushed}
	finish(won_info)


func _reset() -> void:
	if pf:
		pf.reset()
	if crane:
		crane.reset()
	crushed = false
	var r0: int = fight.boss_resumes if fight else 0
	super._reset()
	if fight and fight.boss_resumes > r0:
		popup(T_CHECKPOINT, 1.8)


## Fix round (review S5): the Dễ restart keeps the boss's phase mark.
func checkpoint_state() -> Dictionary:
	return fight.checkpoint_state() if fight and is_instance_valid(fight) else {}


func take_checkpoint(cp: Dictionary) -> bool:
	return fight != null and is_instance_valid(fight) and fight.take_checkpoint(cp)


func _cleanup() -> void:
	if pf and is_instance_valid(pf):
		pf.leave()
	if crane and is_instance_valid(crane):
		crane.leave()
	super._cleanup()
	if state != "done" and level and is_instance_valid(level) and level.has_method("set_parked_forklift"):   # beaten: it stays gone
		level.call("set_parked_forklift", true)
