# File: res://scripts/home/RoomDecor.gd
# The keepsakes of Phòng 0611 (Wave 10 stream home, spec 13.2): one slot per earned "decor.*" id of
# Progress.unlocked("decor."), built into the room (a child of RoomBuilder's root, in the room's local frame).
#   - Known ids have their own place and shape (KNOWN): the class rewards decor.<class>_2 / _4 (StoryClasses.REWARDS:
#     the Đai vàng poster, the punch bag, the class monitor's name plate, six alarm clocks, the mechanical keyboard, the
#     second monitor, the canteen apron, a mini fridge, the proctor's badge, the fake ceiling camera), decor.coc_vang (the
#     Cóc Vàng statue), decor.the_sinh_vien_vang (the golden card, 30 cards), world2's decor.po_do (the "pô độ" sticker)
#     and decor.ve_xe_buyt (the bus ticket on the card board).
#   - The sixteen things of "Chợ mạng Chốt Đơn" (w11-shops2, DecorShop, spec 13.3) have places too: walls, floor, desk,
#     bed and window. The fan's blades turn, the string lights blink (tick(), HomeRoom at 4 Hz), the bought chair replaces
#     the old one, the tall things have colliders. "toy.da_cau" (RoamEvents, story 8) lies on the shelf as a keepsake.
#   - Any other id gets a generic slot on the shelf's two lower boards (GENERIC_X across, then the next board, then the
#     floor in front of the shelf) with its label (Label3D "Kỷ vật": the raw id has no diacritics, so it never shows).
#   - refresh() rebuilds only when the set of ids changed (Progress "changed", and HomeRoom on every entry).
#   - One merged mesh for every slot, plus a Label3D per generic slot or printed poster, one unshaded mesh for what glows,
#     two for the string lights, one for the fan's blades.
# No autoload identifiers (compiled before the autoloads in tests).
class_name RoomDecor
extends Node3D

const PREFIX: String = "decor."
const T_EMPTY: String = "Kệ còn trống. Học lớp, nhặt thẻ, kỷ vật sẽ về đây."
const T_SHELF: String = "Kỷ vật trong phòng: %d món · %s"
const SHOW_NAMES: int = 3
const T_GENERIC: String = "Kỷ vật"
const GENERIC_X: Array[float] = [-1.5, -1.16, -0.82, -0.48, -0.14]
const GENERIC_Y: Array[float] = [0.68, 0.13]
const GOLD := Color("#E8B923")
## id -> [shape, local position (bottom centre), colour, name ("" = StoryClasses.reward_name)].
const KNOWN: Dictionary = {
	"decor.vovinam_2": ["poster_left", Vector3(-2.98, 1.25, 0.55), Color("#F2C200"), ""],
	"decor.vovinam_4": ["bag", Vector3(-2.2, 0.95, -1.5), Color("#B0302A"), ""],
	"decor.lop_hoc_2": ["plate", Vector3(1.55, 0.77, -1.72), Color("#C0392B"), ""],
	"decor.lop_hoc_4": ["clocks", Vector3(-1.35, 1.78, 2.09), Color("#E74C3C"), ""],
	"decor.do_an_2": ["keyboard", Vector3(1.0, 0.77, -1.68), Color("#2B2F3A"), ""],
	"decor.do_an_4": ["monitor", Vector3(1.55, 0.77, -2.08), Color("#2B2F3A"), ""],
	"decor.can_tin_2": ["apron", Vector3(2.37, 0.85, 0.33), Color("#F4F1EA"), ""],
	"decor.can_tin_4": ["mini_fridge", Vector3(2.7, 0.0, -1.6), Color("#BFE3F2"), ""],
	"decor.coi_thi_2": ["badge", Vector3(2.98, 1.35, 1.2), Color("#2E6FA8"), ""],
	"decor.coi_thi_4": ["camera", Vector3(2.75, 2.8, -2.05), Color("#24262C"), ""],
	"decor.coc_vang": ["frog", Vector3(-0.45, 1.78, 2.09), GOLD, "tượng Cóc Vàng"],
	"decor.the_sinh_vien_vang": ["card", Vector3(-1.2, 1.23, 2.09), GOLD, "cúp Thẻ sinh viên vàng"],
	"decor.po_do": ["sticker", Vector3(2.37, 1.55, -0.3), Color("#E6337A"), "sticker \"pô độ\""],
	"decor.ve_xe_buyt": ["ticket", Vector3(-0.3, 2.08, 2.215), Color("#7FC8F8"), "vé xe buýt"],
	"toy.da_cau": ["da_cau", Vector3(-0.8, 1.23, 2.09), Color("#E74C3C"), "quả đá cầu của chú giữ ghế"],
	# Chợ mạng Chốt Đơn (DecorShop.ITEMS)
	"decor.poster_coc": ["poster_coc", Vector3(-2.98, 1.3, -0.62), Color("#6B2FA0"), "poster Cóc Vàng"],
	"decor.poster_hoc_that": ["poster_hoc", Vector3(-2.56, 1.3, 2.23), Color("#F4F1EA"), "poster \"Học thật, đậu thật\" bị gạch chéo"],
	"decor.lich_gieng": ["calendar", Vector3(1.33, 1.35, 2.23), Color("#C0392B"), "lịch tháng Giêng"],
	"decor.dong_ho_sai": ["wrong_clock", Vector3(1.95, 1.6, -2.23), Color("#2E6FA8"), "đồng hồ chạy sai giờ"],
	"decor.den_nhay": ["fairy", Vector3(0.0, 2.38, -2.2), Color("#2E7D4F"), "dây đèn nháy"],
	"decor.quat_may": ["fan", Vector3(-2.66, 0.0, -0.62), Color("#3FA7D6"), "quạt máy"],
	"decor.tham_xop": ["mat", Vector3(-0.1, 0.012, 0.05), Color("#F2C14E"), "thảm xốp ghép"],
	"decor.kim_tien": ["plant", Vector3(2.74, 0.0, 0.9), Color("#3E9B4F"), "cây kim tiền"],
	"decor.ban_xep": ["noodle_table", Vector3(-0.85, 0.0, 0.42), Color("#F08BB4"), "bàn xếp ăn mì"],
	"decor.ghe_luoi": ["beanbag", Vector3(-0.35, 0.0, -1.7), Color("#7E57C2"), "ghế lười"],
	"decor.tu_mi": ["noodle_shelf", Vector3(1.35, 0.0, 2.05), Color("#D9A566"), "tủ mì gói"],
	"decor.chan_mau_don": ["bedspread", Vector3(-2.215, 0.52, 0.42), Color("#C2203A"), "bộ chăn hoa mẫu đơn"],
	"decor.den_neon": ["neon", Vector3(2.26, 0.77, -2.08), Color("#FF4FA3"), "đèn ngủ neon hồng"],
	"decor.be_ca": ["fish_tank", Vector3(0.65, 0.77, -1.95), Color("#6EC6F0"), "bể cá vàng"],
	"decor.dan_loa": ["speakers", Vector3(-2.15, 0.0, -2.02), Color("#1E1E24"), "dàn loa"],
	"decor.ghe_gaming": ["gaming_chair", Vector3(1.25, 0.0, -1.02), Color("#D7263D"), "ghế gaming"],
}
const DA_CAU: String = "toy.da_cau"
const SPEAKER: String = "decor.dan_loa"
const CHAIR: String = "decor.ghe_gaming"
const FAN_S: float = 0.9               # one turn of the blades
const FAIRY: Array[Color] = [Color("#FF5B5B"), Color("#FFD23F"), Color("#4FD1FF"), Color("#7CFF6B")]

