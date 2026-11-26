# File: res://scripts/story/AllyScenes.gd
# The twelve hangout chats (Wave 9 stream allies, spec 2026-11-17-waves-8-9-master-design.md section 6.2), as data:
# one scene per ally rank, played by PhoneChat inside the phone's "Tin nhắn" thread.
#   SCENES[<ally id>_<rank>] = {"title", "before": [[speaker, text], ...], "options": [a, b], "answers": [to a, to b],
#                               "after": [[speaker, text], ...]}
#   speaker "ally" (the ally's bubble) or "me" (the hero's); the picked option is the hero's bubble, then the ally's
#   answer to it. The reply is flavour only: both answers rank up.
# Writing rules (spec 6.2): 8 to 12 bubbles a scene (before + the pick + the answer + after), at most 60 characters a
# bubble ("{name}" counts as the 16 characters of the longest name), one joke a scene, no real people or brands, no new
# story fact except duy_3 (it foreshadows Za Mẫn without the name), Vietnamese, no emoji, "..." as three dots. Chú Bảy
# texts in capitals without accents (a joke about him; the "[hình: ...]" photo captions are the game's words, accented).
# tests/test_story_allies.gd checks all of it.
class_name AllyScenes
extends RefCounted

const ME: String = "me"
const ALLY: String = "ally"
const MAX_CHARS: int = 60
const MIN_BUBBLES: int = 8
const MAX_BUBBLES: int = 12

