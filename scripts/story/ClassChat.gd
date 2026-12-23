# File: res://scripts/story/ClassChat.gd
# Wave 11 stream story2 (spec 17.8): the phone's fifth thread, "Nhóm lớp (99+)": the class group gossips about "đứa bị đình
# chỉ" without knowing it reads along, and Bảo sells a "tool" that is a pocket calculator. 3-5 lines a day, some of them
# after what the player chose. Nothing is saved: rows() works them out from the day and the choices, so an old save has the
# whole thread at once, and it never counts as unread, buzzes or toasts (99+ is a name here, as in every class group).
class_name ClassChat
extends RefCounted

const NAME: String = "Nhóm lớp (99+)"
const COLOR := Color("#4FC3F7")
const NAME_COLORS: Dictionary = {"Lớp trưởng": Color("#FFD166"), "Khang": Color("#7BDFF2"), "My": Color("#FF9ECF"),
	"Bảo": Color("#A5E887"), "Phúc": Color("#FF9A3C")}
## day -> [[who, line (, choice id, value)], ...]: a row with a choice shows only when it was made that way.
const DAYS: Dictionary = {
	0: [["Lớp trưởng", "8h thi EOS nha mọi người. Ai trễ tự chịu."],
		["Khang", "ai có đề năm ngoái k cho xin với"],
		["My", "đề năm ngoái thì năm ngoái thi rồi, xin chi nữa"],
		["Bảo", "t dậy rồi mà mắt t chưa dậy"]],
	1: [["Khang", "ê nghe nói lớp mình có đứa bị đình chỉ 7 ngày"],
		["My", "ai zợ"],
		["Bảo", "nó đang ở trong group này á mấy má"],
		["Lớp trưởng", "Nhóm này để hỏi bài, không phải để hóng."],
		["Khang", "hóng xong hỏi bài liền"]],
	2: [["Bảo", "pass tool thi EOS 200k, bao đậu, ib t"],
		["My", "t mua rồi nha, nó là cái máy tính bỏ túi"],
		["Bảo", "thì nó tính đúng mà, sai chỗ nào"],
		["Khang", "Phúc bị phòng khảo thí mời lên uống trà kìa, ai khai vậy ta", "phuc", "report"],
		["Khang", "Phúc nay đi học đúng giờ, thấy sợ sợ sao á", "phuc", "cover"]],
	3: [["My", "tối qua có đứa đua với nguyên bầy trên Nguyễn Xiển"],
		["Khang", "đứa bị đình chỉ chứ ai, t thấy cái balo"],
		["Bảo", "bị đình chỉ mà sống năng suất hơn t"],
		["Lớp trưởng", "Assignment 2 hạn tối nay nha."],
		["Bảo", "ủa có assignment 1 hả"]],
	4: [["Bảo", "bến container tối qua đùng đùng, tưởng tết"],
		["My", "t tưởng nhà ai cưới, tính qua ăn ké"],
		["Bảo", "sale tool còn 150k, tặng kèm 2 viên pin"],
		["Khang", "máy tính bỏ túi mà bán pin rời hả"]],
	5: [["My", "căn tin đóng cửa sửa bàn ghế rồi, nhịn đi mọi người"],
		["Khang", "trưa qua trong đó có 3 đứa y chang nhau xếp hàng"],
		["Bảo", "sinh ba hả"],
		["Khang", "t đếm lại là 5"],
		["Phúc", "đứa bị đình chỉ là bạn t, ai nói xấu ra sân bóng gặp t", "phuc", "cover"],
		["My", "hỏi Phúc mà nó seen k rep, chắc giận rồi", "phuc", "report"]],
	6: [["Khang", "wifi BE6 chết từ tối qua, nghe đâu dưới hầm cháy server"],
		["My", "qua Trà Sữa Lọ xài ké wifi đi"],
		["Bảo", "uống bên đó xong t tỉnh tới giờ luôn, 2 ngày rồi"],
		["Lớp trưởng", "Mai 8h thi. Ai chưa ôn thì bắt đầu cầu nguyện."]],
	7: [["Lớp trưởng", "8h thi nha. Hôm nay là hôm nay á."],
		["Khang", "tối qua đứa bị đình chỉ ôm nguyên vali tiền, giàu quên lớp", "bribe", "take"],
		["Khang", "nghe đồn đứa bị đình chỉ chê nguyên vali tiền, t thì t khóc", "bribe", "refuse"],
		["My", "nó mà vô thi kịp là t bao trà sữa cả lớp"],
		["Bảo", "tool đợt cuối, lần này máy tính có pin sẵn"],
		["Lớp trưởng", "Bảo bị tắt tiếng tới hết kỳ thi."]],
}


## One day's rows [[who, line], ...] for these choices.
static func of_day(day: int, choices: Dictionary) -> Array:
	var out: Array = []
	for r: Array in DAYS.get(day, []):
		if r.size() < 4 or String(choices.get(r[2], "")) == String(r[3]):
			out.append([r[0], r[1]])
	return out


## The whole thread up to `day`, in the phone's message form.
static func rows(day: int, choices: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for d: int in range(0, day + 1):
		for r: Array in of_day(d, choices):
			out.append({"from": NAME, "who": r[0], "text": r[1], "day": d, "read": true})
	return out
