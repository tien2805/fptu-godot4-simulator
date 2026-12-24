# File: res://scripts/mischief/PrankTools.gd
# The prank tools of Wave 8 ("Đồ nghịch", spec 9.4), used through PrankWheel ([G]):
#   Vỏ chuối (toy.banana, the first prank done): drops a peel at the feet (CineFX banana prop), at most PEEL_MAX, each
#     lives PEEL_S. Checked at 10 Hz (only while a peel lies) against near-tier bodies: the first
#     pedestrian within SLIP_M falls for 2 s (take_hit "bonk", ko 2), an officer is stunned 3 s (Officer._stun), a scooter
#     stops for 2 s (RoamTraffic.add_stop_zone). The peel is used up; a slide whistle; 1 heat when an officer is within
#     MischiefBook.SEEN_M. Cooldown 2 s.
#   Pháo giấy (toy.confetti, four pranks done): a confetti burst (FxPool "confetti") over the player; pedestrians within
#     CLAP_M clap (react_emote "clap"). No heat. Cooldown 6 s.
# The toys bought at "Sạp Đồ Chơi Ba Trợn" (Wave 11 stream shops2, spec 9.4 and 12.5; shop_rows, buy):
#   Súng nước (toy.water 500): a tap sprays WATER_S along his facing, WATER_M far, as wide as a person; who it hits shouts
#     "Ướt hết rồi!" and moves 30 % slower for WET_S (a pedestrian's walk_speed; an officer is held back by _push_v). 1 heat
#     per 3 people soaked. No cooldown (a tap while spraying sprays on).
#   Chổi lông gà (toy.duster 600): the nearest person in front within DUST_M laughs helplessly LAUGH_S (no knockout). 0.5 heat
#     when it tickles someone. Cooldown 1 s.
#   Bột ngứa (toy.itch 700): a pouch flies ITCH_M in an arc (it stops at a wall); within ITCH_R of where it lands everybody
#     scratches ITCH_S, an officer drops the chase meanwhile. 2 heat when it caught someone. Cooldown 8 s.
#   Máy thổi lá (toy.blower 900): a tap blows BLOW_S: a cone of BLOW_M that pushes people back, takes their hats off, sends
#     leaves, paper and the street's plastic stools flying. 1 heat per 3 s of blowing at somebody. No cooldown.
#   Their targets are the pedestrians of the near tier and the officers, with no wall between; the work runs at 10 Hz while
#   something is going on (active()).
# Nobody is hurt: people who fall get up. Never in a mission (PrankWheel's blocked check). One instance per PrankWheel;
# time is the book's clock (game seconds).
class_name PrankTools
extends RefCounted

const TOOLS: Array[Dictionary] = [
	{"id": "toy.banana", "name": "Vỏ chuối", "icon": 0, "how": "Làm 1 trò để có", "cooldown": 2.0},
	{"id": "toy.confetti", "name": "Pháo giấy", "icon": 1, "how": "Làm 4 trò để có", "cooldown": 6.0},
	{"id": "toy.water", "name": "Súng nước", "icon": 2, "how": T_HOW_SHOP, "cooldown": 0.0, "price": 500,
		"desc": "Xịt xa 6 m. Ai dính nước la làng và đi chậm hơn 30 % trong 5 giây."},
	{"id": "toy.duster", "name": "Chổi lông gà", "icon": 3, "how": T_HOW_SHOP, "cooldown": 1.0, "price": 600,
		"desc": "Cù lét người đứng gần: cười ngặt nghẽo 3 giây, không làm được gì khác."},
	{"id": "toy.itch", "name": "Bột ngứa", "icon": 4, "how": T_HOW_SHOP, "cooldown": 8.0, "price": 700,
		"desc": "Ném bịch bột xa 8 m. Ai ở gần gãi 5 giây, bảo vệ quên luôn việc đuổi."},
	{"id": "toy.blower", "name": "Máy thổi lá", "icon": 5, "how": T_HOW_SHOP, "cooldown": 0.0, "price": 900,
		"desc": "Thổi 3 giây: người lùi, nón bay, ghế nhựa với giấy bay theo."},
]
const T_HOW_SHOP: String = "Mua ở Sạp Đồ Chơi Ba Trợn"
const T_SHOP_SUB: String = "đồ chơi người lớn, không đổi không trả"
const T_REASON: String = "Sạp Đồ Chơi Ba Trợn"
const T_WET: String = "Ướt hết rồi!"
const T_LAUGH: String = "Ha ha ha, nhột quá, thôi mà!"
const T_ITCH: String = "Ngứa quá trời ơi!"
const T_BLOW: String = "Nón của tui!"
const WATER_M: float = 6.0
const WATER_S: float = 1.6
const WET_S: float = 5.0
const WET_SLOW: float = 0.7
const DUST_M: float = 1.9
const DUST_COS: float = 0.35          # within 70 degrees of his facing
const LAUGH_S: float = 3.0
const ITCH_M: float = 8.0
const ITCH_R: float = 2.5
const ITCH_S: float = 5.0
const ITCH_FLY_S: float = 0.75
const BLOW_M: float = 7.0
const BLOW_S: float = 3.0
const BLOW_COS: float = 0.9           # within 26 degrees of his facing
const BLOW_POWER: float = 5.5
const HAT_BACK_S: float = 45.0        # a blown hat comes back to its (pooled) owner after this
const STOOL_CAP: int = 3              # stools sent flying by one tap
const PEEL_MAX: int = 3
const PEEL_S: float = 60.0
const SLIP_M: float = 0.7
const PED_KO_S: float = 2.0
const OFFICER_STUN_S: float = 3.0
const SCOOTER_STOP_S: float = 2.0
const CLAP_M: float = 8.0
const CLAP_S: float = 2.5
const TICK_S: float = 0.1

