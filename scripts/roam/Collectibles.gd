# File: res://scripts/roam/Collectibles.gd
# The 30 lost student cards "Thẻ sinh viên thất lạc" (Wave 8 stream world, spec 2026-11-17-waves-8-9-master-design.md
# section 11.3). A RoamExtras system, in story free roam and in KHÁM PHÁ CAMPUS alike.
#   - In the world: a spinning card with a gold rim (one shared QuadMesh and ShaderMaterial; the spin and the bob are in
#     the vertex shader, so nothing runs per frame), a "THẺ SINH VIÊN" tag and a soft hum within HUM_M. One node per card
#     not found yet within BUILD_M of the player, built and freed at 1 Hz.
#   - Walking or riding through one picks it up (checked at 4 Hz on the segment the player moved, so a fast bike does not
#     skip it): Payouts.CARD through Progress.pay_once("card.cNN") (the money only after the profile remembers it), then
#     Progress.mark("card", "cNN") (the completion group "card", ProfilePage); a centre popup flips in for POP_S with the
#     name, the joke, "+25 Cóc Vàng · Thẻ 7/30". No pickup in a mission hold, a cinematic or a story mission.
#   - Returning them: every Payouts.CARDS_PER_RETURN cards, Chú Bảy at the FPTU main gate (Interact, "[E] Trả thẻ cho
#     chú Bảy") says RETURN_LINE and pays Payouts.CARD_RETURN per batch once each (pay_once "card_return.rN", then
#     [done] card_returned rN). All six batches returned: the room trophy TROPHY ("Thẻ sinh viên vàng").
#   - Finding them: with Perks.on(RADAR_PERK) (Phúc rank 2, Wave 10 allies) the cards within RADAR_M are radar blips
#     (FreeRoam.blip_sources). The phone's "Hồ sơ" page lists them by area ("BE6 và Vinhomes 4/10", build_list).
# Placement: each card's planned point (the spec table; named BE6 and campus points from BE6Site / FPTUCampusBuilder)
# goes to the nearest point, on rings RING_STEP m apart up to MAX_R m, that is at least NightRoads.CINE_CLEAR m (+1) from
# every baked cinematic stage point, at least MIN_GAP m from the cards placed before it, and on dry floor with room for a
# person (FreeRoam.free_spot_at near ground height; only the bridge deck card also tries deck heights at its own point).
# Cached per roam (positions(roam)); tests/test_collectibles.gd checks all thirty. Cards whose table point stands in a
# cinematic stage's 45 m circle therefore lie a little further out than the table says (the joke stays).
# No GameFX / StageManager / StoryDirector identifiers here (class_name scripts compile before the autoloads in tests).
class_name Collectibles
extends Node

