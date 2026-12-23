# File: res://scripts/combat/Finishers.gd
# Wave 10 stream fight2 (spec 2026-11-17-waves-8-9-master-design.md 16.5): the environmental finishers. A dazed foe
# within REACH_M of a marked object (from its edge: the spot's radius r) gets that object's finisher instead of the plain
# one; [E] does it (PlayerCombat.e_action kind "env", the HUD prompt CombatData.T_ENV_PROMPT[kind]). The outcome is the
# plain finisher's (MeleeEnemy.take_finisher: a knockout, or Dolly's knock-down); only the one-second canned beat differs
# (no gore, no tumble):
#   bin     he goes in head first, legs up              cart    flour all over him (a white coat, a puff)
#   stools  the stack scatters under him                 bike    draped over the seat, the horn
#   fridge  cans roll out                                rack    the trays rain on him
#   wall    shoved into the wall behind him (no object: a ray from him, away from the player, within REACH_M)
#   behind  the sleeper hold (no object: the player behind a dazed foe), Z z z over him
# A knock-down (Dolly) gets only the object's effect. Each object is spent once until reset() (MeleeFight.retry).
# MeleeFight owns one (fight.env, child "Finishers") and hands it to its PlayerCombat (combat.env_fin) while it runs:
#   add_spot(kind, root, r)      an object of the arena (ArenaDressing): its meshes get hidden rim shells (Readability's
#                                "pickup" rim material, the only gold there is);
#   add_proxy(kind, xform, mesh) a street object (StreetLayer.finisher_spots, at a free-roam fight's start): an invisible
#                                rim shell of its mesh; clear_proxies() at the fight's end;
#   env_of(enemy) -> kind | ""   the finisher a dazed foe gets now (a spot, else a wall, else behind);
#   play(kind, enemy, from, result)  the canned beat at the finisher's impact.
# The rims light only while a foe of the fight is dazed (a 4 Hz tick, TICK_S). The wall ray is cached TICK_S per foe.
# Off (env_of "", no rim) while a Drill runs (allowed()), and on the teaching fight (teach_until_ko: Day 1) until the
# fight's first knockout, so a dazed courier first shows the taught "[E] Hạ gục". A boss never takes one and never lights
# the rims. Free roam: street_spots(at, r) reads StreetLayer.finisher_spots(p: Vector2,
# r) -> Array[Dictionary] {"kind": "bin"|"cart"|"stools"|"bike", "xform": Transform3D, "mesh": Mesh} only when that static
# exists (the script's method list: has_method does not see a static); street_path is swapped by tests for a stub;
# street_proxies() keeps those within STREET_DY of the fight's height (a tower duel never takes the street below).
# No autoload referenced (class_name: compiled before them).
class_name Finishers
extends Node3D

const KINDS: Array[String] = ["bin", "cart", "stools", "bike", "fridge", "rack", "wall", "behind"]
const SPOT_KINDS: Array[String] = ["bin", "cart", "stools", "bike", "fridge", "rack"]
const RADIUS: Dictionary = {"bin": 0.4, "cart": 0.7, "stools": 0.35, "bike": 0.6, "fridge": 0.45, "rack": 0.5}
const REACH_M: float = 1.5
const TICK_S: float = 0.25
const BEHIND_DOT: float = -0.5
const LEFTOVER_S: float = 4.0
const STREET_R: float = 30.0
const STREET_DY: float = 3.0
const BIN_H: float = 1.0
const SEAT_H: float = 0.6
const SNUG_M: float = 0.35
const T_ZZZ: String = "Z z z"

## The street contract's script (tests swap a stub in, then put it back).
static var street_path: String = "res://scripts/roam/StreetLayer.gd"
static var _mats: Dictionary = {}
static var _meshes: Dictionary = {}