var book: MischiefBook = null
var peels: Array = []             # [Node3D, clock time it rots]
var ready_at: Dictionary = {}     # tool id -> book clock when usable again
var slips: Dictionary = {"ped": 0, "officer": 0, "vehicle": 0}
var bursts: int = 0
var _acc: float = 0.0
# the bought toys
var jet: String = ""              # "toy.water" / "toy.blower" while it runs
var wet: Dictionary = {}          # instance id -> [WeakRef, clock when dry]
var soaked: int = 0
var tickled: int = 0
var itched: int = 0
var blown: int = 0                # hats taken off
var stools: int = 0               # stools sent flying
var _jet_until: float = 0.0
var _heat_n: int = 0              # people soaked toward the next heat
var _heat_s: float = 0.0          # seconds of blowing at somebody toward the next heat
var _burst_stools: int = 0
var _stool_t: Dictionary = {}     # stool position (rounded) -> clock when it may fly again
var _pouch: Node3D = null
var _pouch_from: Vector3 = Vector3.ZERO
var _pouch_to: Vector3 = Vector3.ZERO
var _pouch_t: float = 0.0
var _itching: Array = []          # [WeakRef officer, clock when done]
var _prop: Node3D = null
var _undo: Array = []             # [WeakRef node, Callable(node)]: what a toy left on somebody or in the street (_after)
var _loop: AudioStreamPlayer3D = null
var _ray: PhysicsRayQueryParameters3D = null
var _said: String = ""
var _said_t: float = 0.0
var _said_at: Vector3 = Vector3.ZERO
static var _streams: Dictionary = {}


static func tool(id: String) -> Dictionary:
	for t: Dictionary in TOOLS:
		if String(t["id"]) == id:
			return t
	return {}


func owned(id: String) -> bool:
	return Progress.has(id)


func cooling(id: String) -> bool:
	return book != null and book.clock < float(ready_at.get(id, -INF))


## Uses tool `id` now. false when not owned, cooling down, or there is no book or player.
func use(id: String) -> bool:
	if book == null or not is_instance_valid(book) or book.player() == null or not owned(id) or cooling(id):
		return false
	var ok: bool = false
	match id:
		"toy.banana":
			ok = _drop_peel()
		"toy.confetti":
			ok = _confetti()
		"toy.water":
			ok = _start_jet(id, WATER_S)
		"toy.duster":
			ok = _duster()
		"toy.itch":
			ok = _throw_itch()
		"toy.blower":
			ok = _start_jet(id, BLOW_S)
	if ok:
		ready_at[id] = book.clock + float(tool(id).get("cooldown", 1.0))
	return ok


func _drop_peel() -> bool:
	var pl: Node3D = book.player()
	while peels.size() >= PEEL_MAX:
		_remove_peel(0)
	var back: Vector3 = pl.global_transform.basis.z
	back = Vector3(back.x, 0.0, back.z).normalized() * 0.5 if Vector3(back.x, 0.0, back.z).length_squared() > 1e-4 else Vector3.ZERO
	var peel: Node3D = CineFX.build_prop("banana")
	peel.name = "Peel"
	peel.scale = Vector3.ONE * 1.6
	book.add_child(peel, true)
	peel.global_position = pl.global_position + back + Vector3(0.0, 0.02, 0.0)
	peels.append([peel, book.clock + PEEL_S])
	book.sound("throw", peel.global_position, -8.0, 1.3)
	return true


func _remove_peel(i: int) -> void:
	var e: Array = peels[i]
	peels.remove_at(i)
	if is_instance_valid(e[0]):
		(e[0] as Node).queue_free()


func _confetti() -> bool:
	var pl: Node3D = book.player()
	var at: Vector3 = pl.global_position + Vector3(0.0, 1.6, 0.0)
	var fx: FxPool = book.fx_pool()
	if fx:
		fx.spawn("confetti", at, Vector3.UP, 1.0)
	bursts += 1
	book.sound("pop", at, 2.0, 1.1)
	for v: Variant in PrankReactions.near_peds(book, pl.global_position, CLAP_M, 12, true):
		(v as Pedestrian).react_emote("clap", pl.global_position, CLAP_S)
	return true


## Something needs step(): a peel, a running jet, a pouch in the air, somebody wet or itching.
func active() -> bool:
	return not peels.is_empty() or jet != "" or _pouch != null or not wet.is_empty() or not _itching.is_empty()


## Called by PrankWheel every frame while active(): the pouch flies, the rest runs at 10 Hz.
func step(dt: float) -> void:
	if not active():
		_acc = 0.0
		return
	if book == null or not is_instance_valid(book):
		return
	if not book.armed():
		_stop_jet()               # a hold, the pause: the jet stops, the peels lie still and trip nobody
		return
	if jet != "" and book.roam != null and bool(book.roam.get_meta(&"mayhem_off", false)):
		_stop_jet()               # the photo camera is up, or he stepped into his room
	if _pouch != null:
		_fly_pouch(dt)
	_acc += dt
	if _acc < TICK_S:
		return
	_acc = fmod(_acc, TICK_S)
	tick()


func tick() -> void:
	if jet != "":
		_jet_tick()
	if not wet.is_empty():
		_wet_tick()
	for k: int in range(_itching.size() - 1, -1, -1):
		var off: Officer = (_itching[k][0] as WeakRef).get_ref() as Officer
		if off == null or book.clock >= float(_itching[k][1]) or off.state != Officer.State.STUNNED:
			_itching.remove_at(k)
		else:
			off.sees_player = false      # he scratches: he has lost the player when he looks up again
	for i: int in range(peels.size() - 1, -1, -1):
		var e: Array = peels[i]
		if not is_instance_valid(e[0]) or book.clock >= float(e[1]):
			_remove_peel(i)
			continue
		if _check_peel(e[0]):
			_remove_peel(i)