const SCENES: Dictionary = {
	"phuc_1": {"title": "Mì gói lúc nửa đêm",
		"before": [
			[ALLY, "Ê {name}, tao vừa phát minh ra món đỉnh nóc."],
			[ALLY, "Mì gói nấu bằng Quái Thú. Khỏi cần nước sôi luôn."],
			[ME, "Mì sống ngâm nước tăng lực hả?"],
			[ALLY, "Ngâm 3 phút. Ngọt, có ga, sợi mì nhảy trong miệng."]],
		"options": ["Nghe ghê quá", "Cho tao thử"],
		"answers": ["Ghê là do mày chưa đủ trình. Ổn, tin tao.", "Đợi đó, tao mang qua liền. Ổn, tin tao."],
		"after": [
			[ALLY, "...Thôi khỏi. Tao vừa ói."],
			[ALLY, "Mai tao dẫn mày ăn đồ thật. Cô bánh mì đầu hẻm quen tao."],
			[ALLY, "Quán nào ba phường này tao cũng quen. Nói tên tao là bớt."]]},
	"phuc_2": {"title": "Hóng biến",
		"before": [
			[ALLY, "BIẾN"],
			[ALLY, "BIẾN TO"],
			[ALLY, "Mày vô nhóm lớp chưa"],
			[ALLY, "Có đứa bán tool thi giá 2 triệu"],
			[ALLY, "Người mua mở hộp ra: một cái máy tính bỏ túi"],
			[ALLY, "Còn tặng kèm pin dự phòng."]],
		"options": ["Tóm tắt giùm", "Kể tiếp"],
		"answers": ["Tóm lại: có đứa mua máy tính bỏ túi giá 2 triệu. Hết.", "Người mua đòi trả hàng. Người bán bảo: tool vẫn chạy mà."],
		"after": [
			[ALLY, "Nhóm lớp thả haha tới 300 cái rồi."],
			[ALLY, "Quanh mày có gì hay là tao chỉ chỗ hết. Hóng là nghề tao."]]},
	"phuc_3": {"title": "Xin lỗi mày",
		"before": [
			[ALLY, "Ê. Tao nói cái này nghiêm túc nha."],
			[ALLY, "Vụ tao mua tool... tao xin lỗi mày."],
			[ME, "Giờ mới nói hả?"],
			[ALLY, "Tao gõ rồi xóa 11 lần. Bàn phím mòn luôn chữ X."],
			[ALLY, "Tao nợ mày một mạng. Trả bằng lon Quái Thú được không?"]],
		"options": ["Được", "Hai lon"],
		"answers": ["Chốt. Mày là bạn tốt nhất của tao.", "Hai lon là tao phải nhịn ăn sáng. Thôi được."],
		"after": [
			[ALLY, "Từ giờ mày gục ở đâu, tao có mặt ở đó."],
			[ALLY, "Tay cầm lon Quái Thú. Ổn, tin tao."]]},
	"linh_1": {"title": "Chấm điểm",
		"before": [
			[ALLY, "Mình nghe kể vụ {name} đi điều tra rồi."],
			[ALLY, "Mình chấm luôn nha. Rình bãi xe: 6/10."],
			[ALLY, "Trừ 4 vì hắt xì."],
			[ME, "Mình đâu có hắt xì."],
			[ALLY, "Bảo vệ kể vậy. Bảo vệ cũng chỉ được 3/10."]],
		"options": ["Oan quá", "Cho xin vở"],
		"answers": ["Oan thì nộp đơn phúc khảo. Phí là 10 điểm.", "Vở không cho mượn. Nhưng chụp thì được."],
		"after": [
			[ALLY, "[hình: trang vở, chữ thẳng như kẻ chỉ]"],
			[ALLY, "Buổi học nào lỡ sai một lần, nhớ vở của mình là cứu được."],
			[ALLY, "Chấm tin nhắn này: 8/10. Trừ 2 vì nói nhiều."]]},
	"linh_2": {"title": "Ôn thi kiểu Linh",
		"before": [
			[ALLY, "Ôn thi nhanh. 3 câu. Trả lời trong 5 giây."],
			[ALLY, "Câu 1: vòng lặp vô tận dừng khi nào?"],
			[ME, "Khi cúp điện."],
			[ALLY, "Sai. Nhưng tự tin. 8/10."],
			[ALLY, "Câu 2: commit lúc 3 giờ sáng gọi là gì?"],
			[ME, "Gọi là tâm linh."],
			[ALLY, "Đúng một nửa. 7/10."],
			[ALLY, "Câu 3: deadline là gì?"]],
		"options": ["Là bạn", "Là ngày mai"],
		"answers": ["Sai hoàn toàn. Nhưng mình thích. 9/10.", "Đúng tuyệt đối. Buồn ghê. 10/10."],
		"after": [
			[ALLY, "Lần sau gặp nút bấm gấp, nhớ thở. Mình nhắc bài cho."]]},
	"linh_3": {"title": "10 điểm",
		"before": [
			[ALLY, "Hỏi thật. {name} nghĩ mình chấm ai được 10 chưa?"],
			[ME, "Chắc chưa đâu."],
			[ALLY, "Một lần rồi."],
			[ALLY, "Lúc {name} không bỏ chạy ở căn tin."],
			[ALLY, "Tay run, mặt tái, nhưng đứng lại. 10/10."]],
		"options": ["Ghi lại làm bằng chứng", "Cảm ơn Linh"],
		"answers": ["Đừng. Mình chối được đó. Trừ 2 vì nhây.", "Không có gì. Trừ 1 vì sến."],
		"after": [
			[ALLY, "Từ giờ mình kèm {name} học, tuần nào cũng thi lại."],
			[ALLY, "Được học lại thì phải học cho ra hồn nha."]]},
	"duy_1": {"title": "Onboarding",
		"before": [
			[ALLY, "Ok e, onboarding nhanh. Stack của a full serverless."],
			[ALLY, "(Dịch: Anh không có văn phòng.)"],
			[ALLY, "Backend a viết Rust, deploy multi-region, zero downtime."],
			[ALLY, "(Dịch: Anh giỏi.)"],
			[ALLY, "Tối nay a cần sync với e, ping a trước 15 phút."],
			[ALLY, "(Dịch: Anh đói.)"]],
		"options": ["Dạ", "Dịch giùm em câu vừa rồi"],
		"answers": ["Good. E học nhanh đó.", "(Dịch: Mua giùm anh ổ bánh mì.)"],
		"after": [
			[ALLY, "Btw a đọc được camera an ninh của mấy cái hầm."],
			[ALLY, "(Dịch: Bảo vệ đứng đâu, anh thấy hết.)"]]},
	"duy_2": {"title": "Standup 3 giờ sáng",
		"before": [
			[ALLY, "E dậy chưa. Standup nhanh."],
			[ME, "Ba giờ sáng mà anh."],
			[ALLY, "Giờ vàng. Không ai merge code đè lên a."],
			[ALLY, "A đang refactor camera đường của phường cho vui."],
			[ALLY, "(Dịch: Anh đang nghịch camera phường.)"],
			[ALLY, "Code cũ của phường: một file 8 nghìn dòng tên final2."]],
		"options": ["Anh ngủ đi", "Cho em xem với"],
		"answers": ["Ngủ là việc của người không có bug.", "Đây. Con mèo này qua ngã tư 40 lần rồi."],
		"after": [
			[ALLY, "Từ giờ e bị truy, ai đuổi e là a thấy hết."],
			[ALLY, "(Dịch: Anh canh cho, cứ chạy đi.)"]]},
	"duy_3": {"title": "Postmortem",
		"before": [
			[ALLY, "Postmortem vụ startup cũ của a. E muốn nghe không."],
			[ALLY, "(Dịch: Anh kể chuyện buồn.)"],
			[ALLY, "CTO cũ trả lương a bằng equity. 0,01 %."],
			[ALLY, "Một năm a code 90 tiếng một tuần."],
			[ALLY, "Hết năm, 0,01 % đó mua được nửa ly trà đá."]],
		"options": ["Ai vậy anh", "0,01 % của gì"],
		"answers": ["Chưa tới lúc nói. Tên đó giờ to lắm rồi.", "Của một công ty chưa từng có đồng doanh thu nào."],
		"after": [
			[ALLY, "Bài học: gõ sai một chữ thì sửa, đừng đập bàn phím."],
			[ALLY, "(Dịch: Anh chỉ e mẹo gõ sai mà không mất combo.)"]]},
	"bay_1": {"title": "CHAU OI",
		"before": [
			[ALLY, "CHAU OI CHU BAY DAY"],
			[ALLY, "CHU MOI HOC NHAN TIN. CHAU THAY CHU KHONG"],
			[ALLY, "CHU GUI HINH CON LU NE"],
			[ALLY, "[hình: một ngón tay]"],
			[ALLY, "[hình: cái đuôi, mờ]"],
			[ALLY, "[hình: trần nhà]"]],
		"options": ["Đẹp quá chú", "Chú che ống kính rồi"],
		"answers": ["LU DEP NHAT PHUONG. CHU BIET MA", "CHU CHE DAU. LU NO DUNG SAU NGON TAY"],
		"after": [
			[ALLY, "TRONG TRUONG CON CHAY THOAI MAI. CHU DAN ANH EM ROI"],
			[ALLY, "LAN DAU THI CHI NHAC THOI. KHONG AI BAT CON"]]},
	"bay_2": {"title": "Lu đi học",
		"before": [
			[ALLY, "CHAU OI LU TOT NGHIEP ROI"],
			[ALLY, "[hình: giấy khen, dòng chữ TỐT NGHIỆP LOẠI KHÁ]"],
			[ALLY, "TRUONG HUAN LUYEN CHO. HOC 3 THANG"],
			[ME, "Lu học môn gì vậy chú?"],
			[ALLY, "MON NGOI. MON NAM. MON HUC NGUOI LA"]],
		"options": ["Lu giỏi", "Loại khá thôi hả chú"],
		"answers": ["GIOI CHU. MON HUC LU DUOC 10", "TAI MON NAM. LU NO KHONG CHIU NAM"],
		"after": [
			[ALLY, "CHU DAY CON THOI COI. HUYT 2 CAI LA LU TOI"],
			[ALLY, "AI DUOI CON LA LU HUC. HUC NHE THOI, KHONG CAN"]]},
	"bay_3": {"title": "Thời của chú",
		"before": [
			[ALLY, "CHAU BIET KHONG. HOI XUA CHU CHAY XE NHANH NHAT PHUONG"],
			[ALLY, "CO LAN CHU CHO MAM CO TIEC CUOI KIP GIO LANH"],
			[ME, "Xe gì vậy chú?"],
			[ALLY, "XE DO CON 11 KY TRA GOP"],
			[ALLY, "XE THI DO HET RUOT. TRA GOP THI CHUA XONG"]],
		"options": ["Chú đua với con không", "11 kỳ luôn"],
		"answers": ["DUA THI DUA. CHU CHAP CON 1 KY", "11 KY. CHU MOI TRA TOI KY THU 3"],
		"after": [
			[ALLY, "GIO CHU DEM XE GIUM CON. GIU NUT F LA CHU TOI"],
			[ALLY, "TIEM SUA XE QUEN CHU. NOI TEN CHU LA BOT TIEN"]]},
}

