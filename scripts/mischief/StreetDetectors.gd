# File: res://scripts/mischief/StreetDetectors.gd
# The street page of the notebook (Wave 10 stream mischief2, spec 2026-11-17-waves-8-9-master-design.md 9.3, "Trang
# đường phố", 850 CV). Detectors in the PrankDetectors pattern (arm / tick at the book's 2 Hz / signals, fire =
# tick_off), each with its own reaction (react(ctx), called by PrankReactions.play):
#   VoChuoi    three people slip on the player's peels (MischiefBook.slipped, from PrankTools), at least one an Officer
#   KetXe      six or more RoamTraffic vehicles stopped in a queue within 40 m, one of them held by the player or his
#              bike, for 10 s
#   SauRieng   one stink cloud (WeaponDirector.mayhem "durian", its 6 s) holding five or more stopped vehicles at once
#   AnVa       the emote "Nằm ăn vạ" within 6 m in front of a vehicle under 15 km/h, with five bystanders filming
#              (Pedestrian react "film", which EmoteEffects.gather starts)
#   SatNut10   PlayerBike.near_miss with a chain of 10 (free roam only: the book exists there)
#   Domino     DominoRows.toppled (a row hit at 30 km/h or kicked; the rows are a child of the book)
#   CuopChoi   [E] takes the broom of a sweeping aunty (two spots); she chases at 5.5 m/s for 40 s; within 10 m of any
#              canal (MapData.water) before she catches you, on foot
#   DuaXeBuyt  by a bus stop (BusStops.stops) a scripted VèoBus pulls in, then leaves for the nearest stop 250 to 1200 m
#              away on its RoadNav route at 11 m/s; reach that stop first
# Reads RoamTraffic's public fields only (vehicles, vehicles_near, Vehicle.speed / blocked_by / dir / pos / body /
# kind).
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
		"Domino":
			return Domino.new()
		"CuopChoi":
			return CuopChoi.new()
		"DuaXeBuyt":
			return DuaXeBuyt.new()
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


## "Domino xe máy": DominoRows (a child of the book) says a row fell (signal-driven; the rows give the two stars).
class Domino extends PrankDetectors.Detector:
	var rows: DominoRows = null

	func arm(b: MischiefBook) -> void:
		super.arm(b)
		rows = DominoRows.new()
		rows.book = b
		b.add_child(rows)
		b.extras.append(rows)
		listen(rows, &"toppled", _on_toppled)

	func _on_toppled(r: int, how: String) -> void:
		if not done():
			fire({"row": r, "how": how, "at": rows.rows[r]["centre"]})

	## A second owner, from the far side: "Ai làm đổ xe tui vậy?!"
	func react(ctx: Dictionary) -> void:
		var c: Vector3 = ctx.get("at", book.ppos())
		var p: Vector3 = book.ppos()
		var away: Vector3 = Vector3(c.x - p.x, 0.0, c.z - p.z).normalized()
		var start: Vector3 = c + away * 8.0
		book.later(1.8, func() -> void:
			var o: Node3D = book.spawn_actor("tank_top", start, c, 10.0)
			book.walk_to(o, c + away * 1.6, 4.0, func() -> void:
				if is_instance_valid(o):
					book.say(o, "Ai làm đổ xe tui vậy?!", 2.6)))