## The first body within SLIP_M of the peel slips. true when the peel was used up.
func _check_peel(peel: Node3D) -> bool:
	var at: Vector3 = peel.global_position
	for v: Variant in book.peds():
		if not is_instance_valid(v) or not (v is Pedestrian):
			continue
		var ped: Pedestrian = v
		if ped.lod_far or ped.is_down() or not ped.is_inside_tree():
			continue
		var d: float = MischiefBook.flat(ped.global_position, at)
		if d > SLIP_M:
			continue
		ped.take_hit({"kind": "bonk", "from": at, "ko": PED_KO_S})
		_slipped("ped", at, ped)
		return true
	var w: WantedDirector = book.wanted()
	if w:
		for o: Variant in w.officers():
			if not is_instance_valid(o) or not (o is Officer):
				continue
			var off: Officer = o
			if MischiefBook.flat(off.global_position, at) <= SLIP_M:
				# private API of scripts/wanted/Officer.gd (stream world; tests/test_mischief.gd checks it is still there)
				off._stun(OFFICER_STUN_S, "knockdown")
				off.say("Á á á!", 1.5)
				_slipped("officer", at, off)
				return true
	var tr: RoamTraffic = book.traffic()
	if tr:
		for idx: int in tr.vehicles_near(at, SLIP_M):
			var c: RoamTraffic.Vehicle = tr.vehicles[idx]
			if c.kind == RoamTraffic.Kind.MOTO or c.kind == RoamTraffic.Kind.POLICE or c.kind == RoamTraffic.Kind.DAN_PHONG:   # w10-world2: the dân phòng scooter slips too
				tr.add_stop_zone(at, 1.5, SCOOTER_STOP_S)
				_slipped("vehicle", at, null)
				return true
	return false


func _slipped(what: String, at: Vector3, who: Node3D) -> void:
	slips[what] = int(slips[what]) + 1
	book.sound("slide", at, 0.0)
	book.slipped.emit(what, at, who)
	if who and what == "ped":
		book.later_for(who, 0.6, func(x: Node3D) -> void: book.say(x, "Ai ăn chuối vứt bậy vậy?!", 2.2))
	var w: WantedDirector = book.wanted()
	if w == null:
		return
	for o: Variant in w.officers():
		if is_instance_valid(o) and o is Node3D and MischiefBook.flat((o as Node3D).global_position, at) <= PrankReactions.SEEN_M:
			w.add_heat(1.0, at, "banana")
			return


func clear() -> void:
	for i: int in range(peels.size() - 1, -1, -1):
		_remove_peel(i)
	_stop_jet()
	_hide_prop()                             # the duster runs no jet (review S2)
	var left: Array = _undo
	_undo = []
	for e: Array in left:                    # the blown hats and stools, the laughing faces
		var n: Object = (e[0] as WeakRef).get_ref()
		if n != null:
			(e[1] as Callable).call(n)
	if is_instance_valid(_pouch):
		_pouch.queue_free()
	_pouch = null
	_itching.clear()
	for id: int in wet.keys():
		_dry(id)


# ---------------------------------------------------------------------------
# The bought toys
# ---------------------------------------------------------------------------
## The people a toy can reach: near-tier pedestrians and officers on their feet within r (flat), nearest first, that pass
## `inside` (offset flat vector, distance) and have no wall in between.
func _people(r: float, inside: Callable) -> Array[Node3D]:
	var pl: Node3D = book.player()
	var from: Vector3 = pl.global_position
	var found: Array = []
	var all: Array = book.peds()
	var w: WantedDirector = book.wanted()
	if w:
		all = all + w.officers()
	for v: Variant in all:
		if not is_instance_valid(v) or not (v is Node3D) or not (v as Node3D).is_inside_tree():
			continue
		var n: Node3D = v
		if absf(n.global_position.y - from.y) > 2.0 or (n is Pedestrian and (n as Pedestrian).lod_far) or bool(n.call("is_down")):
			continue
		var d := Vector3(n.global_position.x - from.x, 0.0, n.global_position.z - from.z)
		var l: float = d.length()
		if l <= r and bool(inside.call(d, l)) and _open_way(from, n):
			found.append([l, n])
	found.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var out: Array[Node3D] = []
	for f: Array in found:
		out.append(f[1])
	return out


## No wall between his chest and theirs (people in between do not stop water or wind).
func _open_way(from: Vector3, n: Node3D) -> bool:
	var h: Dictionary = _wall_ray(from + Vector3(0.0, 1.2, 0.0), n.global_position + Vector3(0.0, 1.2, 0.0))
	return h.is_empty()


func _wall_ray(a: Vector3, b: Vector3) -> Dictionary:
	if _ray == null:
		_ray = PhysicsRayQueryParameters3D.new()
		_ray.collide_with_areas = false
	_ray.from = a
	_ray.to = b
	var ex: Array[RID] = []
	var space: PhysicsDirectSpaceState3D = book.player().get_world_3d().direct_space_state
	for k: int in 4:                           # step over the people on the way
		_ray.exclude = ex
		var h: Dictionary = space.intersect_ray(_ray)
		if h.is_empty() or not (h["collider"] is CharacterBody3D):
			return h
		ex.append(h["rid"])
	return {}


