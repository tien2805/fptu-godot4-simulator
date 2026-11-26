# File: res://scripts/story/StoryClasses.gd
# The five classes in the world (Wave 9 stream week, spec 7.1, 7.2; plan 2026-11-17-w9-week.md): one cyan class pillar
# per class (cyan is Readability's "zone" colour; pink stays the story's) with the label
# "VÕ ĐƯỜNG VOVINAM · cấp 2/5" and "[E] Vào học", its radar blip and map pin, and its [E] through Interact (on foot,
# not while wanted).
#   class id   stage            where (FreeRoam.class_places)
#   vovinam    4 Màn 4          the pitch end toward the ring of buildings (the old Stage 4 hotspot)
#   lop_hoc    3 Màn 3          the atrium door (by day; in KHÁM PHÁ CAMPUS the same door is Đồ án at night)
#   do_an      6 Màn 6          at home, beside the BE6 lobby door; the phone's "[Làm luôn]" within HOME_M of BE6Site.door()
#   can_tin    5 Màn 5          the canteen centre
#   coi_thi    7 Extra          room 311's courtyard face
# In the story (a child of StoryRoam) the markers show only while a free beat runs (the daytime slot, or a free day after
# an ending); in KHÁM PHÁ CAMPUS (a child of FreeRoam) always, where they replace the stage hotspots of these five stages
# (Màn 1 and Màn 2 stay events). [E] runs StoryDirector.launch_class(id): the level played is next_level(id) =
# min(Progress.level("class.<id>") + 1, 5). In KHÁM PHÁ CAMPUS and on a free day after an ending, [E] at a class with a
# passed level opens the practice picker instead (spec 7.1): "[Q] / [E] cấp N/5 · [Enter] vào học · [Esc] thôi", any
# level from 1 to the next one. The result comes back through StageManager.report_stage_result ->
# StoryDirector.on_class_result (rewards: reward() / unlock_reward, the pay: Payouts.class_pay). reward() is the one
# reward table (stream class's StageShell card reads it).
# Cost: the visibility is refreshed at 4 Hz (TICK_S) with the director cached and no node lookup or string built; the
# levels and the labels are re-read only when Progress changed (its bus "changed").
# No GameFX / StageManager / StoryDirector identifiers (reached through the tree).
class_name StoryClasses
extends Node3D

const CYAN := Color("#3FF2FF")
const TICK_S: float = 0.25
const RADIUS: float = 3.0
## "[Làm luôn]" (Đồ án at home) works within this distance of BE6Site.door() (spec 7.1).
const HOME_M: float = 60.0
const MAX_LEVEL: int = 5
const ORDER: Array[String] = ["vovinam", "lop_hoc", "do_an", "can_tin", "coi_thi"]
## id -> stage (StageManager.StageID), marker title, short name, place key (FreeRoam.class_places), at home.
const CLASSES: Dictionary = {
	"vovinam": {"stage": 4, "title": "VÕ ĐƯỜNG VOVINAM", "name": "Võ đường Vovinam", "short": "Vovinam", "place": "pitch", "home": false},
	"lop_hoc": {"stage": 3, "title": "LỚP HỌC (ĐIỂM DANH)", "name": "Lớp học (điểm danh)", "short": "Lớp học", "place": "atrium", "home": false},
	"do_an": {"stage": 6, "title": "ĐỒ ÁN CAPSTONE", "name": "Đồ án Capstone", "short": "Đồ án", "place": "home", "home": true},
	"can_tin": {"stage": 5, "title": "CA PHỤ CĂN TIN", "name": "Ca phụ căn tin", "short": "Căn tin", "place": "canteen", "home": false},
	"coi_thi": {"stage": 7, "title": "TRỢ GIẢNG COI THI", "name": "Trợ giảng coi thi", "short": "Coi thi", "place": "room311", "home": false},
}
## What each level gives (spec 7.2): levels 1, 3, 5 a perk (Progress "perk.<id>_<n>"), levels 2, 4 an item for the room
## ("decor.<id>_<n>") and Cóc Vàng.
const REWARDS: Dictionary = {
	"vovinam": ["Lên đai", "poster \"Đai vàng\"", "Phản đòn chuẩn", "bao cát treo phòng", "Đòn chân số 21"],
	"lop_hoc": ["Chuyên cần", "bảng tên lớp trưởng", "Tỉnh ngủ", "đồng hồ báo thức 6 cái", "Mắt cú vọ"],
	"do_an": ["Gõ mười ngón", "bàn phím cơ", "Chạy deadline", "màn hình thứ hai", "Senior"],
	"can_tin": ["Khách quen căn tin", "tạp dề căn tin", "No lâu", "tủ lạnh mini", "Bụng thép"],
	"coi_thi": ["Tay máy vững", "thẻ giám thị", "Biên bản gọn", "camera giả gắn trần", "Uy tín phòng thi"],
}
const T_LEVEL: String = "%s · cấp %d/%d"
const T_DONE: String = "%s · xong cấp %d (học lại)"
const T_KEY: String = "[E] Vào học"
const T_HOME: String = " · ở nhà"
const T_INTERACT: String = "Vào học: %s (cấp %d/%d)"
const T_SLOT_USED: String = "Hôm nay đã dùng buổi ban ngày rồi"
const T_WANTED: String = "Đang bị truy nã: cắt đuôi rồi hãy vào lớp"
const T_GROUP: String = "Lớp học"
const GROUP_ORDER: int = 40
const T_PICK: String = "%s  ·  [Q] / [E] cấp %d/%d%s  ·  [Enter] vào học  ·  [Esc] thôi"
const T_PICK_PRACTICE: String = " (ôn lại)"
## The Progress level id of each class (no "class." + id built at 4 Hz).
const LEVEL_KEY: Dictionary = {"vovinam": "class.vovinam", "lop_hoc": "class.lop_hoc", "do_an": "class.do_an",
	"can_tin": "class.can_tin", "coi_thi": "class.coi_thi"}

