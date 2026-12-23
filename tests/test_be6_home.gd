# File: res://tests/test_be6_home.gd
# Headless test of BE6 as home (Wave 10 stream home, spec 13.1, 13.2) on the real FreeRoam world:
#   A. the build: BE6Home attached by RoamExtras, its build (without the regulars' character builds, which run in attach
#      when the player starts near BE6) under BUILD_MS, the podium, the glow (vice_neon, hidden by
#      day), the labels, the red light; the moved playground and the booth stand on the forecourt (y 0, not the road);
#      the notice board row of BE6Site and the board on the wall behind its point.
#   B. the cinematics: nothing of BE6Home (every mesh, the night glow included, every collider, the regulars) is clutter
#      or a body inside any baked stage box near BE6 (FreeRoam's own scan rule), every such stage still passes
#      cine_stage_ok; nothing inside a Landmarks keep-out disc (the Beverly island) or a BE6Site keep-clear circle.
#   C. the regulars: five, built in attach; every day and night post (and the jogger's loop) on the floor, clear of
#      bodies, out of every baked stage box near BE6 and every keep-clear circle; the stall ladies 1.5-3 m from their own
#      ShopHost cart (outside its [E] radius), everyone else 3 m or more from both carts; the jogger's loop sampled once
#      (one lerp a frame); the line within SAY_R; hidden while blocked.
#   D. Phòng 0611: the second car's [E] (LiftPanel's stays on the first), refused while seen, the faded trip up (metas,
#      in_room_decay, the room shown, mayhem off, [F] eaten), the fixtures' [E] and the bed's label, the bed through a stub
#      director (bed beat -> complete_step, a used free beat ends, an unused one asks and the confirm holds anywhere in the
#      room, no beat -> "Chưa buồn ngủ", refused while wanted), the fridge once a story day (in the story's flags) and once
#      a launch in KHÁM PHÁ CAMPUS, the trip down, leaving by teleport clears; a real play_cinematic during a trip (the
#      tree paused: the regulars and the room hide, the trip is cut short, nothing else runs; all back after it); a spawn
#      in the room without the trip (a save) sets in_room; the frame time in the room and on the forecourt (printed).
#   F. keepout(): pure and cheap, every BE6Home collider corner and every regular's post on the forecourt inside a disc,
#      the jogger's loop too, no disc over the island.
#   E. RoomDecor: a temp profile (Progress.path): no slot on a fresh one, one slot per earned decor id (known places,
#      generic labelled slots), every place inside the room, the slots back from the file after a reload.
# Run:  bash tools/gdtest.sh tests/test_be6_home.gd
extends SceneTree

const WATCHDOG_FRAMES: int = 6000
const TmpUser: Script = preload("res://tests/support/tmp_user.gd")
const BUILD_MS: float = 30.0

var fails: Array[String] = []
var frames: int = 0
var phase: int = 0
var roam: Node3D
var home: Node = null


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		fails.append(msg)
		print("  FAIL ", msg)
	return ok


func _initialize() -> void:
	print("== test_be6_home")


func _process(_d: float) -> bool:
	frames += 1
	if frames > WATCHDOG_FRAMES:
		fails.append("watchdog in phase %d" % phase)
		return _finish()
	match phase:
		0:
			Progress.path = TmpUser.file("be6_home_profile.cfg")   # never the owner's profile
			Progress.reset_for_test()
			roam = (load("res://scenes/FreeRoam.tscn") as PackedScene).instantiate() as Node3D
			roam.set("crowd_enabled", false)
			root.add_child(roam)
			phase = 1
			frames = 0
		1:
			if frames < 6:
				return false
			home = roam.get_node_or_null("BE6Home")
			if not _check(home != null, "BE6Home is attached by RoamExtras"):
				return _finish()
			_build()
			var rg0: BE6Regulars = home.get("regulars")
			_check(rg0 != null and rg0.people.size() == 5, "the regulars are built in attach when the player starts near BE6 (%d)" % (rg0.people.size() if rg0 else -1))
			rg0.build_all()
			_cinematics()
			_regulars()
			_decor()
			_keepout()
			_room_sync()
			phase = 2
			frames = 0
		2:
			return _room_async()
	return false


func _fr(p: Vector3) -> Vector2:
	var d: Vector3 = p - BE6Site.door()
	return Vector2(d.dot(BE6Site.right()), d.dot(BE6Site.fwd()))


