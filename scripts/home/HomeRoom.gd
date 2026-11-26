# File: res://scripts/home/HomeRoom.gd
# Phòng 0611, the hero's room (Wave 10 stream home, spec 13.2): the room (RoomBuilder) at BE6Site.room_origin(), the
# second lift car on the forecourt and the trip between them. BE6Home owns it and ticks it at 4 Hz.
#   - The trip: Interact [E] "Lên phòng 0611" (LIFT_R) at the second car, BE6Site.lift() + right * CAR2_R (LiftPanel's
#     prank [E] stays on the first car). A fade (FADE_S) and player.teleport; refused while the police see the player
#     (wanted.seen: T_SEEN). [E] "Xuống sảnh" at the room door brings him back in front of the car.
#   - Inside: roam metas "in_room" and "mayhem_off" (FreeRoam.mayhem_blocked: no weapons, wheel or emotes; world2,
#     sound2 and mischief2 read "in_room"), wanted.in_room_decay(true) when world2 has it, [F] (the bike) eaten. The room
#     shows only while the player is inside (and not during a cinematic).
#   - Leaving any other way (a story beat, a class, a cinematic moves the player): the 4 Hz tick sees the player out of
#     the room box and clears the metas.
#   - Fixtures ([E], only inside): the bed (StoryRoam.use_room_bed(), else T_NOT_SLEEPY), the wardrobe
#     (wanted.change_clothes() when world2 has it, then the phone's "wardrobe" page), the laptop "Làm đồ án"
#     (StoryClasses.launch("do_an") of the story's classes, else free roam's), the folder "Hồ sơ" (the phone's
#     "profile" page), the shelf (RoomDecor's keepsakes), the mini fridge (one free trà đá a story day, or once in a
#     KHÁM PHÁ CAMPUS session, through Buffs; not saved), the window and the door.
# No autoload identifiers (compiled before the autoloads in tests).
class_name HomeRoom
extends Node3D

const T_UP: String = "Lên phòng 0611"
const T_DOWN: String = "Xuống sảnh"
const T_SEEN: String = "Đang bị để ý, chưa lên được"
const T_NOT_SLEEPY: String = "Chưa buồn ngủ"
const T_BED: String = "Lên giường"
const T_WARDROBE: String = "Thay đồ"
const T_DESK: String = "Làm đồ án"
const T_PROFILE: String = "Hồ sơ"
const T_SHELF: String = "Xem kệ kỷ vật"
const T_FRIDGE: String = "Lấy trà đá"
const T_FRIDGE_OK: String = "Trà đá tủ lạnh, miễn phí. Mai có tiếp."
const T_FRIDGE_EMPTY: String = "Tủ lạnh hết trà đá rồi. Mai mua tiếp."
const T_WINDOW: String = "Nhìn ra cửa sổ"
const T_WINDOW_DAY: String = "Vinhomes nắng chang chang. Dưới đường xe vẫn kẹt."
const T_WINDOW_NIGHT: String = "Phố lên đèn. Dưới sân có ai đang hát karaoke."
const T_NO_BIKE: String = "Xe để dưới sảnh"
const T_CARDS: String = "Thẻ sinh viên nhặt được: %d/30"
const CAR2_R: float = 2.4
const LIFT_R: float = 1.2
const OUT_F: float = 1.3
const FADE_S: float = 0.35
const BOX_GROW: float = 0.6

var roam: Node3D = null
var built: Dictionary = {}
var room_root: Node3D = null
var post: Node3D = null
var in_room: bool = false
var busy: bool = false
var trips: int = 0
var fridge_used: String = ""          # the key of the day the free trà đá was taken ("" = not yet)
var decor: Node = null                # RoomDecor, when built
var ids: Array[int] = []
var _layer: CanvasLayer = null
var _fade: ColorRect = null


static func car2_point() -> Vector3:
	var p: Vector3 = BE6Site.lift() + BE6Site.right() * CAR2_R
	return Vector3(p.x, 0.0, p.z)


static func out_xf() -> Transform3D:
	return Transform3D(BE6Site.spawn().basis, car2_point() + BE6Site.fwd() * OUT_F)


static func yaw() -> float:
	return BE6Site.spawn().basis.get_euler().y


