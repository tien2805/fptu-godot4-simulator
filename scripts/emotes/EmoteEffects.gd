# File: res://scripts/emotes/EmoteEffects.gd
# What the six clip emotes do to the world (Wave 8 mischief, spec 9.5). MischiefBook connects EmoteDirector.started /
# finished and calls started(book, id) / finished(book, id); tick(book) runs at the book's 2 Hz while an emote plays.
# Nothing here runs while the book is not armed (a cinematic, a story mission, a mission HUD hold).
#   cui_chao  says sorry: with one star (or heat under one star), an officer within FORGIVE_M in front of the player
#             answers "Lần sau đừng vậy nữa nha" and the wanted level is cleared; once per FORGIVE_COOLDOWN s.
#   bo_tay    up to four people within 8 m facepalm back.
#   tan       up to four people within 10 m bow to the stance (the street fighters and the Vovinam peers of later waves
#             answer through the same call).
#   ngu_gat   pedestrians within TIPTOE_M slow to a tiptoe (walk_speed x TIPTOE_K) while he sleeps, back after.
#   vay_goi   up to six people within 15 m walk over and stand round him for 5 s, waving.
#   an_va     up to five bystanders within 15 m gather round and film (react "film", the glowing phone).
# Static only; every pedestrian touched is checked with is_instance_valid after a delay.
class_name EmoteEffects
extends RefCounted

const FORGIVE_M: float = 5.0
const FORGIVE_COOLDOWN: float = 180.0
const FORGIVE_LINE: String = "Lần sau đừng vậy nữa nha"
const TIPTOE_M: float = 6.0
const TIPTOE_K: float = 0.35
const CALL_M: float = 15.0
const CALL_N: int = 6
const CALL_RING: float = 1.8
const CALL_STAND_S: float = 5.0
const FILM_N: int = 5
const FILM_RING: float = 3.0
const FILM_S: float = 6.0
const WALK_V: float = 1.4
const META_SLOW: StringName = &"tiptoe_speed"     # [walk speed before, the slowed speed]

## The last pardon, Time.get_ticks_msec() (+ skew_ms); -1 = none yet. Static, so a FreeRoam rebuild (a new book) does
## not reset the cooldown. skew_ms: tests move this clock forward.
static var forgive_ms: int = -1
static var skew_ms: int = 0


static func started(book: MischiefBook, id: String) -> void:
	if book == null or not book.armed():
		return
	match id:
		"cui_chao":
			forgive(book)
		"bo_tay":
			copy(book, "facepalm", 8.0, 4, 0.45)
		"tan":
			copy(book, "bow", 10.0, 4, 0.6)
		"vay_goi":
			gather(book, CALL_M, CALL_N, CALL_RING, "wave")
		"an_va":
			gather(book, CALL_M, FILM_N, FILM_RING, "film")
		"ngu_gat":
			tick(book)


static func finished(book: MischiefBook, id: String) -> void:
	if book != null and id == "ngu_gat":
		wake(book)


## The 2 Hz part: the tiptoe around a sleeping player.
static func tick(book: MischiefBook) -> void:
	var e: EmoteDirector = book.emotes()
	if e == null or not e.active or e.emote_id != "ngu_gat":
		return
	var p: Vector3 = book.ppos()
	for v: Variant in book.peds():
		if not is_instance_valid(v) or not (v is Pedestrian):
			continue
		var ped: Pedestrian = v
		var d: float = MischiefBook.flat(ped.global_position, p)
		if ped.has_meta(META_SLOW) and not _still_slowed(ped):
			ped.remove_meta(META_SLOW)            # recycled by the pool (a new walk speed): forget the old one
		if d <= TIPTOE_M and not ped.has_meta(META_SLOW) and not ped.lod_far:
			var slowed: float = ped.walk_speed * TIPTOE_K
			ped.set_meta(META_SLOW, [ped.walk_speed, slowed])
			ped.walk_speed = slowed
		elif d > TIPTOE_M + 2.0 and ped.has_meta(META_SLOW):
			_restore(ped)


static func wake(book: MischiefBook) -> void:
	for v: Variant in book.peds():
		if is_instance_valid(v) and v is Pedestrian and (v as Pedestrian).has_meta(META_SLOW):
			_restore(v)


