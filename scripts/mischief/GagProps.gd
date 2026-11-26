# File: res://scripts/mischief/GagProps.gd
# "Trò vặt", the 12 gag props, and the five neighbourhood dogs (Wave 10 stream mischief2, spec
# 2026-11-17-waves-8-9-master-design.md 11.5; plan docs/superpowers/plans/2026-11-26-w10-mischief2.md T4). A child of
# MischiefBook (made in its _ready, driven by its advance(dt) through book.extras).
#   Gags (GAGS): one [E] each (Interact, radius USE_R, the gold rim on the prop's meshes), one joke: a line, a sound, a
#   small animation; the first use marks Progress "gag" (the completion group "Trò vặt", 12, MischiefBook.register_groups).
#   Places: map points measured clear of roads, buildings and water; BE6 points as (fwd, right) from BE6Site.door(); the
#   campus through the roam's campus_xf. Every one keeps MIN_CINE_M from the baked cinematic stage points (FAR_CINE_M
#   away from BE6 and the campus; tests/test_mischief_gags.gd checks them).
#   Gag 3 is home's notice board (BE6Site.OFFSETS "notice_board") when home's builder exists (the node "NoticeBoard" gets
#   the rim once found); without it this file builds its own board at BOARD_OWN, outside the BE6 keep-clear circles.
#   Gag 7 speaks through sound2's Megaphone when that script exists, else a bubble. Gag 9 is its own pole (street's
#   StreetLayer poles are merged meshes with no API) with a parody number "09xx.xxx.xxx".
#   Dogs (DOGS): StoryShiba with a tint at the BE6 lobby, the park, the guard booth, the canteen and Rạch Hầm. [E] pets
#   ("Vuốt ve chó"); within PET_S after a pet, [E] "Cho ăn cá viên · 15 Cóc Vàng" makes the dog follow for FOLLOW_S,
#   then it walks home. live_dogs() hands them (and Lu, once "pet.lu" is unlocked and placed) to sound2's barks.
#   keepout(m): the discs other streams keep free (every gag, dog, domino row and broom aunty spot).
# Work: a 4 Hz tick (TICK_S: visibility, the cut, far dogs stop animating); per frame only while a gag animates or a dog
# follows or walks home. Everything hides while MischiefBook.cut_active() (a cinematic, a story mission); every [E]
# refuses under MischiefBook.refused() (the room, mayhem_blocked, the bike's other refusals).
# No autoload identifiers (compiled before the autoloads in tests).
class_name GagProps
extends Node3D

signal used(id: String)

const GROUP: String = "gag"
const GROUP_TITLE: String = "Trò vặt"
const USE_R: float = 2.5
const DOG_R: float = 2.2
const TICK_S: float = 0.25
const VIS_M: float = 60.0
const DOG_VIS_M: float = 60.0
const MIN_CINE_M: float = 8.0
const FAR_CINE_M: float = 45.0
const KEEP_R: float = 3.0
const COOL_S: float = 1.0
const PET_S: float = 10.0
const FOLLOW_S: float = 60.0
const FISH_PRICE: int = 15
const DOG_RUN_V: float = 7.5
const DOG_HOME_V: float = 2.2
const DOG_SNAP_M: float = 28.0
const MEGAPHONE: String = "res://scripts/audio/Megaphone.gd"
const HOME_BUILDER: String = "res://scripts/home/BE6Builder.gd"
const BOARD_HOME: Array = ["door", 0.3, 3.0]          # BE6Site.OFFSETS.get("notice_board", BOARD_HOME): home's mesh
const BOARD_OWN: Vector2 = Vector2(0.5, 12.5)         # (fwd, right) from the door: our own board, 9.7 m from a stage
const TOAD_SIGN: Vector3 = Vector3(1.2, 0.0, -1.2)    # campus-local, from CampusDetectors.toad_local()
const T_PET: String = "Vuốt ve chó"
const T_FEED: String = "Cho ăn cá viên · %d Cóc Vàng"
const T_POOR: String = "Không đủ Cóc Vàng mua cá viên"
const T_FOUND: String = "Trò vặt: %s · %d/%d"
const CART_M: float = 5.0
const CHAIR_S: float = 3.0
## {id, title, label (the [E] text), where ("map": at = map x, z | "be6": at = fwd, right from the door | "board" | "toad"),
## at, yaw (degrees, map gags; BE6 gags face fwd)}. Map points: VinMall plaza (claw, chair), Phố Thương Mại (ATM), the
## park east of BE6 (scale), Cóc Mart 24h (cart), Chợ Gò Công (pole), the corridor shophouses (chimes).
const GAGS: Array[Dictionary] = [
	{"id": "may_gap", "title": "Máy gắp thú", "label": "Gắp thú", "where": "map", "at": Vector2(3553.1, -229.0), "yaw": 0.0},
	{"id": "atm", "title": "Cây ATM", "label": "Rút tiền", "where": "map", "at": Vector2(3022.4, -394.6), "yaw": 0.0},
	{"id": "bang_tin", "title": "Bảng tin sảnh", "label": "Đọc bảng tin", "where": "board", "at": Vector2.ZERO, "yaw": 0.0},
	{"id": "wifi", "title": "Thẻ wifi dán tường", "label": "Đọc thẻ wifi", "where": "be6", "at": Vector2(13.0, -8.5), "yaw": 0.0},
	{"id": "can", "title": "Cân sức khỏe", "label": "Lên cân", "where": "map", "at": Vector2(4083.0, -435.5), "yaw": 30.0},
	{"id": "thung_rac", "title": "Thùng rác chim cánh cụt", "label": "Bỏ rác", "where": "be6", "at": Vector2(16.0, 9.8), "yaw": 0.0},
	{"id": "loa_cot", "title": "Loa phường trên cột", "label": "Bật loa", "where": "be6", "at": Vector2(8.0, -12.5), "yaw": 0.0},
	{"id": "xe_day", "title": "Xe đẩy siêu thị", "label": "Đẩy xe", "where": "map", "at": Vector2(3126.1, -406.8), "yaw": 0.0},
	{"id": "khoan", "title": "Cột KHOAN CẮT BÊ TÔNG", "label": "Gọi số trên cột", "where": "map", "at": Vector2(1969.0, -92.0), "yaw": 40.0},
	{"id": "ghe_mat_xa", "title": "Ghế mát-xa", "label": "Ngồi ghế mát-xa", "where": "map", "at": Vector2(3551.0, -224.5), "yaw": 0.0},
	{"id": "chuong_gio", "title": "Chuông gió tiệm tóc", "label": "Rung chuông gió", "where": "map", "at": Vector2(2151.7, 329.8), "yaw": 0.0},
	{"id": "coc_vang", "title": "Tượng Cóc Vàng", "label": "Xoa đầu Cóc", "where": "toad", "at": Vector2.ZERO, "yaw": 0.0},
]
## [name, where ("be6": fwd, right from the door | "map": map x, z | "canteen": campus-local canteen + (-6, 0, 0)), at,
## fur tint].
const DOGS: Array = [
	["lobby", "be6", Vector2(6.5, 14.5), Color("#EFE6D8")],   # 4.6 m from the lift's [E]
	["park", "map", Vector2(4075.6, -446.0), Color("#2E2622")],
	["guard", "be6", Vector2(10.5, -9.5), Color("#9C6B3A")],
	["canteen", "canteen", Vector2.ZERO, Color("#C9A46A")],
	["rach_ham", "map", Vector2(2102.5, 165.1), Color("#6F5238")],
]

