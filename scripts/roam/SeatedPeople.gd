# File: res://scripts/roam/SeatedPeople.gd
# Wave 10 stream street (spec 14.7, plan task 6): the people sitting at about a quarter of StreetLayer's café sets and the
# courier asleep on his parked bike on Nguyễn Xiển. Each look is a crowd identity baked once in a seated clip through
# CrowdImpostors.bake_variant (static cache, like the far crowd: entering FreeRoam again bakes nothing), then cut to two or
# three surfaces: every surface flattened into one vertex-colour surface (see prepare) but the face and the floral cloth,
# kept. StreetLayer places the people (_seat_people, the NX bike stall) and draws each ground cell's people of one look with
# one MultiMesh (two or three draw calls), base sets first like the ground props (the density sets). Impostor tier only: no animation, no
# collision, no node per person. A per-cell merged mesh was tried first: 0.6 s of main-thread SurfaceTool work at commit.
class_name SeatedPeople
extends RefCounted

## The seated looks [preset, female, face, clip]: the default "sit" legs fit the 0.3 m plastic stool (probe: soles to seat
## 0.32 m for both bodies), so no stool params.
const LOOKS: Array = [
	["chu_bung_bia", false, 3, "eat"],
	["xe_om", false, 5, "phone"],
	["co_do_bo", true, 3, "eat"],
	["student", true, 2, "phone"],
	["ong_cu", false, 5, "sit"],
	["cong_nhan", false, 4, "sit"],
]
## The courier asleep on his bike (look index SLEEPER): the "sleepy_ride" clip, the rider's root 0.62 m under the seat
## (CharacterBuilder.build_baked_rider) on StreetLayer's bike prop (seat top 0.86 m, 0.32 m behind the middle, nose +Z).
const SLEEPER: int = -1
const SLEEPER_LOOK: Array = ["shipper", false, 4, "sleepy_ride"]
const BIKE_SEAT := Vector3(0.0, 0.86 - 0.62, -0.32)
## Draw distance of the seated people (a seated person is a small thing; the café sets go on to GROUND_VIS_M).
const VIS_M: float = 120.0

static var _flat_mats: Dictionary = {}   # "ps2|toon" -> StandardMaterial3D
static var _means: Dictionary = {}       # Texture2D -> Color (the mean of a 16 x 16 sample grid)
static var _imgs: Dictionary = {}        # Texture2D -> Image (decompressed) or null
## "k|ps2|toon" -> [ArrayMesh (the flat surface first, then the kept ones), Transform3D root offset * the body scale (soles to the
## ground; the sleeper on the seat, facing the nose)]
static var _looks: Dictionary = {}


static func ident(k: int) -> Dictionary:
	var e: Array = SLEEPER_LOOK if k == SLEEPER else LOOKS[k]
	return {"preset": String(e[0]), "seed": 7700 + (k + 1) * 13, "female": bool(e[1]), "face": int(e[2])}


static func clip_of(k: int) -> String:
	return String((SLEEPER_LOOK if k == SLEEPER else LOOKS[k])[3])


## Wave 10 (review S1): every look and the sleeper prepared at once, behind the load with the far crowd's bakes
## (PedestrianSpawner.setup), so StreetLayer's commit steps for them are cache hits instead of 12-53 ms hitches while the
## player is already walking. Returns the ms it took.
static func prepare_all() -> float:
	var t0: int = Time.get_ticks_usec()
	for k: int in range(-1, LOOKS.size()):
		prepare(k)
	return float(Time.get_ticks_usec() - t0) / 1000.0