var ids: PackedStringArray = PackedStringArray()
var slots: Dictionary = {}           # id -> {"pos": Vector3 local, "name": String, "known": bool}
var mesh: MeshInstance3D = null
var builds: int = 0
var _mat: StandardMaterial3D = null
var _glow_mat: StandardMaterial3D = null
var _blink: Array[MeshInstance3D] = []
var _beat: int = 0
var _fan_tw: Tween = null


func setup() -> void:
	name = "RoomDecor"
	_mat = StandardMaterial3D.new()
	_mat.vertex_color_use_as_albedo = true
	_mat.roughness = 0.6
	_glow_mat = StandardMaterial3D.new()
	_glow_mat.vertex_color_use_as_albedo = true
	_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var b: Node = Progress.bus()
	if b != null and b.has_signal("changed") and not b.is_connected("changed", _on_changed):
		b.connect("changed", _on_changed)
	refresh()


func _on_changed(_a: Variant = null, _b: Variant = null, _c: Variant = null) -> void:
	if is_inside_tree():
		refresh.call_deferred()


## The display name of an id: KNOWN's, a class reward's (StoryClasses), else T_GENERIC.
static func display_name(id: String) -> String:
	if KNOWN.has(id) and String(KNOWN[id][3]) != "":
		return String(KNOWN[id][3])
	var rest: String = id.trim_prefix(PREFIX)
	var us: int = rest.rfind("_")
	if us > 0 and rest.substr(us + 1).is_valid_int():
		var nm: String = StoryClasses.reward_name(rest.substr(0, us), int(rest.substr(us + 1)))
		if nm != "":
			return nm
	return T_GENERIC


func count() -> int:
	return slots.size()


## The earned ones (the things bought on the "Chợ mạng" are no keepsakes).
func keepsakes() -> PackedStringArray:
	var out: PackedStringArray = []
	for id: String in ids:
		if DecorShop.item(id).is_empty():
			out.append(id)
	return out


## The shelf's [E] line.
func shelf_text() -> String:
	var kept: PackedStringArray = keepsakes()
	if kept.is_empty():
		return T_EMPTY
	var names: PackedStringArray = []
	for id: String in kept:
		if names.size() >= SHOW_NAMES:
			break
		names.append(String(slots[id]["name"]))
	var tail: String = ", ".join(names) + ("..." if kept.size() > SHOW_NAMES else "")
	return T_SHELF % [kept.size(), tail]


## Shots: the room with everything that has a place.
func show_all() -> void:
	show_ids(KNOWN.keys())


## HomeRoom's 4 Hz tick while the player is inside: the string lights swap every half second.
func tick() -> void:
	_beat += 1
	if _blink.size() == 2 and _beat % 2 == 0:
		var on: bool = _beat % 4 == 0
		_blink[0].visible = on
		_blink[1].visible = not on


## The room is shown or hidden: the fan turns only while somebody can see it.
func set_live(on: bool) -> void:
	if _fan_tw != null and _fan_tw.is_valid():
		if on:
			_fan_tw.play()
		else:
			_fan_tw.pause()