var combat: PlayerCombat
## {"kind", "pos" (Vector3), "r", "root" (Node3D), "shells" (Array of MeshInstance3D), "proxy" (bool), "parts" (Array of
## Node3D: the stools of a stack), "rest" (Array of Transform3D), "used" (bool)}.
var spots: Array[Dictionary] = []
var lit: bool = false
## Beats played per kind (tests, sims).
var played: Dictionary = {}
var _t: float = 0.0
var _tick: float = 0.0
var _walls: Dictionary = {}              # enemy instance id -> {"t", "hit", "at", "n"}
var _bits: Array[Dictionary] = []        # leftovers {"node", "until"}: cans, trays, the Z z z
var _horn: AudioStreamPlayer3D
var _dirty: bool = true
var _en: bool = true
## The teaching fight (ArenaDressing d1): no environmental finisher and no rim until the fight's first knockout
## (MeleeFight.ko_total; a retry starts at 0 again).
var teach_until_ko: bool = false


func setup(c: PlayerCombat) -> void:
	combat = c
	name = "Finishers"


## The finishers are off while a Drill runs (Wave 10 fight2 task 7).
static func allowed() -> bool:
	return not Drill.any_running()


## allowed(), and past the teaching fight's first knockout (teach_until_ko).
func open_now() -> bool:
	if not allowed():
		return false
	if teach_until_ko:
		var f: Node = get_parent()
		if f != null and "ko_total" in f and int(f.get("ko_total")) <= 0:
			return false
	return true


## A foe that can take an environmental finisher: a MeleeEnemy, not a boss.
static func takes_env(e: Variant) -> bool:
	return is_instance_valid(e) and e is MeleeEnemy and not bool((e as MeleeEnemy).stats.get("boss", false))


# ---------------------------------------------------------------------------
# spots
# ---------------------------------------------------------------------------
## An arena object: its meshes get hidden rim shells; r = its radius (REACH_M counts from it).
func add_spot(kind: String, root: Node3D, r: float = -1.0) -> Dictionary:
	if root == null or not SPOT_KINDS.has(kind):
		return {}
	var d: Dictionary = {"kind": kind, "pos": root.global_position if root.is_inside_tree() else root.position,
		"r": r if r >= 0.0 else float(RADIUS[kind]), "root": root, "shells": [], "proxy": false, "parts": [], "rest": [],
		"used": false}
	var mat: ShaderMaterial = Readability.rim_material("pickup")
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.has_meta("rim_shell_node") or mi.has_meta("fin_shell") or mi.mesh == null:
			continue
		var sz: Vector3 = mi.get_aabb().size
		if maxf(sz.x, maxf(sz.y, sz.z)) < Readability.MIN_SIZE:
			continue
		var sh := MeshInstance3D.new()
		sh.name = "FinisherRim"
		sh.set_meta("fin_shell", true)
		sh.mesh = mi.mesh
		sh.material_override = mat
		sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		sh.visible = false
		mi.add_child(sh)
		(d["shells"] as Array).append(sh)
	if kind == "stools":
		for c: Node in root.get_children():
			if c is MeshInstance3D and not c.has_meta("fin_shell"):
				(d["parts"] as Array).append(c)
				(d["rest"] as Array).append((c as Node3D).transform)
	root.set_meta("fin_spot", kind)
	spots.append(d)
	_dirty = true
	return d


## A street object (free roam): an invisible rim shell of its mesh at xform, freed by clear_proxies().
func add_proxy(kind: String, xform: Transform3D, mesh: Mesh) -> Dictionary:
	if mesh == null or not SPOT_KINDS.has(kind):
		return {}
	var mi := MeshInstance3D.new()
	mi.name = "Proxy_" + kind
	mi.set_meta("fin_shell", true)
	mi.mesh = mesh
	mi.material_override = Readability.rim_material("pickup")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.top_level = true
	mi.visible = false
	add_child(mi)
	mi.global_transform = xform
	var d: Dictionary = {"kind": kind, "pos": xform.origin, "r": float(RADIUS[kind]), "root": mi, "shells": [mi],
		"proxy": true, "parts": [], "rest": [], "used": false}
	spots.append(d)
	_dirty = true
	return d


