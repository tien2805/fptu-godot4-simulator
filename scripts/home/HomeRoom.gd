# File: res://scripts/home/HomeRoom.gd
# Phòng 0611, the hero's room (Wave 10 stream home, spec 13.2): the room (RoomBuilder) at BE6Site.room_origin(), the
# second lift car on the forecourt and the trip between them. BE6Home owns it and ticks it at 4 Hz.
#   - The trip: Interact [E] "Lên phòng 0611" (LIFT_R) at the second car, BE6Site.lift() + right * CAR2_R (LiftPanel's
#     prank [E] stays on the first car). A fade (FADE_S) and player.teleport; refused while the police see the player
#     (wanted.seen: T_SEEN). [E] "Xuống sảnh" at the room door brings him back in front of the car.
#   - Inside: roam metas "in_room" and "mayhem_off" (FreeRoam.mayhem_blocked: no weapons, wheel or emotes; world2,
#     sound2 and mischief2 read "in_room"), wanted.in_room_decay(true) when world2 has it, [F] (the bike) eaten. The room
#     shows only while the player is inside, and hides while a cinematic plays (BE6Home's paused tick: hide_for_cine,
#     which also cuts a running trip short; the 4 Hz tick shows it again once the cinematic is over).
#   - Leaving any other way (a story beat, a class, a cinematic moves the player): the 4 Hz tick sees the player out of
#     the room box and clears the metas. Arriving any other way (a save or a shot spawns him in the room): the tick sees
#     him inside and sets them.
#   - Fixtures ([E], only inside): the bed (refused while wanted, like the pink marker: StoryRoam.BLOCKED_HINT; then
#     StoryRoam.use_room_bed(), else T_NOT_SLEEPY), the wardrobe
#     (Outfits.change_clothes: with stars it says whether it worked or why not; then the phone's "wardrobe" page), the
#     tablet "Chợ mạng" (DecorShop in the shops' panel), the bought speakers "Dàn loa" (the radio's stations through
#     MusicDirector, off when he leaves), the laptop "Làm đồ án"
#     (StoryClasses.launch("do_an") of the story's classes, else free roam's), the folder "Hồ sơ" (the phone's
#     "profile" page), the shelf (RoomDecor's keepsakes), the mini fridge (one free trà đá through Buffs a story day:
#     the day goes in the story's flags "fridge_day", so it holds across free-roam reloads and rides the story's next
#     save; in KHÁM PHÁ CAMPUS once per game launch, a static, not saved), the window and the door.
# No autoload identifiers (compiled before the autoloads in tests).
class_name HomeRoom
extends Node3D

const T_UP: String = "Lên phòng 0611"
const T_DOWN: String = "Xuống sảnh"
const T_SEEN: String = "Đang bị để ý, chưa lên được"
const T_NOT_SLEEPY: String = "Chưa buồn ngủ"
const T_BED: String = "Đi ngủ (kết thúc ngày)"
const T_WARDROBE: String = "Tủ đồ"
const T_DESK: String = "Làm đồ án"
const T_PROFILE: String = "Hồ sơ"
const T_SHELF: String = "Xem kệ kỷ vật"
const T_FRIDGE: String = "Lấy trà đá"
const T_FRIDGE_OK: String = "Trà đá tủ lạnh, miễn phí. Mai có tiếp."
const T_FRIDGE_EMPTY: String = "Tủ lạnh hết trà đá rồi. Mai mua tiếp."
const T_WINDOW: String = "Nhìn ra cửa sổ"
const T_WINDOW_DAY: String = "Vinhomes nắng chang chang. Dưới đường xe vẫn kẹt."
const T_WINDOW_NIGHT: String = "Phố lên đèn. Dưới sân có ai đang hát karaoke."
const T_SPEAKER_ON: String = "Mở dàn loa"
const T_SPEAKER_NEXT: String = "Đổi đài / tắt loa · %s"
const T_SPEAKER_PLAY: String = "Dàn loa: %s"
const T_SPEAKER_OFF: String = "Tắt loa. Hàng xóm cảm ơn."
const T_MARKET_WANTED: String = "Đang bị truy nã, chưa đặt hàng được"
const SPEAKER_AT := Vector3(-1.75, 0.0, -1.3)
const SPEAKER_ADVANCE_S: float = 1.6      # the next song starts this long before the end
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
static var fridge_free: bool = false  # KHÁM PHÁ CAMPUS: the free trà đá of this game launch is taken
var decor: Node = null                # RoomDecor, when built
var ids: Array[int] = []
var _layer: CanvasLayer = null
var _fade: ColorRect = null
var _trip_tw: Tween = null
var speaker_station: String = ""      # the radio station on the speakers ("" = off)
var speaker_songs: Array[String] = []
var speaker_i: int = 0
## Tests: the story state for the stations (null = StoryChapters' file).
var test_beats: Variant = null
var test_endings: Variant = null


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
	_fixture("bed", bed_text, use_bed, fx)
	_fixture("wardrobe", func() -> String: return T_WARDROBE, use_wardrobe, fx)
	_fixture("laptop", func() -> String: return T_DESK, use_desk, fx)
	_fixture("market", func() -> String: return DecorShop.T_USE, use_market, fx)
	ids.append(Interact.add(self, func() -> Vector3: return RoomBuilder.origin_xf() * SPEAKER_AT, RoomBuilder.FIXTURE_R, speaker_text, use_speaker,
		{"when": func() -> bool: return in_room and not busy and rd.slots.has(RoomDecor.SPEAKER)}))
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
	_trip_tw = tw
	tw.tween_property(_fade, "modulate:a", 1.0, FADE_S)
	tw.tween_callback(func() -> void:
		if up:
			enter_room()
		else:
			leave_room())
	tw.tween_property(_fade, "modulate:a", 0.0, FADE_S)
	tw.tween_callback(func() -> void:
		_fade.visible = false
		_trip_tw = null
		busy = false)


