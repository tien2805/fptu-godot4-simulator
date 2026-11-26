# File: res://scripts/story/StoryVariants.gd
# Choices the world remembers (spec 17.6, plan 2026-11-17-w9-hearing.md T5). Text first: the variants live in texts, radio
# lines and mission hints, never inside a fixed-length cinematic.
#   Reported Phúc (choices.phuc == "report", Day 1):
#     - Mr.T's Day 1 bedtime text hands over E2 at once ("Phúc khai tên cả đám shipper rồi."): text() rewrites it and,
#       given the director, adds E2;
#     - Phúc's later texts turn curt (PHUC_CURT);
#     - Linh takes his Day 6 radio lines (radio_lines: StoryRadio.lines; radio(): MissionShop's own lines), in her voice;
#     - the tea shop's "Như cũ!" biker comes without the hint: Linh does not know Phúc's usual order (shop_hint()).
#   Took the bribe (choices.bribe == "take", Day 6): the suitcase carries a tracker: the Day 7 parking deck starts
#     alerted with one extra rider on Thường (tracked(): MissionTowerParking.deck_waves; Dễ unchanged) and Anh Duy says
#     so on the radio.
#   A second playthrough (story_unlocks.cfg already holds an ending): the 3 a.m. caller opens with "Lại là mày à?"
#     (second_run(): StoryCall).
# Rules are keyed by the original text, not the beat id: StoryDirector._enter adds a beat's texts before it sets the step.
# Every function is static and pure but for text()'s E2 (only with a director passed in).
class_name StoryVariants
extends RefCounted

const D1_BED_MR_T: String = "Sói Xám, Nguyễn Xiển... thầy ghi lại rồi. Em về nghỉ đi, {name}."
const D1_BED_REPORTED: String = "Phúc khai tên cả đám shipper rồi. Danh sách thầy gửi em luôn, coi như bằng chứng số 2. Em về nghỉ đi, {name}."
## Phúc's texts after he was reported: the same news, no warmth. Unknown ones stay as they are (they carry the plot).
## Never a dN_morning beat's first text: cine_day_start shows that one as its subtitle, as written (a fixed cinematic).
## The key is the week stream's d1_bed text (it lands right after the report); before that stream it never matches.
const PHUC_CURT: Dictionary = {
	"Ê, đêm nay ở Nguyễn Xiển có đua đó. Mở điện thoại coi mục Việc phụ đi.": "Nguyễn Xiển đêm nay có đua. Tự coi Việc phụ.",
}
## Phúc's radio lines in Linh's voice (Day 6: the shop, the boat chase), keyed by his line.
const LINH_FOR_PHUC: Dictionary = {
	"Tao ngồi quán cà phê đối diện nè. Bả cứ ngó ra cửa hoài, chắc đang chờ hàng.":
		"Mình ngồi quán cà phê đối diện. Bà chủ cứ ngó ra cửa, chắc đang chờ hàng.",
	"Tao đứng trên cầu thấy tụi mày nè! Phía trước có sà lan bắn pháo bông, coi chừng pháo lạc!":
		"Mình thấy các bạn từ trên cầu! Phía trước có sà lan bắn pháo bông, coi chừng pháo lạc!",
	"Khách gọi gì thì nhìn ly trên quầy, bấm [1] tới [4] đưa đúng ly. Nhanh tay lên mày!":
		"Khách gọi gì thì nhìn ly trên quầy, bấm [1] tới [4] đưa đúng ly nha. Phúc không tới, mình phụ bạn.",
	"Bầy Sói tới! Tụi nó gọi \"như cũ\" là ly L, trà truyền thống, trân châu. Nhớ nha!":
		"Bầy Sói tới! Tụi nó gọi \"như cũ\"... mà như cũ là gì vậy ta? Phúc mới biết.",
	"Tan ca rồi, khách vô ào ào kìa. Lẹ tay lên!":
		"Tan ca rồi, khách vô đông lắm. Nhanh lên nha!",
}
## The shop's ticket hint for the biker when Linh is on the radio (no explanation, on any difficulty).
const SHOP_HINT_LINH: String = "Như cũ là gì ta... hồi đó Phúc biết."
## The tracker in the suitcase: Anh Duy at the start of the parking deck (mission seconds, the StoryRadio row form).
const TRACKER_LINE: Array = [1.0, "anh_duy", "Vali tiền có gắn định vị. Tụi nó biết mình tới rồi, có thêm một đứa đang chờ.",
	"Nhận tiền là bị theo dõi đó."]
