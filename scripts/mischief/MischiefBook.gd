# File: res://scripts/mischief/MischiefBook.gd
# "Sổ tay nghịch ngợm", the mischief notebook (Wave 8 stream mischief, spec 2026-11-17-waves-8-9-master-design.md
# section 9; plan docs/superpowers/plans/2026-11-17-w8-mischief.md). A RoamExtras node (RoamExtras.PATHS): attach(roam)
# builds one per FreeRoam, in every mode.
#   PRANKS          the lines of the notebook: {id, page, title, line, pay, detector}: the BE6 page (Wave 8, 8 lines),
#                   the street and campus pages (Wave 10, StreetDetectors / CampusDetectors, 8 lines each).
#   detectors       one PrankDetectors.<detector> per line, armed on attach: signal connections on the roam's systems
#                   (WeaponDirector.mayhem, WantedDirector, EmoteDirector.finished) or a tick() at 2 Hz (TICK_S).
#   tick_off(id)    done: Progress.mark("prank", id), the pay through Progress.pay_once("prank.<id>", "done", ...) (paid
#                   only after a good write), the stamp, the card "ĐÃ NGHỊCH: <title> · +N Cóc Vàng", the reaction
#                   (PrankReactions), the rewards (REWARDS). Refused unless armed(): never in a cinematic, a story
#                   mission, under a mission HUD hold or with the tree paused. A line refused only by refused() (the
#                   phone or the map open, the room) waits in a queue and ticks on the next tick that is not refused.
#   combo           a line done within COMBO_S (game seconds, `clock`) of the previous one: x2 pays 1.5 times, x3 (the
#                   cap) 2 times; the card says "COMBO BỰA xN".
#   say(at, text)   a speech bubble from a pool of BUBBLES Label3D, never more than BUBBLE_MAX on screen.
#   spawn_actor     one code-built person for a joke (CharacterBuilder.build), freed after at most ACTOR_MAX_S; walk_to
#                   / chase move it (a handful of actors at most, nothing else runs per frame).
# The phone page "Sổ tay" (NotebookPage.build) and the completion groups prank / emote / toy (spec 4.2) and gag
# (GagProps, spec 11.5, "Trò vặt", 12) are registered by register_static(). GagProps (the gags and the dogs) is a child,
# in extras. Everything reads the roam by duck typing (roam.get("weapons") ...), so tests drive it on a stand-in roam
# (tests/support/mischief_roam.gd).
# Cuts: sync_cut() runs at every advance, on SceneTree.process_frame (it fires while a cinematic pauses the tree) and
# when a CinePlayer enters the roam (FreeRoam.play_cinematic adds it before it pauses): clear_scene() and scene_cut on
# the frame a cut starts, so the book's props (GagProps, DominoRows, the detectors' people) hide before it renders. No
# autoload identifiers here (compiled before the autoloads in tests).
class_name MischiefBook
extends Node

signal ticked(id: String, paid: int, combo: int)
## A cinematic or a story mission started (sync_cut, on the frame it starts): the joke actors, the bubbles and the
## pending lines are gone already; PrankWheel drops its peels on it.
signal scene_cut
## PrankTools: a peel tripped someone ("ped" | "officer" | "vehicle"); vo_chuoi counts these.
signal slipped(what: String, at: Vector3, who: Node3D)