const BUILD_M: float = 150.0
const FREE_M: float = 165.0
const PICK_M: float = 2.2
const PICK_DY: float = 3.0
const HUM_M: float = 20.0
const RADAR_M: float = 80.0
const RADAR_PERK: String = "card_radar"
const MIN_GAP: float = 40.0
const RING_STEP: int = 3
const MAX_R: int = 150
const CARD_Y: float = 1.1
const POP_S: float = 2.0
const TICK_S: float = 0.25
const BUILD_EVERY: int = 4          # ticks: 1 Hz
const GOLD := Color("#F1C40F")
const INK := Color("#1B0F33")
const TROPHY: String = "decor.the_sinh_vien_vang"
const RETURN_GROUP: String = "card_returned"
const T_RETURN: String = "Trả thẻ cho chú Bảy"
const RETURN_LINE: String = "Chú Bảy: CAM ON CHAU. DE CHU DAN LEN BANG."
const T_RETURN_PAY: String = " · +%d Cóc Vàng"
const T_TROPHY: String = "Đủ 30 thẻ! Chú Bảy tặng cúp \"Thẻ sinh viên vàng\" cho phòng."
const T_TAG: String = "THẺ SINH VIÊN"
const T_POP_HEAD: String = "THẺ SINH VIÊN THẤT LẠC"
const T_POP_PAY: String = "+%d Cóc Vàng · Thẻ %d/%d"
const T_POP_COUNT: String = "Thẻ %d/%d"
const T_AREA: String = "%s   %d/%d"
const T_UNKNOWN: String = "  ???"
const T_RETURNED: String = "Đã trả chú Bảy (cổng chính FPTU): %d/%d lần · còn %d thẻ chưa trả"
## The 30 cards (spec 11.3): [name, line, place]. place: a map Vector2 (x, z), or a named point (planned()). All names
## are invented puns (no real person).
const CARDS: Array = [
	["Lò Văn Tèo · K17", "nợ môn 9 lần, chưa bỏ cuộc", "be6_door"],
	["Trần Thị Ngủ Nướng · K18", "điểm danh hộ: 500 đồng một lần", "be6_playground"],
	["Nguyễn Văn Cày · K17", "rank Thách Đấu, GPA 1,2", "be6_bikes"],
	["Lê Thị Deadline · K18", "nộp bài lúc 23:59:59", Vector2(3824.6, -595.5)],
	["Phạm Hết Tiền · K19", "số dư: 2.000 đồng", Vector2(4046.7, -141.3)],
	["Đỗ Văn Trượt · K16", "trượt Vovinam vì trượt chân", Vector2(4079.0, -431.0)],
	["Hồ Thị Sống Ảo · K19", "9.999 tấm selfie, 0 tấm thẻ", Vector2(3568.0, -231.0)],
	["Vũ Văn Lag · K18", "wifi chung cư: 1 vạch", Vector2(3963.8, -351.7)],
	["Bùi Thị Trà Sữa · K19", "máu: 70 % trân châu", Vector2(3022.9, -391.6)],
	["Đinh Văn Ship · K17", "giao hàng nhanh hơn nộp bài", Vector2(3856.0, -662.0)],
	["Mai Văn Kẹt · K18", "kẹt xe từ kỳ 1 tới giờ", Vector2(1962.7, -83.0)],
	["Cao Thị Bolero · K16", "hát karaoke xuyên trưa", Vector2(2145.0, 150.0)],
	["Lý Văn Pô · K17", "pô xe to hơn điểm số", Vector2(2123.5, 153.5)],
	["Tô Thị Cơm Tấm · K18", "sườn bì chả, không hành", Vector2(2133.0, 231.3)],
	["Dương Văn Ngáo · K19", "đi lạc trong chính lớp mình", Vector2(2809.2, 159.7)],
	["Hà Thị Chốt Đơn · K17", "bán hàng online trong giờ học", Vector2(1942.6, -64.0)],
	["Quách Văn Gió · K18", "áo mưa bay mất, người còn đây", "deck:2133,184"],
	["Lâm Thị Hủ Tiếu · K16", "ăn sáng lúc 3 giờ chiều", Vector2(2354.8, 327.4)],
	["Kiều Văn Sửa · K17", "sửa xe giỏi hơn sửa bug", Vector2(2153.8, 369.9)],
	["Ông Thị Bà · K18", "họ Ông tên Bà, thầy cô khó gọi", Vector2(2580.2, 216.2)],
	["Phan Văn Cóc · K17", "xin vía Cóc Vàng mỗi sáng", "toad"],
	["Trương Thị Sen · K18", "rớt thẻ lúc ngắm hồ", "pond"],
	["Ngô Văn Trễ · K19", "tới lớp đúng lúc tan học", Vector2(16.1, 99.5)],
	["Châu Thị Phao · K16", "đã bỏ phao, giờ học thật", "room311"],
	["Tạ Văn Tạ · K17", "tập gym thay vì tập code", "pitch"],
	["La Thị Hét · K18", "cổ vũ to nhất khán đài", Vector2(81.5, 214.9)],
	["Huỳnh Văn Mì · K19", "ăn mì trộn 21 ngày liên tiếp", Vector2(-40.3, 6.1)],
	["Thái Văn Bug · K17", "máy em chạy được mà thầy", Vector2(-36.4, -47.7)],
	["Giang Văn Quên · K16", "bãi xe: quên chỗ đỗ từ thứ Hai", Vector2(5.3, -54.8)],
	["Mạc Thị Kệ · K16", "mặc kệ đời, vẫn qua môn", Vector2(-131.9, -29.4)],
]
## The phone list's areas: [title, first index, end index].
const AREAS: Array = [
	["BE6 và Vinhomes", 0, 10],
	["Rạch Hầm và Gò Công", 10, 20],
	["Campus FPTU", 20, 30],
]
const SHADER: String = """
shader_type spatial;
render_mode cull_disabled;
uniform vec4 rim_col : source_color = vec4(0.95, 0.77, 0.06, 1.0);
void vertex() {
	float a = TIME * 1.8 + NODE_POSITION_WORLD.x * 0.37 + NODE_POSITION_WORLD.z * 0.21;
	float c = cos(a);
	float s = sin(a);
	VERTEX = vec3(c * VERTEX.x + s * VERTEX.z, VERTEX.y + sin(TIME * 2.2 + NODE_POSITION_WORLD.z) * 0.08, -s * VERTEX.x + c * VERTEX.z);
	NORMAL = vec3(c * NORMAL.x + s * NORMAL.z, NORMAL.y, -s * NORMAL.x + c * NORMAL.z);
}
void fragment() {
	vec2 uv = UV;
	float rim = clamp(step(uv.x, 0.05) + step(0.95, uv.x) + step(uv.y, 0.08) + step(0.92, uv.y), 0.0, 1.0);
	vec3 col = vec3(0.96, 0.95, 0.9);
	if (uv.y < 0.3) { col = vec3(0.95, 0.44, 0.13); }
	if (uv.x > 0.1 && uv.x < 0.36 && uv.y > 0.4 && uv.y < 0.86) { col = vec3(0.55, 0.62, 0.74); }
	if (uv.x > 0.42 && uv.x < 0.9 && uv.y > 0.44 && uv.y < 0.86 && mod(uv.y * 12.0, 2.0) < 0.7) { col = vec3(0.25, 0.25, 0.32); }
	col = mix(col, rim_col.rgb, rim);
	ALBEDO = col;
	EMISSION = col * 0.3 + rim_col.rgb * rim * 0.9;
	METALLIC = rim * 0.6;
	ROUGHNESS = 0.4;
}
"""

