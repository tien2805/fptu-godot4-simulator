# File: res://scripts/mischief/PrankReactions.gd
# The reward of each notebook line (spec 9.3, "The reaction"): what the people around do. Built from three blocks
# (spec 9.2): a pooled speech bubble (book.say), an existing pedestrian or officer reaction (react_emote, flee_from,
# Officer.say) and, when the joke needs one, a spawned actor (book.spawn_actor, freed after at most 20 s). Nobody is hurt:
# people who fall get up. play(book, id, ctx) is called by MischiefBook.tick_off right after the card; ctx is what the
# detector saw (the dancers, the officer, the door...). Static only.
class_name PrankReactions
extends RefCounted

const LOST_LINE: String = "Mất dấu thằng áo cam rồi sếp ơi"
## An officer this close (flat) sees a prank that costs a star "with a guard in sight".
const SEEN_M: float = 30.0


static func play(book: MischiefBook, id: String, ctx: Dictionary) -> void:
	if book == null or not book.is_inside_tree():
		return
	match id:
		"loa_phuong":
			_loa_phuong(book, ctx)
		"coi_nua_dem":
			_coi_nua_dem(book)
		"siuuu_sanh":
			_siuuu_sanh(book)
		"con_loc_dep":
			_con_loc_dep(book)
		"cat_duoi":
			_cat_duoi(book, ctx)
		"tam_ho_boi":
			_tam_ho_boi(book)
		"bam_het_tang":
			_bam_het_tang(book, ctx)
		"bam_chuong":
			_bam_chuong(book, ctx)
		_:
			var d: PrankDetectors.Detector = book.detector(id)   # Wave 10: the street and campus lines react themselves
			if d:
				d.react(ctx)


## A man in a tank top leans in with his complaint; the guard jogs over from the booth wagging a finger; two dancers
## refuse to stop.
static func _loa_phuong(book: MischiefBook, ctx: Dictionary) -> void:
	var p: Vector3 = book.ppos()
	var man: Node3D = book.spawn_actor("tank_top", _ground(spot_toward(p, BE6Site.door(), 3.5), p), p, 12.0)
	book.play_clip(man, "bow", 1.4)
	book.say(man, "Khu phố văn hóa mà mở nhạc vậy đó hả?!", 3.5)
	var booth: Vector3 = _ground(BE6Site.guard_booth(book.roam), p)
	var guard: Node3D = book.spawn_actor("guard", booth, p, 18.0)
	book.walk_to(guard, _ground(spot_toward(p, booth, 2.6), p), 3.4, func() -> void:
		if is_instance_valid(guard):
			book.face(guard, book.ppos())
			book.play_clip(guard, "wave", 3.0))
	var dancers: Array = ctx.get("dancers", [])
	var n: int = 0
	for v: Variant in dancers:
		if n >= 2:
			break
		if is_instance_valid(v) and v is Pedestrian and (v as Pedestrian).state == Pedestrian.State.DANCE:
			var ped: Pedestrian = v
			# private field of scripts/roam/Pedestrian.gd (stream world; tests/test_mischief.gd checks it is still there)
			ped.set("_t", -4.0)                  # Pedestrian's state clock: DANCE_TIME more seconds plus 4
			CharacterBuilder.play(ped.model, "cheer", Pedestrian.DANCE_TIME + 4.0)
			if n == 0:
				book.later_for(ped, 1.2, func(x: Node3D) -> void: book.say(x, "Nhạc đang hay mà, nhảy tiếp!", 2.5))
			n += 1


## "Ngủ đi cha nội!" from the twelfth floor, then a dép falls from above and lands a metre beside the bike.
static func _coi_nua_dem(book: MischiefBook) -> void:
	var bk: Node3D = book.bike()
	var at: Vector3 = bk.global_position if bk else book.ppos()
	# 9 m up: above the world's "[E] ..." labels of the bike and the race marks (about 2-3 m), never on them
	book.say(at + Vector3(0.0, 9.0, 0.0), "Tầng 12: Ngủ đi cha nội!", 3.5)
	var side: Vector3 = bk.global_transform.basis.x.normalized() if bk else Vector3.RIGHT
	var land: Vector3 = at + Vector3(side.x, 0.0, side.z).normalized() * 1.0 + Vector3(0.0, 0.03, 0.0)
	book.later(0.9, func() -> void:
		var dep: Node3D = WeaponProps.build(WeaponData.Slot.DEP)
		dep.name = "FallingDep"
		dep.scale = Vector3.ONE * 1.6
		book.add_child(dep)
		dep.global_position = land + Vector3(0.0, 14.0, 0.0)
		book.drop(dep, land, 20.0)
		book.later(1.7, func() -> void: book.sound("throw", land, -2.0, 0.7)))


