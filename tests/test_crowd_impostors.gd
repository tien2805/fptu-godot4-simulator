# File: res://tests/test_crowd_impostors.gd
# Wave 10 (spec 14.7): 48 looks (3 zones x 16) with each zone's mix of the street archetypes, the bakes cached (a second
# setup bakes nothing), the bake time inside the old budget, every new look's silhouette item (hat, mask, helmet, box,
# pole...), and the face atlases: all eight cells of every face 0-5, the overlay faces 3-5 differing from their base in
# every cell.
# Test headless tầng xa của đám đông FreeRoam (CrowdImpostors, plan Task 11): 24 biến thể cố định (3 khu x 8), clip tĩnh
# "stride" (hai gối tách trước / sau), mỗi biến thể bake thành người cao 1,3-2,0 m với một MultiMesh cỡ bằng trần, người
# nộm trượt theo cạnh đồ thị, số instance hiện = số người nộm, take_within (gần trước, giữ danh tính), remove_where,
# remove_farthest, trần.
# Wave 10 task 8: the ground blobs (BlobShadow): the dark mixed unshaded quad, one per body and resized on a second call;
# a walker's hidden while launched and back when knocked out; a traffic vehicle's sized to its footprint; the far crowd's
# one MultiMesh, one blob per impostor under it.
# Chạy:  godot --headless --path . --script tests/test_crowd_impostors.gd
extends SceneTree

var done: bool = false


func _initialize() -> void:
	CharacterBuilder.ps2 = true      # mặc định của game là vice (người PS2); test --script không có GameFX
	CharacterBuilder.toon = false
	CharacterBuilder.head_scale_default = 1.0
	if not _variants_ok() or not _faces_ok() or not _looks_ok() or not _stride_ok() or not _crowd_ok() or not _blobs_ok():
		return
	print("✅ SUCCESS: CROWD IMPOSTORS")
	done = true
	quit(0)


func _variants_ok() -> bool:
	var vs: Array = CrowdImpostors.variants()
	if not _check(vs.size() == 48 and CrowdImpostors.VARIANTS_PER_ZONE == 16, "48 crowd variants, 16 per zone (got %d)" % vs.size()):
		return false
	var students_campus: int = 0
	var per_zone: Array = [{}, {}, {}]
	var women: Array[int] = [0, 0, 0]
	var faces: Dictionary = {}
	var seen: Dictionary = {}
	for i: int in range(vs.size()):
		var v: Dictionary = vs[i]
		var zone_want: int = int(float(i) / float(CrowdImpostors.VARIANTS_PER_ZONE))
		if not _check(int(v["v"]) == i and int(v["zone"]) == zone_want, "variant %d has v %d zone %d" % [i, int(v["v"]), int(v["zone"])]):
			return false
		var pr: String = String(v["preset"])
		var z: int = int(v["zone"])
		if z == PedWalkGraph.ZONE_CAMPUS and pr == "student":
			students_campus += 1
		(per_zone[z] as Dictionary)[pr] = int((per_zone[z] as Dictionary).get(pr, 0)) + 1
		if bool(v["female"]):
			women[z] += 1
		faces[int(v["face"])] = true
		# a look the builder always makes a woman / a man is listed that way
		if not _check(not (pr in CharacterBuilder.PRESETS_F and not bool(v["female"])) and not (pr in CharacterBuilder.PRESETS_M and bool(v["female"])), "variant %d (%s) has the sex its preset forces" % [i, pr]):
			return false
		var key: String = "%s|%d|%s|%d" % [pr, int(v["seed"]), str(v["female"]), int(v["face"])]
		if not _check(not seen.has(key), "variant %d repeats the look of another (%s)" % [i, key]):
			return false
		seen[key] = true
	# the zones of each street archetype (spec 14.7 table, plus the brief's dan_phong and to_truong) and campus mostly students
	var want: Dictionary = {"ninja_lead": [1, 2], "co_do_bo": [1, 2], "shipper": [0, 1, 2], "ve_so": [2], "cong_nhan": [2],
		"hoc_sinh": [1], "chu_bung_bia": [1, 2], "chay_bo": [1], "xe_om": [2], "ganh_hang": [1, 2], "van_phong": [0, 2],
		"ong_cu": [1], "bao_ve": [0, 1], "dan_phong": [1], "to_truong": [1]}
	for pr2: String in want.keys():
		for z2: int in range(3):
			var has: bool = (per_zone[z2] as Dictionary).has(pr2)
			if not _check(has == (z2 in (want[pr2] as Array)), "zone mix: %s %s zone %d" % [pr2, "missing from" if not has else "should not be in", z2]):
				return false
	print("  zone mix: ", per_zone, " women per zone ", women)
	if not _check(students_campus >= 8 and int((per_zone[0] as Dictionary).get("lecturer", 0)) >= 1, "campus: mostly students (%d of 16) and a lecturer" % students_campus):
		return false
	for z3: int in range(3):
		if not _check(women[z3] >= 5 and women[z3] <= 9, "zone %d: 5-9 of 16 looks are women (%d)" % [z3, women[z3]]):
			return false
	if not _check(faces.has(3) and faces.has(4) and faces.has(5), "the overlay faces 3, 4, 5 are all used (%s)" % str(faces.keys())):
		return false
	return _check(str(CrowdImpostors.variants()) == str(vs), "variants() returns the same table every call")


