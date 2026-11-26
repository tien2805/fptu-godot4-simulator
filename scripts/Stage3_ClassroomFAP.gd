# File: res://scripts/Stage3_ClassroomFAP.gd
# MÀN 3: "LỚP HỌC", a WarioWare class (Wave 9 stream class, spec 2026-11-17-waves-8-9-master-design.md 8.3).
# One screen, one verb at a time, the 3D classroom (Lab 402, the lecturer, ten classmates, the hero at the middle desk of
# the back row) as the stage. A session is a run of micro-requests: a big verb banner and a four-beat count on the drum
# (the request's time, 2.6 to 3.5 s by level; Dễ 20 % longer). The lecturer's patience is the lives ("KIÊN NHẪN CỦA CÔ: 3",
# four on Dễ, one less when the run to class was late, StageShell.late()). Every failure plays out in 3D: she walks one
# step of the way to the hero's desk, a classmate snickers, the camera turns from the seat and pushes in on her. At
# zero she is at the hero's desk: fail. A free miss (StageShell.free_misses(): the run's "ĐÚNG GIỜ", the perk of Linh)
# forgives one failure. The last request is the boss: the roll-call code.
#
# Verbs (VERBS): NHẬP MÃ (type the 4 characters on the projector), GẬT ĐẦU ([Space] on 3 of the 4 drum beats, window
# BEAT_WINDOW), GIẤU ĐIỆN THOẠI ([F] before she turns; the turn is telegraphed HIDE_TELL s by her head), TRẢ LỜI ([←] [↑]
# [→] picks 1 of 3; campus-life jokes), ĂN LẸ (hold [B] only while her back is turned until EAT_NEED s of eating; she turns
# twice), TẮT CHUÔNG ([X] within RING_WINDOW s of the ring when it is your phone; a decoy ring at another desk wants
# nothing), CHUYỀN MÃ (type the 4 characters a friend mouths: a bubble for RELAY_SHOW s), CHÉP BÀI ([A] [D] alternately
# COPY_PRESSES times), the grey "ĐỪNG ...!" banner (do nothing of that verb), the boss ĐIỂM DANH (a code in BOSS_TIME s:
# level 1 four clear characters on the projector; from level 2 three on the projector and three in a friend's message
# among decoys). A wrong character fails NHẬP MÃ and CHUYỀN MÃ (the portal rejects it; Dễ: it only clears the input);
# on the boss it clears the input, and on Thường the first one also costs a life. A failed boss (time out, caught)
# fails the class. The key of another verb of the level fails the request ("Sai yêu cầu": read the banner; while
# typing, letters are characters); keys of verbs the level has not shown do nothing. GẬT ĐẦU has its own drum: a
# count-in at 0, then dot k on target k (Dễ: a 0.2 s window). Every part of a combo runs its own time.
# Level 1 draws (after one of each verb) are weighted toward NHẬP MÃ (LEVELS[0]["weights"]), never three in a row.
# Levels (LEVELS, StageShell.level()): 1 the four first verbs, 10 requests, 3.5 s; 2 adds ĂN LẸ and TẮT CHUÔNG with
# decoys, a code of 6; 3 adds CHUYỀN MÃ and the grey banners; 4 adds two-verb combos and CHÉP BÀI; 5 "Thi giữa kỳ": she
# walks the aisle with a gaze cone on the floor; while it covers the hero's desk (telegraphed GAZE_TELL s by her head)
# any quiet action (typing, eating, copying) is caught; the boss has four decoys.
# Rank: S no life lost, A one, B two, C three (Dễ only); fail at zero. The result goes through StageShell.finish.
# Sloppy-bot tuning: tests/test_stage3_classroom.gd (reaction 0.35 s, 10 % wrong input).
# The old stage (FAP code over lagging Wi-Fi, then 60 s of sleepiness, hunger and typed IT trivia) is gone (spec 8.3).
class_name Stage3_ClassroomFAP
extends Node3D

@onready var projector_screen: MeshInstance3D = $Room/ProjectorScreen
@onready var hud: CanvasLayer = $HUD
@onready var camera: Camera3D = $Camera3D

enum Phase { INTRO, GAP, REQ, FAIL_BEAT, DONE }

const STAGE_ID: int = 3
const LIVES: int = 3
const LIVES_EASY: int = 4
const EASY_TIME: float = 1.2
const INTRO_S: float = 2.2
const GAP_S: float = 0.8              # between requests: the last result, then the next banner
const FAIL_BEAT_S: float = 1.3        # the 3D failure beat
const END_BEAT_S: float = 1.6         # the last beat before the card
const BEAT_WINDOW: float = 0.15
const BEAT_WINDOW_EASY: float = 0.2
const NOD_NEED: int = 3
const NOD_BAD_MAX: int = 2
const HIDE_TELL: float = 0.6
const EAT_NEED: float = 0.9
const EAT_TELL: float = 0.5
const EAT_FACE_S: float = 0.8
const RING_WINDOW: float = 1.0
const RELAY_SHOW: float = 1.2
const COPY_PRESSES: int = 6
const BOSS_TIME: float = 8.0
const GAZE_TELL: float = 0.6
const GAZE_ON_S: float = 0.9
const GAZE_GAP: Array[float] = [2.0, 3.0]
## Level 5: her walk around the middle desks (corners), the legs' lengths and the loop's length.
const AISLE_LOOP: Array[Vector3] = [Vector3(2.3, 0.0, -2.8), Vector3(2.3, 0.0, 0.4), Vector3(-2.3, 0.0, 0.4), Vector3(-2.3, 0.0, -2.8)]
const AISLE_LENS: Array[float] = [3.2, 4.6, 3.2, 4.6]
const AISLE_TOTAL: float = 15.6
const CODE_CHARS: String = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
## Time of a verb relative to the level's request time (reading a question, two turns of eating, a bubble to read).
const VERB_K: Dictionary = {"code": 1.0, "nod": 1.0, "hide": 1.0, "answer": 1.3, "eat": 1.5, "ring": 1.0, "relay": 1.2, "copy": 1.0}
const VERB_TEXT: Dictionary = {"code": "NHẬP MÃ", "nod": "GẬT ĐẦU", "hide": "GIẤU ĐIỆN THOẠI", "answer": "TRẢ LỜI",
	"eat": "ĂN LẸ", "ring": "TẮT CHUÔNG", "relay": "CHUYỀN MÃ", "copy": "CHÉP BÀI", "boss": "ĐIỂM DANH"}
const VERB_HINT: Dictionary = {"code": "Gõ 4 ký tự trên màn chiếu", "nod": "[Space] đúng nhịp trống, 3 lần",
	"hide": "[F] trước khi cô quay xuống", "answer": "[←] [↑] [→] chọn đáp án", "eat": "Giữ [B] khi cô quay lưng, buông khi cô quay lại",
	"ring": "[X] nếu là máy của bạn đổ chuông", "relay": "Gõ mã bạn nhép miệng", "copy": "[A] [D] luân phiên 6 lần",
	"boss": "Gõ mã điểm danh"}
