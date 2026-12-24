# File: res://scripts/story/RideCalls.gd
# Wave 11 stream story2 (spec 17.8): short phone calls on the way to the story marker. StoryTravel owns one and calls
# tick() with its own checks (every StoryTravel.TICK_S): after RIDE_S seconds of riding toward the marker (the bike moving,
# the marker nearer than when the count began, still MIN_LEFT_M away) somebody rings: Phúc with gossip, Mẹ, a shipper with
# the wrong number. The lines go one at a time through StoryRoam.toast (the phone buzzes for the first, CUE only types the
# others with the speaker's voice), each when the one before is gone and nothing else waits there.
#   - at most one call per beat, each call once per playthrough (story flag FLAG: the ids heard), none left = silence;
#   - never over a mission HUD: a mission, a side activity, a cinematic, HudSlots.quiet(), a street fight or wanted stars
#     hold the call, and end one that is running;
#   - while the phone is open the call waits (its next line too): a line is only handed to the toast when it can show at
#     once, so nothing of a call is ever queued and pops up later;
#   - Phúc never calls once he was reported (choices.phuc == "report").
class_name RideCalls
extends RefCounted

const RIDE_S: float = 8.0
const MIN_STEP_M: float = 0.75              # metres per tick (3 m/s): rolling, not standing at a light
const MIN_GAIN_M: float = 20.0              # the marker is this much nearer after RIDE_S
const MIN_LEFT_M: float = 220.0             # time to hear it out before the marker
const FLAG: String = "ride_calls"
const CUE: String = "phone_voice"           # StoryRoam.toast: typed with the speaker's voice, no buzz
const ME: String = "{name}"
const MOM: String = "Mẹ"
const SHIPPER: String = "Shipper"
## In order of preference: the first one of the day's range that was not heard yet. "phuc" = not after the report.
const CALLS: Array = [
	{"id": "phuc_fame", "days": [1, 1], "phuc": true, "lines": [
		["Phúc", "Ê, trường đồn mày bán tool. Tao nổi ké luôn nè."],
		[ME, "Nổi kiểu đó mày giữ giùm tao."],
		["Phúc", "Tao ký tên cho hai đứa rồi á."]]},
	{"id": "mom_eat", "days": [1, 3], "lines": [
		[MOM, "Alo, ăn cơm chưa con?"],
		[ME, "Dạ con ăn rồi mẹ."],
		[MOM, "Ăn rồi sao nghe gió ù ù? Ăn ngoài đường hả?"]]},
	{"id": "ship_lobby", "days": [1, 6], "lines": [
		[SHIPPER, "Em ơi xuống lấy hàng, anh đứng dưới sảnh nè."],
		[ME, "Em có đặt gì đâu anh?"],
		[SHIPPER, "Vậy em xuống lấy giùm chị Hồng nha."]]},
	{"id": "phuc_love", "days": [2, 5], "phuc": true, "lines": [
		["Phúc", "Biết gì chưa, lớp trưởng với nhỏ My quen nhau đó."],
		[ME, "Tao đang chạy xe."],
		["Phúc", "Thì mày cứ chạy, tao kể chứ mày có nói gì đâu."]]},
	{"id": "mom_study", "days": [2, 6], "lines": [
		[MOM, "Tuần này đi học sao rồi con?"],
		[ME, "Dạ... tuần này trường cho con nghỉ."],
		[MOM, "Nghỉ lễ gì mà có mình con nghỉ vậy?"]]},
	{"id": "ship_cash", "days": [2, 7], "lines": [
		[SHIPPER, "Đơn 35 nghìn tiền mặt nha em, anh tới cổng rồi."],
		[ME, "Anh nhầm số rồi anh ơi."],
		[SHIPPER, "Hôm qua em cũng nói y chang vậy."]]},
	{"id": "phuc_calc", "days": [3, 6], "phuc": true, "lines": [
		["Phúc", "Thằng Bảo bán tool đó, mở ra là máy tính bỏ túi."],
		[ME, "Trời, ai mà mua."],
		["Phúc", "Ờ... thì... tao hỏi giùm bạn tao thôi."]]},
	{"id": "mom_rice", "days": [4, 7], "lines": [
		[MOM, "Mẹ gửi đồ ăn lên rồi đó, nhớ ra bến xe lấy."],
		[ME, "Dạ, mẹ gửi gì vậy?"],
		[MOM, "Cá kho. Với 10 ký gạo, lỡ trên đó hết gạo."]]},
	{"id": "ship_plant", "days": [4, 7], "lines": [
		[SHIPPER, "Anh để hàng sau chậu cây nha em."],
		[ME, "Chậu cây nào anh? Em không có đặt."],
		[SHIPPER, "Ủa, vậy nãy giờ anh đang đứng ở nhà ai?"]]},
	{"id": "phuc_exam", "days": [7, 7], "phuc": true, "lines": [
		["Phúc", "Ê, sáng giờ tao chưa ôn chữ nào hết."],
		[ME, "Tao đang đi cứu cái kỳ thi nè."],
		["Phúc", "Cứu từ từ thôi, cho tao ôn kịp cái đã."]]},
]

