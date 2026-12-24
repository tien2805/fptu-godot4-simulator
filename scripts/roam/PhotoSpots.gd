# File: res://scripts/roam/PhotoSpots.gd
# The ten photo spots "Điểm sống ảo" (Wave 11 stream move, spec 11.6). A RoamExtras system, in story free roam and in KHÁM
# PHÁ CAMPUS alike.
#   - In the world: a flat ring with a phone on the ground and a floating "ĐIỂM SỐNG ẢO" label at each spot (one shared
#     mesh and two shared materials: cyan, green once its picture is taken; nothing runs per frame, no collider).
#   - [E] there (Interact, on foot) raises the phone (PhoneCamera, the Day 1 stake-out's camera): the landmark in the
#     middle, hold steady, [E] again. A framed shot saves a small picture with its caption to the album
#     (PhoneCamera.album_dir) and pays PAY Cóc Vàng the first time (Progress.pay_once("photo.<id>"), then [done] photo);
#     a later one only replaces the picture.
#   - The phone's "Hồ sơ" page: the group "photo", its list with the pictures (build_list); a spot not taken yet shows its
#     area there and a camera mark on the [M] map from the second zoom step (open_points).
# Where: SPOTS holds the stand point (map x, z), found once with a real roam: dry free floor off the carriageways with a
# clear line to the landmark. Every spot keeps NightRoads.CINE_CLEAR m from the baked cinematic stage points except the
# ones marked "near" (the BE6 and the campus exception of the Wave 11 brief): those stand outside every stage box and
# BE6Site.keep_clear() circle, and the whole system hides on the first frame of a cinematic (the roam's child_entered_tree
# sees the CinePlayer). keepout() hands every spot's disc to StreetLayer, so no street prop stands on it.
# tests/test_photo_spots.gd checks all of it.
# No GameFX / StageManager / StoryDirector identifiers here (class_name scripts compile before the autoloads in tests).
class_name PhotoSpots
extends Node

const PAY: int = 50
const GROUP: String = "photo"
const GROUP_TITLE: String = "Điểm sống ảo"
const GROUP_ORDER: int = 55
const REACH_M: float = 2.2
const KEEP_M: float = 2.5
const TICK_S: float = 0.25
const CYAN := Color("#3FF2FF")
const GREEN := Color("#7CFFB2")
const INK := Color("#1B0F33")
const T_TAKE: String = "Chụp sống ảo: %s"
const T_AGAIN: String = "Chụp lại: %s"
const T_TAG: String = "ĐIỂM SỐNG ẢO"
const T_DONE: String = "Đã đăng: %s · \"%s\" · Ảnh %d/%d"
const T_RETAKE: String = "Ảnh mới của %s đã vào album."
const T_UNKNOWN: String = "Còn %d điểm chưa chụp, có dấu máy ảnh trên bản đồ [M] khi phóng to:"
const T_AREA: String = "  ??? · %s"
## id, name, caption, area (the hint of the album list while it is not taken), at (map x, z: where he stands), target (the landmark's middle), half (its half size, m), fov.
const SPOTS: Array = [
	{"id": "be6", "name": "Quảng trường BE6", "caption": "BE6 chiều nay, deadline chiều mai",
		"area": "Vinhomes, trước sảnh BE6", "at": Vector2(3897.1, -449.2), "target": Vector3(3910.6, 12.0, -409.1), "half": 16.0, "fov": 58.0, "near": true},
	{"id": "vinmall", "name": "VinMall", "caption": "Đi mall cho mát, ví cũng mát theo",
		"area": "Vinhomes, vỉa hè trước trung tâm thương mại", "at": Vector2(3550.0, -121.0), "target": Vector3(3555.5, 7.0, -152.2), "half": 10.0, "fov": 52.0},
	{"id": "hoa_giay", "name": "Kênh Hoa Giấy", "caption": "Kênh thì có, hoa giấy chỉ có trên bảng tên đường",
		"area": "Vinhomes, bờ kênh phía bắc BE6", "at": Vector2(3891.6, -698.0), "target": Vector3(3850.0, 2.5, -713.0), "half": 12.0, "fov": 58.0},
	{"id": "anh_sang", "name": "Vòng xoay Công viên Ánh Sáng", "caption": "Đi vòng vòng tìm ánh sáng cuộc đời",
		"area": "Vinhomes, gần vòng xoay phía nam", "at": Vector2(3721.0, 160.0), "target": Vector3(3753.0, 3.0, 97.0), "half": 14.0, "fov": 46.0},
	{"id": "rach_ham", "name": "Cầu Rạch Hầm", "caption": "Qua cầu rút ván, qua môn rút kinh nghiệm",
		"area": "Đường Nguyễn Xiển, bờ rạch cạnh cầu", "at": Vector2(2099.3, 167.5), "target": Vector3(2122.0, 3.0, 156.0), "half": 9.0, "fov": 48.0},
	{"id": "d1", "name": "Vòng xoay D1", "caption": "Xoay ba vòng vẫn chưa ra trường",
		"area": "Khu Công nghệ cao, vòng xoay gần trường", "at": Vector2(105.5, 214.9), "target": Vector3(68.5, 4.5, 178.0), "half": 8.0, "fov": 46.0},
	{"id": "fptu", "name": "Cổng trường FPTU", "caption": "Cổng vào thì rộng, cổng ra thì hẹp",
		"area": "Đường D1, trước cổng trường", "at": Vector2(2.6, 122.1), "target": Vector3(16.1, 4.0, 99.5), "half": 8.0, "fov": 50.0, "near": true},
	{"id": "ho_sen", "name": "Hồ sen", "caption": "Sen còn nở được, GPA thì chưa",
		"area": "Trong trường, bên hồ nước", "at": Vector2(-8.7, -2.7), "target": Vector3(-16.9, 0.4, -8.1), "half": 5.0, "fov": 54.0, "near": true},
	{"id": "coc_vang", "name": "Tượng Cóc Vàng", "caption": "Sờ Cóc Vàng lấy vía qua môn",
		"area": "Trong trường, cạnh linh vật", "at": Vector2(-25.4, 2.2), "target": Vector3(-20.4, 2.2, 12.8), "half": 2.0, "fov": 40.0, "near": true},
	{"id": "hutech", "name": "Cổng HUTECH", "caption": "Sang hàng xóm xem cỏ có xanh hơn không",
		"area": "Đường D1, trước cổng trường hàng xóm", "at": Vector2(-91.0, 31.5), "target": Vector3(-108.4, 4.5, 42.6), "half": 8.0, "fov": 60.0},
]
const SHADER: String = """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform vec4 col : source_color = vec4(0.25, 0.95, 1.0, 1.0);
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float ring = step(0.82, r) * step(r, 0.96);
	vec2 q = abs(p);
	float phone = step(q.x, 0.27) * step(q.y, 0.46) * (1.0 - step(q.x, 0.2) * step(q.y, 0.36));
	float lens = step(length(p - vec2(0.0, -0.12)), 0.1);
	float a = clamp(ring + phone + lens, 0.0, 1.0);
	if (a < 0.5) { discard; }
	ALBEDO = col.rgb * (1.0 + 0.35 * sin(TIME * 2.5));
}
"""

