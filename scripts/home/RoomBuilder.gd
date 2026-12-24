# File: res://scripts/home/RoomBuilder.gd
# Phòng 0611 (Wave 10 stream home, spec 2026-11-17-waves-8-9-master-design.md section 13.2): the room inside the BE6
# tower shell at BE6Site.room_origin() (sixth floor, 19.2 m up). Not a scene: BE6Home fades and teleports the player in.
# build(parent) makes a closed box SIZE (6 x 4.5 x 2.8 m: floor, ceiling and four walls with colliders, so the door is
# the only way out) in the site basis (local x = BE6Site.right(), local -z = BE6Site.fwd(): the window wall looks out
# over the forecourt). The tower's walls are one-sided, so the window shows the real city through them.
# Fixtures, each its own small mesh (the Interact gold rim lights one fixture, not the room): the bed, the wardrobe, the
# desk with the laptop ("Làm đồ án"), the tablet ("Chợ mạng", w11-shops2) and the folder ("Hồ sơ"), the shelf (the lost-card board), the mini fridge, the
# window and the door ("Xuống sảnh"). FIXTURES holds their local positions (the [E] point of each, on the floor).
# Returns {"root", "fixtures" (name -> Node3D), "arrive" (Transform3D: just inside the door, facing the window),
#          "box" (AABB in local space, for "is the player in the room"), "cards" (the Label3D of the card board)}.
# About 120 small meshes merged into the shell mesh plus one mesh per fixture; one OmniLight3D (no shadow).
# No autoload identifiers (compiled before the autoloads in tests).
class_name RoomBuilder
extends RefCounted

const SIZE := Vector3(6.0, 2.8, 4.5)
const WALL_T: float = 0.15
const WINDOW := Rect2(-1.2, 0.9, 2.4, 1.4)   # x, y (sill), width, height on the window wall (local -z)
const DOOR_X: float = 2.2
const DOOR_W: float = 0.9
const DOOR_H: float = 2.1
## Each fixture's [E] point (local, on the floor) and the radius of its Interact entry.
const FIXTURES: Dictionary = {
	"bed": Vector3(-2.2, 0.0, 0.8),
	"wardrobe": Vector3(2.35, 0.0, 0.0),
	"laptop": Vector3(1.0, 0.0, -1.55),
	"market": Vector3(1.48, 0.0, -1.55),
	"folder": Vector3(1.95, 0.0, -1.55),
	"shelf": Vector3(-0.8, 0.0, 1.9),
	"fridge": Vector3(0.7, 0.0, 1.85),
	"door": Vector3(DOOR_X, 0.0, 1.95),
}
const FIXTURE_R: float = 1.3
const ARRIVE := Vector3(DOOR_X, 0.0, 1.35)

const WALL_COL := Color("#F1E6D6")
const FLOOR_COL := Color("#B98A5E")
const CEIL_COL := Color("#FBF8F2")
const SKIRT_COL := Color("#8A6A4C")
const WOOD := Color("#9C6B45")
const WOOD_DARK := Color("#6E4A30")
const SHEET := Color("#DDE7F2")
const PILLOW := Color("#FFFFFF")
const BLANKET := Color("#5B7DB1")
const STEEL := Color("#A7ADB5")
const DARK := Color("#24262C")
const FRIDGE_COL := Color("#E8ECEF")
const RUG_COL := Color("#C9577A")
const DOOR_COL := Color("#7A5134")
const SCREEN := Color("#3FF2FF")


static func origin_xf() -> Transform3D:
	return Transform3D(BE6Site.spawn().basis, BE6Site.room_origin())