## The first bubble when the ally already knew the hero from an earlier run (ranks are global, spec 6.1).
const GREETINGS: Dictionary = {
	"phuc": "Ủa, mặt mày quen dữ. Kiếp trước tụi mình thân lắm hả?",
	"linh": "Lại là {name}. Mình nhớ mặt. Lần trước được 7/10.",
	"duy": "E quay lại hả. A còn giữ session cũ của e nè.",
	"bay": "CHAU QUEN QUEN. CHU NHO RA ROI, LU CUNG NHO",
}

## The morning invitation of a free beat (spec 6.3), in each voice.
const INVITES: Dictionary = {
	"phuc": "Rảnh không? Nhắn tao. Có chuyện hay lắm.",
	"linh": "Hôm nay rảnh không? Nhắn mình. Mang theo vở.",
	"duy": "E rảnh thì ping a. (Dịch: Nhắn anh.)",
	"bay": "CHAU RANH KHONG. NHAN CHU NHA",
}


static func key(ally_id: String, rank: int) -> String:
	return "%s_%d" % [ally_id, rank]


static func has_scene(ally_id: String, rank: int) -> bool:
	return SCENES.has(key(ally_id, rank))


## The scene that takes ally_id to `rank` ({} when none).
static func scene(ally_id: String, rank: int) -> Dictionary:
	return SCENES.get(key(ally_id, rank), {})