const T_DONT: String = "ĐỪNG %s!"
const T_DONT_HINT: String = "Không làm gì cả"
const T_COMBO: String = "%s rồi %s!"
const T_LIVES: String = "KIÊN NHẪN CỦA CÔ: %d"
const T_LEVEL: String = "LỚP HỌC · CẤP %d"
const T_COUNT: String = "Yêu cầu %d/%d"
const T_FREE: String = "Miễn một lần"
const T_OK: String = "ĐẠT!"
const T_BOSS_SUB: String = "Màn chiếu: %s   ·   phần còn lại trong tin nhắn của bạn"
const TYPING: Array[String] = ["code", "relay", "boss"]
const T_WRONG_VERB: String = "Sai yêu cầu"
const T_WRONG_CODE: String = "Gõ sai mã"
const T_TIP: String = "Mẹo: nhìn đầu cô. Đầu quay là sắp quay xuống lớp."
const T_TIP_BOSS: String = "Mẹo: không điểm danh là vắng. Gõ mã chậm mà chắc, cô còn chờ."
const DONTABLE: Array[String] = ["code", "nod", "hide", "ring", "copy"]
const COMBO_VERBS: Array[String] = ["code", "nod", "hide", "copy", "ring"]
## The second part of a combo: this share of its verb's own time.
const COMBO_K: float = 0.9
const QUIET: Array[String] = ["code", "relay", "copy", "eat", "boss"]
## level -> {"count" (requests, the boss included), "time" (s each), "verbs", "boss_len", "decoys", "dont", "combo", "aisle",
## optional "weights" (verb -> weight of the draws after the one-of-each bag: a repeat is allowed, three in a row is not)}
const LEVELS: Array[Dictionary] = [
	{"count": 10, "time": 3.5, "verbs": ["code", "nod", "hide", "answer"], "boss_len": 4, "decoys": 0, "dont": 0.0, "combo": 0.0, "aisle": false,
		"weights": {"code": 0.6, "nod": 0.35, "answer": 0.15, "hide": 0.05}},
	{"count": 12, "time": 3.3, "verbs": ["code", "nod", "hide", "answer", "eat", "ring"], "boss_len": 6, "decoys": 2, "dont": 0.0, "combo": 0.0, "aisle": false},
	{"count": 12, "time": 3.0, "verbs": ["code", "nod", "hide", "answer", "eat", "ring", "relay"], "boss_len": 6, "decoys": 2, "dont": 0.25, "combo": 0.0, "aisle": false},
	{"count": 14, "time": 2.8, "verbs": ["code", "nod", "hide", "answer", "eat", "ring", "relay", "copy"], "boss_len": 6, "decoys": 2, "dont": 0.2, "combo": 0.3, "aisle": false},
	{"count": 16, "time": 2.6, "verbs": ["code", "nod", "hide", "answer", "eat", "ring", "relay", "copy"], "boss_len": 6, "decoys": 4, "dont": 0.2, "combo": 0.3, "aisle": true},
]
## "TRẢ LỜI!": [question, right answer, two wrong ones] (shuffled in the game). Campus life, never outside knowledge.
const QUESTIONS: Array = [
	["Cóc Vàng ở sân trường để làm gì?", "xin vía qua môn", "trang trí", "nuôi cho vui"],
	["Deadline 23:59, nộp lúc nào là đẹp?", "23:58", "tuần sau", "khi nào xong thì nộp"],
	["Gặp Mr.T ở hành lang thì?", "chào thầy", "giả vờ nghe điện thoại", "chạy"],
	["Wifi trường rớt, lỗi tại ai?", "tại số", "tại bạn", "tại con Lu"],
	["Điểm danh hộ bạn là?", "sai", "tình bạn đẹp", "dịch vụ 500 đồng"],
	["Căn tin đông nhất lúc?", "11 giờ 30", "3 giờ sáng", "giờ thi"],
	["Đi xe trong sân trường thì?", "xuống dắt bộ", "rồ ga", "bốc đầu"],
	["Bài tập nhóm 5 người, mấy người làm?", "1", "5", "6"],
	["Quên thẻ sinh viên thì?", "xin chú Bảy", "trèo rào", "về ngủ"],
	["Môn nào nợ nhiều nhất?", "môn dậy sớm", "Vovinam", "môn ăn"],
	["\"Học thật, đậu thật\" là của ai?", "của mình", "của Lọ Academy", "của Cóc Vàng"],
	["Gọi anh Duy lúc nào cũng nghe câu gì?", "\"Dịch:\"", "\"Alo\"", "\"Ai đó\""],
	["Slide ghi chữ \"quan trọng\" thì?", "chụp lại", "ngủ tiếp", "xin ra ngoài"],
	["Nhóm chat lớp im lặng lúc 23 giờ là vì?", "đang chạy deadline", "ngủ sớm hết", "wifi rớt"],
	["Cô hỏi \"cả lớp hiểu chưa?\" thì?", "dạ hiểu", "dạ chưa", "nhìn trần nhà"],
	["Ổ cắm điện trong lớp là của ai?", "người tới sớm", "giảng viên", "con Lu"],
	["Bàn cuối lớp gần cái gì nhất?", "máy lạnh", "cái bảng", "cửa căn tin"],
	["Mất vé gửi xe thì tìm ai?", "chú Bảy", "Mr.T", "cô căn tin"],
	["Laptop hết pin giữa giờ thì?", "mượn sạc bạn", "gõ lên bàn", "về ngủ"],
	["Điểm danh xong mới tới lớp thì?", "xin cô điểm lại", "về luôn", "đổ tại Lu"],
]

## Tests and sims: steps the session with _tick() by hand (no _process), no camera cut, no shell card at the end.
var manual: bool = false
var sim: bool = false
var rng_seed: int = 0
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var lvl: int = 1
var cfg: Dictionary = {}
var phase: int = Phase.INTRO
var phase_t: float = 0.0
var clock: float = 0.0
var is_stage_ended: bool = false
var won: bool = false
var queue: Array[Dictionary] = []
var req_i: int = -1
var req: Dictionary = {}      # {"verb", "dont", "parts", "part", "dur", "t", "beat"}
var cur: Dictionary = {}      # the current part: {"verb", "t", "dur", ...}
var lives: int = LIVES
var max_lives: int = LIVES
var free_left: int = 0
var lost: int = 0
var passed: int = 0
var fails: Array[String] = []        # the reason of each failure (tests)
var boss_time_left: float = 0.0
## The roll call failed (time out, caught): the class is failed whatever the patience left (no roll call, no
## attendance).
var boss_failed: bool = false
var result: Dictionary = {}
var last_result: String = ""         # "ok" | "fail" | "" of the last request
## Held keys of the hold verbs (ĂN LẸ).
var b_held: bool = false
## Level 5: the aisle walk and the gaze on the hero's desk.
var gaze_state: String = "off"       # "off" | "tell" | "on"
var gaze_t: float = 0.0
var gaze_on_at: float = -100.0
var gaze_next: float = 2.5
var aisle_d: float = 0.0
## The lecturer's state at her board: "board" (back turned) | "tell" (head turning) | "class" (facing the class).
var watch: String = "board"

# 3D
var lecturer: Node3D
var lecturer_bubble: Label3D
var hero: Node3D
var classmates: Array[Node3D] = []
var phone_mesh: MeshInstance3D
var phone_mat: StandardMaterial3D
var code_label3d: Label3D
var code_title3d: Label3D
var friend_bubble: Label3D
var decoy_phone: MeshInstance3D
var gaze_cone: MeshInstance3D
var gaze_mat: StandardMaterial3D
var approach: PackedVector3Array = PackedVector3Array()
var cam_home: Transform3D
var cam_fov: float = 65.0
# HUD
var banner_panel: PanelContainer
var banner_verb: Label
var banner_sub: Label
var banner_input: Label
var count_row: HBoxContainer
var count_dots: Array[Label] = []
var answers_row: HBoxContainer
var answer_labels: Array[Label] = []
var lives_panel: PanelContainer
var lives_label: Label
var level_label: Label
var progress_label: Label
var msg_panel: PanelContainer
var msg_label: Label
var eat_bar: ProgressBar
var _last_beat: int = -1
## The current part's drum times (its own clock, cur["t"]): tests and the sloppy bot's ears.
var drum_at: PackedFloat32Array = PackedFloat32Array()
## The input line of a code / relay / roll call ("A B _ _"), rebuilt only on a key (_typed_changed).
var typed_text: String = ""
## The last number the request line shows (the roll call's tenths, a count): -1 = redraw.
var _hud_n: int = -1


func _ready() -> void:
	_build_lab_402_world()
	_apply_projector_texture()
	_build_room_extras()
	_build_hud()
	GameFX.upgrade_scene_visuals(self, "morning_indoor")
	GameFX.music_play("stage3_classroom", 0.3)
	StageManager.typing_mode = true
	CameraDirector.ensure(self)
	start_session()


func _exit_tree() -> void:
	if is_instance_valid(StageManager):
		StageManager.typing_mode = false