## Three bystanders copy the jump one beat late (a hop of their model and the cheer), one shouts it; the guard at the
## door does a facepalm.
static func _siuuu_sanh(book: MischiefBook) -> void:
	var p: Vector3 = book.ppos()
	var copy: Array = near_peds(book, p, 12.0, 3, false)
	for k: int in copy.size():
		var ped: Pedestrian = copy[k]
		if ped.model == null:
			continue
		var beat: float = 0.45 + 0.22 * float(k)
		book.hop(ped.model, 0.45, 0.55, beat)
		book.later_for(ped.model, beat, func(x: Node3D) -> void: CharacterBuilder.play(x, "cheer_once", 1.6))
		if k == 0:
			book.later_for(ped, beat + 0.5, func(x: Node3D) -> void: book.say(x, "Siuuu!", 1.6))
	var guard: Node3D = book.spawn_actor("guard", _ground(spot_toward(BE6Site.door(), p, 3.0), p), p, 8.0)
	book.later_for(guard, 1.3, func(x: Node3D) -> void:
		book.play_clip(x, "facepalm", 1.6)
		book.say(x, "Trời đất...", 2.0))


## The crowd within 20 m scatters shouting "Dép bay kìa!"; an aunty throws her own slipper back: it flies to the player,
## who is dazed for one second (controls off, the flinch, the stars; no damage, no knockdown, no bust).
static func _con_loc_dep(book: MischiefBook) -> void:
	var p: Vector3 = book.ppos()
	var run: Array = near_peds(book, p, 20.0, 10, true)
	for k: int in run.size():
		(run[k] as Pedestrian).flee_from(p, 4.0)
		if k == 0:
			book.say(run[k], "Dép bay kìa!", 2.2)
	var at: Vector3 = _ground(spot_toward(p, BE6Site.door(), 7.0), p)
	var aunty: Node3D = book.spawn_actor("aunty", at, p, 10.0)
	book.later_for(aunty, 0.6, func(x: Node3D) -> void:
		book.play_clip(x, "punch", 0.8)
		book.say(x, "Trả nè!", 1.8)
		var dep: Node3D = WeaponProps.build(WeaponData.Slot.DEP)
		dep.name = "ThrownDep"
		book.keep(dep, 6.0)
		dep.global_position = x.global_position + Vector3(0.0, 1.4, 0.0)
		var pl: Node3D = book.player()
		var to: Vector3 = (pl.global_position if pl else p) + Vector3(0.0, 1.5, 0.0)
		book.walk_to(dep, to, 14.0, func() -> void: daze(book, 1.0)))


## A radio bubble over the last guard (the officer nearest the player): "Mất dấu thằng áo cam rồi sếp ơi". With nobody
## left on the map, the radio crackles 9 m ahead of where the player faces. The card's headline is CẮT ĐUÔI THÀNH CÔNG.
static func _cat_duoi(book: MischiefBook, ctx: Dictionary) -> void:
	var p: Vector3 = book.ppos()
	var best: Officer = null
	var best_d: float = INF
	for v: Variant in ctx.get("officers", []):
		if is_instance_valid(v) and v is Officer and (v as Officer).is_inside_tree():
			var d: float = MischiefBook.flat((v as Officer).global_position, p)
			if d < best_d:
				best_d = d
				best = v
	book.sound("pop", p, -8.0, 0.55)
	if best:
		book.say(best, LOST_LINE, 3.5)     # the pooled fixed-size bubble: Officer.say is world-sized, unreadable at 12 m
	else:
		var pl: Node3D = book.player()
		var ahead: Vector3 = EmoteEffects.facing(pl) if pl else Vector3.FORWARD
		book.say(p + ahead * 9.0 + Vector3(0.0, 1.8, 0.0), LOST_LINE, 3.5)   # where he looks, so it is seen


