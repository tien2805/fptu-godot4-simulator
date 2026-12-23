# File: res://scripts/roam/PhoneCamera.gd
# The phone camera of the photo spots (Wave 11 stream move, spec 11.6): the Day 1 stake-out's raise, hold steady, shoot,
# with MissionStakeout's own numbers (PHONE_FOV, ZOOM_S, EYE_STAND, STEADY_DEG_S, steady_s(), centre_deg(): the mission is
# only read). PhotoSpots owns one.
#   raise(spot)   spot = {"id", "name", "caption", "target": Vector3, "half": the landmark's half size in m, "fov"}. The
#                 player stands (move_lock) and looks with the mouse; combat is off ([Q] and the right button lower the
#                 phone), so are the weapons and the wheels (the left button takes the picture: the roam meta "mayhem_off",
#                 as in the room; the hand prop is put away); the viewfinder shows the steadiness bar and what is missing.
#   shoot()       "clear" (centred, steady, zoomed: the picture is taken and shot(id) is emitted), "blur" or "off".
#   While it is up the roam's HUD layers are out of the way (_hide_hud) and the markers of the game (beams, rings, chevrons,
#   the floating names) are not drawn by this camera (_hide_marks), so the finder shows what the picture will.
#   lower()       everything as before. It lowers by itself when a cinematic, a mission or a bust begins, or when the
#                 player was moved or knocked down.
# The picture: PHOTO_SIZE, the finder hidden for one frame and the caption strip drawn under it, saved as <album_dir><id>.jpg
# (tests set album_dir to a temp folder). Nothing is written headless or by a run that must not touch the owner's files
# (SaveFile.user_files_ok, unless album_dir was moved out of user://).
# _process runs only while the phone is up.
class_name PhoneCamera
extends Node

signal shot(id: String)
signal saved(id: String, path: String)

const ALBUM_DIR: String = "user://album/"
const PHOTO_SIZE := Vector2i(640, 360)
const PHOTO_QUALITY: float = 0.86
const MOVED_M: float = 1.2
const COL := Color(1.0, 1.0, 1.0, 0.85)
const INK := Color("#1B0F33")
const OK_COL := Color("#7CFFB2")
const T_KEYS: String = "[E] / chuột trái: chụp  ·  [Q] / chuột phải: cất máy"
const T_FIND: String = "Canh %s vào giữa khung"
const T_LEFT: String = "Quay sang trái: %s"
const T_RIGHT: String = "Quay sang phải: %s"
const T_STEADY: String = "Giữ yên máy..."
const T_READY: String = "Rõ nét! [E] chụp"
const T_BLUR: String = "Ảnh mờ! Giữ yên máy rồi hãy chụp."
const T_OFF: String = "Chưa vào khung. Canh %s vào giữa."

const PLATE := Color(0.06, 0.03, 0.12, 0.8)
## The roam's layers below this are the HUD; panels, cards and fades begin here.
const CARD_LAYER: int = 20
## A HUD layer out of the way: its scale, which nothing else uses (`visible` is set every frame by some, `offset` is the
## cards' curtain's).
const GONE := Vector2(0.0001, 0.0001)
## The visual layer of the game's markers, which this camera does not draw (every other camera does).
const MARK_LAYER: int = 1 << 18
const MARK_NAMES: Array[String] = ["StoryMarker_", "SideSpot_"]

static var album_dir: String = ALBUM_DIR

var roam: Node3D = null
var player: ThirdPersonController = null
var up: bool = false
var spot: Dictionary = {}
var zoom_t: float = 0.0
var steady_t: float = 0.0
var last_path: String = ""
var last_line: String = ""
var saving: bool = false
var cam: Camera3D = null
var _layer: CanvasLayer = null
var _finder: Control = null
var _bar: ProgressBar = null
var _line: Label = null
var _flash: ColorRect = null
var _card: PanelContainer = null
var _card_text: Label = null
var _last_aim := Vector3.ZERO
var _from := Vector3.ZERO
var _msg_t: float = 0.0
var _combat: Node = null
var _combat_was: bool = true
var _weapons: Node = null
var _hud_was: Dictionary = {}            # CanvasLayer -> its scale
var force_save: bool = false             # tests: the picture's path headless too (without an image)


func setup(r: Node3D) -> void:
	roam = r
	player = r.get("player") as ThirdPersonController
	set_process(false)
	set_process_unhandled_input(false)


static func path_of(id: String) -> String:
	return album_dir + id + ".jpg"