## A new session at StageShell.level() (tests call it again for the next sim run).
func start_session() -> void:
	if rng_seed != 0:
		rng.seed = rng_seed
	else:
		rng.randomize()
	lvl = StageShell.level()
	cfg = LEVELS[lvl - 1]
	max_lives = (LIVES_EASY if StageShell.easy() else LIVES) - (1 if StageShell.late() else 0)
	lives = max_lives
	free_left = StageShell.free_misses()
	lost = 0
	passed = 0
	fails.clear()
	boss_failed = false
	boss_time_left = 0.0
	clock = 0.0
	is_stage_ended = false
	won = false
	result = {}
	b_held = false
	req = {}
	cur = {}
	req_i = -1
	gaze_state = "off"
	gaze_next = rng.randf_range(GAZE_GAP[0], GAZE_GAP[1])
	aisle_d = 0.0
	watch = "board"
	queue = _plan()
	phase = Phase.INTRO
	phase_t = 0.0
	if lecturer:
		lecturer.position = approach[0]
		lecturer.rotation.y = 0.0
		lecturer_bubble.text = "Cả lớp chú ý. Điểm danh cuối giờ."
	if gaze_cone:
		gaze_cone.visible = bool(cfg["aisle"])
	_set_banner("CẤP %d" % lvl, "Làm đúng từng yêu cầu. Cô hết kiên nhẫn là trượt.", false)
	_refresh_hud()