static var _live: WeakRef = null

var book: MischiefBook = null
## One per gag: {"def", "node": Node3D (the prop, or home's board), "pos": Vector3 (the [E] point), "entry", "last"}.
var gags: Array[Dictionary] = []
## One per dog: {"name", "node": StoryShiba, "home": Vector3, "state": "home" | "follow" | "return", "pet_until",
## "follow_until", "entry"}.
var dogs: Array[Dictionary] = []
var uses: int = 0                         # tests
var _clock: float = 0.0
var _acc: float = 0.0
var _hidden: bool = false
var _anims: Array[Dictionary] = []        # {"gag", "t", "dur", "step": Callable(u), "end": Callable}
var _board_tries: int = 0
var _megaphone: Object = null


# ---------------------------------------------------------------------------
# Places (static: keepout and the tests read them without a roam)
# ---------------------------------------------------------------------------
static func be6_point(fwd_m: float, right_m: float) -> Vector3:
	return BE6Site.door() + BE6Site.fwd() * fwd_m + BE6Site.right() * right_m


static func home_board() -> bool:
	return ResourceLoader.exists(HOME_BUILDER)


## Gag 3's point: home's notice board when home's builder exists, else ours.
static func board_point() -> Vector3:
	if home_board():
		var o: Array = BE6Site.OFFSETS.get("notice_board", BOARD_HOME)
		var base: Vector3 = BE6Site.spawn().origin if String(o[0]) == "spawn" else BE6Site.door()
		return base + BE6Site.fwd() * float(o[1]) + BE6Site.right() * float(o[2])
	return be6_point(BOARD_OWN.x, BOARD_OWN.y)


## Where gag g stands (y = 0; the campus through cxf).
static func gag_point(g: Dictionary, cxf: Transform3D) -> Vector3:
	var at: Vector2 = g["at"]
	match String(g["where"]):
		"be6":
			return be6_point(at.x, at.y)
		"board":
			return board_point()
		"toad":
			return cxf * (CampusDetectors.toad_local() + TOAD_SIGN)
	return Vector3(at.x, 0.0, at.y)


static func dog_point(d: Array, cxf: Transform3D) -> Vector3:
	var at: Vector2 = d[2]
	match String(d[1]):
		"be6":
			return be6_point(at.x, at.y)
		"canteen":
			return cxf * (FPTUCampusBuilder.canteen_center() + Vector3(-6.0, 0.0, 0.0))
	return Vector3(at.x, 0.0, at.y)


## [[Vector2 centre (map x, z), float radius]]: every gag, dog, domino row and broom aunty spot of this stream. Pure
## (no scene, no roam: the real campus plot), cheap.
static func keepout(_m: MapData) -> Array:
	var cxf: Transform3D = FPTUCampusBuilder.real_plot_transform()
	var out: Array = []
	for g: Dictionary in GAGS:
		var p: Vector3 = gag_point(g, cxf)
		out.append([Vector2(p.x, p.z), KEEP_R])
	for d: Array in DOGS:
		var q: Vector3 = dog_point(d, cxf)
		out.append([Vector2(q.x, q.z), KEEP_R])
	for r: Array in DominoRows.planned():
		var c: Vector3 = r[1]
		out.append([Vector2(c.x, c.z), DominoRows.GAP * float(DominoRows.BIKES) * 0.5 + 1.5])
	for s: Vector2 in StreetDetectors.CuopChoi.SPOTS:
		out.append([s, 4.0])
	return out


## The five dogs alive now, plus Lu once "pet.lu" is unlocked and a node of the group "lu" exists (sound2's barks).
static func live_dogs() -> Array[Node3D]:
	var out: Array[Node3D] = []
	var g: Object = _live.get_ref() if _live != null else null
	if is_instance_valid(g):
		for d: Dictionary in (g as GagProps).dogs:
			var n: Variant = d["node"]
			if is_instance_valid(n) and (n as Node3D).is_inside_tree():
				out.append(n)
	if Progress.has("pet.lu"):
		var tree: SceneTree = Engine.get_main_loop() as SceneTree
		var lu: Node = tree.get_first_node_in_group("lu") if tree else null
		if lu is Node3D and not out.has(lu):
			out.append(lu)
	return out


static func gag_index(id: String) -> int:
	for i: int in GAGS.size():
		if String(GAGS[i]["id"]) == id:
			return i
	return -1