## A cinematic began (BE6Home's paused tick): a running trip stops where it is (the player stays on whichever side the
## fade had reached), the fade clears, the room hides.
func hide_for_cine() -> void:
	if _trip_tw != null and _trip_tw.is_valid():
		_trip_tw.kill()
	_trip_tw = null
	if busy:
		busy = false
		_fade.modulate.a = 0.0
		_fade.visible = false
	room_root.visible = false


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
	else:
		speaker_off()
	if decor != null and decor.has_method("set_live"):
		decor.call("set_live", on)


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


## BE6Home's 4 Hz tick (unpaused): the player left the room some other way -> the metas go; he is in it without the
## trip (a save, a shot) -> they come; the room shows again after a cinematic.
func tick() -> void:
	if busy:
		return
	if not in_room:
		if player_inside():
			_set_inside(true)
		return
	if not player_inside():
		_set_inside(false)
		return
	room_root.visible = roam.get("cine_player") == null
	if room_root.visible:
		if decor != null and decor.has_method("tick"):
			decor.call("tick")
		_speaker_tick()


func _unhandled_input(event: InputEvent) -> void:
	if not in_room:
		return
	var k: InputEventKey = event as InputEventKey
	if k != null and k.pressed and not k.echo and k.physical_keycode == KEY_F:
		get_viewport().set_input_as_handled()   # the bike stays downstairs
		_hint(T_NO_BIKE)


# ---------------------------------------------------------------------------
# Fixtures
# ---------------------------------------------------------------------------
## The bed's label: the story's own words for the beat now (the marker's "Đi ngủ (kết thúc ngày)", the free beat's
## StoryRoam.bed_label), T_NOT_SLEEPY when no beat goes to bed.
func bed_text() -> String:
	var sr: Variant = roam.get("story_roam") if roam != null else null
	if sr == null or not is_instance_valid(sr):
		return T_NOT_SLEEPY
	var d: Variant = (sr as Object).get("director")
	if d == null or not is_instance_valid(d) or not (d as Object).has_method("beat"):
		return T_NOT_SLEEPY
	var b: Dictionary = (d as Object).call("beat")
	match String(b.get("kind", "")):
		"bed":
			return T_BED
		"free":
			var nd: bool = (sr as Object).has_method("_bed_next_day") and bool((sr as Object).call("_bed_next_day"))
			return StoryRoam.bed_label(b, nd)
	return T_NOT_SLEEPY


func use_bed() -> bool:
	var sr: Variant = roam.get("story_roam")
	if sr != null and is_instance_valid(sr) and (sr as Object).has_method("wanted_blocked") and bool((sr as Object).call("wanted_blocked")):
		_hint(StoryRoam.BLOCKED_HINT)   # the pink marker's rule: no bed while wanted
		return true
	if sr != null and is_instance_valid(sr) and (sr as Object).has_method("use_room_bed") and bool((sr as Object).call("use_room_bed")):
		return true
	_hint(T_NOT_SLEEPY)
	return true


func use_wardrobe() -> bool:
	var w: Object = _wanted()
	if w != null and int(w.get("stars")) > 0:   # M7: it worked, or why not
		_hint(String(Outfits.change_clothes(roam)["text"]))
	_phone_page("wardrobe")
	return true


# --- "Chợ mạng Chốt Đơn" (DecorShop) in the shops' panel
func use_market() -> bool:
	var host: Node = roam.get_node_or_null(^"ShopHost") if roam != null else null
	if host == null or not host.has_method("ui"):
		return true
	var ui: ShopUI = host.call("ui")
	return ui.open(roam, DecorShop.T_TITLE, DecorShop.T_SUB, DecorShop.rows.bind(self), _market_closes)