func clear_proxies() -> void:
	for i: int in range(spots.size() - 1, -1, -1):
		if bool(spots[i]["proxy"]):
			var n: Variant = spots[i]["root"]
			if is_instance_valid(n):
				(n as Node).queue_free()
			spots.remove_at(i)


## The street objects round `at` (StreetLayer.finisher_spots, when it exists) as proxies. Returns how many.
func street_proxies(at: Vector3, r: float = STREET_R) -> int:
	var n: int = 0
	for v: Variant in street_spots(at, r):
		if not (v is Dictionary):
			continue
		var d: Dictionary = v
		var x: Variant = d.get("xform")
		if x is Transform3D and absf((x as Transform3D).origin.y - at.y) > STREET_DY:
			continue                             # far above or below the fight (a roof, the street under a tower)
		if x is Transform3D and not add_proxy(String(d.get("kind", "")), x, d.get("mesh") as Mesh).is_empty():
			n += 1
	return n


static func street_spots(at: Vector3, r: float) -> Array:
	if street_path == "" or not ResourceLoader.exists(street_path):
		return []
	var s: Script = load(street_path) as Script
	if s == null:
		return []
	var has: bool = false
	for m: Dictionary in s.get_script_method_list():
		if String(m.get("name", "")) == "finisher_spots":
			has = true
			break
	if not has:
		return []
	var out: Variant = s.call(&"finisher_spots", Vector2(at.x, at.z), r)
	return out if out is Array else []


## A retry: every object ready again (a stack stacked again), the leftovers gone, the rims off.
func reset() -> void:
	for d: Dictionary in spots:
		d["used"] = false
		var parts: Array = d["parts"]
		var rest: Array = d["rest"]
		for i: int in parts.size():
			if is_instance_valid(parts[i]):
				(parts[i] as Node3D).transform = rest[i]
	for b: Dictionary in _bits:
		if is_instance_valid(b["node"]):
			(b["node"] as Node).queue_free()
	_bits.clear()
	_walls.clear()
	_dirty = true
	_light(false)


# ---------------------------------------------------------------------------
# which finisher
# ---------------------------------------------------------------------------
## The environmental finisher a dazed foe gets now: the nearest unspent object within REACH_M of its edge, else a wall
## behind him (away from the player), else "behind" when the player stands behind him; "" = the plain finisher.
func env_of(e: Node3D) -> String:
	if e == null or not is_instance_valid(e) or combat == null or combat.player == null or not open_now():
		return ""
	if not takes_env(e):
		return ""
	var sp: Dictionary = spot_for(e)
	if not sp.is_empty():
		return String(sp["kind"])
	if not _wall(e).is_empty():
		return "wall"
	var me: MeleeEnemy = e
	var to_p: Vector3 = WeaponMath.flat_dir(combat.player.global_position - e.global_position)
	if me.facing_dir().dot(to_p) < BEHIND_DOT:
		return "behind"
	return ""


## Wave 11 (spec 16.7 "dazed or grabbed"): the marked object's finisher on a foe the player grabs for a throw: an unspent
## object within REACH_M only (no wall, no sleeper hold: the throw covers those). "" = the plain throw. Lights the rims now.
func grab_env_of(e: Node3D) -> String:
	if e == null or not is_instance_valid(e) or combat == null or not open_now() or not takes_env(e):
		return ""
	var sp: Dictionary = spot_for(e)
	if sp.is_empty():
		return ""
	_tick = 0.0
	return String(sp["kind"])


## The nearest unspent object whose edge is within REACH_M of `e` ({} = none).
func spot_for(e: Node3D) -> Dictionary:
	var best: Dictionary = {}
	var bd: float = INF
	for d: Dictionary in spots:
		if bool(d["used"]) or not is_instance_valid(d["root"]):
			continue
		var dist: float = WeaponMath.flat(e.global_position, d["pos"]) - float(d["r"])
		if dist <= REACH_M and dist < bd:
			bd = dist
			best = d
	return best