## May this run write pictures?
static func may_save() -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	return not album_dir.begins_with("user://") or SaveFile.user_files_ok()


func eye_pos() -> Vector3:
	return player.global_position + Vector3(0.0, MissionStakeout.EYE_STAND, 0.0)


func aim_dir() -> Vector3:
	return Basis.from_euler(Vector3(player.pitch, player.yaw, 0.0)) * Vector3(0.0, 0.0, -1.0)


## Degrees between the view and the landmark's middle.
func off_deg() -> float:
	return rad_to_deg(aim_dir().angle_to((spot["target"] as Vector3 - eye_pos()).normalized()))


## How far off the middle still counts: the stake-out's number plus a third of what the landmark fills.
func allowed_deg() -> float:
	var d: float = maxf(1.0, eye_pos().distance_to(spot["target"]))
	return MissionStakeout.centre_deg() + rad_to_deg(atan(float(spot.get("half", 3.0)) / d)) * 0.34


func framed() -> bool:
	return off_deg() <= allowed_deg()


func steady() -> bool:
	return steady_t >= MissionStakeout.steady_s() and zoom_t >= 0.9


func raise(s: Dictionary) -> bool:
	if up or player == null or not is_instance_valid(player) or player.move_state != "GROUND":
		return false
	_build()
	spot = s
	up = true
	zoom_t = 0.0
	steady_t = 0.0
	_msg_t = 0.0
	_from = player.global_position
	player.move_lock = true
	player.aiming = false
	_combat = roam.get("combat") as Node
	if _combat != null:
		_combat_was = bool(_combat.get("enabled"))
		_combat.set("enabled", false)
	roam.set_meta(&"mayhem_off", true)
	_weapons = roam.get("weapons") as Node
	if _weapons != null:
		_weapons.call("set_held_hidden", "photo", true)
	_hide_hud(CARD_LAYER)
	_hide_marks()
	_last_aim = aim_dir()
	_place_cam(0.0)
	cam.make_current()
	_layer.visible = true
	set_process(true)
	set_process_unhandled_input(true)
	return true


func lower() -> void:
	if not up:
		return
	up = false
	saving = false
	_card.visible = false
	_finder.visible = true
	for l: Variant in _hud_was:
		if is_instance_valid(l):
			(l as CanvasLayer).scale = _hud_was[l]
	_hud_was.clear()
	set_process(false)
	set_process_unhandled_input(false)
	if _layer:
		_layer.visible = false
	if _combat != null and is_instance_valid(_combat):
		_combat.set("enabled", _combat_was)
	_combat = null
	if roam != null and is_instance_valid(roam):
		roam.set_meta(&"mayhem_off", bool(roam.get_meta(&"in_room", false)))
	if _weapons != null and is_instance_valid(_weapons):
		_weapons.call("set_held_hidden", "photo", false)
		_weapons.set("_need_release", true)      # the click that took the picture is no shot: the button comes up first
	_weapons = null
	if player != null and is_instance_valid(player):
		player.move_lock = false
		if cam != null and cam.current and player.camera != null and player.camera.is_inside_tree():
			player.camera.make_current()


## Something began that the phone has no place in.
func _must_lower() -> bool:
	if HudSlots.quiet() or roam.get("cine_player") != null or bool(roam.get("mounted")) or not player.is_inside_tree():
		return true
	if roam.has_method("story_mission_active") and bool(roam.call("story_mission_active")):
		return true
	if roam.has_method("phone_open") and bool(roam.call("phone_open")):
		return true
	var w: Variant = roam.get("wanted")
	if is_instance_valid(w) and str(w.get("state")) != "free":
		return true
	return not cam.current or player.move_state != "GROUND" or player.global_position.distance_to(_from) > MOVED_M


func _place_cam(dt: float) -> void:
	zoom_t = minf(1.0, zoom_t + dt / MissionStakeout.ZOOM_S)
	cam.global_transform = Transform3D(Basis.from_euler(Vector3(player.pitch, player.yaw, 0.0)), eye_pos() + aim_dir() * 0.25)
	cam.fov = lerpf(MissionStakeout.PHONE_FOV + 12.0, float(spot.get("fov", MissionStakeout.PHONE_FOV)), smoothstep(0.0, 1.0, zoom_t))