# ---------------------------------------------------------------------------
# A. the build
# ---------------------------------------------------------------------------
func _build() -> void:
	print("-- A. build")
	var ms: float = float(home.get("build_ms"))
	print("  build %.1f ms (the regulars' character builds %.1f ms more)" % [ms, float(home.get("people_ms"))])
	_check(ms > 0.0 and ms < BUILD_MS, "the build takes under %d ms (%.1f)" % [int(BUILD_MS), ms])
	var podium: MeshInstance3D = home.get("podium")
	_check(podium != null and podium.mesh != null and podium.mesh.get_surface_count() == 2, "the podium mesh: skin and solid surfaces")
	var glow: MeshInstance3D = home.get("glow")
	_check(glow != null and glow.is_in_group(&"vice_neon"), "the night glow is in vice_neon")
	for n: String in ["BE6Plaque", "NoticeHead", "LiftSign", "LiftSticker", "BoothSign", "BE6RedLight"]:
		_check(home.find_child(n, true, false) != null, "built: %s" % n)
	var sticker: Label3D = home.find_child("LiftSticker", true, false) as Label3D
	_check(sticker != null and sticker.text.begins_with("Sức chứa 10 người"), "the lift sticker reads Sức chứa 10 người")
	var plaque: Label3D = home.find_child("BE6Plaque", true, false) as Label3D
	_check(plaque != null and plaque.text == "BE6", "the plaque reads BE6")
	# the notice board row and the board behind it
	_check(BE6Site.OFFSETS.get("notice_board") == ["door", 0.3, 3.0], "BE6Site.OFFSETS has the notice_board row [door, 0.3, 3.0]")
	var nb: Vector2 = _fr(BE6Site.raw("notice_board"))
	_check(absf(nb.x - 3.0) < 0.01 and absf(nb.y - 0.3) < 0.01, "the board's [E] point is 0.3 m out, 3 m right of the door (%s)" % nb)
	var head: Node3D = home.find_child("NoticeHead", true, false) as Node3D
	_check(head != null and absf(_fr(head.global_position).x - 3.0) < 0.01 and _fr(head.global_position).y < 0.1, "the board hangs on the wall behind its point")
	# the playground and the booth stand on the forecourt floor, not the road
	var space: PhysicsDirectSpaceState3D = roam.get_world_3d().direct_space_state
	for nm: String in ["playground", "guard_booth"]:
		var p: Vector3 = BE6Site.spot(nm, roam)
		var y: float = _floor_y(space, p, true)
		_check(absf(y) < 0.02, "%s stands on the forecourt at y 0 (%.2f; the road is 0.05)" % [nm, y])
	var pad: Vector2 = _fr(BE6Site.playground(roam))
	_check(pad.y + BE6Site.PLAYGROUND_SIZE.y * 0.5 < 13.0, "the playground pad ends before the kerb (f %.1f)" % (pad.y + BE6Site.PLAYGROUND_SIZE.y * 0.5))
	# the playground centre stays free (nothing of home stands on the pad; Collectibles' "be6_playground" card keeps its own
	# stage clearance and lands about 41 m away, not here), the bench faces +fwd
	var bx: Transform3D = BE6Builder.playground_bench_xf()
	_check((-bx.basis.z).dot(BE6Site.fwd()) > 0.99 and bx.origin.distance_to(BE6Site.playground() - BE6Site.fwd() * 4.0) < 0.01,
		"the playground bench at playground() - fwd * 4, facing +fwd")
	_check(roam.call("free_spot_at", BE6Site.playground(roam), 0.0) is Vector3, "the playground centre is free")
	_check(roam.call("free_spot_at", BE6Site.guard_booth(roam), 0.0) is Vector3, "the guard's spot in front of the booth is free")


## The highest floor under p (map floor only when skip_home: BE6Home's own bodies are looked through).
func _floor_y(space: PhysicsDirectSpaceState3D, p: Vector3, skip_home: bool) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0.0, 0.6, 0.0), p - Vector3(0.0, 1.0, 0.0))
	var ex: Array[RID] = []
	for i: int in 8:
		q.exclude = ex
		var hit: Dictionary = space.intersect_ray(q)
		if hit.is_empty():
			return -99.0
		if skip_home and home.is_ancestor_of(hit["collider"] as Node):
			ex.append(hit["rid"])
			continue
		return (hit["position"] as Vector3).y
	return -99.0


# ---------------------------------------------------------------------------
# B. the cinematics, the island, the keep-clear circles
# ---------------------------------------------------------------------------
func _cinematics() -> void:
	print("-- B. cinematic stages")
	var items: Array = _home_items()
	var st := StoryRoam.new()
	st.roam = roam
	st._compute_anchors()
	var n: int = 0
	var space: PhysicsDirectSpaceState3D = roam.get_world_3d().direct_space_state
	for rq: Dictionary in CineStage.requests(st):
		var bk: Dictionary = CineStage.baked(rq["stage"])
		if bk.is_empty() or bk.has("none"):
			continue
		var xf: Transform3D = bk["xf"]
		if xf.origin.distance_to(BE6Site.door()) > 100.0:
			continue
		n += 1
		var size: Vector2 = (rq["stage"] as Dictionary).get("size", Vector2(14.0, 10.0))
		var hits: Array = roam.call("_cine_clutter_in", items, xf, size)
		_check(hits.is_empty(), "%s: nothing of BE6Home is clutter in its box (%s)" % [rq["label"], ", ".join(hits.slice(0, 4))])
		var sq := PhysicsShapeQueryParameters3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(size.x, 1.8, size.y)
		sq.shape = box
		sq.transform = Transform3D(xf.basis, xf.origin + Vector3(0.0, 1.15, 0.0))
		var bodies: Array[String] = []
		for h: Dictionary in space.intersect_shape(sq, 32):
			var c: Object = h["collider"]
			if c is Node and home.is_ancestor_of(c as Node):
				bodies.append(String((c as Node).name))
		_check(bodies.is_empty(), "%s: no BE6Home body in its box (%s)" % [rq["label"], ", ".join(bodies)])
		_check(bool(roam.call("cine_stage_ok", xf, rq["stage"])), "%s: the baked stage still passes cine_stage_ok" % rq["label"])
	_check(n >= 9, "the BE6 stages were checked (%d)" % n)
	print("  %d stages at BE6 checked, %d home items" % [n, items.size()])
	# the island and every other Landmarks disc, the keep-clear circles: no home mesh vertex or body inside
	var pts: PackedVector3Array = _home_points()
	var discs: Array = Landmarks.keepout(MapData.load_default())
	var isl: int = 0
	var door2 := Vector2(BE6Site.door().x, BE6Site.door().z)
	for d: Array in discs:
		if is_equal_approx(float(d[1]), Landmarks.KEEP_ISLAND_R) and (d[0] as Vector2).distance_to(door2) < 150.0:
			isl += 1
			print("  the Beverly island disc: %.1f m from the lobby door" % (d[0] as Vector2).distance_to(door2))
	_check(isl == 1, "the Beverly island's disc is near BE6 (%d)" % isl)
	var bad_disc: int = 0
	for p: Vector3 in pts:
		for d2: Array in discs:
			if Vector2(p.x, p.z).distance_to(d2[0]) < float(d2[1]):
				bad_disc += 1
				break
	_check(bad_disc == 0, "nothing of BE6Home lies inside a Landmarks keep-out disc, the island included (%d points)" % bad_disc)
	var bad_keep: Array[String] = []
	for p2: Vector3 in pts:
		if p2.y > 0.16 and p2.y < 2.5 and BE6Site.in_keep_clear(p2):
			var f: Vector2 = _fr(p2)
			if f.y > 0.04:   # the podium skin and the notice board stay on the wall (f <= 0.035), inside the circles' edge
				bad_keep.append("(r %.1f, f %.1f, y %.1f)" % [f.x, f.y, p2.y])
	_check(bad_keep.is_empty(), "nothing of BE6Home stands in a keep-clear circle off the wall (%s)" % ", ".join(bad_keep.slice(0, 5)))