# ---------------------------------------------------------------------------
# Build
# ---------------------------------------------------------------------------
func _ready() -> void:
	name = "GagProps"
	var cxf: Transform3D = CampusDetectors.xf(book)
	for i: int in GAGS.size():
		_add_gag(i, cxf)
	for k: int in DOGS.size():
		_add_dog(k, cxf)
	_find_home_board()
	if book:
		book.scene_cut.connect(_on_cut)
	_live = weakref(self)


func _exit_tree() -> void:
	_stop_anims()
	for g: Dictionary in gags:
		Interact.remove(int(g["entry"]))
	for d: Dictionary in dogs:
		Interact.remove(int(d["entry"]))
	if _live != null and _live.get_ref() == self:
		_live = null


## The ground height at p (the roam's free-spot probe; the point itself never moves: the cine gaps were measured there).
func _ground(p: Vector3) -> Vector3:
	var r: Node = book.roam if book else null
	if r != null and r.has_method("free_spot_at"):
		var s: Variant = r.call("free_spot_at", p, 0.0)
		if s is Vector3:
			return Vector3(p.x, (s as Vector3).y, p.z)
	return p


func _add_gag(i: int, cxf: Transform3D) -> void:
	var g: Dictionary = GAGS[i]
	var id: String = String(g["id"])
	var at: Vector3 = _ground(gag_point(g, cxf))
	var node: Node3D = null
	if id != "bang_tin" or not home_board():
		node = Node3D.new()
		node.name = "Gag_" + id
		add_child(node)
		var yaw: float = deg_to_rad(float(g["yaw"]))
		var bs := Basis(Vector3.UP, yaw)
		if String(g["where"]) in ["be6", "board"]:
			var f: Vector3 = BE6Site.fwd()
			bs = Basis.looking_at(-f, Vector3.UP)     # the front (+Z) faces away from the tower
		node.global_transform = Transform3D(bs, at)
		call("_build_" + id, node)
		_vis(node)
	var use_at: Vector3 = at + Vector3(0.0, 0.9, 0.0)
	if id == "coc_vang":                           # pat the statue's head; the sign beside it carries the rim
		use_at = cxf * CampusDetectors.toad_local() + Vector3(0.0, 0.9, 0.0)
	var rec: Dictionary = {"def": g, "node": node, "pos": use_at, "entry": 0, "last": -999.0}
	gags.append(rec)
	rec["entry"] = _gag_entry(i, node)


func _gag_entry(i: int, rim: Node3D) -> int:
	return Interact.add(self, func() -> Variant: return null if _hidden else gags[i]["pos"], USE_R,
		func() -> String: return _gag_label(i), use.bind(String(GAGS[i]["id"])), {"rim": rim})


## Home's board, once its builder has put it up (its meshes take the rim).
func _find_home_board() -> void:
	if not home_board() or book == null or book.roam == null:
		return
	var i: int = gag_index("bang_tin")
	if gags[i]["node"] != null:
		return
	var nb: Node = book.roam.find_child("NoticeBoard", true, false)
	if nb is Node3D:
		gags[i]["node"] = nb
		Interact.remove(int(gags[i]["entry"]))
		gags[i]["entry"] = _gag_entry(i, nb)


func _vis(n: Node) -> void:
	for c: Node in n.find_children("*", "GeometryInstance3D", true, false):
		var gi := c as GeometryInstance3D
		gi.visibility_range_end = VIS_M
		gi.visibility_range_end_margin = 5.0
		gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		if c is Label3D:
			gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _m(col: Color, rough: float = 0.8, metal: float = 0.0) -> StandardMaterial3D:
	var m: StandardMaterial3D = CineFX._mat(col, rough)
	m.metallic = metal
	return m


static func _label(parent: Node3D, text: String, pos: Vector3, size: int = 48, col: Color = Color.WHITE) -> Label3D:
	var l := Label3D.new()
	l.name = "Sign"
	l.text = text
	l.font_size = size
	l.pixel_size = 0.004
	l.modulate = col
	l.outline_size = 8
	l.outline_modulate = Color(0.05, 0.05, 0.06)
	l.position = pos
	parent.add_child(l)
	return l


func _build_may_gap(n: Node3D) -> void:
	var pink := _m(Color("#E8508A"), 0.5)
	CineFX._box(n, "Base", Vector3(1.0, 0.9, 0.9), Vector3(0.0, 0.45, 0.0), pink)
	var glass := _m(Color(0.75, 0.9, 1.0, 0.25), 0.1)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	CineFX._box(n, "Glass", Vector3(0.96, 0.9, 0.86), Vector3(0.0, 1.35, 0.0), glass)
	CineFX._box(n, "Top", Vector3(1.0, 0.22, 0.9), Vector3(0.0, 1.91, 0.0), pink)
	for k: int in 4:
		CineFX._sphere(n, "Plush%d" % k, 0.1, Vector3(-0.3 + 0.2 * float(k), 1.0, 0.1 - 0.06 * float(k)),
			_m([Color("#F7D154"), Color("#7FD1E8"), Color("#F29BB8"), Color("#9BE07A")][k], 0.95))
	var claw := Node3D.new()
	claw.name = "Claw"
	claw.position = Vector3(0.0, 1.72, 0.0)
	n.add_child(claw)
	var steel := _m(Color("#B8BEC6"), 0.3, 0.6)
	CineFX._box(claw, "Hub", Vector3(0.1, 0.08, 0.1), Vector3.ZERO, steel)
	for k: int in 3:
		var a: float = TAU * float(k) / 3.0
		CineFX._box(claw, "Prong", Vector3(0.025, 0.14, 0.025), Vector3(cos(a) * 0.06, -0.08, sin(a) * 0.06), steel)
	CineFX._box(n, "Slot", Vector3(0.3, 0.18, 0.04), Vector3(0.28, 0.35, 0.46), _m(Color("#202226"), 0.5))
	_label(n, "GẮP THÚ", Vector3(0.0, 1.91, 0.46), 56, Color("#FFF27A"))


