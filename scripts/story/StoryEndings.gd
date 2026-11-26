# File: res://scripts/story/StoryEndings.gd
# The six endings of "TOOL ĐEN" as data (story spec section 6, plan 2026-11-01-w4-endings.md T1-T3), and the rows of the end
# summary screen. StoryDirector.evaluate_ending picks the letter; this file says what it plays and how it reads.
#   ENDINGS[x] = {"title", "slots" (played in order by StoryEndingRunner and the ending gallery), "line" (one plain line for
#   the summary)}. A slot listed in VIDEO_SLOTS is the owner's AI clip (StoryVideo: user://video/<slot>_m|f.ogv) when the
#   file exists, else its in-engine fallback timeline of the same name (the ai_intro pattern).
#   A = end_a then ai_true_end; F = ending A plus the scholarship scene end_f; C = end_c (Day 5, beat d5_end_c, unchanged).
# summary(state, ranks) -> {"ending", "title", "choices": [[label, value]], "evidence": [[id, name, found]], "ranks":
#   [[title, letter]], "why", "scholarship"}: plain Vietnamese, no emoji; a missing evidence piece reads MISSING_LINE.
# why(x, state): the "Vì sao" line under the title (spec 17.4), scholarship(state): ending A's HỌC BỔNG block, how far
#   this run was from F (the week stream's StoryWeek: GPA so far against NEED, sessions against SESSIONS; a migrated save
#   on the old rule also gets the S-rank count; without StoryWeek the old rule of the three S ranks alone). StoryWeek is
#   reached by path (week_api()), so this file runs without the week stream. hint(x) and REWIND_TO: the KẾT THÚC tab's
#   line for a locked ending after the first finished story and the beat "TUA TỚI ĐÓ" rewinds to.
class_name StoryEndings
extends RefCounted

const IDS: Array[String] = ["A", "B", "C", "D", "E", "F"]
const VIDEO_SLOTS: Array[String] = ["ai_true_end"]
const ENDINGS: Dictionary = {
	"A": {"title": "Kết A: Minh oan trọn vẹn", "slots": ["end_a", "ai_true_end"],
		"line": "Đủ bảy bằng chứng, giữ được bạn, không nhận một đồng. Buổi kỷ luật thành buổi khen thưởng."},
	"B": {"title": "Kết B: Thắng nhưng mất bạn", "slots": ["end_b"],
		"line": "Được minh oan, nhưng Phúc bị đình chỉ vì bị báo lên."},
	"C": {"title": "Kết C: Kẻ phản diện mới", "slots": ["end_c"],
		"line": "Nhận lời Za Mẫn, thành CEO Lọ Thần 10.0. Câu chuyện dừng ở Ngày 5."},
	"D": {"title": "Kết D: Minh oan nửa vời", "slots": ["end_d"],
		"line": "Án đình chỉ giảm còn cảnh cáo. Lùm Văn Lọ lên trực thăng chạy mất."},
	"E": {"title": "Kết E: Còn cái nịt", "slots": ["end_e"],
		"line": "Chưa đủ bằng chứng. Bị đuổi học, còn đúng cái nịt."},
	"F": {"title": "Kết F: Học thật, đậu thật", "slots": ["end_a", "ai_true_end", "end_f"],
		"line": "Minh oan trọn vẹn, học thật, đậu thật. Mr.T trao học bổng."},
}
const MISSING_LINE: String = "Chưa tìm thấy"
const NO_RANK: String = "-"
const CHOICE_ROWS: Array = [
	["phuc", "Lựa chọn 1: Phúc", {"cover": "Bao che cho Phúc", "report": "Báo Phúc cho Mr.T"}],
	["zaman_offer", "Lựa chọn 2: lời mời của Za Mẫn", {"accept": "Nhận lời", "refuse": "Từ chối"}],
	["bribe", "Lựa chọn 3: túi tiền của Thị Lọ", {"take": "Nhận tiền", "refuse": "Từ chối"}],
]
const NOT_ASKED: String = "Chưa tới"

