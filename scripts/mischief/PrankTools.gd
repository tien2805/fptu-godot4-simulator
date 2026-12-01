# File: res://scripts/mischief/PrankTools.gd
# The prank tools of Wave 8 ("Đồ nghịch", spec 9.4), used through PrankWheel ([G]):
#   Vỏ chuối (toy.banana, the first prank done): drops a peel at the feet (CineFX banana prop), at most PEEL_MAX, each
#     lives PEEL_S. Checked at 10 Hz (only while a peel lies) against near-tier bodies: the first
#     pedestrian within SLIP_M falls for 2 s (take_hit "bonk", ko 2), an officer is stunned 3 s (Officer._stun), a scooter
#     stops for 2 s (RoamTraffic.add_stop_zone). The peel is used up; a slide whistle; 1 heat when an officer is within
#     MischiefBook.SEEN_M. Cooldown 2 s.
#   Pháo giấy (toy.confetti, four pranks done): a confetti burst (FxPool "confetti") over the player; pedestrians within
#     CLAP_M clap (react_emote "clap"). No heat. Cooldown 6 s.
# Nobody is hurt: people who fall get up. Never in a mission (PrankWheel's blocked check). One instance per PrankWheel;
# time is the book's clock (game seconds).
class_name PrankTools
extends RefCounted

const TOOLS: Array[Dictionary] = [
	{"id": "toy.banana", "name": "Vỏ chuối", "icon": 0, "how": "Làm 1 trò để có", "cooldown": 2.0},
	{"id": "toy.confetti", "name": "Pháo giấy", "icon": 1, "how": "Làm 4 trò để có", "cooldown": 6.0},
]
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


## Called every frame by PrankWheel; the peels are checked at 10 Hz and only while one lies.
func step(dt: float) -> void:
	if peels.is_empty():
		_acc = 0.0
		return
	if book == null or not is_instance_valid(book) or not book.armed():
		return                    # a hold, the pause: the peels lie still and trip nobody
	_acc += dt
	if _acc < TICK_S:
		return
	_acc = fmod(_acc, TICK_S)
	tick()


func tick() -> void:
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
