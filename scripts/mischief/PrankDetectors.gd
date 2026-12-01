# File: res://scripts/mischief/PrankDetectors.gd
# The detectors of the notebook's lines (spec 9.2, 9.3): one small object per prank, made by make(name) from the
# "detector" field of MischiefBook.PRANKS. A detector is armed once (arm(book)): it connects to the signals of the roam's
# systems, or sets `ticks` and gets tick() from the book at 2 Hz (MischiefBook.TICK_S), never per frame. When its rule
# holds it calls fire(ctx) = book.tick_off(id, ctx); the book refuses while it is not armed (cinematic, mission, hold).
# disarm() drops every connection (the book's _exit_tree). Everything reads the roam through the book's accessors.
class_name PrankDetectors
extends RefCounted


class Detector extends RefCounted:
	var id: String = ""
	var book: MischiefBook = null
	var ticks: bool = false               # true: the book calls tick() at 2 Hz
	var _conns: Array = []                # [Signal, Callable]

	func arm(b: MischiefBook) -> void:
		book = b

	func tick() -> void:
		pass

	func disarm() -> void:
		for c: Array in _conns:
			var s: Signal = c[0]
			if not s.is_null() and s.is_connected(c[1]):
				s.disconnect(c[1])
		_conns.clear()

	func listen(obj: Object, sig: StringName, fn: Callable) -> void:
		if obj == null or not is_instance_valid(obj) or not obj.has_signal(sig):
			return
		var s: Signal = Signal(obj, sig)
		if not s.is_connected(fn):
			s.connect(fn)
			_conns.append([s, fn])

	func done() -> bool:
		return Progress.done("prank", id)

	func fire(ctx: Dictionary = {}) -> bool:
		return book != null and book.tick_off(id, ctx)

	## The reaction of a Wave 10 line (PrankReactions.play hands an id it does not know to its detector).
	func react(_ctx: Dictionary) -> void:
		pass

	## Hides or shows what the detector put in the world (MischiefBook.scene_cut / the end of a cut).
	func set_shown(_on: bool) -> void:
		pass


## The detector named in PRANKS ("LoaPhuong" ...); the Wave 10 pages are made by StreetDetectors / CampusDetectors; null
## for a name this build does not have.
static func make(kind: String) -> Detector:
	match kind:
		"LoaPhuong":
			return LoaPhuong.new()
		"CoiNuaDem":
			return CoiNuaDem.new()
		"SiuuuSanh":
			return SiuuuSanh.new()
		"ConLocDep":
			return ConLocDep.new()
		"CatDuoi":
			return CatDuoi.new()
		"TamHoBoi":
			return TamHoBoi.new()
		"BamHetTang":
			return BamHetTang.new()
		"BamChuong":
			return BamChuong.new()
		_:
			var d: Detector = StreetDetectors.make(kind)
			return d if d != null else CampusDetectors.make(kind)


## Pedestrians in `state` within r of p (flat).
static func peds_in_state(book: MischiefBook, p: Vector3, r: float, state: int) -> Array:
	var out: Array = []
	for v: Variant in book.peds():
		if is_instance_valid(v) and v is Pedestrian:
			var ped: Pedestrian = v
			if ped.state == state and ped.is_inside_tree() and MischiefBook.flat(ped.global_position, p) <= r:
				out.append(ped)
	return out


## "Loa phường": at BE6, while the loa kẹo kéo fires, NEED or more pedestrians dancing (State.DANCE) within R m.
class LoaPhuong extends Detector:
	const NEED: int = 8
	const R: float = 25.0

	func arm(b: MischiefBook) -> void:
		super.arm(b)
		ticks = true

	func tick() -> void:
		if done() or book.mounted():
			return
		var w: WeaponDirector = book.weapons()
		if w == null or w.sonic == null:
			return
		var p: Vector3 = book.ppos()
		if not book.at_be6(p):
			return
		var dancers: Array = PrankDetectors.peds_in_state(book, p, R, Pedestrian.State.DANCE)
		if dancers.size() >= NEED:
			fire({"dancers": dancers})


## "Bấm còi nửa đêm": at BE6, at night, on the bike, the horn melody's cheers (PlayerBike.horn_cheers, cumulative) rise
## by NEED inside one melody. The count starts when the book first sees the melody playing; a melody that ends resets it.
class CoiNuaDem extends Detector:
	const NEED: int = 6
	var playing: bool = false
	var base: int = 0

	func arm(b: MischiefBook) -> void:
		super.arm(b)
		ticks = true

	func tick() -> void:
		if done():
			return
		var bk: Node3D = book.bike()
		if bk == null or not bk.has_method("horn_melody_playing"):
			return
		var now: bool = bool(bk.call("horn_melody_playing"))
		var cheers: int = int(bk.get("horn_cheers"))
		if now and not playing:
			base = cheers
		playing = now
		if not now or not book.mounted() or not book.night() or not book.at_be6(bk.global_position):
			return
		if cheers - base >= NEED:
			fire({"cheers": cheers - base})