func _market_closes() -> String:
	if not in_room:
		return ShopHost.T_AWAY
	return T_MARKET_WANTED if ShopUI.wanted_refusal(roam) != "" else ""


# --- "Dàn loa": the radio's stations that have a song on this machine, through the room
func _music() -> MusicDirector:
	var fx: Node = get_node_or_null(^"/root/GameFX")
	var m: Variant = fx.get(&"music") if fx != null else null
	return m as MusicDirector if m is MusicDirector else null


func speaker_text() -> String:
	return T_SPEAKER_ON if speaker_station == "" else T_SPEAKER_NEXT % String(RadioData.station(speaker_station).get("name", ""))


## [E] at the speakers: off -> each station with a playable song -> off.
func use_speaker() -> bool:
	var beats: Array = test_beats if test_beats is Array else StoryChapters.unlocked_beats()
	var ends: Array = test_endings if test_endings is Array else Array(StoryChapters.reached_endings())
	var on_air: Array[String] = []
	var songs: Dictionary = {}
	for st: Dictionary in RadioData.stations(beats, ends):
		var l: Array[String] = RadioData.playable(String(st["id"]), beats, ends)
		if not l.is_empty():
			on_air.append(String(st["id"]))
			songs[String(st["id"])] = l
	if on_air.is_empty():
		speaker_off()
		_hint(RadioData.T_NO_SONG)
		return true
	var i: int = on_air.find(speaker_station) + 1
	if i >= on_air.size():
		speaker_off()
		_hint(T_SPEAKER_OFF)
		return true
	speaker_station = on_air[i]
	speaker_songs = songs[speaker_station]
	speaker_i = 0
	_speaker_play()
	_hint(T_SPEAKER_PLAY % String(RadioData.station(speaker_station).get("name", "")))
	return true


func speaker_slot() -> String:
	return "" if speaker_station == "" else MusicDirector.RADIO_PREFIX + speaker_songs[speaker_i % speaker_songs.size()]


func _speaker_play() -> void:
	var md: MusicDirector = _music()
	if md != null:
		md.play(speaker_slot(), 0.6)


## Off (also on every way out of the room): the roam's own music comes back.
func speaker_off() -> void:
	if speaker_station == "":
		return
	speaker_station = ""
	speaker_songs = [] as Array[String]
	if roam != null and is_instance_valid(roam) and roam.is_inside_tree() and roam.get("cine_player") == null and roam.has_method("roam_music"):
		roam.call("roam_music")


## 4 Hz: the next song near the end of this one; something else put the roam track on (the time of day): the song again.
func _speaker_tick() -> void:
	if speaker_station == "":
		return
	var md: MusicDirector = _music()
	if md == null:
		return
	if md.slot != speaker_slot():
		_speaker_play()
		return
	var st: AudioStream = md.current_stream()
	if st == null or speaker_songs.size() < 2:
		return
	var len_s: float = st.get_length()
	if len_s > 0.0 and md.players[md.cur].playing and md.players[md.cur].get_playback_position() >= len_s - SPEAKER_ADVANCE_S:
		speaker_i = (speaker_i + 1) % speaker_songs.size()
		_speaker_play()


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


## The story director (an autoload: it outlives the free-roam scene), or null in KHÁM PHÁ CAMPUS.
func _director() -> Object:
	var sr: Variant = roam.get("story_roam") if roam != null else null
	if sr == null or not is_instance_valid(sr):
		return null
	var d: Variant = (sr as Object).get("director")
	return d as Object if d != null and is_instance_valid(d) and (d as Object).get("flags") is Dictionary else null


## The free trà đá's day: the story day (and the free day after an ending), "" in KHÁM PHÁ CAMPUS.
func fridge_key() -> String:
	var d: Object = _director()
	if d == null:
		return ""
	return "day_%d_%d" % [int(d.get("day")), int((d.get("flags") as Dictionary).get("free_days", 0))]


## The free trà đá is taken today (story: flags "fridge_day"; KHÁM PHÁ CAMPUS: this launch).
func fridge_taken() -> bool:
	var d: Object = _director()
	if d == null:
		return fridge_free
	return String((d.get("flags") as Dictionary).get("fridge_day", "")) == fridge_key()


func use_fridge() -> bool:
	if fridge_taken():
		_hint(T_FRIDGE_EMPTY)
		return true
	var d: Object = _director()
	if d == null:
		fridge_free = true
	else:
		(d.get("flags") as Dictionary)["fridge_day"] = fridge_key()
	Buffs.eat("tra_da", roam)
	_hint(T_FRIDGE_OK)
	return true


func use_window() -> bool:
	var pl: Node3D = _player()
	if pl != null and pl.has_method("set_facing"):
		pl.call("set_facing", yaw())
	_hint(T_WINDOW_NIGHT if String(roam.get("tod_preset")) == "night" else T_WINDOW_DAY)
	return true