## Every face atlas (4 tones x 2 sexes x faces 0-5): 512 x 256, all eight cells drawn (eyes and mouth: a spread of
## brightness in the middle of the cell), and each overlay face 3-5 differs from its base face in every cell.
func _faces_ok() -> bool:
	for tone: String in CharacterBuilder.SKIN_KEYS:
		for sex: String in ["m", "f"]:
			var base_imgs: Array = []
			for v: int in range(PS2Head.FACE_VARIANTS):
				var path: String = "res://assets/textures/char_ps2_face_%s%s%d.png" % [tone, sex, v]
				var img := Image.new()
				if not _check(FileAccess.file_exists(path) and img.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) == OK, "face atlas %s exists" % path):
					return false
				if not _check(img.get_width() == 512 and img.get_height() == 256, "face atlas %s is 512 x 256" % path):
					return false
				if v < 3:
					base_imgs.append(img)
				for c: int in range(8):
					var ox: int = (c % 4) * 128
					var oy: int = floori(c / 4.0) * 128
					var lo: float = 1.0
					var hi: float = 0.0
					var diff: float = 0.0
					for y: int in range(20, 108, 2):
						for x: int in range(20, 108, 2):
							var l: float = img.get_pixel(ox + x, oy + y).get_luminance()
							lo = minf(lo, l)
							hi = maxf(hi, l)
							if v >= 3:
								diff += absf(l - (base_imgs[v - 3] as Image).get_pixel(ox + x, oy + y).get_luminance())
					if not _check(hi - lo > 0.3, "face %s cell %d is drawn (brightness spread %.2f)" % [path, c, hi - lo]):
						return false
					if v >= 3 and not _check(diff > 1.0, "face %s cell %d carries its overlay (differs from face %d by %.2f)" % [path, c, v - 3, diff]):
						return false
	return true