## BE6Home's meshes as cinematic clutter items, the way FreeRoam._cine_clutter_items makes them (a mesh wider than
## CINE_BIG_MESH as its vertices, any other as its AABB), hidden ones (the night glow) included.
func _home_items() -> Array:
	var out: Array = []
	for mi: MeshInstance3D in _meshes():
		var gt: Transform3D = mi.global_transform
		var ab: AABB = gt * mi.get_aabb()
		if ab.size.x <= 30.0 and ab.size.z <= 30.0:
			out.append({"name": String(mi.name), "aabb": ab})
			continue
		var pts := PackedVector3Array()
		for si: int in mi.mesh.get_surface_count():
			var arr: Array = mi.mesh.surface_get_arrays(si)
			for v: Vector3 in arr[Mesh.ARRAY_VERTEX]:
				pts.append(gt * v)
		out.append({"name": String(mi.name), "pts": pts})
	return out


## Every vertex of every BE6Home mesh below 30 m (world), plus every collision box's corners.
func _home_points() -> PackedVector3Array:
	var out := PackedVector3Array()
	for mi: MeshInstance3D in _meshes():
		var gt: Transform3D = mi.global_transform
		for si: int in mi.mesh.get_surface_count():
			var arr: Array = mi.mesh.surface_get_arrays(si)
			for v: Vector3 in arr[Mesh.ARRAY_VERTEX]:
				var w: Vector3 = gt * v
				if w.y < 30.0:
					out.append(w)
	for cs: Node in home.find_children("*", "CollisionShape3D", true, false):
		var c: CollisionShape3D = cs
		if not (c.shape is BoxShape3D):
			continue
		var h: Vector3 = (c.shape as BoxShape3D).size * 0.5
		for k: int in 8:
			var w2: Vector3 = c.global_transform * Vector3(h.x if k & 1 else -h.x, h.y if k & 2 else -h.y, h.z if k & 4 else -h.z)
			if w2.y < 30.0:
				out.append(w2)
	return out


func _meshes() -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for n: Node in home.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		if mi.mesh != null:
			out.append(mi)
	return out


# ---------------------------------------------------------------------------
# F. keepout
# ---------------------------------------------------------------------------
func _keepout() -> void:
	print("-- F. keepout")
	var md: MapData = MapData.load_default()
	var t0: int = Time.get_ticks_usec()
	var ko: Array = BE6Home.keepout(md)
	var us: int = Time.get_ticks_usec() - t0
	print("  %d discs in %d us" % [ko.size(), us])
	_check(ko.size() >= 8 and us < 5000, "keepout() is cheap (%d discs, %d us)" % [ko.size(), us])
	_check(str(ko) == str(BE6Home.keepout(md)) and BE6Home.keepout(null).is_empty(), "keepout() is pure")
	var in_disc := func(p: Vector3) -> bool:
		for d: Array in ko:
			if Vector2(p.x, p.z).distance_to(d[0]) <= float(d[1]):
				return true
		return false
	var out: Array[String] = []
	for cs: Node in home.find_children("*", "CollisionShape3D", true, false):
		var c: CollisionShape3D = cs
		if not (c.shape is BoxShape3D) or c.global_position.y > 10.0:
			continue   # the room's colliders are 19 m up
		var h: Vector3 = (c.shape as BoxShape3D).size * 0.5
		for k: int in 8:
			var w: Vector3 = c.global_transform * Vector3(h.x if k & 1 else -h.x, h.y if k & 2 else -h.y, h.z if k & 4 else -h.z)
			if not in_disc.call(w):
				out.append("%s %s" % [c.get_parent().name, _fr(w)])
				break
	for p2: Vector3 in [HomeRoom.car2_point(), BE6Site.lift(), BE6Builder.barrier_post()]:
		if not in_disc.call(p2):
			out.append("point %s" % _fr(p2))
	for i: int in 24:
		var jp: Vector3 = BE6Regulars.jog_point(BE6Regulars.jog_length() * float(i) / 24.0)
		if not in_disc.call(jp):
			out.append("loop %s" % _fr(jp))
	_check(out.is_empty(), "every ground collider, both lift posts, the barrier and the jogger's loop inside a disc (%s)" % ", ".join(out.slice(0, 5)))
	var isl: Array = []
	var door2 := Vector2(BE6Site.door().x, BE6Site.door().z)
	for d2: Array in Landmarks.keepout(md):
		if is_equal_approx(float(d2[1]), Landmarks.KEEP_ISLAND_R) and (d2[0] as Vector2).distance_to(door2) < 150.0:
			isl = d2
	var overlap: int = 0
	for d3: Array in ko:
		if not isl.is_empty() and (d3[0] as Vector2).distance_to(isl[0]) < float(d3[1]) + float(isl[1]):
			overlap += 1
	_check(overlap == 0, "no home disc touches the island's (%d)" % overlap)


