# File: res://scripts/progress/Payouts.gd
# The Cóc Vàng pay tables of Wave 8 (spec 2026-11-17-waves-8-9-master-design.md section 3.2): one place to tune every
# payment, and the "+N Cóc Vàng" toast of free roam (spec 2.7: TOP_RIGHT, order 15, under the money counter).
# Every payment goes through Progress.earn or Progress.pay_once; the call sites are:
#   story mission rank  StoryDirector.record_rank   pay_story(beat, rank)    MISSION, once per rank, a better rank pays
#                                                                            the difference ("story.<beat id>")
#   side activity       StorySideActivities._on_done  pay_side(id, rank)     SIDE_FIRST the first time at a rank (the
#                                                                            difference, "side.<id>"), else SIDE_REPEAT
#   lost student card   Collectibles                  CARD, CARD_RETURN per five returned
#   wanted escape       Reactions                     ESCAPE_PER_STAR, at most once per ESCAPE_GAP_S
#   milestones          ProfilePage                   MILESTONES (25 / 50 / 75 / 100 %)
#   class level passed  StoryDirector.on_class_result class_pay(id, level, rank, main)   Wave 9: CLASS_* once per level
#                                                                            and rank ("class.<id>_<level>"), else
#                                                                            CLASS_AGAIN; StageManager pays no RANK_COINS
#                                                                            for a class
# Other streams' rows (pranks: MischiefBook, near-miss chains: RideFeel) keep their own numbers in their files.
# No GameFX / StageManager / StoryDirector identifiers here (class_name scripts compile before the autoloads in tests).
class_name Payouts
extends RefCounted

## Story mission rank (the 31 ranked beats of StoryRank.MISSIONS).
const MISSION: Dictionary = {"C": 40, "B": 70, "A": 110, "S": 160}
const FEAT: int = 30   # W11 story2 (spec 3.2, 17.9)
## Side activity, first time at a rank (the difference to the rank paid before).
const SIDE_FIRST: Dictionary = {"C": 100, "B": 180, "A": 280, "S": 400}
## Side activity, a finish that pays nothing new.
const SIDE_REPEAT: Dictionary = {"C": 25, "B": 45, "A": 70, "S": 100}
## A lost student card, and every five returned to Chú Bảy.
const CARD: int = 25
const CARD_RETURN: int = 100
const CARDS_PER_RETURN: int = 5
## A wanted escape: per star lost by escaping, at most once per ESCAPE_GAP_S.
const ESCAPE_PER_STAR: int = 40
const ESCAPE_GAP_S: float = 300.0
## Completion milestones: percentage -> {cv, unlock id ("" = the title only), what (the line of the page)}.
const MILESTONES: Array = [
	{"pct": 25, "cv": 300, "unlock": "", "what": "danh hiệu Dân chơi khu phố"},
	{"pct": 50, "cv": 500, "unlock": "bike.underglow_pink", "what": "đèn gầm \"Hồng neon\""},
	{"pct": 75, "cv": 800, "unlock": "outfit.huyen_thoai", "what": "\"Áo khoác Đại ca\""},
	{"pct": 100, "cv": 1500, "unlock": "bike.paint_gold", "what": "sơn xe \"Vàng Cóc\" và tượng cóc vàng cho phòng"},
]
const MILESTONE_EXTRA: Dictionary = {100: ["decor.coc_vang"]}

const R_STORY: String = "nhiệm vụ %s"
const R_SIDE: String = "việc phụ hạng %s"
const R_SIDE_AGAIN: String = "chơi lại việc phụ"


## The rank of a story beat: pays MISSION[rank] minus what was paid for the beat before. Returns the amount.
static func pay_story(beat_id: String, rank: String, title: String = "") -> int:
	if beat_id == "" or not MISSION.has(rank):
		return 0
	return Progress.pay_once("story." + beat_id, rank, MISSION, R_STORY % (title if title != "" else "hạng " + rank))


## A finished side activity: the first time at a rank pays the SIDE_FIRST difference; a finish that pays nothing new
## pays SIDE_REPEAT[rank]. Returns the amount.
static func pay_side(id: String, rank: String) -> int:
	if id == "" or not SIDE_FIRST.has(rank):
		return 0
	var n: int = Progress.pay_once("side." + id, rank, SIDE_FIRST, R_SIDE % rank)
	if n > 0:
		_shipper_bonus(id, n)
		return n
	if Progress.paid("side." + id) == "":
		return 0   # the [paid] line could not be written (a locked or unsaved profile): nothing, not even the repeat
	var r: int = int(SIDE_REPEAT[rank])
	Progress.earn(r, R_SIDE_AGAIN)
	_shipper_bonus(id, r)
	return r


## Wave 11 (spec 12.4): the delivery clothes ("Đồ shipper", Perks "delivery_pay") add their share to a delivery's pay.
static func _shipper_bonus(id: String, amount: int) -> void:
	if not id.begins_with("giao_"):
		return
	var extra: int = int(round(float(amount) * (Perks.mul("delivery_pay") - 1.0)))
	if extra > 0:
		Progress.earn(extra, "Đồ shipper")