## Shots: shows these ids without touching Progress (the next refresh() goes back to the profile).
func show_ids(list: Array) -> void:
	ids = PackedStringArray(list)
	_rebuild()


## Rebuilds the slots when the earned ids changed.
func refresh() -> void:
	var now: PackedStringArray = Progress.unlocked(PREFIX)
	if Progress.has(DA_CAU):
		now.append(DA_CAU)
	if now == ids and mesh != null:
		return
	ids = now
	_rebuild()


func _rebuild() -> void:
	builds += 1
	for c: Node in get_children():
		c.queue_free()
		remove_child(c)
	slots.clear()
	mesh = null
	_blink.clear()
	if _fan_tw != null:
		_fan_tw.kill()
		_fan_tw = null
	var old_chair: Node3D = get_parent().get_node_or_null(^"DeskChair") as Node3D if get_parent() != null else null
	if old_chair != null:
		old_chair.visible = not ids.has(CHAIR)
	var b := MapBuilder.Batch.new()
	b.col_on = true
	var g: int = 0
	for id: String in ids:
		if KNOWN.has(id):
			var k: Array = KNOWN[id]
			_shape(b, String(k[0]), k[1], k[2])
			_extras(id, k[1], k[2])
			slots[id] = {"pos": k[1], "name": display_name(id), "known": true}
			continue
		var p: Vector3 = generic_pos(g)
		g += 1
		var col := Color.from_hsv(float(hash(id) % 360) / 360.0, 0.55, 0.85)
		RoomBuilder._box(b, p + Vector3(-0.09, 0.0, -0.09), p + Vector3(0.09, 0.18, 0.09), col)
		slots[id] = {"pos": p, "name": display_name(id), "known": false}
		var l := Label3D.new()
		l.name = "Label_" + id.trim_prefix(PREFIX)
		l.text = display_name(id)
		l.font_size = 24
		l.pixel_size = 0.0022
		l.modulate = Color("#2B2F3A")
		l.outline_size = 6
		l.outline_modulate = Color(1, 1, 1, 0.8)
		l.position = p + Vector3(0.0, 0.26, -0.12)
		l.rotation.y = PI
		l.visibility_range_end = 7.0
		add_child(l)
	if slots.is_empty():
		return
	var m := ArrayMesh.new()
	b.st.commit(m)
	mesh = MeshInstance3D.new()
	mesh.name = "DecorMesh"
	mesh.mesh = m
	mesh.material_override = _mat
	add_child(mesh)


## What a merged mesh cannot do: print, glow, blink, turn, stop the player.
func _extras(id: String, p: Vector3, col: Color) -> void:
	match id:
		"decor.poster_coc":
			_print("CÓC VÀNG", p + Vector3(0.02, 0.12, 0.0), PI * 0.5, 40, GOLD)
		"decor.poster_hoc_that":
			_print("HỌC THẬT\nĐẬU THẬT", p + Vector3(0.0, 0.34, -0.012), PI, 44, Color("#24446B"))
		"decor.lich_gieng":
			_print("THÁNG\nGIÊNG", p + Vector3(0.0, 0.17, -0.016), PI, 30, Color("#C0392B"))
		"decor.den_nhay":
			for half: int in 2:
				var fb := MapBuilder.Batch.new()
				fb.col_on = true
				for i: int in range(half, 18, 2):
					var at: Vector3 = p + fairy_at(i)
					RoomBuilder._box(fb, at - Vector3(0.02, 0.05, 0.02), at + Vector3(0.02, 0.0, 0.02), FAIRY[(i / 2 + half) % FAIRY.size()])
				_blink.append(_part("Fairy%d" % half, fb, _glow_mat))
			_blink[1].visible = false
		"decor.den_neon":   # a pink neon heart on a stand
			var nb := MapBuilder.Batch.new()
			nb.col_on = true
			for s: float in [-1.0, 1.0]:
				_bar(nb, p + Vector3(0.045 * s, 0.1, 0.0), Vector3(0.13, 0.018, 0.018), 0.85 * s, col.lightened(0.25))
				_bar(nb, p + Vector3(0.065 * s, 0.175, 0.0), Vector3(0.018, 0.06, 0.018), 0.0, col.lightened(0.25))
				_bar(nb, p + Vector3(0.033 * s, 0.195, 0.0), Vector3(0.07, 0.018, 0.018), -0.5 * s, col.lightened(0.25))
			_part("Neon", nb, _glow_mat)
			var l := OmniLight3D.new()
			l.name = "NeonLight"
			l.position = p + Vector3(0.0, 0.2, 0.25)
			l.light_color = col
			l.omni_range = 2.4
			l.light_energy = 0.9
			l.shadow_enabled = false
			add_child(l)
		"decor.quat_may":
			var blades := MapBuilder.Batch.new()
			blades.col_on = true
			for i2: int in 3:
				var a: float = TAU * float(i2) / 3.0
				_turned(blades, Transform3D(Basis(Vector3.RIGHT, a) * Basis(Vector3.UP, 0.45), Basis(Vector3.RIGHT, a) * Vector3(0.0, 0.085, 0.0)),
					Vector3(0.012, 0.13, 0.09), col.lightened(0.35))
			var bl: MeshInstance3D = _part("FanBlades", blades, _mat)
			bl.position = p + Vector3(0.1, 0.92, 0.0)
			_fan_tw = create_tween().set_loops()
			_fan_tw.tween_property(bl, "rotation:x", TAU, FAN_S).from(0.0)
			if get_parent() is Node3D and not (get_parent() as Node3D).visible:
				_fan_tw.pause()
		"decor.tu_mi":
			_solid(p + Vector3(0.0, 0.55, 0.0), Vector3(0.6, 1.1, 0.36))
		SPEAKER:
			for sx: float in [-0.6, 0.6]:
				_solid(p + Vector3(sx, 0.55, 0.0), Vector3(0.36, 1.1, 0.34))


