# File: res://scripts/characters/WearKit.gd
# Wave 11 stream shops2 (spec 12.4): dresses a built CharacterBuilder person in place. dress(root, spec, bike) adds the
# clothes under the person's own skeleton and hides what they cover; undress(root) takes them off again. Nothing the game
# holds on a hero (the animator, the skeleton, the weapon pivots, the head) is rebuilt.
#   - Body: the seven Quaternius bodies share one 62-bone rest pose per sex, so the skinned Body / Legs / Feet meshes of
#     another body fit the hero's skeleton as they are ("m" / "f" of the spec name them, CharacterBuilder.BODIES_*).
#     _cut() re-dresses the surface by bone, along a clean line: skin on the arms becomes a sleeve ("arms"), cloth on the
#     arms ("tank") and below the knee ("shorts") becomes skin. Cached per body part and cut.
#   - Props (vice style only, they need CharacterBuilder._body_fit): the outfit keys of _rig_torso_extras_ps2 (belt,
#     badge, delivery box, seams), a see-through poncho whose hem flaps, a wrap skirt.
#   - Head: the hats of PS2Head (nón lá, bucket, cap) and new ones (hood, wig, egg helmet), dark glasses, a mask, a
#     cartoon mask. On the bike the rider's helmet stays on: hats are left out, except the egg helmet, which replaces it.
# The spec is plain data (Outfits.look): {"m","f": body key, "m_legs","f_legs": the body the legs and
# feet come from (default the same), "shirt","collar","trousers","shoe","sole","inner","tie":
# colours ("#rrggbb", "floral:a", "dots:#base:#dot", "skin"), "arms","tank","shorts","badge","ship_box": bool, "seams",
# "seam_color","belt","poncho","skirt": colours, "hat","hat_color","glasses","mask","mask_face"}.
# No autoload identifiers here.
class_name WearKit
extends RefCounted

const META: StringName = &"wear_kit"
const FITS: Array[String] = ["ChestFit", "HipsFit", "TorsoFit"]
## The poncho's hem: sway (m) and speed (rad/s) on foot and on the bike.
const FLAP_FOOT: Vector2 = Vector2(0.012, 2.6)
const FLAP_BIKE: Vector2 = Vector2(0.055, 13.0)
const PONCHO_CODE: String = """shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_opaque, diffuse_toon, specular_toon;
uniform vec4 tint : source_color = vec4(0.4, 0.65, 1.0, 0.5);
uniform float sway = 0.012;
uniform float speed = 2.6;
void vertex() {
	float w = UV.y * UV.y;
	VERTEX += NORMAL * w * sway * (sin(TIME * speed + UV.x * 25.0) + 0.5 * sin(TIME * speed * 1.7 + UV.x * 44.0));
}
void fragment() {
	ALBEDO = tint.rgb;
	ALPHA = mix(tint.a + 0.18, tint.a, smoothstep(0.0, 0.25, UV.y));
	ROUGHNESS = 0.25;
	SPECULAR = 0.6;
}
"""
static var _cuts: Dictionary = {}        # "rel|part|cut" -> {"mesh": ArrayMesh, "roles": Array[String]}
static var _mesh_cache: Dictionary = {}
static var _mats: Dictionary = {}


# ---------------------------------------------------------------------------
# API
# ---------------------------------------------------------------------------
## Dresses root in spec ({} = only undress). bike: the seated rider. false when root cannot be dressed (no skeleton).
static func dress(root: Node3D, spec: Dictionary, bike: bool = false) -> bool:
	if root == null or not is_instance_valid(root):
		return false
	undress(root)
	if spec.is_empty():
		return true
	var sk: Skeleton3D = root.get_meta("skeleton") as Skeleton3D if root.has_meta("skeleton") else null
	var model: Node3D = root.get_node_or_null(^"Model") as Node3D
	if sk == null or model == null:
		return false
	var rig: Dictionary = root.get_meta("rig")
	var rec: Dictionary = {"added": [] as Array[Node], "hidden": [] as Array[Node3D]}
	root.set_meta(META, rec)
	if spec.has("m"):
		_dress_body(root, model, sk, rig, spec, bike, rec)
	if bool(root.get_meta("ps2_head", false)):
		_dress_head(rig, spec, bike, rec)
	return true