static var _mesh: QuadMesh = null
static var _mat_new: ShaderMaterial = null
static var _mat_done: ShaderMaterial = null

var roam: Node3D = null
var camera: PhoneCamera = null
var root: Node3D = null
var points: Array[Vector3] = []          # each spot's floor point
var rings: Array[MeshInstance3D] = []
var tags: Array[Label3D] = []
var last_line: String = ""
var _ids: Array[int] = []
var _t: float = 0.0
var _hidden: bool = false


static func attach(r: Node3D) -> Node:
	if r == null or r.get("player") == null or not r.has_method("free_spot_at"):
		return null
	var p := PhotoSpots.new()
	p.name = "PhotoSpots"
	p.roam = r
	r.add_child(p)
	p._setup()
	return p


## ProfilePage's hook (RoamExtras scripts are asked for their groups before any roam exists).
static func register_groups() -> void:
	Progress.register_group(GROUP, GROUP_TITLE, SPOTS.size(), GROUP_ORDER)
	ProfilePage.set_detail(GROUP, PhotoSpots.build_list)


## Keep-out discs [Vector2 centre, float radius] (StreetLayer.KEEPOUT_SCRIPTS).
static func keepout(_m: MapData) -> Array:
	var out: Array = []
	for s: Dictionary in SPOTS:
		out.append([s["at"], KEEP_M])
	return out


## The spots not taken yet (map points): the [M] map marks them.
static func open_points() -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in SPOTS.size():
		if not taken(i):
			out.append(SPOTS[i]["at"])
	return out


static func taken(i: int) -> bool:
	return Progress.done(GROUP, String(SPOTS[i]["id"]))


func _setup() -> void:
	register_groups()
	_shared()
	camera = PhoneCamera.new()
	camera.name = "PhoneCamera"
	add_child(camera)
	camera.setup(roam)
	camera.shot.connect(on_shot)
	root = Node3D.new()
	root.name = "Spots"
	add_child(root)
	for i: int in SPOTS.size():
		var at: Vector2 = SPOTS[i]["at"]
		var f: Variant = roam.call("free_spot_at", Vector3(at.x, 0.0, at.y), 0.0)
		points.append(f if f is Vector3 else Vector3(at.x, 0.0, at.y))
		_build_spot(i)
		_ids.append(Interact.add(self, _point.bind(i), REACH_M, _label_of.bind(i), start.bind(i), {"when": _open}))
	roam.child_entered_tree.connect(_on_roam_child)