## Spec 17.4: why the ending happened, one line each (D has two cases, A adds the HỌC BỔNG block).
const WHY: Dictionary = {
	"A": "Vì bạn có đủ 7 bằng chứng, bao che cho Phúc, từ chối Za Mẫn và từ chối vali.",
	"B": "Vì bạn đã báo Phúc cho Mr.T ở Ngày 1.",
	"C": "Vì bạn nhận lời Za Mẫn ở Ngày 5.",
	"D_bribe": "Vì đã nhận vali của Thị Lọ, sổ cái bị loại khỏi hồ sơ.",
	"D_short": "Vì chỉ có %d/7 bằng chứng. Còn thiếu: %s.",
	"E": "Vì chỉ có %d/7 bằng chứng, chưa đủ 4 món để phản bác.",
	"F": "Vì minh oan trọn vẹn và GPA tuần đạt 3,2: học bổng.",
	"F_legacy": "Vì minh oan trọn vẹn và đạt hạng S ở cả ba màn học: học bổng.",
}
const D_ALSO_BRIBE: String = " Lại còn nhận vali của Thị Lọ."
const SCHOLARSHIP_LEGACY: String = "HỌC BỔNG: cần hạng S ở cả ba màn học, đang có %d/3"
## The gap to F by the week's GPA (spec 17.4: "HỌC BỔNG: còn thiếu 0,3 điểm GPA (3 buổi, cần 4)"); the second form when
## the GPA so far is enough and only sessions are missing. SCHOLARSHIP_OR_S: a migrated save's old rule, after it.
const SCHOLARSHIP_GPA: String = "HỌC BỔNG: còn thiếu %s điểm GPA (%d buổi, cần %d)"
const SCHOLARSHIP_SESSIONS: String = "HỌC BỔNG: còn thiếu %d buổi học (GPA %s, cần %d buổi)"
const SCHOLARSHIP_OR_S: String = ", hoặc hạng S ở cả ba màn học (đang có %d/3)"
const WEEK_PATH: String = "res://scripts/story/StoryWeek.gd"
## Tests: a stand-in for StoryWeek (a script with NEED, SESSIONS, clean, gpa, gpa_so_far, sessions, passes, fmt_gpa).
static var week_override: Object = null
## Spec 17.4: a locked ending's hint in the KẾT THÚC tab after the first finished story.
const HINTS: Dictionary = {
	"A": "Kết A: đủ 7 bằng chứng, bao che cho Phúc, từ chối cả hai lời mời",
	"B": "Kết B: thử lựa chọn khác ở Ngày 1",
	"C": "Kết C: thử nhận lời ở Ngày 5",
	"D": "Kết D: thiếu vài bằng chứng, hoặc nhận vali ở Ngày 6",
	"E": "Kết E: tới Ngày 7 với dưới 4 bằng chứng",
	"F": "Kết F: như Kết A, và đi học đủ 4 buổi trong tuần với GPA từ 3,2",
}
const HINT_F_LEGACY: String = "Kết F: như Kết A, và hạng S ở cả ba màn học"
## The deciding beat each hint's "TUA TỚI ĐÓ" rewinds to (E has none: it is reached by not finding things).
const REWIND_TO: Dictionary = {"A": "d1_choice", "B": "d1_choice", "C": "d5_choice", "D": "d6_choice", "F": "d1_free"}


static func has(x: String) -> bool:
	return ENDINGS.has(x)


## The slots ending x plays, in order ([] for an unknown letter).
static func slots(x: String) -> Array[String]:
	var out: Array[String] = []
	for s: Variant in (ENDINGS.get(x, {}) as Dictionary).get("slots", []):
		out.append(String(s))
	return out


static func title(x: String) -> String:
	return String((ENDINGS.get(x, {}) as Dictionary).get("title", "Kết thúc"))


static func line(x: String) -> String:
	return String((ENDINGS.get(x, {}) as Dictionary).get("line", ""))


static func is_video(slot: String) -> bool:
	return slot in VIDEO_SLOTS


## Every slot of every ending, once each (tests, the music doc).
static func all_slots() -> Array[String]:
	var out: Array[String] = []
	for x: String in IDS:
		for s: String in slots(x):
			if not (s in out):
				out.append(s)
	return out


## The rows of the end summary for a finished (or finishing) story state {evidence, choices} and ranks {beat id: letter}.
static func summary(x: String, state: Dictionary, ranks: Dictionary) -> Dictionary:
	var ch: Dictionary = state.get("choices", {}) if state.get("choices", {}) is Dictionary else {}
	var have: Array = state.get("evidence", []) if state.get("evidence", []) is Array else []
	var choices: Array = []
	for row: Array in CHOICE_ROWS:
		var key: String = String(ch.get(String(row[0]), ""))
		choices.append([String(row[1]), String((row[2] as Dictionary).get(key, NOT_ASKED))])
	var ev: Array = []
	for id: String in StoryMissions.EVIDENCE_IDS:
		ev.append([id, StoryMissions.evidence_name(id), id in have])
	var rk: Array = []
	for bid: Variant in StoryRank.MISSIONS.keys():
		var b: Dictionary = StoryMissions.beat(String(bid))
		var t: String = String(b.get("title", String(bid)))
		var letter: String = String(ranks.get(String(bid), ""))
		rk.append(["Ngày %d · %s" % [int(b.get("day", 0)), t], letter if letter != "" else NO_RANK])
	return {"ending": x, "title": title(x), "line": line(x), "choices": choices, "evidence": ev, "ranks": rk,
		"found": ev.filter(func(e: Array) -> bool: return bool(e[2])).size(), "why": why(x, state),
		"scholarship": scholarship(state) if x == "A" else ""}