static var _mesh: QuadMesh = null
static var _mat: ShaderMaterial = null
static var _hum: AudioStreamWAV = null
static var _cine: PackedVector2Array = PackedVector2Array()
static var _cine_done: bool = false
static var _placed: Array[Vector3] = []
static var _placed_for: int = 0

var roam: Node3D = null
var nodes: Dictionary = {}           # card index -> Node3D (built cards)
var popup: PanelContainer = null
var pop_lines: Array[String] = []    # tests: every popup text shown
var last_line: String = ""
var interact_id: int = 0
var _t: float = 0.0
var _ticks: int = 0
var _last_pos := Vector3(INF, INF, INF)
var _pop_t: float = 0.0
var _pop_queue: Array[String] = []


static func attach(r: Node3D) -> Node:
	if r == null or r.get("player") == null or not r.has_method("free_spot_at"):
		return null
	var c := Collectibles.new()
	c.name = "Collectibles"
	c.roam = r
	r.add_child(c)
	c._setup()
	return c


static func ensure_page() -> void:
	ProfilePage.set_detail("card", Collectibles.build_list)


func _setup() -> void:
	ensure_page()
	var src: Variant = roam.get("blip_sources")
	if src is Array:
		(src as Array).append(self)
	interact_id = Interact.add(self, booth_pos, 3.0, _return_label, return_cards, {"priority": 1})
	# the one-time work runs here, inside FreeRoam._ready under the loading card (physics queries already work there):
	# the 30 placements (10-19 ms), the shared mesh, shader and hum (8 ms), and the cards near the spawn
	positions(roam)
	_shared()
	if roam.has_method("roam_position"):
		refresh_nodes(roam.call("roam_position"))