func _build_atm(n: Node3D) -> void:
	CineFX._box(n, "Body", Vector3(0.8, 1.7, 0.6), Vector3(0.0, 0.85, 0.0), _m(Color("#5C6670"), 0.4, 0.3))
	CineFX._box(n, "Screen", Vector3(0.42, 0.3, 0.03), Vector3(0.0, 1.25, 0.31), _m(Color("#3FA7E0"), 0.2))
	CineFX._box(n, "Keys", Vector3(0.36, 0.06, 0.2), Vector3(0.0, 0.95, 0.36), _m(Color("#2A2E33"), 0.5))
	var slip: MeshInstance3D = CineFX._box(n, "Slip", Vector3(0.12, 0.005, 0.18), Vector3(0.18, 0.82, 0.24), _m(Color("#FAFAF5"), 0.9))
	slip.visible = false
	_label(n, "ATM · NGÂN HÀNG CÓC", Vector3(0.0, 1.6, 0.31), 40, Color("#FFD85A"))


func _build_bang_tin(n: Node3D) -> void:
	var leg := _m(Color("#4A3A2A"), 0.8)
	for x: float in [-0.65, 0.65]:
		CineFX._box(n, "Leg", Vector3(0.06, 1.8, 0.06), Vector3(x, 0.9, 0.0), leg)
	CineFX._box(n, "Cork", Vector3(1.4, 0.95, 0.05), Vector3(0.0, 1.3, 0.0), _m(Color("#C79A63"), 0.95))
	for k: int in 5:
		CineFX._box(n, "Note%d" % k, Vector3(0.2, 0.26, 0.01), Vector3(-0.5 + 0.25 * float(k), 1.3 + 0.12 * float(k % 2), 0.035),
			_m(Color("#FBFBF2") if k % 2 == 0 else Color("#FFE98A"), 0.9))
	_label(n, "BẢNG TIN BE6", Vector3(0.0, 1.86, 0.04), 44)


func _build_wifi(n: Node3D) -> void:
	CineFX._box(n, "Pole", Vector3(0.05, 1.2, 0.05), Vector3(0.0, 0.6, 0.0), _m(Color("#3A3D42"), 0.6))
	CineFX._box(n, "Card", Vector3(0.36, 0.26, 0.02), Vector3(0.0, 1.32, 0.0), _m(Color("#FFFFFF"), 0.9))
	_label(n, "WIFI\nCô Sáu Hóng", Vector3(0.0, 1.33, 0.015), 22, Color("#1B4F9C"))


func _build_can(n: Node3D) -> void:
	var red := _m(Color("#D8393B"), 0.5)
	CineFX._box(n, "Plate", Vector3(0.5, 0.1, 0.5), Vector3(0.0, 0.05, 0.0), _m(Color("#C9CDD2"), 0.4, 0.4))
	CineFX._box(n, "Column", Vector3(0.14, 1.1, 0.14), Vector3(0.0, 0.6, -0.18), red)
	CineFX._sphere(n, "Dial", 0.2, Vector3(0.0, 1.3, -0.18), red)
	CineFX._box(n, "Face", Vector3(0.22, 0.22, 0.02), Vector3(0.0, 1.3, 0.0), _m(Color("#FFFFF0"), 0.6))
	_label(n, "CÂN SỨC KHỎE · 500đ", Vector3(0.0, 1.6, -0.1), 30)


func _build_thung_rac(n: Node3D) -> void:
	CineFX._box(n, "Body", Vector3(0.5, 0.85, 0.42), Vector3(0.0, 0.43, 0.0), _m(Color("#1E2328"), 0.6))
	CineFX._box(n, "Belly", Vector3(0.36, 0.6, 0.02), Vector3(0.0, 0.42, 0.22), _m(Color("#F4F4EE"), 0.8))
	CineFX._sphere(n, "Head", 0.2, Vector3(0.0, 1.0, 0.0), _m(Color("#1E2328"), 0.6))
	CineFX._box(n, "Mouth", Vector3(0.16, 0.06, 0.12), Vector3(0.0, 0.98, 0.2), _m(Color("#F29A2E"), 0.6))
	for x: float in [-0.07, 0.07]:
		CineFX._sphere(n, "Eye", 0.035, Vector3(x, 1.08, 0.17), _m(Color("#FFFFFF"), 0.3))
	_label(n, "BỎ RÁC ĐÚNG CHỖ", Vector3(0.0, 0.62, 0.24), 22, Color("#1E2328"))


func _build_loa_cot(n: Node3D) -> void:
	CineFX._box(n, "Pole", Vector3(0.18, 4.6, 0.18), Vector3(0.0, 2.3, 0.0), _m(Color("#A8A49C"), 0.9))
	var horn := Node3D.new()
	horn.name = "Horn"
	horn.position = Vector3(0.0, 4.3, 0.25)
	n.add_child(horn)
	var cone := MeshInstance3D.new()
	cone.name = "Cone"
	var cm := CylinderMesh.new()
	cm.top_radius = 0.06
	cm.bottom_radius = 0.26
	cm.height = 0.45
	cone.mesh = cm
	cone.material_override = _m(Color("#D9D4C7"), 0.5, 0.2)
	cone.rotation = Vector3(deg_to_rad(80.0), 0.0, 0.0)
	horn.add_child(cone)
	CineFX._box(n, "Button", Vector3(0.12, 0.16, 0.06), Vector3(0.0, 1.2, 0.12), _m(Color("#C0392B"), 0.5))


func _build_xe_day(n: Node3D) -> void:
	var cart := Node3D.new()
	cart.name = "Cart"
	n.add_child(cart)
	var wire := _m(Color("#B9C2CC"), 0.3, 0.7)
	CineFX._box(cart, "Basket", Vector3(0.55, 0.45, 0.85), Vector3(0.0, 0.72, 0.0), wire)
	CineFX._box(cart, "Handle", Vector3(0.55, 0.05, 0.05), Vector3(0.0, 1.05, 0.46), _m(Color("#D63A3A"), 0.5))
	CineFX._box(cart, "Frame", Vector3(0.5, 0.05, 0.8), Vector3(0.0, 0.22, 0.0), wire)
	for x: float in [-0.22, 0.22]:
		for z: float in [-0.34, 0.34]:
			CineFX._sphere(cart, "Wheel", 0.06, Vector3(x, 0.06, z), _m(Color("#1C1C1C"), 0.7))
	_label(cart, "CÓC MART", Vector3(0.0, 0.8, 0.43), 28, Color("#FFD85A"))