## A whistle; the pool guard walks to the edge: "Hồ bơi đóng cửa rồi em ơi!"; one star (the line says so).
static func _tam_ho_boi(book: MischiefBook) -> void:
	var p: Vector3 = book.ppos()
	book.sound("whistle", p, 2.0)
	var guard: Node3D = book.spawn_actor("guard", _ground(spot_toward(p, BE6Site.guard_booth(book.roam), 12.0), p), p, 14.0)
	book.walk_to(guard, _ground(spot_toward(p, guard.global_position, 3.5), p), 3.0, func() -> void:
		if is_instance_valid(guard):
			book.face(guard, book.ppos())
			book.play_clip(guard, "wave", 2.0))
	book.say(guard, "Hồ bơi đóng cửa rồi em ơi!", 3.5)
	one_star(book)


## The lift dings thirty times, each a step higher; three neighbours queue up behind the player: "Đứa nào bấm hết tầng
## vậy trời?!"; with an officer within SEEN_M, one star.
static func _bam_het_tang(book: MischiefBook, ctx: Dictionary) -> void:
	var p: Vector3 = book.ppos()
	var lift: Vector3 = ctx.get("at", p)
	for i: int in LiftPanel.FLOORS:
		book.later(0.9 + 0.11 * float(i), func() -> void: book.sound("ding", lift, -6.0, 0.8 + 0.025 * float(i)))
	var away := Vector3(p.x - lift.x, 0.0, p.z - lift.z)
	away = away.normalized() if away.length_squared() > 1e-4 else Vector3.BACK
	var first: Node3D = null
	for k: int in 3:
		var want: Vector3 = p + away * (1.6 + 0.9 * float(k)) + away.cross(Vector3.UP) * (0.3 * float(k % 2))
		var at: Vector3 = _ground(spot_toward(p, want, MischiefBook.flat(p, want)), p)   # out of the keep-clear circles
		var n: Node3D = book.spawn_actor("neighbour", at, lift, 14.0)
		if k == 0:
			first = n
	if first:
		book.later_for(first, 1.2, func(x: Node3D) -> void:
			book.play_clip(x, "facepalm", 1.6)
			book.say(x, "Đứa nào bấm hết tầng vậy trời?!", 3.0))
	var w: WantedDirector = book.wanted()
	if w:
		for o: Variant in w.officers():
			if o is Node3D and MischiefBook.flat((o as Node3D).global_position, p) <= SEEN_M:
				one_star(book)
				break


## The resident who answers an intercom (PrankDetectors.BamChuong, every ring): pyjamas, out of the door, a look to
## each side and "Ai đó?!" when the player got away; "Bấm chuông chi vậy con?" to his face when he did not. `last`: the
## third door, who stays longer (the broom of _bam_chuong).
static func resident(book: MischiefBook, at: Vector3, away: bool, last: bool) -> Node3D:
	var pl: Node3D = book.player()
	var pp: Vector3 = pl.global_position if pl else book.ppos()
	var d := Vector3(pp.x - at.x, 0.0, pp.z - at.z)
	d = d.normalized() if d.length_squared() > 1e-4 else Vector3.FORWARD
	var side: Vector3 = d.cross(Vector3.UP)
	var r: Node3D = book.spawn_actor("resident", _ground(at, pp) + d * 0.6, at + d * 3.0, 14.0 if last else 7.0)
	if not away:
		book.face(r, pp)
		book.say(r, "Bấm chuông chi vậy con?", 2.6)
		return r
	book.face(r, at + side * 3.0)
	book.later_for(r, 0.7, func(x: Node3D) -> void: book.face(x, at - side * 3.0))
	book.later_for(r, 1.4, func(x: Node3D) -> void:
		book.face(x, at + d * 3.0)
		book.say(x, "Ai đó?!", 2.2))
	return r


## The third door: the resident comes back out with a broom and chases the player for 8 s (never a hit, he stops short).
static func _bam_chuong(book: MischiefBook, ctx: Dictionary) -> void:
	var r: Variant = ctx.get("resident")
	if not is_instance_valid(r) or not (r is Node3D):
		return
	var res: Node3D = r
	var broom: Node3D = build_broom()
	broom.name = "Broom"
	var m: Node3D = book.actor_model(res)
	(m if m else res).add_child(broom)
	broom.position = Vector3(0.32, 0.95, -0.15)
	broom.rotation = Vector3(0.0, 0.0, deg_to_rad(-20.0))
	book.later_for(res, 1.9, func(x: Node3D) -> void:
		book.say(x, "Đứng lại! Thằng nhỏ kia!", 2.5)
		var pl: Node3D = book.player()
		if pl:
			book.chase(x, pl, 4.2, 8.0, 1.4, func() -> void: book.play_clip(x, "facepalm", 1.6)))