# ---------------------------------------------------------------------------
# Data
# ---------------------------------------------------------------------------
static func card_id(i: int) -> String:
	return "c%02d" % (i + 1)


static func found(i: int) -> bool:
	return Progress.done("card", card_id(i))


static func found_count() -> int:
	return Progress.count("card")


static func returned_count() -> int:
	return Progress.count(RETURN_GROUP)


## Batches of CARDS_PER_RETURN found and not returned yet.
static func returnable() -> int:
	return maxi(0, found_count() / Payouts.CARDS_PER_RETURN - returned_count())


static func _campus_xf(r: Node) -> Transform3D:
	var v: Variant = r.get("campus_xf") if r != null else null
	return v if v is Transform3D else FPTUCampusBuilder.real_plot_transform()


## The table point of card i (map metres, y 0).
static func planned(i: int, r: Node = null) -> Vector3:
	var at: Variant = CARDS[i][2]
	if at is Vector2:
		return Vector3((at as Vector2).x, 0.0, (at as Vector2).y)
	var key: String = String(at)
	if key.begins_with("deck:"):
		var xz: PackedStringArray = key.trim_prefix("deck:").split(",")
		return Vector3(float(xz[0]), 0.0, float(xz[1]))
	var rc: Rect2 = FPTUCampusBuilder.ring_courtyard_rect()
	match key:
		"be6_door":
			return BE6Site.door() + BE6Site.fwd() * 2.0
		"be6_playground":
			return BE6Site.playground()
		"be6_bikes":
			return BE6Site.bike_rows()[0]
		"toad":   # beside the gold toad on its plinth (FPTUCampusBuilder._build_courtyard: lobby_u + 8, v0 + 7)
			return _campus_xf(r) * Vector3(FPTUCampusBuilder.lobby_u() + 8.0, 0.0, rc.position.y + 7.0 + 3.4)
		"pond":   # the lotus pond's rim on the side away from its second lobe
			var cv: float = rc.get_center().y
			return _campus_xf(r) * Vector3(rc.get_center().x + 11.0 - 9.0, 0.0, cv + 3.0)
		"pitch":   # outside the glass fence of the mini pitch, beside the Màn 4 hotspot (its centre is walled in)
			return _campus_xf(r) * (FPTUCampusBuilder.pitch_center_local()
					+ Vector3(FPTUCampusBuilder.PITCH_LEN * 0.5 + 4.0, 0.0, 3.0))
		"room311":   # the courtyard face of the module of room 311 (the EOS hotspot's spot)
			return _campus_xf(r) * Vector3(FPTUCampusBuilder.room311_center().x, 0.0, rc.position.y + 1.5)
	return Vector3.ZERO


static func cine_points() -> PackedVector2Array:
	if not _cine_done:
		_cine_done = true
		_cine = NightRoads.cine_clear_points()
	return _cine


static func near_cine(p: Vector3) -> bool:
	var q := Vector2(p.x, p.z)
	var lim: float = NightRoads.CINE_CLEAR + 1.0
	for c: Vector2 in cine_points():
		if q.distance_squared_to(c) < lim * lim:
			return true
	return false


## The 30 placed positions for this roam (computed once per roam; see the header).
static func positions(r: Node) -> Array[Vector3]:
	if r == null or not is_instance_valid(r):
		return []
	if _placed_for == r.get_instance_id() and _placed.size() == CARDS.size():
		return _placed
	_placed_for = r.get_instance_id()
	var out: Array[Vector3] = []
	for i: int in CARDS.size():
		var deck: bool = String(CARDS[i][2]).begins_with("deck:") if not (CARDS[i][2] is Vector2) else false
		out.append(place(planned(i, r), r, out, deck))
	_placed = out
	return _placed