var story: StoryRoam
var director: Object
var ride_s: float = 0.0
var current: Dictionary = {}                # the call on the line ({} = none)
var said: int = 0
var last_id: String = ""
var calls: int = 0
var _beat: String = ""                      # the beat that had its call
var _last := Vector2.INF
var _d0: float = 0.0


func setup(s: StoryRoam, d: Object) -> void:
	story = s
	director = d


## The next call for this save, {} = none.
static func pick(day: int, choices: Dictionary, heard: Array) -> Dictionary:
	for c: Dictionary in CALLS:
		var r: Array = c["days"]
		if day < int(r[0]) or day > int(r[1]) or heard.has(c["id"]):
			continue
		if bool(c.get("phuc", false)) and String(choices.get("phuc", "")) == "report":
			continue
		return c
	return {}


func heard() -> Array:
	var v: Variant = (director.get("flags") as Dictionary).get(FLAG, [])
	return v if v is Array else []


## A call may start or go on: plain story free roam, no fight, no stars.
func allowed() -> bool:
	if story.travel == null or not story.travel.guidance_allowed() or HudSlots.quiet():
		return false
	var c: Variant = story.roam.get("combat")
	if c != null and is_instance_valid(c) and bool(c.get("fight_active")):
		return false
	var w: Variant = story.roam.get("wanted")
	return w == null or not is_instance_valid(w) or String(w.get("state")) == "free"


## One check: dt since the last, the rider's map point, the metres left to the target ("" = none), on the bike.
func tick(dt: float, pp: Vector2, target: String, left: float, mounted: bool) -> void:
	var step: float = pp.distance_to(_last) if _last != Vector2.INF else 0.0
	_last = pp
	if not allowed():
		_hang_up()
		ride_s = 0.0
		return
	if (story.phone != null and story.phone.is_open()) or bool(story.roam.get_meta(&"mayhem_off", false)):
		return                               # looking at the phone, or through its camera: the count and the call wait
	if not current.is_empty():
		_next_line()
		return
	var beat: String = String(director.get("step"))
	if not mounted or target == "" or beat == _beat:
		ride_s = 0.0
		return
	if step < MIN_STEP_M:
		return                               # waiting at a light: the count keeps
	if ride_s <= 0.0:
		_d0 = left
	ride_s += dt
	if ride_s < RIDE_S:
		return
	ride_s = 0.0
	if left > _d0 - MIN_GAIN_M or left < MIN_LEFT_M:
		return                               # riding away, or nearly there: count again
	var c: Dictionary = pick(int(director.get("day")), director.get("choices"), heard())
	if c.is_empty() or not story.toast_idle():
		return
	_beat = beat
	current = c
	said = 0
	last_id = String(c["id"])
	calls += 1
	(director.get("flags") as Dictionary)[FLAG] = heard() + [last_id]
	_next_line()


func _next_line() -> void:
	if not story.toast_idle():
		return
	var rows: Array = current["lines"]
	if said >= rows.size():
		current = {}
		return
	var r: Array = rows[said]
	said += 1
	story.toast(String(director.call("fmt", "%s: %s" % [r[0], r[1]])), "phone_buzz" if said == 1 else CUE)


func _hang_up() -> void:
	current = {}