static func undress(root: Node3D) -> void:
	if root == null or not root.has_meta(META):
		return
	var rec: Dictionary = root.get_meta(META)
	for n: Variant in rec["added"]:
		if is_instance_valid(n):
			(n as Node).free()
	for h: Variant in rec["hidden"]:
		if is_instance_valid(h):
			(h as Node3D).visible = true
	root.remove_meta(META)


static func dressed(root: Node3D) -> bool:
	return root != null and root.has_meta(META)


## A cloth of the spec: "#rrggbb", "floral:<a|b>", "dots:#base:#dot", "skin".
static func cloth(s: String, root: Node3D = null) -> Material:
	if s == "skin":
		return CharacterBuilder._skin_mat(int(root.get_meta("skin_idx", 1)) if root != null else 1)
	if s.begins_with("floral:"):
		return CharacterBuilder._floral_mat(s.trim_prefix("floral:"))
	if s.begins_with("dots:"):
		return _dots_mat(s)
	return CharacterBuilder._cloth_mat("wear_" + s.trim_prefix("#").to_lower(), Color(s))


# ---------------------------------------------------------------------------
# Body
# ---------------------------------------------------------------------------
static func _hide(n: Node3D, rec: Dictionary) -> void:
	if n != null and n.visible:
		n.visible = false
		(rec["hidden"] as Array[Node3D]).append(n)


static func _dress_body(root: Node3D, model: Node3D, sk: Skeleton3D, rig: Dictionary, spec: Dictionary, bike: bool, rec: Dictionary) -> void:
	var female: bool = bool(root.get_meta("female", false))
	var table: Dictionary = CharacterBuilder.BODIES_F if female else CharacterBuilder.BODIES_M
	var rel: String = String(table.get(String(spec["f" if female else "m"]), table["casual"]))
	var o: Dictionary = _outfit(root, spec)
	var cut_key: String = "%d%d%d" % [int(bool(spec.get("arms", false))), int(bool(spec.get("tank", false))), int(bool(spec.get("shorts", false)))]
	for c: Node in sk.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).skin != null:
			_hide(c as Node3D, rec)
	var legs: String = String(table.get(String(spec.get("f_legs" if female else "m_legs", "")), rel))
	_add_parts(sk, rel, ["Body"] if legs != rel else ["Body", "Legs", "Feet"], cut_key, spec, o, rec)
	if legs != rel:
		_add_parts(sk, legs, ["Legs", "Feet"], cut_key, spec, o, rec)
	if not bool(root.get_meta("ps2_head", false)):
		return
	# the props: the hero's own (polo logo, backpack, lanyard) hide, the outfit's come from the same builder
	var hosts: Array[Node] = []
	for key: String in ["chest", "hips", "hand_l", "hand_r", "shoulder_l"]:
		if rig.has(key):
			hosts.append(rig[key] as Node)
	if rig.has("torso"):
		hosts.append((rig["torso"] as Node).get_parent())
	var had: Dictionary = {}
	for h: Node in hosts:
		for c3: Node in h.get_children():
			had[c3] = true
			if c3 is Node3D and String(c3.name) in FITS:
				_hide(c3 as Node3D, rec)
	CharacterBuilder._rig_torso_extras_ps2(model, sk, rig, o, rel)
	var f: Dictionary = CharacterBuilder._body_fit(rel, model, sk)
	if spec.has("poncho"):
		_poncho(rig, sk, f, String(spec["poncho"]), bike)
	if spec.has("skirt") and not bike:
		_skirt(rig, sk, f, String(spec["skirt"]))
	for h2: Node in hosts:
		for c4: Node in h2.get_children():
			if not had.has(c4):
				(rec["added"] as Array[Node]).append(c4)


## Adds the named parts of a body under the hero's skeleton, in the outfit's cloth.
static func _add_parts(sk: Skeleton3D, rel: String, parts: Array, cut_key: String, spec: Dictionary, o: Dictionary, rec: Dictionary) -> void:
	var ps: PackedScene = CharacterBuilder._body_scene(rel)
	if ps == null:
		return
	var src: Node = ps.instantiate()
	var ssk: Skeleton3D = src.find_child("Skeleton3D", true, false) as Skeleton3D
	for c2: Node in ssk.get_children():
		var smi := c2 as MeshInstance3D
		if smi == null or not "_" in String(smi.name):
			continue
		var part: String = String(smi.name).get_slice("_", String(smi.name).get_slice_count("_") - 1)
		if not part in parts:
			continue
		var cut: Dictionary = _cut(smi, ssk, "%s|%s|%s" % [rel, part, cut_key], part, spec)
		var mi := MeshInstance3D.new()
		mi.name = "Wear_" + part
		mi.mesh = cut["mesh"]
		mi.skin = smi.skin
		var roles: Array = cut["roles"]
		for si: int in roles.size():
			mi.set_surface_override_material(si, o[String(roles[si])] as Material)
		sk.add_child(mi)
		mi.skeleton = NodePath("..")
		(rec["added"] as Array[Node]).append(mi)
	src.free()