static func _shared() -> void:
	if _mesh != null:
		return
	_mesh = QuadMesh.new()
	_mesh.size = Vector2(1.7, 1.7)
	_mesh.orientation = PlaneMesh.FACE_Y
	var sh := Shader.new()
	sh.code = SHADER
	_mat_new = ShaderMaterial.new()
	_mat_new.shader = sh
	_mat_new.set_shader_parameter("col", CYAN)
	_mat_done = ShaderMaterial.new()
	_mat_done.shader = sh
	_mat_done.set_shader_parameter("col", GREEN.darkened(0.35))


func _build_spot(i: int) -> void:
	var to: Vector3 = SPOTS[i]["target"] as Vector3 - points[i]
	var m := MeshInstance3D.new()
	m.name = String(SPOTS[i]["id"])
	m.mesh = _mesh
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visibility_range_end = 90.0
	root.add_child(m)
	m.position = points[i] + Vector3(0.0, 0.04, 0.0)
	m.rotation.y = atan2(-to.x, -to.z)
	rings.append(m)
	var l := Label3D.new()
	l.text = "%s\n%s" % [T_TAG, String(SPOTS[i]["name"])]
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.pixel_size = 0.005
	l.font_size = 40
	l.outline_size = 10
	l.outline_modulate = INK
	l.position = Vector3(0.0, 2.3, 0.0)
	l.visibility_range_end = 35.0
	m.add_child(l)
	tags.append(l)
	_paint(i)


func _paint(i: int) -> void:
	var done: bool = taken(i)
	rings[i].material_override = _mat_done if done else _mat_new
	tags[i].modulate = GREEN if done else CYAN


func _point(i: int) -> Vector3:
	return points[i]


func _open() -> bool:
	return not _hidden and not camera.up


func _label_of(i: int) -> String:
	return (T_AGAIN if taken(i) else T_TAKE) % String(SPOTS[i]["name"])


## [E]: the phone goes up.
func start(i: int) -> void:
	if camera.raise(SPOTS[i]):
		root.visible = false                 # no ring, no label in the picture


## PhoneCamera.shot: a framed picture.
func on_shot(id: String) -> void:
	var i: int = -1
	for k: int in SPOTS.size():
		if String(SPOTS[k]["id"]) == id:
			i = k
	if i < 0:
		return
	var first: bool = not taken(i)
	if first:
		var paid: int = Progress.pay_once("photo." + id, "done", {"done": PAY}, "ảnh sống ảo")
		if paid > 0 or Progress.paid("photo." + id) != "":
			Progress.mark(GROUP, id)
	_paint(i)
	last_line = T_DONE % [String(SPOTS[i]["name"]), String(SPOTS[i]["caption"]), Progress.count(GROUP), SPOTS.size()] if first \
		else T_RETAKE % String(SPOTS[i]["name"])
	if roam.has_method("flash_hint"):
		roam.call("flash_hint", last_line)
	camera.lower()
	root.visible = not _hidden


func _on_roam_child(n: Node) -> void:
	if n is CinePlayer:                      # hidden before the cut's first frame
		_hidden = true
		root.visible = false
		camera.lower()


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = TICK_S
	if _hidden and roam.get("cine_player") == null:
		_hidden = false
	root.visible = not _hidden and not camera.up


# ---------------------------------------------------------------------------
# The phone list
# ---------------------------------------------------------------------------
static func build_list(list: VBoxContainer, _phone: StoryPhone) -> void:
	var left: Array[String] = []
	for i: int in SPOTS.size():
		if not taken(i):
			left.append(T_AREA % String(SPOTS[i]["area"]))
			continue
		list.add_child(_row("%s: \"%s\"" % [String(SPOTS[i]["name"]), String(SPOTS[i]["caption"])], Color("#F4F1FF")))
		var tex: Texture2D = picture(String(SPOTS[i]["id"]))
		if tex != null:
			var t := TextureRect.new()
			t.texture = tex
			t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			t.custom_minimum_size = Vector2(0.0, 150.0)
			t.mouse_filter = Control.MOUSE_FILTER_IGNORE
			list.add_child(t)
	if not left.is_empty():
		list.add_child(_row(T_UNKNOWN % left.size(), Color("#B8A9D9")))
		for line: String in left:
			list.add_child(_row(line, Color("#B8A9D9")))


## The album's picture of a spot, null when there is none (or this run may not read the owner's files).
static func picture(id: String) -> Texture2D:
	var p: String = PhoneCamera.path_of(id)
	if (p.begins_with("user://") and not SaveFile.user_files_ok()) or not FileAccess.file_exists(p):
		return null
	var img := Image.new()
	if img.load_jpg_from_buffer(FileAccess.get_file_as_bytes(p)) != OK:
		return null
	return ImageTexture.create_from_image(img)


static func _row(text: String, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", 2)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _exit_tree() -> void:
	for id: int in _ids:
		Interact.remove(id)
	_ids.clear()