## "Siuuu trước sảnh": EmoteDirector.finished("siuuu") after a landing with NEED or more bystander reactions, the player
## within R m of BE6Site.door() (signal-driven).
class SiuuuSanh extends Detector:
	const NEED: int = 6
	const R: float = 20.0

	func arm(b: MischiefBook) -> void:
		super.arm(b)
		listen(b.emotes(), &"finished", _on_finished)

	func _on_finished(emote_id: String, _cancelled: bool) -> void:
		if done() or emote_id != "siuuu":
			return
		var e: EmoteDirector = book.emotes()
		if e == null or e.landed_t < 0.0:
			return
		var n: int = 0
		for v: Variant in e.reactions.values():
			n += int(v)
		if n < NEED or MischiefBook.flat(book.ppos(), BE6Site.door()) > R:
			return
		fire({"reactions": n})


## "Cơn lốc dép": NEED dép knockouts (WeaponDirector.mayhem with cause "dep", emitted once per knockout) inside
## Vinhomes within a rolling WINDOW of game seconds (signal-driven).
class ConLocDep extends Detector:
	const NEED: int = 10
	const WINDOW: float = 60.0
	var times: Array[float] = []

	func arm(b: MischiefBook) -> void:
		super.arm(b)
		listen(b.weapons(), &"mayhem", _on_mayhem)

	func _on_mayhem(_heat: float, at: Vector3, cause: String) -> void:
		if cause != "dep" or done() or not book.in_vinhomes(at):
			return
		var now: float = book.clock
		times.append(now)
		while not times.is_empty() and now - times[0] > WINDOW:
			times.pop_front()
		if times.size() >= NEED and fire({"at": at}):
			times.clear()


## "Cắt đuôi bảo vệ": WantedDirector.stars_changed to NEED stars or more while the player is in Vinhomes, then cleared
## without a bust in between (a bust drops it: the cleared after the community service does not count). Signal-driven.
class CatDuoi extends Detector:
	const NEED: int = 2
	var seen: bool = false

	func arm(b: MischiefBook) -> void:
		super.arm(b)
		var w: WantedDirector = b.wanted()
		listen(w, &"stars_changed", _on_stars)
		listen(w, &"busted", _on_busted)
		listen(w, &"cleared", _on_cleared)

	func _on_stars(n: int) -> void:
		if n >= NEED and book.in_vinhomes(book.ppos()):
			seen = true

	func _on_busted(_catcher: String) -> void:
		seen = false

	func _on_cleared() -> void:
		var bowed: bool = book.has_meta("forgiven") and book.clock - float(book.get_meta("forgiven")) < 0.5
		if not seen or done() or bowed:   # a bow to the guard (EmoteEffects.forgive) is no getaway
			seen = false
			return
		seen = false
		var w: WantedDirector = book.wanted()
		if w and (w.state != "free" or w.last_clear == "fine"):   # w10-world2: a paid fine is no getaway
			return
		fire({"headline": "CẮT ĐUÔI THÀNH CÔNG", "officers": w.officers() if w else []})


## "Tắm hồ bơi chung cư": on foot inside any pool polygon of the Vinhomes region (MapData.areas("vinhomes", "pool"), low
## enough to be in it). 2 Hz. While the player wades (done or not), a splash ring at the feet each tick he moved.
class TamHoBoi extends Detector:
	const MAX_Y: float = 2.0
	const STEP_M: float = 0.4
	var polys: Array[PackedVector2Array] = []
	var rects: Array[Rect2] = []
	var last: Vector3 = Vector3.INF
	var splashes: int = 0

	func arm(b: MischiefBook) -> void:
		super.arm(b)
		ticks = true
		if b.md:
			for a: Dictionary in b.md.areas("vinhomes", "pool"):
				var poly: PackedVector2Array = MapData.poly(a.get("outer", []))
				if poly.size() >= 3:
					polys.append(poly)
					rects.append(MischiefBook._rect_of(poly))

	func in_pool(p: Vector3) -> bool:
		if p.y > MAX_Y:
			return false
		var q := Vector2(p.x, p.z)
		for i: int in polys.size():
			if rects[i].has_point(q) and Geometry2D.is_point_in_polygon(q, polys[i]):
				return true
		return false

	func tick() -> void:
		if book.mounted():
			last = Vector3.INF
			return
		var pl: Node3D = book.player()
		if pl == null:
			return
		var p: Vector3 = pl.global_position
		if not in_pool(p):
			last = Vector3.INF
			return
		if last == Vector3.INF or MischiefBook.flat(p, last) >= STEP_M:
			last = p
			splashes += 1
			var fx: FxPool = book.fx_pool()
			if fx:
				fx.spawn("splash", p + Vector3(0.0, 0.05, 0.0), Vector3.UP, 0.8)
		if not done():
			fire({"at": p})