const PRANKS: Array[Dictionary] = [
	{"id": "loa_phuong", "page": "be6", "title": "Loa phường", "pay": 100, "detector": "LoaPhuong",
		"line": "Cho 8 người nhảy cùng lúc bằng loa kẹo kéo ở sân BE6"},
	{"id": "coi_nua_dem", "page": "be6", "title": "Bấm còi nửa đêm", "pay": 80, "detector": "CoiNuaDem",
		"line": "Bấm giai điệu còi lúc nửa đêm cho 6 người reo hò"},
	{"id": "siuuu_sanh", "page": "be6", "title": "Siuuu trước sảnh", "pay": 60, "detector": "SiuuuSanh",
		"line": "Siuuu trước sảnh BE6 cho 6 người phản ứng"},
	{"id": "con_loc_dep", "page": "be6", "title": "Cơn lốc dép", "pay": 120, "detector": "ConLocDep",
		"line": "Hạ 10 người bằng dép tổ ong trong 60 giây"},
	{"id": "cat_duoi", "page": "be6", "title": "Cắt đuôi bảo vệ", "pay": 150, "detector": "CatDuoi",
		"line": "Lên 2 sao trong Vinhomes rồi cắt đuôi (bị truy nã)"},
	{"id": "tam_ho_boi", "page": "be6", "title": "Tắm hồ bơi chung cư", "pay": 100, "detector": "TamHoBoi",
		"line": "Nhảy xuống một hồ bơi của khu (được 1 sao)"},
	{"id": "bam_het_tang", "page": "be6", "title": "Bấm hết các tầng", "pay": 100, "detector": "BamHetTang",
		"line": "Bấm hết 30 tầng thang máy BE6 trong 6 giây"},
	{"id": "bam_chuong", "page": "be6", "title": "Bấm chuông rồi chạy", "pay": 120, "detector": "BamChuong",
		"line": "Bấm chuông 3 sảnh rồi chạy kịp"},
	# Wave 10 (stream mischief2): the street page (spec 9.3), StreetDetectors
	{"id": "vo_chuoi", "page": "street", "title": "Trượt vỏ chuối", "pay": 100, "detector": "VoChuoi",
		"line": "Cho 3 người trượt vỏ chuối, trong đó có một người đang đuổi bạn"},
	{"id": "ket_xe", "page": "street", "title": "Kẹt xe là tại tao", "pay": 80, "detector": "KetXe",
		"line": "Chặn đường cho 6 xe dồn lại bấm còi 10 giây"},
	{"id": "sau_rieng", "page": "street", "title": "Sầu riêng giờ tan tầm", "pay": 100, "detector": "SauRieng",
		"line": "Một quả sầu riêng làm 5 xe dừng cùng lúc"},
	{"id": "an_va", "page": "street", "title": "Nằm ăn vạ", "pay": 80, "detector": "AnVa",
		"line": "Nằm ăn vạ trước một xe chạy chậm cho 5 người quay clip"},
	{"id": "sat_nut_10", "page": "street", "title": "Sát nút x10", "pay": 120, "detector": "SatNut10",
		"line": "Chuỗi sát nút x10 ngoài phố"},
	{"id": "domino", "page": "street", "title": "Domino xe máy", "pay": 150, "detector": "Domino",
		"line": "Xô đổ cả hàng xe đỗ như domino (được 2 sao)"},
	{"id": "cuop_choi", "page": "street", "title": "Cướp chổi", "pay": 120, "detector": "CuopChoi",
		"line": "Giật chổi của cô lao công rồi chạy tới bờ kênh"},
	{"id": "dua_xe_buyt", "page": "street", "title": "Đua với xe buýt", "pay": 100, "detector": "DuaXeBuyt",
		"line": "Tới trạm kế trước chiếc VèoBus"},
	# Wave 10 (stream mischief2): the campus page (spec 9.3), CampusDetectors
	{"id": "xin_via", "page": "campus", "title": "Xin vía Cóc Vàng", "pay": 50, "detector": "XinVia",
		"line": "Cúi chào tượng Cóc Vàng"},
	{"id": "tam_ho_sen", "page": "campus", "title": "Tắm hồ sen", "pay": 80, "detector": "TamHoSen",
		"line": "Lội xuống hồ sen (được 1 sao trong trường)"},
	{"id": "ngu_gat", "page": "campus", "title": "Ngủ gật ở căn tin", "pay": 100, "detector": "NguGat",
		"line": "Ngủ gật ở căn tin 20 giây mà cô Tư không thấy"},
	{"id": "thay_oi", "page": "campus", "title": "Thầy ơi em đây", "pay": 150, "detector": "ThayOi",
		"line": "Để Mr.T rượt rồi chạy thoát (bị truy nã 2 sao)"},
	{"id": "trong_truong", "page": "campus", "title": "Trống trường", "pay": 100, "detector": "TrongTruong",
		"line": "Đánh trống trường giữa giờ học"},
	{"id": "photobomb", "page": "campus", "title": "Siuuu giữa lớp võ", "pay": 80, "detector": "Photobomb",
		"line": "Siuuu giữa đội hình lớp Vovinam"},
	{"id": "khong_dat_xe", "page": "campus", "title": "Không dắt xe", "pay": 120, "detector": "KhongDatXe",
		"line": "Phóng xe qua sân trường từ cổng này sang cổng kia mà không bị chặn (được 1 sao)"},
	{"id": "ban_cua_lu", "page": "campus", "title": "Bạn của Lu", "pay": 100, "detector": "BanCuaLu",
		"line": "Cho Lu ăn cá viên rồi để Lu húc một người đang đuổi bạn"},
]
const PAGES: Array[String] = ["be6", "street", "campus"]
const PAGE_TITLES: Dictionary = {"be6": "Trang BE6", "street": "Trang đường phố", "campus": "Trang campus"}
## Lock lines of the later pages (spec 9.1): street after 3 BE6 lines, campus after 6 lines in total.
const PAGE_LOCKS: Dictionary = {"street": "Làm 3 trò ở BE6 để mở", "campus": "Làm 6 trò để mở"}
const PAGE_SOON: String = "Trang này đang được soạn. Quay lại sau nhé."
const T_CARD: String = "ĐÃ NGHỊCH: %s · +%d Cóc Vàng"
const T_CARD_NOPAY: String = "ĐÃ NGHỊCH: %s"     # the pay was not saved (a failed write): no "+0" on the card
const T_COMBO: String = "COMBO BỰA x%d"
const T_UNLOCK: String = "Mở khóa: %s"
const BE6_R: float = 150.0
const COMBO_S: float = 60.0
const COMBO_MUL: Array[float] = [1.0, 1.5, 2.0]
const TICK_S: float = 0.5
const CARD_S: float = 3.4
const BUBBLES: int = 3
const BUBBLE_MAX: int = 2
const ACTOR_MAX_S: float = 20.0
const ACTOR_CAP: int = 6
## [pranks done, unlock id]: the tools and emotes the notebook hands out (spec 9.4, 9.5).
const REWARDS: Array = [[1, "toy.banana"], [1, "emote.bo_tay"], [3, "emote.tan"], [4, "toy.confetti"]]
const REWARD_NAMES: Dictionary = {
	"toy.banana": "Vỏ chuối (giữ [%s] để chọn)", "toy.confetti": "Pháo giấy (giữ [%s] để chọn)",
	"emote.bo_tay": "emote Bó tay (giữ [B])", "emote.tan": "emote Tấn Vovinam (giữ [B])",
	"toy.water": "Súng nước (giữ [%s] để chọn)", "toy.duster": "Chổi lông gà (giữ [%s] để chọn)",   # W11 shops2
	"toy.itch": "Bột ngứa (giữ [%s] để chọn)", "toy.blower": "Máy thổi lá (giữ [%s] để chọn)",
}
const TOYS: Array[String] = ["toy.banana", "toy.confetti", "toy.water", "toy.duster", "toy.itch", "toy.blower"]   # W11 shops2: the last four
const EMOTE_IDS: Array[String] = ["emote.cui_chao", "emote.bo_tay", "emote.tan", "emote.ngu_gat", "emote.vay_goi", "emote.an_va"]
## Completion groups (spec 4.2): id, title, Wave 8 total, page order.
const GROUP_ORDER: Dictionary = {"prank": 40, "emote": 45, "gag": 46, "toy": 90}

