# File: res://scripts/roam/RoamEvents.gd
# "Chuyện bên đường": the eight substories of free roam (Wave 10 stream world2, spec 2026-11-17-waves-8-9-master-design.md
# 11.4), a RoamExtras system. No quest board: a person with a small "..." bubble stands at a fixed spot (STORIES); within
# HOOK_R a two-line exchange types itself at the bottom of the screen (the story is then "heard": Progress [done]
# road_heard), and [E] takes it. Each play is one small mission with one gag and its own fail rule; a fail leaves the
# person where they stood, so [E] again is the retry ("Thử lại"). The first win pays once (Progress.pay_once
# "road.<id>", 1 350 CV in all) and some give a room item.
#   1 shipper      chase the shipper who dropped a parcel: he is SHIP_HEAD m down the road when you take it (he waits
#                  there up to WAIT_S for you to get on the bike); stay within CATCH_R of him for CATCH_S before his
#                  route ends. He and Tí Nẹt Pô ride x the player's Pô độ (Perks.mul("bike_top_speed"), the race
#                  rivals' rule: the perk does not buy the bar off)
#   2 ti_net_po    a drag race down the four-lane boulevard by Công viên Cầu Vồng against Tí Nẹt Pô: stop in the ring,
#                  a 3 s count (moving FALSE_M is a false start: back to the ring), cross the line first (Tí goes up to
#                  DRAG_LAUNCH late off the line, drawn per race)
#   3 tre_xe_buyt  carry the late student from the bus stop north of the campus to the FPTU gate on the pillion inside
#                  the limit (it runs from the pick-up)
#   4 to_roi       hit the "Lọ Academy" flyer man three times with the dép (WeaponDirector's "bonk") inside the limit
#                  while he weaves round the mall's plaza (NightRoads' lamp ring); after a hit he runs for it
#                  (FLYER_FLEE_K faster for FLYER_FLEE_S)
#   5 lu_di_lac    Chú Bảy (out by the road, the booth is a cinematic stage) lost Lu: find him by his barks (he is
#                  210 m east), feed him a cá viên ([E]), walk him back on foot inside the limit (on the way he
#                  stops to sniff now and then, LU_SNIFF_GAP / LU_SNIFF_S, and sits down while you ride or are more
#                  than LU_FOLLOW.y away; on Thường the limit is drawn in by the sprint perks, lu_perk())
#   6 xe_banh_mi   push the bánh mì cart down the potholed road: Màn 5's tray-balance bar (the drift that flips, the sway
#                  with speed, [Space] while stopped steadies it) x CART_K, and a pothole jolt (POTHOLE_KICK) every
#                  POTHOLE_GAP of pushing; a full tilt spills it
#   7 nguoi_doi_xe (night) carry the woman from the stop on no list to BE6 on the pillion; on arrival the seat is empty
#                  and a bus ticket lies on it ("Giảm hù dọa": she gets off, waves and walks in)
#   8 ghe_da       the uncle who owns a stone bench in Công viên Ánh Sáng (home's playground bench is 17 m from the BE6
#                  stages): a keep-up of KICKS kicks of đá cầu, [E] as the shuttle reaches the foot, the window shrinking
#                  from WINDOW[0] to WINDOW[1]
# Every person stands 45 m or more clear of the baked cinematic stages (NightRoads.cine_clear_points); the routes pass
# near some (the gate, the BE6 door), which is only a ride by.
# Gates (available()): never inside a story mission, a side activity, a cinematic, with stars, on story Day 0 or after
# the ending; never within RandomScares' shared gap of a scare (shared_ok); one story at a time. While one runs it marks
# the shared gap every tick, so the scares and the night events yield; its own mark does not hold back the next story.
# A cinematic, a mission or a side activity that starts meanwhile ends the play ("busy"). StoryRoam.busy is held while
# a play runs (the markers and the side starts wait, as for a side activity). While a cinematic plays the people hide.
# Rewards: decor.po_do (2), pet.lu (5: Lu stays by Chú Bảy, [E] pets him; lu()), decor.ve_xe_buyt (7), toy.da_cau (8).
# The phone's profile page counts the wins ("Chuyện bên đường", group "road", register_groups()).
# Cost: nothing is built until the player comes within ACTIVE_R of a spot (a person is built once, then hidden and its
# animator stopped beyond ACTIVE_R); the idle tick runs at 4 Hz. A running play steps once per frame (its mission only).
# keepout(m): [Vector2 centre, radius] discs for StreetLayer. Tests and sims: manual = true, then tick() and advance(dt);
# the bot seams are bot_push / bot_steady (the cart), kick() (đá cầu), flyer_hit() (a dép hit), feed() (Lu).
class_name RoamEvents
extends Node3D

signal story_started(id: String)
signal story_done(id: String, paid: int)
signal story_failed(id: String, why: String)

