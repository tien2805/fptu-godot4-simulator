# File: res://scripts/mischief/PrankReactions.gd
# The reward of each notebook line (spec 9.3, "The reaction"): what the people around do. Built from three blocks
# (spec 9.2): a pooled speech bubble (book.say), an existing pedestrian or officer reaction (react_emote, flee_from,
# Officer.say) and, when the joke needs one, a spawned actor (book.spawn_actor, freed after at most 20 s). Nobody is hurt:
# people who fall get up. play(book, id, ctx) is called by MischiefBook.tick_off right after the card; ctx is what the
# detector saw (the dancers, the officer, the door...). Static only.
class_name PrankReactions
extends RefCounted


static func play(book: MischiefBook, id: String, ctx: Dictionary) -> void:
	if book == null or not book.is_inside_tree():
		return
	match id:
		_:
			pass


## A spot `dist` metres from `from` toward `toward` (flat), at from's height; outside every keep-clear circle of BE6Site.
static func spot_toward(from: Vector3, toward: Vector3, dist: float) -> Vector3:
	var d := Vector3(toward.x - from.x, 0.0, toward.z - from.z)
	d = d.normalized() if d.length_squared() > 1e-4 else Vector3.FORWARD
	var p: Vector3 = from + d * dist
	if BE6Site.in_keep_clear(p):
		p = from - d * dist
	return p


## Up to n pedestrians within r of p that can react, nearest first.
static func near_peds(book: MischiefBook, p: Vector3, r: float, n: int, free_only: bool = true) -> Array:
	var cands: Array = []
	for v: Variant in book.peds():
		if not (v is Pedestrian) or not is_instance_valid(v):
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