var roam: Node3D = null
## StoryRoam in the story, null in KHÁM PHÁ CAMPUS.
var story: Node = null
var markers: Dictionary = {}        # class id -> Node3D (the do_an id has the home marker)
## KHÁM PHÁ CAMPUS: the atrium door's night marker (Đồ án), shown instead of lop_hoc at night.
var night_door: Node3D = null
var places: Dictionary = {}         # place key -> {"pos": Vector3, "anchor": Vector3}
var shown: bool = false
var _levels: Dictionary = {}        # class id -> the level the label shows
var _night: bool = false
var _t: float = 0.0
var _interact_ids: Array[int] = []
## StoryDirector, cached by attach (review S7).
var _dir: Node = null
var _levels_dirty: bool = true
## The practice picker (spec 7.1): its layer, panel and label, the class and level it shows, where it opened.
var picker: PanelContainer = null
var picker_label: Label = null
var pick_id: String = ""
var pick_level: int = 0
var _pick_at: Vector2 = Vector2.ZERO


# ---------------------------------------------------------------------------
# Static: levels, rewards, the completion group
# ---------------------------------------------------------------------------
## Max levels and the completion group "class" (25 = five classes x five levels; spec 4.2). Idempotent.
static func ensure() -> void:
	for id: String in ORDER:
		Progress.set_max_level("class." + id, MAX_LEVEL)
	register_groups()


static func register_groups() -> void:
	Progress.register_group("class", T_GROUP, ORDER.size() * MAX_LEVEL, GROUP_ORDER, count_levels)


## The levels passed over every class (the completion group's count).
static func count_levels() -> int:
	var n: int = 0
	for id: String in ORDER:
		n += mini(Progress.level("class." + id), MAX_LEVEL)
	return n


static func level_of(id: String) -> int:
	return clampi(Progress.level(LEVEL_KEY[id] if LEVEL_KEY.has(id) else "class." + id), 0, MAX_LEVEL)


## The level a session plays: min(level + 1, 5).
static func next_level(id: String) -> int:
	return mini(level_of(id) + 1, MAX_LEVEL)


static func stage_of(id: String) -> int:
	return int((CLASSES.get(id, {}) as Dictionary).get("stage", -1))


## The class id whose stage is stage_id ("" for none).
static func class_of_stage(stage_id: int) -> String:
	for id: String in ORDER:
		if stage_of(id) == stage_id:
			return id
	return ""


