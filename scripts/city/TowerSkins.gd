# File: res://scripts/city/TowerSkins.gd
# The colour table of the wave "phố thật" tower skins (brief 2026-11-19-real-streets-brief.md, stream towers item 2;
# plan docs/superpowers/plans/2026-11-19-rs-towers.md), one dictionary per skin, and the storey -> atlas row rule.
# generate_city_textures.py draws city_skin_<skin>.png (+ _e.png) from the same hexes (its SKINS table);
# tests/test_city_textures.py parses the hexes of this file and checks them against the generator and against sample
# pixels of the atlases (within 6 %). Hexes are Street View daylight estimates (SV1-SV4, SV11, plus or minus 10 %).
#
# Per skin:
#   colours  "body", "glass", "band", "accent", "podium" (shop frames), "crown" (the parapet and plant room trim),
#            "canopy" (the podium canopy slab); hex strings.
#   rows     "low": rows of the storeys right above the podium (bottom first), "cycle": the body rows (repeating),
#            "top": the rows of the top storeys (top storey first). Rows 7 and 8 are the podium (TowerKit header).
#   "shift": u offset (in tiles) added on every second repeat of the cycle (oasis: the zig-zag frames step one bay).
#   "short_row": the body row of short faces (oasis: the glass side walls), -1 none.
#   "ground_h": storey height of a tall ground storey (ginza arcade), 0 = the building's own storey height.
#   "arcade_m": rows 7-8 are one continuous strip of this many metres per atlas width (ginza), 0 = podium cells.
#   "east_row": the body row of east-facing walls (mall: the plain east part), -1 none.
#   "swatch": the atlas row holding the swatch of extra geometry (pleats, the open frame, the cornice), -1 none.
#   "night_crown": the crown row 0 of the emission map has lines (lumiere LED, mall pleats).
#   "em_win": the lit window box inside one emission cell [x0, y0, x1, y1] in 0..1.
# Static only, no autoload names (class_name scripts compile before the autoloads in --script tests).
class_name TowerSkins
extends RefCounted

const ROWS: int = 9
## The shophouse-free tower atlases (TowerKit header "ATLAS CONTRACT").
const ATLAS_PX: Vector2 = Vector2(512.0, 768.0)
const TILE_M: float = 18.0
const BAY_M: float = 3.0
const PODIUM_CELLS: int = 8