## A wall behind `e` (away from the player) within REACH_M: {"at", "n"}, {} = none. Cached TICK_S per foe.
func _wall(e: Node3D) -> Dictionary:
	var id: int = e.get_instance_id()
	var c: Variant = _walls.get(id)
	if c != null and _t - float((c as Dictionary)["t"]) < TICK_S:
		return (c as Dictionary)["w"]
	var w: Dictionary = {}
	if e.is_inside_tree():
		var away: Vector3 = WeaponMath.flat_dir(e.global_position - combat.player.global_position)
		var from: Vector3 = e.global_position + Vector3(0.0, 1.0, 0.0)
		var q := PhysicsRayQueryParameters3D.create(from, from + away * REACH_M, 1)
		var ex: Array[RID] = [(e as CollisionObject3D).get_rid()]
		if combat.player is CollisionObject3D:
			ex.append((combat.player as CollisionObject3D).get_rid())
		q.exclude = ex
		var hit: Dictionary = e.get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			var col: Object = hit.get("collider")
			var n: Vector3 = hit.get("normal", Vector3.UP)
			if col is StaticBody3D and absf(n.y) < 0.3 and Impact.surface_of(col) == "wall" and not _is_spot_body(col):
				w = {"at": hit["position"], "n": n}
	_walls[id] = {"t": _t, "w": w}
	return w


static func _is_spot_body(col: Object) -> bool:
	var n: Node = col as Node
	for k: int in 3:
		if n == null:
			return false
		if n.has_meta("fin_spot"):
			return true
		n = n.get_parent()
	return false


## Drop the wall cache (tests move walls and foes within a frame).
func forget() -> void:
	_walls.clear()