## Bulb i of the string round the window's top (18 bulbs, hanging in three bows).
static func fairy_at(i: int) -> Vector3:
	var u: float = float(i) / 17.0
	return Vector3(lerpf(-1.3, 1.3, u), -0.1 * absf(sin(u * PI * 3.0)), 0.0)


func _part(n: String, b: MapBuilder.Batch, mat: Material) -> MeshInstance3D:
	var m := ArrayMesh.new()
	b.st.commit(m)
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _print(text: String, at: Vector3, yaw: float, size: int, col: Color) -> void:
	var l := Label3D.new()
	l.name = "Print"
	l.text = text
	l.font_size = size
	l.pixel_size = 0.0022
	l.modulate = col
	l.outline_size = 0
	l.double_sided = false
	l.position = at
	l.rotation.y = yaw
	l.visibility_range_end = 9.0
	add_child(l)


func _solid(at: Vector3, size: Vector3) -> void:
	var body: StaticBody3D = get_node_or_null(^"DecorBody") as StaticBody3D
	if body == null:
		body = StaticBody3D.new()
		body.name = "DecorBody"
		add_child(body)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.position = at
	body.add_child(cs)


## A box turned round z by `roll`, centred at `at`.
static func _bar(b: MapBuilder.Batch, at: Vector3, size: Vector3, roll: float, col: Color) -> void:
	_turned(b, Transform3D(Basis(Vector3.BACK, roll), at), size, col)


static func _turned(b: MapBuilder.Batch, xf: Transform3D, size: Vector3, col: Color) -> void:
	b.col = col
	BE6Builder.obox(b, xf, size)


## Generic slot i: the shelf's middle board, then its bottom board, then the floor in front of the shelf.
static func generic_pos(i: int) -> Vector3:
	var per: int = GENERIC_X.size()
	var row: int = i / per
	var x: float = GENERIC_X[i % per]
	var z: float = RoomBuilder.SIZE.z * 0.5 - 0.16
	if row < GENERIC_Y.size():
		return Vector3(x, GENERIC_Y[row], z)
	return Vector3(x, 0.0, z - 0.45 - 0.25 * float(row - GENERIC_Y.size()))


