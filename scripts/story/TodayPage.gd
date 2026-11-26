# File: res://scripts/story/TodayPage.gd
# The phone's tab 2 "Hôm nay" (Wave 9 stream week, spec 5.1, 5.3, 7.5; plan 2026-11-17-w9-week.md), story only:
#
#   HÔM NAY · NGÀY 3 · CÒN 5 NGÀY
#   Tối nay: Bến container (anh Duy hẹn ở bến cạnh kênh)
#   Buổi ban ngày: CHƯA DÙNG
#   [1] ĐI HỌC   Tiết chính hôm nay: Lớp học (thưởng x1,5)
#       Vovinam · cấp 2 · mở "Phản đòn chuẩn" ở cấp 3      [Chỉ đường] [Gọi xe ôm tới lớp]
#       Đồ án · cấp 1 · làm ở nhà được                     [Làm luôn]
#   [2] NHẮN BẠN (the rows of stream allies: ally_builder)
#   [3] NGỦ TỚI TỐI                                        [Ngủ tới tối] / after the slot: [Chờ tới tối]
#   GPA tuần: 3,0 (2 buổi) · Học bổng cần 3,2 trên 4 buổi tốt nhất
#
# Outside a free beat the page says when the next slot is and keeps the GPA line. On a free day after an ending
# (StoryMissions.FREE_DAY) there is no GPA. "Chỉ đường" closes the phone and points the guidance (and the GPS line) at
# the class (StoryRoam.pick_target); "Gọi xe ôm tới lớp" does that and calls the xe ôm (StoryTravel.call_ride) under its
# rules; "[Làm luôn]" starts Đồ án within StoryClasses.HOME_M of the BE6 door. Sleep, "Làm luôn" and the xe ôm run the
# checks of the markers (blocked(): wanted stars, a mission, a side activity or the call holding the screen, a
# cinematic): the buttons are off with the reason on the page, and the handlers refuse with a hint (review S3).
# Registered through PhonePages by StoryRoam (ensure()); the build function is static. No GameFX / StageManager /
# StoryDirector identifiers here.
class_name TodayPage
extends RefCounted

const T_TITLE: String = "Hôm nay"
const T_HEAD: String = "HÔM NAY · %s"
const T_FREE_HEAD: String = "HÔM NAY · NGÀY TỰ DO %d"
const T_TONIGHT: String = "%s: %s (%s)"
const T_SLOT: String = "Buổi ban ngày: %s"
const T_UNUSED: String = "CHƯA DÙNG"
const T_NOT_NOW: String = "Buổi ban ngày tới: sáng mai, sau cảnh buổi sáng."
const T_NO_SLOT: String = "Hôm nay không có buổi ban ngày."
const T_NO_MORE: String = "Không còn buổi ban ngày nào trước phiên họp."
const T_BUSY: String = "Đang bận việc khác: xong việc đó rồi hãy làm"
const T_SLEEP_NEXT_HEAD: String = "[3] ĐI NGỦ"
const T_SLEEP_NEXT: String = "Đi ngủ (sang ngày tự do mới)"
const T_CLASS_HEAD: String = "[1] ĐI HỌC"
const T_MAIN: String = "Tiết chính hôm nay: %s (thưởng x1,5)"
const T_MAIN_ANY: String = "Tiết chính hôm nay: lớp nào cũng được (thưởng x1,5)"
const T_ROW: String = "%s · cấp %d"
const T_ROW_DONE: String = "%s · xong cấp 5"
const T_ROW_PERK: String = " · mở \"%s\""
const T_ROW_PERK_AT: String = " · mở \"%s\" ở cấp %d"
const T_ROW_HOME: String = " · làm ở nhà được"
const T_GO: String = "Chỉ đường"
const T_RIDE: String = "Gọi xe ôm tới lớp"
const T_HOME_GO: String = "Làm luôn"
const T_HOME_FAR: String = "Về gần BE6 để làm đồ án"
const T_ALLY_HEAD: String = "[2] NHẮN BẠN"
const T_ALLY_NONE: String = "Chưa hẹn được ai hôm nay."
const T_SLEEP_HEAD: String = "[3] NGỦ TỚI %s"
const T_SLEEP: String = "Ngủ tới %s"
const T_WAIT: String = "Chờ tới %s"
const T_GPA: String = "GPA tuần: %s (%d buổi) · Học bổng cần 3,2 trên 4 buổi tốt nhất"
const T_GPA_OK: String = "GPA tuần: %s (%d buổi) · đủ điều kiện học bổng"
const T_FREE_NOTE: String = "Ngày tự do: lớp học không tính GPA, học lại cấp đã qua cũng được."
const INK := Color("#1B0F33")
const PINK := Color("#FF4FA3")
const CYAN := Color("#3FF2FF")
const GOLD := Color("#F1C40F")
const TEXT := Color("#F4F1FF")
const MUTED := Color("#B8A9D9")