## The request list of a session: every verb of the level once (shuffled), the rest drawn without repeating the last
## verb, grey "ĐỪNG" banners and two-verb combos by the level's rates, the boss last.
func _plan() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var verbs: Array = cfg["verbs"]
	var n: int = int(cfg["count"]) - 1
	var bag: Array = verbs.duplicate()
	for i: int in range(bag.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: Variant = bag[i]
		bag[i] = bag[j]
		bag[j] = tmp
	var prev: String = ""
	var prev2: String = ""
	for i: int in n:
		var v: String = ""
		if i < bag.size():
			v = String(bag[i])
		elif cfg.has("weights"):
			var wts: Dictionary = cfg["weights"]
			if prev != "" and prev == prev2:
				wts = wts.duplicate()
				wts.erase(prev)           # a repeat is fine, three in a row is not
			v = _weighted(wts)
		else:
			v = String(verbs[rng.randi_range(0, verbs.size() - 1)])
			var guard: int = 0
			while v == prev and guard < 8:
				v = String(verbs[rng.randi_range(0, verbs.size() - 1)])
				guard += 1
		var r: Dictionary = {"verb": v, "dont": false, "parts": [v]}
		if i >= 2 and float(cfg["combo"]) > 0.0 and COMBO_VERBS.has(v) and rng.randf() < float(cfg["combo"]):
			var w: String = COMBO_VERBS[rng.randi_range(0, COMBO_VERBS.size() - 1)]
			if w != v and verbs.has(w):
				r["parts"] = [v, w]
		elif i >= 1 and float(cfg["dont"]) > 0.0 and DONTABLE.has(v) and rng.randf() < float(cfg["dont"]):
			r["dont"] = true
		out.append(r)
		prev2 = prev
		prev = v
	out.append({"verb": "boss", "dont": false, "parts": ["boss"]})
	return out


## One verb drawn by weight.
func _weighted(w: Dictionary) -> String:
	var total: float = 0.0
	for k: Variant in w:
		total += float(w[k])
	var x: float = rng.randf() * total
	for k: Variant in w:
		x -= float(w[k])
		if x < 0.0:
			return String(k)
	return String(w.keys()[0])


## The nod's window around each beat (Dễ: wider).
func _beat_window() -> float:
	return BEAT_WINDOW_EASY if StageShell.easy() else BEAT_WINDOW


func _time_k() -> float:
	return EASY_TIME if StageShell.easy() else 1.0


func _beat_len() -> float:
	return float(cfg["time"]) * _time_k() / 4.0


# ===========================================================================
# LOOP
# ===========================================================================
func _process(delta: float) -> void:
	if manual or is_stage_ended:
		return
	_tick(delta)


func _tick(delta: float) -> void:
	if is_stage_ended:
		return
	clock += delta
	phase_t += delta
	if bool(cfg["aisle"]):
		_tick_aisle(delta)
	match phase:
		Phase.INTRO:
			if phase_t >= INTRO_S:
				_next_request()
		Phase.GAP:
			if phase_t >= GAP_S:
				_next_request()
		Phase.REQ:
			_tick_request(delta)
		Phase.FAIL_BEAT:
			if phase_t >= FAIL_BEAT_S:
				if lives <= 0 or boss_failed:
					_end(false)
				else:
					_to_gap()
		Phase.DONE:
			pass


func _next_request() -> void:
	req_i += 1
	if req_i >= queue.size():
		_end(true)
		return
	req = queue[req_i].duplicate(true)
	req["part"] = 0
	req["t"] = 0.0
	req["start"] = clock
	# the banner's total: the first part's time plus COMBO_K of every later part's own time (each part runs its own)
	var dur: float = 0.0
	var pi: int = 0
	for p: Variant in req["parts"]:
		dur += _part_dur(String(p)) * (1.0 if pi == 0 or String(p) == "nod" else COMBO_K)
		pi += 1
	req["dur"] = dur
	_last_beat = -1
	phase = Phase.REQ
	phase_t = 0.0
	_start_part(String((req["parts"] as Array)[0]))
	_show_request()


func _part_dur(v: String) -> float:
	if v == "boss":
		return BOSS_TIME * _time_k()
	if v == "nod":
		return _beat_len() * 4.0 + _beat_window()
	return float(cfg["time"]) * _time_k() * float(VERB_K.get(v, 1.0))


## The state of one part: what the verb needs, drawn once inside the part's own time (`part_k` x the verb's time: COMBO_K
## for the second part of a combo; a nod always gets its four beats).
func _start_part(v: String, part_k: float = 1.0) -> void:
	cur = {"verb": v, "t": 0.0, "dur": _part_dur(v) * (1.0 if v == "nod" else part_k), "dont": bool(req.get("dont", false))}
	_last_beat = -1                   # every part counts its own drum (a nod inside a combo starts on its count-in)
	drum_at.clear()
	var d: float = float(cur["dur"])
	match v:
		"code", "relay":
			cur["code"] = _code(4)
			cur["typed"] = ""
		"boss":
			var n: int = int(cfg["boss_len"])
			cur["code"] = _code(n)
			cur["typed"] = ""
			cur["shown"] = String(cur["code"]) if n <= 4 else String(cur["code"]).substr(0, 3)
			var lines: Array[String] = []
			if n > 4:
				var real: String = String(cur["code"]).substr(3)
				var labels: Array[String] = ["mã hôm qua", "mã lớp bên", "mã môn khác", "mã thử của cô"]
				lines.append("MÃ LỚP MÌNH: %s" % real)
				for k: int in int(cfg["decoys"]):
					lines.append("%s: %s" % [labels[k % labels.size()], _code(3)])
				for i: int in range(lines.size() - 1, 0, -1):
					var j: int = rng.randi_range(0, i)
					var tmp: String = lines[i]
					lines[i] = lines[j]
					lines[j] = tmp
			cur["msg"] = lines
		"nod":
			cur["good"] = 0
			cur["bad"] = 0
			cur["hit_beats"] = []
		"hide":
			cur["turn_at"] = rng.randf_range(0.5, maxf(0.6, d - HIDE_TELL - 0.25))
			cur["hidden"] = false
		"answer":
			var q: Array = QUESTIONS[rng.randi_range(0, QUESTIONS.size() - 1)]
			var opts: Array = [q[1], q[2], q[3]]
			var order: Array[int] = [0, 1, 2]
			for i: int in range(2, 0, -1):
				var j: int = rng.randi_range(0, i)
				var tmp: int = order[i]
				order[i] = order[j]
				order[j] = tmp
			cur["question"] = String(q[0])
			cur["options"] = [String(opts[order[0]]), String(opts[order[1]]), String(opts[order[2]])]
			cur["right"] = order.find(0)
		"eat":
			var a: float = rng.randf_range(0.9, 1.5)
			var b: float = a + EAT_FACE_S + rng.randf_range(0.9, 1.3)
			cur["faces"] = [[a, a + EAT_FACE_S], [b, b + EAT_FACE_S]]
			cur["eaten"] = 0.0
		"ring":
			cur["ring_at"] = rng.randf_range(0.4, maxf(0.5, d - RING_WINDOW * _time_k() - 0.2))
			cur["mine"] = lvl < 2 or rng.randf() >= 0.35 or bool(cur["dont"])
			cur["rung"] = false
		"copy":
			cur["presses"] = 0
			cur["last_key"] = ""
	if v == "eat":
		watch = "board"


func _code(n: int) -> String:
	var s: String = ""
	for i: int in n:
		s += CODE_CHARS[rng.randi_range(0, CODE_CHARS.length() - 1)]
	return s


func _tick_request(delta: float) -> void:
	req["t"] = float(req["t"]) + delta
	cur["t"] = float(cur["t"]) + delta
	var t: float = float(cur["t"])
	var v: String = String(cur["verb"])
	# the drum, per part. GẬT ĐẦU: on its own beat grid, the count-in at 0 and dot k exactly on target k (k * beat);
	# every other verb: four beats over the part's time.
	var nod: bool = v == "nod"
	var bl: float = _beat_len() if nod else float(cur["dur"]) / 4.0
	var beat: int = int((t + 0.0001) / bl)
	if beat != _last_beat and beat <= (4 if nod else 3):
		_last_beat = beat
		_drum(beat, nod)
	if bool(cur["dont"]):
		if t >= float(cur["dur"]):
			_pass_part()
		elif v == "ring" and not bool(cur["rung"]) and t >= float(cur["ring_at"]):
			_ring_start()
		return
	match v:
		"hide":
			var ta: float = float(cur["turn_at"])
			if bool(cfg["aisle"]):
				# level 5: her gaze on the desk is the turn (telegraphed by the cone)
				# (only a gaze whose whole telegraph fell inside this request counts: no unseen turn)
				if gaze_state == "on" and not bool(cur["hidden"]) and gaze_on_at - float(req["start"]) >= GAZE_TELL * _time_k():
					_fail_part("Cô thấy điện thoại trên bàn")
					return
			elif t >= ta and t < ta + HIDE_TELL * _time_k():
				_set_watch("tell")
			elif t >= ta + HIDE_TELL * _time_k():
				_set_watch("class")
				if not bool(cur["hidden"]):
					_fail_part("Cô quay xuống, điện thoại vẫn sáng")
					return
		"eat":
			var facing: bool = false
			var telling: bool = false
			if bool(cfg["aisle"]):
				facing = gaze_state == "on"
				telling = gaze_state == "tell"
			else:
				for f: Variant in cur["faces"]:
					var fa: Array = f
					if t >= float(fa[0]) and t < float(fa[1]):
						facing = true
					elif t >= float(fa[0]) - EAT_TELL * _time_k() and t < float(fa[0]):
						telling = true
				_set_watch("class" if facing else ("tell" if telling else "board"))
			if b_held:
				if facing:
					_fail_part("Cô thấy bạn đang nhai")
					return
				cur["eaten"] = float(cur["eaten"]) + delta
				if float(cur["eaten"]) >= EAT_NEED:
					_pass_part()
					return
		"ring":
			if not bool(cur["rung"]) and t >= float(cur["ring_at"]):
				_ring_start()
			elif bool(cur["rung"]) and t >= float(cur["ring_at"]) + RING_WINDOW * _time_k():
				if bool(cur["mine"]):
					_fail_part("Chuông điện thoại của bạn reo cả lớp")
				else:
					_pass_part()
				return
		"relay":
			if friend_bubble and not cur.has("mouthed") and t >= RELAY_SHOW * _time_k():
				cur["mouthed"] = true          # once: the bubble stops showing the code
				friend_bubble.text = "..."
	if v == "boss":
		boss_time_left = maxf(0.0, float(cur["dur"]) - t)
	if t >= float(cur["dur"]):
		_fail_part("Hết giờ")
		return
	_refresh_request_hud()


# ===========================================================================
# INPUT (keys go to _key; the bots of the tests call it directly)
# ===========================================================================
func _unhandled_input(event: InputEvent) -> void:
	if is_stage_ended or not (event is InputEventKey):
		return
	var k: InputEventKey = event
	if k.echo or k.physical_keycode == KEY_ESCAPE:
		return
	if bot_key(k.physical_keycode, k.pressed):
		get_viewport().set_input_as_handled()


## One key press (pressed = true) or release. true when the stage used it.
func bot_key(key: int, pressed: bool) -> bool:
	if key == KEY_B:
		b_held = pressed
	if not pressed or phase != Phase.REQ or cur.is_empty():
		return key == KEY_B
	var v: String = String(cur["verb"])
	var ch: String = _char_of(key)
	if bool(cur["dont"]):
		if _key_of_verb(v, key, ch):
			_fail_part("Bảng xám: đừng làm")
			return true
		return ch != "" or key in [KEY_SPACE, KEY_F, KEY_X, KEY_A, KEY_D]
	if bool(cfg["aisle"]) and gaze_state == "on" and QUIET.has(v) and (ch != "" or key in [KEY_A, KEY_D, KEY_B]):
		_fail_part("Cô đang nhìn đúng bàn bạn")
		return true
	# the key of another verb of this level fails (read the banner); letters are characters while typing; the keys of
	# verbs the level has not shown yet do nothing
	var kv: String = _verb_of_key(key)
	if kv != "" and kv != v and (cfg["verbs"] as Array).has(kv) and not (TYPING.has(v) and ch != ""):
		_fail_part(T_WRONG_VERB)
		return true
	match v:
		"code", "relay", "boss":
			if ch == "":
				return false
			var code: String = String(cur["code"])
			var typed: String = String(cur["typed"])
			if code[typed.length()] == ch:
				typed += ch
				cur["typed"] = typed
				_typed_changed()
				if not sim:
					GameFX.play_sfx("typing", -10.0, 1.2)
				if typed == code:
					_pass_part()
			elif v != "boss" and not StageShell.easy():
				_fail_part(T_WRONG_CODE)      # the portal rejects a wrong code (Dễ and the boss: retype)
			else:
				cur["typed"] = ""
				_typed_changed()
				cur["wrong"] = int(cur.get("wrong", 0)) + 1
				if not sim:
					GameFX.play_sfx("error", -8.0)
				# the roll call on Thường: the first wrong character costs her patience once (the portal logs it), later
				# ones only cost time
				if v == "boss" and int(cur["wrong"]) == 1 and not StageShell.easy():
					_lose_life_in_place(T_WRONG_CODE)
			return true
		"nod":
			if key != KEY_SPACE:
				return false
			var bl: float = _beat_len()
			var t: float = float(cur["t"])
			var k: int = roundi(t / bl)
			if k >= 1 and k <= 4 and absf(t - float(k) * bl) <= _beat_window() and not (cur["hit_beats"] as Array).has(k):
				(cur["hit_beats"] as Array).append(k)
				cur["good"] = int(cur["good"]) + 1
				_nod()
				if int(cur["good"]) >= NOD_NEED:
					_pass_part()
			else:
				cur["bad"] = int(cur["bad"]) + 1
				if int(cur["bad"]) >= NOD_BAD_MAX:
					_fail_part("Gật lệch nhịp")
			return true
		"hide":
			if key != KEY_F:
				return false
			cur["hidden"] = true
			_hide_phone(true)
			_pass_part()
			return true
		"answer":
			var pick: int = {KEY_LEFT: 0, KEY_UP: 1, KEY_RIGHT: 2}.get(key, -1)
			if pick < 0:
				return false
			if pick == int(cur["right"]):
				_pass_part()
			else:
				_fail_part("Trả lời sai")
			return true
		"ring":
			if key != KEY_X:
				return false
			if not bool(cur["rung"]):
				return true           # before any ring: nothing to silence
			if bool(cur["mine"]):
				_ring_stop()
				_pass_part()
			else:
				_fail_part("Tắt nhầm điện thoại của bạn bên cạnh")
			return true
		"copy":
			if key != KEY_A and key != KEY_D:
				return false
			var ks: String = "A" if key == KEY_A else "D"
			if ks != String(cur["last_key"]):
				cur["last_key"] = ks
				cur["presses"] = int(cur["presses"]) + 1
				if int(cur["presses"]) >= COPY_PRESSES:
					_pass_part()
			return true
	return key == KEY_B


func _char_of(key: int) -> String:
	if key >= KEY_A and key <= KEY_Z:
		return char(key)
	if key >= KEY_0 and key <= KEY_9:
		return char(key)
	if key >= KEY_KP_0 and key <= KEY_KP_9:
		return char(KEY_0 + key - KEY_KP_0)
	return ""


## The verb a key belongs to ("" for a character key of no verb).
func _verb_of_key(key: int) -> String:
	match key:
		KEY_SPACE:
			return "nod"
		KEY_F:
			return "hide"
		KEY_X:
			return "ring"
		KEY_LEFT, KEY_UP, KEY_RIGHT:
			return "answer"
		KEY_A, KEY_D:
			return "copy"
		KEY_B:
			return "eat"
	return ""


## Does `key` do verb `v` (a grey banner fails on it)?
func _key_of_verb(v: String, key: int, ch: String) -> bool:
	match v:
		"code":
			return ch != ""
		"nod":
			return key == KEY_SPACE
		"hide":
			return key == KEY_F
		"ring":
			return key == KEY_X
		"copy":
			return key == KEY_A or key == KEY_D
	return false


# ===========================================================================
# PASS / FAIL
# ===========================================================================
func _pass_part() -> void:
	var parts: Array = req["parts"]
	var p: int = int(req["part"]) + 1
	if p < parts.size():
		req["part"] = p
		_start_part(String(parts[p]), COMBO_K)     # its own time, never the leftover of the first part
		_show_request()
		return
	passed += 1
	last_result = "ok"
	if not sim:
		GameFX.play_sfx("success", -6.0)
		_flash_banner(Color("#7CFF6B"), T_OK)
	_cleanup_request()
	if String(cur["verb"]) == "boss":
		_end(true)
		return
	_to_gap()


func _fail_part(reason: String) -> void:
	if phase != Phase.REQ:
		return
	fails.append(reason)
	last_result = "fail"
	if String(cur.get("verb", "")) == "boss":
		boss_failed = true
		boss_time_left = 0.0
	_cleanup_request()
	if free_left > 0 and not boss_failed:
		free_left -= 1
		if not sim:
			GameFX.play_sfx("miss", -6.0)
			_flash_banner(Color("#FFD23F"), "%s · %s" % [reason, T_FREE])
		_to_gap()
		return
	lives -= 1
	lost += 1
	phase = Phase.FAIL_BEAT
	phase_t = 0.0
	_fail_beat(reason)


## A life lost without ending the request (the roll call's first wrong character): the free miss forgives it; at zero
## patience the request fails as usual.
func _lose_life_in_place(reason: String) -> void:
	if free_left > 0:
		free_left -= 1
		fails.append(reason)
		_refresh_hud()
		return
	if lives <= 1:
		_fail_part(reason)
		return
	fails.append(reason)
	lives -= 1
	lost += 1
	_refresh_hud()
	if sim:
		return
	GameFX.play_sfx("miss", -4.0)
	GameFX.shake(0.15)
	lecturer_bubble.text = "Sai mã rồi em. Gõ lại."


func _to_gap() -> void:
	phase = Phase.GAP
	phase_t = 0.0
	_refresh_hud()


func _cleanup_request() -> void:
	_ring_stop()
	_hide_phone(false)
	if String(cur.get("verb", "")) != "boss" and code_label3d:
		code_label3d.text = ""
	if friend_bubble:
		friend_bubble.visible = false
	if not bool(cfg.get("aisle", false)):
		_set_watch("board")


func _end(ok: bool) -> void:
	if is_stage_ended:
		return
	is_stage_ended = true
	won = ok
	phase = Phase.DONE
	b_held = false
	StageManager.typing_mode = false
	var rank: String = rank_for(lost, max_lives) if ok else "C"
	var score: int = maxi(0, passed * 100 + lives * 150 + int(boss_time_left * 20.0) - lost * 50) if ok else passed * 50
	result = {"won": ok, "rank": rank, "score": score, "lost": lost, "passed": passed, "lives": lives}
	if sim:
		return
	if ok:
		lecturer_bubble.text = "Có mặt. Giỏi, ngồi xuống."
		GameFX.play_sfx("res://assets/audio/victory_fanfare.wav", 2.0)
	else:
		lecturer_bubble.text = "Em ra ngoài giùm cô."
		GameFX.play_sfx("res://assets/audio/absent_gameover.wav", 2.0)
	banner_panel.visible = false
	msg_panel.visible = false
	var tw := create_tween()
	tw.tween_interval(END_BEAT_S if not manual else 0.0)
	tw.tween_callback(_show_card.bind(ok, rank, score))


func _show_card(ok: bool, rank: String, score: int) -> void:
	if not is_instance_valid(self) or not is_inside_tree():
		return
	var i: int = StageShell.LETTERS.find(rank)
	var need: String = ["", "không để cô mất kiên nhẫn lần nào", "mất kiên nhẫn tối đa 1 lần", "mất kiên nhẫn tối đa 2 lần"][maxi(i, 0)]
	StageShell.finish(STAGE_ID, {"won": ok, "rank": rank, "score": score, "host": self, "title": "Lớp học · cấp %d" % lvl,
		"lines": [["Kiên nhẫn của cô còn", "%d/%d" % [lives, max_lives], need],
			["Yêu cầu đạt", "%d/%d" % [passed, queue.size()], ""],
			["Mã điểm danh", ("còn %s giây" % StageShell.num_vi(boss_time_left)) if ok else ("trễ" if boss_failed else "chưa nhập"), ""]],
		"detail": "level=%d lost=%d passed=%d/%d%s" % [lvl, lost, passed, queue.size(), " boss_failed" if boss_failed else ""],
		"tip": T_TIP_BOSS if boss_failed else T_TIP,
		"next": func() -> void: StageManager.change_stage(StageManager.StageID.STAGE_4_VOVINAM)})


## StageShell's retry ([R] / THỬ LẠI): the session again in place (the campus, the room and the cast stay built).
func shell_retry() -> void:
	StageManager.typing_mode = true
	_cleanup_request()
	if code_label3d:
		code_label3d.text = ""
	if msg_panel:
		msg_panel.visible = false
	if camera:
		camera.transform = cam_home
		camera.fov = cam_fov
	start_session()


## Shots: jump to a request of verb `v` now ("boss" = the roll call), after restarting at level `lv` when > 0.
func shot_request(v: String, lv: int = 0) -> void:
	if lv > 0:
		StageShell.force_level = lv
		start_session()
		StageShell.force_level = 0
	_cleanup_request()
	if v == "boss":
		req_i = queue.size() - 2
	else:
		var at: int = mini(req_i + 1, queue.size() - 2)
		queue[at] = {"verb": v, "dont": false, "parts": [v]}
		req_i = at - 1
	_next_request()


## Shots: fail the current request now (the 3D failure beat).
func shot_fail() -> void:
	_fail_part("Trả lời sai")


## S no life lost, A one, B two, C more (Dễ only).
static func rank_for(lost_n: int, _max_n: int) -> String:
	return ["S", "A", "B"][lost_n] if lost_n < 3 else "C"


## test_hud_bounds and the screenshot tool end the stage with these two (the old names).
func _complete_stage() -> void:
	_end(true)


func _fail_stage(_reason: String = "") -> void:
	lives = 0
	_end(false)


# ===========================================================================
# 3D
# ===========================================================================
## The projector: a plain lit screen (the old portal picture said "ENTER CODE: FPT999", which fought the real code);
## the code and the title are Label3D in front of it.
func _apply_projector_texture() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#EEF3FA")
	mat.emission_enabled = true
	mat.emission = Color("#DCE8F7")
	mat.emission_energy_multiplier = 0.55
	projector_screen.material_override = mat


## LAB 402 THẬT: campus dựng xoay 180° quanh gốc để phòng (cánh phải, module 0, lầu 4) nằm đúng gốc toạ độ.
func _build_lab_402_world() -> void:
	var cm: Dictionary = FPTUCampusBuilder.make_materials()
	var c: Vector3 = FPTUCampusBuilder.lab402_room_center()
	var world := Node3D.new()
	world.name = "CampusWorld"
	world.position = Vector3(c.x, -c.y, c.z)
	world.rotation_degrees.y = 180.0
	add_child(world)
	FPTUCampusBuilder.build_authentic_campus(world, Vector3.ZERO, 0.0, {"grass": true, "palms": GameFX.art_style == "vice"})
	FPTUCampusBuilder.build_hutech(world, FPTUCampusBuilder.hutech_origin_local(), cm)
	FPTUCampusBuilder.build_d1_road_piece(world, -13.0, -80.0, 300.0, cm, 0.0)
	FPTUCampusBuilder.build_room_interior($Room, FPTUCampusBuilder.lab402_room_size(), cm, {
		"windows": ["+x", "+z"], "door": "-z", "door_x": -0.35, "board_side": "-x", "name": "LAB 402"
	})
	FPTUCampusBuilder.build_lab_desk($Room, Vector3(0.0, 0.0, -3.9), cm, 1, 180.0, "chair_blue", 2.4)
	for z: float in [-1.2, 1.8]:
		for x: float in [-4.5, 0.0, 4.5]:
			FPTUCampusBuilder.build_lab_desk($Room, Vector3(x, 0.0, z), cm, 2, 0.0, "chair_blue", 3.2)
	$DirectionalLight3D.rotation_degrees = Vector3(-38.0, 62.0, 0.0)


const HERO_SEAT := Vector3(0.8, 0.0, 2.65)

func _build_room_extras() -> void:
	code_label3d = Label3D.new()
	code_label3d.text = ""
	code_label3d.font_size = 110
	code_label3d.outline_size = 18
	code_label3d.modulate = Color("#1B0F33")
	code_label3d.outline_modulate = Color("#FFD23F")
	code_label3d.position = Vector3(0.0, 2.0, -5.5)
	$Room.add_child(code_label3d)
	code_title3d = Label3D.new()
	code_title3d.text = "LAB 402 · ĐIỂM DANH CUỐI GIỜ"
	code_title3d.font_size = 30
	code_title3d.outline_size = 8
	code_title3d.position = Vector3(0.0, 2.95, -5.5)
	code_title3d.modulate = Color("#1B0F33")
	code_title3d.outline_modulate = Color(1, 1, 1, 0.6)
	$Room.add_child(code_title3d)
	# the lecturer at her desk: rotation 0 = at the board (back to the class), PI = facing the class
	lecturer = CharacterBuilder.build({"preset": "lecturer", "seed": 12, "female": true, "name": "Lecturer", "hair_style": "bun"})
	$Room.add_child(lecturer)
	lecturer_bubble = Label3D.new()
	lecturer_bubble.font_size = 34
	lecturer_bubble.outline_size = 10
	lecturer_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lecturer_bubble.position = Vector3(0.0, 2.2, 0.0)
	lecturer.add_child(lecturer_bubble)
	# the way to the hero's desk: one step per lost life (front desk, the right aisle, beside the hero)
	approach = PackedVector3Array([Vector3(2.6, 0.0, -4.0), Vector3(2.3, 0.0, -2.6), Vector3(2.3, 0.0, -0.4),
		Vector3(2.3, 0.0, 1.4), Vector3(1.75, 0.0, 2.6)])
	lecturer.position = approach[0]
	# the gaze cone (level 5): a flat red fan on the floor in front of her
	gaze_cone = MeshInstance3D.new()
	var am := ArrayMesh.new()
	var verts := PackedVector3Array()
	var segs: int = 10
	for i: int in segs:
		var a0: float = deg_to_rad(-22.0 + 44.0 * float(i) / float(segs))
		var a1: float = deg_to_rad(-22.0 + 44.0 * float(i + 1) / float(segs))
		verts.append(Vector3.ZERO)
		verts.append(Vector3(sin(a1), 0.0, cos(a1)) * 4.5)
		verts.append(Vector3(sin(a0), 0.0, cos(a0)) * 4.5)
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	gaze_cone.mesh = am
	gaze_mat = StandardMaterial3D.new()
	gaze_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gaze_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gaze_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	gaze_mat.albedo_color = Color(1.0, 0.75, 0.2, 0.25)
	gaze_cone.material_override = gaze_mat
	gaze_cone.position = Vector3(0.0, 0.03, 0.0)
	gaze_cone.rotation.y = PI         # the fan points along the lecturer's facing (-Z of her model is the board side)
	gaze_cone.visible = false
	lecturer.add_child(gaze_cone)
	# the hero at the middle desk of the back row, and the phone on the desk
	var hero_opts: Dictionary = {"preset": "student", "seed": 7, "name": "Hero", "backpack": false, "clip": "sit"}
	if not StageManager.story_context.is_empty():
		hero_opts = StoryUtil.hero_opts(hero_opts)
		hero_opts["name"] = "Hero"
		hero_opts["clip"] = "sit"
	hero = CharacterBuilder.build(hero_opts)
	hero.position = HERO_SEAT + Vector3(0.0, 0.0, 0.1)
	$Room.add_child(hero)
	phone_mesh = MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.16, 0.02, 0.32)
	phone_mesh.mesh = pm
	phone_mat = StandardMaterial3D.new()
	phone_mat.albedo_color = Color("#74B9FF")
	phone_mat.emission_enabled = false
	phone_mesh.material_override = phone_mat
	phone_mesh.position = Vector3(1.05, 0.78, 2.0)
	$Room.add_child(phone_mesh)
	decoy_phone = MeshInstance3D.new()
	decoy_phone.mesh = pm
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color("#FF9F43")
	dm.emission_enabled = true
	dm.emission = Color("#FF9F43") * 1.5
	decoy_phone.material_override = dm
	decoy_phone.position = Vector3(-3.55, 0.78, 2.0)
	decoy_phone.visible = false
	$Room.add_child(decoy_phone)
	var seats: Array = [
		Vector2(-5.3, 2.55), Vector2(-3.7, 2.55), Vector2(3.7, 2.55), Vector2(5.3, 2.55),
		Vector2(-5.3, -0.45), Vector2(-3.7, -0.45), Vector2(-0.8, -0.45), Vector2(0.8, -0.45), Vector2(3.7, -0.45), Vector2(5.3, -0.45)
	]
	var seat_clips: Array[String] = ["type", "type", "sleepy_sit", "type", "phone", "type", "sit", "type", "sleepy_sit", "type"]
	for i: int in range(seats.size()):
		var sp: Vector2 = seats[i]
		var npc: Node3D = CharacterBuilder.build({"preset": "student", "seed": 300 + i * 13, "name": "Classmate%d" % i, "backpack": false, "clip": seat_clips[i]})
		npc.position = Vector3(sp.x, 0.0, sp.y + 0.1)
		$Room.add_child(npc)
		classmates.append(npc)
	# the friend who mouths codes: in front of the hero (Classmate7)
	friend_bubble = Label3D.new()
	friend_bubble.font_size = 64
	friend_bubble.outline_size = 14
	friend_bubble.modulate = Color("#8FF6FF")
	friend_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	friend_bubble.position = Vector3(0.0, 1.75, 0.0)
	friend_bubble.visible = false
	classmates[7].add_child(friend_bubble)
	# over the hero's shoulder: the projector, the lecturer's desk and the aisle in view
	camera.position = Vector3(3.2, 2.1, 4.2)
	camera.look_at(Vector3(-0.2, 1.3, -4.2), Vector3.UP)
	cam_home = camera.transform
	cam_fov = camera.fov