func _build_khoan(n: Node3D) -> void:
	CineFX._box(n, "Pole", Vector3(0.26, 5.0, 0.26), Vector3(0.0, 2.5, 0.0), _m(Color("#9E9A92"), 0.95))
	CineFX._box(n, "Stencil", Vector3(0.5, 0.7, 0.01), Vector3(0.0, 1.6, 0.135), _m(Color("#F2F0EA"), 0.9))
	_label(n, "KHOAN\nCẮT\nBÊ TÔNG\n09xx.xxx.xxx", Vector3(0.0, 1.6, 0.145), 22, Color("#C0392B"))


func _build_ghe_mat_xa(n: Node3D) -> void:
	var leather := _m(Color("#4B1F22"), 0.4)
	CineFX._box(n, "Base", Vector3(0.8, 0.4, 0.9), Vector3(0.0, 0.2, 0.0), _m(Color("#2A2A2E"), 0.6))
	CineFX._box(n, "Seat", Vector3(0.7, 0.18, 0.7), Vector3(0.0, 0.5, 0.05), leather)
	CineFX._box(n, "Back", Vector3(0.7, 0.9, 0.2), Vector3(0.0, 0.95, -0.35), leather)
	for x: float in [-0.4, 0.4]:
		CineFX._box(n, "Arm", Vector3(0.14, 0.3, 0.7), Vector3(x, 0.68, 0.05), leather)
	_label(n, "MÁT-XA 10K", Vector3(0.0, 1.5, -0.24), 32, Color("#FFD85A"))


func _build_chuong_gio(n: Node3D) -> void:
	var post := _m(Color("#6B4A2E"), 0.8)
	CineFX._box(n, "Post", Vector3(0.08, 2.4, 0.08), Vector3(0.0, 1.2, 0.0), post)
	CineFX._box(n, "Arm", Vector3(0.08, 0.06, 0.6), Vector3(0.0, 2.36, 0.28), post)
	var chime := Node3D.new()
	chime.name = "Chime"
	chime.position = Vector3(0.0, 2.3, 0.5)
	n.add_child(chime)
	var brass := _m(Color("#D9B45A"), 0.3, 0.7)
	for k: int in 5:
		var a: float = TAU * float(k) / 5.0
		CineFX._box(chime, "Tube%d" % k, Vector3(0.02, 0.3 - 0.03 * float(k), 0.02), Vector3(cos(a) * 0.07, -0.2, sin(a) * 0.07), brass)
	_label(n, "TIỆM TÓC", Vector3(0.0, 1.7, 0.05), 32, Color("#F29BB8"))


func _build_coc_vang(n: Node3D) -> void:
	CineFX._box(n, "Post", Vector3(0.05, 0.8, 0.05), Vector3(0.0, 0.4, 0.0), _m(Color("#3A3D42"), 0.6))
	CineFX._box(n, "Plate", Vector3(0.5, 0.22, 0.02), Vector3(0.0, 0.86, 0.0), _m(Color("#F2E3B3"), 0.7))
	_label(n, "XOA ĐẦU CÓC", Vector3(0.0, 0.86, 0.015), 26, Color("#7A4E12"))


func _add_dog(k: int, cxf: Transform3D) -> void:
	var d: Array = DOGS[k]
	var home: Vector3 = _ground(dog_point(d, cxf))
	var dog := StoryShiba.new()
	dog.name = "Dog_" + String(d[0])
	_tint(dog, d[3])
	add_child(dog)
	dog.global_position = home
	dog.rotation.y = float(k) * 1.3
	_vis(dog)
	var rec: Dictionary = {"name": String(d[0]), "node": dog, "home": home, "state": "home", "pet_until": -1.0,
		"follow_until": -1.0, "entry": 0}
	dogs.append(rec)
	rec["entry"] = Interact.add(self, func() -> Variant: return null if _hidden or not dog.visible else dog.global_position + Vector3(0.0, 0.4, 0.0),
		DOG_R, func() -> String: return _dog_label(k), dog_use.bind(k), {"rim": dog})


## The fur (StoryShiba's COL_FUR material) of one dog repainted: a new material, the others keep theirs.
static func _tint(dog: StoryShiba, col: Color) -> void:
	var fur: StandardMaterial3D = CineFX._mat(col, 0.9)
	for c: Node in dog.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		var m := mi.material_override as StandardMaterial3D
		if m and m.albedo_color.is_equal_approx(StoryShiba.COL_FUR):
			mi.material_override = fur


# ---------------------------------------------------------------------------
# Gags
# ---------------------------------------------------------------------------
## The hero stands still for something else (the lift panel, a ride, a cinematic): no gag, no dog.
func _held() -> bool:
	var pl: Node3D = book.player() if book else null
	return pl != null and "controls_enabled" in pl and not bool(pl.get("controls_enabled"))


func _gag_label(i: int) -> String:
	if _hidden or book == null or book.refused() or busy(i) or _held():
		return ""
	return String(GAGS[i]["label"])


## True while gag i animates (or is cooling down).
func busy(i: int) -> bool:
	if _clock - float(gags[i]["last"]) < COOL_S:
		return true
	for a: Dictionary in _anims:
		if int(a["gag"]) == i:
			return true
	return false


## [E] at a gag: its joke; the first use marks the completion group.
func use(id: String) -> bool:
	var i: int = gag_index(id)
	if i < 0 or _hidden or book == null or book.mounted() or book.refused() or busy(i):
		return false
	var g: Dictionary = gags[i]
	g["last"] = _clock
	uses += 1
	call("_joke_" + id, g)
	if not Progress.done(GROUP, id):
		Progress.mark(GROUP, id)
		if book.roam and book.roam.has_method("flash_hint"):
			book.roam.call("flash_hint", T_FOUND % [String(GAGS[i]["title"]), Progress.count(GROUP), GAGS.size()])
	used.emit(id)
	return true