## The material per role of _cut() plus the prop keys of _rig_torso_extras_ps2.
static func _outfit(root: Node3D, spec: Dictionary) -> Dictionary:
	var shirt: String = String(spec.get("shirt", "#ECF0F1"))
	var o: Dictionary = {
		"main": cloth(shirt, root), "skin": cloth("skin", root),
		"trousers": cloth(String(spec.get("trousers", "#2B2F3A")), root),
		"shoe": cloth(String(spec.get("shoe", "#1B1B1F")), root), "sole": cloth(String(spec.get("sole", "#D9D9D9")), root),
		"vest": cloth(String(spec.get("collar", shirt)), root), "inner": cloth(String(spec.get("inner", shirt)), root),
		"tie": cloth(String(spec.get("tie", spec.get("inner", shirt))), root),
	}
	o["shirt_plain"] = o["main"]
	o["collar_mat"] = o["vest"]
	for k: String in ["badge", "ship_box", "seams"]:
		if spec.has(k):
			o[k] = spec[k]
	if spec.has("seam_color"):
		o["seam_color"] = Color(String(spec["seam_color"]))
	elif spec.has("seams"):
		o["seam_color"] = Color(shirt).darkened(0.35) if shirt.begins_with("#") else Color("#5A4A5A")
	if spec.has("belt"):
		o["vovinam_belt"] = true
		o["vbelt_mat"] = cloth(String(spec["belt"]), root)
	return o