const GameFXScript = preload("res://scripts/GameFX.gd")
const TICK_S: float = 0.25
const HOOK_R: float = 12.0
const USE_R: float = 3.5
const ACTIVE_R: float = 120.0
const KEEP_R: float = 5.0
const TYPE_S: float = 1.0                 # one hook line types itself in this long
const HOOK_W: float = 600.0               # the hook panel's width: inside HudSlots' 620 px centre column
const GROUP: String = "road"
const HEARD: String = "road_heard"
const GROUP_ORDER: int = 35
const T_GROUP: String = "Chuyện bên đường"
const T_ACCEPT: String = "Nghe chuyện: %s"
const T_RETRY: String = "Thử lại: %s"
const T_PET: String = "Vuốt ve Lu"
const T_FEED: String = "Cho Lu ăn cá viên"
const T_FOOT: String = "Xuống xe đã rồi hẵng nghe chuyện."
const T_FALSE: String = "Phạm quy! Vào vạch lại."
const T_GO: String = "CHẠY!"
const CATCH_R: Array[float] = [3.0, 4.5]   # [Thường, Dễ]
const CATCH_S: float = 2.0
const SHIP_HEAD: float = 45.0
const SHIP_WEAVE: Vector2 = Vector2(1.9, 1.2)   # he weaves across his lane: this far (m) either way, at this rate (rad/s)
const WAIT_S: float = 20.0
const FALSE_M: float = 4.0
const KICKS: int = 20
const KICK_PERIOD: float = 1.1
const CART_LEN: float = 70.0
const CART_V: float = 2.2
const PICK_R: float = 6.0
const ARRIVE_R: float = 12.0
const FAR_M: float = 150.0
const LU_FOLLOW: Vector2 = Vector2(1.6, 12.0)   # Lu trots after you between these distances (farther: he sits and waits)
const LU_V: float = 8.0                   # a touch quicker than the sprint (7.5): only a sniff or the bike leaves him behind
const LU_HOME_R: float = 6.0
const FEED_R: float = 2.5
const PILLION_XF: Vector3 = Vector3(0.0, 0.35, 0.62)   # RandomScares' pillion seat
## The rule numbers: [Thường, Dễ].
const SHIP_V: Array[float] = [18.5, 12.0]
const DRAG_TOP: Array[float] = [33.0, 26.0]
const DRAG_ACC: Array[float] = [12.5, 6.5]
const DRAG_LAUNCH: float = 0.5           # Tí's launch: he goes up to this late after "go" (drawn per race)
const BUS_S: Array[float] = [32.0, 60.0]
const FLYER_S: Array[float] = [10.0, 40.0]
const FLYER_V: Array[float] = [5.2, 4.0]
const FLYER_FLEE_S: float = 2.0           # after a hit he runs for it this long ...
const FLYER_FLEE_K: Array[float] = [1.8, 1.0]   # ... this much faster
const LU_S: Array[float] = [92.0, 200.0]
const LU_PERK_K: float = 0.055          # the sprint perks buy about 2.5 % of the walk (measured): Thường draws the limit in by it
const LU_SNIFF_GAP: Vector2 = Vector2(6.0, 12.0)   # on the way home Lu stops to sniff every so often ...
const LU_SNIFF_S: Vector2 = Vector2(1.5, 3.0)      # ... for this long (go on and he is left behind: he sits)
const T_SNIFF: String = "Lu dừng lại ngửi ngửi..."
const GHOST_S: Array[float] = [52.0, 110.0]
const CART_K: Array[float] = [3.4, 1.0]    # x Màn 5's sway
const POTHOLE_GAP: Vector2 = Vector2(2.5, 5.0)     # a pothole every so often while pushing ...
const POTHOLE_KICK: Array[float] = [26.0, 10.0]    # ... jolts the tilt by up to this (60-100 %, the drift's way)
const WINDOW: Array = [[0.39, 0.26], [0.6, 0.45]]
## Màn 5's tray-balance numbers (Stage5_Canteen._process_tray), copied (the stage is not touched).
const TRAY_WALK: float = 4.3
const TRAY_SWAY: float = 22.0
const TRAY_BASE: float = 6.0
const TRAY_STEADY: float = 70.0
const TRAY_SETTLE: float = 8.0
const TRAY_FLIP: Vector2 = Vector2(0.8, 1.6)
## The eight stories. "at": the person (map x, z); "to": the play's end; "ring": the drag's
## start / the cart's start; "lost": where Lu is; "foot": the play starts on foot only; "night": only at night.
const STORIES: Array[Dictionary] = [
	{"id": "shipper", "title": "Shipper rớt hàng", "at": Vector2(3018.0, 158.0), "to": Vector2(2580.2, 216.2), "play": "chase",
		"who": "Anh shipper", "hook": ["Trời ơi, rớt cục hàng ở đâu rồi nè!", "Ê anh ơi! Hàng của anh nè!"], "pay": 150,
		"punch": "Anh shipper: Ủa em chạy theo anh chi vậy? Cục đó là cục gạch chèn bánh xe mà.",
		"npc": {"seed": 801, "female": false, "preset": "rider"}},
	{"id": "ti_net_po", "title": "Tí Nẹt Pô", "at": Vector2(2978.7, -113.4), "ring": Vector2(2970.9, -116.9), "to": Vector2(3069.3, -335.8),
		"play": "drag", "who": "Tí Nẹt Pô", "hook": ["Xe anh chạy nổi không đó? Hết đường thẳng này thôi.", "Thử là biết."], "pay": 150,
		"item": "decor.po_do", "punch": "Tí Nẹt Pô: Thua rồi... Nè, cái pô độ của em, anh giữ làm kỷ niệm đi.",
		"npc": {"seed": 802, "female": false, "preset": "student_m"}},
	{"id": "tre_xe_buyt", "title": "Trễ chuyến xe", "at": Vector2(-145.2, 574.6), "to": Vector2(16.1, 99.5), "play": "carry",
		"who": "Chị sinh viên", "hook": ["Xe buýt chạy mất rồi, em trễ thi mất...", "Lên xe đi, anh chở."], "pay": 200,
		"punch": "Chị sinh viên: Kịp rồi! À, ba em là thầy T đó. Cảm ơn anh nha!",
		"text": "Tin nhắn từ thầy T: Cảm ơn em đã chở con gái thầy. Lần này thầy không ghi tên em vào sổ.",
		"npc": {"seed": 803, "female": true, "preset": "student_f"}},
	{"id": "to_roi", "title": "Tờ rơi Lọ Academy", "at": Vector2(3651.6, -219.5), "play": "flyer", "foot": true,
		"who": "Anh phát tờ rơi", "hook": ["Lọ Academy! Học thật, đậu thật, bao đậu!", "Lại là tụi này."], "pay": 150,
		"punch": "Tờ rơi bay tung tóe. Một tờ ghi: \"Giảm 50 % cho người bị đình chỉ\".",
		"npc": {"seed": 804, "female": false, "preset": "casual"}},
	{"id": "lu_di_lac", "title": "Lu đi lạc", "at": Vector2(40.0, 150.0), "lost": Vector2(250.0, 150.0), "play": "lu", "foot": true,
		"who": "Chú Bảy", "hook": ["Con Lu đi đâu mất tiêu rồi cháu ơi...", "Để con đi tìm Lu cho chú."], "pay": 200, "item": "pet.lu",
		"punch": "Chú Bảy: Nó đi ăn đám cưới bên kia đường đó con. Coi cái bụng tròn vo kìa.",
		"npc": {"seed": 805, "female": false, "preset": "guard"}},
	{"id": "xe_banh_mi", "title": "Đẩy xe bánh mì", "at": Vector2(1944.0, -84.0), "ring": Vector2(1946.2, -76.3), "to": Vector2(1994.0, -21.0),
		"play": "cart", "foot": true, "who": "Cô bán bánh mì", "hook": ["Đẩy giùm cô qua khúc ổ gà này với con!", "Dạ, để con."],
		"pay": 150, "punch": "Cô bán bánh mì: Giỏi quá! Ổ bánh mì không này cô cho con, không nhân gì hết.",
		"npc": {"seed": 806, "female": true, "preset": "cook"}},
	{"id": "nguoi_doi_xe", "title": "Người đợi xe buýt", "at": Vector2(3859.4, 195.5), "night": true, "play": "ghost",
		"who": "Cô gái ở trạm", "hook": ["Cho tôi đi nhờ về tầng 13 BE6 được không?", "...BE6 làm gì có tầng 13."], "pay": 200,
		"item": "decor.ve_xe_buyt", "punch": "Yên sau trống trơn. Trên yên có một tấm vé xe buýt, ngày in là năm sau.",
		"soft": "Cô ấy xuống xe, vẫy tay chào rồi đi vào sảnh.", "npc": {"seed": 807, "female": true, "preset": "casual"}},
	{"id": "ghe_da", "title": "Ghế đá có chủ", "at": Vector2(3753.0, 97.0), "play": "dacau", "foot": true,
		"who": "Chú giữ ghế", "hook": ["Ghế này chú giữ từ năm 2019 rồi nha.", "Chú thách gì con cũng chơi."], "pay": 150,
		"item": "toy.da_cau", "punch": "Chú giữ ghế: Được! Ghế này của con. Quả cầu cũng cho con luôn.",
		"npc": {"seed": 808, "female": false, "preset": "casual"}},
]
const FAIL_LINE: Dictionary = {
	"lost": "Mất dấu anh shipper rồi.", "lose": "Tí Nẹt Pô về trước: \"Về độ thêm đi anh!\"",
	"time": "Hết giờ rồi.", "spill": "Xe bánh mì đổ nghiêng, bánh mì lăn đầy đường!", "miss": "Rớt cầu! Chú giữ ghế cười khà khà.",
	"far": "Đi xa quá, chuyện dang dở rồi.", "quit": "Bỏ cuộc.", "busy": "Chuyện dang dở rồi.", "bike": "Lên xe rồi thì sao đẩy.",
}
const T_HINT: Dictionary = {
	"chase": "Lên xe đuổi theo anh shipper, áp sát bên cạnh anh ấy.",
	"drag": "Vào vạch xuất phát, đứng yên chờ đếm ngược.",
	"carry": "Lên xe tới đón chị ấy rồi chở tới cổng FPTU kịp giờ thi.",
	"flyer": "Chọi dép trúng anh ta ba lần (chuột giữa chọn Dép tổ ong).",
	"lu": "Nghe tiếng sủa để tìm Lu.",
	"cart": "Giữ [W] để đẩy. Xe nghiêng thì thả ra và giữ [Space] cho vững.",
	"ghost": "Lên xe tới đón cô ấy rồi chở về BE6.",
	"dacau": "Bấm [E] đúng lúc quả cầu rơi tới chân.",
}

static var _own_mark_msec: int = -1      # the last shared-gap mark that was ours (it does not hold back our next story)
static var _bark_wav: AudioStreamWAV = null

var roam: Node3D = null
var manual: bool = false                  # tests: no _process; they call tick() and advance(dt)
var people: Array[Node3D] = []            # null until built (within ACTIVE_R)
var bubbles: Array[Label3D] = []
var spots: Array[Vector3] = []            # each person's floor spot (resolved when built)
var built: Array[bool] = []
var near_i: int = -1
var cur: int = -1                         # the story playing (-1: none)
var state: String = ""                    # the running play's phase
var t: float = 0.0
var limit: float = 0.0
var iid: int = -1
var feed_iid: int = -1
var pet_iid: int = -1
var lu_node: StoryShiba = null
var fails: Dictionary = {}                # story id -> fails this session
var toasts: Array[String] = []            # the last lines shown (tests)
var hud: CanvasLayer = null
var top_label: Label = null
var hook_panel: PanelContainer = null
var hook_a: Label = null
var hook_b: Label = null
var hook_i: int = -1
var course: DriftCourse = null
var guide: RouteGuide = null
var s_p: float = 0.0                      # the player's s on the course
var mover: Node3D = null                  # the shipper's / the rival's scooter, the flyer man, the cart
var mover_s: float = 0.0
var mover_v: float = 0.0
var hold_t: float = 0.0
var hits: int = 0
var rider: Node3D = null                  # the pillion passenger
var tilt: float = 0.0
var drift_dir: float = 1.0
var drift_t: float = 0.0
var kick_n: int = 0
var kick_t: float = 0.0                   # the shuttle's time since the last kick (it reaches the foot at KICK_PERIOD)
var fed: bool = false
var bot_push: bool = false                # sims: hold [W] / [Space] through these
var bot_steady: bool = false
var rng := RandomNumberGenerator.new()
var _tick_t: float = 0.0
var _hud_t: float = 0.0
var _hidden: bool = false
var _hold_pos := Vector2.ZERO
var _ring_node: Node3D = null
var _shuttle: Node3D = null
var _bark: AudioStreamPlayer3D = null
var _bark_t: float = 0.0
var _stumble: float = 0.0
var _flee: float = 0.0
var _launch: float = 0.0
var _sniff_t: float = 0.0
var _sniff_next: float = 0.0
var _pot_t: float = 0.0
var _proxy: Node3D = null
var _old_targets: Callable = Callable()
var _cart_from := Vector3.ZERO
var _cart_dir := Vector3.FORWARD
var _ray_q := PhysicsRayQueryParameters3D.new()