func _set_watch(w: String) -> void:
	if watch == w or lecturer == null:
		return
	watch = w
	if sim:
		lecturer.rotation.y = PI if w == "class" else 0.0
		return
	var tw := create_tween()
	match w:
		"tell":
			lecturer_bubble.text = "Hửm?"
			GameFX.play_sfx("tick", -6.0, 0.8)     # the head turn is heard too (a hazard telegraph: colour and sound)
			tw.tween_property(lecturer, "rotation:y", PI * 0.35, 0.25)
		"class":
			tw.tween_property(lecturer, "rotation:y", PI, 0.2)
		"board":
			lecturer_bubble.text = ""
			tw.tween_property(lecturer, "rotation:y", 0.0, 0.35)


## Level 5: she walks the aisle loop; every GAZE_GAP s her head turns to the hero (GAZE_TELL) and her gaze stays on the
## hero's desk GAZE_ON_S.
func _tick_aisle(delta: float) -> void:
	if phase == Phase.DONE or phase == Phase.FAIL_BEAT:
		return
	gaze_t += delta
	match gaze_state:
		"off":
			if gaze_t >= gaze_next:
				gaze_state = "tell"
				gaze_t = 0.0
				if lecturer_bubble and not sim:
					lecturer_bubble.text = "Hửm?"
					GameFX.play_sfx("tick", -6.0, 0.8)
		"tell":
			if gaze_t >= GAZE_TELL * _time_k():
				gaze_state = "on"
				gaze_on_at = clock
				gaze_t = 0.0
		"on":
			if gaze_t >= GAZE_ON_S:
				gaze_state = "off"
				gaze_t = 0.0
				gaze_next = rng.randf_range(GAZE_GAP[0], GAZE_GAP[1])
				if lecturer_bubble and not sim:
					lecturer_bubble.text = ""
	if lecturer == null:
		return
	if gaze_state == "off":
		aisle_d = fposmod(aisle_d + delta * 0.8, AISLE_TOTAL)
	var d: float = aisle_d
	var i: int = 0
	while i < 3 and d > AISLE_LENS[i]:
		d -= AISLE_LENS[i]
		i += 1
	var a: Vector3 = AISLE_LOOP[i]
	var b: Vector3 = AISLE_LOOP[(i + 1) % 4]
	var p: Vector3 = a.lerp(b, clampf(d / AISLE_LENS[i], 0.0, 1.0))
	lecturer.position = p
	var dir: Vector3 = (b - a).normalized()
	if gaze_state != "off":
		dir = (HERO_SEAT - p).normalized()
	var yaw: float = atan2(dir.x, dir.z)
	lecturer.rotation.y = lerp_angle(lecturer.rotation.y, yaw, minf(1.0, delta * 8.0))
	if gaze_mat:
		gaze_mat.albedo_color = Color(1.0, 0.15, 0.2, 0.42) if gaze_state == "on" else (Color(1.0, 0.55, 0.1, 0.32) if gaze_state == "tell" else Color(1.0, 0.85, 0.3, 0.18))