## Each street archetype builds its silhouette item (the rigged PS2 body of the crowd), and the old man's grey hair.
func _looks_ok() -> bool:
	var items: Dictionary = {"co_do_bo": ["NonLa"], "ve_so": ["NonLa"], "ganh_hang": ["NonLa"], "ninja_lead": ["Mask", "Brim", "Pivot_helmet"],
		"shipper": ["HatFit"], "xe_om": ["HatFit"], "cong_nhan": ["HatFit"], "dan_phong": ["HatFit"], "bao_ve": ["HatFit"],
		"van_phong": ["Pivot_coffee", "Seams"], "to_truong": ["Seams"], "hoc_sinh": ["Seams"]}
	for v: Dictionary in CrowdImpostors.variants():
		var pr: String = String(v["preset"])
		if not items.has(pr):
			continue
		var o: Dictionary = Pedestrian.model_opts(v)
		o["animate"] = false
		var rig: Node3D = CharacterBuilder.build(o)
		var missing: Array = []
		for nm: String in items[pr]:
			if rig.find_child(nm, true, false) == null:
				missing.append(nm)
		var parts: int = CharacterBuilder._mesh_instances(rig).size()
		if pr == "ong_cu" or int(v["face"]) == 5:
			var hair: MeshInstance3D = rig.find_child("Hair", true, false) as MeshInstance3D
			if not _check(hair != null and (hair.material_override as StandardMaterial3D).albedo_color.is_equal_approx(CharacterBuilder.HAIR_GREY), "%s (face %d) has grey hair" % [pr, int(v["face"])]):
				rig.free()
				return false
		rig.free()
		if not _check(missing.is_empty(), "%s builds its look's items (missing %s)" % [pr, str(missing)]):
			return false
		items.erase(pr)   # one build per preset is enough
		print("  %s: %d meshes" % [pr, parts])
	return _check(items.is_empty(), "every listed look is in variants() (%s left)" % str(items.keys()))


func _stride_ok() -> bool:
	var rig: Node3D = CharacterBuilder.build({"preset": "student", "seed": 3, "rigged": true, "animate": false})
	var sk: Skeleton3D = rig.get_meta("skeleton", null) as Skeleton3D
	if not _check(sk != null, "a rigged body exposes its skeleton (meta 'skeleton')"):
		return false
	# Mốc là tư thế đứng tĩnh pose("") (gốc trung tính _neutral_base: hai bàn chân ngang nhau; rest glTF thì chân phải bước
	# trước ~0,36 đơn vị mô hình). "stride" đưa chân TRÁI ra trước (+Z, mô hình nhìn +Z), chân phải ra sau.
	CharacterBuilder.pose(rig, "")
	var fl0: Vector3 = CharacterBuilder._bone_global_now(sk, sk.find_bone("Foot.L")).origin
	var fr0: Vector3 = CharacterBuilder._bone_global_now(sk, sk.find_bone("Foot.R")).origin
	CharacterBuilder.pose(rig, "stride")
	var kl: Vector3 = CharacterBuilder._bone_global_now(sk, sk.find_bone("LowerLeg.L")).origin
	var kr: Vector3 = CharacterBuilder._bone_global_now(sk, sk.find_bone("LowerLeg.R")).origin
	var fl: Vector3 = CharacterBuilder._bone_global_now(sk, sk.find_bone("Foot.L")).origin
	var fr: Vector3 = CharacterBuilder._bone_global_now(sk, sk.find_bone("Foot.R")).origin
	rig.free()
	print("  stride: foot L-R along Z %.2f (rest %.2f), knee L-R %.2f (model units)" % [fl.z - fr.z, fl0.z - fr0.z, kl.z - kr.z])
	return _check(absf(fl0.z - fr0.z) < 0.1 and fl.z - fr.z > 0.5 and kl.z - kr.z > 0.2, "the stride pose puts the left leg forward and the right leg back from a level stand (foot L-R %.2f, stand %.2f, knee L-R %.2f)" % [fl.z - fr.z, fl0.z - fr0.z, kl.z - kr.z])