static func build(parent: Node3D) -> Dictionary:
	var xf: Transform3D = origin_xf()
	var root := Node3D.new()
	root.name = "Room0611"
	parent.add_child(root)
	root.global_transform = xf
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.85
	var shell := MapBuilder.Batch.new()
	shell.col_on = true
	_shell(shell)
	_furniture(shell)
	root.add_child(_mesh("RoomShell", shell, mat))
	var chair := MapBuilder.Batch.new()   # its own mesh: the bought gaming chair takes its place (RoomDecor)
	chair.col_on = true
	_desk_chair(chair)
	root.add_child(_mesh("DeskChair", chair, mat))
	_colliders(root)
	var fixtures: Dictionary = {}
	for name: String in FIXTURES.keys():
		var b := MapBuilder.Batch.new()
		b.col_on = true
		_fixture_mesh(name, b)
		var mi: MeshInstance3D = _mesh("Fixture_" + name, b, mat)
		root.add_child(mi)
		fixtures[name] = mi
	var win: Node3D = _window(root)
	fixtures["window"] = win
	var cards := Label3D.new()
	cards.name = "CardBoard"
	cards.text = ""
	cards.font_size = 40
	cards.pixel_size = 0.0032
	cards.modulate = Color("#2B2F3A")
	cards.outline_size = 0
	cards.position = Vector3(-0.8, 2.36, SIZE.z * 0.5 - 0.04)
	cards.rotation.y = PI
	cards.double_sided = false
	root.add_child(cards)
	var lamp := OmniLight3D.new()
	lamp.name = "RoomLamp"
	lamp.position = Vector3(0.0, SIZE.y - 0.35, 0.0)
	lamp.omni_range = 6.5
	lamp.light_energy = 1.3
	lamp.light_color = Color(1.0, 0.92, 0.8)
	lamp.shadow_enabled = false
	root.add_child(lamp)
	return {"root": root, "fixtures": fixtures, "arrive": Transform3D(xf.basis, xf * ARRIVE), "box": room_box(),
		"cards": cards}


static func _fixture_mesh(name: String, b: MapBuilder.Batch) -> void:
	match name:
		"bed": _fx_bed(b)
		"wardrobe": _fx_wardrobe(b)
		"laptop": _fx_laptop(b)
		"folder": _fx_folder(b)
		"market": _fx_market(b)
		"shelf": _fx_shelf(b)
		"fridge": _fx_fridge(b)
		"door": _fx_door(b)


## The room's inside in local space (floor at y 0).
static func room_box() -> AABB:
	return AABB(Vector3(-SIZE.x * 0.5, 0.0, -SIZE.z * 0.5), SIZE)


## A fixture's [E] point in world space (on the floor).
static func fixture_point(name: String) -> Vector3:
	return origin_xf() * (FIXTURES.get(name, Vector3.ZERO) as Vector3)


static func _mesh(n: String, b: MapBuilder.Batch, mat: Material) -> MeshInstance3D:
	var m := ArrayMesh.new()
	b.st.commit(m)
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = m
	mi.material_override = mat
	return mi


## A box from local min corner lo to max corner hi.
static func _box(b: MapBuilder.Batch, lo: Vector3, hi: Vector3, col: Color) -> void:
	b.col = col
	BE6Builder.obox(b, Transform3D(Basis.IDENTITY, (lo + hi) * 0.5), hi - lo)


static func _shell(b: MapBuilder.Batch) -> void:
	var hx: float = SIZE.x * 0.5
	var hz: float = SIZE.z * 0.5
	var t: float = WALL_T
	_box(b, Vector3(-hx - t, -0.2, -hz - t), Vector3(hx + t, 0.0, hz + t), FLOOR_COL)
	_box(b, Vector3(-hx - t, SIZE.y, -hz - t), Vector3(hx + t, SIZE.y + 0.2, hz + t), CEIL_COL)
	# floor boards: darker lines
	for k: int in range(1, 12):
		var x: float = -hx + float(k) * SIZE.x / 12.0
		_box(b, Vector3(x - 0.01, 0.0, -hz), Vector3(x + 0.01, 0.004, hz), FLOOR_COL.darkened(0.18))
	# side walls and the back wall (with the door)
	_box(b, Vector3(-hx - t, 0.0, -hz - t), Vector3(-hx, SIZE.y, hz + t), WALL_COL)
	_box(b, Vector3(hx, 0.0, -hz - t), Vector3(hx + t, SIZE.y, hz + t), WALL_COL)
	_box(b, Vector3(-hx, 0.0, hz), Vector3(hx, SIZE.y, hz + t), WALL_COL)
	# the window wall, round the opening
	var w0: float = WINDOW.position.x
	var w1: float = WINDOW.position.x + WINDOW.size.x
	var y0: float = WINDOW.position.y
	var y1: float = WINDOW.position.y + WINDOW.size.y
	_box(b, Vector3(-hx, 0.0, -hz - t), Vector3(w0, SIZE.y, -hz), WALL_COL)
	_box(b, Vector3(w1, 0.0, -hz - t), Vector3(hx, SIZE.y, -hz), WALL_COL)
	_box(b, Vector3(w0, 0.0, -hz - t), Vector3(w1, y0, -hz), WALL_COL)
	_box(b, Vector3(w0, y1, -hz - t), Vector3(w1, SIZE.y, -hz), WALL_COL)
	# skirting
	_box(b, Vector3(-hx, 0.0, hz - 0.03), Vector3(hx, 0.1, hz), SKIRT_COL)
	_box(b, Vector3(-hx, 0.0, -hz), Vector3(-hx + 0.03, 0.1, hz), SKIRT_COL)
	_box(b, Vector3(hx - 0.03, 0.0, -hz), Vector3(hx, 0.1, hz), SKIRT_COL)
	# the ceiling light panel
	_box(b, Vector3(-0.5, SIZE.y - 0.04, -0.3), Vector3(0.5, SIZE.y, 0.3), Color("#FFF7E0"))


