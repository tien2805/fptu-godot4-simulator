# File: res://scripts/progress/SidePage.gd
# The phone's tab 5 "Việc phụ" (Wave 8 stream world, spec 2026-11-17-waves-8-9-master-design.md section 11.1), in every
# mode. One row per side activity start (StorySideActivities.spots(), in that order):
#   "Đua · Nước rút Nguyễn Xiển · Hạng A · 1,9 km · chỉ ban đêm"
# (the one-word kind of the map pin, the title, the best rank from SideRecords or "chưa chơi", the straight distance from
# the player, "chỉ ban đêm" for the night-only ones) and a button "Chỉ đường" that closes the phone and draws the road
# route to the start (SideHost.guide_to); on the start being guided to the button reads "Bỏ chỉ đường".
# Registered by SideHost.attach through PhonePages (ensure()); the build function is static (the registry outlives every
# phone). No GameFX / StageManager / StoryDirector identifiers here.
class_name SidePage
extends RefCounted

const T_TITLE: String = "Việc phụ"
const T_HEAD: String = "Đã chơi %d/%d · hạng S: %d/%d"
const T_NONE: String = "Chưa có việc phụ nào ở đây."
const T_RANK: String = "Hạng %s"
const T_NEW: String = "chưa chơi"
const T_NIGHT: String = "chỉ ban đêm"
const T_GO: String = "Chỉ đường"
const T_STOP: String = "Bỏ chỉ đường"
const T_NOTE: String = "Vòng sáng ở điểm bắt đầu. Đứng vào rồi bấm [E]."
const INK := Color("#1B0F33")


static func ensure() -> void:
	if not PhonePages.has_page("side"):
		PhonePages.register("side", T_TITLE, PhonePages.ORDER["side"], build, "always")


## "1,9 km" / "350 m".
static func distance_text(m: float) -> String:
	if m < 1000.0:
		return "%d m" % int(round(m / 10.0) * 10.0)
	return ("%.1f km" % (m / 1000.0)).replace(".", ",")


## The text of one row (pos: the player's map position; INF = no distance).
static func row_text(sp: Dictionary, pos: Vector2 = Vector2(INF, INF)) -> String:
	var id: String = String(sp["id"])
	var parts: PackedStringArray = [String(StorySideActivities.MAP_LABEL.get(String(sp["kind"]), "")), String(sp["title"])]
	var b: String = String(SideRecords.best(id).get("rank", ""))
	parts.append(T_RANK % b if b != "" else T_NEW)
	if pos.x != INF:
		var at: Vector3 = sp["at"]
		parts.append(distance_text(pos.distance_to(Vector2(at.x, at.z))))
	if bool(sp["night"]):
		parts.append(T_NIGHT)
	return " · ".join(parts)


## The page's head: played and S counts over the starts.
static func head_text() -> String:
	var spots: Array[Dictionary] = StorySideActivities.spots()
	var played: int = 0
	var s_n: int = 0
	for sp: Dictionary in spots:
		var r: String = String(SideRecords.best(String(sp["id"])).get("rank", ""))
		if r != "":
			played += 1
		if r == "S":
			s_n += 1
	return T_HEAD % [played, spots.size(), s_n, spots.size()]


static func host_of(phone: StoryPhone) -> SideHost:
	var r: Node = phone.roam if phone != null else null
	if r == null or not is_instance_valid(r) or not ("side_activities" in r):
		return null
	var sa: Variant = r.get("side_activities")
	if not is_instance_valid(sa) or not (sa is Node):
		return null
	return (sa as Node).get_parent() as SideHost


static func build(list: VBoxContainer, phone: StoryPhone) -> void:
	var host: SideHost = host_of(phone)
	if host == null:
		list.add_child(_label(T_NONE, 15, Color("#B8A9D9")))
		return
	SideRecords.begin_read()   # one read of the unlock file for the head and every row
	list.add_child(_label(head_text(), 17, Color("#F1C40F")))
	var pos := Vector2(INF, INF)
	var r: Node = phone.roam
	if r != null and r.has_method("roam_position"):
		var p: Vector3 = r.call("roam_position")
		pos = Vector2(p.x, p.z)
	for sp: Dictionary in StorySideActivities.spots():
		var id: String = String(sp["id"])
		var row := VBoxContainer.new()
		row.name = "Side_" + id
		row.add_theme_constant_override("separation", 2)
		list.add_child(row)
		var col: Color = StorySideActivities.KIND_COLOR.get(String(sp["kind"]), Color.WHITE)
		row.add_child(_label(row_text(sp, pos), 15, col.lerp(Color.WHITE, 0.35)))
		var b := Button.new()
		b.name = "Guide_" + id
		b.text = T_STOP if host.guiding() == id else T_GO
		b.focus_mode = Control.FOCUS_NONE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 14)
		b.add_theme_color_override("font_color", Color("#3FF2FF"))
		b.pressed.connect(_guide.bind(phone, id))
		row.add_child(b)
	SideRecords.end_read()
	list.add_child(_label(T_NOTE, 13, Color("#B8A9D9")))


static func _guide(phone: StoryPhone, id: String) -> void:
	var host: SideHost = host_of(phone)
	if host == null:
		return
	var off: bool = host.guiding() == id
	host.guide_to("" if off else id)
	if off:
		phone.refresh()
	else:
		phone.close()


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