static func attach(r: Node3D) -> Node:
	if r == null or r.get("player") == null:
		return null
	var e := RoamEvents.new()
	e.name = "RoamEvents"
	e.roam = r
	r.add_child(e)
	e._setup()
	return e


## The roam's substories, or null.
static func of(r: Node) -> RoamEvents:
	if r == null:
		return null
	return r.get_node_or_null("RoamEvents") as RoamEvents


## A substory is playing in this roam (StorySideActivities.can_start waits).
static func running(r: Node) -> bool:
	var e: RoamEvents = of(r)
	return e != null and e.cur >= 0


## The profile page's group (ProfilePage asks every RoamExtras script).
static func register_groups() -> void:
	Progress.register_group(GROUP, T_GROUP, STORIES.size(), GROUP_ORDER)   # Progress counts the group itself


## Keep-out discs for StreetLayer: each person (and the bench), the drag's start ring.
static func keepout(_m: MapData) -> Array:
	var out: Array = []
	for st: Dictionary in STORIES:
		var a: Vector2 = st["at"]
		out.append([a, KEEP_R])
		if st.has("ring"):
			out.append([st["ring"] as Vector2, KEEP_R])
	return out


static func index_of(id: String) -> int:
	for i: int in STORIES.size():
		if String(STORIES[i]["id"]) == id:
			return i
	return -1


static func pay_total() -> int:
	var n: int = 0
	for st: Dictionary in STORIES:
		n += int(st["pay"])
	return n


static func done(id: String) -> bool:
	return Progress.done(GROUP, id)


static func heard(id: String) -> bool:
	return Progress.done(HEARD, id)


## No scare within the shared gap (our own mark does not count).
static func scare_ok() -> bool:
	return RandomScares.shared_ok() or RandomScares.last_any_msec == _own_mark_msec


static func _mark() -> void:
	RandomScares.mark_shared()
	_own_mark_msec = RandomScares.last_any_msec


## Lu by Chú Bảy once pet.lu is unlocked (null before, and while the story itself runs): mischief2's dogs, sound2's barks.
func lu() -> Node3D:
	if lu_node == null or not is_instance_valid(lu_node) or not Progress.has("pet.lu") or cur == index_of("lu_di_lac"):
		return null
	return lu_node


func _setup() -> void:
	register_groups()
	for i: int in STORIES.size():
		people.append(null)
		bubbles.append(null)
		spots.append(_spot_hint(i))
		built.append(false)
	iid = Interact.add(self, func() -> Variant: return spots[near_i] if near_i >= 0 else null, USE_R,
			func() -> String: return _label(near_i), func() -> void: accept(near_i), {"priority": 1})
	feed_iid = Interact.add(self, func() -> Variant: return lu_node.global_position if _feed_open() else null, FEED_R,
			func() -> String: return T_FEED, feed, {"priority": 2})
	_build_hud()
	if not roam.child_entered_tree.is_connected(_on_roam_child):
		roam.child_entered_tree.connect(_on_roam_child)


## Wave 11 (world2 M2): a cut pauses the tree, so tick() never sees roam.cine_player; the CinePlayer entering the roam
## hides the people (and Lu, the bubbles, the hook) at once, inside play_cinematic. The next tick after it shows them.
func _on_roam_child(n: Node) -> void:
	if not (n is CinePlayer):
		return
	_hidden = true
	_tick_t = 0.0
	near_i = -1
	_hide_hook()
	for i: int in people.size():
		if built[i] and i != cur and people[i] != null and is_instance_valid(people[i]):
			people[i].visible = false
	if lu_node != null and is_instance_valid(lu_node):
		lu_node.visible = false


## Where story i's person stands before the floor is known.
func _spot_hint(i: int) -> Vector3:
	var a: Vector2 = STORIES[i]["at"]
	return Vector3(a.x, 0.0, a.y)


## Builds story i's person on free floor (once, when the player first comes near).
func _build_person(i: int) -> void:
	built[i] = true
	var p: Vector3 = spots[i]
	var fy: Variant = floor_at(Vector3(p.x, 0.0, p.z), 30.0, 40.0)
	p.y = float(fy) if fy != null else p.y
	if roam.has_method("find_free_spot"):
		var s: Variant = roam.call("find_free_spot", p, p.y, 4)
		if s is Vector3:
			p = s
	spots[i] = p
	var st: Dictionary = STORIES[i]
	var n: Dictionary = st["npc"]
	var fig: Node3D = CharacterBuilder.build({"seed": int(n["seed"]), "female": bool(n["female"]), "preset": String(n["preset"]),
		"name": "Road_%s" % String(st["id"])})
	add_child(fig)
	fig.global_position = p
	fig.rotation.y = _face_yaw(i)
	CharacterBuilder.set_speed(fig, 0.0)
	if String(st["id"]) == "ghe_da":
		_bench(p, fig.rotation.y)
		CharacterBuilder.play(fig, "sit")
	people[i] = fig
	var b := Label3D.new()
	b.name = "Bubble"
	b.text = "..."
	b.font_size = 64
	b.outline_size = 14
	b.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	b.position = Vector3(0.0, 2.25, 0.0)
	fig.add_child(b)
	bubbles[i] = b
	if String(st["id"]) == "lu_di_lac" and Progress.has("pet.lu"):
		_place_lu_home()


## Faces the nearest road.
func _face_yaw(i: int) -> float:
	var nav: RoadNav = _nav()
	var a := Vector2(spots[i].x, spots[i].z)
	var q: Vector2 = nav.nearest(a) if nav else a
	var dir := Vector3(q.x - a.x, 0.0, q.y - a.y)
	if dir.length() < 0.1:
		return 0.0
	return atan2(-dir.x, -dir.z)


func _nav() -> RoadNav:
	var md: Variant = roam.get("md")
	return RoadNav.of(md if md is MapData else MapData.load_default())


# ---------------------------------------------------------------------------
# The idle tick: the people near, the bubbles, the hook; while a play runs, the scare gap
# ---------------------------------------------------------------------------
func _process(delta: float) -> void:
	if manual:
		return
	if cur >= 0:
		advance(delta)
	_tick_t -= delta
	if _tick_t > 0.0:
		return
	_tick_t = TICK_S
	tick()


## The 4 Hz step (tests call it): the people within ACTIVE_R are built and shown (hidden in a cinematic); the nearest
## open story within HOOK_R types its exchange and takes the [E]; a running play marks the scare gap.
func tick() -> void:
	var cine: bool = roam.get("cine_player") != null
	_hidden = cine
	var pp: Vector3 = _focus_pos()
	var night: bool = String(roam.get("tod_preset")) == "night"
	if cur >= 0:
		_mark()
	near_i = -1
	var best: float = HOOK_R
	for i: int in STORIES.size():
		var st: Dictionary = STORIES[i]
		var d: float = Vector2(pp.x - spots[i].x, pp.z - spots[i].z).length()
		var show: bool = d < ACTIVE_R and not cine and (night or not bool(st.get("night", false)))
		if String(st["id"]) == "nguoi_doi_xe" and done(String(st["id"])):
			show = false
		if show and not built[i]:
			_build_person(i)
		if built[i] and i != cur:
			people[i].visible = show
			people[i].process_mode = Node.PROCESS_MODE_INHERIT if show else Node.PROCESS_MODE_DISABLED
		if lu_node and String(st["id"]) == "lu_di_lac" and cur != i:
			lu_node.visible = show
			lu_node.process_mode = Node.PROCESS_MODE_INHERIT if show else Node.PROCESS_MODE_DISABLED
		var open: bool = show and available(i)
		if built[i]:
			bubbles[i].visible = open
		if open and d < best:
			best = d
			near_i = i
	if near_i >= 0 and hook_i != near_i:
		_show_hook(near_i)
	elif near_i < 0 and hook_i >= 0:
		_hide_hook()