static func name_of(id: String) -> String:
	return String((CLASSES.get(id, {}) as Dictionary).get("name", id))


static func short_of(id: String) -> String:
	return String((CLASSES.get(id, {}) as Dictionary).get("short", id))


## The Progress id of level n's reward: "perk.<id>_<n>" (levels 1, 3, 5) or "decor.<id>_<n>" (2, 4).
static func reward_id(id: String, n: int) -> String:
	return ("perk.%s_%d" if n % 2 == 1 else "decor.%s_%d") % [id, n]


static func reward_name(id: String, n: int) -> String:
	var r: Array = REWARDS.get(id, [])
	return String(r[n - 1]) if n >= 1 and n <= r.size() else ""


static func is_perk_level(n: int) -> bool:
	return n % 2 == 1


## Level n's reward (review S2, the one table): {"kind": "perk" | "item", "id": reward_id, "name": reward_name}; {}
## outside 1..5 or for an unknown class.
static func reward(id: String, n: int) -> Dictionary:
	if not REWARDS.has(id) or n < 1 or n > MAX_LEVEL:
		return {}
	return {"kind": "perk" if is_perk_level(n) else "item", "id": reward_id(id, n), "name": reward_name(id, n)}


## The next perk a class gives from level `from` on: [level, name] ([] after level 5).
static func next_perk(id: String, from: int) -> Array:
	for n: int in range(maxi(from, 1), MAX_LEVEL + 1):
		if is_perk_level(n):
			return [n, reward_name(id, n)]
	return []


## Unlocks level n's reward (silent: the result card shows it). Returns its name, "" when it was owned already.
static func unlock_reward(id: String, n: int) -> String:
	if not Progress.unlock(reward_id(id, n), true):
		return ""
	return reward_name(id, n)


# ---------------------------------------------------------------------------
# The marker set
# ---------------------------------------------------------------------------
## Builds the markers under `parent` (StoryRoam in the story, FreeRoam in KHÁM PHÁ CAMPUS) for roam r.
static func attach(r: Node3D, parent: Node, story_roam: Node = null) -> StoryClasses:
	ensure()
	var c := StoryClasses.new()
	c.name = "StoryClasses"
	c.roam = r
	c.story = story_roam
	parent.add_child(c)
	c._dir = story_roam.get("director") if story_roam != null else null
	if c._dir == null and c.is_inside_tree():
		c._dir = c.get_node_or_null("/root/StoryDirector")
	c._build()
	return c


func _build() -> void:
	places = roam.call("class_places") if roam.has_method("class_places") else {}
	for id: String in ORDER:
		var pk: String = String(CLASSES[id]["place"])
		if not places.has(pk):
			continue
		markers[id] = _make_marker(id, (places[pk] as Dictionary)["pos"])
	if story == null and places.has("atrium"):
		night_door = _make_marker("do_an", (places["atrium"] as Dictionary)["pos"])
		night_door.name = "ClassMarker_do_an_night"
	for id: String in markers.keys():
		var cid: String = id
		_interact_ids.append(Interact.add(self, func() -> Variant: return _entry_pos(cid), RADIUS,
			func() -> String: return _entry_label(cid), func() -> bool: return launch(cid), {"priority": 2}))
	if night_door != null:
		_interact_ids.append(Interact.add(self, func() -> Variant: return night_door.global_position if night_door.visible else null, RADIUS,
			func() -> String: return _entry_label("do_an"), func() -> bool: return launch("do_an"), {"priority": 2}))
	var b: Node = Progress.bus()
	if b != null and not b.is_connected("changed", _on_progress_changed):
		b.connect("changed", _on_progress_changed)
	_refresh(true)


func _exit_tree() -> void:
	Interact.clear(self)
	var b: Node = Progress.bus()
	if b != null and is_instance_valid(b) and b.is_connected("changed", _on_progress_changed):
		b.disconnect("changed", _on_progress_changed)


func _on_progress_changed() -> void:
	_levels_dirty = true