## "Cướp chổi": a sweeping aunty (the city's orange vest, a nón lá, a broom) stands at each of SPOTS while the player is
## within BUILD_M. [E] "Giật chổi" (on foot, the broom has the gold rim) takes the broom: she chases at RUN_V m/s for
## CHASE_S s. Within WATER_M of a canal (the MapData.water outlines within SEG_R of her spot) before she catches you:
## done. Riding off, being caught or her giving up ends the chase. 2 Hz.
class CuopChoi extends PrankDetectors.Detector:
	const SPOTS: Array[Vector2] = [Vector2(3103.3, -68.0), Vector2(1974.0, -95.0)]
	const BUILD_M: float = 70.0
	const FREE_M: float = 110.0
	const GRAB_R: float = 2.2
	const RUN_V: float = 5.5
	const CHASE_S: float = 40.0
	const CATCH_M: float = 1.1
	const WATER_M: float = 10.0
	const SEG_R: float = 450.0
	const BROOM_S: float = 12.0
	const LABEL: String = "Giật chổi"
	var aunts: Array[Dictionary] = []     # {"home", "node", "broom", "state": "sweep" | "chase" | "home" | "bare", "t"}
	var segs: Array = []                  # per spot: Array of [Vector2, Vector2]
	var chasing: int = -1
	var held: Node3D = null               # the broom in the player's hands
	var entries: Array[int] = []

	func arm(b: MischiefBook) -> void:
		super.arm(b)
		ticks = true
		for i: int in SPOTS.size():
			aunts.append({"home": Vector3(SPOTS[i].x, 0.0, SPOTS[i].y), "node": null, "broom": null, "state": "sweep", "t": 0.0})
			segs.append(StreetDetectors.water_near(b.md, SPOTS[i], SEG_R))
			entries.append(0)
		listen(b, &"scene_cut", _on_cut)

	func _pos(i: int) -> Variant:
		var n: Variant = aunts[i]["node"]
		return (n as Node3D).global_position + Vector3(0.0, 0.9, 0.0) if is_instance_valid(n) else null

	func _label(i: int) -> String:
		var a: Dictionary = aunts[i]
		return LABEL if String(a["state"]) == "sweep" and is_instance_valid(a["broom"]) and chasing < 0 and not book.refused() else ""

	## The aunty of spot i, built where she sweeps.
	func _build(i: int) -> void:
		var a: Dictionary = aunts[i]
		var at: Vector3 = a["home"]
		var roam: Node = book.roam
		if roam and roam.has_method("find_free_spot"):
			var s: Variant = roam.call("find_free_spot", at, 0.0, 4)
			if s is Vector3:
				at = s
				a["home"] = s
		var root := Node3D.new()
		root.name = "Sweeper_%d" % i
		var model: Node3D = CharacterBuilder.build({"preset": "casual", "female": true, "seed": 5200 + i * 7,
			"shirt_color": Color("#F07F1E"), "trousers_color": Color("#2F4F3A")})
		model.name = "Model"
		root.add_child(model)
		var hat := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.3
		cone.height = 0.2
		cone.radial_segments = 12
		hat.mesh = cone
		hat.material_override = StreetDetectors.mat(Color("#E8D9A8"))
		hat.position = Vector3(0.0, 1.78, 0.0)
		model.add_child(hat)
		book.add_child(root)
		root.global_position = at
		a["node"] = root
		a["state"] = "sweep"
		_give_broom(i)

	func _give_broom(i: int) -> void:
		var a: Dictionary = aunts[i]
		var root: Variant = a["node"]
		if not is_instance_valid(root):
			return
		var br: Node3D = PrankReactions.build_broom()
		br.name = "Broom"
		(root as Node3D).add_child(br)
		br.position = Vector3(0.3, 0.95, -0.4)
		br.rotation = Vector3(-0.3, 0.0, 0.15)
		a["broom"] = br
		if entries[i] > 0:
			Interact.remove(entries[i])
		entries[i] = Interact.add(book, _pos.bind(i), GRAB_R, _label.bind(i), grab.bind(i), {"rim": br})

	func _free(i: int) -> void:
		var a: Dictionary = aunts[i]
		if is_instance_valid(a["node"]):
			(a["node"] as Node).queue_free()
		a["node"] = null
		a["broom"] = null
		a["state"] = "sweep"
		if entries[i] > 0:
			Interact.remove(entries[i])
			entries[i] = 0

	## [E]: the broom goes to the player, she shouts and runs after him.
	func grab(i: int) -> bool:
		var a: Dictionary = aunts[i]
		var pl: Node3D = book.player()
		if book.mounted() or pl == null or chasing >= 0 or not is_instance_valid(a["broom"]) or book.refused():
			return false
		var br: Node3D = a["broom"]
		br.get_parent().remove_child(br)
		pl.add_child(br)
		br.position = Vector3(0.35, 1.0, 0.25)
		br.rotation = Vector3(0.6, 0.0, 0.0)
		held = br
		a["broom"] = null
		a["state"] = "chase"
		a["t"] = book.clock
		chasing = i
		var n: Node3D = a["node"]
		book.say(n, "Ê! Chổi của tui!", 2.4)
		book.chase(n, pl, RUN_V, CHASE_S, CATCH_M, _chase_end.bind(i))
		return true

	func _chase_end(i: int) -> void:
		if chasing != i:
			return
		var n: Variant = aunts[i]["node"]
		var pl: Node3D = book.player()
		if is_instance_valid(n) and pl and MischiefBook.flat((n as Node3D).global_position, pl.global_position) <= CATCH_M + 0.4:
			_end(i, "Bắt được rồi nha! Đưa chổi đây!")
		else:
			_end(i, "Mệt quá... thôi, cho luôn đó!")

	## The chase is over without the canal: the broom goes back, she walks home and sweeps again.
	func _end(i: int, line: String) -> void:
		chasing = -1
		var a: Dictionary = aunts[i]
		var n: Variant = a["node"]
		if is_instance_valid(held):
			held.queue_free()
		held = null
		if not is_instance_valid(n):
			return
		book.walk_to(n, (n as Node3D).global_position, 1.0)
		book.say(n, line, 2.8)
		a["state"] = "home"
		var home: Vector3 = a["home"]
		book.later_for(n, 3.0, func(x: Node3D) -> void:
			book.walk_to(x, home, 1.4, func() -> void:
				if is_instance_valid(x) and String(aunts[i]["state"]) == "home":
					aunts[i]["state"] = "sweep"
					_give_broom(i)))

	func tick() -> void:
		var p: Vector3 = book.ppos()
		for i: int in aunts.size():
			var a: Dictionary = aunts[i]
			var d: float = MischiefBook.flat(p, a["home"])
			if a["node"] == null:
				if d <= BUILD_M and not book.cut_active():
					_build(i)
			elif d > FREE_M and chasing != i:
				_free(i)
			elif String(a["state"]) == "bare" and book.clock - float(a["t"]) >= BROOM_S:
				a["state"] = "sweep"
				_give_broom(i)
		if chasing < 0:
			return
		if book.mounted():
			_end(chasing, "Chạy xe là ăn gian nha!")
			return
		if StreetDetectors.seg_dist(segs[chasing], Vector2(p.x, p.z)) <= WATER_M:
			_win(chasing)

	## At the canal: she throws a slipper, the broom floats away.
	func _win(i: int) -> void:
		chasing = -1
		var a: Dictionary = aunts[i]
		var n: Variant = a["node"]
		var p: Vector3 = book.ppos()
		var w: Vector2 = StreetDetectors.seg_nearest(segs[i], Vector2(p.x, p.z))
		if is_instance_valid(n):
			book.walk_to(n, (n as Node3D).global_position, 1.0)
			book.play_clip(n, "punch", 1.0)
			book.say(n, "Trả chổi cho tui!", 3.0)
			a["state"] = "bare"
			a["t"] = book.clock
			var home: Vector3 = a["home"]
			book.later_for(n, 3.5, func(x: Node3D) -> void: book.walk_to(x, home, 1.4))
		var sl := MeshInstance3D.new()
		var sb := BoxMesh.new()
		sb.size = Vector3(0.11, 0.04, 0.27)
		sl.mesh = sb
		sl.material_override = StreetDetectors.mat(Color("#3E7CC9"))
		sl.name = "Slipper"
		book.add_child(sl)
		sl.global_position = p + Vector3(0.0, 2.6, 0.0)
		book.drop(sl, p + Vector3(0.3, 0.02, 0.2), 6.0)
		book.sound("pop", p, -2.0, 1.3)
		if is_instance_valid(held):
			var br: Node3D = held
			held = null
			br.get_parent().remove_child(br)
			book.add_child(br)
			var on_water := Vector3(w.x, MapBuilder.WATER_Y + 0.05, w.y)
			br.global_position = on_water
			br.rotation = Vector3(PI * 0.5, float(i) * 1.3, 0.0)
			book.keep(br, 16.0)
			var out: Vector3 = Vector3(w.x - p.x, 0.0, w.y - p.z)
			book.walk_to(br, on_water + (out.normalized() if out.length() > 0.1 else Vector3.FORWARD) * 6.0, 0.45)
		fire({"at": p, "aunt": i})

	func _on_cut() -> void:
		chasing = -1
		if is_instance_valid(held):
			held.queue_free()
		held = null
		for i: int in aunts.size():
			_free(i)

	func disarm() -> void:
		super.disarm()
		for id: int in entries:
			if id > 0:
				Interact.remove(id)
		entries.clear()