## Story i can be heard and taken now: not won yet, its hour, nothing else running, no scare within the shared gap.
func available(i: int) -> bool:
	var st: Dictionary = STORIES[i]
	if done(String(st["id"])) or cur >= 0 or _busy():
		return false
	if bool(st.get("night", false)) and String(roam.get("tod_preset")) != "night":
		return false
	return scare_ok()


func _busy() -> bool:
	if ZoneRules.busy(roam, false):
		return true
	var sr: Variant = roam.get("story_roam")
	if sr is Object and is_instance_valid(sr) and bool((sr as Object).get("busy")):
		return true
	var sa: Variant = roam.get("side_activities")
	if sa is StorySideActivities and is_instance_valid(sa):
		var s: StorySideActivities = sa
		if s.story != null and not s.story_active():
			return true   # the story is over (the ending runs)
		if s.story_active() and int(s.director.get("day")) < 1:
			return true   # story Day 0: no free-roam extras
	var w: Variant = roam.get("wanted")
	return w is WantedDirector and is_instance_valid(w) and ((w as WantedDirector).stars > 0 or String((w as WantedDirector).state) != "free")


func _focus() -> Node3D:
	if roam == null:
		return null
	return (roam.get("bike") if bool(roam.get("mounted")) else roam.get("player")) as Node3D


func _focus_pos() -> Vector3:
	var f: Node3D = _focus()
	return f.global_position if f else Vector3(INF, 0.0, INF)


func _mounted() -> bool:
	return bool(roam.get("mounted"))


func _label(i: int) -> String:
	if i < 0:
		return ""
	var title: String = String(STORIES[i]["title"])
	return (T_RETRY if int(fails.get(String(STORIES[i]["id"]), 0)) > 0 else T_ACCEPT) % title


func _show_hook(i: int) -> void:
	hook_i = i
	var st: Dictionary = STORIES[i]
	hook_a.text = "%s: %s" % [String(st["who"]), String(st["hook"][0])]
	hook_b.text = "Bạn: %s" % String(st["hook"][1])
	hook_panel.visible = true
	if is_inside_tree() and not manual:
		hook_a.visible_ratio = 0.0
		hook_b.visible_ratio = 0.0
		var tw: Tween = create_tween()
		tw.tween_property(hook_a, "visible_ratio", 1.0, TYPE_S)
		tw.tween_property(hook_b, "visible_ratio", 1.0, TYPE_S)
	else:
		hook_a.visible_ratio = 1.0
		hook_b.visible_ratio = 1.0
	Progress.mark(HEARD, String(st["id"]))


func _hide_hook() -> void:
	hook_i = -1
	if hook_panel:
		hook_panel.visible = false


# ---------------------------------------------------------------------------
# Accept, win, lose
# ---------------------------------------------------------------------------
## [E] at story i (or a test / sim): starts its play. false when it cannot start now.
func accept(i: int) -> bool:
	if i < 0 or i >= STORIES.size() or not available(i):
		return false
	var st: Dictionary = STORIES[i]
	if bool(st.get("foot", false)) and _mounted():
		_toast(T_FOOT)
		return false
	if not built[i]:
		_build_person(i)
	cur = i
	t = 0.0
	limit = 0.0
	state = "run"
	hits = 0
	hold_t = 0.0
	fed = false
	s_p = 0.0
	rng.seed = Time.get_ticks_usec()
	Progress.mark(HEARD, String(st["id"]))
	_hide_hook()
	bubbles[i].visible = false
	_set_story_busy(true)
	_mark()
	call("_begin_" + String(st["play"]))
	_toast(String(T_HINT.get(String(st["play"]), "")))
	story_started.emit(String(st["id"]))
	_hud_text()
	return true


func _win() -> void:
	if cur < 0:
		return
	var st: Dictionary = STORIES[cur]
	var id: String = String(st["id"])
	var first: bool = not done(id)
	Progress.mark(GROUP, id)
	var paid: int = Progress.pay_once("road." + id, "done", {"done": int(st["pay"])}, String(st["title"]))
	if first and st.has("item"):
		Progress.unlock(String(st["item"]))
	_toast(punch_line(id))
	if st.has("text"):
		_toast(String(st["text"]))
	_end_play()
	if id == "lu_di_lac":
		_place_lu_home()
	story_done.emit(id, paid)


## The win line ("Giảm hù dọa" softens the woman at the stop).
static func punch_line(id: String) -> String:
	var st: Dictionary = STORIES[index_of(id)]
	if st.has("soft") and StoryUtil.reduce_scares():
		return String(st["soft"])
	return String(st["punch"])


func _lose(why: String) -> void:
	if cur < 0:
		return
	var id: String = String(STORIES[cur]["id"])
	fails[id] = int(fails.get(id, 0)) + 1
	_toast(String(FAIL_LINE.get(why, FAIL_LINE["quit"])))
	_end_play()
	story_failed.emit(id, why)


## Gives the running play up ([Backspace], a test).
func quit() -> void:
	_lose("quit")


func _end_play() -> void:
	var i: int = cur
	var play: String = String(STORIES[i]["play"]) if i >= 0 else ""
	cur = -1
	state = ""
	_set_story_busy(false)
	if guide and is_instance_valid(guide):
		guide.queue_free()
	guide = null
	course = null
	for n: Node3D in [mover if play != "flyer" else null, rider, _shuttle, _proxy]:
		if n and is_instance_valid(n):
			n.queue_free()
	mover = null
	rider = null
	_shuttle = null
	_proxy = null
	_free_ring()
	if _bark and is_instance_valid(_bark):
		_bark.queue_free()
	_bark = null
	if _old_targets.is_valid():
		var wd: Variant = roam.get("weapons")
		if wd is WeaponDirector and is_instance_valid(wd):
			(wd as WeaponDirector).targets_fn = _old_targets
		_old_targets = Callable()
	var pl: Variant = roam.get("player")
	if pl is ThirdPersonController and play in ["cart", "dacau"]:
		(pl as ThirdPersonController).controls_enabled = true
	if play == "lu" and lu_node and is_instance_valid(lu_node) and not Progress.has("pet.lu"):
		lu_node.queue_free()
		lu_node = null
	if i >= 0 and people[i] != null:
		people[i].global_position = spots[i]
		people[i].rotation.y = _face_yaw(i)
		CharacterBuilder.set_speed(people[i], 0.0)
		people[i].visible = not _hidden
	if top_label:
		top_label.visible = false


func _set_story_busy(on: bool) -> void:
	var sr: Variant = roam.get("story_roam")
	if sr is Object and is_instance_valid(sr) and "busy" in (sr as Object):
		(sr as Object).set("busy", on)


func _toast(text: String) -> void:
	if text == "":
		return
	toasts.append(text)
	if toasts.size() > 6:
		toasts.remove_at(0)
	var sr: Variant = roam.get("story_roam")
	if sr is Object and is_instance_valid(sr) and (sr as Object).has_method("toast"):
		(sr as Object).call("toast", text, "")
	elif roam.has_method("flash_hint"):
		roam.call("flash_hint", text)


# ---------------------------------------------------------------------------
# The running play (one step per frame while it runs)
# ---------------------------------------------------------------------------
func advance(dt: float) -> void:
	if cur < 0:
		return
	if ZoneRules.busy(roam, false):
		_lose("busy")
		return
	t += dt
	call("_step_" + String(STORIES[cur]["play"]), dt)
	if cur >= 0 and limit > 0.0 and t > limit:
		_lose("time")
	if cur >= 0:
		_hud_t -= dt
		if _hud_t <= 0.0:
			_hud_t = 0.1
			_hud_text()


func _k(a: Array[float]) -> float:
	return float(Difficulty.pick(a[0], a[1]))


func time_left() -> float:
	return maxf(0.0, limit - t) if limit > 0.0 else 0.0