static func _restore(ped: Pedestrian) -> void:
	if _still_slowed(ped):
		ped.walk_speed = float((ped.get_meta(META_SLOW) as Array)[0])
	ped.remove_meta(META_SLOW)


## The ped still walks at the speed this file set (not recycled since).
static func _still_slowed(ped: Pedestrian) -> bool:
	var m: Variant = ped.get_meta(META_SLOW, null)
	return m is Array and (m as Array).size() == 2 and is_equal_approx(ped.walk_speed, float((m as Array)[1]))


## The bow to a pursuer. true when it was accepted (the level cleared).
static func forgive(book: MischiefBook) -> bool:
	var w: WantedDirector = book.wanted()
	if w == null or w.state != "free" or w.stars > 1 or (w.stars == 0 and w.heat <= 0.0):
		return false
	var now: int = Time.get_ticks_msec() + skew_ms
	if forgive_ms >= 0 and now - forgive_ms < int(FORGIVE_COOLDOWN * 1000.0):
		return false
	var pl: Node3D = book.player()
	if pl == null:
		return false
	var fwd: Vector3 = facing(pl)
	for v: Variant in w.officers():
		if not is_instance_valid(v) or not (v is Officer):
			continue
		var o: Officer = v
		var to := Vector3(o.global_position.x - pl.global_position.x, 0.0, o.global_position.z - pl.global_position.z)
		if to.length() > FORGIVE_M or (to.length() > 0.5 and fwd.dot(to.normalized()) < 0.3):
			continue
		forgive_ms = now
		book.set_meta("forgiven", book.clock)     # PrankDetectors.CatDuoi: this cleared is not a getaway
		o.say(FORGIVE_LINE, 2.8)
		w.clear()
		return true
	return false


## Where the player's model faces (flat; the model looks down its -Z).
static func facing(pl: Node3D) -> Vector3:
	var m: Variant = pl.get("model")
	var b: Basis = (m as Node3D).global_transform.basis if m is Node3D else pl.global_transform.basis
	var f := Vector3(-b.z.x, 0.0, -b.z.z)
	return f.normalized() if f.length_squared() > 1e-6 else Vector3.FORWARD


## Up to n people within r look at the player, then play `clip` one after another. Returns how many answered.
static func copy(book: MischiefBook, clip: String, r: float, n: int, delay: float) -> int:
	var p: Vector3 = book.ppos()
	var who: Array = PrankReactions.near_peds(book, p, r, n, true)
	var k: int = 0
	for v: Variant in who:
		var ped: Pedestrian = v
		if not ped.react_emote("look", p, delay + 0.15 * float(k) + 1.8):
			continue
		if ped.model:
			book.later_for(ped.model, delay + 0.15 * float(k), func(x: Node3D) -> void: CharacterBuilder.play(x, clip, 1.6))
		k += 1
	book.set_meta("emote_answers", k)
	return k


## Up to n people within r walk to a ring of `ring` m round the player, then wave ("wave") or film ("film") there.
static func gather(book: MischiefBook, r: float, n: int, ring: float, then: String) -> int:
	var p: Vector3 = book.ppos()
	var who: Array = PrankReactions.near_peds(book, p, r, n, true)
	var k: int = 0
	for v: Variant in who:
		var ped: Pedestrian = v
		var a: float = TAU * float(k) / float(maxi(who.size(), 1)) + 0.4
		var spot := Vector3(p.x + cos(a) * ring, ped.global_position.y, p.z + sin(a) * ring)
		var travel: float = MischiefBook.flat(ped.global_position, spot) / WALK_V
		if not ped.react_emote("look", p, travel + 0.6):
			continue
		if ped.model:
			CharacterBuilder.set_speed(ped.model, WALK_V)
		book.walk_to(ped, spot, WALK_V, func() -> void:
			if not is_instance_valid(ped):
				return
			if ped.model:
				CharacterBuilder.set_speed(ped.model, 0.0)
				ped.model.rotation.y = atan2(ped.global_position.x - p.x, ped.global_position.z - p.z)   # face him (front = -Z)
			ped.end_react()
			if then == "film":
				ped.react_emote("film", p, FILM_S)
			else:
				ped.react_emote("look", p, CALL_STAND_S)
				if ped.model:
					CharacterBuilder.play(ped.model, "wave", 1.6))
		k += 1
	book.set_meta("emote_answers", k)
	return k
