# File: res://scripts/home/RoomDecor.gd
# The keepsakes of Phòng 0611 (Wave 10 stream home, spec 13.2): one slot per earned "decor.*" id of
# Progress.unlocked("decor."), built into the room (a child of RoomBuilder's root, in the room's local frame).
#   - Known ids have their own place and shape (KNOWN): the class rewards decor.<class>_2 / _4 (StoryClasses.REWARDS:
#     the Đai vàng poster, the punch bag, the class monitor's name plate, six alarm clocks, the mechanical keyboard, the
#     second monitor, the canteen apron, a mini fridge, the proctor's badge, the fake ceiling camera), decor.coc_vang (the
#     Cóc Vàng statue), decor.the_sinh_vien_vang (the golden card, 30 cards), world2's decor.po_do (the "pô độ" sticker)
#     and decor.ve_xe_buyt (the bus ticket on the card board).
#   - Any other id gets a generic slot on the shelf's two lower boards (GENERIC_X across, then the next board, then the
#     floor in front of the shelf) with its label (Label3D "Kỷ vật": the raw id has no diacritics, so it never shows).
#   - refresh() rebuilds only when the set of ids changed (Progress "changed", and HomeRoom on every entry).
#   - One merged mesh for every slot, plus a Label3D per generic slot.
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
}

var ids: PackedStringArray = PackedStringArray()
var slots: Dictionary = {}           # id -> {"pos": Vector3 local, "name": String, "known": bool}
var mesh: MeshInstance3D = null
var builds: int = 0
var _mat: StandardMaterial3D = null


func setup() -> void:
	name = "RoomDecor"
	_mat = StandardMaterial3D.new()
	_mat.vertex_color_use_as_albedo = true
	_mat.roughness = 0.6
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


## The shelf's [E] line.
func shelf_text() -> String:
	if slots.is_empty():
		return T_EMPTY
	var names: PackedStringArray = []
	for id: String in ids:
		if names.size() >= SHOW_NAMES:
			break
		names.append(String(slots[id]["name"]))
	var tail: String = ", ".join(names) + ("..." if ids.size() > SHOW_NAMES else "")
	return T_SHELF % [ids.size(), tail]


## Shots: shows these ids without touching Progress (the next refresh() goes back to the profile).
func show_ids(list: Array) -> void:
	ids = PackedStringArray(list)
	_rebuild()


## Rebuilds the slots when the earned ids changed.
func refresh() -> void:
	var now: PackedStringArray = Progress.unlocked(PREFIX)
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
	var b := MapBuilder.Batch.new()
	b.col_on = true
	var g: int = 0
	for id: String in ids:
		if KNOWN.has(id):
			var k: Array = KNOWN[id]
			_shape(b, String(k[0]), k[1], k[2])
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
		_:
			bx.call(Vector3(-0.09, 0.0, -0.09), Vector3(0.09, 0.18, 0.09), col)