## A code-built broom: a wooden stick and a straw head (about 1.2 m), origin at the grip.
static func build_broom() -> Node3D:
	var root := Node3D.new()
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.55, 0.38, 0.2)
	var straw := StandardMaterial3D.new()
	straw.albedo_color = Color(0.86, 0.72, 0.36)
	var stick := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.018
	cm.bottom_radius = 0.018
	cm.height = 1.0
	stick.mesh = cm
	stick.material_override = wood
	stick.position = Vector3(0.0, -0.2, 0.0)
	root.add_child(stick)
	var head := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.04
	hm.bottom_radius = 0.16
	hm.height = 0.32
	head.mesh = hm
	head.material_override = straw
	head.position = Vector3(0.0, -0.84, 0.0)
	root.add_child(head)
	return root


## Raises the wanted level to at least one star (a no-op at one star or more, busted or in service).
static func one_star(book: MischiefBook) -> void:
	var w: WantedDirector = book.wanted()
	if w and w.stars < 1:
		w.add_heat(maxf(WantedDirector.STAR_HEAT[0] - w.heat, 0.01), book.ppos(), "prank")


## The comic one-second stun of the player: controls off, the flinch clip, the dizzy stars. Never a knockdown (no bust).
static func daze(book: MischiefBook, secs: float) -> void:
	var pl: Node3D = book.player()
	if pl == null or book.mounted() or not ("controls_enabled" in pl):
		return
	book.sound("pop", pl.global_position, -2.0, 0.6)
	if not bool(pl.get("controls_enabled")):
		return                                # someone else (a cinematic, a menu) holds the controls
	pl.set("controls_enabled", false)
	var m: Variant = pl.get("model")
	if m is Node3D:
		CharacterBuilder.play(m, "flinch", 0.9)
	var w: WeaponDirector = book.weapons()
	if w and w.fx:
		w.fx.stars(pl, secs)
	book.set_meta("dazed", true)
	book.later_for(pl, secs, func(x: Node3D) -> void:
		if book.has_meta("dazed"):
			book.remove_meta("dazed")
			x.set("controls_enabled", true))


## p with the height of ref (the reaction stands on the player's floor).
static func _ground(p: Vector3, ref: Vector3) -> Vector3:
	return Vector3(p.x, ref.y, p.z)


## A spot `dist` metres from `from` toward `toward` (flat), at from's height; outside every keep-clear circle of BE6Site.
## A spot inside one is swung round `from` (30, 60 ... 150 degrees each way, nearest first) before the far side is tried:
## the far side of the lobby door is inside the tower, where nobody would see the guard.
static func spot_toward(from: Vector3, toward: Vector3, dist: float) -> Vector3:
	var d := Vector3(toward.x - from.x, 0.0, toward.z - from.z)
	d = d.normalized() if d.length_squared() > 1e-4 else Vector3.FORWARD
	var p: Vector3 = from + d * dist
	if not BE6Site.in_keep_clear(p):
		return p
	for k: int in range(1, 6):
		for sgn: float in [1.0, -1.0]:
			var q: Vector3 = from + d.rotated(Vector3.UP, sgn * deg_to_rad(30.0 * float(k))) * dist
			if not BE6Site.in_keep_clear(q):
				return q
	var back: Vector3 = from - d * dist
	return back if not BE6Site.in_keep_clear(back) else p


## Up to n pedestrians within r of p that can react, nearest first.
static func near_peds(book: MischiefBook, p: Vector3, r: float, n: int, free_only: bool = true) -> Array:
	var cands: Array = []
	for v: Variant in book.peds():
		if not is_instance_valid(v) or not (v is Pedestrian):
			continue
		var ped: Pedestrian = v
		if not ped.is_inside_tree() or ped.lod_far or (free_only and not ped.can_react_emote()):
			continue
		var d: float = MischiefBook.flat(ped.global_position, p)
		if d <= r:
			cands.append([d, ped])
	cands.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var out: Array = []
	for c: Array in cands:
		if out.size() >= n:
			break
		out.append(c[1])
	return out