static func _shape(b: MapBuilder.Batch, kind: String, p: Vector3, col: Color) -> void:
	var bx: Callable = func(lo: Vector3, hi: Vector3, c: Color) -> void: RoomBuilder._box(b, p + lo, p + hi, c)
	match kind:
		"poster_left":   # on the left wall (x = -hx), facing +x
			bx.call(Vector3(0.0, 0.0, -0.3), Vector3(0.015, 0.8, 0.3), col)
			bx.call(Vector3(0.0, 0.32, -0.3), Vector3(0.02, 0.4, 0.3), Color("#1F1F1F"))   # the black belt band
		"bag":   # hangs from the ceiling: chain, bag
			bx.call(Vector3(-0.015, 0.95, -0.015), Vector3(0.015, RoomBuilder.SIZE.y - p.y, 0.015), Color("#A7ADB5"))
			bx.call(Vector3(-0.17, 0.0, -0.17), Vector3(0.17, 0.95, 0.17), col)
			bx.call(Vector3(-0.18, 0.8, -0.18), Vector3(0.18, 0.86, 0.18), Color("#1F1F1F"))
		"plate":
			bx.call(Vector3(-0.13, 0.0, -0.025), Vector3(0.13, 0.07, 0.025), col)
			bx.call(Vector3(-0.11, 0.015, 0.025), Vector3(0.11, 0.055, 0.03), Color("#F4F1EA"))
		"clocks":   # six alarm clocks in a row along x
			for i: int in 6:
				var x: float = float(i) * 0.1 - 0.25
				bx.call(Vector3(x - 0.035, 0.0, -0.03), Vector3(x + 0.035, 0.08, 0.03), col if i % 2 == 0 else Color("#3FB8AF"))
				bx.call(Vector3(x - 0.025, 0.015, -0.035), Vector3(x + 0.025, 0.065, -0.03), Color("#FFFFFF"))
		"keyboard":
			bx.call(Vector3(-0.21, 0.0, -0.065), Vector3(0.21, 0.03, 0.065), col)
			bx.call(Vector3(-0.2, 0.03, -0.06), Vector3(0.2, 0.034, -0.05), Color("#FF4FD8"))
			bx.call(Vector3(-0.2, 0.03, 0.05), Vector3(0.2, 0.034, 0.06), Color("#3FF2FF"))
		"monitor":
			bx.call(Vector3(-0.08, 0.0, -0.06), Vector3(0.08, 0.02, 0.06), col)
			bx.call(Vector3(-0.02, 0.02, -0.02), Vector3(0.02, 0.18, 0.02), col)
			bx.call(Vector3(-0.27, 0.18, -0.03), Vector3(0.27, 0.5, 0.0), col)
			bx.call(Vector3(-0.25, 0.2, 0.0), Vector3(0.25, 0.48, 0.005), Color("#FF8A3D"))
		"apron":   # on the wardrobe's front (x = hx - 0.62), facing -x
			bx.call(Vector3(-0.015, 0.0, -0.2), Vector3(0.0, 0.7, 0.2), col)
			bx.call(Vector3(-0.02, 0.25, -0.12), Vector3(-0.015, 0.4, 0.12), Color("#C0392B"))
		"mini_fridge":
			bx.call(Vector3(-0.2, 0.0, -0.2), Vector3(0.2, 0.5, 0.2), col)
			bx.call(Vector3(-0.17, 0.12, 0.2), Vector3(-0.14, 0.4, 0.22), Color("#A7ADB5"))
		"badge":   # on the right wall (x = hx), facing -x
			bx.call(Vector3(-0.01, 0.0, -0.06), Vector3(0.0, 0.16, 0.06), col)
			bx.call(Vector3(-0.012, 0.04, -0.045), Vector3(-0.01, 0.1, 0.045), Color("#FFFFFF"))
			bx.call(Vector3(-0.008, 0.16, -0.005), Vector3(-0.002, 0.45, 0.005), Color("#C0392B"))
		"camera":   # under the ceiling, in the window corner
			bx.call(Vector3(-0.1, -0.08, -0.06), Vector3(0.1, 0.0, 0.06), Color("#E8ECEF"))
			bx.call(Vector3(-0.06, -0.2, -0.06), Vector3(0.06, -0.08, 0.1), col)
			bx.call(Vector3(-0.015, -0.17, 0.1), Vector3(0.015, -0.14, 0.11), Color("#FF2A2A"))
		"frog":   # a gold frog on a dark plinth
			bx.call(Vector3(-0.1, 0.0, -0.08), Vector3(0.1, 0.05, 0.08), Color("#3A2E44"))
			bx.call(Vector3(-0.08, 0.05, -0.06), Vector3(0.08, 0.16, 0.06), col)
			bx.call(Vector3(-0.07, 0.16, -0.05), Vector3(0.07, 0.24, 0.03), col.lightened(0.1))
			for s: float in [-0.04, 0.04]:
				bx.call(Vector3(s - 0.015, 0.2, -0.065), Vector3(s + 0.015, 0.25, -0.045), Color("#1F1F1F"))
		"card":   # a gold card standing on a stand
			bx.call(Vector3(-0.08, 0.0, -0.04), Vector3(0.08, 0.03, 0.04), Color("#3A2E44"))
			bx.call(Vector3(-0.12, 0.03, -0.005), Vector3(0.12, 0.19, 0.005), col)
			bx.call(Vector3(-0.1, 0.06, -0.008), Vector3(-0.03, 0.15, -0.005), Color("#F4F1EA"))
		"sticker":   # on the wardrobe's front, facing -x
			bx.call(Vector3(-0.012, 0.0, -0.11), Vector3(-0.002, 0.1, 0.11), col)
			bx.call(Vector3(-0.014, 0.03, -0.08), Vector3(-0.012, 0.07, 0.08), Color("#FFFFFF"))
		"ticket":   # pinned on the card board (z = hz), facing -z
			bx.call(Vector3(-0.07, 0.0, -0.006), Vector3(0.07, 0.05, 0.0), col)
			bx.call(Vector3(-0.005, 0.04, -0.01), Vector3(0.005, 0.05, -0.006), Color("#C0392B"))
		"da_cau":   # a shuttlecock: rubber discs, three feathers
			bx.call(Vector3(-0.035, 0.0, -0.035), Vector3(0.035, 0.018, 0.035), Color("#24262C"))
			bx.call(Vector3(-0.03, 0.018, -0.03), Vector3(0.03, 0.03, 0.03), col)
			for i: int in 3:
				var a: float = TAU * float(i) / 3.0
				_turned(b, Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, 0.32), p + Basis(Vector3.UP, a) * Vector3(0.0, 0.11, 0.03)),
					Vector3(0.035, 0.16, 0.006), [Color("#F4F1EA"), Color("#F2C200"), Color("#F28CB1")][i])
		"poster_coc":   # on the left wall, facing +x: the gold frog on a heap of coins
			bx.call(Vector3(0.0, 0.0, -0.27), Vector3(0.012, 0.76, 0.27), col)
			bx.call(Vector3(0.012, 0.2, -0.2), Vector3(0.015, 0.27, 0.2), GOLD.darkened(0.25))
			bx.call(Vector3(0.012, 0.27, -0.13), Vector3(0.016, 0.42, 0.13), GOLD)
			bx.call(Vector3(0.012, 0.42, -0.1), Vector3(0.016, 0.52, 0.1), GOLD.lightened(0.15))
			for s2: float in [-0.065, 0.065]:
				bx.call(Vector3(0.012, 0.5, s2 - 0.03), Vector3(0.018, 0.57, s2 + 0.03), GOLD.lightened(0.15))
				bx.call(Vector3(0.018, 0.515, s2 - 0.013), Vector3(0.02, 0.55, s2 + 0.013), Color("#1F1F1F"))
			bx.call(Vector3(0.016, 0.45, -0.06), Vector3(0.018, 0.465, 0.06), Color("#7A4A12"))
		"poster_hoc":   # above the headboard (z = hz), facing -z: crossed out in red
			bx.call(Vector3(-0.38, 0.0, -0.01), Vector3(0.38, 0.62, 0.0), col)
			bx.call(Vector3(-0.38, 0.56, -0.012), Vector3(0.38, 0.62, -0.01), Color("#24446B"))
			for s3: float in [-1.0, 1.0]:
				_turned(b, Transform3D(Basis(Vector3.BACK, 0.62 * s3), p + Vector3(0.0, 0.3, -0.017)), Vector3(0.8, 0.04, 0.004), Color("#D7263D"))
		"calendar":   # facing -z: the red head, the thick block of days nobody tore off
			bx.call(Vector3(-0.17, 0.0, -0.008), Vector3(0.17, 0.5, 0.0), Color("#F4F1EA"))
			bx.call(Vector3(-0.17, 0.34, -0.012), Vector3(0.17, 0.5, -0.008), col)
			bx.call(Vector3(-0.12, 0.38, -0.014), Vector3(0.12, 0.46, -0.012), GOLD)
			bx.call(Vector3(-0.13, 0.04, -0.015), Vector3(0.13, 0.3, -0.008), Color("#FFFFFF"))
		"wrong_clock":   # over the desk, facing +z; the hands say ten to two at any time
			bx.call(Vector3(-0.17, 0.02, -0.02), Vector3(0.17, 0.32, 0.01), col)
			bx.call(Vector3(-0.15, 0.0, -0.02), Vector3(0.15, 0.34, 0.01), col)
			bx.call(Vector3(-0.13, 0.04, 0.01), Vector3(0.13, 0.3, 0.014), Color("#FDFBF5"))
			_turned(b, Transform3D(Basis(Vector3.BACK, 0.9), p + Vector3(-0.035, 0.2, 0.018)), Vector3(0.016, 0.085, 0.004), Color("#1F1F1F"))
			_turned(b, Transform3D(Basis(Vector3.BACK, -1.05), p + Vector3(0.045, 0.197, 0.018)), Vector3(0.012, 0.11, 0.004), Color("#1F1F1F"))
			for q: Vector2 in [Vector2(0.0, 0.285), Vector2(0.0, 0.055), Vector2(-0.115, 0.17), Vector2(0.115, 0.17)]:
				bx.call(Vector3(q.x - 0.008, q.y - 0.008, 0.014), Vector3(q.x + 0.008, q.y + 0.008, 0.017), Color("#D7263D"))
		"fairy":   # the green cord (the bulbs blink: _extras)
			for i3: int in 17:
				var a0: Vector3 = fairy_at(i3)
				var a1: Vector3 = fairy_at(i3 + 1)
				var d: Vector3 = a1 - a0
				_turned(b, Transform3D(Basis(Vector3.BACK, atan2(d.y, d.x)), p + (a0 + a1) * 0.5), Vector3(d.length() + 0.005, 0.01, 0.01), col)
		"fan":   # a standing fan facing +x (the blades turn: _extras)
			bx.call(Vector3(-0.17, 0.0, -0.17), Vector3(0.17, 0.04, 0.17), col)
			bx.call(Vector3(-0.018, 0.04, -0.018), Vector3(0.018, 0.86, 0.018), Color("#E8ECEF"))
			bx.call(Vector3(-0.09, 0.85, -0.06), Vector3(0.06, 0.99, 0.06), col)
			for i4: int in 8:                    # the guard: a ring of bars
				var a4: float = TAU * (float(i4) + 0.5) / 8.0
				_turned(b, Transform3D(Basis(Vector3.RIGHT, a4), p + Vector3(0.1, 0.92, 0.0) + Basis(Vector3.RIGHT, a4) * Vector3(0.0, 0.2, 0.0)),
					Vector3(0.09, 0.012, 0.17), Color("#E8ECEF"))
			bx.call(Vector3(0.08, 0.9, -0.02), Vector3(0.12, 0.94, 0.02), Color("#E8ECEF"))
		"mat":   # twelve foam tiles over the rug
			var tiles: Array[Color] = [col, Color("#5B8DEF"), Color("#E4572E"), Color("#3FB8AF")]
			for i5: int in 12:
				var lo := Vector3(-0.9 + 0.45 * float(i5 % 4), 0.0, -0.675 + 0.45 * float(i5 / 4))
				bx.call(lo + Vector3(0.004, 0.0, 0.004), lo + Vector3(0.446, 0.016, 0.446), tiles[(i5 + i5 / 4) % 4])
		"plant":   # a money tree: a white pot, six arching stems with paired leaves
			bx.call(Vector3(-0.14, 0.0, -0.14), Vector3(0.14, 0.24, 0.14), Color("#F4F1EA"))
			bx.call(Vector3(-0.12, 0.24, -0.12), Vector3(0.12, 0.25, 0.12), Color("#5A3B22"))
			for i6: int in 6:
				var yaw := Basis(Vector3.UP, TAU * float(i6) / 6.0)
				var stem: Basis = yaw * Basis(Vector3.RIGHT, 0.32)
				_turned(b, Transform3D(stem, p + Vector3(0.0, 0.25, 0.0) + stem * Vector3(0.0, 0.24, 0.0)), Vector3(0.018, 0.48, 0.018), col.darkened(0.2))
				for j: int in 4:
					for s4: float in [-1.0, 1.0]:
						_turned(b, Transform3D(stem * Basis(Vector3.BACK, 0.7 * s4), p + Vector3(0.0, 0.25, 0.0) + stem * Vector3(-0.045 * s4, 0.16 + 0.1 * float(j), 0.0)),
							Vector3(0.05, 0.085, 0.01), col.lightened(0.06 * float(j)))
		"noodle_table":   # a low folding table with a bowl of noodles and chopsticks
			bx.call(Vector3(-0.3, 0.26, -0.21), Vector3(0.3, 0.29, 0.21), col)
			for q2: Vector2 in [Vector2(-0.25, -0.17), Vector2(0.25, -0.17), Vector2(-0.25, 0.17), Vector2(0.25, 0.17)]:
				bx.call(Vector3(q2.x - 0.012, 0.0, q2.y - 0.012), Vector3(q2.x + 0.012, 0.26, q2.y + 0.012), Color("#A7ADB5"))
			bx.call(Vector3(-0.07, 0.29, -0.07), Vector3(0.07, 0.35, 0.07), Color("#F4F1EA"))
			bx.call(Vector3(-0.09, 0.35, -0.09), Vector3(0.09, 0.375, 0.09), Color("#C0392B"))
			bx.call(Vector3(-0.075, 0.375, -0.075), Vector3(0.075, 0.383, 0.075), Color("#F2C14E"))
			bx.call(Vector3(0.0, 0.383, -0.03), Vector3(0.045, 0.39, 0.02), Color("#FFFFFF"))
			bx.call(Vector3(0.14, 0.29, -0.12), Vector3(0.15, 0.3, 0.12), Color("#9C6B45"))
			bx.call(Vector3(0.165, 0.29, -0.12), Vector3(0.175, 0.3, 0.12), Color("#9C6B45"))
		"beanbag":
			bx.call(Vector3(-0.42, 0.0, -0.38), Vector3(0.42, 0.22, 0.4), col)
			bx.call(Vector3(-0.36, 0.22, -0.36), Vector3(0.36, 0.34, 0.2), col.lightened(0.05))
			_turned(b, Transform3D(Basis(Vector3.RIGHT, -0.3), p + Vector3(0.0, 0.42, -0.24)), Vector3(0.66, 0.42, 0.2), col.lightened(0.1))
			_turned(b, Transform3D(Basis(Vector3.RIGHT, -0.3), p + Vector3(0.0, 0.62, -0.3)), Vector3(0.42, 0.12, 0.14), col.lightened(0.14))
		"noodle_shelf":   # against the back wall, open toward -z: four boards of instant noodles
			bx.call(Vector3(-0.3, 0.0, -0.17), Vector3(-0.27, 1.1, 0.17), col)
			bx.call(Vector3(0.27, 0.0, -0.17), Vector3(0.3, 1.1, 0.17), col)
			bx.call(Vector3(-0.27, 0.0, 0.15), Vector3(0.27, 1.1, 0.17), col.darkened(0.2))
			var packs: Array[Color] = [Color("#D7263D"), Color("#F2A33A"), Color("#3E9B4F"), Color("#F08BB4"), Color("#2E6FA8")]
			for k: int in 5:
				var y: float = 0.04 + 0.265 * float(k)
				bx.call(Vector3(-0.27, y - 0.025, -0.17), Vector3(0.27, y, 0.15), col)
				if k == 4:
					continue
				for i7: int in 5:
					var x7: float = -0.255 + 0.104 * float(i7)
					bx.call(Vector3(x7, y, -0.13), Vector3(x7 + 0.09, y + 0.16 + 0.02 * float((i7 + k) % 2), 0.06), packs[(i7 + k) % 5])
					bx.call(Vector3(x7 + 0.02, y + 0.05, -0.133), Vector3(x7 + 0.07, y + 0.1, -0.13), Color("#FFF4D6"))
		"bedspread":   # over the bed's foot and both sides, red with big peonies
			bx.call(Vector3(-0.72, 0.0, -0.63), Vector3(0.72, 0.03, 0.72), col)
			bx.call(Vector3(0.7, -0.34, -0.63), Vector3(0.735, 0.03, 0.72), col.darkened(0.08))
			bx.call(Vector3(-0.72, -0.34, -0.65), Vector3(0.735, 0.03, -0.615), col.darkened(0.08))
			bx.call(Vector3(-0.72, 0.028, 0.62), Vector3(0.72, 0.045, 0.72), Color("#F2C14E"))
			for q3: Vector2 in [Vector2(-0.42, -0.35), Vector2(0.38, -0.3), Vector2(0.0, 0.05), Vector2(-0.45, 0.35), Vector2(0.42, 0.38)]:
				for t: int in 3:                   # petals: three squares turned over each other, then the heart
					_turned(b, Transform3D(Basis(Vector3.UP, 0.52 * float(t)), p + Vector3(q3.x, 0.032 + 0.002 * float(t), q3.y)),
						Vector3(0.26 - 0.04 * float(t), 0.004, 0.26 - 0.04 * float(t)), Color("#F7A8C0").lightened(0.12 * float(t)))
				bx.call(Vector3(q3.x - 0.035, 0.038, q3.y - 0.035), Vector3(q3.x + 0.035, 0.042, q3.y + 0.035), Color("#F2C14E"))
				bx.call(Vector3(q3.x + 0.13, 0.03, q3.y - 0.03), Vector3(q3.x + 0.21, 0.034, q3.y + 0.04), Color("#2F8F4E"))
		"neon":   # the stand (the tube glows: _extras)
			bx.call(Vector3(-0.09, 0.0, -0.04), Vector3(0.09, 0.02, 0.04), Color("#24262C"))
			bx.call(Vector3(-0.006, 0.02, -0.006), Vector3(0.006, 0.07, 0.006), Color("#A7ADB5"))
		"fish_tank":   # water, gravel, a weed and three goldfish against the lit back
			bx.call(Vector3(-0.13, 0.0, -0.1), Vector3(0.13, 0.03, 0.1), Color("#24262C"))
			bx.call(Vector3(-0.125, 0.03, -0.095), Vector3(0.125, 0.05, 0.095), Color("#D9C08A"))
			bx.call(Vector3(-0.125, 0.05, -0.095), Vector3(0.125, 0.23, -0.02), col)
			bx.call(Vector3(-0.13, 0.23, -0.1), Vector3(0.13, 0.25, 0.1), Color("#24262C"))
			for q4: Vector2 in [Vector2(-0.127, 0.093), Vector2(0.127, 0.093)]:
				bx.call(Vector3(q4.x - 0.004, 0.03, q4.y - 0.004), Vector3(q4.x + 0.004, 0.23, q4.y + 0.004), Color("#24262C"))
			bx.call(Vector3(-0.1, 0.05, 0.0), Vector3(-0.085, 0.17, 0.012), Color("#3E9B4F"))
			bx.call(Vector3(-0.075, 0.05, 0.02), Vector3(-0.062, 0.14, 0.032), Color("#59B867"))
			for f: Vector3 in [Vector3(-0.02, 0.16, 0.02), Vector3(0.06, 0.1, 0.04), Vector3(0.02, 0.075, 0.0)]:
				bx.call(f - Vector3(0.022, 0.011, 0.008), f + Vector3(0.022, 0.011, 0.008), Color("#FF8A1F"))
				bx.call(f + Vector3(0.022, -0.013, -0.003), f + Vector3(0.036, 0.013, 0.003), Color("#FFC04D"))
		"speakers":   # two towers with an amplifier between them, facing +z
			for sx2: float in [-0.6, 0.6]:
				bx.call(Vector3(sx2 - 0.18, 0.0, -0.17), Vector3(sx2 + 0.18, 1.1, 0.17), col)
				for c5: Array in [[0.3, 0.13], [0.62, 0.13], [0.9, 0.07]]:
					var r5: float = c5[1]
					bx.call(Vector3(sx2 - r5, float(c5[0]) - r5, 0.17), Vector3(sx2 + r5, float(c5[0]) + r5, 0.18), Color("#5A5F6B"))
					bx.call(Vector3(sx2 - r5 * 0.6, float(c5[0]) - r5 * 0.6, 0.18), Vector3(sx2 + r5 * 0.6, float(c5[0]) + r5 * 0.6, 0.186), Color("#101014"))
			bx.call(Vector3(-0.24, 0.0, -0.15), Vector3(0.24, 0.16, 0.15), Color("#C9CED6"))
			bx.call(Vector3(-0.2, 0.05, 0.15), Vector3(0.04, 0.12, 0.155), Color("#3FF2FF"))
			bx.call(Vector3(0.1, 0.05, 0.15), Vector3(0.17, 0.12, 0.17), Color("#24262C"))
		"gaming_chair":   # facing the desk (-z)
			for i8: int in 5:
				_turned(b, Transform3D(Basis(Vector3.UP, TAU * float(i8) / 5.0), p + Basis(Vector3.UP, TAU * float(i8) / 5.0) * Vector3(0.0, 0.05, 0.14)),
					Vector3(0.045, 0.04, 0.28), Color("#24262C"))
			bx.call(Vector3(-0.03, 0.05, -0.03), Vector3(0.03, 0.42, 0.03), Color("#A7ADB5"))
			bx.call(Vector3(-0.27, 0.42, -0.26), Vector3(0.27, 0.52, 0.24), Color("#1E1E24"))
			bx.call(Vector3(-0.27, 0.5, -0.26), Vector3(-0.18, 0.56, 0.24), col)
			bx.call(Vector3(0.18, 0.5, -0.26), Vector3(0.27, 0.56, 0.24), col)
			_turned(b, Transform3D(Basis(Vector3.RIGHT, 0.12), p + Vector3(0.0, 0.92, 0.27)), Vector3(0.44, 0.82, 0.1), Color("#1E1E24"))
			for s6: float in [-1.0, 1.0]:
				_turned(b, Transform3D(Basis(Vector3.RIGHT, 0.12), p + Vector3(0.2 * s6, 0.9, 0.265)), Vector3(0.08, 0.7, 0.13), col)
				bx.call(Vector3(0.3 * s6 - 0.03, 0.66, -0.16), Vector3(0.3 * s6 + 0.03, 0.7, 0.14), Color("#24262C"))
				bx.call(Vector3(0.3 * s6 - 0.015, 0.46, -0.03), Vector3(0.3 * s6 + 0.015, 0.66, 0.03), Color("#24262C"))
			_turned(b, Transform3D(Basis(Vector3.RIGHT, 0.12), p + Vector3(0.0, 1.2, 0.21)), Vector3(0.26, 0.12, 0.06), col)
		_:
			bx.call(Vector3(-0.09, 0.0, -0.09), Vector3(0.09, 0.18, 0.09), col)