## Stream allies: fills the [2] NHẮN BẠN block, build(list: VBoxContainer, phone: StoryPhone) (a static function).
## Unset: one muted line.
static var ally_builder: Callable = Callable()


static func ensure() -> void:
	if not PhonePages.has_page("today"):
		PhonePages.register("today", T_TITLE, PhonePages.ORDER["today"], build, "story")


static func _story(phone: StoryPhone) -> StoryRoam:
	var r: Node = phone.roam if phone != null else null
	if r == null or not is_instance_valid(r) or not ("story_roam" in r):
		return null
	var sr: Variant = r.get("story_roam")
	return sr as StoryRoam if is_instance_valid(sr) else null


## Review S3: why the page's Ngủ / Làm luôn / Gọi xe ôm buttons are refused now, with StoryRoam.start_marker's checks
## ("" = clear): wanted stars, a mission, a side activity or the call holding the screen (HudSlots.quiet, busy), a
## cinematic.
static func blocked(phone: StoryPhone) -> String:
	var sr: StoryRoam = _story(phone)
	if sr == null:
		return ""
	if sr.wanted_blocked():
		return StoryRoam.BLOCKED_HINT
	if sr.busy or (sr.mission_node != null and is_instance_valid(sr.mission_node)) or HudSlots.quiet():
		return T_BUSY
	if sr.roam != null and sr.roam.get("cine_player") != null:
		return T_BUSY
	return ""


## A refused button: the reason as the roam's hint. true when refused.
static func _refuse(phone: StoryPhone) -> bool:
	var why: String = blocked(phone)
	if why == "":
		return false
	var sr: StoryRoam = _story(phone)
	if sr != null and sr.roam != null:
		sr.roam.call("flash_hint", why)
	return true


## The free day's evening: the bed goes on to the next free day.
static func _next_day(d: Node) -> bool:
	return String(d.get("step")) == StoryMissions.FREE_DAY and String(d.get("tod")) == "night"


static func _classes(phone: StoryPhone) -> StoryClasses:
	var sr: StoryRoam = _story(phone)
	return sr.classes if sr != null and is_instance_valid(sr.classes) else null


## "Vovinam · cấp 2 · mở "Phản đòn chuẩn" ở cấp 3" (the level played next, the next perk).
static func class_row(id: String) -> String:
	var short: String = StoryClasses.short_of(id)
	if StoryClasses.level_of(id) >= StoryClasses.MAX_LEVEL:
		return T_ROW_DONE % short
	var n: int = StoryClasses.next_level(id)
	var t: String = T_ROW % [short, n]
	var np: Array = StoryClasses.next_perk(id, n)
	if not np.is_empty():
		t += T_ROW_PERK % String(np[1]) if int(np[0]) == n else T_ROW_PERK_AT % [String(np[1]), int(np[0])]
	if bool((StoryClasses.CLASSES[id] as Dictionary).get("home", false)):
		t += T_ROW_HOME
	return t


## The GPA line ("" on a free day).
static func gpa_line(d: Node) -> String:
	if d == null or String(d.get("step")) == StoryMissions.FREE_DAY:
		return ""
	var w: Dictionary = d.get("week")
	var n: int = StoryWeek.counted_sessions(w)
	var g: String = StoryWeek.fmt_gpa(StoryWeek.gpa_so_far(w))
	return (T_GPA_OK if StoryWeek.passes(w) else T_GPA) % [g, n]


## "Buổi ban ngày: CHƯA DÙNG" / the use in words.
static func slot_line(d: Node) -> String:
	var use: String = String(d.call("slot_of"))
	return T_SLOT % (T_UNUSED if use == "" else use_text(use))


## A slot's use in words (StoryWeek.use_text).
static func use_text(use: String) -> String:
	return StoryWeek.use_text(use)