## `undo` runs on n after `secs`, or at once in clear(): the book forgets its later_for list when a cut starts, and what a
## toy did must not outlast that (review S2). `undo` must not capture self (the list would keep the tools alive).
func _after(n: Object, secs: float, undo: Callable) -> void:
	for i: int in range(_undo.size() - 1, -1, -1):
		if (_undo[i][0] as WeakRef).get_ref() == null:
			_undo.remove_at(i)
	var e: Array = [weakref(n), undo]
	_undo.append(e)
	book.later_for(n, secs, func(x: Object) -> void:
		for i: int in _undo.size():
			if is_same(_undo[i], e):
				_undo.remove_at(i)
				undo.call(x)
				return)


func _heat(amount: float, cause: String) -> void:
	var w: WantedDirector = book.wanted()
	if w:
		w.add_heat(amount, book.player().global_position, cause)


## Speaks over a person: an officer has his own bubble, a pedestrian the book's.
## Two people side by side do not say the same thing at once (their bubbles would lie over each other).
func _shout(n: Node3D, text: String, secs: float) -> void:
	if text == _said and book.clock - _said_t < 1.2 and _said_at.distance_to(n.global_position) < 1.2:
		return
	_said = text
	_said_t = book.clock
	_said_at = n.global_position
	if n is Officer:
		(n as Officer).say(text, secs)
	else:
		book.say(n, text, secs)


## A pedestrian stands still for `secs` playing `clip` (laughing, scratching), then goes on; an officer is stunned.
func _hold(n: Node3D, clip: String, secs: float, expr: String) -> void:
	var at: Vector3 = book.player().global_position
	if n is Officer:
		(n as Officer)._stun(secs, clip)   # private API of scripts/wanted/Officer.gd, as for the peel
	else:
		var ped: Pedestrian = n
		ped.end_react()
		if not ped.can_react_emote():
			ped.state = Pedestrian.State.WALK      # fleeing, dancing...: this comes first
		ped.react_emote("look", at, secs)
		CharacterBuilder.play(ped.model, clip, secs)
	var model: Node3D = n.get("model")
	CharacterBuilder.set_expression(model, expr)
	_after(model, secs, func(m: Node3D) -> void: CharacterBuilder.set_expression(m, "open"))


# --- the jets (water, wind)
func _start_jet(id: String, secs: float) -> bool:
	_jet_until = book.clock + secs
	_burst_stools = 0
	var pl: Node3D = book.player()
	CharacterBuilder.play(pl.get("model"), "spray", secs)
	if jet == id:
		return true
	_stop_jet()
	jet = id
	_acc = TICK_S                             # the first tick at once
	_show_prop(id)
	if _loop == null or not is_instance_valid(_loop):
		_loop = AudioStreamPlayer3D.new()
		_loop.name = "ToyLoop"
		_loop.bus = WeaponAudio.bus()
		_loop.unit_size = 6.0
		_loop.max_distance = 50.0
		book.add_child(_loop)
	_loop.stream = _toy_stream(id)
	_loop.volume_db = -9.0 if id == "toy.water" else -5.0
	_loop.global_position = pl.global_position + Vector3(0.0, 1.2, 0.0)
	_loop.play()
	return true


func _stop_jet() -> void:
	if jet == "":
		return
	jet = ""
	if is_instance_valid(_loop):
		_loop.stop()
	_hide_prop()
	var pl: Node3D = book.player() if book != null and is_instance_valid(book) else null
	if pl != null and pl.get("model") is Node3D:
		CharacterBuilder.stop_clip(pl.get("model"))


func _jet_tick() -> void:
	var pl: Node3D = book.player()
	if pl == null or not pl.visible or book.clock >= _jet_until:
		_stop_jet()
		return
	var dir: Vector3 = EmoteEffects.facing(pl)
	var nozzle: Vector3 = pl.global_position + Vector3(0.0, 1.22, 0.0) + dir * 0.75
	if is_instance_valid(_loop):
		_loop.global_position = nozzle
	var fx: FxPool = book.fx_pool()
	if jet == "toy.water":
		if fx:
			fx.spawn("water", nozzle, dir + Vector3(0.0, 0.1, 0.0), 1.0)
		for n: Node3D in _people(WATER_M, func(d: Vector3, l: float) -> bool:
				var along: float = d.dot(dir)
				return along > 0.0 and l * l - along * along <= pow(0.4 + 0.06 * along, 2.0)):
			_soak(n)
		return
	if fx and int(round((_jet_until - book.clock) / TICK_S)) % 2 == 0:
		fx.spawn("leaves", nozzle, dir + Vector3(0.0, 0.08, 0.0), 1.0)
	var hit: Array[Node3D] = _people(BLOW_M, func(d: Vector3, l: float) -> bool: return d.dot(dir) >= BLOW_COS * l or l < 0.8)
	for n2: Node3D in hit:
		var k: float = 1.0 - 0.5 * MischiefBook.flat(n2.global_position, pl.global_position) / BLOW_M
		n2.call("take_hit", {"kind": "sonic", "from": pl.global_position, "dir": dir, "power": BLOW_POWER * k, "dance": false})
		_blow_hat(n2, dir)
	if not hit.is_empty():
		_heat_s += TICK_S
		if _heat_s >= 3.0 - 0.001:
			_heat_s = 0.0
			_heat(1.0, "blower")
	if _burst_stools < STOOL_CAP:
		_blow_stools(pl.global_position, dir)


func _soak(n: Node3D) -> void:
	var id: int = n.get_instance_id()
	var again: bool = wet.has(id)
	wet[id] = [weakref(n), book.clock + WET_S]
	if again:
		return
	soaked += 1
	if n is Pedestrian:
		var ped: Pedestrian = n
		ped.react_emote("shout", book.player().global_position, 1.0)
		ped.walk_speed *= WET_SLOW
	_shout(n, T_WET, 1.8)
	var fx: FxPool = book.fx_pool()
	if fx:
		fx.spawn("splash", n.global_position + Vector3(0.0, 1.0, 0.0), Vector3.UP, 0.35)
	book.sound("splash", n.global_position, -10.0, 1.5)
	_heat_n += 1
	if _heat_n >= 3:
		_heat_n = 0
		_heat(1.0, "water")