## The fixed furniture that has no [E]: the rug, the wall clock; the shelf's frame boards are fixtures (below).
static func _furniture(b: MapBuilder.Batch) -> void:
	_box(b, Vector3(-1.1, 0.0, -0.7), Vector3(0.9, 0.012, 0.8), RUG_COL)
	# a wall clock and a small poster frame on the right wall
	_box(b, Vector3(SIZE.x * 0.5 - 0.03, 1.9, -1.3), Vector3(SIZE.x * 0.5, 2.2, -1.0), DARK)


static func _desk_chair(b: MapBuilder.Batch) -> void:
	_box(b, Vector3(1.0, 0.42, -1.25), Vector3(1.5, 0.48, -0.8), DARK)
	_box(b, Vector3(1.0, 0.48, -0.85), Vector3(1.5, 1.0, -0.8), DARK)
	_box(b, Vector3(1.22, 0.0, -1.05), Vector3(1.28, 0.42, -0.99), STEEL)


## The tablet with the shopping page open, and the last parcel under the desk.
static func _fx_market(b: MapBuilder.Batch) -> void:
	_box(b, Vector3(1.27, 0.77, -2.0), Vector3(1.41, 0.78, -1.92), STEEL)
	_box(b, Vector3(1.255, 0.78, -1.98), Vector3(1.425, 1.02, -1.965), DARK)
	_box(b, Vector3(1.265, 0.79, -1.965), Vector3(1.415, 1.01, -1.96), Color("#FF7A2F"))
	for i: int in 4:
		var x: float = 1.275 + 0.07 * float(i % 2)
		var y: float = 0.81 + 0.075 * float(i / 2)
		_box(b, Vector3(x, y, -1.96), Vector3(x + 0.055, y + 0.06, -1.957), Color("#FFF4E6"))
	_box(b, Vector3(1.9, 0.0, -2.1), Vector3(2.25, 0.26, -1.78), Color("#C79A63"))
	_box(b, Vector3(2.04, 0.0, -2.102), Vector3(2.11, 0.262, -1.778), Color("#E8D9B8"))


static func _fx_bed(b: MapBuilder.Batch) -> void:
	var lo := Vector3(-SIZE.x * 0.5 + 0.05, 0.0, -0.2)
	_box(b, lo, Vector3(-1.5, 0.3, 1.9), WOOD)
	_box(b, Vector3(lo.x + 0.03, 0.3, -0.17), Vector3(-1.53, 0.48, 1.87), SHEET)
	_box(b, Vector3(lo.x + 0.03, 0.48, -0.17), Vector3(-1.53, 0.52, 1.1), BLANKET)
	_box(b, Vector3(lo.x + 0.15, 0.48, 1.4), Vector3(-1.65, 0.62, 1.8), PILLOW)
	_box(b, Vector3(lo.x, 0.0, 1.9), Vector3(-1.5, 0.9, 2.0), WOOD_DARK)   # headboard