## The mesh of a body part with its triangles split by role (_split); an uncut surface keeps its own vertex data.
static func _cut(smi: MeshInstance3D, ssk: Skeleton3D, key: String, part: String, spec: Dictionary) -> Dictionary:
	if _cuts.has(key):
		return _cuts[key]
	var mesh: Mesh = CharacterBuilder._smooth_mesh(smi.mesh)
	var region: Array[int] = []              # bind index -> 0 none, 1 upper arm, 2 lower arm, 3 shin or foot
	for i: int in smi.skin.get_bind_count():
		var bn: String = String(smi.skin.get_bind_name(i))
		if bn == "":
			bn = ssk.get_bone_name(smi.skin.get_bind_bone(i))
		region.append(1 if bn.begins_with("UpperArm") else (2 if bn.begins_with("LowerArm") else (3 if bn.begins_with("LowerLeg") or bn.begins_with("Foot") else 0)))
	var arms: bool = bool(spec.get("arms", false))
	var tank: bool = bool(spec.get("tank", false))
	var shorts: bool = bool(spec.get("shorts", false))
	var main_si: int = -1
	var main_n: int = -1
	for si: int in mesh.get_surface_count():
		var nm: String = _mat_name(mesh, si)
		var n: int = (mesh.surface_get_arrays(si)[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
		if not nm.begins_with("Skin") and not nm.begins_with("Worker_") and n > main_n:
			main_n = n
			main_si = si
	var out := ArrayMesh.new()
	var roles: Array[String] = []
	var cloth_i: int = 0
	for si2: int in mesh.get_surface_count():
		var nm2: String = _mat_name(mesh, si2)
		var role: String = "main"
		if nm2.begins_with("Skin"):
			role = "skin"
		elif part == "Feet":
			role = "shoe" if cloth_i == 0 else "sole"
			cloth_i += 1
		elif part == "Legs":
			role = "trousers"
		elif nm2 == "Tie":
			role = "tie"
		elif nm2.begins_with("Worker_"):
			role = "vest"
		elif si2 != main_si:
			role = "inner"
		var arr: Array = mesh.surface_get_arrays(si2)
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var per: int = bones.size() / maxi((arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), 1)
		var other: String = ""
		if part == "Body" and role == "skin" and arms:
			other = "main"
		elif part == "Body" and role == "main" and tank:
			other = "skin"
		elif part == "Legs" and role == "trousers" and shorts:
			other = "skin"
		var keep := PackedInt32Array()
		var moved := PackedInt32Array()
		if other == "":
			keep = idx
		else:
			_split(arr, bones, weights, per, region, part == "Legs", keep, moved)
		for pair: Array in [[keep, role], [moved, other]]:
			if (pair[0] as PackedInt32Array).is_empty():
				continue
			var a2: Array = arr.duplicate()
			a2[Mesh.ARRAY_INDEX] = pair[0]
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a2)
			roles.append(String(pair[1]))
	var res: Dictionary = {"mesh": out, "roles": roles}
	_cuts[key] = res
	return res


static func _mat_name(mesh: Mesh, si: int) -> String:
	var m: Material = mesh.surface_get_material(si)
	return m.resource_name if m != null else ""


## Splits the triangles of one surface along the line where half of the skin weight belongs to the arms (legs: the shins),
## so a sleeve or a trouser leg ends in a clean edge. arr gains the vertices on that line (its arrays are replaced);
## keep and moved receive the indices of the two sides.
static func _split(arr: Array, bones: PackedInt32Array, weights: PackedFloat32Array, per: int, region: Array[int], legs: bool,
		keep: PackedInt32Array, moved: PackedInt32Array) -> void:
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	var field := PackedFloat32Array()        # weight of the region - 0.5: positive = the re-dressed side
	field.resize(vs.size())
	for v: int in vs.size():
		var w: float = -0.5
		for k: int in per:
			var b: int = bones[v * per + k]
			var r: int = region[b] if b < region.size() else 0
			if (legs and r == 3) or (not legs and (r == 1 or r == 2)):
				w += weights[v * per + k]
		field[v] = w if absf(w) > 0.001 else 0.001
	var mids: Dictionary = {}                # edge -> the vertex on the line
	for t: int in range(0, idx.size(), 3):
		var tri: Array[int] = [idx[t], idx[t + 1], idx[t + 2]]
		var up: int = int(field[tri[0]] > 0.0) + int(field[tri[1]] > 0.0) + int(field[tri[2]] > 0.0)
		if up == 0 or up == 3:
			for c: int in 3:
				if up == 3:
					moved.append(tri[c])
				else:
					keep.append(tri[c])
			continue
		var lone: int = 0                        # the corner alone on its side
		for c2: int in 3:
			if (field[tri[c2]] > 0.0) == (up == 1):
				lone = c2
		var a: int = tri[lone]
		var b1: int = tri[(lone + 1) % 3]
		var c1: int = tri[(lone + 2) % 3]
		var m: Array[int] = []
		for e: int in [b1, c1]:
			var key := Vector2i(mini(a, e), maxi(a, e))
			if not mids.has(key):
				var p: int = key.x
				var q: int = key.y
				var f: float = field[p] / (field[p] - field[q])
				mids[key] = vs.size()
				vs.append(vs[p].lerp(vs[q], f))
				ns.append(ns[p].lerp(ns[q], f).normalized())
				if not uvs.is_empty():
					uvs.append(uvs[p].lerp(uvs[q], f))
				_mix_bones(bones, weights, per, p, q, f)
			m.append(int(mids[key]))
		var one: PackedInt32Array = PackedInt32Array([a, m[0], m[1]])
		var two: PackedInt32Array = PackedInt32Array([m[0], b1, c1, m[0], c1, m[1]])
		if field[a] > 0.0:
			moved.append_array(one)
			keep.append_array(two)
		else:
			keep.append_array(one)
			moved.append_array(two)
	for k2: int in arr.size():                 # only what the cloth shader reads (no tangents, no second UV)
		arr[k2] = null
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_NORMAL] = ns
	if not uvs.is_empty():
		arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_BONES] = bones
	arr[Mesh.ARRAY_WEIGHTS] = weights
	arr[Mesh.ARRAY_INDEX] = idx