# ---------------------------------------------------------------------------
# E. RoomDecor
# ---------------------------------------------------------------------------
func _decor() -> void:
	print("-- E. decor")
	var rm: HomeRoom = home.get("room")
	var dc: RoomDecor = rm.decor as RoomDecor if rm != null else null
	if not _check(dc != null and dc.get_parent() == rm.room_root, "RoomDecor sits in the room"):
		return
	_check(dc.count() == 0 and dc.shelf_text() == RoomDecor.T_EMPTY, "no keepsakes on a fresh profile")
	var box: AABB = RoomBuilder.room_box().grow(0.02)
	var bad: Array[String] = []
	for id: String in RoomDecor.KNOWN.keys():
		if not box.has_point(RoomDecor.KNOWN[id][1]):
			bad.append(id)
	for i: int in 14:
		if not box.has_point(RoomDecor.generic_pos(i)):
			bad.append("generic %d" % i)
	_check(bad.is_empty(), "every known place and generic slot is inside the room (%s)" % ", ".join(bad))
	var tight: Array[String] = []
	var kk: Array = RoomDecor.KNOWN.keys()
	for a: int in kk.size():
		for b: int in range(a + 1, kk.size()):
			if (RoomDecor.KNOWN[kk[a]][1] as Vector3).distance_to(RoomDecor.KNOWN[kk[b]][1]) < 0.1:
				tight.append("%s/%s" % [kk[a], kk[b]])
	_check(tight.is_empty(), "every known thing has a place of its own (%s)" % ", ".join(tight))
	for c: String in ["vovinam", "lop_hoc", "do_an", "can_tin", "coi_thi"]:
		for n: int in [2, 4]:
			var rid: String = StoryClasses.reward_id(c, n)
			_check(RoomDecor.KNOWN.has(rid), "the class reward %s has its own place" % rid)
	var earned: Array[String] = ["decor.vovinam_2", "decor.do_an_4", "decor.coc_vang", "decor.the_sinh_vien_vang", "decor.po_do",
		"decor.ve_xe_buyt", "decor.ao_khoac_moi", "decor.zz_test_item", "toy.da_cau"]
	for id2: String in earned:
		Progress.unlock(id2, true)
	dc.refresh()
	_check(dc.count() == earned.size(), "one slot per earned decor id (%d of %d)" % [dc.count(), earned.size()])
	_check(dc.slots.has("decor.ao_khoac_moi") and not bool(dc.slots["decor.ao_khoac_moi"]["known"]) and dc.find_child("Label_ao_khoac_moi", false, false) != null,
		"an unknown id gets a generic shelf slot with its label")
	var lab: Label3D = dc.find_child("Label_ao_khoac_moi", false, false) as Label3D
	_check(lab != null and lab.text == RoomDecor.T_GENERIC, "the generic label reads Kỷ vật, never the raw id (%s)" % (lab.text if lab else "-"))
	_check((dc.slots["decor.vovinam_2"]["pos"] as Vector3) == RoomDecor.KNOWN["decor.vovinam_2"][1] and String(dc.slots["decor.vovinam_2"]["name"]) == "poster \"Đai vàng\"",
		"the Đai vàng poster takes its own place and name")
	var pos: Array[Vector3] = []
	var close: int = 0
	for id3: String in dc.slots.keys():
		var p: Vector3 = dc.slots[id3]["pos"]
		for q: Vector3 in pos:
			if p.distance_to(q) < 0.1:
				close += 1
		pos.append(p)
	_check(close == 0, "no two slots share a place")
	_check(dc.mesh != null and dc.mesh.mesh.get_surface_count() == 1, "one merged decor mesh")
	_check(dc.shelf_text().begins_with("Kỷ vật trong phòng: 9 món") and dc.shelf_text().ends_with("..."), "the shelf's line counts them (%s)" % dc.shelf_text())
	var nb: int = dc.builds
	dc.refresh()
	_check(dc.builds == nb, "refresh without a change rebuilds nothing")
	# from the file: a fresh load of the temp profile gives the same slots
	Progress.flush()
	Progress.reset_for_test()
	var d2 := RoomDecor.new()
	rm.room_root.add_child(d2)
	d2.setup()
	_check(d2.count() == earned.size() and d2.ids == dc.ids, "the slots come back from the unlock file (%d)" % d2.count())
	d2.queue_free()
	rm.use_shelf()
	_check(String(roam.get("_hint_flash")) == dc.shelf_text(), "the shelf's [E] shows the line")


# ---------------------------------------------------------------------------
# D. Phòng 0611
# ---------------------------------------------------------------------------
class StubDirector extends Node:
	var spawn: Variant = null
	var kind: String = "bed"
	var completed: String = ""
	var day: int = 3
	var used: bool = true
	var step: String = "d3_free"
	var flags: Dictionary = {}
	func beat() -> Dictionary:
		return {"id": "d3_bed", "kind": kind}
	func complete_step(id: String) -> bool:
		completed = id
		return true
	func slot_used() -> bool:
		return used
	func in_free_beat() -> bool:
		return kind == "free"
	func end_free_beat() -> bool:
		completed = "end_free_beat"
		return true


class StubWanted extends WantedDirector:
	var decay: Array = []
	var changed: int = 0
	var refuse: bool = false
	func in_room_decay(on: bool) -> void:
		decay.append(on)
	func change_clothes() -> bool:
		changed += 1
		return not refuse
	func clothes_cooldown() -> float:
		return 120.0 if refuse else 0.0


var room: HomeRoom
var stub_w: StubWanted
var real_w: Variant
var d_step: int = 0
var cine: Node = null
var t_step: int = 0
var clock0: float = 0.0
var samples: Array[float] = []
var where_at: String = "room"
const FRAME_N: int = 120
const SETTLE_N: int = 30
var settle: int = 0