## The book of the live roam (NotebookPage, PrankWheel); null when none.
static var _live: WeakRef = null

var roam: Node = null
var md: MapData = null
var manual: bool = false                 # tests: no _process, drive with advance(dt)
var clock: float = 0.0                   # game seconds since the book was built
var detectors: Array = []
var combo: int = 0
var last_tick_t: float = -9999.0
var log_ticks: Array[Dictionary] = []    # {"id", "paid", "combo", "t"}
var cards: Array[Dictionary] = []        # every card queued: {"title", "lines"} (tests)
var sfx: Array[AudioStreamPlayer3D] = []
var card_layer: CanvasLayer = null
var card_panel: PanelContainer = null
var card_title: Label = null
var card_sub: Label = null
var _card_queue: Array[Dictionary] = []
var _card_left: float = 0.0
var _tick_acc: float = 0.0
var _cut: bool = false                    # cut_active() at the last sync_cut (scene_cut fires on its rising edge)
var _queued: Array = []                  # [id, ctx]: lines refused only by refused(), ticked once it lifts (M2)
var _later: Array = []                   # [clock time, Callable]
var _movers: Array = []                  # Dictionaries, see walk_to / chase
var _actors: Array = []                  # [Node3D, clock time to free]
var _bubbles: Array[Label3D] = []
var _bubble_left: PackedFloat32Array = PackedFloat32Array()
var _bubble_follow: Array = []           # Node3D or null per bubble
var _vin_polys: Array = []
var _vin_rects: Array[Rect2] = []
## Objects with advance(dt) the book drives every step (DominoRows, GagProps, the race bus); idle ones return at once.
var extras: Array = []
## The 12 gag props and the five dogs (GagProps, Wave 10).
var gag_props: GagProps = null


## RoamExtras entry point: one book per FreeRoam (null without a player: the bare-world perf tests).
static func attach(r: Node3D) -> Node:
	if r == null or r.get("player") == null:
		return null
	var b := MischiefBook.new()
	b.name = "MischiefBook"
	b.roam = r
	return b


## The book of the live roam, or null.
static func live() -> MischiefBook:
	if _live == null:
		return null
	var b: Object = _live.get_ref()
	return b as MischiefBook if is_instance_valid(b) else null


## The phone page and the completion groups. Safe to call again (a registration replaces itself).
static func register_static() -> void:
	PhonePages.register("notebook", "Sổ tay", int(PhonePages.ORDER["notebook"]), NotebookPage.build, "always")
	register_groups()


## The completion groups only (prank, emote, toy, and Wave 10's gag) (the main-menu profile page calls this name, or
## register_static).
static func register_groups() -> void:
	Progress.register_group("prank", "Sổ tay nghịch ngợm", PRANKS.size(), int(GROUP_ORDER["prank"]))
	Progress.register_group("emote", "Emote", EMOTE_IDS.size(), int(GROUP_ORDER["emote"]), emotes_owned)
	Progress.register_group("toy", "Đồ nghịch", TOYS.size(), int(GROUP_ORDER["toy"]), toys_owned)
	Progress.register_group(GagProps.GROUP, GagProps.GROUP_TITLE, GagProps.GAGS.size(), int(GROUP_ORDER["gag"]))   # Wave 10: 12 gags


static func emotes_owned() -> int:
	var n: int = 0
	for id: String in EMOTE_IDS:
		if Progress.has(id):
			n += 1
	return n


static func toys_owned() -> int:
	var n: int = 0
	for id: String in TOYS:
		if Progress.has(id):
			n += 1
	return n


static func prank(id: String) -> Dictionary:
	for p: Dictionary in PRANKS:
		if String(p["id"]) == id:
			return p
	return {}