## The nearest valid point to p (rings RING_STEP m apart); p itself (y 0) when none is found (the test reports it).
static func place(p: Vector3, r: Node, taken: Array[Vector3], deck: bool = false) -> Vector3:
	for rad: int in range(0, MAX_R + 1, RING_STEP):
		var n: int = 1 if rad == 0 else maxi(12, int(ceil(TAU * float(rad) / 3.0)))
		for k: int in n:
			var ang: float = TAU * float(k) / float(n)
			var c: Vector3 = p + Vector3(cos(ang) * float(rad), 0.0, sin(ang) * float(rad))
			if near_cine(c):
				continue
			var close: bool = false
			for t: Vector3 in taken:
				if Vector2(t.x, t.z).distance_squared_to(Vector2(c.x, c.z)) < MIN_GAP * MIN_GAP:
					close = true
					break
			if close:
				continue
			var f: Variant = _floor(c, r, deck and rad == 0)
			if f is Vector3:
				return f
	return p


static func _floor(c: Vector3, r: Node, deck: bool) -> Variant:
	var bases: Array = [0.0, 0.4, 0.8]
	if deck:
		bases = []
		for k: int in range(20, -1, -1):
			bases.append(float(k) * 0.4)
	for b: float in bases:
		var s: Variant = r.call("free_spot_at", Vector3(c.x, b, c.z), b)
		if s is Vector3:
			return s
	return null


# ---------------------------------------------------------------------------
# The world
# ---------------------------------------------------------------------------
static func _shared() -> void:
	if _mesh != null:
		return
	_mesh = QuadMesh.new()
	_mesh.size = Vector2(0.86, 0.54)
	var sh := Shader.new()
	sh.code = SHADER
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	_hum = AudioStreamWAV.new()
	var rate: int = 22050
	var data := PackedByteArray()
	data.resize(rate * 2)
	for i: int in rate:
		var t: float = float(i) / float(rate)
		var v: float = 0.22 * sin(TAU * 220.0 * t) + 0.1 * sin(TAU * 330.0 * t) * (0.6 + 0.4 * sin(TAU * 2.0 * t))
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32000.0))
	_hum.format = AudioStreamWAV.FORMAT_16_BITS
	_hum.mix_rate = rate
	_hum.stereo = false
	_hum.data = data
	_hum.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_hum.loop_begin = 0
	_hum.loop_end = rate


func _build_card(i: int, at: Vector3) -> Node3D:
	_shared()
	var root := Node3D.new()
	root.name = "Card_%s" % card_id(i)
	add_child(root)
	root.global_position = at + Vector3(0.0, CARD_Y, 0.0)
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	var tag := Label3D.new()
	tag.text = T_TAG
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.pixel_size = 0.004
	tag.font_size = 40
	tag.outline_size = 10
	tag.modulate = GOLD
	tag.outline_modulate = INK
	tag.position = Vector3(0.0, 0.62, 0.0)
	tag.visibility_range_end = 35.0
	tag.no_depth_test = false
	root.add_child(tag)
	var hum := AudioStreamPlayer3D.new()
	hum.stream = _hum
	hum.bus = WeaponAudio.bus()   # W11 sound3: World, so ducking and slow motion reach it
	hum.max_distance = HUM_M
	hum.unit_size = 3.0
	hum.volume_db = -16.0
	hum.autoplay = true
	root.add_child(hum)
	return root


func _process(delta: float) -> void:
	if _pop_t > 0.0:
		_pop_t -= delta
		if _pop_t <= 0.0 and popup != null:
			popup.visible = false
	_t -= delta
	if _t > 0.0:
		return
	_t = TICK_S
	tick()


## The 4 Hz step (tests call it): the popup queue, the pickups, and every BUILD_EVERY ticks the build / free pass.
func tick() -> void:
	if roam == null or not is_instance_valid(roam):
		return
	var p: Vector3 = roam.call("roam_position")
	_ticks += 1
	if _ticks % BUILD_EVERY == 1:
		refresh_nodes(p)
	if _pop_t <= 0.0 and not _pop_queue.is_empty() and not _busy():
		_show_pop(_pop_queue.pop_front())
	if _busy():
		_last_pos = p
		return
	var from: Vector3 = _last_pos if _last_pos.x != INF else p
	_last_pos = p
	for i: Variant in nodes.keys():
		var n: Node3D = nodes[i]
		var at: Vector3 = n.global_position - Vector3(0.0, CARD_Y, 0.0)
		if absf(at.y - p.y) > PICK_DY:
			continue
		if _seg_dist(Vector2(from.x, from.z), Vector2(p.x, p.z), Vector2(at.x, at.z)) <= PICK_M:
			pick(int(i))