## "Đua với xe buýt": after WAIT_S s within START_M of a bus stop (BusStops.stops, those MIN_CINE_M from the stages) a
## scripted VèoBus (PropBuilder.build_bus, not a RoamTraffic vehicle) stands at the stop, leaves DOOR_S s later for the
## nearest other stop TARGET_MIN to TARGET_MAX m away on its RoadNav route at BUS_V m/s; reaching WIN_M of that stop
## first ticks the line. The bus moves every frame only while it runs (the book's advance); the checks run at 2 Hz.
## No new bus once the line is done, and none while the street page is closed.
class DuaXeBuyt extends PrankDetectors.Detector:
	const START_M: float = 12.0
	const WAIT_S: float = 1.0
	const DOOR_S: float = 2.5
	const BUS_V: float = 11.0
	const TARGET_MIN: float = 250.0
	const TARGET_MAX: float = 1200.0
	const WIN_M: float = 15.0
	const LOST_M: float = 900.0
	const COOL_S: float = 45.0
	const MIN_CINE_M: float = 45.0
	const AFTER_S: float = 3.0
	var stops: Array[Dictionary] = []
	var state: String = "idle"            # idle | wait | race | after
	var near_t: float = 0.0
	var from_stop: Dictionary = {}
	var target: Dictionary = {}
	var route := PackedVector2Array()
	var route_len: float = 0.0
	var u: float = 0.0
	var t_next: float = 0.0
	var cool_until: float = 0.0
	var ground_y: float = 0.0
	var bus: Node3D = null
	var marker: Label3D = null
	var result: String = ""               # tests: "" | "won" | "lost" | "abort"

	func arm(b: MischiefBook) -> void:
		super.arm(b)
		ticks = true
		var cine: PackedVector2Array = NightRoads.cine_clear_points()
		for s: Dictionary in BusStops.stops(b.md):
			var q: Vector2 = s["pos"]
			var ok: bool = true
			for c: Vector2 in cine:
				if c.distance_to(q) < MIN_CINE_M:
					ok = false
					break
			if ok:
				stops.append(s)
		b.extras.append(self)
		listen(b, &"scene_cut", _on_cut)

	func tick() -> void:
		var p: Vector3 = book.ppos()
		var q := Vector2(p.x, p.z)
		match state:
			"idle":
				if done() or book.clock < cool_until or not MischiefBook.page_open("street"):
					near_t = 0.0                  # a closed street page: no bus, no hint (review S6)
					return
				var s: Dictionary = _stop_near(q)
				near_t = near_t + MischiefBook.TICK_S if not s.is_empty() else 0.0
				if near_t >= WAIT_S:
					near_t = 0.0
					_pull_in(s, p.y)
			"wait":
				if book.clock >= t_next:
					state = "race"
					_hint("Đua với VèoBus: tới %s trước nó!" % String(target["name"]))
					book.sound("horn", bus.global_position, 0.0, 0.8)
			"race":
				var bq := Vector2(bus.global_position.x, bus.global_position.z)
				if q.distance_to(target["pos"]) <= WIN_M:
					_won()
				elif q.distance_to(target["pos"]) > LOST_M and q.distance_to(bq) > LOST_M:
					_finish("abort")

	func _stop_near(q: Vector2) -> Dictionary:
		for s: Dictionary in stops:
			if q.distance_to(s["pos"]) <= START_M:
				return s
		return {}

	## The bus pulls in at stop s, heading for the target; nothing when no target stop or no road is found.
	func _pull_in(s: Dictionary, y: float) -> void:
		var best: Dictionary = {}
		var bd: float = INF
		var q0: Vector2 = s["pos"]
		for t: Dictionary in stops:
			var d: float = q0.distance_to(t["pos"])
			if d >= TARGET_MIN and d <= TARGET_MAX and d < bd:
				bd = d
				best = t
		cool_until = book.clock + COOL_S
		if best.is_empty() or book.md == null:
			return
		var nav: RoadNav = RoadNav.of(book.md)
		route = nav.route(q0, best["pos"]) if nav else PackedVector2Array()
		if route.size() < 2:
			return
		route_len = RoadNav.length_of(route)
		from_stop = s
		target = best
		ground_y = y
		u = 0.0
		result = ""
		bus = Node3D.new()
		bus.name = "RaceBus"
		PropBuilder.build_bus(bus, false, true)
		book.add_child(bus)
		_place(0.0)
		marker = Label3D.new()
		marker.name = "RaceGoal"
		marker.text = "ĐÍCH · " + String(target["name"])
		marker.font_size = 72
		marker.pixel_size = 0.02
		marker.outline_size = 14
		marker.modulate = Color("#7CFF4F")
		marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		marker.no_depth_test = true
		book.add_child(marker)
		var tp: Vector2 = target["pos"]
		marker.global_position = Vector3(tp.x, ground_y + 5.0, tp.y)
		state = "wait"
		t_next = book.clock + DOOR_S
		book.say(bus, "VèoBus sắp chạy!", 2.2)

	## The bus at `along` metres of the route, facing the way it goes.
	func _place(along: float) -> void:
		var acc: float = 0.0
		for i: int in route.size() - 1:
			var a: Vector2 = route[i]
			var b: Vector2 = route[i + 1]
			var l: float = a.distance_to(b)
			if acc + l >= along or i == route.size() - 2:
				var k: float = clampf((along - acc) / maxf(l, 0.01), 0.0, 1.0)
				var p: Vector2 = a.lerp(b, k)
				var d: Vector2 = b - a
				bus.global_position = Vector3(p.x, ground_y, p.y)
				if d.length_squared() > 0.01:
					bus.rotation = Vector3(0.0, atan2(-d.x, -d.y), 0.0)
				return
			acc += l

	## The book's advance: the bus drives while the race (or its last metres) runs.
	func advance(dt: float) -> void:
		if (state != "race" and state != "after") or not is_instance_valid(bus):
			return
		u = minf(u + BUS_V * dt, route_len)
		_place(u)
		if u >= route_len:
			if state == "race":
				_lost()
			elif book.clock >= t_next:
				_finish(result)

	func _won() -> void:
		result = "won"
		state = "after"
		t_next = book.clock + AFTER_S
		fire({"at": target["pos"]})

	## The passengers cheer at the windows; the driver honks twice.
	func react(_ctx: Dictionary) -> void:
		if not is_instance_valid(bus):
			return
		book.say(bus, "Hoan hô! Chạy lẹ ghê!", 3.0)
		for k: int in 2:
			book.later_for(bus, 0.6 + 0.45 * float(k), func(x: Node3D) -> void: book.sound("horn", x.global_position, 0.0, 1.0))

	func _lost() -> void:
		result = "lost"
		state = "after"
		t_next = book.clock + AFTER_S
		book.sound("horn", bus.global_position, 0.0, 0.9)
		_hint("VèoBus tới trước rồi. Thử lại ở trạm khác nha!")

	func _finish(why: String) -> void:
		result = why
		state = "idle"
		if is_instance_valid(bus):
			bus.queue_free()
		if is_instance_valid(marker):
			marker.queue_free()
		bus = null
		marker = null
		cool_until = book.clock + COOL_S

	func _hint(text: String) -> void:
		if book.roam and is_instance_valid(book.roam) and book.roam.has_method("flash_hint"):
			book.roam.call("flash_hint", text)

	func _on_cut() -> void:
		if state != "idle":
			_finish("abort")

	func disarm() -> void:
		super.disarm()
		if is_instance_valid(bus):
			bus.queue_free()
		if is_instance_valid(marker):
			marker.queue_free()