## Bakes look k once (main thread, about 10 ms) and cuts it to two or three surfaces: the face and the floral cloth kept with
## their own material (_kept); every other surface flattened into vertex colours (plain: the albedo; UV-textured, the PS2 hair: the texel under each vertex;
## triplanar cloth: the texture's mean) and merged natively (SurfaceTool), transparent decals (a logo quad) dropped. Cached
## per style (ps2, toon).
static func prepare(k: int) -> Array:
	var key: String = "%d|%s|%s" % [k, str(CharacterBuilder.ps2), str(CharacterBuilder.toon)]
	if _looks.has(key):
		return _looks[key]
	var baked: Array = CrowdImpostors.bake_variant(ident(k), clip_of(k))
	var mesh: ArrayMesh = baked[0]
	var s: Vector3 = baked[1]
	var tmp := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var keep: Array[int] = []
	for si: int in range(mesh.get_surface_count()):
		var m: BaseMaterial3D = mesh.surface_get_material(si) as BaseMaterial3D
		if m == null or _kept(m):
			keep.append(si)
			continue
		if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue
		var arr: Array = mesh.surface_get_arrays(si)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var cols := PackedColorArray()
		cols.resize(vs.size())
		var t: Texture2D = m.albedo_texture
		var img: Image = _image(t) if t != null and not m.uv1_triplanar else null
		var uv: Variant = arr[Mesh.ARRAY_TEX_UV]
		if img != null and uv is PackedVector2Array and (uv as PackedVector2Array).size() == vs.size():
			var w: int = img.get_width()
			var h: int = img.get_height()
			for i: int in range(vs.size()):
				var q: Vector2 = (uv as PackedVector2Array)[i] * Vector2(m.uv1_scale.x, m.uv1_scale.y) + Vector2(m.uv1_offset.x, m.uv1_offset.y)
				cols[i] = m.albedo_color * img.get_pixel(clampi(int(fposmod(q.x, 1.0) * float(w)), 0, w - 1), clampi(int(fposmod(q.y, 1.0) * float(h)), 0, h - 1))
		else:
			cols.fill(m.albedo_color * (_mean(t) if t != null else Color.WHITE))
		var a2: Array = []
		a2.resize(Mesh.ARRAY_MAX)
		a2[Mesh.ARRAY_VERTEX] = vs
		var ns: Variant = arr[Mesh.ARRAY_NORMAL]
		if ns is PackedVector3Array and (ns as PackedVector3Array).size() == vs.size():
			a2[Mesh.ARRAY_NORMAL] = ns
		a2[Mesh.ARRAY_COLOR] = cols
		a2[Mesh.ARRAY_INDEX] = arr[Mesh.ARRAY_INDEX]
		tmp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a2)
		st.append_from(tmp, tmp.get_surface_count() - 1, Transform3D.IDENTITY)
	var out := ArrayMesh.new()
	if tmp.get_surface_count() > 0:
		st.commit(out)
		out.surface_set_material(0, flat_material())
	for si: int in keep:
		out.add_surface_from_arrays(mesh.surface_get_primitive_type(si), mesh.surface_get_arrays(si))
		var fm: Material = mesh.surface_get_material(si)
		if k == SLEEPER and fm is StandardMaterial3D and bool(fm.get_meta("ps2_face", false)):   # the sleeper's eyes shut
			fm = (fm as StandardMaterial3D).duplicate()
			(fm as StandardMaterial3D).uv1_offset = PS2Head.cell_offset("closed")
		out.surface_set_material(out.get_surface_count() - 1, fm)
	var off := Transform3D(Basis(Vector3.UP, PI), BIKE_SEAT) if k == SLEEPER \
			else Transform3D(Basis.IDENTITY, Vector3(0.0, -mesh.get_aabb().position.y * s.y, 0.0))
	_looks[key] = [out, off * Transform3D(Basis.from_scale(s), Vector3.ZERO)]
	return _looks[key]


## The people of one look in one cell: xforms = each one's Transform3D (a stool sitter's root on the ground at the stool,
## facing -Z; the sleeper's = the bike prop's own transform), base sets first. No shadow, drawn to VIS_M.
static func multimesh(k: int, xforms: Array) -> MultiMeshInstance3D:
	var lk: Array = prepare(k)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = lk[0]
	mm.instance_count = xforms.size()
	for i: int in range(xforms.size()):
		mm.set_instance_transform(i, (xforms[i] as Transform3D) * (lk[1] as Transform3D))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = VIS_M
	mmi.visibility_range_end_margin = 10.0
	mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	return mmi


## A surface kept with its own material: a face (the PS2 head's own, meta "ps2_face", or the classic face texture,
## CharacterBuilder._tex "char_face_*") or the floral cloth (the aunty's two-piece: its flowers are the look).
static func _kept(m: BaseMaterial3D) -> bool:
	if bool(m.get_meta("ps2_face", false)):
		return true
	var t: Texture2D = m.albedo_texture
	if t == null:
		return false
	for f: String in CharacterBuilder._tex_cache.keys():
		if CharacterBuilder._tex_cache[f] == t:
			return f.begins_with("char_face_") or f.begins_with("char_ps2_face_") or f.begins_with("char_cloth_floral_")
	return false


## The decompressed image of a texture (cached), null when it is not readable.
static func _image(t: Texture2D) -> Image:
	if _imgs.has(t):
		return _imgs[t]
	var img: Image = t.get_image()
	if img != null and not img.is_empty():
		if img.is_compressed():
			img.decompress()
	else:
		img = null
	_imgs[t] = img
	return img


## The mean colour of a texture (a triplanar cloth flattened to one colour); white when its image is not readable.
static func _mean(t: Texture2D) -> Color:
	if _means.has(t):
		return _means[t]
	var c := Color.WHITE
	var img: Image = _image(t)
	if img != null:
		var acc := Color(0.0, 0.0, 0.0, 0.0)
		for y: int in range(16):
			for x: int in range(16):
				acc += img.get_pixel(int((float(x) + 0.5) * float(img.get_width()) / 16.0), int((float(y) + 0.5) * float(img.get_height()) / 16.0))
		c = acc / 256.0
		c.a = 1.0
	_means[t] = c
	return c


## The flattened surfaces' material: vertex colour as albedo (sRGB, like the albedo colours it replaces), the PS2 flat toon
## of the vice cloth (CharacterBuilder._flat_cloth) in vice, the classic toon with its ink outline (_style_mat) otherwise.
static func flat_material() -> StandardMaterial3D:
	var key: String = "%s|%s" % [str(CharacterBuilder.ps2), str(CharacterBuilder.toon)]
	if _flat_mats.has(key):
		return _flat_mats[key]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.35 if CharacterBuilder.ps2 else 0.8
	if CharacterBuilder.ps2:
		m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		m.metallic_specular = 0.0
	else:
		CharacterBuilder._style_mat(m)
	_flat_mats[key] = m
	return m