static func _fx_wardrobe(b: MapBuilder.Batch) -> void:
	var hx: float = SIZE.x * 0.5
	_box(b, Vector3(hx - 0.6, 0.0, -0.6), Vector3(hx, 2.1, 0.6), WOOD)
	_box(b, Vector3(hx - 0.62, 0.05, -0.58), Vector3(hx - 0.6, 2.05, -0.01), WOOD.lightened(0.08))
	_box(b, Vector3(hx - 0.62, 0.05, 0.01), Vector3(hx - 0.6, 2.05, 0.58), WOOD.lightened(0.08))
	_box(b, Vector3(hx - 0.66, 1.0, -0.12), Vector3(hx - 0.62, 1.2, -0.08), STEEL)
	_box(b, Vector3(hx - 0.66, 1.0, 0.08), Vector3(hx - 0.62, 1.2, 0.12), STEEL)


static func _fx_laptop(b: MapBuilder.Batch) -> void:
	# the desk under the window's right half, then the laptop
	var hz: float = SIZE.z * 0.5
	_box(b, Vector3(0.5, 0.72, -hz), Vector3(2.4, 0.77, -hz + 0.65), WOOD)
	for p: Vector2 in [Vector2(0.55, -hz + 0.05), Vector2(2.3, -hz + 0.05), Vector2(0.55, -hz + 0.55), Vector2(2.3, -hz + 0.55)]:
		_box(b, Vector3(p.x, 0.0, p.y), Vector3(p.x + 0.05, 0.72, p.y + 0.05), WOOD_DARK)
	_box(b, Vector3(0.8, 0.77, -hz + 0.25), Vector3(1.2, 0.79, -hz + 0.5), DARK)
	_box(b, Vector3(0.8, 0.79, -hz + 0.22), Vector3(1.2, 1.05, -hz + 0.24), DARK)
	_box(b, Vector3(0.83, 0.81, -hz + 0.245), Vector3(1.17, 1.03, -hz + 0.25), SCREEN)


static func _fx_folder(b: MapBuilder.Batch) -> void:
	var hz: float = SIZE.z * 0.5
	_box(b, Vector3(1.8, 0.77, -hz + 0.2), Vector3(2.1, 0.8, -hz + 0.45), Color("#E0B23A"))
	_box(b, Vector3(1.82, 0.8, -hz + 0.22), Vector3(2.08, 0.81, -hz + 0.43), Color("#F4F1EA"))


static func _fx_shelf(b: MapBuilder.Batch) -> void:
	var hz: float = SIZE.z * 0.5
	_box(b, Vector3(-1.7, 0.0, hz - 0.32), Vector3(-1.66, 1.8, hz), WOOD_DARK)
	_box(b, Vector3(0.06, 0.0, hz - 0.32), Vector3(0.1, 1.8, hz), WOOD_DARK)
	for k: int in 4:
		var y: float = 0.1 + float(k) * 0.55
		_box(b, Vector3(-1.66, y, hz - 0.32), Vector3(0.06, y + 0.03, hz), WOOD)
	# the lost-card board above the shelf (its count is a Label3D)
	_box(b, Vector3(-1.5, 2.02, hz - 0.03), Vector3(-0.1, 2.5, hz), Color("#C9A46A"))


static func _fx_fridge(b: MapBuilder.Batch) -> void:
	var hz: float = SIZE.z * 0.5
	_box(b, Vector3(0.4, 0.0, hz - 0.55), Vector3(1.0, 0.85, hz - 0.02), FRIDGE_COL)
	_box(b, Vector3(0.42, 0.05, hz - 0.57), Vector3(0.98, 0.83, hz - 0.55), FRIDGE_COL.darkened(0.05))
	_box(b, Vector3(0.9, 0.35, hz - 0.6), Vector3(0.93, 0.7, hz - 0.57), STEEL)


static func _fx_door(b: MapBuilder.Batch) -> void:
	var hz: float = SIZE.z * 0.5
	_box(b, Vector3(DOOR_X - DOOR_W * 0.5 - 0.06, 0.0, hz - 0.03), Vector3(DOOR_X + DOOR_W * 0.5 + 0.06, DOOR_H + 0.06, hz), Color("#F4F1EA"))
	_box(b, Vector3(DOOR_X - DOOR_W * 0.5, 0.0, hz - 0.05), Vector3(DOOR_X + DOOR_W * 0.5, DOOR_H, hz - 0.03), DOOR_COL)
	_box(b, Vector3(DOOR_X - DOOR_W * 0.5 + 0.08, 0.95, hz - 0.1), Vector3(DOOR_X - DOOR_W * 0.5 + 0.2, 1.0, hz - 0.05), STEEL)
	_box(b, Vector3(DOOR_X - 0.12, 1.55, hz - 0.06), Vector3(DOOR_X + 0.12, 1.65, hz - 0.05), Color("#E0B23A"))   # 0611 plate