func _room_sync() -> void:
	print("-- D. room")
	room = home.get("room")
	if not _check(room != null, "the room controller exists"):
		return
	_check(room.room_root != null and not room.room_root.visible, "the room is built and hidden while nobody is in it")
	_check(room.post != null and room.post.global_position.distance_to(HomeRoom.car2_point()) < 0.01, "the second car's post at lift() + right * 2.4")
	_check(absf(_fr(HomeRoom.car2_point()).x - _fr(BE6Site.lift()).x - 2.4) < 0.01, "car 2 is 2.4 m right of the first car")
	var b: Dictionary = Interact.best(HomeRoom.car2_point(), false, roam)
	_check(String(b.get("label", "")) == HomeRoom.T_UP, "[E] at car 2 reads Lên phòng 0611 (%s)" % b.get("label", ""))
	var b1: Dictionary = Interact.best(BE6Site.lift(), false, roam)
	_check(String(b1.get("label", "")) != HomeRoom.T_UP, "LiftPanel keeps the first car's [E] (%s)" % b1.get("label", ""))
	var b2: Dictionary = Interact.best(RoomBuilder.fixture_point("bed"), false, roam)
	_check(String(b2.get("label", "")) != HomeRoom.T_BED, "no room [E] while outside")
	# a stub wanted (world2's calls) replaces the real one for the room part
	real_w = roam.get("wanted")
	stub_w = StubWanted.new()
	roam.set("wanted", stub_w)
	stub_w.seen = true
	var pl: Node3D = roam.get("player")
	pl.call("teleport", HomeRoom.car2_point(), HomeRoom.yaw())
	_check(not room.go_up() and not room.in_room and String(roam.get("_hint_flash")) == HomeRoom.T_SEEN, "refused while seen: Đang bị để ý, chưa lên được")
	stub_w.seen = false
	_check(room.go_up() and room.busy, "the trip up starts (a fade)")


func _room_async() -> bool:
	if frames > 3000:
		fails.append("room step %d timed out" % d_step)
		return _finish()
	if room == null:
		return _finish()
	match d_step:
		0:
			if room.busy:
				return false
			_room_inside()
			d_step = 1
			_check(room.go_down() and room.busy, "the trip down starts")
		1:
			if room.busy:
				return false
			_room_down()
			_cine_start()
			d_step = 2
		2:
			if Time.get_ticks_msec() - t_step < 700:   # about three paused ticks
				return false
			_cine_paused()
			d_step = 3
		3:
			if Time.get_ticks_msec() - t_step < 600:   # unpaused ticks again
				return false
			_cine_after()
			where_at = "room"
			d_step = 4
		4:
			if _sample():
				pl0().call("teleport", BE6Site.spawn().origin, HomeRoom.yaw())
				room.tick()
				where_at = "forecourt"
				d_step = 5
		5:
			if _sample():
				_check(not room.in_room, "back on the forecourt")
				return _finish()
	return false