const SKINS: Dictionary = {
	"beverly": {"body": "#46484D", "glass": "#3A4652", "band": "#C9A04A", "accent": "#EDEDEA", "podium": "#5C5A52", "crown": "#EDEDEA", "canopy": "#3E4046",
		"low": [], "cycle": [1, 2, 1, 3], "top": [0, 4, 5, 4, 5, 4], "shift": 0.0, "short_row": -1, "ground_h": 0.0, "arcade_m": 0.0,
		"east_row": -1, "swatch": -1, "night_crown": false, "em_win": [0.12, 0.1, 0.88, 0.86]},
	"oasis": {"body": "#5A524C", "glass": "#3E4650", "band": "#D9CBB0", "accent": "#C9CCCF", "podium": "#D8C9B0", "crown": "#D9CBB0", "canopy": "#D8C9B0",
		"low": [], "cycle": [1, 2, 3], "top": [0, 0, 0], "shift": 1.0 / 6.0, "short_row": 4, "ground_h": 0.0, "arcade_m": 0.0,
		"east_row": -1, "swatch": -1, "night_crown": false, "em_win": [0.14, 0.12, 0.86, 0.84]},
	"solari": {"body": "#6E6A66", "glass": "#3C4550", "band": "#C9A04A", "accent": "#EDEDE8", "podium": "#D6D0C4", "crown": "#EDEDE8", "canopy": "#D6D0C4",
		"low": [], "cycle": [1, 2, 3], "top": [0], "shift": 0.0, "short_row": -1, "ground_h": 0.0, "arcade_m": 0.0,
		"east_row": -1, "swatch": -1, "night_crown": false, "em_win": [0.14, 0.12, 0.86, 0.84]},
	"glory": {"body": "#3B3E44", "glass": "#3A4652", "band": "#EDEDE8", "accent": "#E3B33A", "podium": "#DCD8CE", "crown": "#E3B33A", "canopy": "#DCD8CE",
		"low": [], "cycle": [1, 2], "top": [0], "shift": 0.0, "short_row": -1, "ground_h": 0.0, "arcade_m": 0.0,
		"east_row": -1, "swatch": -1, "night_crown": false, "em_win": [0.14, 0.14, 0.86, 0.84]},
	"rainbow": {"body": "#F1F1EE", "glass": "#4C5A68", "band": "#9DA1A6", "accent": "#3A3C40", "podium": "#F1F1EE", "crown": "#F1F1EE", "canopy": "#E4E4E0",
		"low": [], "cycle": [1, 2], "top": [0], "shift": 0.0, "short_row": -1, "ground_h": 0.0, "arcade_m": 0.0,
		"east_row": -1, "swatch": -1, "night_crown": false, "em_win": [0.18, 0.16, 0.82, 0.8]},
	"origami": {"body": "#E6E8EA", "glass": "#4A5560", "band": "#9DA1A6", "accent": "#C4C8CC", "podium": "#E6E8EA", "crown": "#E6E8EA", "canopy": "#D8DADC",
		"low": [], "cycle": [1, 2], "top": [0], "shift": 0.0, "short_row": -1, "ground_h": 0.0, "arcade_m": 0.0,
		"east_row": -1, "swatch": -1, "night_crown": false, "em_win": [0.05, 0.22, 0.95, 0.74]},
	"masteri": {"body": "#F2F3F3", "glass": "#4A4F55", "band": "#7FA7C9", "accent": "#DADDE0", "podium": "#6B5640", "crown": "#F2F3F3", "canopy": "#6B5640",
		"low": [], "cycle": [1], "top": [0, 4, 4, 4, 4], "shift": 0.0, "short_row": -1, "ground_h": 0.0, "arcade_m": 0.0,
		"east_row": -1, "swatch": -1, "night_crown": false, "em_win": [0.2, 0.18, 0.8, 0.78]},
	"lumiere": {"body": "#EEE9E0", "glass": "#4A5058", "band": "#B7AA98", "accent": "#4E7A3E", "podium": "#4A4A4A", "crown": "#EEE9E0", "canopy": "#4A4A4A",
		"low": [4, 4], "cycle": [1, 2, 3], "top": [0], "shift": 0.0, "short_row": -1, "ground_h": 0.0, "arcade_m": 0.0,
		"east_row": -1, "swatch": -1, "night_crown": true, "em_win": [0.16, 0.14, 0.84, 0.82]},
	"opus": {"body": "#A9A9A4", "glass": "#2E3236", "band": "#8E8E8A", "accent": "#4F8F5A", "podium": "#A9A9A4", "crown": "#A9A9A4", "canopy": "#2E7DBA",
		"low": [], "cycle": [1, 2, 3, 4, 5], "top": [], "shift": 0.0, "short_row": -1, "ground_h": 0.0, "arcade_m": 0.0,
		"east_row": -1, "swatch": 6, "night_crown": false, "em_win": [0.2, 0.2, 0.8, 0.8]},
	"mall": {"body": "#6FC3D6", "glass": "#5BAFC4", "band": "#E8EEF0", "accent": "#A7DCE6", "podium": "#A9B8C2", "crown": "#E8EEF0", "canopy": "#3C3F44",
		"low": [3], "cycle": [1], "top": [0], "shift": 0.0, "short_row": -1, "ground_h": 0.0, "arcade_m": 0.0,
		"east_row": 2, "swatch": 5, "night_crown": true, "em_win": [0.0, 0.08, 1.0, 0.92], "pleat": "#B9D3E3", "line": "#7FF3FF"},
	"ginza": {"body": "#EFE8DA", "glass": "#2E3440", "band": "#D8C49A", "accent": "#F6F4EE", "podium": "#D8C49A", "crown": "#F6F4EE", "canopy": "#D8C49A",
		"low": [], "cycle": [1, 2], "top": [0], "shift": 0.0, "short_row": -1, "ground_h": 5.5, "arcade_m": 20.0,
		"east_row": -1, "swatch": 3, "night_crown": false, "em_win": [0.25, 0.15, 0.75, 0.85]},
	"office": {"body": "#F2F3F3", "glass": "#6F94B8", "band": "#4E7A3E", "accent": "#DCDFE2", "podium": "#C9CED4", "crown": "#F2F3F3", "canopy": "#C9CED4",
		"low": [], "cycle": [1], "top": [0], "shift": 0.0, "short_row": -1, "ground_h": 0.0, "arcade_m": 0.0,
		"east_row": -1, "swatch": -1, "night_crown": false, "em_win": [0.0, 0.3, 1.0, 0.72]},
}
## F-Town 3 (an office of 7 storeys) shows the planter line every second floor (R3): its own cycle.
const OFFICE_LOW_CYCLE: Array[int] = [1, 2]
const OFFICE_LOW_LEVELS: int = 10