func _crowd_ok() -> bool:
	var line := PackedVector2Array()
	for i: int in range(21):
		line.append(Vector2(-60.0 + float(i) * 6.0, 7000.0))
	var g: PedWalkGraph = PedWalkGraph.from_lines([line])
	var imp := CrowdImpostors.new()
	root.add_child(imp)
	var nv: int = CrowdImpostors.variants().size()
	var bakes0: int = CrowdImpostors.bakes_done
	imp.setup(g, {"cap": 40, "seed": 5})
	print("  baked %d variants in %d ms (%d bakes)" % [nv, imp.bake_ms, CrowdImpostors.bakes_done - bakes0])
	if not _check(imp.bake_ms < 8000, "baking %d variants must take < 8 s headless (took %d ms)" % [nv, imp.bake_ms]):
		return false
	if not _check(CrowdImpostors.bakes_done - bakes0 <= nv, "at most one bake per variant (%d)" % (CrowdImpostors.bakes_done - bakes0)):
		return false
	# the bakes are cached: a second crowd (entering free roam again) bakes nothing and shares the meshes
	var imp2 := CrowdImpostors.new()
	root.add_child(imp2)
	var bakes1: int = CrowdImpostors.bakes_done
	imp2.setup(g, {"cap": 4, "seed": 6})
	var shared: bool = true
	for v0: int in range(nv):
		shared = shared and imp2.variant_mesh(v0) == imp.variant_mesh(v0)
	print("  second setup: %d ms, %d bakes" % [imp2.bake_ms, CrowdImpostors.bakes_done - bakes1])
	if not _check(CrowdImpostors.bakes_done == bakes1 and shared and imp2.bake_ms < 500, "a second setup reuses every cached bake (%d new bakes, %d ms)" % [CrowdImpostors.bakes_done - bakes1, imp2.bake_ms]):
		return false
	imp2.queue_free()
	var vt: Array = CrowdImpostors.variants()
	for v: int in range(nv):
		var m: ArrayMesh = imp.variant_mesh(v)
		var h: float = m.get_aabb().size.y * imp.variant_scale(v).y if m else 0.0
		# nữ thấp hơn (hệ số 0,88-1,01) và tư thế sải chân nhấc hai bàn chân ~0,1 m: 1,3-2,0 m; Wave 10: the pupil (hoc_sinh)
		# is about 0.86 of an adult, from 1.2 m; the nón lá adds about 4 cm
		var h_min: float = 1.2 if String((vt[v] as Dictionary)["preset"]) == "hoc_sinh" else 1.3
		if not _check(m != null and m.get_surface_count() > 0 and h > h_min and h < 2.05, "variant %d (%s) bakes a %.1f-2.05 m person (height %.2f)" % [v, String((vt[v] as Dictionary)["preset"]), h_min, h]):
			return false
		if not _check(imp.multimesh(v).mesh == m and imp.multimesh(v).instance_count == 40, "variant %d: one MultiMesh sized to the cap" % v):
			return false
	var vs: Array = CrowdImpostors.variants()
	if not _check(not imp.add({"wid": 1, "identity": {"v": 99}, "node": 1, "prev": 0, "pos": g.node_pos(0), "speed": 1.0}), "add() refuses an unknown variant"):
		return false
	for k: int in range(30):
		var ident: Dictionary = (vs[k % nv] as Dictionary).duplicate()
		ident["wid"] = 100 + k
		var node: int = 2 + (k % 17)
		if not _check(imp.add({"wid": 100 + k, "identity": ident, "node": node + 1, "prev": node, "pos": g.node_pos(node), "speed": 1.3}), "add() below the cap"):
			return false
	var start: PackedVector3Array = imp.positions().duplicate()   # mảng đóng gói dùng chung tham chiếu: phải chép
	imp.step(1.0)
	imp.step(1.0)
	var moved_ok: int = 0
	for i: int in range(imp.count()):
		var p: Vector3 = imp.positions()[i]
		if not _check(absf(p.z - 7000.0) < 0.01, "impostor %d left the walk line (z %.2f)" % [i, p.z]):
			return false
		if absf(p.distance_to(start[i]) - 2.6) < 0.05:
			moved_ok += 1
	if not _check(moved_ok == 30, "every impostor glides 2.6 m in 2 s at 1.3 m/s (%d / 30)" % moved_ok):
		return false
	imp.flush()
	var vis: int = 0
	for v2: int in range(nv):
		vis += imp.multimesh(v2).visible_instance_count
	if not _check(vis == 30, "visible instances %d == impostors 30" % vis):
		return false
	# (a headless MultiMesh keeps no transforms: the blob's transform is checked through blob_xform)
	var bm: MultiMesh = imp.blob_multimesh()
	var bx: Transform3D = BlobShadow.blob_xform(imp.positions()[0], 0.7, Pedestrian.BLOB_SIZE, BlobShadow.WALKER_Y)
	var bmi: MultiMeshInstance3D = imp.get_node_or_null("Blobs") as MultiMeshInstance3D
	if not _check(bmi != null and bmi.multimesh == bm and bm.instance_count == 40 and bm.visible_instance_count == 30
			and bm.mesh == BlobShadow.quad() and bmi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			and bx.origin.is_equal_approx(imp.positions()[0] + Vector3(0.0, BlobShadow.WALKER_Y, 0.0))
			and is_equal_approx(bx.basis.x.length(), Pedestrian.BLOB_SIZE.x * BlobShadow.SPREAD),
			"the far crowd's blobs: one MultiMesh sized to the cap, 30 shown, each on the ground under its impostor"):
		return false
	var center := Vector3(0.0, 0.0, 7000.0)
	var before: int = imp.count()
	var got: Array = imp.take_within(center, 20.0, 5)
	var last_d: float = -1.0
	for st: Dictionary in got:
		var d: float = (st["pos"] as Vector3).distance_to(center)
		if not _check(d <= 20.0 and d >= last_d, "take_within returns states within 20 m, closest first (%.1f after %.1f)" % [d, last_d]):
			return false
		last_d = d
		var w: int = int(st["wid"])
		if not _check(w == int((st["identity"] as Dictionary)["wid"]) and imp.wids().find(w) < 0, "a taken impostor keeps its identity and leaves the crowd (wid %d)" % w):
			return false
	if not _check(got.size() == 5 and imp.count() == before - 5, "take_within took 5 (got %d), count %d -> %d" % [got.size(), before, imp.count()]):
		return false
	var only_east: Array = imp.take_within(center, 60.0, 3, func(q: Vector3) -> bool: return q.x > 0.0)
	for st2: Dictionary in only_east:
		if not _check((st2["pos"] as Vector3).x > 0.0, "take_within with a predicate returned an impostor at x %.1f" % (st2["pos"] as Vector3).x):
			return false
	var cut: int = imp.remove_where(func(q: Vector3) -> bool: return q.x > 30.0)
	for q2: Vector3 in imp.positions():
		if not _check(q2.x <= 30.0, "remove_where left an impostor at x %.1f" % q2.x):
			return false
	var far_before: float = 0.0
	for q3: Vector3 in imp.positions():
		far_before = maxf(far_before, q3.distance_to(center))
	var n_before: int = imp.count()
	imp.remove_farthest(center, 3)
	var far_after: float = 0.0
	for q4: Vector3 in imp.positions():
		far_after = maxf(far_after, q4.distance_to(center))
	print("  remove_where cut %d; remove_farthest: %d -> %d, farthest %.1f -> %.1f m" % [cut, n_before, imp.count(), far_before, far_after])
	if not _check(imp.count() == n_before - 3 and far_after < far_before, "remove_farthest removes the 3 farthest"):
		return false
	while imp.count() < 40:
		imp.add({"wid": 999, "identity": vs[0], "node": 1, "prev": 0, "pos": g.node_pos(0), "speed": 1.0})
	if not _check(not imp.add({"wid": 1000, "identity": vs[0], "node": 1, "prev": 0, "pos": g.node_pos(0), "speed": 1.0}), "add() refuses beyond the cap"):
		return false
	imp.queue_free()
	return true