func setup(r: Node3D) -> void:
	roam = r
	name = "HomeRoom"
	built = RoomBuilder.build(self)
	room_root = built["root"]
	room_root.visible = false
	var rd := RoomDecor.new()
	room_root.add_child(rd)
	rd.setup()
	decor = rd
	post = LiftPanel.build_post("lift")
	post.name = "Lift2Post"
	add_child(post)
	post.global_transform = Transform3D(BE6Site.spawn().basis, car2_point())
	ids.append(Interact.add(self, car2_point, LIFT_R, func() -> String: return "" if in_room or busy else T_UP, go_up,
		{"rim": post, "priority": 3, "when": func() -> bool: return not in_room}))   # 3: over the home class marker (2, 3 m) 2.6 m away
	var fx: Dictionary = built["fixtures"]
	_fixture("door", func() -> String: return T_DOWN, go_down, fx)
	_fixture("bed", func() -> String: return T_BED, use_bed, fx)
	_fixture("wardrobe", func() -> String: return T_WARDROBE, use_wardrobe, fx)
	_fixture("laptop", func() -> String: return T_DESK, use_desk, fx)
	_fixture("folder", func() -> String: return T_PROFILE, use_profile, fx)
	_fixture("shelf", func() -> String: return T_SHELF, use_shelf, fx)
	_fixture("fridge", func() -> String: return T_FRIDGE, use_fridge, fx)
	ids.append(Interact.add(self, func() -> Vector3: return RoomBuilder.origin_xf() * Vector3(0.0, 0.0, -RoomBuilder.SIZE.z * 0.5 + 0.6),
		RoomBuilder.FIXTURE_R, func() -> String: return T_WINDOW, use_window, {"rim": fx.get("window"), "when": func() -> bool: return in_room}))
	_layer = CanvasLayer.new()
	_layer.name = "RoomFade"
	_layer.layer = 90
	add_child(_layer)
	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.modulate.a = 0.0
	_fade.visible = false
	_layer.add_child(_fade)


func _fixture(n: String, label: Callable, action: Callable, fx: Dictionary) -> void:
	var p: Vector3 = RoomBuilder.fixture_point(n)
	ids.append(Interact.add(self, func() -> Vector3: return p, RoomBuilder.FIXTURE_R, label, action,
		{"rim": fx.get(n), "when": func() -> bool: return in_room and not busy}))


func _exit_tree() -> void:
	Interact.clear(self)
	if in_room and roam != null and is_instance_valid(roam):
		_set_inside(false)


func _wanted() -> Object:
	var w: Variant = roam.get("wanted") if roam != null else null
	return w as Object if w != null and is_instance_valid(w) else null


func _hint(t: String) -> void:
	if roam != null and roam.has_method("flash_hint"):
		roam.call("flash_hint", t)


func _player() -> Node3D:
	return roam.get("player") as Node3D if roam != null else null


# ---------------------------------------------------------------------------
# The trip
# ---------------------------------------------------------------------------
## [E] at the second car. false (and T_SEEN) while the police see the player.
func go_up() -> bool:
	if in_room or busy:
		return false
	var w: Object = _wanted()
	if w != null and bool(w.get("seen")):
		_hint(T_SEEN)
		return false
	if roam != null and bool(roam.get("mounted")):
		return false
	_trip(true)
	return true


## [E] at the room door.
func go_down() -> bool:
	if not in_room or busy:
		return false
	_trip(false)
	return true


func _trip(up: bool) -> void:
	busy = true
	_fade.visible = true
	var tw: Tween = create_tween()
	tw.tween_property(_fade, "modulate:a", 1.0, FADE_S)
	tw.tween_callback(func() -> void:
		if up:
			enter_room()
		else:
			leave_room())
	tw.tween_property(_fade, "modulate:a", 0.0, FADE_S)
	tw.tween_callback(func() -> void:
		_fade.visible = false
		busy = false)


## Puts the player in the room now (the fade's black frame; tests call it directly).
func enter_room() -> void:
	var pl: Node3D = _player()
	if pl == null:
		return
	var a: Transform3D = built["arrive"]
	if pl.has_method("teleport"):
		pl.call("teleport", a.origin + Vector3(0.0, 0.05, 0.0), yaw())
	else:
		pl.global_position = a.origin
	trips += 1
	_set_inside(true)


## Puts the player back in front of the second car now.
func leave_room() -> void:
	var pl: Node3D = _player()
	if pl != null:
		var o: Transform3D = out_xf()
		if pl.has_method("teleport"):
			pl.call("teleport", o.origin + Vector3(0.0, 0.05, 0.0), yaw())
		else:
			pl.global_position = o.origin
	_set_inside(false)