## Look set "tòa" (LookSwitch, brief stream towers item 8): A the table as drawn, B "nắng chiều" (bodies 15 % toward
## #F4D9B8, glass about 10 % lighter): the albedo times 0.85 plus 0.15 x the warm colour through an ADD detail layer.
const LOOKS: Dictionary = {"A": {"name": "đúng màu", "k": 0.0}, "B": {"name": "nắng chiều", "k": 0.15}}
const LOOK_DEFAULT: String = "A"
const WARM: Color = Color("#F4D9B8")

static var look: String = LOOK_DEFAULT
static var _mats: Dictionary = {}
static var _trim: StandardMaterial3D = null
static var _warm_tex: ImageTexture = null


static func has(skin: String) -> bool:
	return SKINS.has(skin)


static func color(skin: String, key: String) -> Color:
	var s: Dictionary = SKINS.get(skin, SKINS["rainbow"])
	return Color(String(s.get(key, s["body"])))


## The atlas row of storey `k` (0 = ground) of a building with `levels` storeys and `podium` podium storeys
## (`front`: a podium storey on an edge facing a carriageway). Rows 7 / 8 = podium (TowerKit applies the cell),
## then the skin's low rows, the cycle, and the top rows over the last storeys.
static func row_for(skin: String, k: int, levels: int, podium: int, levels_hint: int = -1) -> int:
	var s: Dictionary = SKINS.get(skin, SKINS["rainbow"])
	if k < podium:
		return 8 if k == 0 else 7
	var top: Array = s["top"]
	var from_top: int = levels - 1 - k
	if from_top < top.size() and levels - top.size() > podium:
		return int(top[from_top])
	var low: Array = s["low"]
	var j: int = k - podium
	if j < low.size():
		return int(low[j])
	var cyc: Array = cycle_of(skin, levels if levels_hint < 0 else levels_hint)
	return int(cyc[(j - low.size()) % cyc.size()])


## The body cycle of a skin (office: F-Town 3's planter line under OFFICE_LOW_LEVELS storeys).
static func cycle_of(skin: String, levels: int) -> Array:
	if skin == "office" and levels < OFFICE_LOW_LEVELS:
		return OFFICE_LOW_CYCLE
	return (SKINS.get(skin, SKINS["rainbow"]) as Dictionary)["cycle"]


## u shift (tiles) of body storey `k` (the oasis zig-zag): `shift` on every second repeat of the cycle.
static func u_shift(skin: String, k: int, podium: int, levels: int) -> float:
	var s: Dictionary = SKINS.get(skin, SKINS["rainbow"])
	var sh: float = float(s["shift"])
	if sh == 0.0:
		return 0.0
	var j: int = k - podium - (s["low"] as Array).size()
	if j < 0:
		return 0.0
	var n: int = cycle_of(skin, levels).size()
	return sh if (j / n) % 2 == 1 else 0.0