## One drum beat of the current part: `beat` 0.. of its grid. For GẬT ĐẦU beat 0 is the count-in (no dot) and beat k
## lights dot k on target k; for the other verbs beat k lights dot k + 1. drum_at keeps the part's drum times.
func _drum(beat: int, nod: bool) -> void:
	drum_at.append(float(cur["t"]))
	if sim:
		return
	var dot: int = beat - 1 if nod else beat
	GameFX.play_sfx("drum", -9.0 if dot < 0 else (-4.0 if dot == 0 else -7.0), 1.0 if dot < 3 else 1.2)
	for i: int in count_dots.size():
		count_dots[i].add_theme_color_override("font_color", Color("#FFD23F") if i == dot else Color(1, 1, 1, 0.35))


func _nod() -> void:
	if sim:
		return
	GameFX.play_sfx("pop", -8.0, 1.2)
	var tw := create_tween()
	tw.tween_property(camera, "rotation:x", camera.rotation.x - 0.06, 0.08)
	tw.tween_property(camera, "rotation:x", cam_home.basis.get_euler().x, 0.12)


func _hide_phone(hidden: bool) -> void:
	if phone_mesh == null:
		return
	phone_mat.emission_enabled = not hidden and String(cur.get("verb", "")) == "hide" and phase == Phase.REQ
	phone_mat.emission = Color("#74B9FF") * 1.4
	phone_mesh.rotation_degrees.z = 180.0 if hidden else 0.0