func _room_inside() -> void:
	_check(room.in_room and room.trips == 1, "in the room after the fade")
	_check(bool(roam.get_meta(&"in_room", false)) and bool(roam.get_meta(&"mayhem_off", false)), "in_room and mayhem_off set")
	_check(stub_w.decay == [true], "wanted.in_room_decay(true) called (%s)" % str(stub_w.decay))
	_check(room.room_root.visible and room.player_inside(), "the room shows, the player stands in it (%s)" % room.local_player())
	_check(bool(roam.call("mayhem_blocked")), "mayhem_blocked() inside")
	var lp: Vector3 = room.local_player()
	_check(absf(lp.y) < 0.3, "the player stands on the room floor (%.2f)" % lp.y)
	var want: Dictionary = {"door": HomeRoom.T_DOWN, "bed": HomeRoom.T_NOT_SLEEPY, "wardrobe": HomeRoom.T_WARDROBE, "laptop": HomeRoom.T_DESK,
		"folder": HomeRoom.T_PROFILE, "shelf": HomeRoom.T_SHELF, "fridge": HomeRoom.T_FRIDGE}
	for n: String in want.keys():
		var b: Dictionary = Interact.best(RoomBuilder.fixture_point(n) + Vector3(0.0, 0.05, 0.0), false, roam)
		_check(String(b.get("label", "")) == String(want[n]), "[E] at the %s reads %s (%s)" % [n, want[n], b.get("label", "")])
	# [F] is eaten: the bike stays downstairs
	var bike: Node3D = roam.get("bike")
	var bp: Vector3 = bike.global_position if bike else Vector3.ZERO
	var ev := InputEventKey.new()
	ev.keycode = KEY_F
	ev.physical_keycode = KEY_F
	ev.pressed = true
	root.push_input(ev)
	_check(not bool(roam.get("mounted")) and (bike == null or bike.global_position.distance_to(bp) < 0.01), "[F] in the room does nothing to the bike")
	# the bed: a stub director's bed beat completes, a used free beat ends, no such beat says Chưa buồn ngủ
	var st := StoryRoam.new()
	var dir := StubDirector.new()
	st.roam = roam
	st.director = dir
	var old_sr: Variant = roam.get("story_roam")
	roam.set("story_roam", st)
	var bed_p: Vector3 = RoomBuilder.fixture_point("bed") + Vector3(0.0, 0.05, 0.0)
	_check(String(Interact.best(bed_p, false, roam).get("label", "")) == HomeRoom.T_BED, "a bed beat: the bed reads Đi ngủ (kết thúc ngày)")
	# S2: wanted, the bed refuses the way the pink marker does
	stub_w.stars = 1
	roam.set("_hint_flash", "")
	room.use_bed()
	_check(dir.completed == "" and String(roam.get("_hint_flash")) == StoryRoam.BLOCKED_HINT, "wanted: the bed refuses with the marker's hint (%s)" % dir.completed)
	stub_w.stars = 0
	room.use_bed()
	_check(dir.completed == "d3_bed" and dir.spawn == null, "the bed completes the bed beat (%s)" % dir.completed)
	dir.kind = "free"
	dir.completed = ""
	var fl: String = String(Interact.best(bed_p, false, roam).get("label", ""))
	_check(fl == StoryRoam.bed_label(dir.beat()), "a free beat: the bed reads the marker's bed_label (%s)" % fl)
	room.use_bed()
	_check(dir.completed == "end_free_beat", "the bed ends a used free beat (%s)" % dir.completed)
	# an unused free beat: the bed asks; the confirm holds anywhere in the room (the in_room meta), then sleeps the slot
	dir.completed = ""
	dir.used = false
	st.ui = CanvasLayer.new()
	room.use_bed()
	_check(st.sleep_confirm_open() and dir.completed == "", "an unused free beat: the bed opens the sleep confirm")
	var o: Transform3D = RoomBuilder.origin_xf()
	var far_p: Vector3 = o * Vector3(0.0, 0.05, 0.0)
	for c: Vector3 in [Vector3(2.4, 0.05, 1.8), Vector3(-2.4, 0.05, 1.8), Vector3(2.4, 0.05, -1.8), Vector3(-2.4, 0.05, -1.8)]:
		if (o * c).distance_to(bed_p) > far_p.distance_to(bed_p):
			far_p = o * c
	pl0().call("teleport", far_p, HomeRoom.yaw())
	var away: float = Vector2(far_p.x, far_p.z).distance_to(Vector2(bed_p.x, bed_p.z))
	_check(st.sleep_still_valid(), "the confirm still holds across the room (%.1f m from the bed, marker radius %.1f)" % [away, StoryRoam.MARKER_RADIUS])
	_check(st.confirm_sleep() and dir.completed == "end_free_beat", "[Enter] sleeps the free beat away (%s)" % dir.completed)
	dir.used = true
	dir.kind = "stage"
	roam.set("_hint_flash", "")
	_check(String(Interact.best(bed_p, false, roam).get("label", "")) == HomeRoom.T_NOT_SLEEPY, "no bed beat: the bed reads Chưa buồn ngủ")
	room.use_bed()
	_check(String(roam.get("_hint_flash")) == HomeRoom.T_NOT_SLEEPY, "no bed beat: Chưa buồn ngủ")
	# the fridge: once a story day, kept in the story's flags (the director outlives the free-roam scene)
	_check(room.fridge_key() == "day_3_0", "the fridge counts story days (%s)" % room.fridge_key())
	room.use_fridge()
	_check(String(roam.get("_hint_flash")) == HomeRoom.T_FRIDGE_OK, "the first trà đá of the day is free")
	_check(String(dir.flags.get("fridge_day", "")) == "day_3_0", "the day of the free trà đá is in the story's flags")
	room.use_fridge()
	_check(String(roam.get("_hint_flash")) == HomeRoom.T_FRIDGE_EMPTY, "the second one is not")
	dir.flags["free_days"] = 2
	room.use_fridge()
	_check(String(roam.get("_hint_flash")) == HomeRoom.T_FRIDGE_OK, "a free day after the ending is a new day")
	dir.day = 4
	room.use_fridge()
	_check(String(roam.get("_hint_flash")) == HomeRoom.T_FRIDGE_OK, "a new day, a new trà đá")
	roam.set("story_roam", old_sr)
	st.ui.free()
	st.free()
	dir.free()
	# KHÁM PHÁ CAMPUS: once a game launch (a static)
	HomeRoom.fridge_free = false
	room.use_fridge()
	_check(String(roam.get("_hint_flash")) == HomeRoom.T_FRIDGE_OK and HomeRoom.fridge_free, "free roam: the first trà đá is free")
	room.use_fridge()
	_check(String(roam.get("_hint_flash")) == HomeRoom.T_FRIDGE_EMPTY, "free roam: once a launch")
	HomeRoom.fridge_free = false
	# the wardrobe calls change_clothes, then the phone's wardrobe page
	stub_w.stars = 0
	room.use_wardrobe()
	_check(stub_w.changed == 0, "nobody after him: the wardrobe opens without a change of clothes")
	stub_w.stars = 1
	room.use_wardrobe()
	_check(stub_w.changed == 1 and String(roam.get("_hint_flash")) == Outfits.T_CHANGE_OK % 1, "wanted: wanted.change_clothes(), and it says so (%s)" % roam.get("_hint_flash"))
	var ph: Object = roam.call("active_phone")
	if ph != null and bool(ph.call("is_open")):
		_check(String(ph.get("page")) == "wardrobe", "the phone shows the wardrobe page (%s)" % ph.get("page"))
		ph.call("close")
	# w10-world2 fix round M7: with stars, a refused change says why (the cooldown left)
	stub_w.stars = 2
	stub_w.refuse = true
	room.use_wardrobe()
	_check(stub_w.changed == 2 and String(roam.get("_hint_flash")) == Outfits.T_CHANGE_WAIT % 120,
		"a refused clothes change shows the cooldown (%s)" % roam.get("_hint_flash"))
	stub_w.refuse = false
	stub_w.stars = 0
	var ph2: Object = roam.call("active_phone")
	if ph2 != null and bool(ph2.call("is_open")):
		ph2.call("close")


func _room_down() -> void:
	_check(not room.in_room and not bool(roam.get_meta(&"in_room", true)) and not bool(roam.get_meta(&"mayhem_off", true)), "the metas clear on the way down")
	_check(stub_w.decay == [true, false], "in_room_decay(false) on the way down (%s)" % str(stub_w.decay))
	_check(not room.room_root.visible, "the room hides again")
	var pl: Node3D = roam.get("player")
	_check(pl.global_position.distance_to(HomeRoom.out_xf().origin) < 0.5, "the player is back in front of car 2")
	# leaving another way: teleported out, the 4 Hz tick clears the metas
	room.enter_room()
	_check(room.in_room, "in again")
	pl.call("teleport", BE6Site.spawn().origin, HomeRoom.yaw())
	room.tick()
	_check(not room.in_room and not bool(roam.get_meta(&"in_room", true)), "teleported out: the tick clears in_room")
	roam.set("wanted", real_w)
	stub_w.free()


func pl0() -> Node3D:
	return roam.get("player") as Node3D


## B1 / M1: a real cinematic (FreeRoam.play_cinematic pauses the tree) starts during the trip down.
func _cine_start() -> void:
	print("-- D2. a cinematic during the trip")
	var rg: BE6Regulars = home.get("regulars")
	room.enter_room()
	rg.tick(0.25)
	_check(rg.shown and room.room_root.visible, "before it: the regulars and the room show")
	_check((home.get("tick_timer") as Timer).process_mode == Node.PROCESS_MODE_ALWAYS, "the 4 Hz tick runs while the tree is paused")
	_check(room.go_down() and room.busy, "a trip down starts")
	cine = roam.call("play_cinematic", CineTimeline.load_slot("cine_d4_stare"), {"manual": true, "music": false, "fade": false, "xf": BE6Site.spawn()})
	_check(cine != null and paused, "a real cinematic pauses the tree during the trip")
	clock0 = rg._clock
	t_step = Time.get_ticks_msec()