func _make_marker(id: String, pos: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = "ClassMarker_" + id
	root.set_meta("class", id)
	add_child(root)
	root.global_position = pos
	var pillar := MeshInstance3D.new()
	pillar.name = "Pillar"
	var pm := CylinderMesh.new()
	pm.top_radius = 0.6
	pm.bottom_radius = 1.0
	pm.height = 4.4
	pillar.mesh = pm
	pillar.position = Vector3(0.0, 2.2, 0.0)
	pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pillar.material_override = _glow(0.3)
	root.add_child(pillar)
	var ring := MeshInstance3D.new()
	ring.name = "Ring"
	var rm := CylinderMesh.new()
	rm.top_radius = RADIUS - 0.5
	rm.bottom_radius = RADIUS - 0.5
	rm.height = 0.06
	ring.mesh = rm
	ring.position = Vector3(0.0, 0.16, 0.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.material_override = _glow(0.55)
	root.add_child(ring)
	for pair: Array in [["Title", "", 40, 5.2, Color(0.92, 1.0, 1.0)], ["Key", T_KEY, 52, 6.0, CYAN]]:
		var l := Label3D.new()
		l.name = String(pair[0])
		l.text = String(pair[1])
		l.font_size = int(pair[2])
		l.pixel_size = 0.011
		l.outline_size = 12
		l.modulate = pair[4]
		l.outline_modulate = Color(0.02, 0.06, 0.1, 0.95)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.position = Vector3(0.0, float(pair[3]), 0.0)
		MapBuilder.as_world_label(l)
		root.add_child(l)
	return root


func _glow(alpha: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(CYAN.r, CYAN.g, CYAN.b, alpha)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.emission_enabled = true
	m.emission = CYAN
	m.emission_energy_multiplier = 1.6
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## The marker's title: "VÕ ĐƯỜNG VOVINAM · cấp 2/5" (after level 5: "... · xong cấp 5 (học lại)").
static func label_text(id: String) -> String:
	var t: String = String((CLASSES.get(id, {}) as Dictionary).get("title", id))
	if level_of(id) >= MAX_LEVEL:
		t = T_DONE % [t, MAX_LEVEL]
	else:
		t = T_LEVEL % [t, next_level(id), MAX_LEVEL]
	return t + (T_HOME if bool((CLASSES.get(id, {}) as Dictionary).get("home", false)) else "")


func _director() -> Node:
	if _dir == null or not is_instance_valid(_dir):
		_dir = get_node_or_null("/root/StoryDirector") if is_inside_tree() else null
	return _dir


## true while the markers are open: in the story during a free beat (no mission, no cinematic); always in KHÁM PHÁ.
func open_now() -> bool:
	if roam == null or roam.get(&"cine_player") != null:
		return false
	if story == null:
		return true
	var d: Node = _director()
	if d == null or not bool(d.call(&"in_free_beat")):
		return false
	return story.get(&"mission_node") == null and not bool(story.get(&"busy"))


func _entry_pos(id: String) -> Variant:
	var m: Node3D = markers.get(id)
	if m == null or not m.visible:
		return null
	return m.global_position


func _entry_label(id: String) -> String:
	if not open_now():
		return ""
	return T_INTERACT % [name_of(id), next_level(id), MAX_LEVEL]


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = TICK_S
	_refresh(false)
	if picker != null and picker.visible and not _pick_still_valid():
		close_picker()


## Visibility (open_now), the atrium door's day / night id in KHÁM PHÁ, and the labels when a level changed.
func _refresh(force: bool) -> void:
	var on: bool = open_now()
	var night: bool = story == null and String(roam.get(&"tod_preset")) == "night"
	var changed: bool = force or on != shown or night != _night
	shown = on
	_night = night
	if not on and picker_open():
		close_picker()   # (a cinematic or a mission took the screen)
	var levels: bool = force or _levels_dirty
	_levels_dirty = false
	for id: String in markers.keys():
		var m: Node3D = markers[id]
		var vis: bool = on and not (id == "lop_hoc" and night)
		if m.visible != vis:
			m.visible = vis
		if not levels:
			continue
		var lv: int = next_level(id) * 10 + (1 if level_of(id) >= MAX_LEVEL else 0)
		if force or int(_levels.get(id, -1)) != lv:
			_levels[id] = lv
			(m.get_node("Title") as Label3D).text = label_text(id)
			changed = true
	if night_door != null:
		var nv: bool = on and night
		if night_door.visible != nv:
			night_door.visible = nv
		if changed:   # (no string built per tick: only when a level or the day / night changed)
			(night_door.get_node("Title") as Label3D).text = label_text("do_an").trim_suffix(T_HOME)
	if changed and roam.has_method("_sync_map_hotspots"):
		roam.call("_sync_map_hotspots")


## Radar blips of the open markers (cyan circles).
func blips() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not shown:
		return out
	for m: Node3D in _visible_markers():
		out.append({"pos": Vector2(m.global_position.x, m.global_position.z), "color": CYAN, "shape": "circle"})
	return out


## Map pins of the open markers.
func map_pins() -> Array:
	var out: Array = []
	if not shown:
		return out
	for m: Node3D in _visible_markers():
		out.append([Vector2(m.global_position.x, m.global_position.z), CYAN])
	return out


func _visible_markers() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for m: Node3D in markers.values():
		if m.visible:
			out.append(m)
	if night_door != null and night_door.visible:
		out.append(night_door)
	return out


## The map position of a class's marker (Vector2.INF when it has none).
func marker_pos2(id: String) -> Vector2:
	var m: Node3D = markers.get(id)
	if m == null:
		return Vector2.INF
	return Vector2(m.global_position.x, m.global_position.z)


## Where the player comes back after the class (and where a xe ôm trip to it ends): RETURN_M from the marker toward the
## place's anchor, on a free spot, facing the marker.
func return_xf(id: String) -> Transform3D:
	var m: Node3D = markers.get(id)
	var pos: Vector3 = m.global_position if m != null else Vector3.ZERO
	var pk: String = String((CLASSES.get(id, {}) as Dictionary).get("place", ""))
	var anchor: Vector3 = (places.get(pk, {}) as Dictionary).get("anchor", pos + Vector3(0.0, 0.0, 4.0))
	var away: Vector3 = anchor - pos
	away.y = 0.0
	away = away.normalized() if away.length_squared() > 0.001 else Vector3(0.0, 0.0, 1.0)
	var back: Vector3 = pos + away * 3.5
	if roam.has_method("find_free_spot"):
		var spot: Variant = roam.call("find_free_spot", back, back.y, 6)
		if spot is Vector3:
			back = spot
	var face: Vector3 = pos - back
	face.y = 0.0
	if face.length_squared() < 0.01:
		face = -away
	return Transform3D(Basis(Vector3.UP, atan2(-face.x, -face.z)), back)


## The player is within HOME_M of the BE6 lobby door: Đồ án can start from the phone ("[Làm luôn]").
func near_home() -> bool:
	if roam == null or not roam.has_method("roam_position"):
		return false
	var p: Vector3 = roam.call("roam_position")
	var door: Vector3 = BE6Site.door()
	return Vector2(p.x, p.z).distance_to(Vector2(door.x, door.z)) <= HOME_M


## [E] at a class marker (or the phone's "[Làm luôn]"): StoryDirector.launch_class at the next level, or, in KHÁM PHÁ
## CAMPUS and on a free day for a class with a passed level, the practice picker (spec 7.1). false with a hint when
## refused.
func launch(id: String) -> bool:
	var d: Node = _director()
	if d == null or roam == null:
		return false
	if _wanted():
		roam.call("flash_hint", T_WANTED)
		return false
	if story != null and bool(d.call("in_free_beat")) and String(d.get("step")) != StoryMissions.FREE_DAY and bool(d.call("slot_used")):
		roam.call("flash_hint", T_SLOT_USED)
		return false
	if practice_here() and level_of(id) >= 1:
		open_picker(id)
		return true
	return _go(id, -1)


func _wanted() -> bool:
	var w: Variant = roam.get("wanted")
	return w != null and is_instance_valid(w) and (String(w.get("state")) != "free" or int(w.get("stars")) > 0)


## KHÁM PHÁ CAMPUS and the free days after an ending let the player pick a passed level (spec 7.1); a story weekday
## plays the next level.
func practice_here() -> bool:
	if story == null:
		return true
	var d: Node = _director()
	return d != null and String(d.get("step")) == StoryMissions.FREE_DAY


## Starts class id at level lv (-1: the next level). The mouse shows only once the class really starts (review nit).
func _go(id: String, lv: int) -> bool:
	var d: Node = _director()
	if d == null:
		return false
	# w9-dojo: the day's first classroom class in the story starts with Màn 2's run (by path: it uses autoloads)
	var run: Script = load("res://scripts/Stage2_Parking.gd")
	if run != null and bool(run.call("run_first", id, lv, return_xf(id))):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return true
	if not bool(d.call("launch_class", id, lv, return_xf(id))):
		return false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	return true


## The practice picker for class id: one centred line, the next level first; [Q] / [E] change it within 1..next_level,
## [Enter] starts it, [Esc] closes. It closes too when the player walks off the marker, the markers close (a cinematic, a
## mission) or wanted stars come.
func open_picker(id: String) -> void:
	if picker == null:
		var layer := CanvasLayer.new()
		layer.name = "ClassPicker"
		layer.layer = 40
		add_child(layer)
		picker = PanelContainer.new()
		picker.name = "Picker"
		picker.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.02, 0.07, 0.1, 0.94)
		st.border_color = CYAN
		st.set_border_width_all(2)
		st.set_corner_radius_all(12)
		st.content_margin_left = 22
		st.content_margin_right = 22
		st.content_margin_top = 12
		st.content_margin_bottom = 12
		picker.add_theme_stylebox_override("panel", st)
		picker.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		picker.grow_horizontal = Control.GROW_DIRECTION_BOTH
		picker.grow_vertical = Control.GROW_DIRECTION_BOTH
		layer.add_child(picker)
		picker_label = Label.new()
		picker_label.add_theme_font_size_override("font_size", 20)
		picker_label.add_theme_color_override("font_color", Color(0.92, 1.0, 1.0))
		picker_label.add_theme_color_override("font_outline_color", Color(0.02, 0.06, 0.1, 0.95))
		picker_label.add_theme_constant_override("outline_size", 4)
		picker_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		picker_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		picker.add_child(picker_label)
	pick_id = id
	pick_level = next_level(id)
	var p: Vector3 = roam.call("roam_position") if roam.has_method("roam_position") else Vector3.ZERO
	_pick_at = Vector2(p.x, p.z)
	_pick_text()
	picker.visible = true


func picker_open() -> bool:
	return picker != null and picker.visible


func close_picker() -> void:
	if picker != null:
		picker.visible = false
	pick_id = ""


## Picker: level step d (+1 / -1) within 1..next_level(pick_id).
func pick_step(d: int) -> void:
	if not picker_open():
		return
	pick_level = clampi(pick_level + d, 1, next_level(pick_id))
	_pick_text()


## Picker [Enter]: the class at the picked level. false when refused (the picker closes either way).
func pick_confirm() -> bool:
	if not picker_open():
		return false
	var id: String = pick_id
	var lv: int = pick_level
	close_picker()
	if id == "" or not open_now() or _wanted():
		return false
	return _go(id, lv)


func _pick_text() -> void:
	var title: String = String((CLASSES.get(pick_id, {}) as Dictionary).get("title", pick_id))
	picker_label.text = T_PICK % [title, pick_level, MAX_LEVEL, T_PICK_PRACTICE if pick_level < next_level(pick_id) else ""]


func _pick_still_valid() -> bool:
	if pick_id == "" or not open_now() or _wanted():
		return false
	var p: Vector3 = roam.call("roam_position") if roam.has_method("roam_position") else Vector3.ZERO
	return Vector2(p.x, p.z).distance_to(_pick_at) <= RADIUS + 0.5


func _input(event: InputEvent) -> void:
	if not picker_open() or not (event is InputEventKey):
		return
	if not _pick_still_valid():
		close_picker()   # the key goes on to whoever reads it
		return
	var k: InputEventKey = event
	if not k.pressed or k.echo:
		return
	match k.physical_keycode:
		KEY_Q:
			pick_step(-1)
		KEY_E:
			pick_step(1)
		KEY_ENTER, KEY_KP_ENTER:
			pick_confirm()
		KEY_ESCAPE:
			close_picker()   # before StageManager's pause key
		_:
			return
	get_viewport().set_input_as_handled()