func _set_inside(on: bool) -> void:
	in_room = on
	if roam != null:
		roam.set_meta(&"in_room", on)
		roam.set_meta(&"mayhem_off", on)
	var w: Object = _wanted()
	if w != null and w.has_method("in_room_decay"):
		w.call("in_room_decay", on)
	room_root.visible = on
	if on:
		_refresh()


func _refresh() -> void:
	var cards: Label3D = built.get("cards")
	if cards:
		cards.text = T_CARDS % Progress.count("card")
	if decor != null and decor.has_method("refresh"):
		decor.call("refresh")


## Shots: the player in the room's middle, turned towards fixture n (the camera looks past him at it).
func pose_at(n: String) -> void:
	var pl: Node3D = _player()
	if pl == null or not in_room:
		return
	var o: Transform3D = RoomBuilder.origin_xf()
	var at: Vector3 = o * Vector3(0.6, 0.05, 0.6)
	var to: Vector3 = RoomBuilder.fixture_point(n)
	var d := Vector3(to.x - at.x, 0.0, to.z - at.z)
	pl.call("teleport", at, atan2(-d.x, -d.z))


## The player's position in the room's frame (y from the room floor).
func local_player() -> Vector3:
	var pl: Node3D = _player()
	if pl == null:
		return Vector3(1e9, 1e9, 1e9)
	return RoomBuilder.origin_xf().affine_inverse() * pl.global_position


func player_inside() -> bool:
	var bx: AABB = RoomBuilder.room_box().grow(BOX_GROW)
	return bx.has_point(local_player())


## BE6Home's 4 Hz tick: the player left the room some other way -> the metas go; the room hides in a cinematic.
func tick() -> void:
	if not in_room or busy:
		return
	if not player_inside():
		_set_inside(false)
		return
	room_root.visible = roam.get("cine_player") == null


func _unhandled_input(event: InputEvent) -> void:
	if not in_room:
		return
	var k: InputEventKey = event as InputEventKey
	if k != null and k.pressed and not k.echo and k.keycode == KEY_F:
		get_viewport().set_input_as_handled()   # the bike stays downstairs
		_hint(T_NO_BIKE)


# ---------------------------------------------------------------------------
# Fixtures
# ---------------------------------------------------------------------------
func use_bed() -> bool:
	var sr: Variant = roam.get("story_roam")
	if sr != null and is_instance_valid(sr) and (sr as Object).has_method("use_room_bed") and bool((sr as Object).call("use_room_bed")):
		return true
	_hint(T_NOT_SLEEPY)
	return true


func use_wardrobe() -> bool:
	var w: Object = _wanted()
	if w != null and w.has_method("change_clothes"):
		w.call("change_clothes")
	_phone_page("wardrobe")
	return true


func use_desk() -> bool:
	var cl: Object = null
	var sr: Variant = roam.get("story_roam")
	if sr != null and is_instance_valid(sr):
		cl = (sr as Object).get("classes")
	if cl == null:
		cl = roam.get("classes")
	if cl != null and is_instance_valid(cl) and cl.has_method("launch"):
		cl.call("launch", "do_an")
	return true


func use_profile() -> bool:
	_phone_page("profile")
	return true


func _phone_page(id: String) -> void:
	if not roam.has_method("active_phone"):
		return
	var ph: Object = roam.call("active_phone")
	if ph == null or not is_instance_valid(ph):
		return
	if not bool(ph.call("is_open")):
		ph.call("open")
	ph.call("show_page", id)


func use_shelf() -> bool:
	var t: String = "Kệ còn trống."
	if decor != null and decor.has_method("shelf_text"):
		t = String(decor.call("shelf_text"))
	_hint(t)
	return true


## The free trà đá: one a story day (the director's day), once a KHÁM PHÁ CAMPUS session.
func fridge_key() -> String:
	var sr: Variant = roam.get("story_roam")
	if sr != null and is_instance_valid(sr):
		var d: Variant = (sr as Object).get("director")
		if d != null and is_instance_valid(d):
			return "day_%d" % int((d as Object).get("day"))
	return "free"


func use_fridge() -> bool:
	var k: String = fridge_key()
	if fridge_used == k:
		_hint(T_FRIDGE_EMPTY)
		return true
	fridge_used = k
	Buffs.eat("tra_da", roam)
	_hint(T_FRIDGE_OK)
	return true


func use_window() -> bool:
	var pl: Node3D = _player()
	if pl != null and pl.has_method("set_facing"):
		pl.call("set_facing", yaw())
	_hint(T_WINDOW_NIGHT if String(roam.get("tod_preset")) == "night" else T_WINDOW_DAY)
	return true