func _ring_start() -> void:
	cur["rung"] = true
	var mine: bool = bool(cur["mine"])
	if sim:
		return
	GameFX.play_sfx("ring", -4.0, 1.0 if mine else 0.8)
	if mine:
		phone_mat.emission_enabled = true
		phone_mat.emission = Color("#FF4FA3") * 1.6
	else:
		decoy_phone.visible = true
	_set_banner_sub("Máy của bạn!" if mine else "Máy bàn bên kia...")


func _ring_stop() -> void:
	if decoy_phone:
		decoy_phone.visible = false
	if phone_mat:
		phone_mat.emission_enabled = false


## The 3D failure beat: she walks one step closer (at zero: to the hero's desk), a classmate snickers, the camera
## turns from the hero's seat and pushes in on her.
func _fail_beat(reason: String) -> void:
	_refresh_hud()
	if sim:
		return
	GameFX.play_sfx("miss", -2.0)
	GameFX.shake(0.25)
	_flash_banner(Color("#FF5F7E"), reason)
	var step: int = clampi(int(round(float(lost) / float(max_lives) * float(approach.size() - 1))), 1, approach.size() - 1)
	if lives <= 0:
		step = approach.size() - 1
	var to: Vector3 = approach[step]
	var tw := create_tween()
	if bool(cfg["aisle"]) and lives > 0:
		# level 5: she stops where she is on her aisle walk and turns to the hero (no step: the walk goes on from here)
		to = lecturer.position
		tw.tween_property(lecturer, "rotation:y", atan2(HERO_SEAT.x - to.x, HERO_SEAT.z - to.z), 0.3)
	else:
		CharacterBuilder.set_speed(lecturer, 1.3)
		tw.tween_property(lecturer, "position", to, 0.7)
		tw.parallel().tween_property(lecturer, "rotation:y", atan2(HERO_SEAT.x - to.x, HERO_SEAT.z - to.z), 0.3)
		tw.tween_callback(func() -> void:
			if is_instance_valid(lecturer):
				CharacterBuilder.set_speed(lecturer, 0.0))
	lecturer_bubble.text = ["Em kia!", "Lần thứ mấy rồi?", "Cô nhớ mặt em rồi đó.", "Em ra ngoài giùm cô."][clampi(lost - 1, 0, 3)] if lives > 0 else "Em ra ngoài giùm cô."
	var mate: Node3D = classmates[rng.randi_range(0, classmates.size() - 1)]
	CharacterBuilder.set_expression(mate, "happy")
	var snick := Label3D.new()
	snick.text = "khúc khích"
	snick.font_size = 30
	snick.outline_size = 8
	snick.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	snick.position = Vector3(0.0, 1.65, 0.0)
	mate.add_child(snick)
	var tw2 := create_tween()
	tw2.tween_interval(1.2)
	tw2.tween_callback(func() -> void:
		if is_instance_valid(snick):
			snick.queue_free()
		if is_instance_valid(mate):
			CharacterBuilder.set_expression(mate, "open"))
	# the push-in: from the hero's seat the camera turns to her where she will stand and zooms (a preview_cut framed
	# her from behind at the board, away from the hero), then comes back
	var look := Transform3D(cam_home.basis, cam_home.origin).looking_at(to + Vector3(0.0, 1.45, 0.0), Vector3.UP)
	var tw3 := create_tween().set_parallel(true)
	tw3.tween_property(camera, "transform", look, 0.3).set_trans(Tween.TRANS_SINE)
	tw3.tween_property(camera, "fov", 34.0, 0.3).set_trans(Tween.TRANS_SINE)
	tw3.chain().tween_interval(0.75)
	tw3.chain().tween_property(camera, "transform", cam_home, 0.35).set_trans(Tween.TRANS_SINE)
	tw3.parallel().tween_property(camera, "fov", cam_fov, 0.35)