func _wet_tick() -> void:
	for id: int in wet.keys():
		var n: Object = (wet[id][0] as WeakRef).get_ref()
		if n == null or book.clock >= float(wet[id][1]):
			_dry(id)
		elif n is Officer:
			var off: Officer = n
			if off.state == Officer.State.CHASE or off.state == Officer.State.SEARCH:
				# held back by the lost share of his pace (_push_v fades by PUSH_DECEL within the tick)
				var v := Vector3(off.velocity.x, 0.0, off.velocity.z)
				if v.length_squared() > 1.0:
					off._push_v = -v.normalized() * (float(Officer.SPEEDS[off.role]) * (1.0 - WET_SLOW) + Officer.PUSH_DECEL * TICK_S * 0.5)


func _dry(id: int) -> void:
	var n: Object = (wet[id][0] as WeakRef).get_ref()
	wet.erase(id)
	if n is Pedestrian and not (n as Pedestrian).identity.is_empty():
		var ped: Pedestrian = n
		ped.walk_speed = Pedestrian.speed_for(String(ped.identity.get("profile", "walk")), int(ped.identity.get("wseed", 0)))


## Takes the hat off a head: a copy tumbles away and lies on the ground a while; the wearer (a pooled model) gets his back
## after HAT_BACK_S.
func _blow_hat(n: Node3D, dir: Vector3) -> void:
	var model: Variant = n.get("model")
	if not (model is Node3D) or not (model as Node3D).has_meta("rig"):
		return
	var head: Variant = ((model as Node3D).get_meta("rig") as Dictionary).get("head")
	if not (head is Node3D):
		return
	var fly: Node3D = CharacterBuilder.hat_off(head)
	if fly == null:
		return
	blown += 1
	fly.name = "BlownHat"
	var t: Transform3D = (head as Node3D).global_transform * fly.transform
	_send_flying(fly, t, t.origin + dir * 4.5 + Vector3(0.0, n.global_position.y - t.origin.y - 0.1, 0.0), 1.3)
	_shout(n, T_BLOW, 1.8)
	_after(head, HAT_BACK_S, CharacterBuilder.hat_on)


## The street's plastic stools within the cone: a stool of the same kind goes tumbling (one place once per 20 s).
func _blow_stools(at: Vector3, dir: Vector3) -> void:
	if int(round((_jet_until - book.clock) / TICK_S)) % 5 != 0:
		return
	for s: Dictionary in StreetLayer.finisher_spots(Vector2(at.x, at.z), BLOW_M):
		if String(s["kind"]) != "stools" or _burst_stools >= STOOL_CAP:
			continue
		var o: Vector3 = (s["xform"] as Transform3D).origin
		var d := Vector3(o.x - at.x, 0.0, o.z - at.z)
		var key := Vector2i(int(o.x * 2.0), int(o.z * 2.0))
		if d.dot(dir) < BLOW_COS * d.length() or book.clock < float(_stool_t.get(key, -INF)):
			continue
		_stool_t[key] = book.clock + 20.0
		_burst_stools += 1
		stools += 1
		_send_flying(stool_prop(stools), Transform3D(Basis(), o + dir * 0.4), o + dir * 4.0, 1.0)
	if _stool_t.size() > 64:
		_stool_t.clear()


static func stool_prop(i: int) -> Node3D:
	var n := Node3D.new()
	n.name = "BlownStool"
	var col: Color = [Color("#D8392F"), Color("#2F6FD8"), Color("#2FA45A")][i % 3]
	var m: Material = CharacterBuilder._mat("toy_stool_%d" % (i % 3), col, 0.6)
	CharacterBuilder._box(n, Vector3(0.0, 0.27, 0.0), Vector3(0.28, 0.03, 0.28), m)
	for c: Vector2 in [Vector2(-0.11, -0.11), Vector2(0.11, -0.11), Vector2(-0.11, 0.11), Vector2(0.11, 0.11)]:
		CharacterBuilder._box(n, Vector3(c.x, 0.13, c.y), Vector3(0.04, 0.26, 0.04), m)
	return n


## Throws a loose prop from its place in an arc to `to`, turning, then leaves it there for a few seconds.
func _send_flying(prop: Node3D, from: Transform3D, to: Vector3, h: float) -> void:
	book.add_child(prop)
	_after(prop, 7.0, func(p: Node) -> void: p.queue_free())
	prop.global_transform = from
	var tw: Tween = prop.create_tween()
	var a: Vector3 = from.origin
	var b0: Basis = from.basis
	tw.tween_method(func(k: float) -> void:
		prop.global_position = a.lerp(to, k) + Vector3(0.0, 4.0 * h * k * (1.0 - k), 0.0)
		prop.basis = b0.rotated(Vector3(0.6, 0.3, 0.74).normalized(), k * TAU), 0.0, 1.0, 0.9)


# --- the feather duster
func _duster() -> bool:
	var pl: Node3D = book.player()
	var dir: Vector3 = EmoteEffects.facing(pl)
	CharacterBuilder.play(pl.get("model"), "chop", 0.45)
	_show_prop("toy.duster", 0.6)
	var fx: FxPool = book.fx_pool()
	if fx:
		fx.spawn("feathers", pl.global_position + Vector3(0.0, 1.2, 0.0) + dir * 0.9, dir + Vector3.UP, 1.0)
	book.sound("throw", pl.global_position, -6.0, 1.6)
	var near: Array[Node3D] = _people(DUST_M, func(d: Vector3, l: float) -> bool: return d.dot(dir) >= DUST_COS * l)
	if not near.is_empty():
		tickled += 1
		_hold(near[0], "laugh", LAUGH_S, "happy")
		_shout(near[0], T_LAUGH, 2.4)
		_heat(0.5, "duster")
	return true


