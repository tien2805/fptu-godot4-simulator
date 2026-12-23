# File: res://scripts/story/StoryTravel.gd
# Getting to the story marker in story free roam (plan 2026-11-17-w7-travel.md; owner: "phải có chỉ đường dễ nhìn hơn hoặc
# đường trên map"). A child of StoryRoam; StoryRoam keeps the markers and their [E], this node adds:
#   - the beam: add_beam(marker) (called by StoryRoam._make_marker for the story marker, not for side markers) puts a
#     BEAM_H m light shaft over the pink pillar and its labels: alpha fading upward, a bright core, no depth fog (the
#     night fog ends at 550-650 m), no shadow. It hides itself while a cinematic plays or the story is busy (MarkerBeam). While it is the current target the beam grows wider and taller with the player's distance
#     (BEAM_WIDE_* / BEAM_TALL_*), so it stays a visible line from kilometres away and is the plain 70 m shaft up close;
#   - the GPS line: a RoadNav route from the player to the marker as a BikeRoute, shown by a RouteGuide (chevrons on the
#     road, the route on the radar) and on the [M] map (FreeRoam.set_map_guide). Asked for when the target changes and
#     again when the player's nearest road point is more than OFF_ROUTE_M from the line (at most every REROUTE_S). Shown
#     while the marker is farther than ARRIVE_M on the bike or FOOT_MIN_M on foot; off during missions, side activities,
#     cinematics, the call and the trip card. The turn panel of RouteGuide stays off here (set_hud_visible(false)): its
#     top-left spot belongs to the free-roam HUD layout;
#   - the known zones (TravelZones): be6 (home, always known), campus, canal. A zone is known when the player has been
#     inside it in story free roam (kept in the story save as flags "rode_<zone>"), or when the story has already taken
#     the save there (the markers of the beats before the current step). The story reaches each zone first in a stage
#     or a mission (the Day 0 race, the Day 2 chase), and those rides count: the texts say "nơi đã từng tới", never
#     "nơi đã tự chạy tới".
#   - the trip skip, a comic "xe ôm" (T5): free and opt-in. skip_state() holds the rules: story free roam with a story
#     marker, nothing running (mission, side activity, fight, cinematic, call), no wanted stars, the marker's zone already
#     known, and the marker farther than MIN_SKIP_M; a refused call says why (flash hint). Called by holding [T] for
#     HOLD_S (in story mode [T] has no other use: FreeRoam cycles the time of day with it only in free play) or from the
#     phone's "Nhiệm vụ" tab ("Gọi xe ôm tới: ..." / "Gọi xe về BE6" on a bed beat). The trip: a card for CARD_S with one
#     driver joke (JOKES, in order from a random start), the destination, the road distance and the clock before and
#     after. The arrival spots are found before the card (FreeRoam.travel_spot: a free, dry spot for the player near
#     the marker's return spot, one for the bike behind; none for the player = the trip is refused); under the card
#     FreeRoam.travel_to puts the player there with the bike parked behind,
#     and the HUD clock moves on by the trip's minutes (the story keeps the time-of-day preset; on Day 7 the 08:00
#     countdown pays the same minutes, never below its warning time). The minutes are kept in the story flags
#     (CLOCK_FLAG: [day, preset, minutes]) and count for that story day and preset only, so the clock keeps them through
#     a cinematic's preset switch and a rebuilt world, and never runs backwards within a day.
#   - the ride calls (Wave 11, RideCalls.gd): tick() feeds it; after 8 s of riding toward the marker somebody phones.
# Cost: _process sets the beam scale (one distance, no allocation); the checks run every TICK_S; RouteGuide's own
# per-frame work is its chevron pool (20 instances) and one BikeRoute.project over a PROJECT_WINDOW m window.
class_name StoryTravel
extends Node