func _blobs_ok() -> bool:
	var m: StandardMaterial3D = BlobShadow.material()
	if not _check(m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED and m.blend_mode == BaseMaterial3D.BLEND_MODE_MIX
			and m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and m.depth_draw_mode == BaseMaterial3D.DEPTH_DRAW_DISABLED
			and m.albedo_color.v < 0.01 and m.albedo_color.a > 0.5 and m.albedo_color.a < 0.95 and m.albedo_texture is GradientTexture2D
			and bool(m.get_meta("vice_done", false)), "the blob material: black, mixed, unshaded, no depth write, a radial fade"):
		return false
	var holder := Node3D.new()
	var mi: MeshInstance3D = BlobShadow.under(holder, Vector2(1.0, 2.0))
	var mi2: MeshInstance3D = BlobShadow.under(holder, Vector2(2.0, 4.0))
	if not _check(mi == mi2 and holder.get_child_count() == 1 and mi.mesh == BlobShadow.quad() and absf(mi.position.y - BlobShadow.Y) < 0.001
			and mi.scale.is_equal_approx(Vector3(2.0 * BlobShadow.SPREAD, 1.0, 4.0 * BlobShadow.SPREAD))
			and mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and mi.visibility_range_end >= BlobShadow.VIS_MIN,
			"under(): one blob per body, resized by a second call, no shadow, a draw range"):
		return false
	holder.free()
	var line := PackedVector2Array([Vector2(0.0, 7100.0), Vector2(30.0, 7100.0)])
	var g: PedWalkGraph = PedWalkGraph.from_lines([line])
	var p := Pedestrian.new()
	p.setup(g, 0, {"preset": "student", "seed": 3})
	var pb: MeshInstance3D = p.get_node_or_null(BlobShadow.NODE_NAME) as MeshInstance3D
	var shown: bool = pb != null and pb.visible and absf(pb.position.y - BlobShadow.WALKER_Y) < 0.001 and BlobShadow.WALKER_Y > MapBuilder.FOOTWAY_Y
	p.launch(Vector3(0.0, 6.0, 2.0), 3.0)
	var hidden: bool = pb != null and not pb.visible
	p.knock_out(3.0, Vector3.FORWARD)
	var back: bool = pb != null and pb.visible
	p.setup(g, 0, {"preset": "student", "seed": 3})
	var one: int = 0
	for c: Node in p.get_children():
		if c.name == BlobShadow.NODE_NAME:
			one += 1
	if not _check(shown and hidden and back and one == 1 and pb.scale.is_equal_approx(Vector3(Pedestrian.BLOB_SIZE.x * BlobShadow.SPREAD, 1.0, Pedestrian.BLOB_SIZE.y * BlobShadow.SPREAD)),
			"a walker's blob: shown, hidden while launched, back when knocked out, one after a re-setup (%s %s %s %d)" % [shown, hidden, back, one]):
		return false
	var walker: String = "%.2f x %.2f to %.0f m" % [pb.scale.x, pb.scale.z, pb.visibility_range_end]
	p.free()
	var rt := RoamTraffic.new()
	var sizes: Array = []
	var ok: bool = true
	for kind: int in [RoamTraffic.Kind.MOTO, RoamTraffic.Kind.CAR, RoamTraffic.Kind.BUS]:
		var veh: Variant = rt._make_vehicle(kind)
		var vb: MeshInstance3D = (veh.body as Node3D).get_node_or_null(BlobShadow.NODE_NAME) as MeshInstance3D
		var sz: Vector3 = RoamTraffic.KIND_SIZE[kind]
		ok = ok and vb != null and vb.scale.is_equal_approx(Vector3(sz.x * BlobShadow.SPREAD, 1.0, sz.z * BlobShadow.SPREAD))
		sizes.append("%.1f x %.1f to %.0f m" % [vb.scale.x if vb else 0.0, vb.scale.z if vb else 0.0, vb.visibility_range_end if vb else 0.0])
	rt.free()
	print("  blobs: walker %s, vehicles %s" % [walker, str(sizes)])
	return _check(ok, "every traffic vehicle has a blob sized to its footprint (%s)" % str(sizes))


func _check(ok: bool, msg: String) -> bool:
	if not ok and not done:
		done = true
		print("❌ FAILED: ", msg)
		quit(2)
	return ok