func _hud_text() -> void:
	if top_label == null or cur < 0:
		return
	var st: Dictionary = STORIES[cur]
	var line: String = String(st["title"]).to_upper()
	if limit > 0.0:
		line += "   Còn %s" % SideRace.time_text(time_left())
	var rest: String = ""
	match String(st["play"]):
		"chase":
			rest = "Chờ bạn lên xe" if state == "wait" else "Cách %d m · áp sát %.1f/%.0f s" % [int(_focus_pos().distance_to(mover.global_position)), hold_t, CATCH_S]
		"drag":
			match state:
				"count":
					rest = "Đếm ngược %d" % ceili(maxf(0.0, -t))
				"go":
					rest = "Còn %d m tới ngã ba" % int(maxf(0.0, course.length - s_p))
				_:
					rest = "Vào vạch xuất phát"
		"carry", "ghost":
			rest = "Đón khách" if state == "pick" else "Còn %d m" % int(maxf(0.0, course.length - s_p))
		"flyer":
			rest = "Trúng %d/3" % hits
		"lu":
			rest = (("Lu đang ngửi ngửi" if _sniff_t > 0.0 else "Lu theo bạn") + " · cách chú Bảy %d m" % int(lu_node.global_position.distance_to(spots[cur]))) if fed else "Tiếng sủa: %s" % _bark_word()
		"cart":
			rest = "Thăng bằng %d %% · còn %d m" % [100 - int(absf(tilt)), int(maxf(0.0, CART_LEN - mover_s))]
		"dacau":
			rest = "%d/%d cú" % [kick_n, KICKS]
	top_label.text = line + "   " + rest
	top_label.visible = true


func texts() -> Array[String]:
	return [top_label.text if top_label and top_label.visible else "", hook_a.text if hook_panel.visible else "",
		hook_b.text if hook_panel.visible else ""]


# --- 1 shipper: the chase --------------------------------------------------
func _begin_chase() -> void:
	course = _road_course(Vector2(spots[cur].x, spots[cur].z), STORIES[cur]["to"])
	mover = _scooter(true)
	mover_s = minf(SHIP_HEAD, course.length * 0.2)
	mover_v = 0.0
	_place_on(mover, course, mover_s, 1.4, true)
	people[cur].visible = false
	state = "run" if _mounted() else "wait"


func _step_chase(dt: float) -> void:
	if state == "wait":
		if _mounted() or t >= WAIT_S:
			state = "run"
		return
	var vt: float = minf(_k(SHIP_V) * Perks.mul("bike_top_speed"), course.speed_at(mover_s + 10.0) * 0.75)
	mover_v = move_toward(mover_v, vt, dt * 4.0)
	mover_s += mover_v * dt
	_place_on(mover, course, mover_s, 1.4 + sin(t * SHIP_WEAVE.y) * SHIP_WEAVE.x)
	if mover_s >= course.length:
		_lose("lost")
		return
	var d: float = _focus_pos().distance_to(mover.global_position)
	if d > FAR_M * 1.6:
		_lose("lost")
		return
	hold_t = minf(CATCH_S, hold_t + dt) if _mounted() and d <= _k(CATCH_R) else maxf(0.0, hold_t - dt * 2.0)
	if hold_t >= CATCH_S:
		_win()


# --- 2 drag: the race to the junction -------------------------------------
func _begin_drag() -> void:
	course = _road_course(STORIES[cur]["ring"], STORIES[cur]["to"])
	mover = _scooter(false)
	mover_s = 0.0
	mover_v = 0.0
	_place_on(mover, course, 0.0, -1.8, true)
	_ring(course.world(0.0, 1.5))
	people[cur].visible = false


func ring_pos() -> Vector2:
	return course.world(0.0, 1.5) if course else Vector2.INF


func _step_drag(dt: float) -> void:
	var fp3: Vector3 = _focus_pos()
	var fp := Vector2(fp3.x, fp3.z)
	match state:
		"run":
			var bike: Node = roam.get("bike")
			if _mounted() and fp.distance_to(ring_pos()) < 4.0 and absf(float(bike.get("current_speed_ms"))) < 2.0:
				state = "count"
				t = -3.0
				_hold_pos = fp
			elif fp.distance_to(ring_pos()) > FAR_M * 1.3:
				_lose("far")
		"count":
			if fp.distance_to(_hold_pos) > FALSE_M or not _mounted():
				state = "run"
				t = 0.0
				_toast(T_FALSE)
				return
			if t >= 0.0:
				state = "go"
				t = 0.0
				_launch = rng.randf_range(0.0, DRAG_LAUNCH) if not Difficulty.easy else DRAG_LAUNCH
				_free_ring()
				_toast(T_GO)
		"go":
			var pk: float = Perks.mul("bike_top_speed")
			if t >= _launch:
				mover_v = minf(_k(DRAG_TOP) * pk, mover_v + _k(DRAG_ACC) * dt)   # the Pô độ is top speed only, his too
			mover_s += mover_v * dt
			_place_on(mover, course, minf(mover_s, course.length), -1.8)
			s_p = course.project_near(fp, s_p).x
			if s_p >= course.length - 1.0:
				_win()
			elif mover_s >= course.length:
				_lose("lose")
			elif fp.distance_to(course.point(s_p)) > 40.0:
				_lose("far")


# --- 3 bus and 7 ghost: the pillion ride ----------------------------------
func _begin_carry() -> void:
	_begin_ride(STORIES[cur]["to"])


func _begin_ghost() -> void:
	var d: Vector3 = BE6Site.door()
	_begin_ride(Vector2(d.x, d.z))


func _begin_ride(to: Vector2) -> void:
	course = _road_course(Vector2(spots[cur].x, spots[cur].z), to)
	state = "pick"


## The ride's time limit (it runs from the pick-up).
func ride_limit() -> float:
	return _k(GHOST_S) if String(STORIES[cur]["play"]) == "ghost" else _k(BUS_S)


func _step_carry(dt: float) -> void:
	_step_ride(dt)


func _step_ghost(dt: float) -> void:
	_step_ride(dt)


func _step_ride(_dt: float) -> void:
	var fp: Vector3 = _focus_pos()
	if state == "pick":
		t = 0.0
		if _mounted() and fp.distance_to(spots[cur]) < PICK_R:
			_seat_rider()
			state = "ride"
			limit = ride_limit()
			_start_guide()
		elif fp.distance_to(spots[cur]) > FAR_M:
			_lose("far")
		return
	s_p = course.project_near(Vector2(fp.x, fp.z), s_p).x
	if _mounted() and Vector2(fp.x, fp.z).distance_to(course.point(course.length)) < ARRIVE_R:
		if String(STORIES[cur]["play"]) == "ghost":
			_ghost_arrive()
		_win()


func _seat_rider() -> void:
	var bike: Node3D = roam.get("bike") as Node3D
	var n: Dictionary = STORIES[cur]["npc"]
	rider = CharacterBuilder.build({"seed": int(n["seed"]), "female": bool(n["female"]), "preset": String(n["preset"]), "name": "Pillion"})
	bike.add_child(rider)
	rider.position = PILLION_XF
	rider.rotation = Vector3.ZERO
	CharacterBuilder.set_speed(rider, 0.0)
	CharacterBuilder.play(rider, "sit")
	people[cur].visible = false


## On arrival at BE6: the empty seat and the ticket, or ("Giảm hù dọa") she gets off, waves and walks into the lobby.
func _ghost_arrive() -> void:
	var bike: Node3D = roam.get("bike") as Node3D
	if StoryUtil.reduce_scares():
		var n: Dictionary = STORIES[cur]["npc"]
		var w: Node3D = CharacterBuilder.build({"seed": int(n["seed"]), "female": bool(n["female"]), "preset": String(n["preset"]), "name": "GhostWalk"})
		add_child(w)
		w.global_position = bike.global_position + bike.global_basis.x * 1.2
		var door: Vector3 = BE6Site.door()
		w.rotation.y = atan2(-(door.x - w.global_position.x), -(door.z - w.global_position.z))
		CharacterBuilder.play(w, "wave", 1.0)
		var tw: Tween = w.create_tween()
		tw.tween_interval(1.0)
		tw.tween_callback(func() -> void: CharacterBuilder.set_speed(w, 1.4))
		tw.tween_property(w, "global_position", Vector3(door.x, w.global_position.y, door.z), 4.0)
		tw.tween_callback(w.queue_free)
		return
	var tk := MeshInstance3D.new()
	tk.name = "BusTicket"
	tk.mesh = _box(Vector3(0.12, 0.01, 0.07))
	tk.material_override = _mat(Color("#F5E6B3"))
	bike.add_child(tk)
	tk.position = PILLION_XF + Vector3(0.0, 0.2, 0.0)
	get_tree().create_timer(8.0).timeout.connect(tk.queue_free)


