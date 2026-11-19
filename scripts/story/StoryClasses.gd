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
# min(Progress.level("class.<id>") + 1, 5). The result comes back through StageManager.report_stage_result ->
# StoryDirector.on_class_result (rewards: reward_of / unlock_reward, the pay: Payouts.class_pay).
# Cost: the visibility and the label text are refreshed at 4 Hz (TICK_S) with no allocation unless a level changed.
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
	return clampi(Progress.level("class." + id), 0, MAX_LEVEL)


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
	_refresh(true)


func _exit_tree() -> void:
	Interact.clear(self)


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
	return get_node_or_null("/root/StoryDirector") if is_inside_tree() else null


## true while the markers are open: in the story during a free beat (no mission, no cinematic); always in KHÁM PHÁ.
func open_now() -> bool:
	if roam == null or roam.get("cine_player") != null:
		return false
	if story == null:
		return true
	var d: Node = _director()
	if d == null or not bool(d.call("in_free_beat")):
		return false
	return story.get("mission_node") == null and not bool(story.get("busy"))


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


## Visibility (open_now), the atrium door's day / night id in KHÁM PHÁ, and the labels when a level changed.
func _refresh(force: bool) -> void:
	var on: bool = open_now()
	var night: bool = story == null and String(roam.get("tod_preset")) == "night"
	var changed: bool = force or on != shown or night != _night
	shown = on
	_night = night
	for id: String in markers.keys():
		var m: Node3D = markers[id]
		var vis: bool = on and not (id == "lop_hoc" and night)
		if m.visible != vis:
			m.visible = vis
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


## [E] at a class marker (or the phone's "[Làm luôn]"): StoryDirector.launch_class. false with a hint when refused.
func launch(id: String) -> bool:
	var d: Node = _director()
	if d == null or roam == null:
		return false
	var w: Variant = roam.get("wanted")
	if w != null and is_instance_valid(w) and (String(w.get("state")) != "free" or int(w.get("stars")) > 0):
		roam.call("flash_hint", T_WANTED)
		return false
	if story != null and bool(d.call("in_free_beat")) and String(d.get("step")) != StoryMissions.FREE_DAY and bool(d.call("slot_used")):
		roam.call("flash_hint", T_SLOT_USED)
		return false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var xf: Transform3D = return_xf(id)
	return bool(d.call("launch_class", id, -1, xf))