## "Bấm hết các tầng": [E] at BE6Site.lift() (Interact, on foot) opens the LiftPanel; all 30 floors lit inside its 6 s.
class BamHetTang extends Detector:
	const RADIUS: float = 2.2
	const LABEL: String = "Bấm thang máy"
	var at: Vector3 = Vector3.ZERO
	var post: Node3D = null
	var panel: LiftPanel = null
	var entry: int = 0

	func arm(b: MischiefBook) -> void:
		super.arm(b)
		at = BE6Site.lift(b.roam)
		post = LiftPanel.build_post("lift")
		post.name = "LiftCallPanel"
		b.add_child(post)
		post.global_position = at
		var pz: Vector3 = BE6Site.plaza(b.roam)
		if MischiefBook.flat(pz, at) > 0.5:
			post.look_at(Vector3(pz.x, at.y, pz.z), Vector3.UP)   # the buttons (-Z) face the plaza
		entry = Interact.add(b, func() -> Vector3: return at, RADIUS,
			func() -> String: return "" if (panel and panel.is_open()) else LABEL, open_panel, {"rim": post})

	func open_panel() -> bool:
		if book == null or not is_instance_valid(book) or book.player() == null:
			return false
		if panel == null or not is_instance_valid(panel):
			panel = LiftPanel.new()
			panel.manual = book.manual
			panel.must_close = _must_close
			book.add_child(panel)
			panel.all_lit.connect(_on_all_lit)
			panel.floor_pressed.connect(func(n: int) -> void: book.sound("ding", at, -10.0, 0.85 + 0.012 * float(n)))
		panel.open(book.player())
		return true

	## A cinematic, a story mission, a hold, a bust, the bike or a phone: the panel closes and leaves the controls alone.
	func _must_close() -> bool:
		return book == null or not is_instance_valid(book) or book.mounted() or not book.armed() or Interact.refused(book.roam)

	func _on_all_lit(secs: float) -> void:
		if not done():
			fire({"secs": secs, "at": at})

	func disarm() -> void:
		super.disarm()
		if entry > 0:
			Interact.remove(entry)
			entry = 0


## "Bấm chuông rồi chạy": [E] on an intercom of BE6Site.intercoms() (Interact, on foot) rings it; REVEAL_S later a
## resident in pyjamas comes out and looks both ways. The ring counts when the player is then over AWAY_M away or out of
## sight (a ray from the intercom to his head hits something). NEED different doors inside WINDOW s tick the line. The
## reveal runs at the 2 Hz tick; the resident and his line are part of the joke whether it counts or not.
class BamChuong extends Detector:
	const RADIUS: float = 2.0
	const LABEL: String = "Bấm chuông"
	const REVEAL_S: float = 3.0
	const AWAY_M: float = 15.0
	const WINDOW: float = 90.0
	const NEED: int = 3
	var spots: Array[Vector3] = []
	var posts: Array[Node3D] = []
	var due: Dictionary = {}       # door index -> clock time of the reveal
	var counted: Dictionary = {}   # door index -> clock time it counted
	var entries: Array[int] = []

	func arm(b: MischiefBook) -> void:
		super.arm(b)
		ticks = true
		spots = BE6Site.intercoms(b.roam)
		for k: int in spots.size():
			var post: Node3D = LiftPanel.build_post("intercom")
			post.name = "Intercom_%d" % k
			b.add_child(post)
			post.global_position = spots[k]
			posts.append(post)
			var at: Vector3 = spots[k]
			entries.append(Interact.add(b, func() -> Vector3: return at, RADIUS,
				func() -> String: return "" if due.has(k) else LABEL, ring.bind(k), {"rim": post}))

	func ring(k: int) -> bool:
		if due.has(k) or book == null or not is_instance_valid(book):
			return false
		due[k] = book.clock + REVEAL_S
		book.sound("doorbell", spots[k], 0.0)
		return true

	func doors_counted() -> int:
		var n: int = 0
		for k: Variant in counted.keys():
			if book.clock - float(counted[k]) <= WINDOW:
				n += 1
		return n

	func tick() -> void:
		if due.is_empty():
			return
		for k: Variant in due.keys():
			if book.clock >= float(due[k]):
				due.erase(k)
				_reveal(int(k))

	func hidden_from(at: Vector3) -> bool:
		var pl: Node3D = book.player()
		if pl == null:
			return true
		var head: Vector3 = pl.global_position + Vector3(0.0, 1.5, 0.0)
		if MischiefBook.flat(head, at) > AWAY_M:
			return true
		if not pl.is_inside_tree():
			return false
		var q := PhysicsRayQueryParameters3D.create(at + Vector3(0.0, 1.5, 0.0), head)
		if pl is CollisionObject3D:
			q.exclude = [(pl as CollisionObject3D).get_rid()]
		return not pl.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

	func _reveal(k: int) -> void:
		var at: Vector3 = spots[k]
		var away: bool = hidden_from(at)
		if away:
			counted[k] = book.clock
		var n: int = doors_counted() if away else 0
		var res: Node3D = PrankReactions.resident(book, at, away, n >= NEED and not done())
		if away and n >= NEED and not done() and fire({"door": k, "resident": res}):
			counted.clear()

	func disarm() -> void:
		super.disarm()
		for id: int in entries:
			Interact.remove(id)
		entries.clear()