func _start_guide() -> void:
	var bike: Node = roam.get("bike")
	if course == null or not (bike is PlayerBike) or not is_inside_tree():
		return
	guide = RouteGuide.new()
	guide.name = "RoadStoryGuide"
	add_child(guide)
	guide.setup({"path": course, "bike": bike, "roam": roam, "s_fn": func() -> float: return s_p, "end_s": course.length,
		"floor_fn": floor_at})
	guide.set_active(true)


# --- 4 flyer: the dép ------------------------------------------------------
func _begin_flyer() -> void:
	limit = _k(FLYER_S)
	mover = people[cur]
	mover_s = 0.0
	_stumble = 0.0
	_flee = 0.0
	var wd: Variant = roam.get("weapons")
	if wd is WeaponDirector and is_instance_valid(wd):
		_old_targets = (wd as WeaponDirector).targets_fn
		(wd as WeaponDirector).targets_fn = _flyer_targets


func _flyer_targets() -> Array:
	var out: Array = _old_targets.call() if _old_targets.is_valid() else []
	if cur >= 0 and mover and is_instance_valid(mover):
		if _proxy == null or not is_instance_valid(_proxy):
			_proxy = FlyerTarget.new()
			_proxy.name = "FlyerTarget"
			(_proxy as FlyerTarget).events = self
			add_child(_proxy)
		_proxy.global_position = mover.global_position
		out.append(_proxy)
	return out


## A dép hit on the flyer man (FlyerTarget.take_hit "bonk", or a sim's modelled throw). false while he still stumbles.
func flyer_hit() -> bool:
	if cur < 0 or String(STORIES[cur]["play"]) != "flyer" or _stumble > 0.0:
		return false
	hits += 1
	_stumble = 0.4
	_flee = FLYER_FLEE_S
	CharacterBuilder.play(mover, "flinch", 0.5)
	var wd: Variant = roam.get("weapons")
	if wd is WeaponDirector and is_instance_valid(wd) and (wd as WeaponDirector).fx:
		(wd as WeaponDirector).fx.burst("dust", mover.global_position + Vector3(0.0, 1.3, 0.0), Vector3.UP, 0.6)
	if hits >= 3:
		var pool: FxPool = FxPool.find(get_tree())   # Wave 11: confetti is the pool's (CineFX has no such burst)
		if pool:
			pool.spawn("confetti", mover.global_position + Vector3(0.0, 1.3, 0.0), Vector3.UP, 1.0)
		_win()
	return true


func _step_flyer(dt: float) -> void:
	_stumble = maxf(0.0, _stumble - dt)
	var c: Vector3 = spots[cur]
	var pp: Vector3 = _focus_pos()
	if Vector2(pp.x - c.x, pp.z - c.z).length() > FAR_M * 0.6:
		_lose("far")
		return
	if _stumble > 0.0:
		CharacterBuilder.set_speed(mover, 0.0)
		return
	_flee = maxf(0.0, _flee - dt)
	var v: float = _k(FLYER_V) * (_k(FLYER_FLEE_K) if _flee > 0.0 else 1.0)
	mover_s += v * dt / 11.0
	# a figure-eight round the plaza (13 x 7 m) with a weave
	var a: float = mover_s
	var p := Vector3(c.x + sin(a) * 13.0, c.y, c.z + sin(a * 2.0) * 7.0 + sin(t * 2.3) * 1.0)
	var to: Vector3 = p - mover.global_position
	mover.global_position = p
	if to.length() > 0.001:
		mover.rotation.y = atan2(-to.x, -to.z)
	CharacterBuilder.set_speed(mover, v)


# --- 5 lu: the barks, the cá viên, the walk back ---------------------------
func _begin_lu() -> void:
	limit = _k(LU_S) / (lu_perk() if not Difficulty.easy else 1.0)
	if lu_node and is_instance_valid(lu_node):
		lu_node.remove_from_group("lu")      # the lost Lu is not the home dog (lu() is null while the story runs)
		lu_node.queue_free()
	lu_node = StoryShiba.new()
	lu_node.name = "Lu"
	add_child(lu_node)
	var to: Vector2 = STORIES[cur]["lost"]
	var p := Vector3(to.x, 0.0, to.y)
	var fy: Variant = floor_at(p, 30.0, 40.0)
	p.y = float(fy) if fy != null else 0.0
	if roam.has_method("find_free_spot"):
		var s: Variant = roam.call("find_free_spot", p, p.y, 4)
		if s is Vector3:
			p = s
	lu_node.global_position = p
	lu_node.play("idle")
	_bark = AudioStreamPlayer3D.new()
	_bark.name = "Bark"
	_bark.stream = bark_stream()
	_bark.max_distance = 220.0
	_bark.unit_size = 14.0
	_bark.bus = CinePlayer._bus("SFX")
	lu_node.add_child(_bark)
	_bark_t = 0.5


## How much quicker the sprint perks (sprint_time x stamina_regen) make Lu's walk: 1 + LU_PERK_K x (product - 1).
static func lu_perk() -> float:
	return 1.0 + LU_PERK_K * (Perks.mul("sprint_time") * Perks.mul("stamina_regen") - 1.0)


## A synth bark (two short falling tones over a puff of noise).
static func bark_stream() -> AudioStreamWAV:
	if _bark_wav == null:
		var a: PackedFloat32Array = CineAudio._mix([CineAudio._tone(0.09, 640.0, 380.0, 0.55, 28.0), CineAudio._noise(0.07, 0.3, 40.0, 7, 0.4)])
		var b: PackedFloat32Array = CineAudio._mix([CineAudio._tone(0.08, 600.0, 360.0, 0.5, 30.0), CineAudio._noise(0.06, 0.25, 45.0, 9, 0.4)])
		var gap := PackedFloat32Array()
		gap.resize(int(0.09 * 44100.0))
		a.append_array(gap)
		a.append_array(b)
		_bark_wav = CineAudio._to_wav(a)
	return _bark_wav


func _bark_word() -> String:
	if lu_node == null:
		return ""
	var d: float = _focus_pos().distance_to(lu_node.global_position)
	return "rất gần" if d < 20.0 else ("gần" if d < 60.0 else "xa")


func _feed_open() -> bool:
	return cur >= 0 and String(STORIES[cur]["play"]) == "lu" and not fed and lu_node != null and is_instance_valid(lu_node) and not _mounted()


## [E] at Lu (the Interact entry, a sim): he eats the cá viên and follows you.
func feed() -> bool:
	if not _feed_open() or _focus_pos().distance_to(lu_node.global_position) > FEED_R + 0.5:
		return false
	fed = true
	_bark_t = 99.0
	_sniff_t = 0.0
	_sniff_next = rng.randf_range(LU_SNIFF_GAP.x, LU_SNIFF_GAP.y)
	_toast("Lu ăn cá viên ngon lành. Giờ dắt Lu về với chú Bảy.")
	return true


func _step_lu(dt: float) -> void:
	if not fed:
		_bark_t -= dt
		if _bark_t <= 0.0:
			_bark_t = 2.5
			if _bark and _bark.is_inside_tree():
				_bark.play()
		return
	# he trots behind you on foot; while you ride or run off he sits and waits
	var pp: Vector3 = (roam.get("player") as Node3D).global_position
	var to: Vector3 = pp - lu_node.global_position
	to.y = 0.0
	var d: float = to.length()
	if _sniff_t > 0.0:
		_sniff_t -= dt
	elif d >= LU_FOLLOW.x and d <= LU_FOLLOW.y and not _mounted():
		_sniff_next -= dt
		if _sniff_next <= 0.0:
			_sniff_next = rng.randf_range(LU_SNIFF_GAP.x, LU_SNIFF_GAP.y)
			_sniff_t = rng.randf_range(LU_SNIFF_S.x, LU_SNIFF_S.y)
			_toast(T_SNIFF)
	if _mounted() or d > LU_FOLLOW.y or d < LU_FOLLOW.x or _sniff_t > 0.0:
		lu_node.play("idle")
	else:
		lu_node.play("walk")
		var np: Vector3 = lu_node.global_position + to / d * minf(d - LU_FOLLOW.x, LU_V * dt)
		if Engine.get_physics_frames() % 4 == 0:
			var fy: Variant = floor_at(np, 1.0, 2.0)
			if fy != null:
				np.y = float(fy)
		lu_node.global_position = np
		lu_node.rotation.y = atan2(-to.x, -to.z)
	if Vector2(lu_node.global_position.x - spots[cur].x, lu_node.global_position.z - spots[cur].z).length() < LU_HOME_R:
		_win()


