# File: res://scripts/mischief/StreetDetectors.gd
# The street page of the notebook (Wave 10 stream mischief2, spec 2026-11-17-waves-8-9-master-design.md 9.3, "Trang
# đường phố", 850 CV). Detectors in the PrankDetectors pattern (arm / tick at the book's 2 Hz / signals, fire = tick_off),
# each with its own reaction (react(ctx), called by PrankReactions.play):
#   VoChuoi    three people slip on the player's peels (MischiefBook.slipped, from PrankTools), at least one an Officer
#   KetXe      six or more RoamTraffic vehicles stopped in a queue within 40 m, one of them held by the player or his bike,
#              for 10 s
#   SauRieng   one stink cloud (WeaponDirector.mayhem "durian", its 6 s) holding five or more stopped vehicles at once
#   AnVa       the emote "Nằm ăn vạ" within 6 m in front of a vehicle under 15 km/h, with five bystanders filming
#              (Pedestrian react "film", which EmoteEffects.gather starts)
#   SatNut10   PlayerBike.near_miss with a chain of 10 (free roam only: the book exists there)
#   Domino, CuopChoi, DuaXeBuyt (DominoRows, the sweeping aunty, the race bus): further down.
# Reads RoamTraffic's public fields only (vehicles, vehicles_near, Vehicle.speed / blocked_by / dir / pos / body / kind).
class_name StreetDetectors
extends RefCounted

const KMH: float = 1.0 / 3.6


static func make(kind: String) -> PrankDetectors.Detector:
	match kind:
		"VoChuoi":
			return VoChuoi.new()
		"KetXe":
			return KetXe.new()
		"SauRieng":
			return SauRieng.new()
		"AnVa":
			return AnVa.new()
		"SatNut10":
			return SatNut10.new()
	return null


## The body of vehicle idx (null when it has none: a test's bare Vehicle).
static func vehicle_node(book: MischiefBook, idx: int) -> Node3D:
	var tr: RoamTraffic = book.traffic()
	if tr == null or idx < 0 or idx >= tr.vehicles.size():
		return null
	var b: Variant = (tr.vehicles[idx] as RoamTraffic.Vehicle).body
	return b as Node3D if is_instance_valid(b) and (b as Node3D).is_inside_tree() else null


## Where vehicle idx stands (its body, else its lane position at the player's height).
static func vehicle_pos(book: MischiefBook, idx: int) -> Vector3:
	var n: Node3D = vehicle_node(book, idx)
	if n:
		return n.global_position
	var c: RoamTraffic.Vehicle = book.traffic().vehicles[idx]
	return Vector3(c.pos.x, book.ppos().y, c.pos.y)


## The nearest of `ids` to p, -1 for none.
static func nearest(book: MischiefBook, ids: Array, p: Vector3) -> int:
	var best: int = -1
	var bd: float = INF
	for v: Variant in ids:
		var d: float = MischiefBook.flat(vehicle_pos(book, int(v)), p)
		if d < bd:
			bd = d
			best = int(v)
	return best


## A line over vehicle idx (its rider).
static func say_at_vehicle(book: MischiefBook, idx: int, text: String, secs: float = 2.6) -> void:
	if idx < 0:
		return
	var n: Node3D = vehicle_node(book, idx)
	if n:
		book.say(n, text, secs)
	else:
		book.say(vehicle_pos(book, idx) + Vector3(0.0, 2.2, 0.0), text, secs)


## "Trượt vỏ chuối": three people slip on the player's banana peels, at least one of them an Officer (signal-driven).
class VoChuoi extends PrankDetectors.Detector:
	const NEED: int = 3
	var people: int = 0
	var officers: int = 0

	func arm(b: MischiefBook) -> void:
		super.arm(b)
		listen(b, &"slipped", _on_slip)

	func _on_slip(what: String, at: Vector3, who: Node3D) -> void:
		if done() or not (what in ["ped", "officer"]):
			return
		people += 1
		if what == "officer":
			officers += 1
		if people >= NEED and officers >= 1:
			fire({"at": at, "who": who})

	## The slide whistle; the last victim sits up and asks who left the peel.
	func react(ctx: Dictionary) -> void:
		var at: Vector3 = ctx.get("at", book.ppos())
		book.sound("slide", at, 3.0, 0.8)
		var who: Variant = ctx.get("who")
		if is_instance_valid(who) and who is Node3D:
			book.later_for(who, 1.4, func(x: Node3D) -> void: book.say(x, "Ai ăn chuối vứt bậy vậy?!", 3.0))
		else:
			book.say(at + Vector3(0.0, 1.8, 0.0), "Ai ăn chuối vứt bậy vậy?!", 3.0)