## The skin material (cached; ViceStyle.forget_cached_materials drops the cache): the atlas, uv1_scale 1 (the UVs carry
## the rows), meta facade_style "skin_<skin>" so ViceStyle lights its emission map on UV2 at night. Classic and vice
## both use it (real colours are not a look).
static func material(skin: String) -> StandardMaterial3D:
	if _mats.has(skin):
		return _mats[skin]
	LookSwitch.ensure_loaded()   # the saved "tòa" set before the first material
	var m := StandardMaterial3D.new()
	var t: Texture2D = load_compressed("city_skin_%s.png" % skin)
	if t:
		m.albedo_texture = t
	else:
		m.albedo_color = color(skin, "body")
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.uv1_scale = Vector3.ONE
	m.roughness = 0.6 if skin in ["mall", "masteri", "office"] else 0.8
	m.metallic = 0.05
	m.set_meta("facade_style", "skin_" + skin)
	_mats[skin] = m
	_apply_look(m)
	return m


## A code-drawn texture of assets/textures as a VRAM-compressed ImageTexture: mipmaps, then S3TC from sRGB (DXT1
## for an opaque image, DXT5 with alpha), so a 512 x 768 atlas takes 0.26 MB instead of 2.1 MB (RGBA8). Falls back to
## RGBA8 with mipmaps when the compressor is missing (an export template without it) or fails. null when the file is
## missing. For any stream's runtime-loaded colour textures (albedo, emission); not for normal or data maps.
static func load_compressed(file_name: String) -> Texture2D:
	var img: Image = FPTUCampusBuilder._load_image_file(FPTUCampusBuilder.TEX_DIR + file_name)
	if img == null:
		return null
	return compress_tex(img)


## The same for an Image in hand (it is changed in place).
static func compress_tex(img: Image) -> Texture2D:
	compress_image(img)
	return ImageTexture.create_from_image(img)


## In place: mipmaps, then S3TC from sRGB (RGBA8 with mipmaps when the compressor fails); a compressed image is left as
## it is. Shared with StreetLayer's atlases.
static func compress_image(img: Image) -> void:
	if img.is_compressed():
		return
	img.convert(Image.FORMAT_RGB8 if img.detect_alpha() == Image.ALPHA_NONE else Image.FORMAT_RGBA8)
	img.generate_mipmaps()
	if img.compress(Image.COMPRESS_S3TC, Image.COMPRESS_SOURCE_SRGB) != OK:
		img.convert(Image.FORMAT_RGBA8)
		if not img.has_mipmaps():
			img.generate_mipmaps()


## The shared trim material of every skinned building's third surface (parapets, crowns, canopies, plant rooms,
## hoarding): vertex colours (sRGB).
static func trim_material() -> StandardMaterial3D:
	if _trim == null:
		_trim = StandardMaterial3D.new()
		_trim.vertex_color_use_as_albedo = true
		_trim.vertex_color_is_srgb = true
		_trim.roughness = 0.85
	return _trim


## LookSwitch "tòa" row: the set id ("A" | "B"). Unknown ids are ignored. Retints every cached skin material at once.
static func set_look(set_id: String) -> void:
	if not LOOKS.has(set_id):
		return
	look = set_id
	for m: Variant in _mats.values():
		_apply_look(m as StandardMaterial3D)


static func _apply_look(m: StandardMaterial3D) -> void:
	if m == null:
		return
	var k: float = float((LOOKS[look] as Dictionary)["k"])
	if k <= 0.0:
		m.albedo_color = Color.WHITE
		m.detail_enabled = false
		return
	# both colours are sRGB uniforms (linearised by the shader): pick them so the mix happens at k in linear light
	if _warm_tex == null:
		var lin: Color = WARM.srgb_to_linear() * k
		var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		img.fill(Color(lin.r, lin.g, lin.b, 1.0).linear_to_srgb())
		_warm_tex = ImageTexture.create_from_image(img)
	m.albedo_color = Color(1.0 - k, 1.0 - k, 1.0 - k).linear_to_srgb()
	m.detail_enabled = true
	m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.detail_albedo = _warm_tex


## ViceStyle: forget the cached materials (the art style changed).
static func forget() -> void:
	_mats = {}
	_trim = null