## Lu at home beside Chú Bảy (pet.lu), in the group "lu", with the [E] to pet him (his only [E]: he is not AllyPowers'
## follower, so mischief2's cá viên feed, which pays for a head-butt, is offered only to that follower).
func _place_lu_home() -> void:
	var i: int = index_of("lu_di_lac")
	if not built[i]:
		return
	if lu_node == null or not is_instance_valid(lu_node):
		lu_node = StoryShiba.new()
		lu_node.name = "Lu"
		add_child(lu_node)
	var side: Vector3 = Vector3.UP.cross(Vector3(sin(people[i].rotation.y), 0.0, cos(people[i].rotation.y))).normalized()
	lu_node.global_position = spots[i] + side * 1.1
	lu_node.rotation.y = people[i].rotation.y
	lu_node.play("idle")
	if not lu_node.is_in_group("lu"):
		lu_node.add_to_group("lu")           # GagProps.live_dogs (sound2's barks) finds him by the group
	if pet_iid < 0:
		pet_iid = Interact.add(self, func() -> Variant: return lu_node.global_position if lu() != null and lu_node.visible else null, 2.0,
			func() -> String: return T_PET, pet_lu)


## [E] at Lu once he is home: a wag and a line.
func pet_lu() -> void:
	if lu() == null:
		return
	lu_node.play("walk")
	get_tree().create_timer(1.2).timeout.connect(func() -> void:
		if lu_node and is_instance_valid(lu_node):
			lu_node.play("idle"))
	_toast("Lu vẫy đuôi tít mù.")


# --- 6 cart: the potholed road and the tray-balance bar -------------------
func _begin_cart() -> void:
	tilt = 0.0
	drift_t = 0.0
	_pot_t = rng.randf_range(POTHOLE_GAP.x, POTHOLE_GAP.y)
	mover_s = 0.0
	var a2: Vector2 = STORIES[cur]["ring"]
	var b2: Vector2 = STORIES[cur]["to"]
	_cart_from = Vector3(a2.x, spots[cur].y, a2.y)
	_cart_dir = Vector3(b2.x - a2.x, 0.0, b2.y - a2.y).normalized()
	mover = _cart_mesh()
	var pl: ThirdPersonController = roam.get("player") as ThirdPersonController
	if pl:
		pl.controls_enabled = false
	_cart_place(true)


## The cart's start and its way (map, the line the cart is pushed along).
func cart_line() -> Array:
	return [_cart_from, _cart_dir]


func _cart_place(snap: bool = false) -> void:
	var p: Vector3 = _cart_from + _cart_dir * mover_s
	p.y = mover.global_position.y - 0.0 if mover.is_inside_tree() and not snap else _cart_from.y
	if snap or Engine.get_physics_frames() % 4 == 0:
		var fy: Variant = floor_at(p, 1.5 if not snap else 30.0, 3.0 if not snap else 40.0)
		if fy != null:
			p.y = float(fy)
	mover.global_position = p + _cart_dir * 1.1
	mover.rotation.y = atan2(-_cart_dir.x, -_cart_dir.z)
	var pl: ThirdPersonController = roam.get("player") as ThirdPersonController
	if pl and not _mounted():
		pl.global_position = p + Vector3(0.0, 0.05, 0.0)
		pl.velocity = Vector3.ZERO
		pl.yaw = atan2(-_cart_dir.x, -_cart_dir.z)


func _step_cart(dt: float) -> void:
	if _mounted():
		_lose("bike")
		return
	var push: bool = bot_push or (not manual and Input.is_physical_key_pressed(KEY_W))
	var steady: bool = bot_steady or (not manual and Input.is_physical_key_pressed(KEY_SPACE))
	var v: float = CART_V if push and not steady else 0.0
	drift_t -= dt
	if drift_t <= 0.0:
		drift_t = rng.randf_range(TRAY_FLIP.x, TRAY_FLIP.y)
		drift_dir = 1.0 if rng.randf() < 0.5 else -1.0
	if steady and v == 0.0:
		tilt = move_toward(tilt, 0.0, dt * TRAY_STEADY)
	else:
		var sway: float = ((v / TRAY_WALK) * TRAY_SWAY + TRAY_BASE) * _k(CART_K)
		tilt += drift_dir * sway * dt + rng.randf_range(-1.0, 1.0) * sway * 0.4 * dt
		if v == 0.0:
			tilt = move_toward(tilt, 0.0, dt * TRAY_SETTLE)
	if v > 0.0:
		_pot_t -= dt
		if _pot_t <= 0.0:
			_pot_t = rng.randf_range(POTHOLE_GAP.x, POTHOLE_GAP.y)
			tilt += drift_dir * rng.randf_range(0.6, 1.0) * _k(POTHOLE_KICK)
	tilt = clampf(tilt, -100.0, 100.0)
	mover.rotation.z = deg_to_rad(tilt * 0.08)
	if absf(tilt) >= 100.0:
		_lose("spill")
		return
	mover_s += v * dt
	_cart_place()
	var pl: ThirdPersonController = roam.get("player") as ThirdPersonController
	if pl and pl.model:
		CharacterBuilder.set_speed(pl.model, v)
	if mover_s >= CART_LEN:
		_win()


# --- 8 dacau: the keep-up --------------------------------------------------
func _begin_dacau() -> void:
	kick_n = 0
	kick_t = 0.0
	var pl: ThirdPersonController = roam.get("player") as ThirdPersonController
	if pl:
		pl.controls_enabled = false
	var sm := SphereMesh.new()
	sm.radius = 0.06
	sm.height = 0.12
	var mi := MeshInstance3D.new()
	mi.name = "DaCau"
	mi.mesh = sm
	mi.material_override = _mat(Color("#E74C3C"))
	_shuttle = mi
	add_child(_shuttle)


## The timing window of the next kick (s): WINDOW[0] at the first, WINDOW[1] at the last (Dễ: wider).
func window() -> float:
	var w: Array = WINDOW[1 if Difficulty.easy else 0]
	return lerpf(float(w[0]), float(w[1]), float(kick_n) / float(maxi(1, KICKS - 1)))


## The shuttle reaches the foot every KICK_PERIOD; [E] (kick()) within window() / 2 of it is a kick, else a miss.
func kick() -> bool:
	if cur < 0 or String(STORIES[cur]["play"]) != "dacau":
		return false
	if absf(kick_t - KICK_PERIOD) <= window() * 0.5:
		kick_t -= KICK_PERIOD
		kick_n += 1
		var pl: ThirdPersonController = roam.get("player") as ThirdPersonController
		if pl and pl.model:
			CharacterBuilder.play(pl.model, "kick", 0.35)
		if kick_n >= KICKS:
			_win()
		return true
	_lose("miss")
	return false


## Seconds until the shuttle reaches the foot (negative: it is past it).
func kick_due() -> float:
	return KICK_PERIOD - kick_t


func _step_dacau(dt: float) -> void:
	kick_t += dt
	if kick_t > KICK_PERIOD + window() * 0.5:
		_lose("miss")
		return
	var u: float = clampf(maxf(0.0, kick_t) / KICK_PERIOD, 0.0, 1.0)
	var pl: Node3D = roam.get("player") as Node3D
	if _shuttle and pl:
		_shuttle.global_position = pl.global_position + Vector3(0.0, 0.25 + 6.4 * u * (1.0 - u), 0.0) - pl.global_basis.z * 0.45