func _cine_paused() -> void:
	var rg: BE6Regulars = home.get("regulars")
	var vis: Array[String] = []
	for id: String in rg.people.keys():
		if (rg.people[id] as Node3D).visible:
			vis.append(id)
	_check(not rg.shown and vis.is_empty() and not rg.bubble.visible, "paused in a cinematic: every regular hides (%s)" % ", ".join(vis))
	_check(not room.room_root.visible, "paused in a cinematic: the room hides")
	_check(not room.busy and not room._fade.visible and room._fade.modulate.a == 0.0, "the trip is cut short, no black overlay over the cinematic")
	_check(rg._clock == clock0, "the paused tick does nothing else (the regulars' clock stands: %.2f)" % rg._clock)
	if cine != null and is_instance_valid(cine):
		cine.call("_finish", true)
	_check(not paused, "the cinematic ends, the tree runs")
	t_step = Time.get_ticks_msec()


func _cine_after() -> void:
	var rg: BE6Regulars = home.get("regulars")
	_check(roam.get("cine_player") == null and rg.shown, "after the cinematic the regulars show again")
	_check(room.in_room == room.player_inside() and room.room_root.visible == room.in_room, "after it the room shows exactly while the player is in it (%s)" % room.in_room)
	# M4: a spawn in the room without the trip (a saved spot) -> the tick sets in_room, the door [E] works
	room.leave_room()
	_check(not room.in_room, "out again")
	pl0().call("teleport", RoomBuilder.origin_xf() * Vector3(0.6, 0.05, 0.6), HomeRoom.yaw())
	room.tick()
	_check(room.in_room and bool(roam.get_meta(&"in_room", false)) and room.room_root.visible, "spawned in the room: the tick sets in_room and shows the room")
	var b: Dictionary = Interact.best(RoomBuilder.fixture_point("door") + Vector3(0.0, 0.05, 0.0), false, roam)
	_check(String(b.get("label", "")) == HomeRoom.T_DOWN, "spawned in the room: the door [E] reads Xuống sảnh (%s)" % b.get("label", ""))