func _process(delta: float) -> void:
	if not up:
		return
	if player == null or not is_instance_valid(player) or _must_lower():
		lower()
		return
	_place_cam(delta)
	var a: Vector3 = aim_dir()
	var rate: float = rad_to_deg(_last_aim.angle_to(a)) / maxf(delta, 0.0001)
	_last_aim = a
	steady_t = steady_t + delta if rate <= MissionStakeout.STEADY_DEG_S else 0.0
	if _flash.color.a > 0.0:
		_flash.color.a = maxf(0.0, _flash.color.a - delta * 2.5)
	_bar.value = clampf(steady_t / maxf(0.01, MissionStakeout.steady_s()), 0.0, 1.0)
	_msg_t -= delta
	if _msg_t <= 0.0:
		_say(guide_text(), OK_COL if framed() and steady() else COL)


## The viewfinder's line for this moment.
func guide_text() -> String:
	if framed():
		return T_READY if steady() else T_STEADY
	var to: Vector3 = spot["target"] as Vector3 - eye_pos()
	var side: float = wrapf(atan2(-to.x, -to.z) - player.yaw, -PI, PI)
	if absf(side) > deg_to_rad(25.0):
		return (T_LEFT if side > 0.0 else T_RIGHT) % String(spot["name"])
	return T_FIND % String(spot["name"])


func _say(text: String, col: Color) -> void:
	if last_line == text:
		return
	last_line = text
	_line.text = text
	_line.add_theme_color_override("font_color", col)


func shoot() -> String:
	if not up or saving:
		return ""
	_flash.color.a = 0.55
	MissionSfx.play(self, "shutter", -4.0)
	if not framed():
		_say(T_OFF % String(spot["name"]), Color("#FFB86B"))
		_msg_t = 1.4
		return "off"
	if not steady():
		_say(T_BLUR, Color("#FFB86B"))
		_msg_t = 1.4
		steady_t = 0.0
		return "blur"
	_take()
	return "clear"


## The picture (one clean frame), then shot(id).
func _take() -> void:
	var id: String = String(spot["id"])
	last_path = ""
	if may_save() or force_save:
		saving = true
		_hide_hud(1000)                          # the cards too
		_hide_marks()                            # (one may have been set up meanwhile)
		_flash.color.a = 0.0
		_finder.visible = false
		_card_text.text = "%s\n%s" % [String(spot["name"]), String(spot["caption"])]
		_card.visible = true
		for i: int in 2:                         # (the first one may end the frame that still had the finder)
			if force_save:
				await get_tree().process_frame   # (a headless run draws no frame)
			else:
				await RenderingServer.frame_post_draw
			if not is_inside_tree() or not saving:
				return                           # the phone went down meanwhile: no picture, nothing counts
		var img: Image = null if force_save else get_viewport().get_texture().get_image()
		_card.visible = false
		_finder.visible = true
		_flash.color.a = 0.55
		saving = false
		last_path = save_image(img, id)
		if last_path != "":
			saved.emit(id, last_path)
	shot.emit(id)


## The CanvasLayers of the roam under `below`, but this one, shrunk to nothing until lower().
func _hide_hud(below: int) -> void:
	for n: Node in roam.find_children("*", "CanvasLayer", true, false):
		var l: CanvasLayer = n as CanvasLayer
		if l != _layer and l.layer < below and not _hud_was.has(l):
			_hud_was[l] = l.scale
			l.scale = GONE


## The game's own marks in the world, put on MARK_LAYER: the stage hotspots, the story's and the side activities' beams
## and rings, the route chevrons, the floating names.
func _hide_marks() -> void:
	var tops: Array[Node] = []
	for n: Node in roam.get_children():
		for m: String in MARK_NAMES:
			if String(n.name).begins_with(m):
				tops.append(n)
	var hs: Variant = roam.get("hotspots")
	if hs is Array:
		for h: Variant in hs:
			if is_instance_valid(h):
				tops.append(h)
	tops.append_array(roam.find_children("*", "RouteGuide", true, false))
	tops.append_array(get_tree().get_nodes_in_group(MapBuilder.LABEL_GROUP))
	for t: Node in tops:
		if t is VisualInstance3D:
			(t as VisualInstance3D).layers = MARK_LAYER
		for v: Node in t.find_children("*", "VisualInstance3D", true, false):
			(v as VisualInstance3D).layers = MARK_LAYER


static func save_image(img: Image, id: String) -> String:
	if img == null or img.is_empty():
		return ""
	img.convert(Image.FORMAT_RGB8)
	img.resize(PHOTO_SIZE.x, PHOTO_SIZE.y, Image.INTERPOLATE_LANCZOS)
	DirAccess.make_dir_recursive_absolute(album_dir)
	var p: String = path_of(id)
	return p if img.save_jpg(p, PHOTO_QUALITY) == OK else ""