## Appends the skin weights of a point between the vertices p and q (its `per` strongest bones).
static func _mix_bones(bones: PackedInt32Array, weights: PackedFloat32Array, per: int, p: int, q: int, f: float) -> void:
	var sum: Dictionary = {}
	for k: int in per:
		sum[bones[p * per + k]] = float(sum.get(bones[p * per + k], 0.0)) + weights[p * per + k] * (1.0 - f)
		sum[bones[q * per + k]] = float(sum.get(bones[q * per + k], 0.0)) + weights[q * per + k] * f
	var order: Array = sum.keys()
	order.sort_custom(func(x: int, y: int) -> bool: return float(sum[x]) > float(sum[y]))
	var total: float = 0.0
	for i: int in mini(per, order.size()):
		total += float(sum[order[i]])
	for i2: int in per:
		bones.append(int(order[i2]) if i2 < order.size() else 0)
		weights.append(float(sum[order[i2]]) / maxf(total, 0.0001) if i2 < order.size() else 0.0)


# ---------------------------------------------------------------------------
# Poncho, skirt
# ---------------------------------------------------------------------------
## A closed shell of elliptic rings [y, half width, half depth, z offset], top to bottom; UV (around, down); pleat = the
## hem's wave depth (grows down).
static func _shell(key: String, rings: Array, cx: float, cz: float, seg: int, pleat: float) -> ArrayMesh:
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = rings.size()
	for i: int in n:
		var r: Array = rings[i]
		var v: float = float(i) / float(n - 1)
		for j: int in seg + 1:
			var th: float = TAU * float(j) / float(seg)
			var k: float = 1.0 + pleat * v * cos(th * 9.0)
			st.set_uv(Vector2(float(j) / float(seg), v))
			st.set_normal(Vector3(sin(th), 0.15, -cos(th)).normalized())
			st.add_vertex(Vector3(cx + sin(th) * float(r[1]) * k, float(r[0]), cz + float(r[3]) - cos(th) * float(r[2]) * k))
	for i2: int in n - 1:
		for j2: int in seg:
			var a: int = i2 * (seg + 1) + j2
			var b: int = a + seg + 1
			for x: int in [a, a + 1, b, a + 1, b + 1, b]:
				st.add_index(x)
	var m: ArrayMesh = st.commit()
	_mesh_cache[key] = m
	return m


static func _poncho(rig: Dictionary, sk: Skeleton3D, f: Dictionary, col: String, bike: bool) -> void:
	if not rig.has("torso"):
		return
	var neck: float = ((f["placket"] as Array)[0] as Vector3).y + 0.06
	var c: Vector3 = f["belt_c"]
	var hem: float = 0.62 if bike else 0.86
	var back: float = 0.05 if bike else 0.0       # the wind pushes the hem back
	var rings: Array = [[neck + 0.005, 0.075, 0.08, 0.0], [neck - 0.03, 0.135, 0.12, 0.0], [neck - 0.075, 0.225, 0.155, 0.0],
		[neck - 0.17, 0.30, 0.195, 0.0], [neck - 0.36, 0.365, 0.235, back * 0.4], [neck - 0.6 * hem - 0.1, 0.41, 0.27, back],
		[neck - hem, 0.45, 0.295, back * 1.8]]
	var mi := MeshInstance3D.new()
	mi.name = "Poncho"
	mi.mesh = _shell("poncho_%s_%.3f" % [bike, neck], rings, c.x, c.z, 36, 0.05)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mk: String = "poncho_%s_%s" % [col, bike]
	if not _mats.has(mk):
		var sh: Shader = _mats.get("shader")
		if sh == null:
			sh = Shader.new()
			sh.code = PONCHO_CODE
			_mats["shader"] = sh
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("tint", Color(col))
		var fl: Vector2 = FLAP_BIKE if bike else FLAP_FOOT
		m.set_shader_parameter("sway", fl.x)
		m.set_shader_parameter("speed", fl.y)
		_mats[mk] = m
	mi.material_override = _mats[mk]
	CharacterBuilder._fit_node((rig["torso"] as Node3D).get_parent() as Node3D, sk, f["c_xf"], "Torso", "TorsoFit").add_child(mi)