static func _found(state: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var have: Variant = state.get("evidence", [])
	if have is Array:
		for id: String in StoryMissions.EVIDENCE_IDS:
			if id in (have as Array):
				out.append(id)
	return out


## The week stream's StoryWeek script (its static functions, called by name), or null before it is merged.
static func week_api() -> Object:
	if week_override != null:
		return week_override
	if ResourceLoader.exists(WEEK_PATH):
		return load(WEEK_PATH)
	return null


## The run's week (StoryWeek.clean of state.week; empty without one), or null without StoryWeek.
static func _week(state: Dictionary) -> Variant:
	var api: Object = week_api()
	if api == null:
		return null
	return api.call("clean", state.get("week", {}))


static func _s_ranks(state: Dictionary) -> int:
	var ranks: Dictionary = state.get("study_ranks", {}) if state.get("study_ranks", {}) is Dictionary else {}
	var n: int = 0
	for sid: int in [3, 6, 7]:
		if String(ranks.get(sid, ranks.get(str(sid), ""))) == "S":
			n += 1
	return n


## Spec 17.4: the "Vì sao" line for ending x reached from state {evidence, choices}.
static func why(x: String, state: Dictionary) -> String:
	var found: Array[String] = _found(state)
	var ch: Dictionary = state.get("choices", {}) if state.get("choices", {}) is Dictionary else {}
	var bribe: bool = String(ch.get("bribe", "")) == "take"
	match x:
		"D":
			if found.size() >= 7:
				return String(WHY["D_bribe"])
			var miss: PackedStringArray = PackedStringArray()
			for id: String in StoryMissions.EVIDENCE_IDS:
				if not (id in found):
					miss.append(StoryMissions.evidence_name(id))
			return String(WHY["D_short"]) % [found.size(), ", ".join(miss)] + (D_ALSO_BRIBE if bribe else "")
		"E":
			return String(WHY["E"]) % found.size()
		"F":   # the GPA line when the week passes; the old line only for F by the old rule (a migrated save, or no StoryWeek)
			var w: Variant = _week(state)
			if w == null:
				return String(WHY["F_legacy"])
			if bool(week_api().call("passes", w)) or not bool(state.get("legacy_f", false)):
				return String(WHY["F"])
			return String(WHY["F_legacy"])
		_:
			return String(WHY.get(x, ""))


## Ending A's HỌC BỔNG block: how far the run was from F. By the week (StoryWeek): the GPA still missing (so far
## against NEED) and the sessions held, or the sessions missing when the GPA so far is enough; a migrated save adds the
## old rule's S count. Without StoryWeek: the old rule alone.
static func scholarship(state: Dictionary) -> String:
	var w: Variant = _week(state)
	if w == null:
		return SCHOLARSHIP_LEGACY % _s_ranks(state)
	var api: Object = week_api()
	var need: float = float(api.get("NEED"))
	var want: int = int(api.get("SESSIONS"))
	var n: int = int(api.call("sessions", w))
	var so_far: float = float(api.call("gpa_so_far", w))
	var out: String = ""
	if so_far >= need - 0.0001 and n < want:
		out = SCHOLARSHIP_SESSIONS % [want - n, String(api.call("fmt_gpa", so_far)), want]
	else:
		out = SCHOLARSHIP_GPA % [String(api.call("fmt_gpa", maxf(need - so_far, 0.0))), n, want]
	if bool(state.get("legacy_f", false)):
		out += SCHOLARSHIP_OR_S % _s_ranks(state)
	return out


## The beat "TUA TỚI ĐÓ" rewinds to for ending x ("" for E). F's d1_free comes with the week stream: before it, d1_choice.
static func rewind_to(x: String) -> String:
	var id: String = String(REWIND_TO.get(x, ""))
	if id != "" and StoryMissions.beat(id).is_empty():
		return "d1_choice" if x == "F" else ""
	return id


## The KẾT THÚC tab's hint for a locked ending x (F follows the rule in force).
static func hint(x: String) -> String:
	if x == "F" and week_api() == null:
		return HINT_F_LEGACY
	return String(HINTS.get(x, ""))


## Lùm Văn Lọ for the ending cinematics: StoryCast's look when the Day 7 stream adds one ("van_lo"), else this one (story
## spec 3.3: white suit, pastel-pink shirt, gold-rimmed glasses, slicked hair).
static func van_lo_opts() -> Dictionary:
	if StoryCast.has("van_lo"):
		return StoryCast.opts("van_lo")
	return {"preset": "student_m", "seed": 9191, "body": "casual", "backpack": false, "glasses": true,
		"shirt_color": Color("#F4F1EA"), "trousers_color": Color("#F4F1EA"), "hair_style": "side_part", "hair_color": 0,
		"skin": 1, "height": 1.0, "width": 1.08, "body_width": 1.16}


const VAN_LO_NAME: String = "Lùm Văn Lọ"
const VAN_LO_COLOR := Color("#FF8FC8")