# --- the itch powder
func _throw_itch() -> bool:
	if _pouch != null:
		return false
	var pl: Node3D = book.player()
	var dir: Vector3 = EmoteEffects.facing(pl)
	_pouch_from = pl.global_position + Vector3(0.0, 1.5, 0.0) + dir * 0.4
	_pouch_to = pl.global_position + dir * ITCH_M
	var wall: Dictionary = _wall_ray(_pouch_from, _pouch_to + Vector3(0.0, 1.0, 0.0))
	if not wall.is_empty():
		var hit: Vector3 = (wall["position"] as Vector3) - dir * 0.3
		_pouch_to = Vector3(hit.x, pl.global_position.y, hit.z)
	var floor_hit: Dictionary = _wall_ray(_pouch_to + Vector3(0.0, 1.5, 0.0), _pouch_to - Vector3(0.0, 3.0, 0.0))
	if not floor_hit.is_empty():
		_pouch_to = floor_hit["position"]
	_pouch_t = 0.0
	_pouch = Node3D.new()
	_pouch.name = "ItchPouch"
	CharacterBuilder._sphere(_pouch, Vector3.ZERO, 0.1, CharacterBuilder._mat("toy_pouch", Color("#E8B45A"), 0.9), Vector3(1.0, 0.85, 1.0))
	CharacterBuilder._cyl(_pouch, Vector3(0.0, 0.09, 0.0), 0.05, 0.02, 0.07, CharacterBuilder._mat("toy_pouch", Color("#E8B45A"), 0.9))
	CharacterBuilder._cyl(_pouch, Vector3(0.0, 0.07, 0.0), 0.034, 0.034, 0.02, CharacterBuilder._mat("toy_string", Color("#B3322B"), 0.9))
	book.add_child(_pouch)
	_pouch.global_position = _pouch_from
	CharacterBuilder.play(pl.get("model"), "punch", 0.5)
	book.sound("throw", _pouch_from, -4.0, 0.9)
	return true


func _fly_pouch(dt: float) -> void:
	_pouch_t += dt
	var k: float = minf(_pouch_t / ITCH_FLY_S, 1.0)
	_pouch.global_position = _pouch_from.lerp(_pouch_to, k) + Vector3(0.0, 4.0 * 1.1 * k * (1.0 - k), 0.0)
	_pouch.rotation.x += dt * 9.0
	if k >= 1.0:
		_pouch.queue_free()
		_pouch = null
		burst_itch(_pouch_to)


## The pouch bursts at `at`: everybody within ITCH_R scratches (tests call it). Returns how many.
func burst_itch(at: Vector3) -> int:
	var fx: FxPool = book.fx_pool()
	if fx:
		fx.spawn("itch", at + Vector3(0.0, 0.5, 0.0), Vector3.UP, 1.2)
	book.sound("pop", at, -2.0, 0.8)
	var all: Array = PrankReactions.near_peds(book, at, ITCH_R, 20, false)
	var w: WantedDirector = book.wanted()
	if w:
		all = all + w.officers()
	var n: int = 0
	for v: Variant in all:
		if not is_instance_valid(v) or not (v is Node3D) or MischiefBook.flat((v as Node3D).global_position, at) > ITCH_R \
				or absf((v as Node3D).global_position.y - at.y) > 2.0 or bool((v as Node3D).call("is_down")):
			continue
		var who: Node3D = v
		_hold(who, "scratch", ITCH_S, "surprised")
		if n < 2:
			_shout(who, T_ITCH, 2.4)
		if who is Officer:
			(who as Officer).sees_player = false
			_itching.append([weakref(who), book.clock + ITCH_S])
		n += 1
	itched += n
	if n > 0:
		_heat(2.0, "itch")
	return n


# --- the toy in his hands
func _show_prop(id: String, secs: float = 0.0) -> void:
	_hide_prop()
	var model: Variant = book.player().get("model")
	if not (model is Node3D):
		return
	_prop = toy_prop(id)
	(model as Node3D).add_child(_prop)
	_prop.position = Vector3(0.05, 1.18, -0.5) if id != "toy.duster" else Vector3(0.18, 1.2, -0.45)
	var w: WeaponDirector = book.weapons()
	if w:
		w.set_held_hidden("toy", true)
	if secs > 0.0:
		book.later_for(_prop, secs, func(p: Node3D) -> void:
			if p == _prop:
				_hide_prop())


func _hide_prop() -> void:
	if is_instance_valid(_prop):
		_prop.queue_free()
	_prop = null
	var w: WeaponDirector = book.weapons() if book != null and is_instance_valid(book) else null
	if w:
		w.set_held_hidden("toy", false)