## The bubbles in order for the option picked (0 or 1): [[speaker, text], ...] with the hero's pick and the ally's
## answer in the middle. The choice sits at index choice_index(s).
static func bubbles(s: Dictionary, pick: int) -> Array:
	var out: Array = []
	for b: Variant in s.get("before", []):
		out.append((b as Array).duplicate())
	var p: int = clampi(pick, 0, 1)
	out.append([ME, String((s["options"] as Array)[p])])
	out.append([ALLY, String((s["answers"] as Array)[p])])
	for a: Variant in s.get("after", []):
		out.append((a as Array).duplicate())
	return out


## Index of the hero's pick in bubbles() (= the number of bubbles before the choice).
static func choice_index(s: Dictionary) -> int:
	return (s.get("before", []) as Array).size()


static func count(s: Dictionary) -> int:
	return choice_index(s) + 2 + (s.get("after", []) as Array).size()


## Every text of a scene (the bubbles of both picks), for the writing checks.
static func all_texts(s: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for b: Variant in s.get("before", []):
		out.append(String((b as Array)[1]))
	for o: Variant in s.get("options", []):
		out.append(String(o))
	for a: Variant in s.get("answers", []):
		out.append(String(a))
	for c: Variant in s.get("after", []):
		out.append(String((c as Array)[1]))
	return out


## The length a text shows at with the longest name (StoryDirector.NAME_MAX, 16 characters) in place of {name}.
static func shown_len(text: String) -> int:
	return text.replace("{name}", "x".repeat(16)).length()