## Wave 9 (spec 3.2, 7.2): a class level passed. The first pass of a level (or a better rank later, the difference)
## pays CLASS_BASE + CLASS_PER_LEVEL x level, + CLASS_A on A, + CLASS_S on S, x CLASS_MAIN when it is the day's tiết
## chính, x Perks.mul("class_pay") (Linh rank 3) ("class.<id>_<level>"); a pass that pays nothing new pays CLASS_AGAIN.
## Chuyên cần (Perks "class_bonus_cv") adds its Cóc Vàng to every pass. Returns the amount.
const CLASS_BASE: int = 50
const CLASS_PER_LEVEL: int = 25
const CLASS_A: int = 25
const CLASS_S: int = 50
const CLASS_MAIN: float = 1.5
const CLASS_AGAIN: int = 30
const R_CLASS: String = "%s cấp %d"
const R_CLASS_AGAIN: String = "học lại %s"
const R_CLASS_BONUS: String = "Chuyên cần"


## The pay table of one class level: rank -> Cóc Vàng (main: the day's tiết chính, x1.5).
static func class_table(level: int, main: bool = false) -> Dictionary:
	var base: int = CLASS_BASE + CLASS_PER_LEVEL * level
	var m: float = (CLASS_MAIN if main else 1.0) * Perks.mul("class_pay")   # review S9: Linh rank 3 (x1.15)
	return {"C": int(round(base * m)), "B": int(round(base * m)), "A": int(round((base + CLASS_A) * m)),
		"S": int(round((base + CLASS_S) * m))}


static func class_pay(id: String, level: int, rank: String, main: bool = false, name: String = "") -> int:
	var table: Dictionary = class_table(level, main)
	if id == "" or level < 1 or not table.has(rank):
		return 0
	var who: String = name if name != "" else id
	var source: String = "class.%s_%d" % [id, level]
	var n: int = Progress.pay_once(source, rank, table, R_CLASS % [who, level])
	if n <= 0:
		var had: String = Progress.paid(source)
		if had == "" or int(table[rank]) > int(table.get(had, 0)):
			return 0   # the [paid] line could not be written (first pass or a better rank): nothing, not even the repeat
		n = CLASS_AGAIN
		Progress.earn(n, R_CLASS_AGAIN % who)
	var bonus: int = int(round(Perks.add("class_bonus_cv")))
	if bonus > 0:
		Progress.earn(bonus, R_CLASS_BONUS)
	return n + maxi(bonus, 0)


## The milestone rows a percentage has reached.
static func milestones_at(pct: int) -> Array:
	var out: Array = []
	for m: Dictionary in MILESTONES:
		if pct >= int(m["pct"]):
			out.append(m)
	return out


## The first milestone not reached yet ({} at 100 %).
static func next_milestone(pct: int) -> Dictionary:
	for m: Dictionary in MILESTONES:
		if pct < int(m["pct"]):
			return m
	return {}


## The "+N Cóc Vàng" toast of free roam: a small panel claimed in HudSlots.TOP_RIGHT order 15 (under the money counter,
## above the story's phone toast at 20). It takes Progress.take_toasts() when it is built and on the bus signal toast(),
## shows one line for SHOW_S, the next after it, and waits while a mission holds the HUD (HudSlots.quiet()) or a
## cinematic plays (roam.cine_player). Built by FreeRoam in every mode.
class Toast extends PanelContainer:
	const SHOW_S: float = 2.6
	const MAX_QUEUE: int = 6
	const INK := Color("#0b1a06")
	const GREEN := Color("#9bea7a")
	var label: Label
	var roam: Node = null
	var queue: PackedStringArray = PackedStringArray()
	var shown: Array[String] = []   # tests: the lines shown (the last 32)
	var _t: float = 0.0

	func _init() -> void:
		name = "CoinToast"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		process_mode = Node.PROCESS_MODE_ALWAYS
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.03, 0.08, 0.03, 0.82)
		sb.border_color = GREEN
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(8)
		sb.content_margin_left = 12
		sb.content_margin_right = 12
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
		add_theme_stylebox_override("panel", sb)
		label = Label.new()
		label.add_theme_font_size_override("font_size", 17)
		label.add_theme_color_override("font_color", GREEN)
		label.add_theme_color_override("font_outline_color", INK)
		label.add_theme_constant_override("outline_size", 5)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(label)
		visible = false

	## parent: a CanvasLayer (the free-roam HUD); r: FreeRoam (its cine_player is read), may be null.
	func attach(parent: Node, r: Node = null) -> void:
		roam = r
		parent.add_child(self)
		HudSlots.claim(self, HudSlots.TOP_RIGHT, 15, {"fit": true})
		var b: Node = Progress.bus()
		if not b.is_connected("toast", _on_toast):
			b.connect("toast", _on_toast)
		_take()

	func _exit_tree() -> void:
		var b: Node = Progress.bus()
		if b != null and is_instance_valid(b) and b.is_connected("toast", _on_toast):
			b.disconnect("toast", _on_toast)

	func _on_toast(_text: String) -> void:
		_take()

	func _take() -> void:
		for s: String in Progress.take_toasts():
			queue.append(s)
		while queue.size() > MAX_QUEUE:
			queue.remove_at(0)

	func _blocked() -> bool:
		if HudSlots.quiet():
			return true
		return roam != null and is_instance_valid(roam) and roam.get("cine_player") != null

	func _process(delta: float) -> void:
		if _t > 0.0:
			_t -= delta
			if _t <= 0.0:
				visible = false
			return
		if queue.is_empty() or _blocked():
			return
		var s: String = queue[0]
		queue.remove_at(0)
		label.text = s
		shown.append(s)
		if shown.size() > 32:
			shown.remove_at(0)
		visible = true
		_t = SHOW_S