func _run(i: int, dur: float, step: Callable, end: Callable = Callable()) -> void:
	_anims.append({"gag": i, "t": 0.0, "dur": dur, "step": step, "end": end})


func _at(g: Dictionary) -> Vector3:
	return g["pos"]


func _joke_may_gap(g: Dictionary) -> void:
	var n: Node3D = g["node"]
	var claw: Node3D = n.get_node("Claw")
	var plush: Node3D = n.get_node("Plush1")
	var p0: Vector3 = plush.position
	book.sound("slide", _at(g), -4.0, 0.8)
	_run(gags.find(g), 3.2, func(u: float) -> void:
		var down: float = 0.0
		if u < 0.3:
			down = u / 0.3
		elif u < 0.4:
			down = 1.0
		elif u < 0.7:
			down = 1.0 - (u - 0.4) / 0.3
		claw.position.y = 1.72 - 0.58 * down
		if u >= 0.4 and u < 0.62:
			plush.position = Vector3(claw.position.x, claw.position.y - 0.18, claw.position.z)
		elif u >= 0.62:
			var f: float = clampf((u - 0.62) / 0.1, 0.0, 1.0)
			plush.position = Vector3(0.0, 1.72 - 0.58 * 0.27 - 0.18, 0.0).lerp(p0, f * f),
		func() -> void:
			claw.position.y = 1.72
			plush.position = p0)
	book.later(2.1, func() -> void:
		book.sound("pop", _at(g), -3.0, 0.7)
		book.say(_at(g) + Vector3(0.0, 1.2, 0.0), "Gần được rồi... rớt.", 2.6))


func _joke_atm(g: Dictionary) -> void:
	var n: Node3D = g["node"]
	var slip: Node3D = n.get_node("Slip")
	var z0: float = 0.24
	slip.visible = true
	book.sound("ding", _at(g), -3.0, 1.0)
	_run(gags.find(g), 0.8, func(u: float) -> void: slip.position.z = z0 + 0.18 * u)
	book.later(0.5, func() -> void: book.say(_at(g) + Vector3(0.0, 1.0, 0.0), "Số dư: đủ mua một ly trà đá", 3.0))
	book.later_for(slip, 4.0, func(s: Node3D) -> void:
		s.visible = false
		s.position.z = z0)


func _joke_bang_tin(g: Dictionary) -> void:
	book.sound("stamp", _at(g), -4.0, 1.1)
	book.say(_at(g) + Vector3(0.0, 1.1, 0.0), "Nhắc đóng phí quản lý lần thứ 14", 3.0)


func _joke_wifi(g: Dictionary) -> void:
	book.sound("ting", _at(g), -3.0, 1.2)
	book.say(_at(g) + Vector3(0.0, 0.8, 0.0), "Mật khẩu: hoimaichuahet", 3.0)


func _joke_can(g: Dictionary) -> void:
	var dial: Node3D = (g["node"] as Node3D).get_node("Face")
	book.sound("ding", _at(g), -3.0, 0.9)
	_run(gags.find(g), 1.6, func(u: float) -> void: dial.rotation.z = sin(u * 30.0) * 0.6 * (1.0 - u),
		func() -> void: dial.rotation.z = 0.0)
	book.say(_at(g) + Vector3(0.0, 1.0, 0.0), "Quý khách nặng...", 1.4)
	book.later(1.5, func() -> void:
		book.sound("clank", _at(g), -3.0, 1.0)
		book.say(_at(g) + Vector3(0.0, 1.0, 0.0), "...xin lỗi, máy hỏng.", 2.4))


func _joke_thung_rac(g: Dictionary) -> void:
	var n: Node3D = g["node"]
	book.say(_at(g) + Vector3(0.0, 0.6, 0.0), "Cảm ơn", 1.8)
	book.sound("pop", _at(g), -4.0, 1.3)
	book.later(0.9, func() -> void:
		book.sound("burp", _at(g), -1.0, 1.0)
		if is_instance_valid(n):
			book.hop(n, 0.12, 0.3))


func _joke_loa_cot(g: Dictionary) -> void:
	var n: Node3D = g["node"]
	var horn: Node3D = n.get_node("Horn")
	book.sound("squeal", horn.global_position, 0.0, 1.0)
	var line: String = "A lô, một hai ba bốn"
	book.later(0.9, func() -> void:
		if not is_instance_valid(horn):
			return
		var mp: Object = _megaphone_on(horn)
		if mp != null and mp.has_method("say"):
			mp.call("say", line)
		else:
			book.say(horn.global_position + Vector3(0.0, 0.5, 0.0), line, 3.0))


## sound2's Megaphone on the horn (once), or null when that script is not there.
func _megaphone_on(horn: Node3D) -> Object:
	if is_instance_valid(_megaphone):
		return _megaphone
	if not ResourceLoader.exists(MEGAPHONE):
		return null
	var scr: Script = load(MEGAPHONE) as Script
	if scr == null:
		return null
	for m: Dictionary in scr.get_script_method_list():
		if String(m.get("name", "")) == "attach":
			_megaphone = scr.call("attach", horn, "")   # no cry of its own: the gag only says its one line
			return _megaphone
	return null