static func _skirt(rig: Dictionary, sk: Skeleton3D, f: Dictionary, col: String) -> void:
	var c: Vector3 = f["belt_c"]
	var ab: Vector2 = f["belt_ab"]
	var mi := MeshInstance3D.new()
	mi.name = "Skirt"
	mi.mesh = _shell("skirt_%.3f_%.3f" % [ab.x, c.y], [[c.y - 0.02, ab.x + 0.012, ab.y + 0.012, 0.0], [c.y - 0.12, ab.x + 0.05, ab.y + 0.045, 0.0],
		[c.y - 0.3, 0.245, 0.215, 0.0], [c.y - 0.52, 0.27, 0.25, 0.0]], c.x, c.z, 28, 0.03)
	var mk: String = "skirt_" + col
	if not _mats.has(mk):
		var m: Material = cloth(col).duplicate()
		if m is BaseMaterial3D:
			(m as BaseMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats[mk] = m
	mi.material_override = _mats[mk]
	CharacterBuilder._fit_node(rig["hips"] as Node3D, sk, f["c_xf"], "Hips", "HipsFit").add_child(mi)


## Pastel cloth with small dots, drawn in code (32 px, tiled like the floral cloth).
static func _dots_mat(s: String) -> StandardMaterial3D:
	if _mats.has(s):
		return _mats[s]
	var base := Color(s.get_slice(":", 1))
	var dot := Color(s.get_slice(":", 2))
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(base)
	for y: int in 64:
		for x: int in 64:
			for c: Vector2 in [Vector2(16, 16), Vector2(48, 48)]:
				if Vector2(x + 0.5, y + 0.5).distance_to(c) < 8.0:
					img.set_pixel(x, y, dot)
	img.generate_mipmaps()
	var m: StandardMaterial3D = CharacterBuilder._floral_mat("a").duplicate()
	m.albedo_color = Color.WHITE
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.uv1_scale = Vector3(7.0, 7.0, 7.0)
	_mats[s] = m
	return m


# ---------------------------------------------------------------------------
# Head
# ---------------------------------------------------------------------------
static func _dress_head(rig: Dictionary, spec: Dictionary, bike: bool, rec: Dictionary) -> void:
	var head: Node3D = rig["head"]
	var info: Dictionary = head.get_meta("wear", {})
	if info.is_empty():
		return
	var had: Dictionary = {}
	for c: Node in head.get_children():
		had[c] = true
	var k: Dictionary = info["k"]
	var w: float = float(k["w"])
	var hat: String = String(spec.get("hat", ""))
	var helmet: Node3D = head.get_node_or_null(^"HatFit") as Node3D
	if bike and hat != "egg":
		hat = ""                                        # the helmet stays on
	if hat != "":
		if helmet != null:
			_hide(helmet, rec)
			for c1: Node in head.get_children():
				if c1 is Node3D and c1.has_meta("helmet_part"):
					_hide(c1 as Node3D, rec)                 # the chin straps hang on the head itself
		_hide(head.get_node_or_null(^"Hair") as Node3D, rec)
		var hm: Material = PS2Head.hair_material(int(info["hair"]))
		if hat != "wig":
			var style: String = PS2Head.covered_style(String(info["style"])) if hat != "hood" else "short"
			var hair := MeshInstance3D.new()
			hair.name = "WearHair"
			hair.mesh = PS2Head.hair_mesh(style, k, true, true)
			hair.material_override = hm
			head.add_child(hair)
		var fit := Node3D.new()
		fit.name = "WearHat"
		head.add_child(fit)
		var hc := Color(String(spec.get("hat_color", "#C9B3E6")))
		match hat:
			"non_la":
				PS2Head._build_non_la(fit)
				fit.scale.y = 1.35                             # a taller cone than the crowd's, clear of his hair
				fit.position.y = -0.35 * PS2Head.NON_LA_Y
			"bucket":
				PS2Head._build_bucket(fit, hc, w)
			"cap":
				PS2Head._build_cap(fit, hc, w)
			"hood":
				_add_mesh(fit, _hood_mesh(w), _two_sided(hc))
			"wig":
				_add_mesh(fit, _wig_mesh(w), CharacterBuilder._mat("wear_wig_" + hc.to_html(false), hc, 0.9))
			"egg":
				_egg(head, fit, k)
	if String(spec.get("glasses", "")) != "":
		for g: Variant in info.get("glasses", []):
			if is_instance_valid(g):
				_hide(g as Node3D, rec)
		_dark_glasses(head, w)
	if String(spec.get("mask", "")) != "":
		PS2Head._build_mask(head, Color(String(spec["mask"])), k)
		if bool(spec.get("mask_face", false)):
			_mask_face(head, k)
	for c2: Node in head.get_children():
		if not had.has(c2):
			(rec["added"] as Array[Node]).append(c2)


static func _add_mesh(parent: Node3D, mesh: Mesh, mat: Material) -> MeshInstance3D:
	return CharacterBuilder._mi(parent, mesh, mat, Vector3.ZERO, Vector3.ZERO, Vector3.ONE)


static func _two_sided(c: Color) -> Material:
	var key: String = "two_" + c.to_html(false)
	if not _mats.has(key):
		var m: StandardMaterial3D = CharacterBuilder._cloth_mat("wear_" + c.to_html(false), c).duplicate()
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats[key] = m
	return _mats[key]


## A hood: rings from the neck to the crown, open at the face. [y, radius factor, half opening (degrees)].
static func _hood_mesh(w: float) -> ArrayMesh:
	var key: String = "hood_%.2f" % w
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var levels: Array = [[-0.045, 0.98, 78.0], [0.0, 0.95, 72.0], [0.05, 1.0, 66.0], [0.11, 1.05, 60.0], [0.165, 1.05, 54.0],
		[0.2, 0.99, 44.0], [0.232, 0.82, 26.0], [0.257, 0.52, 0.0], [0.268, 0.0, 0.0]]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg: int = 16
	for i: int in levels.size() - 1:
		for j: int in seg:
			var q: Array[Vector3] = []
			for p: Vector2i in [Vector2i(i, j), Vector2i(i, j + 1), Vector2i(i + 1, j), Vector2i(i + 1, j + 1)]:
				var l: Array = levels[p.x]
				var th: float = deg_to_rad(lerpf(float(l[2]), 360.0 - float(l[2]), float(p.y) / float(seg)))
				q.append(Vector3(sin(th) * 0.108 * w * float(l[1]), float(l[0]), 0.006 - cos(th) * 0.136 * float(l[1])))
			var mid: Vector3 = (q[0] + q[1] + q[2] + q[3]) * 0.25
			var uv := Vector2(0.5, 0.5)
			PS2Head._quad(st, q[0], q[1], q[2], q[3], uv, uv, uv, uv, (mid - Vector3(0.0, 0.1, 0.0)).normalized())
	st.generate_normals()
	_mesh_cache[key] = st.commit()
	return _mesh_cache[key]


## The curly wig: a ball of curls over the skull, open at the face.
static func _wig_mesh(w: float) -> ArrayMesh:
	var key: String = "wig_%.2f" % w
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for l: Array in [[0.06, 0.092, 0.112, 95.0, 8], [0.115, 0.108, 0.125, 82.0, 9], [0.17, 0.112, 0.125, 66.0, 10], [0.215, 0.09, 0.105, 0.0, 11], [0.255, 0.045, 0.05, 0.0, 6]]:
		var n: int = int(l[4])
		for j: int in n:
			var open: float = float(l[3])
			var t: float = float(j) / float(n - 1) if open > 0.0 else float(j) / float(n)
			var th: float = deg_to_rad(lerpf(open, 360.0 - open, t))
			PS2Head._add_blob(st, Vector3(sin(th) * float(l[1]) * w, float(l[0]), 0.012 - cos(th) * float(l[2])), 0.044 + 0.005 * float(j % 2))
	st.generate_normals()
	_mesh_cache[key] = st.commit()
	return _mesh_cache[key]


## The egg helmet: a white egg shell with a cracked rim and a yolk on the front; the straps of the bike helmet.
static func _egg(head: Node3D, fit: Node3D, k: Dictionary) -> void:
	var w: float = float(k["w"])
	var key: String = "egg_%.2f" % w
	if not _mesh_cache.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var seg: int = 24
		var levels: Array = [[0.158, 1.0], [0.2, 0.99], [0.24, 0.9], [0.275, 0.72], [0.302, 0.44], [0.314, 0.0]]
		for i: int in levels.size() - 1:
			for j: int in seg:
				var q: Array[Vector3] = []
				for p: Vector2i in [Vector2i(i, j), Vector2i(i, j + 1), Vector2i(i + 1, j), Vector2i(i + 1, j + 1)]:
					var l: Array = levels[p.x]
					var th: float = TAU * float(p.y % seg) / float(seg)
					var y: float = float(l[0]) + ((0.013 if (p.y % seg) % 2 == 0 else -0.004) if p.x == 0 else 0.0)
					q.append(Vector3(sin(th) * 0.108 * w * float(l[1]), y, 0.004 - cos(th) * 0.138 * float(l[1])))
				var uv := Vector2(0.5, 0.5)
				PS2Head._quad(st, q[0], q[1], q[2], q[3], uv, uv, uv, uv, ((q[0] + q[1] + q[2] + q[3]) * 0.25 - Vector3(0.0, 0.15, 0.0)).normalized())
		st.generate_normals()
		_mesh_cache[key] = st.commit()
	var white: StandardMaterial3D = CharacterBuilder._mat("wear_egg", Color("#FBF6EA"), 0.35)
	_add_mesh(fit, _mesh_cache[key], white).set_meta("helmet_part", true)
	var yolk: MeshInstance3D = CharacterBuilder._sphere(fit, Vector3(0.0, 0.222, -0.122), 0.024, CharacterBuilder._mat("wear_yolk", Color("#F6A821"), 0.3), Vector3(1.0, 0.9, 0.5))
	yolk.set_meta("helmet_part", true)
	var sm: StandardMaterial3D = CharacterBuilder._mat("wear_egg_strap", Color("#F6C542"), 0.8)
	for sx: float in [-1.0, 1.0]:
		var jaw := Vector3(sx * 0.077 * w, 0.050, -0.022)
		var chin := Vector3(sx * 0.030 * w, -0.008, -0.032)
		PS2Head._bar(head, Vector3(sx * 0.094 * w, 0.158, -0.012), jaw, sm, 0.003, 0.012, Vector3(sx, 0.0, -0.15))
		PS2Head._bar(head, jaw, chin, sm, 0.003, 0.012, Vector3(sx * 0.6, -0.8, -0.2))
	PS2Head._bar(head, Vector3(-0.030 * w, -0.008, -0.032), Vector3(0.030 * w, -0.008, -0.032), sm, 0.003, 0.012, Vector3(0.0, -1.0, -0.3))


static func _dark_glasses(head: Node3D, w: float) -> void:
	var m: StandardMaterial3D = CharacterBuilder._mat("wear_shades", Color("#0B0B0F"), 0.15, 0.2)
	var y: float = 0.126
	var z: float = PS2Head._front_z(y) - 0.006
	for sx: float in [-1.0, 1.0]:
		var cx: float = sx * 0.032 * w
		CharacterBuilder._box(head, Vector3(cx, y, z), Vector3(0.044, 0.027, 0.005), m, Vector3(0.0, sx * -0.12, 0.0))
		var hinge := Vector3(sx * (0.081 * w + 0.0035), y + 0.006, -0.045)
		PS2Head._bar(head, Vector3(cx + sx * 0.022, y + 0.006, z), hinge, m, 0.005)
		PS2Head._bar(head, hinge, Vector3(hinge.x, y + 0.006, 0.014), m, 0.005)
	CharacterBuilder._box(head, Vector3(0.0, y + 0.007, z - 0.001), Vector3(0.024, 0.005, 0.005), m)


## The cartoon mask's face: a small nose, two teeth in a grin and whiskers.
static func _mask_face(head: Node3D, k: Dictionary) -> void:
	var dark: StandardMaterial3D = CharacterBuilder._mat("wear_mask_ink", Color("#3A2230"), 0.8)
	var white: StandardMaterial3D = CharacterBuilder._mat("wear_mask_tooth", Color("#FFFFFF"), 0.6)
	var at: Callable = func(y: float, deg: float) -> Vector3:
		var q: Vector3 = PS2Head._ring_point(PS2Head._ring_at(y), deg_to_rad(deg), k)
		return q + PS2Head._outward(q) * 0.008
	for sx: float in [-1.0, 1.0]:
		PS2Head._bar(head, at.call(0.036, 0.0), at.call(0.05, sx * 26.0), dark, 0.004)
		for i: int in 3:
			PS2Head._bar(head, at.call(0.056 + 0.011 * float(i), sx * 38.0), at.call(0.05 + 0.017 * float(i), sx * 62.0), dark, 0.0028)
	var c: Vector3 = at.call(0.036, 0.0)
	CharacterBuilder._box(head, c + Vector3(0.0, -0.005, -0.001), Vector3(0.017, 0.011, 0.004), white)
	CharacterBuilder._box(head, c + Vector3(0.0, -0.005, -0.0025), Vector3(0.0018, 0.011, 0.003), dark)