# ---------------------------------------------------------------------------
# Helpers of the street page
# ---------------------------------------------------------------------------
## The segments of every MapData.water outline (or line) with a point within r of c.
static func water_near(md: MapData, c: Vector2, r: float) -> Array:
	var out: Array = []
	if md == null:
		return out
	for w: Dictionary in md.water():
		var pts: PackedVector2Array = MapData.poly(w.get("outer", w.get("points", [])))
		if pts.size() < 2:
			continue
		var near: bool = false
		for v: Vector2 in pts:
			if v.distance_to(c) <= r:
				near = true
				break
		if not near:
			continue
		for i: int in pts.size() - 1:
			out.append([pts[i], pts[i + 1]])
		if w.has("outer") and pts.size() >= 3:
			out.append([pts[pts.size() - 1], pts[0]])
	return out


static func seg_dist(segs: Array, q: Vector2) -> float:
	var best: float = INF
	for sg: Array in segs:
		best = minf(best, Geometry2D.get_closest_point_to_segment(q, sg[0], sg[1]).distance_to(q))
	return best


static func seg_nearest(segs: Array, q: Vector2) -> Vector2:
	var best: float = INF
	var out: Vector2 = q
	for sg: Array in segs:
		var c: Vector2 = Geometry2D.get_closest_point_to_segment(q, sg[0], sg[1])
		if c.distance_to(q) < best:
			best = c.distance_to(q)
			out = c
	return out


static func mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.8
	return m