const PINK := Color("#FF4FA3")
const BEAM_H: float = 70.0
const BEAM_R: float = 0.7
const BEAM_BASE_Y: float = 7.4                 # the beam starts above the marker's own labels ("[E]" at 6.5 m)
## Width factor = distance x this, from 1 to BEAM_WIDE_MAX: from 100 m on the beam is 1.4 % of the distance wide, a
## constant 9 pixels or so at 1600 x 900 from the game cameras, at every distance (it was a hairline at 100-200 m).
const BEAM_WIDE_PER_M: float = 1.0 / 100.0
const BEAM_WIDE_MAX: float = 40.0
const BEAM_TALL_PER_M: float = 1.0 / 150.0     # height factor, from 1 to BEAM_TALL_MAX (it clears the roofs in between)
const BEAM_ENERGY_DAY: float = 1.0             # a plain saturated pink against the day sky
const BEAM_ENERGY_NIGHT: float = 1.7           # brighter than white at night, so the glow picks it up
const BEAM_TALL_MAX: float = 4.0
const TICK_S: float = 0.25
const OFF_ROUTE_M: float = 35.0
const REROUTE_S: float = 1.5
const ARRIVE_M: float = 30.0
const FOOT_MIN_M: float = 120.0
const ROUTE_HALF_W: float = 6.0
## The chevrons of the free-roam line are wider and longer than a chase's (x: across the road, y: along it). The bike
## camera sits low behind the rider, so on a straight road every mark on the line lies behind the rider's body, and a
## 1.1 m mark 20 m ahead is 2 pixels tall: at 5.1 m wide the arms show on both sides of the rider, at 3.5 m long they are
## a dozen pixels tall. The line starts CHEV_NEAR_M ahead and is brighter than a chase's, so it reads at night too.
const CHEV_SCALE := Vector2(3.0, 3.2)
const CHEV_NEAR_M: float = 3.0
const CHEV_FULL_M: float = 7.0
const CHEV_ENERGY: float = 3.4
const PROJECT_WINDOW: float = 80.0
const MIN_ROUTE_M: float = 12.0
const GameFXScript: Script = preload("res://scripts/GameFX.gd")
# ----- trip skip -----
const HOLD_S: float = 0.8
const MIN_SKIP_M: float = 250.0
const CARD_S: float = 2.6
const CARD_IN_S: float = 0.25
const CARD_OUT_S: float = 0.35
const CARD_CUE_S: float = 1.3                  # the rimshot after the joke has been read
const CARD_CUE: String = "ba_dum_tss"          # warmed by StoryRoam (WARM)
const TRIP_M_PER_MIN: float = 400.0            # a xe ôm in town: about 24 km/h door to door
const ROAD_FACTOR: float = 1.35                # road metres per straight metre when no route is known
const TIP_MIN_M: float = 400.0
const TIP_CHECK_S: float = 1.0
const UI_LAYER: int = 60
const CLOCK_FLAG: String = "xe_om_clock"       # story flag: [day, time-of-day preset, minutes the trips added]
const TIP_FLAG: String = "xe_om_tips"          # story flag: how many times the tip toast has shown in this save
const TIP_MAX: int = 2
const T_CARD_TITLE: String = "XE ÔM TỚI RỒI"
const T_CARD_TO: String = "Tới: %s"
const T_CARD_HOME: String = "Về: BE6"
const T_CARD_FACTS: String = "%s · %s - %s · miễn phí"
const T_HOLD: String = "Đang gọi xe ôm... giữ [T]"
const T_TIP: String = "Chú xe ôm quen: nơi nào đã từng tới, giữ [T] là chú chở, miễn phí"
const T_BTN: String = "Gọi xe ôm tới: %s"
const T_BTN_HOME: String = "Gọi xe về BE6"
const T_BTN_NOTE: String = "Miễn phí. Tới nơi bạn đứng cạnh cột hồng, xe của bạn đỗ kế bên."
const R_NONE: String = "Chưa có điểm hẹn nào để gọi xe ôm"
const R_BUSY: String = "Đang dở việc, chú xe ôm không dám vô"
const R_WANTED: String = "Đang bị truy nã: chú xe ôm không dám chở, cắt đuôi trước đã"
## A guard: in real play every zone is known by the time a free ride leads to it (see TravelZones), so this line shows
## only for a state the story cannot reach by itself (an edited save, a future beat order).
const R_NEW: String = "Chú xe ôm chỉ chở tới nơi bạn đã từng tới. Tới đó một lần đã"
const R_NEAR: String = "Gần xịt rồi, đi bộ cho khỏe"
const R_NOSPOT: String = "Chỗ đó chật quá, chú xe ôm không có chỗ thả khách"
const JOKES: Array[String] = [
	"Chú xe ôm: \"Sinh viên FPT hả con? Chú chở miễn phí, học phí tụi con đóng vậy đủ khổ rồi.\"",
	"Chú chạy 80 trong hẻm, vừa chạy vừa kể chuyện thằng con thi lại Triết lần thứ tư.",
	"Chú hỏi đường bạn. Bạn hỏi lại chú. Hai chú cháu cùng mở bản đồ.",
	"Cái mũ bảo hiểm chú đưa có mùi của ba trăm hành khách trước. Bạn nín thở suốt chuyến.",
	"Chú hỏi bạn học ngành gì. Nghe xong chú nhờ sửa giùm cái điện thoại bị đơ.",
	"Chú bảo đi đường tắt. Đường tắt dài gấp đôi, nhưng ngang qua quán trà đá ngon.",
	"Suốt chuyến chú mở bolero hết cỡ. Tới nơi bạn thuộc luôn điệp khúc.",
	"Kẹt xe ở ngã tư. Chú tắt máy, mở cốp lấy bình trà đá mời bạn một ly.",
	"Chú một tay lái, một tay cầm ly cà phê muối, không đổ giọt nào. Cao thủ.",
	"Tới nơi chú không lấy tiền, chỉ xin năm sao trong lòng.",
	"Chú kể hồi trẻ chú cũng rớt môn. Giờ chú có ba căn nhà. Bạn hoang mang.",
	"Chú né ổ gà như bạn né deadline: sát nút, nhưng lần nào cũng thoát.",
	"Giữa đường trời đổ mưa. Chú rút áo mưa cánh dơi trùm cả hai chú cháu.",
	"Chú: \"Ôm chặt vô nghe con.\" Ba giây sau bạn hiểu vì sao.",
]
## The shaft: saturated pink (it must read against a pale day sky, where a white core disappears), nearly opaque over its
## whole width (a soft edge made it a hairline by day), a little brighter toward the middle, fading to nothing at the top. No pow(): a varying a hair above 1 gave pow(negative) = NaN at
## the top ring, which the glow turned into a white ball (seen in the first screenshots).
const BEAM_SHADER: String = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, blend_mix;
uniform vec4 col : source_color = vec4(1.0, 0.31, 0.64, 1.0);
uniform float energy = 1.0;
uniform float height = 70.0;
uniform float alpha = 0.95;
varying float h;
void vertex() {
	h = clamp(VERTEX.y / height + 0.5, 0.0, 1.0);
}
void fragment() {
	float c = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float core = c * c;
	float hh = clamp(h, 0.0, 1.0);
	float fade = (1.0 - hh * hh * hh) * smoothstep(0.0, 0.05, hh);
	ALBEDO = col.rgb * energy * (0.75 + 0.5 * core);
	ALPHA = clamp(alpha * fade * (0.85 + 0.15 * core), 0.0, 1.0);
}
"""

static var _beam_mesh: CylinderMesh = null
static var _beam_mat: ShaderMaterial = null

var roam: Node3D
var story: StoryRoam
var director: Node
var nav: RoadNav
var guide: RouteGuide
var calls: RideCalls                      # W11 story2: the phone rings on the way
var route: BikeRoute = null
## The beat id the route leads to ("" = no story marker) and its marker spot.
var target: String = ""
var target_dist: float = 0.0
## Routes asked for so far (tests).
var reroutes: int = 0
## true while the xe ôm card is up (the guide and the markers wait).
var traveling: bool = false
## Trips taken in this free roam, the last refusal shown, the card's joke (tests).
var trips: int = 0
var last_refusal: String = ""
var card_joke: String = ""
## false (tests): the hold does not read the real keyboard, only the key events given to _unhandled_input.
var poll_keys: bool = true
var ui: CanvasLayer
var card: Control
var hold_panel: PanelContainer
var hold_bar: ProgressBar
var _card_title: Label
var _card_joke: Label
var _card_to: Label
var _card_facts: Label
var _trip: Dictionary = {}
var _trip_t: float = 0.0
var _arrived: bool = false
var _cued: bool = false
var _t_down: bool = false
var _hold_t: float = 0.0
var _joke_i: int = -1
var _tipped: String = ""
var _tip_cd: float = 0.0
var _player: ThirdPersonController
var _bike: PlayerBike
var _goal: Vector2 = Vector2.ZERO
var _marker: Node = null
var _beam: MeshInstance3D = null
var _kw: float = -1.0
var _kh: float = -1.0
var _beam_dark: int = -1
var _s: float = 0.0
var _tick_t: float = 0.0
var _reroute_cd: float = 0.0
var _ray: PhysicsRayQueryParameters3D


func setup(r: Node3D, s: StoryRoam, d: Node) -> void:
	name = "StoryTravel"
	roam = r
	story = s
	director = d
	_player = roam.get("player")
	_bike = roam.get("bike")
	nav = RoadNav.of(roam.get("md"))
	_ray = PhysicsRayQueryParameters3D.new()
	_ray.collide_with_areas = false
	var ex: Array[RID] = []
	if _player:
		ex.append(_player.get_rid())
	if _bike:
		ex.append(_bike.get_rid())
	_ray.exclude = ex
	guide = RouteGuide.new()
	guide.name = "TravelGuide"
	add_child(guide)
	guide.setup({"path": null, "bike": _bike, "roam": roam, "s_fn": _route_s, "floor_fn": floor_at, "pos_fn": _pos, "turns": false,
		"chev_scale": CHEV_SCALE, "chev_near": CHEV_NEAR_M, "chev_full": CHEV_FULL_M, "chev_energy": CHEV_ENERGY})
	guide.set_hud_visible(false)
	calls = RideCalls.new()
	calls.setup(story, director)
	_build_ui()
	if story.phone:
		story.phone.travel = self
	if director:
		director.connect("day_changed", _on_day_changed)
	roam.call("sync_clock")   # FreeRoam set its time of day before this layer existed


# ---------------------------------------------------------------------------
# The beam
# ---------------------------------------------------------------------------
## A BEAM_H m light shaft over a marker root (a child "Beam"). With `travel` given the beam hides itself while a
## cinematic plays or the story is busy (beam_shown): an intro or a marker cinematic is staged a few metres from its marker.
static func add_beam(root: Node3D, travel: StoryTravel = null) -> MeshInstance3D:
	if _beam_mesh == null:
		_beam_mesh = CylinderMesh.new()
		_beam_mesh.top_radius = BEAM_R
		_beam_mesh.bottom_radius = BEAM_R
		_beam_mesh.height = BEAM_H
		_beam_mesh.radial_segments = 16
		_beam_mesh.rings = 1
		_beam_mesh.cap_top = false
		_beam_mesh.cap_bottom = false
		var sh := Shader.new()
		sh.code = BEAM_SHADER
		_beam_mat = ShaderMaterial.new()
		_beam_mat.shader = sh
		_beam_mat.set_shader_parameter("col", PINK)
		_beam_mat.set_shader_parameter("height", BEAM_H)
		_beam_mat.set_meta("vice_done", true)
	var b := MarkerBeam.new()
	b.travel = travel
	b.name = "Beam"
	b.mesh = _beam_mesh
	b.material_override = _beam_mat
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.position = Vector3(0.0, BEAM_BASE_Y + BEAM_H * 0.5, 0.0)
	b.extra_cull_margin = 400.0
	root.add_child(b)
	return b


## false while a cinematic plays or the story is busy (an intro, a marker cinematic, the call, the video, a side
## activity): no 70 m pink shaft in the frame then.
func beam_shown() -> bool:
	return not (story.busy or roam.get("cine_player") != null)


## The beam node: it checks beam_shown() itself, every frame and also while the tree is paused (cinematics, the call
## and the video pause it, so StoryTravel's own _process does not run then). One bool a frame, nothing allocated.
class MarkerBeam extends MeshInstance3D:
	var travel: StoryTravel = null

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		set_process(travel != null)

	func _process(_d: float) -> void:
		if not is_instance_valid(travel):
			set_process(false)
			return
		var on: bool = travel.beam_shown()
		if visible != on:
			visible = on


## The beam of the current target, its top above the ground now (tests).
func beam_height() -> float:
	return BEAM_H * _kh if _beam != null and is_instance_valid(_beam) and _kh > 0.0 else 0.0


func _scale_beam() -> void:
	if _beam == null or not is_instance_valid(_beam):
		return
	var p: Vector3 = _pos()
	var d: float = Vector2(p.x - _goal.x, p.z - _goal.y).length()
	var kw: float = clampf(d * BEAM_WIDE_PER_M, 1.0, BEAM_WIDE_MAX)
	var kh: float = clampf(d * BEAM_TALL_PER_M, 1.0, BEAM_TALL_MAX)
	if absf(kw - _kw) < 0.01 and absf(kh - _kh) < 0.01:
		return
	_kw = kw
	_kh = kh
	_beam.scale = Vector3(kw, kh, kw)
	_beam.position = Vector3(0.0, BEAM_BASE_Y + BEAM_H * 0.5 * kh, 0.0)


# ---------------------------------------------------------------------------
# The GPS line
# ---------------------------------------------------------------------------
## The player's position (the bike while riding).
func _pos() -> Vector3:
	if bool(roam.get("mounted")):
		return _bike.global_position
	return _player.global_position


## The current beat's marker ("" when it has none: a mission is running, a cinematic beat, a side marker only). Wave 9:
## during a free beat the class picked in the phone ("class:<id>", StoryRoam.pick_class), never the bed ("" unpicked).
func target_id() -> String:
	if director == null:
		return ""
	if bool(director.call("in_free_beat")):
		var cid: String = story.picked_class
		return CLASS_PREFIX + cid if cid != "" and story.classes != null and story.classes.markers.has(cid) else ""
	var id: String = String(director.get("step"))
	return id if story.marker_pos.has(id) else ""


## Wave 9: a class target's id prefix ("class:vovinam").
const CLASS_PREFIX: String = "class:"


## The marker node of target id (a beat's marker, or a class marker).
func marker_of(id: String) -> Node:
	if id.begins_with(CLASS_PREFIX):
		return story.classes.markers.get(id.substr(CLASS_PREFIX.length())) if story.classes != null else null
	return story.markers.get(id) if id != "" else null


## The map point of target id.
func goal_of(id: String) -> Vector2:
	if id.begins_with(CLASS_PREFIX):
		return story.classes.marker_pos2(id.substr(CLASS_PREFIX.length())) if story.classes != null else _goal
	return story.marker_pos.get(id, _goal)


## The phone picked another class: the next tick() takes it.
func retarget() -> void:
	_tick_t = 0.0


## false while something else owns the screen or the road: a mission, a side activity, a cinematic, the call, the trip.
func guidance_allowed() -> bool:
	if traveling or story.busy or story.mission_node != null:
		return false
	if roam.get("cine_player") != null:
		return false
	var sa: StorySideActivities = story.side_activities
	return sa == null or sa.current == null


func _process(delta: float) -> void:
	if roam == null or _player == null or _bike == null:
		return
	if _reroute_cd > 0.0:
		_reroute_cd -= delta
	if traveling:
		advance_trip(delta)
	elif _t_down:
		_advance_hold(delta)
	_tip_cd -= delta
	_tick_t -= delta
	if _tick_t <= 0.0:
		_tick_t = TICK_S
		tick()
	_scale_beam()


## The checks of every TICK_S (tests call it directly): the zone, the target, the route, the guide on or off.
func tick() -> void:
	var p: Vector3 = _pos()
	var pp := Vector2(p.x, p.z)
	note_zone(pp)
	var id: String = target_id()
	if id != target or (id != "" and marker_of(id) != _marker):
		_set_target(id)
	calls.tick(TICK_S, pp, id, pp.distance_to(_goal) if id != "" else 0.0, bool(roam.get("mounted")))
	var dark: int = 1 if RoamTraffic.is_dark_preset(String(roam.get("tod_preset"))) else 0
	if dark != _beam_dark and _beam_mat != null:
		_beam_dark = dark
		_beam_mat.set_shader_parameter("energy", BEAM_ENERGY_NIGHT if dark == 1 else BEAM_ENERGY_DAY)
	if id == "":
		_show(false)
		return
	target_dist = pp.distance_to(_goal)
	var want: bool = guidance_allowed() and target_dist > (ARRIVE_M if bool(roam.get("mounted")) else FOOT_MIN_M)
	if want and _reroute_cd <= 0.0 and (route == null or _off_route(pp)):
		_reroute(pp)
	_show(want and route != null)
	if guide.active:
		_keep_radar()
	if _tipped != id and _tip_cd <= 0.0 and target_dist > TIP_MIN_M and tips_shown() < TIP_MAX and not _screen_covered():
		_tip_cd = TIP_CHECK_S
		if bool(skip_state()["ok"]):
			# the player learns the xe ôm exists when it can be used: TIP_MAX times per save (counted in the story
			# flags), once per marker, never under the open phone or map
			_tipped = id
			(director.get("flags") as Dictionary)[TIP_FLAG] = tips_shown() + 1
			story.toast(T_TIP, "")


## How many times this save has shown the tip toast.
func tips_shown() -> int:
	return int((director.get("flags") as Dictionary).get(TIP_FLAG, 0)) if director else TIP_MAX


## true while the phone or the [M] map is open.
func _screen_covered() -> bool:
	var map: Control = roam.get("map_overlay")
	return (story.phone != null and story.phone.is_open()) or (map != null and map.visible)


func _set_target(id: String) -> void:
	target = id
	route = null
	_marker = marker_of(id)
	_beam = null
	_kw = -1.0
	_kh = -1.0
	_reroute_cd = 0.0
	guide.set_path(null)
	roam.call("set_map_guide", PackedVector2Array())
	if _marker == null:
		return
	_goal = goal_of(id)
	_beam = (_marker as Node).get_node_or_null("Beam") as MeshInstance3D


## true when the player has left the line: the nearest road point to the player (not the player, who may stand off
## the road) is farther than OFF_ROUTE_M from the route. Distances are real distances to the projected route point, not
## BikeRoute.project's signed lateral offset: that offset is about 0 on the extension of a segment, so a player riding
## straight on past a turn was never seen as off the line. A player who is still on the line but far from the last
## known progress (a rescue from the canal, the end of a cinematic, any teleport) only gets the progress found again.
func _off_route(pp: Vector2) -> bool:
	var pr: Vector2 = route.project(pp, _s, PROJECT_WINDOW)
	if route.point(pr.x).distance_to(pp) <= OFF_ROUTE_M:
		return false
	pr = route.project(pp)                       # the whole route, not only the window around _s
	if route.point(pr.x).distance_to(pp) > OFF_ROUTE_M:
		var q: Vector2 = nav.nearest(pp)
		if q.x == INF:
			return false
		pr = route.project(q)
		if route.point(pr.x).distance_to(q) > OFF_ROUTE_M:
			return true
	_s = pr.x
	return false


func _reroute(pp: Vector2) -> void:
	_reroute_cd = REROUTE_S
	reroutes += 1
	var pts: PackedVector2Array = nav.route(pp, _goal) if nav else PackedVector2Array()
	if pts.size() < 2 or RoadNav.length_of(pts) < MIN_ROUTE_M:
		route = null
		guide.set_path(null)
		roam.call("set_map_guide", PackedVector2Array())
		return
	route = BikeRoute.from_points(pts, ROUTE_HALF_W)
	_s = 0.0
	guide.set_path(route, route.length)
	roam.call("set_map_guide", pts)


func _show(on: bool) -> void:
	if guide.active != on:
		guide.set_active(on)


## Another guide (a mission's, a side activity's) takes its radar route off when it is freed: put ours back. (Ours
## going off never touches theirs: RouteGuide takes down only the route it set.)
func _keep_radar() -> void:
	var vh: ViceHUD = roam.get("vice_hud")
	if vh != null and vh.radar != null and vh.radar.guide_route.is_empty() and route != null:
		guide.set_active(true)


## RouteGuide's s_fn: the player's progress along the route (-1 without one).
func _route_s() -> float:
	if route == null or not guide.active:
		return -1.0
	var p: Vector3 = _pos()
	_s = route.project(Vector2(p.x, p.z), _s, PROJECT_WINDOW).x
	return _s


## Metres of road left to the marker (the straight distance without a route).
func route_left() -> float:
	if route == null:
		return target_dist
	return maxf(0.0, route.length - _s)


## RouteGuide's floor_fn: the road height under a chevron (null over water or with no floor).
func floor_at(p: Vector3) -> Variant:
	if not is_inside_tree() or not roam.is_inside_tree():
		return null
	_ray.from = p + Vector3(0.0, 3.0, 0.0)
	_ray.to = p - Vector3(0.0, 6.0, 0.0)
	var hit: Dictionary = roam.get_world_3d().direct_space_state.intersect_ray(_ray)
	if hit.is_empty() or (hit["normal"] as Vector3).y < 0.5 or hit.get("collider") == roam.get("water_floor"):
		return null
	return (hit["position"] as Vector3).y


# ---------------------------------------------------------------------------
# Ridden zones (the rules and the save migration are in TravelZones)
# ---------------------------------------------------------------------------
## The player is at pp now: its zone becomes known (kept in the story flags, saved with the next autosave).
func note_zone(pp: Vector2) -> void:
	if director == null:
		return
	var z: String = TravelZones.zone_at(pp)
	if z == "" or z == TravelZones.HOME:
		return
	var fl: Dictionary = director.get("flags")
	if not bool(fl.get(TravelZones.FLAG_PREFIX + z, false)):
		fl[TravelZones.FLAG_PREFIX + z] = true


# ---------------------------------------------------------------------------
# Trip skip: the xe ôm
# ---------------------------------------------------------------------------
## Whether the xe ôm can be called now: {"ok", "reason" (why not, shown to the player), "id" (the beat), "title", "bed",
## "dist" (straight metres), "road" (road metres), "minutes" (the trip on the clock)}.
func skip_state() -> Dictionary:
	var out: Dictionary = {"ok": false, "reason": R_NONE, "id": "", "title": "", "bed": false, "dist": 0.0, "road": 0.0, "minutes": 0}
	var id: String = target_id()
	if id == "":
		if traveling or story.busy or story.mission_node != null:
			out["reason"] = R_BUSY
		return out
	var b: Dictionary = {} if id.begins_with(CLASS_PREFIX) else StoryMissions.beat(id)
	out["id"] = id
	out["title"] = StoryClasses.name_of(id.substr(CLASS_PREFIX.length())) if id.begins_with(CLASS_PREFIX) else String(b.get("title", ""))
	out["bed"] = String(b.get("kind", "")) == "bed"
	var p: Vector3 = _pos()
	var goal: Vector2 = goal_of(id)
	var dist: float = Vector2(p.x, p.z).distance_to(goal)
	var road: float = route_left() if route != null and target == id else dist * ROAD_FACTOR
	out["dist"] = dist
	out["road"] = road
	out["minutes"] = clampi(ceili(road / TRIP_M_PER_MIN / 5.0) * 5, 5, 30)
	var combat: Variant = roam.get("combat")
	if not guidance_allowed() or (combat != null and bool((combat as Object).get("fight_active"))):
		out["reason"] = R_BUSY
	elif story.wanted_blocked():
		out["reason"] = R_WANTED
	elif not TravelZones.known(director.get("flags"), TravelZones.zone_at(goal), String(director.get("step"))):
		out["reason"] = R_NEW
	elif dist < MIN_SKIP_M:
		out["reason"] = R_NEAR
	else:
		out["ok"] = true
		out["reason"] = ""
	return out


## The phone button's text for a skip_state.
static func button_text(st: Dictionary) -> String:
	return T_BTN_HOME if bool(st.get("bed", false)) else T_BTN % String(st.get("title", ""))


## skip_state() plus the arrival: "plan" (FreeRoam.travel_spot: where the player and the bike will stand), found before
## the card shows. No free, dry spot within reach of the marker's return spot = refused with R_NOSPOT.
func ride_check() -> Dictionary:
	var st: Dictionary = skip_state()
	if not bool(st["ok"]):
		return st
	var plan: Dictionary = roam.call("travel_spot", arrival_xf(String(st["id"])))
	st["plan"] = plan
	if not bool(plan["ok"]):
		st["ok"] = false
		st["reason"] = R_NOSPOT
	return st


## The marker's return spot (RETURN_M from it, facing it): where a trip ends.
func arrival_xf(id: String) -> Transform3D:
	if id.begins_with(CLASS_PREFIX) and story.classes != null:
		return story.classes.return_xf(id.substr(CLASS_PREFIX.length()))   # Wave 9: beside the class marker, facing it
	var xf: Variant = story.anchor_return(String(StoryMissions.beat(id).get("anchor", "")))
	if xf is Transform3D:
		return xf
	var g: Vector2 = story.marker_pos.get(id, _goal)
	return Transform3D(Basis.IDENTITY, Vector3(g.x + StoryRoam.RETURN_M, 0.0, g.y))


## Calls the xe ôm ([T] held, the phone button). false with a flash hint when the rules refuse.
func call_ride() -> bool:
	var st: Dictionary = ride_check()
	if not bool(st["ok"]):
		last_refusal = String(st["reason"])
		roam.call("flash_hint", last_refusal)
		return false
	_begin_trip(st)
	return true


func _begin_trip(st: Dictionary) -> void:
	traveling = true
	_trip = st
	_trip_t = 0.0
	_arrived = false
	_cued = false
	_t_down = false
	hold_panel.visible = false
	if story.phone and story.phone.is_open():
		story.phone.close()
	_show(false)
	_player.controls_enabled = false
	_joke_i = (randi() % JOKES.size()) if _joke_i < 0 else (_joke_i + 1) % JOKES.size()
	card_joke = JOKES[_joke_i]
	_card_joke.text = card_joke
	_card_to.text = T_CARD_HOME if bool(st["bed"]) else T_CARD_TO % String(st["title"])
	_card_facts.text = T_CARD_FACTS % [km_text(float(st["road"])), String(roam.call("clock_text")),
		String(roam.call("clock_text", int(st["minutes"])))]
	card.modulate.a = 0.0
	card.visible = true


## The card's timeline (tests step it): fade in, the arrival under the opaque card, hold, fade out.
func advance_trip(delta: float) -> void:
	if not traveling:
		return
	_trip_t += delta
	if not _arrived and _trip_t >= CARD_IN_S:
		_arrive()
	if not _cued and _trip_t >= CARD_CUE_S:
		_cued = true
		_cue(CARD_CUE)
	card.modulate.a = clampf(minf(_trip_t / CARD_IN_S, (CARD_S - _trip_t) / CARD_OUT_S), 0.0, 1.0)
	if _trip_t >= CARD_S:
		_end_trip()


func _arrive() -> void:
	_arrived = true
	roam.call("travel_to", _trip["plan"])   # the spots were found (and the trip refused without them) before the card
	_player.controls_enabled = false   # travel_to gave the controls back: not under the card
	var minutes: int = int(_trip["minutes"])
	add_clock(minutes)
	if Day7Clock.is_day7(director):
		Day7Clock.set_remaining(director, day7_after(Day7Clock.remaining(director), minutes))
	trips += 1
	_tick_t = 0.0


## The minutes the trips have added to the clock of the time-of-day preset `tod` on the current story day (0 for any
## other day or preset: a new day or a later preset starts from the preset's own time).
func clock_offset(tod: String) -> int:
	if director == null:
		return 0
	var e: Variant = (director.get("flags") as Dictionary).get(CLOCK_FLAG)
	if e is Array and (e as Array).size() == 3 and int(e[0]) == int(director.get("day")) and String(e[1]) == tod:
		return int(e[2])
	return 0


## A trip took `minutes`: kept in the story flags for this day and preset, then shown by FreeRoam.
func add_clock(minutes: int) -> void:
	if director == null:
		return
	var tod: String = String(roam.get("tod_preset"))
	(director.get("flags") as Dictionary)[CLOCK_FLAG] = [int(director.get("day")), tod, clock_offset(tod) + maxi(0, minutes)]
	roam.call("sync_clock")


func _on_day_changed(_day: int) -> void:
	if is_instance_valid(roam):
		roam.call("sync_clock")


func _exit_tree() -> void:
	if director and is_instance_valid(director) and director.is_connected("day_changed", _on_day_changed):
		director.disconnect("day_changed", _on_day_changed)


## Day 7: the seconds left on the 08:00 countdown after a trip of `minutes`: the trip is paid in the countdown's own
## scale, but a trip alone never takes the clock below its warning time (and never adds time).
static func day7_after(rem: float, minutes: int) -> float:
	return maxf(minf(rem, Day7Clock.WARN_S), rem - float(minutes) * Day7Clock.SECS_PER_MIN)


func _end_trip() -> void:
	traveling = false
	card.visible = false
	_player.controls_enabled = not bool(roam.get("mounted"))
	_tick_t = 0.0


## One synthesized cue on the SFX bus (as StoryRoam.toast plays its cue).
func _cue(cue: String) -> void:
	if not is_inside_tree() or not StoryAudio.is_cue(cue) or not StoryAudio.ready_for([cue]):
		return
	var sp := AudioStreamPlayer.new()
	sp.bus = CinePlayer._bus("SFX")
	sp.stream = CineAudio.sfx(cue)
	add_child(sp)
	sp.play()
	sp.finished.connect(sp.queue_free)


## "5,3 km" (the Vietnamese decimal comma) or "850 m".
static func km_text(metres: float) -> String:
	if metres < 1000.0:
		return "%d m" % (int(roundf(metres / 10.0)) * 10)
	return ("%.1f km" % (metres / 1000.0)).replace(".", ",")


## Every text of the trip skip (tests: plain, no emoji or decorative symbols).
static func texts() -> Array[String]:
	var out: Array[String] = [T_CARD_TITLE, T_CARD_TO % "x", T_CARD_HOME, T_CARD_FACTS % ["5,3 km", "23:00", "23:15"], T_HOLD, T_TIP,
		T_BTN % "x", T_BTN_HOME, T_BTN_NOTE, R_NONE, R_BUSY, R_WANTED, R_NEW, R_NEAR, R_NOSPOT]
	out.append_array(JOKES)
	return out


func _advance_hold(delta: float) -> void:
	if poll_keys and not Input.is_physical_key_pressed(KEY_T):
		_t_down = false
	if not _t_down:
		hold_panel.visible = false
		return
	_hold_t += delta
	hold_bar.value = _hold_t / HOLD_S
	if _hold_t >= HOLD_S:
		_t_down = false
		hold_panel.visible = false
		call_ride()


## [T]: a press starts the hold when the xe ôm can come (else the reason shows); the release cancels it.
func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var k: InputEventKey = event
	if k.physical_keycode != KEY_T or k.echo:
		return
	if not k.pressed:
		_t_down = false
		hold_panel.visible = false
		return
	var map: Control = roam.get("map_overlay")
	if traveling or (map != null and map.visible):
		return
	get_viewport().set_input_as_handled()
	var st: Dictionary = ride_check()
	if not bool(st["ok"]):
		last_refusal = String(st["reason"])
		roam.call("flash_hint", last_refusal)
		return
	_t_down = true
	_hold_t = 0.0
	hold_bar.value = 0.0
	hold_panel.visible = true


## While the card is up no key or click reaches the game ([Esc] still pauses).
func _input(event: InputEvent) -> void:
	if not traveling:
		return
	if event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
		return
	if event is InputEventKey or event is InputEventMouseButton:
		get_viewport().set_input_as_handled()


func _build_ui() -> void:
	ui = CanvasLayer.new()
	ui.name = "TravelUI"
	ui.layer = UI_LAYER
	add_child(ui)
	# the hold pill, above the bottom hint: a HudSlots claim (bottom centre, over the key strip and the stamina bar)
	hold_panel = PanelContainer.new()
	hold_panel.name = "Hold"
	hold_panel.custom_minimum_size = Vector2(340.0, 0.0)
	hold_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hold_panel.add_theme_stylebox_override("panel", _box(PINK, Color(0.08, 0.02, 0.12, 0.9), 10, 12))
	hold_panel.visible = false
	ui.add_child(hold_panel)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 4)
	hold_panel.add_child(hv)
	hv.add_child(_label(T_HOLD, 16, Color("#FFE6F3")))
	hold_bar = ProgressBar.new()
	hold_bar.max_value = 1.0
	hold_bar.show_percentage = false
	hold_bar.custom_minimum_size = Vector2(0.0, 8.0)
	hold_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hold_bar.add_theme_stylebox_override("background", _box(Color(0, 0, 0, 0), Color(0.2, 0.1, 0.3, 0.9), 4, 0))
	hold_bar.add_theme_stylebox_override("fill", _box(Color(0, 0, 0, 0), PINK, 4, 0))
	hv.add_child(hold_bar)
	HudSlots.claim(hold_panel, HudSlots.BOTTOM_CENTER, 2, {"fit": true})
	# the trip card
	card = Control.new()
	card.name = "Card"
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.visible = false
	ui.add_child(card)
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.02, 0.09, 1.0)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(860.0, 0.0)
	panel.add_theme_stylebox_override("panel", _box(PINK, Color(0.1, 0.04, 0.17, 0.97), 16, 30))
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	panel.add_child(col)
	_card_title = _label(T_CARD_TITLE, 44, PINK)
	_card_title.add_theme_font_override("font", GameFXScript.vice_font(0.9, 0.26))
	_card_title.add_theme_constant_override("outline_size", 10)
	col.add_child(_card_title)
	_card_joke = _label("", 24, Color("#F4F1FF"))
	_card_joke.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_card_joke.custom_minimum_size = Vector2(780.0, 0.0)
	col.add_child(_card_joke)
	_card_to = _label("", 22, Color("#3FF2FF"))
	col.add_child(_card_to)
	_card_facts = _label("", 16, Color("#B8A9D9"))
	col.add_child(_card_facts)


func _box(border: Color, bg: Color, radius: int, margin: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2 if border.a > 0.0 else 0)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = margin
	sb.content_margin_right = margin
	sb.content_margin_top = margin * 0.6
	sb.content_margin_bottom = margin * 0.6
	return sb


func _label(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.06, 0.02, 0.1, 0.95))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