## "Kẹt xe là tại tao": NEED or more vehicles stopped within R m in a queue (each one held by the player or his bike, or
## by the car in front), at least one held by the player himself, for HOLD_S s in a row. 2 Hz.
class KetXe extends PrankDetectors.Detector:
	const NEED: int = 6
	const R: float = 40.0
	const HOLD_S: float = 10.0
	const STOP_V: float = 0.6
	var held: float = 0.0

	func arm(b: MischiefBook) -> void:
		super.arm(b)
		ticks = true

	## The vehicles of the queue now ([] when the player holds nobody).
	func queue() -> Array[int]:
		var out: Array[int] = []
		var tr: RoamTraffic = book.traffic()
		if tr == null:
			return out
		var by_me: bool = false
		for idx: int in tr.vehicles_near(book.ppos(), R):
			var c: RoamTraffic.Vehicle = tr.vehicles[idx]
			if c.speed > STOP_V or c.halted or c.wreck_t >= 0.0:
				continue
			if c.blocked_by == "player" or c.blocked_by == "bike":
				by_me = true
				out.append(idx)
			elif c.blocked_by == "car":
				out.append(idx)
		if not by_me:
			out.clear()
		return out

	func tick() -> void:
		if done():
			return
		var q: Array[int] = queue()
		held = held + MischiefBook.TICK_S if q.size() >= NEED else 0.0
		if held >= HOLD_S and fire({"queue": q}):
			held = 0.0

	## A chorus of horns, "Tránh ra coi!" from the front; the last rider gets off to argue, then gets back on.
	func react(ctx: Dictionary) -> void:
		var p: Vector3 = book.ppos()
		var q: Array = ctx.get("queue", [])
		for k: int in mini(q.size(), 6):
			var at: Vector3 = StreetDetectors.vehicle_pos(book, int(q[k]))
			book.later(0.15 * float(k), func() -> void: book.sound("horn", at, -2.0, 0.9 + 0.05 * float(k)))
		StreetDetectors.say_at_vehicle(book, StreetDetectors.nearest(book, q, p), "Tránh ra coi!", 2.6)
		var far: int = -1
		var fd: float = -1.0
		for v: Variant in q:
			var d: float = MischiefBook.flat(StreetDetectors.vehicle_pos(book, int(v)), p)
			if d > fd:
				fd = d
				far = int(v)
		if far < 0:
			return
		var vp: Vector3 = StreetDetectors.vehicle_pos(book, far)
		var side: Vector3 = Vector3(p.x - vp.x, 0.0, p.z - vp.z).normalized().cross(Vector3.UP)
		var start: Vector3 = Vector3(vp.x, p.y, vp.z) + side * 1.2
		var rider: Node3D = book.spawn_actor("rider", start, p, 12.0)
		var stop: Vector3 = start + Vector3(p.x - start.x, 0.0, p.z - start.z).limit_length(maxf(fd - 2.5, 0.5))
		book.later_for(rider, 0.8, func(x: Node3D) -> void:
			book.walk_to(x, stop, 2.4, func() -> void:
				if is_instance_valid(x):
					book.face(x, book.ppos())
					book.play_clip(x, "wave", 2.0)
					book.say(x, "Đứng giữa đường làm gì vậy?!", 2.8)
					book.later_for(x, 3.0, func(y: Node3D) -> void: book.walk_to(y, start, 2.4))))


## "Sầu riêng giờ tan tầm": one stink cloud (WeaponDirector.mayhem with cause "durian" at the burst, CLOUD_S s) holding
## NEED or more vehicles stopped inside it at the same tick. 2 Hz while a cloud lives.
class SauRieng extends PrankDetectors.Detector:
	const NEED: int = 5
	const CLOUD_S: float = 6.2
	const STOP_V: float = 0.6
	var clouds: Array = []            # [Vector3 at, clock time it is gone]

	func arm(b: MischiefBook) -> void:
		super.arm(b)
		ticks = true
		listen(b.weapons(), &"mayhem", _on_mayhem)

	func _on_mayhem(_heat: float, at: Vector3, cause: String) -> void:
		if cause == "durian" and not done():
			clouds.append([at, book.clock + CLOUD_S])

	func radius() -> float:
		return float(WeaponData.SLOTS[WeaponData.Slot.DURIAN]["cloud_r"])

	func tick() -> void:
		if clouds.is_empty():
			return
		var tr: RoamTraffic = book.traffic()
		for i: int in range(clouds.size() - 1, -1, -1):
			var c: Array = clouds[i]
			if book.clock >= float(c[1]) or done():
				clouds.remove_at(i)
				continue
			if tr == null:
				continue
			var held: Array[int] = []
			for idx: int in tr.vehicles_near(c[0], radius()):
				if (tr.vehicles[idx] as RoamTraffic.Vehicle).speed <= STOP_V:
					held.append(idx)
			if held.size() >= NEED and fire({"at": c[0], "held": held}):
				clouds.clear()
				return

	## The riders pinch their noses together; a bus among them opens every door.
	func react(ctx: Dictionary) -> void:
		var held: Array = ctx.get("held", [])
		var tr: RoamTraffic = book.traffic()
		var lines: Array[String] = ["Mùi gì ghê vậy trời!", "Bịt mũi lẹ bà con ơi!"]
		var n: int = 0
		var bus: int = -1
		for v: Variant in held:
			var idx: int = int(v)
			if tr and (tr.vehicles[idx] as RoamTraffic.Vehicle).kind == RoamTraffic.Kind.BUS:
				bus = idx
			elif n < lines.size():
				var line: String = lines[n]
				book.later(0.4 + 0.9 * float(n), func() -> void: StreetDetectors.say_at_vehicle(book, idx, line, 2.4))
				n += 1
		if bus >= 0:
			book.later(2.4, func() -> void: StreetDetectors.say_at_vehicle(book, bus, "Xe buýt mở hết cửa cho thoáng!", 2.8))