static func build(list: VBoxContainer, phone: StoryPhone) -> void:
	var d: Node = phone.director if phone != null else null
	if d == null:
		list.add_child(_label(T_NO_SLOT, 15, MUTED))
		return
	var free_day: bool = String(d.get("step")) == StoryMissions.FREE_DAY
	if free_day:
		list.add_child(_label(T_FREE_HEAD % int((d.get("flags") as Dictionary).get("free_days", 1)), 18, GOLD))
	else:
		list.add_child(_label(T_HEAD % String(d.call("day_chip_text")), 18, GOLD))
	var b: Dictionary = d.call("beat")
	var in_free: bool = bool(d.call("in_free_beat"))
	if in_free and String(b.get("tonight", "")) != "":
		var noon: bool = String(b.get("after_tod", "")) == "noon"
		list.add_child(_label(T_TONIGHT % ["Trưa nay" if noon else "Tối nay", String(b["tonight"]), String(b.get("tonight_note", ""))], 15, PINK.lerp(Color.WHITE, 0.3)))
	if not in_free:
		var day: int = int(d.get("day"))
		list.add_child(_label(T_NOT_NOW if day >= 0 and day < 6 else T_NO_MORE, 15, MUTED))
		var gl: String = gpa_line(d)
		if gl != "":
			list.add_child(_label(gl, 15, CYAN))
		return
	var used: bool = bool(d.call("slot_used"))
	list.add_child(_label(slot_line(d), 16, TEXT if not used else MUTED))
	var why: String = blocked(phone)
	if why != "":
		var bl: Label = _label(why, 14, PINK)
		bl.name = "Blocked"
		list.add_child(bl)
	var cl: StoryClasses = _classes(phone)
	# [1] the classes
	list.add_child(_label(T_CLASS_HEAD, 16, CYAN))
	var main: String = StoryWeek.main_class(int(d.get("day"))) if not free_day else ""
	if main == "*":
		list.add_child(_label(T_MAIN_ANY, 14, GOLD))
	elif main != "":
		list.add_child(_label(T_MAIN % StoryClasses.short_of(main), 14, GOLD))
	if free_day:
		list.add_child(_label(T_FREE_NOTE, 13, MUTED))
	for id: String in StoryClasses.ORDER:
		var row := VBoxContainer.new()
		row.name = "Class_" + id
		row.add_theme_constant_override("separation", 2)
		list.add_child(row)
		row.add_child(_label(class_row(id), 15, TEXT))
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		row.add_child(hb)
		var can: bool = not used or free_day
		if bool((StoryClasses.CLASSES[id] as Dictionary).get("home", false)):
			var near: bool = cl != null and cl.near_home()
			var hbtn: Button = _button(T_HOME_GO if near else T_HOME_FAR, "Home_" + id)
			hbtn.disabled = not can or not near or cl == null or why != ""
			hbtn.pressed.connect(_do_home.bind(phone, id))
			hb.add_child(hbtn)
			var gb: Button = _button(T_GO, "Guide_" + id)
			gb.disabled = cl == null
			gb.pressed.connect(_guide.bind(phone, id))
			hb.add_child(gb)
			continue
		var g: Button = _button(T_GO, "Guide_" + id)
		g.disabled = cl == null
		g.pressed.connect(_guide.bind(phone, id))
		hb.add_child(g)
		var rb: Button = _button(T_RIDE, "Ride_" + id)
		rb.disabled = not can or cl == null or why != ""
		rb.pressed.connect(_ride.bind(phone, id))
		hb.add_child(rb)
	# [2] the allies (stream allies)
	list.add_child(_label(T_ALLY_HEAD, 16, CYAN))
	if ally_builder.is_valid():
		ally_builder.call(list, phone)
	else:
		list.add_child(_label(T_ALLY_NONE, 14, MUTED))
	# [3] sleep / wait
	var until: String = "trưa" if String(b.get("after_tod", "")) == "noon" else "tối"
	var next_day: bool = _next_day(d)
	list.add_child(_label(T_SLEEP_NEXT_HEAD if next_day else T_SLEEP_HEAD % until.to_upper(), 16, CYAN))
	var sb: Button = _button(T_SLEEP_NEXT if next_day else (T_WAIT if used else T_SLEEP) % until, "Sleep")
	sb.disabled = why != ""
	sb.pressed.connect(_sleep.bind(phone))
	list.add_child(sb)
	var gl2: String = gpa_line(d)
	if gl2 != "":
		list.add_child(_label(gl2, 15, CYAN))


static func _guide(phone: StoryPhone, id: String) -> void:
	var sr: StoryRoam = _story(phone)
	var cl: StoryClasses = _classes(phone)
	if sr == null or cl == null:
		return
	sr.pick_class(id)
	phone.close()


static func _ride(phone: StoryPhone, id: String) -> void:
	var sr: StoryRoam = _story(phone)
	if sr == null or _refuse(phone):
		return
	sr.pick_class(id)
	if sr.travel != null and is_instance_valid(sr.travel):
		sr.travel.call_ride()
	if phone.is_open():
		phone.close()


static func _do_home(phone: StoryPhone, id: String) -> void:
	var cl: StoryClasses = _classes(phone)
	if cl == null or not cl.near_home() or _refuse(phone):
		return
	phone.close()
	cl.launch(id)


## [3]: sleep the slot away (the button is the confirmation) or, after the slot, wait for the night.
static func _sleep(phone: StoryPhone) -> void:
	var d: Node = phone.director
	if d == null or _refuse(phone):
		return
	phone.close()
	d.set("spawn", null)
	d.call("end_free_beat")


static func _button(text: String, name: String) -> Button:
	var b := Button.new()
	b.name = name
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 14)
	b.add_theme_color_override("font_color", CYAN)
	return b


static func _label(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", 2)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