## The window: a light frame and a faint glass pane (the city shows through the one-sided tower walls).
static func _window(root: Node3D) -> Node3D:
	var hz: float = SIZE.z * 0.5
	var b := MapBuilder.Batch.new()
	b.col_on = true
	var w0: float = WINDOW.position.x
	var w1: float = WINDOW.position.x + WINDOW.size.x
	var y0: float = WINDOW.position.y
	var y1: float = WINDOW.position.y + WINDOW.size.y
	var fc := Color("#F7F7F5")
	_box(b, Vector3(w0 - 0.05, y0 - 0.06, -hz - 0.02), Vector3(w1 + 0.05, y0, -hz + 0.12), fc)   # sill
	_box(b, Vector3(w0 - 0.05, y1, -hz - 0.02), Vector3(w1 + 0.05, y1 + 0.05, -hz + 0.02), fc)
	_box(b, Vector3(w0 - 0.05, y0, -hz - 0.02), Vector3(w0, y1, -hz + 0.02), fc)
	_box(b, Vector3(w1, y0, -hz - 0.02), Vector3(w1 + 0.05, y1, -hz + 0.02), fc)
	_box(b, Vector3(-0.02, y0, -hz - 0.02), Vector3(0.02, y1, -hz + 0.02), fc)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	var mi: MeshInstance3D = _mesh("Window", b, mat)
	root.add_child(mi)
	var glass := MeshInstance3D.new()
	glass.name = "Glass"
	var q := QuadMesh.new()
	q.size = WINDOW.size
	glass.mesh = q
	var gm := StandardMaterial3D.new()
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.albedo_color = Color(0.75, 0.88, 1.0, 0.12)
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass.material_override = gm
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass.position = Vector3(0.0, y0 + WINDOW.size.y * 0.5, -hz - 0.07)
	mi.add_child(glass)
	return mi


static func _colliders(root: Node3D) -> void:
	var body := StaticBody3D.new()
	body.name = "RoomBody"
	root.add_child(body)
	var hx: float = SIZE.x * 0.5
	var hz: float = SIZE.z * 0.5
	var t: float = WALL_T
	var boxes: Array = [
		[Vector3(0.0, -0.1, 0.0), Vector3(SIZE.x + 2.0 * t, 0.2, SIZE.z + 2.0 * t)],
		[Vector3(0.0, SIZE.y + 0.1, 0.0), Vector3(SIZE.x + 2.0 * t, 0.2, SIZE.z + 2.0 * t)],
		[Vector3(-hx - t * 0.5, SIZE.y * 0.5, 0.0), Vector3(t, SIZE.y, SIZE.z + 2.0 * t)],
		[Vector3(hx + t * 0.5, SIZE.y * 0.5, 0.0), Vector3(t, SIZE.y, SIZE.z + 2.0 * t)],
		[Vector3(0.0, SIZE.y * 0.5, hz + t * 0.5), Vector3(SIZE.x, SIZE.y, t)],
		[Vector3(0.0, SIZE.y * 0.5, -hz - t * 0.5), Vector3(SIZE.x, SIZE.y, t)],
		# the furniture the player walks into: bed, wardrobe, desk, shelf, fridge
		[Vector3(-2.225, 0.3, 0.9), Vector3(1.45, 0.6, 2.2)],
		[Vector3(hx - 0.3, 1.05, 0.0), Vector3(0.6, 2.1, 1.2)],
		[Vector3(1.45, 0.4, -hz + 0.33), Vector3(1.9, 0.8, 0.65)],
		[Vector3(-0.8, 0.9, hz - 0.16), Vector3(1.8, 1.8, 0.32)],
		[Vector3(0.7, 0.43, hz - 0.28), Vector3(0.6, 0.86, 0.55)],
	]
	for bx: Array in boxes:
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = bx[1]
		cs.shape = sh
		cs.position = bx[0]
		body.add_child(cs)