# ===========================================================================
# HUD
# ===========================================================================
func _panel(border: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", GameFX.make_panel_style(border, Color(0.07, 0.03, 0.13, 0.94)))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## A HUD label without autowrap (HudSlots "fit" sizes panels to their minimum size: a wrapping label would shrink to
## one character wide).
func _lab(text: String, size: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l: Label = GameFX.make_label(text, size, col, align)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	return l


func _build_hud() -> void:
	lives_panel = _panel(Color("#FF4FA3"))
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 0)
	lives_panel.add_child(lv)
	level_label = _lab("", 16, Color("#8FF6FF"), HORIZONTAL_ALIGNMENT_LEFT)
	lv.add_child(level_label)
	lives_label = _lab("", 26, Color("#FFD23F"), HORIZONTAL_ALIGNMENT_LEFT)
	lives_label.add_theme_font_override("font", GameFX.vice_font(0.7, 0.18))
	lv.add_child(lives_label)
	progress_label = _lab("", 15, Color(0.9, 0.9, 0.95), HORIZONTAL_ALIGNMENT_LEFT)
	lv.add_child(progress_label)
	hud.add_child(lives_panel)
	HudSlots.claim(lives_panel, HudSlots.TOP_LEFT, 0, {"fit": true})
	banner_panel = _panel(Color("#FFD23F"))
	banner_panel.custom_minimum_size = Vector2(620.0, 0.0)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 2)
	banner_panel.add_child(bv)
	banner_verb = _lab("", 54, Color("#FFD23F"))
	banner_verb.add_theme_font_override("font", GameFX.vice_font(0.9, 0.24))
	banner_verb.add_theme_color_override("font_outline_color", Color("#1B0F33"))
	banner_verb.add_theme_constant_override("outline_size", 12)
	bv.add_child(banner_verb)
	banner_sub = _lab("", 19, Color(0.95, 0.93, 1.0))
	banner_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	banner_sub.custom_minimum_size = Vector2(580.0, 0.0)
	bv.add_child(banner_sub)
	answers_row = HBoxContainer.new()
	answers_row.alignment = BoxContainer.ALIGNMENT_CENTER
	answers_row.add_theme_constant_override("separation", 18)
	bv.add_child(answers_row)
	for k: String in ["[←]", "[↑]", "[→]"]:
		var al: Label = _lab(k, 18, Color.WHITE)
		answers_row.add_child(al)
		answer_labels.append(al)
	banner_input = _lab("", 30, Color("#8FF6FF"))
	bv.add_child(banner_input)
	eat_bar = GameFX.make_bar(0.0, Color("#9BEA7A"), 12)
	bv.add_child(eat_bar)
	count_row = HBoxContainer.new()
	count_row.alignment = BoxContainer.ALIGNMENT_CENTER
	count_row.add_theme_constant_override("separation", 26)
	bv.add_child(count_row)
	for i: int in 4:
		var dl: Label = _lab(str(i + 1), 26, Color(1, 1, 1, 0.35))
		count_row.add_child(dl)
		count_dots.append(dl)
	hud.add_child(banner_panel)
	HudSlots.claim(banner_panel, HudSlots.BOTTOM_CENTER, 0, {"fit": true})
	msg_panel = _panel(Color("#8FF6FF"))
	var mv := VBoxContainer.new()
	msg_panel.add_child(mv)
	mv.add_child(_lab("TIN NHẮN · Bạn cùng lớp", 14, Color("#8FF6FF"), HORIZONTAL_ALIGNMENT_LEFT))
	msg_label = _lab("", 20, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	mv.add_child(msg_label)
	msg_panel.visible = false
	hud.add_child(msg_panel)
	HudSlots.claim(msg_panel, HudSlots.BOTTOM_RIGHT, 0, {"fit": true})


func _refresh_hud() -> void:
	if lives_label == null:
		return
	level_label.text = T_LEVEL % lvl
	lives_label.text = T_LIVES % lives
	lives_label.add_theme_color_override("font_color", Color("#FFD23F") if lives > 1 else Color("#FF5F7E"))
	progress_label.text = (T_COUNT % [maxi(req_i + 1, 0), queue.size()]) + ("   ·   %s: %d" % [T_FREE, free_left] if free_left > 0 else "")


func _set_banner(verb: String, sub: String, grey: bool) -> void:
	if banner_verb == null:
		return
	banner_panel.visible = true
	banner_verb.text = verb
	banner_verb.add_theme_color_override("font_color", Color(0.72, 0.72, 0.78) if grey else Color("#FFD23F"))
	banner_panel.add_theme_stylebox_override("panel", GameFX.make_panel_style(Color(0.6, 0.6, 0.66) if grey else Color("#FFD23F"), Color(0.07, 0.03, 0.13, 0.94)))
	banner_sub.text = sub
	banner_input.text = ""
	answers_row.visible = false
	eat_bar.visible = false


func _set_banner_sub(s: String) -> void:
	if banner_sub:
		banner_sub.text = s


func _flash_banner(col: Color, text: String) -> void:
	if banner_verb == null:
		return
	banner_verb.text = text
	banner_verb.add_theme_color_override("font_color", col)
	banner_sub.text = ""
	banner_input.text = ""
	answers_row.visible = false
	eat_bar.visible = false
	msg_panel.visible = false


func verb_text(v: String) -> String:
	return String(VERB_TEXT.get(v, v))


func _show_request() -> void:
	_refresh_hud()
	var parts: Array = req["parts"]
	var v: String = String(cur["verb"])
	var head: String = ""
	if bool(req.get("dont", false)):
		head = T_DONT % verb_text(v)
	elif parts.size() > 1:
		head = T_COMBO % [verb_text(String(parts[0])), verb_text(String(parts[1]))]
	else:
		head = verb_text(v) + "!"
	_set_banner(head, T_DONT_HINT if bool(cur["dont"]) else String(VERB_HINT.get(v, "")), bool(cur["dont"]))
	if sim:
		return
	_hud_n = -1
	if TYPING.has(v):
		_typed_changed()
	for d: Label in count_dots:
		d.add_theme_color_override("font_color", Color(1, 1, 1, 0.35))
	match v:
		"code":
			code_label3d.text = String(cur["code"])
		"boss":
			code_label3d.text = String(cur["shown"]) + ("???" if String(cur["shown"]).length() < String(cur["code"]).length() else "")
			if (cur["msg"] as Array).size() > 0:
				msg_label.text = "\n".join(PackedStringArray(cur["msg"]))
				msg_panel.visible = true
				banner_sub.text = T_BOSS_SUB % String(cur["shown"])
		"relay":
			friend_bubble.visible = true
			friend_bubble.text = String(cur["code"])
		"answer":
			banner_sub.text = String(cur["question"])
			answers_row.visible = true
			var opts: Array = cur["options"]
			for i: int in 3:
				answer_labels[i].text = "%s %s" % [["[←]", "[↑]", "[→]"][i], String(opts[i])]
		"hide":
			_hide_phone(false)
			phone_mat.emission_enabled = true
		"eat":
			eat_bar.visible = true
	if bool(cur["dont"]) and v == "code":
		code_label3d.text = String(cur["code"])
	if bool(cur["dont"]) and v == "hide":
		phone_mat.emission_enabled = true


## Every frame of a request: only what changed is rebuilt (the typed line on a key in _typed_changed, the roll call's
## seconds once a tenth, the counts when they move); no string is built on a frame where nothing changed.
func _refresh_request_hud() -> void:
	if sim or banner_input == null:
		return
	var v: String = String(cur["verb"])
	if v == "boss":
		var tenth: int = int(boss_time_left * 10.0)
		if tenth != _hud_n:
			_hud_n = tenth
			banner_input.text = typed_text + ("   (%s giây)" % StageShell.num_vi(float(tenth) / 10.0))
	elif v == "eat":
		eat_bar.value = clampf(float(cur["eaten"]) / EAT_NEED * 100.0, 0.0, 100.0)
	elif v == "copy" or v == "nod":
		var n: int = int(cur["presses"]) if v == "copy" else int(cur["good"])
		if n != _hud_n:
			_hud_n = n
			banner_input.text = "%d/%d" % [n, COPY_PRESSES if v == "copy" else NOD_NEED]


## The typed characters of a code / relay / roll call, "A B _ _" (rebuilt only when the input changes).
func _typed_changed() -> void:
	if sim or banner_input == null:
		return
	var typed: String = String(cur["typed"])
	var s: String = ""
	for i: int in String(cur["code"]).length():
		s += (typed[i] if i < typed.length() else "_") + " "
	typed_text = s.strip_edges()
	banner_input.text = typed_text
	_hud_n = -1                   # the roll call adds its seconds on the next frame