func _busy() -> bool:
	if HudSlots.quiet() or roam.get("cine_player") != null:
		return true
	return roam.has_method("story_mission_active") and bool(roam.call("story_mission_active"))


static func _seg_dist(a: Vector2, b: Vector2, q: Vector2) -> float:
	var ab: Vector2 = b - a
	var l2: float = ab.length_squared()
	if l2 < 0.0001:
		return a.distance_to(q)
	var t: float = clampf((q - a).dot(ab) / l2, 0.0, 1.0)
	return (a + ab * t).distance_to(q)


## Builds the cards not found yet within BUILD_M of p and frees those past FREE_M (or found).
func refresh_nodes(p: Vector3) -> void:
	var pos: Array[Vector3] = positions(roam)
	var q := Vector2(p.x, p.z)
	for i: int in pos.size():
		var d: float = q.distance_to(Vector2(pos[i].x, pos[i].z))
		var have: bool = nodes.has(i)
		if found(i) or d > FREE_M:
			if have:
				(nodes[i] as Node).queue_free()
				nodes.erase(i)
		elif d <= BUILD_M and not have:
			nodes[i] = _build_card(i, pos[i])


## Picks card i up: pays once, marks it, frees its node, shows the popup. false when it was found already or the
## profile could not be written (the card stays).
func pick(i: int) -> bool:
	if found(i):
		return false
	var id: String = card_id(i)
	var paid: int = Progress.pay_once("card." + id, "done", {"done": Payouts.CARD}, "thẻ sinh viên")
	if paid <= 0 and Progress.paid("card." + id) == "":
		return false
	Progress.mark("card", id)
	if nodes.has(i):
		(nodes[i] as Node).queue_free()
		nodes.erase(i)
	var n: int = found_count()
	var tail: String = (T_POP_PAY % [paid, n, CARDS.size()]) if paid > 0 else (T_POP_COUNT % [n, CARDS.size()])
	var text: String = "%s\n%s\n\"%s\"\n%s" % [T_POP_HEAD, String(CARDS[i][0]), String(CARDS[i][1]), tail]
	if returnable() > 0 and n % Payouts.CARDS_PER_RETURN == 0:
		text += "\nĐủ %d thẻ: đem trả chú Bảy ở cổng chính FPTU." % Payouts.CARDS_PER_RETURN
	_pop_queue.append(text)
	if not _busy():
		_show_pop(_pop_queue.pop_front())
	return true