## A toy as a hand prop, nose along -Z.
static func toy_prop(id: String) -> Node3D:
	var n := Node3D.new()
	n.name = "ToyProp"
	var orange: Material = CharacterBuilder._mat("toy_orange", Color("#F28C28"), 0.4)
	var dark: Material = CharacterBuilder._mat("toy_dark", Color("#23232B"), 0.6)
	match id:
		"toy.water":
			CharacterBuilder._box(n, Vector3.ZERO, Vector3(0.07, 0.1, 0.34), CharacterBuilder._mat("toy_green", Color("#5BD14A"), 0.35))
			CharacterBuilder._cyl(n, Vector3(0.0, 0.0, -0.23), 0.02, 0.028, 0.14, orange, Vector3(PI * 0.5, 0.0, 0.0))
			CharacterBuilder._cyl(n, Vector3(0.0, 0.11, 0.05), 0.055, 0.055, 0.18, CharacterBuilder._mat("toy_tank", Color("#48B8F0"), 0.15), Vector3(PI * 0.5, 0.0, 0.0))
			CharacterBuilder._box(n, Vector3(0.0, -0.1, 0.1), Vector3(0.045, 0.13, 0.06), orange)
		"toy.duster":
			CharacterBuilder._cyl(n, Vector3(0.0, -0.02, 0.1), 0.013, 0.013, 0.36, CharacterBuilder._mat("toy_wood", Color("#8A5A32"), 0.8), Vector3(PI * 0.5, 0.0, 0.0))
			for i: int in 4:
				CharacterBuilder._sphere(n, Vector3(0.0, -0.02, -0.12 - 0.09 * float(i)), 0.075 - 0.008 * float(i),
					CharacterBuilder._mat("toy_feather_%d" % (i % 2), Color("#C8502B") if i % 2 == 0 else Color("#5A2E1C"), 1.0))
		_:
			CharacterBuilder._box(n, Vector3(0.0, 0.0, 0.12), Vector3(0.2, 0.22, 0.24), orange)
			CharacterBuilder._cyl(n, Vector3(0.0, 0.0, -0.18), 0.055, 0.075, 0.42, dark, Vector3(PI * 0.5, 0.0, 0.0))
			CharacterBuilder._box(n, Vector3(0.0, 0.15, 0.1), Vector3(0.04, 0.05, 0.2), dark)
	return n


## The looping sounds of the jets, made in code (sound effects only): the hiss of water, the drone of the blower.
static func _toy_stream(id: String) -> AudioStreamWAV:
	if _streams.has(id):
		return _streams[id]
	var rate: int = 22050
	var n: int = rate                          # one second
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var data := PackedByteArray()
	data.resize(n * 2)
	var low: float = 0.0
	for i: int in n:
		var t: float = float(i) / float(rate)
		var white: float = rng.randf_range(-1.0, 1.0)
		var v: float
		if id == "toy.water":
			low = lerpf(low, white, 0.55)
			v = (white - low) * 0.5 * (0.8 + 0.2 * sin(TAU * 9.0 * t))
		else:
			low = lerpf(low, white, 0.12)
			v = low * 0.7 + 0.16 * (2.0 * fposmod(t * 96.0, 1.0) - 1.0) + 0.1 * sin(TAU * 192.0 * t)
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 26000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = n
	_streams[id] = w
	return w


## Shots: owns the tool (the shot tool's throwaway profile), puts the two nearest walkers and a guard in front of him and
## uses it.
func shot(id: String, dist: float = 3.0) -> bool:
	Progress.unlock(id, true)
	var pl: Node3D = book.player()
	var dir: Vector3 = EmoteEffects.facing(pl)
	var side := Vector3(-dir.z, 0.0, dir.x)
	var k: int = 0
	for ped: Pedestrian in PrankReactions.near_peds(book, pl.global_position, 60.0, 2, false):
		ped.global_position = pl.global_position + dir * (dist + 0.5 * float(k)) + side * (0.45 - 0.9 * float(k))
		k += 1
	var w: WantedDirector = book.wanted()
	if w and w.officers().is_empty():
		var off: Officer = w.spawn_officer("guard", pl.global_position + dir * (dist + 1.2))
		if off:
			k += 1
	print("  toy %s: %d in front" % [id, k])
	return use(id)


# --- the stall
## The rows of "Sạp Đồ Chơi Ba Trợn" (ShopUI): the tools with a price.
static func shop_rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for t: Dictionary in TOOLS:
		if not t.has("price"):
			continue
		var id: String = t["id"]
		var have: bool = Progress.has(id)
		var p: String = ShopData.money(int(t["price"]))
		var acts: Array = []
		if not have:
			acts.append({"key": "enter", "label": Outfits.T_BUY, "done": "Của bạn rồi! Giữ [%s] để chọn, chạm để dùng." % PrankWheel.key_label(),
				"fn": func() -> String: return PrankTools.buy(id)})
		out.append({"title": t["name"], "right": Outfits.T_OWNED if have else p, "desc": t["desc"],
			"price": Outfits.T_OWNED if have else ShopUI.T_PRICE % p, "dim": false, "actions": acts, "id": id})
	return out


static func buy(id: String) -> String:
	var t: Dictionary = tool(id)
	if not t.has("price") or Progress.has(id):
		return Outfits.T_OWNED
	return ShopUI.buy_once(id, int(t["price"]), T_REASON)