# ---------------------------------------------------------------------------
# the beats
# ---------------------------------------------------------------------------
## The canned beat at the finisher's impact: result "ko" stages the body, "knockdown" (Dolly) only the object's effect.
func play(kind: String, e: Node3D, from: Vector3, result: String) -> void:
	if e == null or not is_instance_valid(e) or not (e is MeleeEnemy):
		return
	var me: MeleeEnemy = e
	var ko: bool = result == "ko"
	played[kind] = int(played.get(kind, 0)) + 1
	var sp: Dictionary = {}
	if SPOT_KINDS.has(kind):
		sp = spot_for(e)
		if sp.is_empty():
			for d: Dictionary in spots:          # the object it was chosen for was spent meanwhile: the nearest of its kind
				if String(d["kind"]) == kind and is_instance_valid(d["root"]):
					sp = d
					break
		if sp.is_empty():
			return
		sp["used"] = true
		_dirty = true
	if ko:
		me.push_v = Vector3.ZERO
	var at: Vector3 = sp.get("pos", e.global_position)
	match kind:
		"bin":
			if ko:
				var side: Vector3 = _side_of(e, at)
				_snug(me, at - side * (float(sp["r"]) + SNUG_M))
				CharacterBuilder.stop_clip(me.body)
				_stage_body(me, Transform3D(Basis(Vector3.UP, me.yaw) * Basis(Vector3.RIGHT, PI),
					side * (float(sp["r"]) + SNUG_M) + Vector3(0.0, BIN_H + 1.05, 0.0)))
			_cue("bonk", at + Vector3(0.0, BIN_H, 0.0), 0.0)
			_cue("helmet_clonk", at + Vector3(0.0, BIN_H, 0.0), -2.0)
			Impact.particles(self, "dust_ring", at + Vector3(0.0, BIN_H, 0.0), Vector3.UP, 0.8, combat.fx if combat else null)
		"cart":
			if ko:
				_snug(me, at + _side_of(e, at) * -(float(sp["r"]) + SNUG_M))
				me.set_coat(flour_material())
			for k: int in 2:
				Impact.particles(self, "dust_ring", e.global_position + Vector3(0.0, 0.6 + 0.6 * float(k), 0.0), Vector3.UP, 1.6,
					combat.fx if combat else null)
			_cue("crate_smash", at + Vector3(0.0, 0.9, 0.0), -3.0)
		"stools":
			if ko:
				_snug(me, at + _side_of(e, at) * -(float(sp["r"]) + 0.15))
			_scatter(sp, WeaponMath.flat_dir(at - from))
			_cue("chair_smash", at + Vector3(0.0, 0.4, 0.0), 0.0)
			Impact.particles(self, "dust_ring", at, Vector3.UP, 1.0, combat.fx if combat else null)
		"bike":
			var root: Node3D = sp["root"]
			var bx: Vector3 = root.global_transform.basis.x
			bx.y = 0.0
			bx = bx.normalized() if bx.length() > 0.01 else Vector3.RIGHT
			if bx.dot(at - e.global_position) < 0.0:
				bx = -bx                         # he lies from his own side across the seat
			if ko:
				_snug(me, at - bx * 0.85)
				_stage_body(me, Transform3D(Basis(Vector3.UP, atan2(bx.x, bx.z)), Vector3(0.0, SEAT_H, 0.0)))
			_horn_at(at + Vector3(0.0, 0.9, 0.0))
		"fridge":
			if ko:
				_snug(me, at + _side_of(e, at) * -(float(sp["r"]) + SNUG_M))
			_cans(sp)
			_cue("glass_crack", at + Vector3(0.0, 1.0, 0.0), -4.0)
		"rack":
			if ko:
				_snug(me, at + _side_of(e, at) * -(float(sp["r"]) + SNUG_M))
			_trays(sp, e.global_position)
			_cue("tray_clang", at + Vector3(0.0, 1.2, 0.0), 0.0)
		"wall":
			var w: Dictionary = _wall(e)
			if not w.is_empty():
				var n: Vector3 = w["n"]
				var hit: Vector3 = w["at"]
				if ko:
					_snug(me, Vector3(hit.x, e.global_position.y, hit.z) + WeaponMath.flat_dir(n) * SNUG_M)
				Impact.particles(self, "dust_ring", hit, n, 1.0, combat.fx if combat else null)
				_cue("slam", hit, 0.0)
		"behind":
			if ko:
				_zzz(me)
			_cue("groan", e.global_position + Vector3(0.0, 1.2, 0.0), -6.0)


## From the object's centre toward the foe (flat; the foe's facing when on top of it).
func _side_of(e: Node3D, at: Vector3) -> Vector3:
	var d: Vector3 = WeaponMath.flat_dir(at - e.global_position)
	return d if d.length_squared() > 0.01 else -(e as MeleeEnemy).facing_dir()


