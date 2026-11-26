# File: res://tests/test_be6_home.gd
# Headless test of BE6 as home (Wave 10 stream home, spec 13.1, 13.2) on the real FreeRoam world:
#   A. the build: BE6Home attached by RoamExtras, its build under BUILD_MS, the podium, the glow (vice_neon, hidden by
#      day), the labels, the red light; the moved playground and the booth stand on the forecourt (y 0, not the road);
#      the notice board row of BE6Site and the board on the wall behind its point.
#   B. the cinematics: nothing of BE6Home (every mesh, the night glow included, every collider, the regulars) is clutter
#      or a body inside any baked stage box near BE6 (FreeRoam's own scan rule), every such stage still passes
#      cine_stage_ok; nothing inside a Landmarks keep-out disc (the Beverly island) or a BE6Site keep-clear circle.
#   C. the regulars: five, every day and night post (and the jogger's loop) on the forecourt floor, clear of bodies, out of
#      every baked stage box near BE6 and every keep-clear circle, 3 m or more from the stalls; the line within SAY_R;
#      hidden during a cinematic.
# Run:  bash tools/gdtest.sh tests/test_be6_home.gd
extends SceneTree

const WATCHDOG_FRAMES: int = 6000
const BUILD_MS: float = 250.0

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
			(home.get("regulars") as BE6Regulars).build_all()
			_cinematics()
			_regulars()
			return _finish()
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
	print("  build %.1f ms" % ms)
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
	# the playground centre stays free (the lost card and the regulars stand there), the bench faces +fwd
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
	var stalls: Array[Vector3] = [BE6Site.stall_banh_mi(roam), BE6Site.stall_tra_da(roam)]
	var pts: Array = []   # [label, point]
	for id: String in BE6Regulars.ids():
		if id == "jogger":
			continue
		for nt: bool in [false, true]:
			pts.append(["%s %s" % [id, "night" if nt else "day"], BE6Regulars.post(id, nt)])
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
	var bad: Array[String] = []
	var sphere := SphereShape3D.new()
	sphere.radius = 0.3
	for e: Array in pts:
		var p: Vector3 = e[1]
		var lab: String = e[0]
		var y: float = _floor_y(space, p, false)
		if absf(y) > 0.03:
			bad.append("%s: floor y %.2f" % [lab, y])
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
		for st: Vector3 in stalls:
			if Vector2(p.x, p.z).distance_to(Vector2(st.x, st.z)) < 3.0:
				bad.append("%s: within 3 m of a stall" % lab)
	_check(bad.is_empty(), "every post and the loop: forecourt floor, no body, no stage box, no keep-clear, 3 m from stalls (%s)" % "; ".join(bad.slice(0, 6)))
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
	if fails.is_empty():
		print("SUCCESS test_be6_home")
	else:
		print("FAIL test_be6_home: %d" % fails.size())
	quit(0 if fails.is_empty() else 1)
	return true