func _unhandled_input(event: InputEvent) -> void:
	if not up:
		return
	var k: InputEventKey = event as InputEventKey
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if k != null and k.pressed and not k.echo:
		match k.physical_keycode:
			KEY_E:
				shoot()
			KEY_Q, KEY_ESCAPE:
				if not saving:
					lower()
			KEY_M, KEY_P, KEY_F, KEY_T:
				pass                                 # (the map, the phone, the bike: first put the camera away)
			_:
				return
		get_viewport().set_input_as_handled()
	elif mb != null:
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
			shoot()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT and not saving:
			lower()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			return                                   # (a click that catches the mouse again)
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------------------
# The viewfinder
# ---------------------------------------------------------------------------
func _build() -> void:
	if _layer != null:
		return
	cam = Camera3D.new()
	cam.name = "PhoneCam"
	cam.near = 0.1
	cam.cull_mask &= ~MARK_LAYER
	cam.far = player.camera.far if player.camera != null else 4000.0
	add_child(cam)
	_layer = CanvasLayer.new()
	_layer.name = "Viewfinder"
	_layer.layer = 5
	_layer.visible = false
	add_child(_layer)
	_flash = ColorRect.new()
	_flash.color = Color(1.0, 1.0, 1.0, 0.0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_flash)
	_finder = Control.new()
	_finder.set_anchors_preset(Control.PRESET_FULL_RECT)
	_finder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_finder)
	for c: Vector2 in [Vector2(0.2, 0.2), Vector2(0.8, 0.2), Vector2(0.2, 0.8), Vector2(0.8, 0.8)]:
		for horiz: bool in [true, false]:
			var r := ColorRect.new()
			r.color = COL
			r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			r.anchor_left = c.x
			r.anchor_right = c.x
			r.anchor_top = c.y
			r.anchor_bottom = c.y
			var len_px := Vector2(60.0, 4.0) if horiz else Vector2(4.0, 60.0)
			r.offset_left = -len_px.x if c.x > 0.5 else 0.0
			r.offset_right = 0.0 if c.x > 0.5 else len_px.x
			r.offset_top = -len_px.y if c.y > 0.5 else 0.0
			r.offset_bottom = 0.0 if c.y > 0.5 else len_px.y
			_finder.add_child(r)
	_text("[  +  ]", 30, Vector2(0.5, 0.5), -22.0, COL, false)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.max_value = 1.0
	_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_bar.offset_left = -130.0
	_bar.offset_right = 130.0
	_bar.offset_top = 36.0
	_bar.offset_bottom = 52.0
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := StyleBoxFlat.new()
	fill.bg_color = OK_COL
	_bar.add_theme_stylebox_override("fill", fill)
	var back := StyleBoxFlat.new()
	back.bg_color = PLATE
	back.border_color = COL
	back.set_border_width_all(2)
	back.set_expand_margin_all(2.0)
	_bar.add_theme_stylebox_override("background", back)
	_finder.add_child(_bar)
	_line = _text("", 24, Vector2(0.5, 0.5), 66.0, COL)
	_text(T_KEYS, 18, Vector2(0.5, 0.8), 12.0, COL)
	_card = PanelContainer.new()
	_card.visible = false
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.05, 0.2, 0.82)
	sb.set_content_margin_all(18.0)
	_card.add_theme_stylebox_override("panel", sb)
	_card.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_card.offset_top = -130.0
	_card_text = Label.new()
	_card_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card_text.add_theme_font_size_override("font_size", 34)
	_card_text.add_theme_color_override("font_color", Color("#F4F1FF"))
	_card.add_child(_card_text)
	_layer.add_child(_card)


func _text(t: String, size: int, anchor: Vector2, top: float, col: Color, plate: bool = true) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", 5)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.anchor_left = anchor.x
	l.anchor_right = anchor.x
	l.anchor_top = anchor.y
	l.anchor_bottom = anchor.y
	l.offset_top = top
	l.offset_bottom = top
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH   # as wide as its text, about the middle
	if plate:
		var sb := StyleBoxFlat.new()
		sb.bg_color = PLATE
		sb.set_corner_radius_all(6)
		sb.content_margin_left = 14.0
		sb.content_margin_right = 14.0
		sb.content_margin_top = 4.0
		sb.content_margin_bottom = 4.0
		l.add_theme_stylebox_override("normal", sb)
	_finder.add_child(l)
	return l


func _exit_tree() -> void:
	if up:
		lower()