## The cart rolls CART_M ahead with the hero in it (less when something stands in the way), then tips him off.
func _joke_xe_day(g: Dictionary) -> void:
	var pl: Node3D = book.player()
	var n: Node3D = g["node"]
	var cart: Node3D = n.get_node("Cart")
	if pl == null or not ("controls_enabled" in pl) or not bool(pl.get("controls_enabled")):
		book.say(_at(g), "Kẹt bánh rồi.", 1.6)
		return
	var axis: Vector3 = -n.global_transform.basis.z
	var start: Vector3 = n.global_position
	var run: float = _clear_ahead(start + Vector3(0.0, 0.7, 0.0), axis, CART_M + 0.8, pl) - 0.8
	run = clampf(run, 0.5, CART_M)
	pl.set("controls_enabled", false)
	var base_y: float = pl.global_position.y
	book.sound("rumble", start, -2.0, 1.2)
	_run(gags.find(g), 1.6, func(u: float) -> void:
		var e: float = u * u * (3.0 - 2.0 * u)
		cart.position = Vector3(0.0, 0.0, -run * e)
		if is_instance_valid(pl):
			var c: Vector3 = cart.global_position
			pl.global_position = Vector3(c.x, base_y, c.z) - axis * 0.75,
		func() -> void:
			_give_back(pl)
			if _hidden:                            # a cut stopped it: the cart is home again, no fall
				cart.position = Vector3.ZERO
				return
			cart.rotation.z = deg_to_rad(78.0)
			book.sound("clank", cart.global_position, -1.0, 0.9)
			if is_instance_valid(pl):
				PrankReactions.daze(book, 1.2)
				book.say(pl, "Ui da!", 1.6)
			book.later_for(cart, 6.0, func(c: Node3D) -> void:
				c.position = Vector3.ZERO
				c.rotation = Vector3.ZERO))


## The controls back to the hero after a ride or a massage; not under a cinematic (it holds them now and gives them
## back at its end).
func _give_back(pl: Node3D) -> void:
	if not is_instance_valid(pl):
		return
	var r: Node = book.roam if book else null
	if r != null and is_instance_valid(r) and r.get("cine_player") != null:
		return
	var sm: Node = get_node_or_null("/root/StageManager") if is_inside_tree() else null
	if sm != null and bool(sm.get("cinematic_active")):
		return
	pl.set("controls_enabled", true)