## The knocked-out foe slides to `to` (snug against the object) in 0.15 s.
func _snug(me: MeleeEnemy, to: Vector3) -> void:
	var p := Vector3(to.x, me.global_position.y, to.z)
	if me.is_inside_tree():
		me.create_tween().tween_property(me, "global_position", p, 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		me.position = p


## The body (the rig under the foe's root) eased into `xf` (local to the root) over 0.25 s.
func _stage_body(me: MeleeEnemy, xf: Transform3D) -> void:
	var b: Node3D = me.body
	if b == null:
		return
	if me.fx != null and is_instance_valid(me.fx):
		me.fx.stars_off(me)                      # Wave 11 (fight2 M4): his KO stars would hang where his head was
	xf.basis = xf.basis.scaled(Vector3.ONE * me.body_scale)   # a brute stays big
	var a: Transform3D = b.transform
	if not me.is_inside_tree():
		b.transform = xf
		return
	var step := func(k: float) -> void:
		if is_instance_valid(b):
			b.transform = a.interpolate_with(xf, k)
	me.create_tween().tween_method(step, 0.0, 1.0, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The stack falls apart: each stool tipped over on the floor, spread along `dir`.
func _scatter(sp: Dictionary, dir: Vector3) -> void:
	var parts: Array = sp["parts"]
	var side := Vector3(-dir.z, 0.0, dir.x)
	var root: Node3D = sp["root"]
	for i: int in parts.size():
		var s: Node3D = parts[i]
		if not is_instance_valid(s):
			continue
		var f: float = float(i) / maxf(1.0, float(parts.size() - 1)) - 0.5
		var to_w: Vector3 = root.global_position + dir * (0.4 + 0.25 * float(i)) + side * f * 1.4 + Vector3(0.0, 0.15, 0.0)
		var to_l: Vector3 = root.to_local(to_w) if root.is_inside_tree() else to_w - root.position
		var rot := Vector3(PI * 0.5 * (1.0 if i % 2 == 0 else -1.0), 0.7 * float(i), 0.0)
		if s.is_inside_tree():
			var tw: Tween = s.create_tween().set_parallel(true)
			tw.tween_property(s, "position", to_l, 0.35).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
			tw.tween_property(s, "rotation", rot, 0.35)
		else:
			s.position = to_l
			s.rotation = rot


## Six cans roll out of the fridge's front (its local +Z).
func _cans(sp: Dictionary) -> void:
	var root: Node3D = sp["root"]
	var front: Vector3 = root.global_transform.basis.z
	front.y = 0.0
	front = front.normalized() if front.length() > 0.01 else Vector3.BACK
	var side := Vector3(-front.z, 0.0, front.x)
	var cols: Array[Color] = [Color("#D63031"), Color("#C8CCD2"), Color("#27AE60")]
	for i: int in 6:
		var c := MeshInstance3D.new()
		c.name = "Can"
		c.mesh = _mesh("can")
		c.material_override = _mat(cols[i % cols.size()])
		c.top_level = true
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(c)
		var from: Vector3 = root.global_position + front * (float(sp["r"]) + 0.05) + Vector3(0.0, 0.5 + 0.18 * float(i % 4), 0.0)
		c.global_position = from
		var f: float = float(i) / 5.0 - 0.5
		var to: Vector3 = root.global_position + front * (0.9 + 0.25 * float(i % 3)) + side * f * 1.6
		to.y = root.global_position.y + 0.035
		var tw: Tween = c.create_tween()
		tw.tween_property(c, "global_position", to, 0.4).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(c, "rotation", Vector3(PI * 0.5, 0.6 * float(i), 0.0), 0.4)
		tw.tween_property(c, "global_position", to + (front + side * f).normalized() * 0.6, 0.9).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(c, "rotation:y", 0.6 * float(i) + 6.0, 0.9)
		_bits.append({"node": c, "until": _t + LEFTOVER_S})


## Four trays drop from the rack's top onto the foe.
func _trays(sp: Dictionary, on: Vector3) -> void:
	var root: Node3D = sp["root"]
	for i: int in 4:
		var tr := MeshInstance3D.new()
		tr.name = "Tray"
		tr.mesh = _mesh("tray")
		tr.material_override = _mat(Color("#AEB6BF"))
		tr.top_level = true
		tr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(tr)
		tr.global_position = root.global_position + Vector3(0.0, 1.5 + 0.1 * float(i), 0.0)
		var ang: float = TAU * float(i) / 4.0 + 0.4
		var to: Vector3 = on + Vector3(cos(ang) * 0.45, 0.02 + 0.03 * float(i), sin(ang) * 0.45)
		var tw: Tween = tr.create_tween()
		tw.tween_interval(0.06 * float(i))
		tw.tween_property(tr, "global_position", to, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(tr, "rotation", Vector3(0.15 * float(i % 2), ang, 0.2 - 0.1 * float(i)), 0.3)
		_bits.append({"node": tr, "until": _t + LEFTOVER_S})


## The sleeper hold: Z z z over him for LEFTOVER_S.
func _zzz(me: MeleeEnemy) -> void:
	var l := Label3D.new()
	l.name = "Zzz"
	l.text = T_ZZZ
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 48
	l.pixel_size = 0.008
	l.outline_size = 8
	l.modulate = Color(0.88, 0.92, 1.0)
	l.top_level = true
	add_child(l)
	l.global_position = me.global_position + Vector3(0.0, 0.9, 0.0)
	l.create_tween().tween_property(l, "global_position", l.global_position + Vector3(0.0, 0.6, 0.0), LEFTOVER_S)
	_bits.append({"node": l, "until": _t + LEFTOVER_S})


## The horn of the bike (the ride's own horn file through GameFX.load_wav, else the synth party horn).
func _horn_at(at: Vector3) -> void:
	var fx: Node = get_node_or_null(^"/root/GameFX")
	var s: AudioStream = null
	if fx != null and fx.has_method(&"load_wav"):
		s = fx.call(&"load_wav", "res://assets/audio/bike_horn.wav") as AudioStream
	if s == null or not is_inside_tree():
		_cue("party_horn", at, -2.0)
		return
	if _horn == null:
		_horn = AudioStreamPlayer3D.new()
		_horn.name = "Horn"
		var pool: Array = combat._sfx if combat else []
		if not pool.is_empty():
			_horn.bus = (pool[0] as AudioStreamPlayer3D).bus
		add_child(_horn)
	_horn.stream = s
	_horn.volume_db = -2.0
	_horn.global_position = at
	_horn.play()
	if combat:
		combat.cues.append("bike_horn")


func _cue(cue: String, at: Vector3, db: float) -> void:
	if combat:
		combat._cue(cue, at, db)


# ---------------------------------------------------------------------------
# the tick: rims while a foe is dazed, leftovers freed
# ---------------------------------------------------------------------------
func _physics_process(delta: float) -> void:
	_t += delta
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = TICK_S
	var on: bool = false
	if combat and open_now():
		for e: Variant in combat.enemies:
			if takes_env(e) and bool((e as MeleeEnemy).is_dazed()):   # a dazed boss lights nothing
				on = true
				break
		on = on or (combat.state == PlayerCombat.St.THROW and combat._throw_env != "")   # Wave 11: one held next to an object
	_light(on)
	for i: int in range(_bits.size() - 1, -1, -1):
		if _t >= float(_bits[i]["until"]) or not is_instance_valid(_bits[i]["node"]):
			if is_instance_valid(_bits[i]["node"]):
				(_bits[i]["node"] as Node).queue_free()
			_bits.remove_at(i)


func _light(on: bool) -> void:
	var en: bool = Readability.enabled()
	if on == lit and en == _en and not _dirty:
		return
	lit = on
	_dirty = false
	_en = en
	var show: bool = on and en
	for d: Dictionary in spots:
		var vis: bool = show and not bool(d["used"])
		for sh: Variant in d["shells"]:
			if is_instance_valid(sh):
				(sh as MeshInstance3D).visible = vis


## Shells showing now (tests).
func lit_count() -> int:
	var n: int = 0
	for d: Dictionary in spots:
		for sh: Variant in d["shells"]:
			if is_instance_valid(sh) and (sh as MeshInstance3D).visible:
				n += 1
	return n


func _exit_tree() -> void:
	for b: Dictionary in _bits:
		if is_instance_valid(b["node"]):
			(b["node"] as Node).queue_free()
	_bits.clear()


# ---------------------------------------------------------------------------
# the arena objects (ArenaDressing): local +Z = the front
# ---------------------------------------------------------------------------
## A green street bin, a stack of low plastic stools, a drinks fridge or a tray rack.
static func build(kind: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Fin_" + kind
	match kind:
		"bin":
			_part(root, "Bin", _mesh("bin"), Color("#1E8449"), Vector3(0.0, 0.475, 0.0))
			_part(root, "Lid", _mesh("bin_lid"), Color("#145A32"), Vector3(0.0, 0.98, 0.0))
		"stools":
			for i: int in 5:
				_part(root, "Stool%d" % i, _mesh("stool"), Color("#C0392B") if i % 2 == 0 else Color("#2E86C1"),
					Vector3(0.0, 0.15 + 0.07 * float(i), 0.0))
		"fridge":
			_part(root, "Body", _mesh("fridge"), Color("#C0392B"), Vector3(0.0, 0.9, 0.0))
			_part(root, "Glass", _mesh("fridge_glass"), Color(0.7, 0.88, 0.95), Vector3(0.0, 0.95, 0.33))
			for k: int in 3:
				_part(root, "Cans%d" % k, _mesh("can_row"), [Color("#D63031"), Color("#C8CCD2"), Color("#27AE60")][k],
					Vector3(0.0, 0.5 + 0.42 * float(k), 0.26))
		"rack":
			for k2: int in 4:
				_part(root, "Post%d" % k2, _mesh("post"), Color("#8C939C"),
					Vector3(-0.42 if k2 < 2 else 0.42, 0.8, -0.2 if k2 % 2 == 0 else 0.2))
			for k: int in 5:
				_part(root, "Shelf%d" % k, _mesh("shelf"), Color("#8C939C"), Vector3(0.0, 0.2 + 0.3 * float(k), 0.0))
				_part(root, "Trays%d" % k, _mesh("tray_pile"), Color("#AEB6BF"), Vector3(0.0, 0.24 + 0.3 * float(k), 0.0))
	return root


static func _part(root: Node3D, nm: String, m: Mesh, col: Color, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = m
	mi.material_override = _mat(col)
	mi.position = at
	root.add_child(mi)
	return mi


static func _mat(col: Color) -> StandardMaterial3D:
	var k: String = col.to_html()
	if _mats.has(k):
		return _mats[k]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.6
	if col.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mats[k] = m
	return m


## The cart's flour on a knocked-out foe (MeleeEnemy.set_coat: an overlay under the flash and the cue).
static func flour_material() -> StandardMaterial3D:
	if _mats.has("flour"):
		return _mats["flour"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 1.0, 0.97, 0.72)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 1.0
	_mats["flour"] = m
	return m


static func _mesh(k: String) -> Mesh:
	if _meshes.has(k):
		return _meshes[k]
	var m: Mesh
	match k:
		"bin":
			var c := CylinderMesh.new()
			c.top_radius = 0.3
			c.bottom_radius = 0.26
			c.height = 0.95
			m = c
		"bin_lid":
			var c2 := CylinderMesh.new()
			c2.top_radius = 0.3
			c2.bottom_radius = 0.33
			c2.height = 0.07
			m = c2
		"stool":
			var c3 := CylinderMesh.new()
			c3.top_radius = 0.15
			c3.bottom_radius = 0.18
			c3.height = 0.3
			m = c3
		"can":
			var c4 := CylinderMesh.new()
			c4.top_radius = 0.033
			c4.bottom_radius = 0.033
			c4.height = 0.12
			c4.radial_segments = 10
			c4.rings = 1
			m = c4
		"fridge":
			var b := BoxMesh.new()
			b.size = Vector3(0.75, 1.8, 0.65)
			m = b
		"fridge_glass":
			var b2 := BoxMesh.new()
			b2.size = Vector3(0.6, 1.4, 0.02)
			m = b2
		"can_row":
			var b3 := BoxMesh.new()
			b3.size = Vector3(0.56, 0.13, 0.1)
			m = b3
		"post":
			var b4 := BoxMesh.new()
			b4.size = Vector3(0.04, 1.6, 0.04)
			m = b4
		"shelf":
			var b5 := BoxMesh.new()
			b5.size = Vector3(0.9, 0.03, 0.45)
			m = b5
		"tray_pile":
			var b6 := BoxMesh.new()
			b6.size = Vector3(0.44, 0.06, 0.32)
			m = b6
		_:
			var b7 := BoxMesh.new()
			b7.size = Vector3(0.44, 0.02, 0.32)
			m = b7
	_meshes[k] = m
	return m