## Dễ: the deck is unchanged (no extra rider), so the line does not promise one.
const TRACKER_LINE_EASY: Array = [1.0, "anh_duy", "Vali tiền có gắn định vị. Tụi nó biết mình tới rồi.", "Nhận tiền là bị theo dõi đó."]
const CALL_AGAIN: String = "Lại là mày à? "


static func _choices(sd: Node) -> Dictionary:
	if sd == null:
		sd = StoryUtil.director()
	var ch: Variant = sd.get("choices") if sd else null
	return ch if ch is Dictionary else {}


static func reported(choices: Dictionary) -> bool:
	return String(choices.get("phuc", "")) == "report"


static func took_bribe(choices: Dictionary) -> bool:
	return String(choices.get("bribe", "")) == "take"


## StoryDirector.add_text: the text `text` from `sender` as this story's choices make it. sd (optional): the director,
## to hand over E2 with Mr.T's reported-Phúc bedtime text.
static func text(_beat_id: String, sender: String, text: String, choices: Dictionary, sd: Node = null) -> String:
	if not reported(choices):
		return text
	if sender == "Mr.T" and text == D1_BED_MR_T:
		if sd != null and sd.has_method("add_evidence"):
			sd.call("add_evidence", "E2")
			var fl: Variant = sd.get("flags")   # the locker side (E2) is done too: its marker goes away
			if fl is Dictionary:
				(fl as Dictionary)[String(StoryMissions.LOCKER_SIDE["id"])] = true
		return D1_BED_REPORTED
	if sender == "Phúc" and PHUC_CURT.has(text):
		return String(PHUC_CURT[text])
	return text


## [speaker, line] of a radio line as this story's choices make it (Phúc reported: Linh says his lines).
static func radio(speaker: String, line: String, choices: Dictionary) -> Array:
	if speaker == "phuc" and reported(choices):
		return ["linh", String(LINH_FOR_PHUC.get(line, line))]
	return [speaker, line]


## StoryRadio.lines: a beat's scheduled radio rows ([t, speaker, line, dich]) with this story's variants (the director's
## choices): Linh for Phúc, the tracker line at the start of the parking deck.
static func radio_lines(beat_id: String, rows: Array) -> Array:
	var ch: Dictionary = _choices(null)
	var out: Array = []
	for r: Variant in rows:
		var row: Array = (r as Array).duplicate()
		if row.size() >= 3:
			var v: Array = radio(String(row[1]), String(row[2]), ch)
			row[1] = v[0]
			row[2] = v[1]
		out.append(row)
	if beat_id == "d7_parking" and took_bribe(ch):
		out.push_front((TRACKER_LINE_EASY if Difficulty.easy else TRACKER_LINE).duplicate())
	return out


## MissionShop: the biker's ticket hint (Dễ explains "như cũ" unless Linh is on the radio: she does not know it).
static func shop_hint(easy: bool, choices: Dictionary) -> String:
	if reported(choices):
		return SHOP_HINT_LINH
	return "(Như cũ = ly L, Trà truyền thống, Trân châu)" if easy else "Như cũ là gì ta... Phúc vừa nói mà?"


## MissionTowerParking: the deck starts alerted (the bribe's tracker).
static func tracked(choices: Dictionary) -> bool:
	return took_bribe(choices)


## StoryCall: a story already finished once on this machine (the unlock file holds an ending).
static func second_run() -> bool:
	return not StoryChapters.reached_endings().is_empty()


## The 3 a.m. caller's line for days n.
static func call_line(n: int, again: bool) -> String:
	return (CALL_AGAIN if again else "") + "...Mày... còn... %d ngày..." % n


static func choices_now() -> Dictionary:
	return _choices(null)