## "Nằm ăn vạ": the emote "an_va" playing, a vehicle under SLOW_KMH within FRONT_M whose nose points at the player, and
## FILM_NEED or more pedestrians within FILM_R filming him (Pedestrian State.REACT, react_kind "film"). 2 Hz.
class AnVa extends PrankDetectors.Detector:
	const FRONT_M: float = 6.0
	const SLOW_KMH: float = 15.0
	const FILM_NEED: int = 5
	const FILM_R: float = 15.0
	const LIKES: int = 5000

	func arm(b: MischiefBook) -> void:
		super.arm(b)
		ticks = true

	## The vehicle the player lies in front of, -1 for none.
	func front_vehicle() -> int:
		var tr: RoamTraffic = book.traffic()
		if tr == null:
			return -1
		var p: Vector3 = book.ppos()
		var q := Vector2(p.x, p.z)
		for idx: int in tr.vehicles_near(p, FRONT_M):
			var c: RoamTraffic.Vehicle = tr.vehicles[idx]
			if c.speed > SLOW_KMH * StreetDetectors.KMH:
				continue
			var to: Vector2 = q - c.pos
			if to.length() < 0.2 or c.dir.dot(to.normalized()) > 0.5:
				return idx
		return -1

	func filming() -> int:
		var n: int = 0
		var p: Vector3 = book.ppos()
		for v: Variant in book.peds():
			if is_instance_valid(v) and v is Pedestrian:
				var ped: Pedestrian = v
				if ped.state == Pedestrian.State.REACT and ped.react_kind == "film" and MischiefBook.flat(ped.global_position, p) <= FILM_R:
					n += 1
		return n

	func tick() -> void:
		if done():
			return
		var e: EmoteDirector = book.emotes()
		if e == null or not e.active or e.emote_id != "an_va" or book.mounted():
			return
		var idx: int = front_vehicle()
		if idx >= 0 and filming() >= FILM_NEED:
			fire({"vehicle": idx})

	## The driver: "Tui chưa đụng mà!"; a text a little later: the clip got 5k hearts (the stat clip_likes).
	func react(ctx: Dictionary) -> void:
		StreetDetectors.say_at_vehicle(book, int(ctx.get("vehicle", -1)), "Tui chưa đụng mà!", 3.0)
		Progress.add_stat("clip_likes", float(LIKES))
		book.later(5.0, func() -> void:
			if book.roam and is_instance_valid(book.roam) and book.roam.has_method("flash_hint"):
				book.roam.call("flash_hint", "Tin nhắn: Clip ăn vạ được 5k tim"))


## "Sát nút x10": PlayerBike.near_miss with a chain of NEED (signal-driven; the book only lives in free roam).
class SatNut10 extends PrankDetectors.Detector:
	const NEED: int = 10

	func arm(b: MischiefBook) -> void:
		super.arm(b)
		listen(b.bike(), &"near_miss", _on_near)

	func _on_near(chain: int) -> void:
		if chain >= NEED and not done():
			fire({"headline": "TAY LÁI LỤA", "chain": chain})

	## The tenth rider shouts after him.
	func react(_ctx: Dictionary) -> void:
		var tr: RoamTraffic = book.traffic()
		if tr == null:
			return
		var p: Vector3 = book.ppos()
		StreetDetectors.say_at_vehicle(book, StreetDetectors.nearest(book, tr.vehicles_near(p, 25.0), p), "Chạy kiểu gì vậy!", 2.6)