static func page_pranks(page: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p: Dictionary in PRANKS:
		if String(p["page"]) == page:
			out.append(p)
	return out


static func done_on(page: String) -> int:
	var n: int = 0
	for p: Dictionary in page_pranks(page):
		if Progress.done("prank", String(p["id"])):
			n += 1
	return n


## A page is open: BE6 always; street after 3 BE6 lines; campus after 6 lines in total.
static func page_open(page: String) -> bool:
	match page:
		"street":
			return done_on("be6") >= 3
		"campus":
			return Progress.count("prank") >= 6
	return true


func _ready() -> void:
	register_static()
	Progress.unlock("emote.cui_chao", true)   # spec 9.5: owned from the start
	if md == null and roam != null:
		md = roam.get("md") as MapData
	if md == null:
		md = MapData.load_default()
	if md:
		_vin_polys = MapBuilder.region_shape(md, "vinhomes")
		for poly: PackedVector2Array in _vin_polys:
			_vin_rects.append(_rect_of(poly))
	sfx = PrankSfx.make_pool(self)
	for i: int in BUBBLES:
		var l := _bubble_label()
		add_child(l)
		_bubbles.append(l)
		_bubble_left.append(0.0)
		_bubble_follow.append(null)
	_build_card()
	for p: Dictionary in PRANKS:
		var d: PrankDetectors.Detector = PrankDetectors.make(String(p["detector"]))
		if d:
			d.id = String(p["id"])
			detectors.append(d)
			d.arm(self)
	gag_props = GagProps.new()
	gag_props.book = self
	add_child(gag_props)
	extras.append(gag_props)
	var em: EmoteDirector = emotes()
	if em:
		em.started.connect(_on_emote_started)
		em.finished.connect(_on_emote_finished)
	_live = weakref(self)
	set_process(not manual)
	if is_inside_tree() and not get_tree().process_frame.is_connected(sync_cut):
		get_tree().process_frame.connect(sync_cut)
	if roam != null and is_instance_valid(roam) and not roam.child_entered_tree.is_connected(_on_roam_child):
		roam.child_entered_tree.connect(_on_roam_child)


func _exit_tree() -> void:
	for d: PrankDetectors.Detector in detectors:
		d.disarm()
	if CampusDetectors.via_held() and is_inside_tree() \
			and CampusDetectors.watch_parent(get_tree()).get_node_or_null("XinViaWatch") == null:
		CampusDetectors.release_via()       # no watcher to carry the hold into a class: it ends with the roam
	if is_inside_tree() and get_tree().process_frame.is_connected(sync_cut):
		get_tree().process_frame.disconnect(sync_cut)
	if roam != null and is_instance_valid(roam) and roam.child_entered_tree.is_connected(_on_roam_child):
		roam.child_entered_tree.disconnect(_on_roam_child)
	var em: EmoteDirector = emotes()
	if em and is_instance_valid(em):
		if em.started.is_connected(_on_emote_started):
			em.started.disconnect(_on_emote_started)
		if em.finished.is_connected(_on_emote_finished):
			em.finished.disconnect(_on_emote_finished)
		EmoteEffects.wake(self)
	Interact.clear(self)
	if has_meta("dazed"):                 # PrankReactions.daze took the controls: give them back
		remove_meta("dazed")
		var pl: Node3D = player()
		if pl and is_instance_valid(pl):
			pl.set("controls_enabled", true)
	if live() == self:
		_live = null


func detector(id: String) -> PrankDetectors.Detector:
	for d: PrankDetectors.Detector in detectors:
		if d.id == id:
			return d
	return null


# ---------------------------------------------------------------------------
# What the detectors read
# ---------------------------------------------------------------------------
func armed() -> bool:
	if roam == null or not is_instance_valid(roam):
		return false
	if roam.get("cine_player") != null:
		return false
	if roam.has_method("story_mission_active") and bool(roam.call("story_mission_active")):
		return false
	if HudSlots.quiet():
		return false
	if is_inside_tree():
		if get_tree().paused:
			return false
		var sm: Node = get_node_or_null("/root/StageManager")
		if sm != null and bool(sm.get("cinematic_active")):
			return false
	return true


## Inside Phòng 0611 (stream home sets the roam meta): no pranks, no tools, no gags.
func in_room() -> bool:
	return roam != null and is_instance_valid(roam) and bool(roam.get_meta(&"in_room", false))


## A prank is refused now (brief W10: every prank refuses inside the room and under mayhem_blocked()). On foot that is
## roam.mayhem_blocked(); on the bike mayhem_blocked() always says true (weapons are on foot only), so a ride asks the
## other reasons through Interact.refused (the phone, the map, busted, a mission, a hold, a cinematic, the pause).
func refused() -> bool:
	if roam == null or not is_instance_valid(roam) or in_room():
		return true
	if mounted():
		return Interact.refused(roam)
	return roam.has_method("mayhem_blocked") and bool(roam.call("mayhem_blocked"))


## A cinematic plays or a story mission runs: nothing of the jokes may stand in its scene.
func cut_active() -> bool:
	if roam == null or not is_instance_valid(roam):
		return false
	if roam.get("cine_player") != null:
		return true
	if roam.has_method("story_mission_active") and bool(roam.call("story_mission_active")):
		return true
	if is_inside_tree():
		var sm: Node = get_node_or_null("/root/StageManager")
		if sm != null and bool(sm.get("cinematic_active")):
			return true
	return false


## Clears the stage for a cinematic or a mission: the actors, the bubbles, the pending lines (the daze's give-back of
## the controls is kept), then scene_cut (the peels).
func clear_scene() -> void:
	var pl: Node3D = player()
	for i: int in range(_later.size() - 1, -1, -1):
		var wr: Variant = _later[i][2]
		if wr == null or pl == null or (wr as WeakRef).get_ref() != pl:
			_later.remove_at(i)
	for i: int in range(_actors.size() - 1, -1, -1):
		_free_actor(i)
	for i: int in _bubbles.size():
		_bubbles[i].visible = false
		_bubble_follow[i] = null
	scene_cut.emit()


## A modal panel of the book is open (the lift panel): the prank wheel stays shut.
func modal_open() -> bool:
	var d: PrankDetectors.Detector = detector("bam_het_tang")
	var p: Variant = d.get("panel") if d else null
	return is_instance_valid(p) and p is LiftPanel and (p as LiftPanel).is_open()


func player() -> Node3D:
	return roam.get("player") as Node3D if roam else null


func bike() -> Node3D:
	return roam.get("bike") as Node3D if roam else null


func mounted() -> bool:
	return roam != null and bool(roam.get("mounted"))


func weapons() -> WeaponDirector:
	return roam.get("weapons") as WeaponDirector if roam else null


func wanted() -> WantedDirector:
	return roam.get("wanted") as WantedDirector if roam else null


func emotes() -> EmoteDirector:
	return roam.get("emotes") as EmoteDirector if roam else null


func traffic() -> RoamTraffic:
	return roam.get("traffic") as RoamTraffic if roam else null


func night() -> bool:
	return roam != null and String(roam.get("tod_preset")) == "night"


## Pedestrians of both tiers (the spawner's list; empty without a crowd).
func peds() -> Array:
	var sp: Variant = roam.get("pedestrians") if roam else null
	if is_instance_valid(sp) and sp is Object and (sp as Object).has_method("pedestrians"):
		return (sp as Object).call("pedestrians")
	return []


## Where the player is (the bike when riding).
func ppos() -> Vector3:
	if roam and roam.has_method("roam_position"):
		return roam.call("roam_position")
	var p: Node3D = player()
	return p.global_position if p else Vector3.ZERO


func at_be6(p: Vector3) -> bool:
	var c: Vector3 = BE6Site.center()
	return Vector2(p.x - c.x, p.z - c.z).length() <= BE6_R


func in_vinhomes(p: Vector3) -> bool:
	var q := Vector2(p.x, p.z)
	for i: int in _vin_polys.size():
		if _vin_rects[i].has_point(q) and Geometry2D.is_point_in_polygon(q, _vin_polys[i]):
			return true
	return false


## The name of an unlock for the card ("toy.banana" -> "Vỏ chuối (giữ [G] để chọn)", the prank key read now).
static func reward_name(r: String) -> String:
	var t: String = String(REWARD_NAMES.get(r, r))
	return t % PrankWheel.key_label() if t.contains("%s") else t


static func flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func _rect_of(poly: PackedVector2Array) -> Rect2:
	if poly.is_empty():
		return Rect2()
	var r := Rect2(poly[0], Vector2.ZERO)
	for v: Vector2 in poly:
		r = r.expand(v)
	return r.grow(0.01)


func fx_pool() -> FxPool:
	return FxPool.find(get_tree()) if is_inside_tree() else null


func sound(cue: String, at: Vector3, db: float = 0.0, pitch: float = 1.0) -> void:
	PrankSfx.play(sfx, cue, at, db, pitch)


# ---------------------------------------------------------------------------
# Done
# ---------------------------------------------------------------------------
## The line `id` is done (a detector calls it). false when refused (not armed, unknown, already done, its page closed).
func tick_off(id: String, ctx: Dictionary = {}) -> bool:
	var p: Dictionary = prank(id)
	if p.is_empty() or not armed() or Progress.done("prank", id):
		return false
	if not page_open(String(p["page"])):     # a closed page ticks nothing (its tab reads its lock line)
		return false
	if refused():                          # the phone, the map, the room: it ticks once that lifts
		for q: Array in _queued:
			if String(q[0]) == id:
				return false
		_queued.append([id, ctx])
		return false
	if not Progress.mark("prank", id):
		return false
	combo = mini(combo + 1, COMBO_MUL.size()) if clock - last_tick_t <= COMBO_S else 1
	last_tick_t = clock
	var amount: int = int(round(float(p["pay"]) * COMBO_MUL[combo - 1]))
	var paid: int = Progress.pay_once("prank." + id, "done", {"done": amount}, String(p["title"]))
	var lines: PackedStringArray = PackedStringArray()
	if combo >= 2:
		lines.append(T_COMBO % combo)
	for r: String in _rewards():
		lines.append(T_UNLOCK % reward_name(r))
	var head: String = String(ctx.get("headline", ""))
	show_card(T_CARD % [String(p["title"]), paid] if paid > 0 else T_CARD_NOPAY % String(p["title"]), lines, head)
	sound("stamp", ppos(), 2.0)
	log_ticks.append({"id": id, "paid": paid, "combo": combo, "t": clock})
	PrankReactions.play(self, id, ctx)
	ticked.emit(id, paid, combo)
	return true


## Unlocks every reward the prank count has reached; returns the ids unlocked now.
func _rewards() -> PackedStringArray:
	var out := PackedStringArray()
	var n: int = Progress.count("prank")
	for r: Array in REWARDS:
		if n >= int(r[0]) and Progress.unlock(String(r[1])):
			out.append(String(r[1]))
	return out


# ---------------------------------------------------------------------------
# The card
# ---------------------------------------------------------------------------
func show_card(title: String, lines: PackedStringArray = PackedStringArray(), headline: String = "") -> void:
	var c: Dictionary = {"title": title, "lines": lines, "headline": headline}
	cards.append(c)
	_card_queue.append(c)


func card_visible() -> bool:
	return card_panel != null and card_panel.visible


func _build_card() -> void:
	card_layer = CanvasLayer.new()
	card_layer.name = "PrankCard"
	card_layer.layer = 7
	add_child(card_layer)
	var holder := Control.new()
	holder.name = "Holder"
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_layer.add_child(holder)
	card_panel = PanelContainer.new()
	card_panel.name = "Card"
	card_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_panel.anchor_left = 0.5
	card_panel.anchor_right = 0.5
	card_panel.anchor_top = 0.24
	card_panel.anchor_bottom = 0.24
	card_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.03, 0.13, 0.94)
	sb.border_color = Color("#FF4FA3")
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 26.0
	sb.content_margin_right = 26.0
	sb.content_margin_top = 12.0
	sb.content_margin_bottom = 14.0
	card_panel.add_theme_stylebox_override("panel", sb)
	holder.add_child(card_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	card_panel.add_child(col)
	card_title = _ui_label(30, Color("#FFE14D"))
	col.add_child(card_title)
	card_sub = _ui_label(19, Color("#3FF2FF"))
	col.add_child(card_sub)
	card_panel.visible = false


func _ui_label(size: int, col: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color("#1B0F33"))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _tick_card(dt: float) -> void:
	if card_panel == null:
		return
	var hold: bool = HudSlots.quiet() or (roam != null and is_instance_valid(roam) and roam.get("cine_player") != null)
	if _card_left > 0.0:
		if hold:
			card_panel.visible = false        # a mission or a cinematic took the screen: the card is dropped
			_card_left = 0.0
			return
		_card_left -= dt
		var a: float = clampf(_card_left / 0.3, 0.0, 1.0) * clampf((CARD_S - _card_left) / 0.12, 0.0, 1.0)
		card_panel.modulate.a = a
		card_panel.scale = Vector2.ONE * lerpf(1.25, 1.0, clampf((CARD_S - _card_left) / 0.12, 0.0, 1.0))
		if _card_left <= 0.0:
			card_panel.visible = false
		return
	if _card_queue.is_empty() or hold:
		return
	var c: Dictionary = _card_queue.pop_front()
	var sub: PackedStringArray = PackedStringArray()
	if String(c["headline"]) != "":
		card_title.text = String(c["headline"])
		sub.append(String(c["title"]))
	else:
		card_title.text = String(c["title"])
	sub.append_array(c["lines"])
	card_sub.text = "\n".join(sub)
	card_sub.visible = not sub.is_empty()
	card_panel.visible = true
	card_panel.reset_size()
	card_panel.pivot_offset = card_panel.size * 0.5
	_card_left = CARD_S


# ---------------------------------------------------------------------------
# Bubbles
# ---------------------------------------------------------------------------
func _bubble_label() -> Label3D:
	var l := Label3D.new()
	l.name = "Bubble"
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.fixed_size = true
	l.pixel_size = 0.0011
	l.font_size = 44
	l.outline_size = 12
	l.modulate = Color("#FFFFFF")
	l.outline_modulate = Color(0.08, 0.04, 0.12, 0.95)
	l.no_depth_test = true
	l.top_level = true
	l.visible = false
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.width = 640.0
	return l


## A line over a node (followed) or at a world point, for `secs`. At most BUBBLE_MAX bubbles show: a third line takes
## the place of the one closest to its end. A new line over a node that already speaks replaces its line (never two
## bubbles stacked on one head).
func say(at: Variant, text: String, secs: float = 2.5) -> Label3D:
	var shown: int = 0
	var free_i: int = -1
	var soonest: int = -1
	var same: int = -1
	for i: int in _bubbles.size():
		if _bubbles[i].visible and at is Node3D and _bubble_follow[i] == at:
			same = i
		if _bubbles[i].visible:
			shown += 1
			if soonest < 0 or _bubble_left[i] < _bubble_left[soonest]:
				soonest = i
		elif free_i < 0:
			free_i = i
	var k: int = same if same >= 0 else (free_i if (free_i >= 0 and shown < BUBBLE_MAX) else soonest)
	if k < 0:
		k = 0
	var l: Label3D = _bubbles[k]
	l.text = text
	l.visible = true
	_bubble_left[k] = secs
	_bubble_follow[k] = at if at is Node3D else null
	if at is Vector3:
		l.global_position = at
	elif at is Node3D and (at as Node3D).is_inside_tree():
		l.global_position = (at as Node3D).global_position + Vector3(0.0, 2.25, 0.0)
	return l


func bubbles_shown() -> int:
	var n: int = 0
	for l: Label3D in _bubbles:
		if l.visible:
			n += 1
	return n


func _tick_bubbles(dt: float) -> void:
	for i: int in _bubbles.size():
		if not _bubbles[i].visible:
			continue
		_bubble_left[i] -= dt
		if _bubble_left[i] <= 0.0:
			_bubbles[i].visible = false
			_bubble_follow[i] = null
			continue
		var f: Variant = _bubble_follow[i]
		if f != null:
			if is_instance_valid(f) and (f as Node3D).is_inside_tree():
				_bubbles[i].global_position = (f as Node3D).global_position + Vector3(0.0, 2.25, 0.0)
			else:
				_bubble_follow[i] = null


# ---------------------------------------------------------------------------
# Actors
# ---------------------------------------------------------------------------
## One person for a joke, standing at `at` and facing `face_to`. kind: "resident" (pyjamas), "tank_top", "guard",
## "aunty", "neighbour". Freed after `secs` (at most ACTOR_MAX_S). The node's child "Model" is the CharacterBuilder
## body.
func spawn_actor(kind: String, at: Vector3, face_to: Vector3, secs: float = 12.0) -> Node3D:
	while _actors.size() >= ACTOR_CAP:
		_free_actor(0)
	PerfOverlay.mark("Sổ tay: người phản ứng")
	var seed_v: int = 4100 + _actors.size() * 17 + int(clock * 10.0) % 97
	var opts: Dictionary = {"seed": seed_v}
	match kind:
		"resident":
			var pj: Color = [Color("#8FB7E8"), Color("#E89BB8"), Color("#A8D8A0")][seed_v % 3]
			opts["preset"] = "casual"
			opts["shirt_color"] = pj
			opts["trousers_color"] = pj.darkened(0.08)
		"tank_top":
			opts["preset"] = "casual"
			opts["female"] = false
			opts["shirt_color"] = Color("#F2F0EA")
			opts["trousers_color"] = Color("#2F3A52")
		"guard":
			opts["preset"] = "guard"
		"aunty":
			opts["preset"] = "casual"
			opts["female"] = true
			opts["shirt_color"] = Color("#C9577A")
			opts["trousers_color"] = Color("#3A2E44")
		"sweeper":                                # the street cleaner of cuop_choi: the orange vest of the city
			opts["preset"] = "casual"
			opts["female"] = true
			opts["shirt_color"] = Color("#F07F1E")
			opts["trousers_color"] = Color("#2F4F3A")
		"rider":
			opts["preset"] = "casual"
			opts["female"] = false
		"cook":                                   # cô Tư of the canteen
			opts["preset"] = "cook"
			opts["female"] = true
		"lecturer", "vovinam", "master", "student":
			opts["preset"] = kind
		"mr_t":                                   # Officer.LOOKS["mr_t"]
			opts["preset"] = "lecturer"
			opts["seed"] = 1995
			opts["glasses"] = true
		_:
			opts["preset"] = "casual"
	var root := Node3D.new()
	root.name = "Actor_" + kind
	var model: Node3D = CharacterBuilder.build(opts)
	model.name = "Model"
	root.add_child(model)
	add_child(root, true)                 # readable names for duplicates: Actor_neighbour2
	root.global_position = at
	face(root, face_to)
	_actors.append([root, clock + minf(secs, ACTOR_MAX_S)])
	return root


func actor_model(a: Node3D) -> Node3D:
	return a.get_node_or_null("Model") as Node3D if is_instance_valid(a) else null


func actors() -> Array:
	var out: Array = []
	for e: Array in _actors:
		if is_instance_valid(e[0]):
			out.append(e[0])
	return out


func face(a: Node3D, to: Vector3) -> void:
	var m: Node3D = actor_model(a)
	if m == null:
		return
	var d := Vector3(to.x - a.global_position.x, 0.0, to.z - a.global_position.z)
	if d.length_squared() > 1e-4:
		m.rotation.y = atan2(-d.x, -d.z)


func play_clip(a: Node3D, clip: String, secs: float = -1.0) -> void:
	var m: Node3D = actor_model(a)
	if m:
		CharacterBuilder.play(m, clip, secs)


## Walks the actor to `to` at `speed` m/s (flat), then calls on_arrive.
func walk_to(a: Node3D, to: Vector3, speed: float, on_arrive: Callable = Callable()) -> void:
	_stop_mover(a)
	_movers.append({"node": a, "to": to, "chase": null, "speed": speed, "until": INF, "arrive": on_arrive, "near": 0.4})
	_set_anim(a, speed)


## Runs after `target` for `secs` at `speed`, stopping `near` metres short; on_end when the time is up or it got there.
func chase(a: Node3D, target: Node3D, speed: float, secs: float, near: float = 1.2, on_end: Callable = Callable()) -> void:
	_stop_mover(a)
	_movers.append({"node": a, "to": Vector3.ZERO, "chase": target, "speed": speed, "until": clock + secs, "arrive": on_end, "near": near})
	_set_anim(a, speed)


## Drops a code-built prop from where it is down to `to` under gravity, tumbling; kept `secs` like an actor.
func drop(n: Node3D, to: Vector3, secs: float = 12.0) -> void:
	keep(n, secs)
	_movers.append({"node": n, "to": to, "chase": null, "speed": 0.0, "until": INF, "arrive": Callable(), "near": 0.0,
		"fall": true, "vy": 0.0})


## A little jump of a visual node (a pedestrian's model): `h` metres, `dur` seconds, starting `delay` seconds from now.
func hop(n: Node3D, h: float, dur: float, delay: float = 0.0) -> void:
	_movers.append({"node": n, "to": Vector3.ZERO, "chase": null, "speed": 0.0, "until": INF, "arrive": Callable(), "near": 0.0,
		"hop": true, "t0": clock + delay, "dur": maxf(dur, 0.05), "h": h, "base": n.position.y})


## Keeps a code-built prop for `secs` (freed with the actors, counted in ACTOR_CAP).
func keep(n: Node3D, secs: float) -> void:
	while _actors.size() >= ACTOR_CAP:
		_free_actor(0)
	if n.get_parent() == null:
		add_child(n)
	_actors.append([n, clock + minf(secs, ACTOR_MAX_S)])


func _stop_mover(a: Node3D) -> void:
	for i: int in range(_movers.size() - 1, -1, -1):
		if _movers[i]["node"] == a:
			_movers.remove_at(i)


func _set_anim(a: Node3D, speed: float) -> void:
	var m: Node3D = actor_model(a)
	if m:
		CharacterBuilder.set_speed(m, speed)
		CharacterBuilder.set_param(m, "run", clampf((speed - 2.0) / 3.0, 0.0, 1.0))


func _tick_movers(dt: float) -> void:
	for i: int in range(_movers.size() - 1, -1, -1):
		var mv: Dictionary = _movers[i]
		var a: Variant = mv["node"]
		if not is_instance_valid(a):
			_movers.remove_at(i)
			continue
		var n: Node3D = a
		if mv.has("hop"):
			var k: float = (clock - float(mv["t0"])) / float(mv["dur"])
			if k < 0.0:
				continue
			if k >= 1.0:
				n.position.y = float(mv["base"])
				_movers.remove_at(i)
			else:
				n.position.y = float(mv["base"]) + 4.0 * float(mv["h"]) * k * (1.0 - k)
			continue
		if mv.has("fall"):
			var vy: float = float(mv["vy"]) + 9.8 * dt
			mv["vy"] = vy
			var lim: Vector3 = mv["to"]
			var y: float = n.global_position.y - vy * dt
			if y <= lim.y:
				n.global_position = lim
				n.rotation = Vector3(0.0, n.rotation.y, 0.0)
				_movers.remove_at(i)
			else:
				n.global_position = Vector3(lim.x, y, lim.z)
				n.rotate_x(dt * 9.0)
			continue
		var tgt: Vector3 = mv["to"]
		var ch: Variant = mv["chase"]
		if ch != null:
			if not is_instance_valid(ch):
				_movers.remove_at(i)
				_set_anim(n, 0.0)
				continue
			tgt = (ch as Node3D).global_position
		var d := Vector3(tgt.x - n.global_position.x, 0.0, tgt.z - n.global_position.z)
		var dist: float = d.length()
		var done: bool = dist <= float(mv["near"]) or clock >= float(mv["until"])
		if not done:
			var step: float = minf(float(mv["speed"]) * dt, dist - float(mv["near"]) * 0.5)
			n.global_position += d / maxf(dist, 1e-4) * maxf(step, 0.0)
			face(n, tgt)
		if done:
			_movers.remove_at(i)
			_set_anim(n, 0.0)
			var cb: Callable = mv["arrive"]
			if cb.is_valid():
				cb.call()


func _free_actor(i: int) -> void:
	var e: Array = _actors[i]
	_actors.remove_at(i)
	if is_instance_valid(e[0]):
		_stop_mover(e[0])
		(e[0] as Node).queue_free()


func _tick_actors() -> void:
	for i: int in range(_actors.size() - 1, -1, -1):
		if not is_instance_valid(_actors[i][0]) or clock >= float(_actors[i][1]):
			_free_actor(i)


# ---------------------------------------------------------------------------
# Time
# ---------------------------------------------------------------------------
## Runs fn after `secs` game seconds. A lambda must not capture a node that may be freed meanwhile (Godot reports the
## freed capture): use later_for for those.
func later(secs: float, fn: Callable) -> void:
	_later.append([clock + secs, fn, null])


## Runs fn(n) after `secs` game seconds, only if n is still alive then (n is held by a WeakRef, never captured).
func later_for(n: Object, secs: float, fn: Callable) -> void:
	_later.append([clock + secs, fn, weakref(n)])


func _tick_later() -> void:
	if _later.is_empty():
		return
	var any_due := false                  # most frames nothing is due: look first, allocate only then
	for e: Array in _later:
		if clock >= float(e[0]):
			any_due = true
			break
	if not any_due:
		return
	var due: Array = []
	for i: int in range(_later.size() - 1, -1, -1):
		if clock >= float(_later[i][0]):
			due.append(_later[i])
			_later.remove_at(i)
	for k: int in range(due.size() - 1, -1, -1):
		var fn: Callable = due[k][1]
		if not fn.is_valid():
			continue
		var wr: Variant = due[k][2]
		if wr == null:
			fn.call()
			continue
		var o: Object = (wr as WeakRef).get_ref()
		if o != null and is_instance_valid(o):
			fn.call(o)


func _process(delta: float) -> void:
	if not manual:
		advance(delta)


## One step of `dt` game seconds: the cut check, the clock, the 2 Hz detector tick, timers, actors, bubbles, the card.
func advance(dt: float) -> void:
	sync_cut()
	clock += dt
	_tick_acc += dt
	if _tick_acc >= TICK_S:
		_tick_acc = fmod(_tick_acc, TICK_S)
		tick_detectors()
	_tick_later()
	if not _movers.is_empty():
		_tick_movers(dt)
	if not _actors.is_empty():
		_tick_actors()
	for x: Variant in extras:
		if is_instance_valid(x):
			(x as Object).call("advance", dt)
	_tick_bubbles(dt)
	_tick_card(dt)


func tick_detectors() -> void:
	sync_cut()
	if not armed() or refused():
		return
	if not _queued.is_empty():
		var q: Array = _queued.duplicate()
		_queued.clear()
		for e: Array in q:
			tick_off(String(e[0]), e[1])
	for d: PrankDetectors.Detector in detectors:
		if d.ticks:
			d.tick()
	EmoteEffects.tick(self)


## A cut starts (cut_active() rises): clear_scene() and scene_cut now. Cheap (a few property reads); every frame.
func sync_cut() -> void:
	var cut: bool = cut_active()
	if cut and not _cut:
		_cut = true
		clear_scene()
	_cut = cut


## FreeRoam.play_cinematic adds its CinePlayer to the roam before it sets cine_player and pauses: the cut starts here.
func _on_roam_child(n: Node) -> void:
	if n is CinePlayer and not _cut:
		_cut = true
		clear_scene()


## EmoteDirector.started / finished: the emotes' world effects (EmoteEffects).
func _on_emote_started(id: String) -> void:
	EmoteEffects.started(self, id)


func _on_emote_finished(id: String, _cancelled: bool) -> void:
	EmoteEffects.finished(self, id)