## The free run along dir from p (a ray; the player is not an obstacle), at most max_m.
func _clear_ahead(p: Vector3, dir: Vector3, max_m: float, pl: Node3D) -> float:
	if not is_inside_tree():
		return max_m
	var q := PhysicsRayQueryParameters3D.create(p, p + dir * max_m)
	if pl is CollisionObject3D:
		q.exclude = [(pl as CollisionObject3D).get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	return p.distance_to(hit["position"]) if not hit.is_empty() else max_m


func _joke_khoan(g: Dictionary) -> void:
	book.sound("ting", _at(g), -6.0, 1.4)
	book.later(0.6, func() -> void:
		book.sound("drill", _at(g), -3.0, 1.0)
		book.say(_at(g) + Vector3(0.0, 0.9, 0.0), "Thuê bao quý khách vừa gọi hiện đang khoan.", 3.2))


## The hero sits and shakes for CHAIR_S.
func _joke_ghe_mat_xa(g: Dictionary) -> void:
	var pl: Node3D = book.player()
	var n: Node3D = g["node"]
	var model: Node3D = pl.get("model") as Node3D if pl and "model" in pl else null
	if pl == null or not ("controls_enabled" in pl) or not bool(pl.get("controls_enabled")):
		return
	pl.set("controls_enabled", false)
	var seat: Vector3 = n.global_position + n.global_transform.basis.z * 0.35
	if pl.has_method("teleport"):
		pl.call("teleport", Vector3(seat.x, pl.global_position.y, seat.z), n.global_rotation.y + PI)
	else:
		pl.global_position = Vector3(seat.x, pl.global_position.y, seat.z)
	var base: Vector3 = model.position if model else Vector3.ZERO
	book.sound("rumble", seat, -1.0, 1.6)
	book.say(pl, "Ơ ơ ơ ơ ơ...", 2.4)
	_run(gags.find(g), CHAIR_S, func(u: float) -> void:
		if is_instance_valid(model):
			var t: float = u * CHAIR_S
			model.position = base + Vector3(sin(t * 83.0) * 0.035, absf(sin(t * 61.0)) * 0.03, cos(t * 71.0) * 0.03),
		func() -> void:
			if is_instance_valid(model):
				model.position = base
			_give_back(pl))


## Every chime on the street rings (the shop's, then three more down the row), then a dog barks.
func _joke_chuong_gio(g: Dictionary) -> void:
	var n: Node3D = g["node"]
	var chime: Node3D = n.get_node("Chime")
	var at: Vector3 = chime.global_position
	var along: Vector3 = n.global_transform.basis.x
	for k: int in 4:
		var p: Vector3 = at + along * (6.0 * float(k))
		book.later(0.35 * float(k), func() -> void: book.sound("chime", p, -2.0 - float(k), 1.0 + 0.08 * float(k)))
	_run(gags.find(g), 1.8, func(u: float) -> void: chime.rotation.x = sin(u * 26.0) * 0.35 * (1.0 - u),
		func() -> void: chime.rotation.x = 0.0)
	var dog: Node3D = _nearest_dog(at)
	var bark_at: Vector3 = dog.global_position if dog and MischiefBook.flat(dog.global_position, at) < 60.0 else at + along * 25.0
	book.later(1.6, func() -> void:
		book.sound("bark", bark_at, -1.0, 1.0)
		book.say(bark_at + Vector3(0.0, 0.8, 0.0), "Gâu! Gâu!", 1.6))


func _joke_coc_vang(g: Dictionary) -> void:
	book.sound("ting", _at(g), -2.0, 1.5)
	book.say(_at(g) + Vector3(0.0, 0.6, 0.0), "+1 may mắn (không có tác dụng gì đâu)", 3.0)


# ---------------------------------------------------------------------------
# Dogs
# ---------------------------------------------------------------------------
func _nearest_dog(p: Vector3) -> Node3D:
	var best: Node3D = null
	var bd: float = INF
	for d: Dictionary in dogs:
		var n: Node3D = d["node"]
		var dd: float = MischiefBook.flat(n.global_position, p)
		if dd < bd:
			bd = dd
			best = n
	return best


func _dog_label(k: int) -> String:
	if _hidden or book == null or book.refused() or _held():
		return ""
	var d: Dictionary = dogs[k]
	if String(d["state"]) != "follow" and _clock < float(d["pet_until"]):
		return T_FEED % FISH_PRICE
	return T_PET


## [E] at a dog: a pet, or (within PET_S of one) a cá viên that makes it follow.
func dog_use(k: int) -> bool:
	if _hidden or book == null or book.mounted() or book.refused():
		return false
	var d: Dictionary = dogs[k]
	var dog: StoryShiba = d["node"]
	if String(d["state"]) != "follow" and _clock < float(d["pet_until"]):
		return feed(k)
	d["pet_until"] = _clock + PET_S
	_face(dog, book.ppos())
	book.sound("bark", dog.global_position, -4.0, 1.25)
	book.say(dog.global_position + Vector3(0.0, 0.7, 0.0), "Gâu!", 1.4)
	book.hop(dog, 0.18, 0.3)
	return true


func feed(k: int) -> bool:
	var d: Dictionary = dogs[k]
	var dog: StoryShiba = d["node"]
	if not Progress.spend(FISH_PRICE, "Cá viên cho chó"):
		if book.roam and book.roam.has_method("flash_hint"):
			book.roam.call("flash_hint", T_POOR)
		return true
	d["state"] = "follow"
	d["follow_until"] = _clock + FOLLOW_S
	d["pet_until"] = -1.0
	book.sound("bark", dog.global_position, -2.0, 1.1)
	book.hop(dog, 0.3, 0.35)
	book.hop(dog, 0.3, 0.35, 0.45)
	return true


func following() -> int:
	var n: int = 0
	for d: Dictionary in dogs:
		if String(d["state"]) == "follow":
			n += 1
	return n


func _face(n: Node3D, to: Vector3) -> void:
	var v := Vector3(to.x - n.global_position.x, 0.0, to.z - n.global_position.z)
	if v.length_squared() > 0.01:
		n.rotation.y = atan2(-v.x, -v.z)     # -Z faces the target


## Per frame while a dog follows or walks home.
func _move_dogs(dt: float) -> void:
	var pl: Node3D = book.player()
	var pp: Vector3 = book.ppos()
	for k: int in dogs.size():
		var d: Dictionary = dogs[k]
		var st: String = String(d["state"])
		if st == "home":
			continue
		var dog: StoryShiba = d["node"]
		var target: Vector3 = d["home"]
		var speed: float = DOG_HOME_V
		if st == "follow":
			var back: Vector3 = pl.global_transform.basis.z if pl else Vector3.BACK
			target = pp + Vector3(back.x, 0.0, back.z).normalized() * 1.6 + Vector3(0.6 * float(k % 2 * 2 - 1), 0.0, 0.0)
			speed = DOG_RUN_V if not book.mounted() else DOG_RUN_V * 2.0
			if MischiefBook.flat(dog.global_position, pp) > DOG_SNAP_M:
				dog.global_position = Vector3(target.x, pp.y, target.z)
		var v := Vector3(target.x - dog.global_position.x, 0.0, target.z - dog.global_position.z)
		var dist: float = v.length()
		if dist < 0.25:
			dog.play("idle")
			if st == "return":
				d["state"] = "home"
			continue
		var stepm: float = minf(dist, speed * dt * clampf(dist / 1.5, 0.3, 1.0))
		dog.global_position += v / dist * stepm
		if st == "follow":
			dog.global_position.y = pp.y
		_face(dog, target)
		dog.play("walk")


func _send_home(d: Dictionary, snap: bool) -> void:
	d["state"] = "home" if snap else "return"
	d["follow_until"] = -1.0
	if snap:
		var dog: StoryShiba = d["node"]
		dog.global_position = d["home"]
		dog.play("idle")


# ---------------------------------------------------------------------------
# Time
# ---------------------------------------------------------------------------
## The book's advance: the 4 Hz tick; per frame the running gag animations and the moving dogs.
func advance(dt: float) -> void:
	_clock += dt
	_acc += dt
	if _acc >= TICK_S:
		_acc = fmod(_acc, TICK_S)
		_tick()
	if not _anims.is_empty():
		var i: int = 0
		while i < _anims.size():
			var a: Dictionary = _anims[i]
			a["t"] = float(a["t"]) + dt
			var u: float = clampf(float(a["t"]) / float(a["dur"]), 0.0, 1.0)
			(a["step"] as Callable).call(u)
			if u >= 1.0:
				_anims.remove_at(i)
				var e: Callable = a["end"]
				if e.is_valid():
					e.call()
			else:
				i += 1
	for d: Dictionary in dogs:
		if String(d["state"]) != "home":
			_move_dogs(dt)
			break


func _tick() -> void:
	var cut: bool = book.cut_active()
	if cut != _hidden:
		if cut:
			_on_cut()
		else:
			_hidden = false
			visible = true
	if _hidden:
		return
	_board_tries += 1
	if _board_tries in [4, 20]:                  # home's board may be built after the book: look again after 1 s and 5 s
		_find_home_board()
	var pp: Vector3 = book.ppos()
	for d: Dictionary in dogs:
		var dog: StoryShiba = d["node"]
		if String(d["state"]) == "follow" and _clock >= float(d["follow_until"]):
			_send_home(d, false)
		var near: bool = String(d["state"]) != "home" or MischiefBook.flat(dog.global_position, pp) <= DOG_VIS_M
		if near != dog.visible:
			dog.visible = near
		if near != dog.is_processing():
			dog.set_process(near)
		if String(d["state"]) == "return" and MischiefBook.flat(dog.global_position, pp) > DOG_VIS_M:
			_send_home(d, true)


## The animations end where they rest, the hero gets his controls back, a following dog is home again.
func _stop_anims() -> void:
	var list: Array[Dictionary] = _anims.duplicate()
	_anims.clear()
	for a: Dictionary in list:
		(a["step"] as Callable).call(1.0)
		var e: Callable = a["end"]
		if e.is_valid():
			e.call()


func _on_cut() -> void:
	_hidden = true
	visible = false
	if book == null:
		return
	_stop_anims()
	for d: Dictionary in dogs:
		if String(d["state"]) != "home":
			_send_home(d, true)