func _show_pop(text: String) -> void:
	pop_lines.append(text)
	last_line = text
	var hud: Node = roam.get("hud") as Node
	if hud == null:
		return
	if popup == null:
		popup = PanelContainer.new()
		popup.name = "CardPopup"
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.1, 0.05, 0.2, 0.92)
		sb.border_color = GOLD
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(10)
		sb.content_margin_left = 22.0
		sb.content_margin_right = 22.0
		sb.content_margin_top = 12.0
		sb.content_margin_bottom = 12.0
		popup.add_theme_stylebox_override("panel", sb)
		popup.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l := Label.new()
		l.name = "Text"
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 18)
		l.add_theme_color_override("font_color", Color("#F4F1FF"))
		l.add_theme_color_override("font_outline_color", INK)
		l.add_theme_constant_override("outline_size", 3)
		popup.add_child(l)
		hud.add_child(popup)
	(popup.get_node("Text") as Label).text = text
	popup.reset_size()
	var vp: Vector2 = popup.get_viewport_rect().size
	popup.position = Vector2((vp.x - popup.size.x) * 0.5, vp.y * 0.26)
	popup.pivot_offset = popup.size * 0.5
	popup.visible = true
	popup.scale = Vector2(0.05, 1.0)
	var tw: Tween = popup.create_tween()
	tw.tween_property(popup, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pop_t = POP_S


# ---------------------------------------------------------------------------
# Chú Bảy
# ---------------------------------------------------------------------------
## Where [E] reaches Chú Bảy: just inside the main gate, on free floor.
func booth_pos() -> Vector3:
	if not has_meta("booth"):
		var p: Vector3 = _campus_xf(roam) * Vector3(FPTUCampusBuilder.main_gate_local().x + 7.0, 0.0, 3.0)
		var s: Variant = roam.call("find_free_spot", p, 0.0, 6) if roam.has_method("find_free_spot") else null
		set_meta("booth", s if s is Vector3 else p)
	return get_meta("booth")


func _return_label() -> String:
	return T_RETURN if returnable() > 0 else ""


## Returns every full batch: CARD_RETURN each, once (pay_once "card_return.rN", then [done] card_returned rN). Returns
## the Cóc Vàng paid.
func return_cards() -> int:
	var total: int = 0
	var any: bool = false
	while returnable() > 0:
		var k: String = "r%d" % (returned_count() + 1)
		var n: int = Progress.pay_once("card_return." + k, "done", {"done": Payouts.CARD_RETURN}, "trả thẻ cho chú Bảy")
		if n <= 0 and Progress.paid("card_return." + k) == "":
			break   # not written: try again later
		Progress.mark(RETURN_GROUP, k)
		total += maxi(n, 0)
		any = true
	if not any:
		return 0
	var line: String = RETURN_LINE + ((T_RETURN_PAY % total) if total > 0 else "")
	if returned_count() * Payouts.CARDS_PER_RETURN >= CARDS.size():
		Progress.unlock(TROPHY)
		line += "\n" + T_TROPHY
	last_line = line
	if roam.has_method("flash_hint"):
		roam.call("flash_hint", line.replace("\n", "   "))
	return total


# ---------------------------------------------------------------------------
# Radar and the phone list
# ---------------------------------------------------------------------------
## FreeRoam.blip_sources: the cards within RADAR_M while the radar perk is on.
func blips() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not Perks.on(RADAR_PERK) or roam == null:
		return out
	var p: Vector3 = roam.call("roam_position")
	var q := Vector2(p.x, p.z)
	var pos: Array[Vector3] = positions(roam)
	var reach: float = Perks.add("collect_radar_m")   # w9-allies: Hóng hớt (Phúc 2) says how far
	reach = reach if reach > 0.0 else RADAR_M
	for i: int in pos.size():
		var c := Vector2(pos[i].x, pos[i].z)
		if not found(i) and q.distance_to(c) <= reach:
			out.append({"pos": c, "color": GOLD, "shape": "diamond"})
	return out


## ProfilePage's list for the group "card" (static: the registry outlives every phone).
static func build_list(list: VBoxContainer, _phone: StoryPhone) -> void:
	for a: Array in AREAS:
		var n: int = 0
		for i: int in range(int(a[1]), int(a[2])):
			if found(i):
				n += 1
		list.add_child(_label(T_AREA % [String(a[0]), n, int(a[2]) - int(a[1])], 14, Color("#FF4FA3")))
		for i: int in range(int(a[1]), int(a[2])):
			if found(i):
				list.add_child(_label("  %s: %s" % [String(CARDS[i][0]), String(CARDS[i][1])], 13, Color("#F4F1FF")))
		if n < int(a[2]) - int(a[1]):
			list.add_child(_label(T_UNKNOWN + " (%d thẻ chưa thấy)" % (int(a[2]) - int(a[1]) - n), 13, Color("#B8A9D9")))
	var left: int = found_count() - returned_count() * Payouts.CARDS_PER_RETURN
	list.add_child(_label(T_RETURNED % [returned_count(), CARDS.size() / Payouts.CARDS_PER_RETURN, left], 13, GOLD))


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


func _exit_tree() -> void:
	if interact_id != 0:
		Interact.remove(interact_id)
		interact_id = 0
	var src: Variant = roam.get("blip_sources") if roam != null and is_instance_valid(roam) else null
	if src is Array:
		(src as Array).erase(self)