# ---------------------------------------------------------------------------
# Icons (code-drawn, same format as WeaponIcons / EmoteIcons: polygons in [-1, 1]², y down)
# ---------------------------------------------------------------------------
static func shapes(icon: int) -> Array:
	var s: Array = []
	match icon:
		0:   # a banana peel: three flaps around a little stub
			s.append({"pts": PackedVector2Array([Vector2(-0.12, -0.55), Vector2(0.12, -0.55), Vector2(0.1, -0.25), Vector2(-0.1, -0.25)]), "dark": true})
			s.append({"pts": PackedVector2Array([Vector2(-0.18, -0.3), Vector2(0.18, -0.3), Vector2(0.2, 0.1), Vector2(-0.2, 0.1)]), "dark": false})
			s.append({"pts": PackedVector2Array([Vector2(-0.2, 0.0), Vector2(-0.05, 0.1), Vector2(-0.6, 0.8), Vector2(-0.82, 0.62)]), "dark": false})
			s.append({"pts": PackedVector2Array([Vector2(0.2, 0.0), Vector2(0.82, 0.62), Vector2(0.6, 0.8), Vector2(0.05, 0.1)]), "dark": false})
			s.append({"pts": PackedVector2Array([Vector2(-0.1, 0.05), Vector2(0.1, 0.05), Vector2(0.1, 0.9), Vector2(-0.1, 0.9)]), "dark": false})
		1:   # a party popper: a cone and paper bits flying out
			s.append({"pts": PackedVector2Array([Vector2(-0.75, 0.8), Vector2(-0.1, -0.1), Vector2(0.2, 0.2)]), "dark": false})
			for q: Vector2 in [Vector2(0.15, -0.55), Vector2(0.55, -0.35), Vector2(0.6, 0.1), Vector2(-0.2, -0.75), Vector2(0.75, -0.75)]:
				s.append({"pts": PackedVector2Array([q + Vector2(-0.08, -0.05), q + Vector2(0.08, -0.08), q + Vector2(0.08, 0.05), q + Vector2(-0.08, 0.08)]), "dark": false})
		2:   # a water gun and two drops
			s.append({"pts": PackedVector2Array([Vector2(-0.75, -0.3), Vector2(0.35, -0.3), Vector2(0.35, 0.05), Vector2(-0.75, 0.05)]), "dark": false})
			s.append({"pts": PackedVector2Array([Vector2(-0.6, 0.05), Vector2(-0.25, 0.05), Vector2(-0.35, 0.65), Vector2(-0.7, 0.65)]), "dark": false})
			s.append({"pts": PackedVector2Array([Vector2(-0.45, -0.65), Vector2(0.1, -0.65), Vector2(0.1, -0.36), Vector2(-0.45, -0.36)]), "dark": false})
			s.append({"pts": PackedVector2Array([Vector2(0.35, -0.22), Vector2(0.55, -0.22), Vector2(0.55, -0.05), Vector2(0.35, -0.05)]), "dark": false})
			for q2: Vector2 in [Vector2(0.75, -0.15), Vector2(0.88, 0.2)]:
				s.append({"pts": PackedVector2Array([q2 + Vector2(0.0, -0.12), q2 + Vector2(0.09, 0.05), q2 + Vector2(0.0, 0.12), q2 + Vector2(-0.09, 0.05)]), "dark": false})
		3:   # a feather duster
			s.append({"pts": PackedVector2Array([Vector2(-0.85, 0.72), Vector2(-0.72, 0.85), Vector2(-0.02, 0.15), Vector2(-0.15, 0.02)]), "dark": false})
			s.append({"pts": PackedVector2Array([Vector2(-0.2, -0.05), Vector2(-0.1, -0.45), Vector2(0.15, -0.4), Vector2(0.25, -0.8), Vector2(0.5, -0.6),
				Vector2(0.85, -0.85), Vector2(0.6, -0.5), Vector2(0.8, -0.25), Vector2(0.4, -0.15), Vector2(0.45, 0.1), Vector2(0.05, 0.2)]), "dark": false})
		4:   # a tied pouch with powder dots
			s.append({"pts": PackedVector2Array([Vector2(-0.25, -0.35), Vector2(0.25, -0.35), Vector2(0.62, 0.25), Vector2(0.45, 0.75), Vector2(-0.45, 0.75), Vector2(-0.62, 0.25)]), "dark": false})
			s.append({"pts": PackedVector2Array([Vector2(-0.22, -0.42), Vector2(-0.38, -0.8), Vector2(0.0, -0.62), Vector2(0.38, -0.8), Vector2(0.22, -0.42)]), "dark": false})
			for q3: Vector2 in [Vector2(-0.2, 0.2), Vector2(0.18, 0.1), Vector2(0.0, 0.48)]:
				s.append({"pts": PackedVector2Array([q3 + Vector2(-0.08, -0.08), q3 + Vector2(0.08, -0.08), q3 + Vector2(0.08, 0.08), q3 + Vector2(-0.08, 0.08)]), "dark": true})
		5:   # a leaf blower and its wind
			s.append({"pts": PackedVector2Array([Vector2(-0.85, -0.25), Vector2(-0.35, -0.35), Vector2(-0.35, 0.35), Vector2(-0.85, 0.35)]), "dark": false})
			s.append({"pts": PackedVector2Array([Vector2(-0.35, -0.12), Vector2(0.3, -0.05), Vector2(0.3, 0.15), Vector2(-0.35, 0.22)]), "dark": false})
			s.append({"pts": PackedVector2Array([Vector2(-0.75, -0.55), Vector2(-0.35, -0.55), Vector2(-0.35, -0.42), Vector2(-0.75, -0.42)]), "dark": false})
			for y: float in [-0.3, 0.05, 0.4]:
				s.append({"pts": PackedVector2Array([Vector2(0.45, y - 0.04), Vector2(0.9, y * 1.35 - 0.04), Vector2(0.9, y * 1.35 + 0.05), Vector2(0.45, y + 0.05)]), "dark": false})
		_:
			s.append({"pts": _ring(0.45), "dark": false})
			s.append({"pts": _ring(0.3), "dark": true})
	return s


static func _ring(r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in 16:
		var a: float = TAU * float(i) / 16.0
		out.append(Vector2(cos(a), sin(a)) * r)
	return out


static func draw(ci: CanvasItem, icon: int, center: Vector2, size: float, col: Color, dark: Color) -> void:
	var k: float = size * 0.5
	for sh: Dictionary in shapes(icon):
		var src: PackedVector2Array = sh["pts"]
		var pts := PackedVector2Array()
		pts.resize(src.size())
		for i: int in src.size():
			pts[i] = center + src[i] * k
		ci.draw_colored_polygon(pts, dark if bool(sh["dark"]) else col)