# ---------------------------------------------------------------------------
# Input: [E] kicks in the keep-up, [Backspace] gives up
# ---------------------------------------------------------------------------
func _unhandled_input(event: InputEvent) -> void:
	if cur < 0 or not (event is InputEventKey) or not event.is_pressed() or event.is_echo():
		return
	var k: Key = (event as InputEventKey).keycode
	if k == KEY_E and String(STORIES[cur]["play"]) == "dacau":
		kick()
		get_viewport().set_input_as_handled()
	elif k == KEY_BACKSPACE:
		quit()
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------------------
# Helpers: the road course, the movers, the HUD
# ---------------------------------------------------------------------------
## A DriftCourse on RoadNav's roads from a to b, resampled every SideDelivery.DENSE_M (the spline hugs the road).
func _road_course(a: Vector2, b: Vector2) -> DriftCourse:
	var nav: RoadNav = _nav()
	var leg: PackedVector2Array = nav.route(a, b) if nav else PackedVector2Array([a, b])
	var pts: Array[Vector2] = []
	var w: Array[float] = []
	for p: Vector2 in leg:
		if not pts.is_empty() and pts[pts.size() - 1].distance_to(p) <= 0.5:
			continue
		if not pts.is_empty():
			var q: Vector2 = pts[pts.size() - 1]
			var n: int = ceili(q.distance_to(p) / SideDelivery.DENSE_M)
			for k: int in range(1, n):
				pts.append(q.lerp(p, float(k) / float(n)))
				w.append(3.0)
		pts.append(p)
		w.append(3.0)
	if pts.size() < 2:
		pts = [a, b]
		w = [3.0, 3.0]
	var c := DriftCourse.new()
	c.build(pts, w, [0, pts.size() - 1] as Array[int], pts.size() - 1)
	return c


func _place_on(n: Node3D, c: DriftCourse, s: float, d: float, snap: bool = false) -> void:
	var p: Vector2 = c.world(s, d)
	var y: float = n.global_position.y
	if snap or Engine.get_physics_frames() % 4 == 0:
		var fy: Variant = floor_at(Vector3(p.x, y, p.y), 30.0 if snap else 2.0, 40.0 if snap else 4.0)
		if fy != null:
			y = float(fy)
	n.global_position = Vector3(p.x, y, p.y)
	n.rotation.y = c.yaw_at(s)


func _scooter(parcel: bool) -> Node3D:
	var root := Node3D.new()
	root.name = "RoadScooter"
	add_child(root)
	var body := MeshInstance3D.new()
	body.mesh = _box(Vector3(0.45, 0.55, 1.6))
	body.material_override = _mat(Color("#E67E22") if parcel else Color("#C0392B"))
	body.position = Vector3(0.0, 0.55, 0.0)
	root.add_child(body)
	var n: Dictionary = STORIES[cur]["npc"]
	var fig: Node3D = CharacterBuilder.build({"seed": int(n["seed"]), "female": bool(n["female"]), "preset": String(n["preset"]), "name": "Rider"})
	root.add_child(fig)
	fig.position = Vector3(0.0, 0.35, 0.1)
	CharacterBuilder.set_speed(fig, 0.0)
	CharacterBuilder.play(fig, "sit")
	if parcel:
		var box := MeshInstance3D.new()
		box.mesh = _box(Vector3(0.5, 0.4, 0.45))
		box.material_override = _mat(Color("#A97B50"))
		box.position = Vector3(0.0, 1.05, 0.65)
		root.add_child(box)
	root.global_position = spots[cur]
	return root


## The stone bench of story 8 (a seat on two blocks, solid), under the uncle at p, facing yaw.
func _bench(p: Vector3, yaw: float) -> void:
	var body := StaticBody3D.new()
	body.name = "GheDa"
	add_child(body)
	body.global_position = p
	body.rotation.y = yaw
	var stone := _mat(Color("#9AA0A6"))
	for pr: Array in [[Vector3(1.7, 0.1, 0.48), Vector3(0.0, 0.42, 0.3)], [Vector3(0.18, 0.37, 0.4), Vector3(0.6, 0.185, 0.3)],
			[Vector3(0.18, 0.37, 0.4), Vector3(-0.6, 0.185, 0.3)]]:
		var mi := MeshInstance3D.new()
		mi.mesh = _box(pr[0])
		mi.material_override = stone
		mi.position = pr[1]
		body.add_child(mi)
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(1.7, 0.47, 0.48)
	cs.shape = bx
	cs.position = Vector3(0.0, 0.235, 0.3)
	body.add_child(cs)


func _cart_mesh() -> Node3D:
	var root := Node3D.new()
	root.name = "BanhMiCart"
	add_child(root)
	for pr: Array in [[Vector3(1.1, 0.8, 0.6), Vector3(0.0, 0.75, 0.0), Color("#ECF0F1")], [Vector3(1.1, 0.5, 0.6), Vector3(0.0, 1.4, 0.0), Color("#F7DC6F")],
			[Vector3(1.2, 0.06, 0.7), Vector3(0.0, 1.7, 0.0), Color("#C0392B")], [Vector3(0.08, 0.6, 0.08), Vector3(0.5, 0.3, 0.25), Color("#2C3E50")],
			[Vector3(0.08, 0.6, 0.08), Vector3(-0.5, 0.3, 0.25), Color("#2C3E50")]]:
		var mi := MeshInstance3D.new()
		mi.mesh = _box(pr[0])
		mi.material_override = _mat(pr[2])
		mi.position = pr[1]
		root.add_child(mi)
	return root


func _ring(p: Vector2) -> void:
	_free_ring()
	var tm := TorusMesh.new()
	tm.inner_radius = 2.6
	tm.outer_radius = 3.0
	var mi := MeshInstance3D.new()
	mi.name = "DragRing"
	mi.mesh = tm
	var m := _mat(Color("#F1C40F"))
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = m
	_ring_node = mi
	add_child(_ring_node)
	var fy: Variant = floor_at(Vector3(p.x, 0.0, p.y), 30.0, 40.0)
	_ring_node.global_position = Vector3(p.x, (float(fy) if fy != null else 0.0) + 0.1, p.y)


func _free_ring() -> void:
	if _ring_node and is_instance_valid(_ring_node):
		_ring_node.queue_free()
	_ring_node = null


static func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.8
	return m


static func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


## The floor under p (a ray from p + up to p - down; the bike and the player left out), or null.
func floor_at(p: Vector3, up: float = 3.0, down: float = 6.0) -> Variant:
	if not is_inside_tree():
		return null
	_ray_q.from = p + Vector3(0.0, up, 0.0)
	_ray_q.to = p - Vector3(0.0, down, 0.0)
	var ex: Array[RID] = []
	for nm: String in ["bike", "player"]:
		var b: Variant = roam.get(nm)
		if b is CollisionObject3D:
			ex.append((b as CollisionObject3D).get_rid())
	_ray_q.exclude = ex
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_ray_q)
	if hit.is_empty() or (hit["normal"] as Vector3).y < 0.5:
		return null
	return (hit["position"] as Vector3).y


func _build_hud() -> void:
	hud = CanvasLayer.new()
	hud.name = "RoadStoryHUD"
	hud.layer = 40
	add_child(hud)
	top_label = GameFXScript.make_label("", 22, Color("#F1C40F"))
	top_label.name = "Top"
	top_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	top_label.visible = false
	hud.add_child(top_label)
	HudSlots.claim(top_label, HudSlots.TOP_CENTER, 2, {"fit": true})
	hook_panel = PanelContainer.new()
	hook_panel.name = "Hook"
	hook_panel.custom_minimum_size = Vector2(HOOK_W, 0.0)   # the wrapped lines take this width; HudSlots places it
	hook_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.05, 0.08, 0.78)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 16.0
	sb.content_margin_right = 16.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	hook_panel.add_theme_stylebox_override("panel", sb)
	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hook_panel.add_child(vb)
	hook_a = GameFXScript.make_label("", 20, Color("#FFFFFF"), HORIZONTAL_ALIGNMENT_LEFT)
	hook_b = GameFXScript.make_label("", 20, Color("#F1C40F"), HORIZONTAL_ALIGNMENT_LEFT)
	for l: Label in [hook_a, hook_b]:
		l.set_anchors_preset(Control.PRESET_TOP_LEFT)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(l)
	hook_panel.visible = false
	hud.add_child(hook_panel)
	# Fix round S8: the hook stacks in the bottom-centre column above the key hints, the stamina bar, the prompts and
	# the subtitles (orders 0-5), never over them.
	HudSlots.claim(hook_panel, HudSlots.BOTTOM_CENTER, 6, {"fit": true})


func _exit_tree() -> void:
	Interact.clear(self)
	if cur >= 0:
		_set_story_busy(false)
		var pl: Variant = roam.get("player") if roam else null
		if pl is ThirdPersonController:
			(pl as ThirdPersonController).controls_enabled = true


## The flyer man's hit body for the dép (WeaponDirector.soft_targets wants take_hit): a "bonk" counts, nothing else.
class FlyerTarget:
	extends Node3D
	var events: RoamEvents = null

	func take_hit(info: Dictionary) -> String:
		if events == null or String(info.get("kind", "")) != "bonk":
			return "none"
		return "stumble" if events.flyer_hit() else "none"

	func is_down() -> bool:
		return false