## Plan task 7: the mean process and physics frame times over FRAME_N frames (true once printed).
func _sample() -> bool:
	settle += 1
	if settle <= SETTLE_N:
		return false   # the first frames after a move (the teleport, the room showing) are not the steady frame
	samples.append(float(Performance.get_monitor(Performance.TIME_PROCESS)) * 1000.0)
	samples.append(float(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0)
	if samples.size() < FRAME_N * 2:
		return false
	var pr: float = 0.0
	var ph: float = 0.0
	for i: int in FRAME_N:
		pr += samples[i * 2]
		ph += samples[i * 2 + 1]
	samples.clear()
	settle = 0
	print("  frame time %s: process %.2f ms, physics %.2f ms (mean of %d frames)" % [where_at, pr / FRAME_N, ph / FRAME_N, FRAME_N])
	return true


# ---------------------------------------------------------------------------
# C. the regulars
# ---------------------------------------------------------------------------
func _regulars() -> void:
	print("-- C. regulars")
	var rg: BE6Regulars = home.get("regulars")
	_check(rg != null and rg.people.size() == 5, "five regulars built (%d)" % (rg.people.size() if rg else -1))
	if rg == null:
		return
	var ms_line: PackedStringArray = []
	for id: String in rg.build_ms.keys():
		ms_line.append("%s %.1f" % [id, float(rg.build_ms[id])])
	print("  build ms: ", ", ".join(ms_line))
	var space: PhysicsDirectSpaceState3D = roam.get_world_3d().direct_space_state
	var boxes: Array = _stage_boxes()
	# the stall ladies at their real carts (ShopHost.place_all, the carts players buy from)
	var placed: Dictionary = ShopHost.place_all(roam)
	var lady_cart: Dictionary = {"co_o_bu": "banh_mi", "co_sau_hong": "tra_da"}
	var carts: Dictionary = {}   # place id -> its pos
	for cid: String in lady_cart.values():
		if _check(placed.has(cid), "ShopHost placed the %s cart" % cid):
			carts[cid] = placed[cid]["pos"]
	for lid: String in lady_cart.keys():
		var cid2: String = lady_cart[lid]
		if not placed.has(cid2):
			continue
		_check(rg.carts.has(lid), "%s stands at her %s cart (not the fallback post)" % [lid, cid2])
		var cpos: Vector3 = placed[cid2]["pos"]
		var cfr: Vector3 = placed[cid2]["front"]
		for nt2: bool in [false, true]:
			var lp2: Vector3 = rg.post_of(lid, nt2)
			var dc: float = Vector2(lp2.x, lp2.z).distance_to(Vector2(cpos.x, cpos.z))
			var dfr: float = Vector2(lp2.x, lp2.z).distance_to(Vector2(cfr.x, cfr.z))
			print("  %s %s: %.2f m from the %s cart, %.2f m from its [E] point" % [lid, "night" if nt2 else "day", dc, cid2, dfr])
			_check(dc >= 1.5 and dc <= 3.0 and dfr > ShopHost.USE_M, "%s %s: %.2f m from her cart (1.5-3), %.2f m from its [E] point (over %.1f)" % [lid, "night" if nt2 else "day", dc, dfr, ShopHost.USE_M])
	_check((rg.people["co_o_bu"] as Node3D).global_position.distance_to(rg.post_of("co_o_bu", false)) < 0.01, "cô Ổ Bự is placed at her cart post")
	var pts: Array = []   # [label, point]
	for id: String in BE6Regulars.ids():
		if id == "jogger":
			continue
		for nt: bool in [false, true]:
			pts.append(["%s %s" % [id, "night" if nt else "day"], rg.post_of(id, nt)])
	var n_jog: int = 48
	var pad_c: Vector2 = _fr(BE6Site.playground(roam))
	var half: Vector2 = BE6Site.PLAYGROUND_SIZE * 0.5
	var on_pad: int = 0
	for i: int in n_jog:
		var jp: Vector3 = BE6Regulars.jog_point(BE6Regulars.jog_length() * float(i) / float(n_jog))
		pts.append(["jogger %d" % i, jp])
		var jf: Vector2 = _fr(jp) - pad_c
		if absf(jf.x) < half.x + 0.3 and absf(jf.y) < half.y + 0.3:
			on_pad += 1
	_check(on_pad == 0, "the jogger's loop stays off the playground pad (%d points)" % on_pad)
	var c0: Vector3 = BE6Regulars.jog_point(0.0)
	_check(c0.distance_to(BE6Regulars.jog_point(BE6Regulars.jog_length())) < 0.01, "the jogger's loop closes")
	# the jogger: the loop sampled once in setup, the model cached; a frame is one lerp along it
	_check(rg._jog_pts.size() == BE6Regulars.JOG_SAMPLES + 1 and rg._jog_yaw.size() == BE6Regulars.JOG_SAMPLES and rg._jog_model != null
		and rg._jog_root == rg.people["jogger"], "the jogger's loop is sampled once and his model cached")
	var s0: float = rg.jog_s
	rg._process(0.5)
	var ds: float = fposmod(rg.jog_s - s0, rg._jog_len)
	var off: float = rg._jog_root.global_position.distance_to(BE6Regulars.jog_point(rg.jog_s))
	_check(absf(ds - BE6Regulars.JOG_SPEED * 0.5) < 0.001 and off < 0.05, "a frame moves the jogger JOG_SPEED * dt along the loop (%.3f m, %.3f m off)" % [ds, off])
	var bad: Array[String] = []
	var sphere := SphereShape3D.new()
	sphere.radius = 0.3
	for e: Array in pts:
		var p: Vector3 = e[1]
		var lab: String = e[0]
		var y: float = _floor_y(space, p, false)
		if absf(y - p.y) > 0.03:
			bad.append("%s: floor y %.2f (post %.2f)" % [lab, y, p.y])
		var sq := PhysicsShapeQueryParameters3D.new()
		sq.shape = sphere
		sq.transform = Transform3D(Basis.IDENTITY, p + Vector3(0.0, 0.9, 0.0))
		var hits: Array[Dictionary] = space.intersect_shape(sq, 4)
		if not hits.is_empty():
			bad.append("%s: in a body (%s)" % [lab, (hits[0]["collider"] as Node).name])
		if BE6Site.in_keep_clear(p):
			bad.append("%s: in a keep-clear circle" % lab)
		for bx: Array in boxes:
			var loc: Vector3 = (bx[1] as Transform3D).affine_inverse() * p
			var sz: Vector2 = bx[2]
			if absf(loc.x) < sz.x * 0.5 + 0.6 and absf(loc.z) < sz.y * 0.5 + 0.6:
				bad.append("%s: in the stage box of %s" % [lab, bx[0]])
		var own: String = String(lady_cart.get(lab.get_slice(" ", 0), ""))
		for cid3: String in carts.keys():
			var cp3: Vector3 = carts[cid3]
			if cid3 != own and Vector2(p.x, p.z).distance_to(Vector2(cp3.x, cp3.z)) < 3.0:
				bad.append("%s: within 3 m of the %s cart" % [lab, cid3])
	_check(bad.is_empty(), "every post and the loop: on the floor, no body, no stage box, no keep-clear, 3 m from other carts (%s)" % "; ".join(bad.slice(0, 6)))
	print("  %d posts and loop points checked" % pts.size())
	# the line: walk up to chú Tám
	var pl: Node3D = roam.get("player")
	pl.global_position = rg.people["chu_tam"].global_position - BE6Site.fwd() * 1.2
	rg.said["chu_tam"] = 0.0
	rg.tick(0.25)
	_check(rg.speaker == "chu_tam" and rg.bubble.visible and rg.bubble.text.contains("Xe dắt bộ nha con"), "chú Tám says his line within SAY_R (%s, %s)" % [rg.speaker, rg.bubble.text])
	for e2: Dictionary in BE6Regulars.REGULARS:
		_check(String(e2["line"]) != "" and String(e2["preset"]) != "", "%s has a line and a preset" % e2["id"])
	# the night posts are taken when tod_preset is night
	roam.set("tod_preset", "night")
	rg.tick(0.25)
	_check(rg.night and rg.people["chu_tam"].global_position.distance_to(BE6Regulars.post("chu_tam", true)) < 0.01, "the night posts at night")
	roam.set("tod_preset", "")
	# hidden in a cinematic
	var cp := CinePlayer.new()
	roam.set("cine_player", cp)
	rg.tick(0.25)
	_check(not rg.shown and not (rg.people["co_o_bu"] as Node3D).visible and not rg.bubble.visible, "the regulars hide during a cinematic")
	roam.set("cine_player", null)
	cp.free()
	rg.tick(0.25)
	_check(rg.shown, "the regulars come back after the cinematic")


## Every baked stage box within 100 m of the door: [label, xf, size].
func _stage_boxes() -> Array:
	var out: Array = []
	var st := StoryRoam.new()
	st.roam = roam
	st._compute_anchors()
	for rq: Dictionary in CineStage.requests(st):
		var bk: Dictionary = CineStage.baked(rq["stage"])
		if bk.is_empty() or bk.has("none"):
			continue
		var xf: Transform3D = bk["xf"]
		if xf.origin.distance_to(BE6Site.door()) <= 100.0:
			out.append([rq["label"], xf, (rq["stage"] as Dictionary).get("size", Vector2(14.0, 10.0))])
	return out


func _finish() -> bool:
	if is_instance_valid(roam):
		roam.queue_free()
	Progress.reset_for_test()
	TmpUser.cleanup()
	if fails.is_empty():
		print("SUCCESS test_be6_home")
	else:
		print("FAIL test_be6_home: %d" % fails.size())
	quit(0 if fails.is_empty() else 1)
	return true
