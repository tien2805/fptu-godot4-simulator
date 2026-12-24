# File: res://scripts/story/StoryMissions.gd
# Mission registry of the story "TOOL ĐEN" as data (spec A2-D3). Each beat:
#   day, title, kind (cine | stage | bed | call | video | day | locked), next (beat id, "" = end of the content so far),
#   objective (phone + HUD line, {name} substituted by StoryDirector), tod (FreeRoam time of day while the beat runs),
#   texts ([sender, text] sent when the beat starts), and per kind:
#   cine / video: slot (timeline / music slot), at (StoryRoam anchor the stage is searched around);
#   stage: optional intro (mission-intro cinematic played on [E] before the stage, once; A2-D17);
#   stage: stage (StageManager.StageID), anchor (marker), return (anchor of the return spot after a win), replay (short
#          replay music slot), evidence (granted on the win);
#   bed: anchor; call: days (N of "Mày còn N ngày").
# Phase B (plan 2026-10-25-phase-b-integration.md) adds:
#   mission: mission (StoryRoam mission id: stakeout | chase | corridor | canteen), anchor (marker / start spot);
#   fight: fight (d1 | d4, MeleeFight), anchor; horror: anchor (marker), replay (seg_d4_escape), scene (Night Building);
#   optional on mission / fight: intro (cinematic played once on [E]), auto (starts right after the previous beat when it
#   was entered live, otherwise a marker at anchor), after (cinematic played on the win before the next beat), replay;
#   cine + anchor: the cinematic waits for [E] at a marker; slot_by_choice {"id", <key>: slot}: a branch tail;
#   side: optional side markers [{id, anchor, title, need (flag), evidence, line}] shown while the beat runs (E2 locker);
#   flag: set on the win (d1_key: Mũ Đỏ drops the locker key); placeholder: bed beat of a day that is not built yet.
# Phase C (plan 2026-10-26-phase-c-integration.md) adds:
#   mission: bike_chase (Day 2 on Nguyễn Xiển), bridge (the Day 2 horror beat under the Rạch Hầm bridge), sneak, gunfight,
#            crates, forklift (Day 3 in the container yard, a FreeRoam level built while a "lair": "yard" beat is current);
#   fight: d2 (Sói Xám); kind lair: a task (stealth | gunfight | hack | duel) inside a dedicated scene ("lair": "basement",
#          the Day 5 server basement); cine beats inside that scene carry "lair": "basement" too (in free roam every
#          basement beat is a marker that launches the scene);
#   next_by_choice {"id", <key>: beat}: the branch a choice tail follows (choice 2: accept -> ending C);
#   ending: the story ends after this beat's cinematic (the save is marked finished, then the main menu); w4-endings:
#   "ending": "auto" (d7_ending) evaluates the ending and plays its sequence and the end summary (StoryEndingRunner);
#   after_at: anchor of an "after" cinematic (yard: the cine pad); flag_by_info {info key: flag}: set from the mission's
#   result (d3_all_crates opens the optional E4).
# Day 2 "Tokyo Drift" (plan 2026-10-27-d2x-drift.md) adds mission drift_duel: the beat d2_drift (the drift race against
# Sói Xám on the Rạch Hầm bridge course) between d2_chase and d2_bridge; saves at d2_bridge or later are unchanged.
# Days 0-6 are implemented (Day 6, w4-day6: the lair "canal" = StoryCanal, the day ends with "next": "d7_start"); old
# saves at a placeholder of a day that is now playable resume at that day's first beat (migrate). Anchors are resolved by StoryRoam.
# Wave 9 (spec 5.2, plan 2026-11-17-w9-week.md) adds kind free: the daytime slot "Ban ngày tự do" between each
# dN_morning and the day's first mission (Days 1-6): tod (before the slot), after_tod (once the slot is used), anchor
# (the bed marker that ends the beat), tonight / tonight_note (the night's appointment for the chip and the phone);
# and the synthetic beat free_day (the free days after an ending, spec 5.6), built by beat() like dN_locked.
class_name StoryMissions
extends RefCounted

const FIRST: String = "d0_cold"   # w9-hearing: the cold open (spec 17.3), then d0_wake
const KINDS: Array[String] = ["cine", "stage", "bed", "call", "video", "day", "locked", "mission", "fight", "horror", "lair",
	"free"]
const MISSIONS: Array[String] = ["stakeout", "chase", "corridor", "canteen", "bike_chase", "bridge", "sneak", "gunfight",
	"crates", "forklift", "drift_duel"]
const FIGHTS: Array[String] = ["d1", "d4", "d2"]
## Phase C: tasks of a "lair" beat (run by the lair scene) and the scene of each dedicated lair.
const LAIR_TASKS: Array[String] = ["stealth", "gunfight", "hack", "duel", "shop", "backroom", "boat",
	# Day 7 (w4-day7): the floors and the boss phases of the Lọ Academy tower (StoryTower)
	"parking", "warehouse", "servers", "mannequins", "lasers", "boss_guns", "boss_dark", "boss_saber", "typing"]
const LAIR_SCENES: Dictionary = {"basement": "res://scenes/story/StoryBasement.tscn", "canal": "res://scenes/story/StoryCanal.tscn",
	"tower": "res://scenes/story/StoryTower.tscn"}   # Day 7 (w4-day7)
## Saves stopped at a placeholder of a day that is now playable resume at the day's first playable beat (B-D6, Phase C:
## old saves keep working).
const MIGRATE: Dictionary = {"d1_locked": "d1_stakeout", "d2_locked": "d2_chase", "d3_locked": "d3_sneak", "d4_locked": "d4_canteen",
	"d2_wait": "d2_chase", "d3_wait": "d3_sneak", "d5_locked": "d5_stealth",
	"d6_locked": "d6_shop", "d7_locked": "d7_parking"}   # w5-complete G3: no save dead-ends on a locked Day 7
const HORROR_SCENE: String = "res://scenes/story/StoryNightEscape.tscn"
const PLACEHOLDER_SUFFIX: String = "Về BE6 ngủ để sang ngày tiếp."
const DAY_TITLES: Array[String] = ["Phòng 311", "Shipper bóng đêm", "Bầy Sói", "Bến container", "Cừu nhân bản", "Hầm server",
	"Trà Sữa Lọ", "Học thật, đậu thật"]
const SENDERS: Array[String] = ["Mr.T", "Phúc", "Linh", "Anh Duy", "Số lạ"]
## The synthetic beat of the free days after an ending (spec 5.6): no next, no mission.
const FREE_DAY: String = "free_day"
const FREE_DAY_BEAT: Dictionary = {"day": 7, "title": "Ngày tự do", "kind": "free", "tod": "morning", "after_tod": "sunset",
	"anchor": "be6_bed", "next": "", "tonight": "", "tonight_note": "",
	"objective": "Ngày tự do: lớp học, bạn bè, việc phụ. Về giường BE6 để sang ngày mới"}
const EVIDENCE_IDS: Array[String] = ["E1", "E2", "E3", "E4", "E5", "E6", "E7"]
const EVIDENCE: Dictionary = {
	"E1": "Ảnh tai nghe phát sáng xanh (phòng 311)",
	"E2": "Danh sách shipper giao tool",
	"E3": "Trang sổ dưới gầm cầu Rạch Hầm",
	"E4": "Bảng kê hàng container",
	"E5": "Danh sách thi hộ của Cừu Dolly",
	"E6": "Log giao dịch Lọ Thần 9.0",
	"E7": "Sổ cái Trà Sữa Lọ",
}
const LOCKED_SUFFIX: String = "sắp có trong bản cập nhật sau"
## E2 (B-D5 beat 7, optional): the locker key Mũ Đỏ dropped in the brawl opens a campus locker with the courier list.
const LOCKER_SIDE: Dictionary = {"id": "d1_locker", "anchor": "locker", "title": "Tủ đồ của Mũ Đỏ (tùy chọn)",
	"need": "d1_key", "evidence": "E2", "line": "Chìa khóa của Mũ Đỏ mở được tủ này... bên trong là danh sách shipper!"}
## E3 (C-D6 beat 7, optional): a ledger page under the Rạch Hầm bridge, offered from the duel's end until Day 2's bed.
const LEDGER_SIDE: Dictionary = {"id": "d2_ledger", "anchor": "bridge_ledger", "title": "Lục gầm cầu (tùy chọn)",
	"evidence": "E3", "line": "Một trang sổ rơi dưới gầm cầu... toàn mã đơn hàng Lọ Thần!"}
## E4 (C-D7 beat 8, optional): the manifest, only when every crate of smart glasses was destroyed (flag d3_all_crates).
const MANIFEST_SIDE: Dictionary = {"id": "d3_manifest", "anchor": "yard_manifest", "title": "Bảng kê hàng (tùy chọn)",
	"need": "d3_all_crates", "evidence": "E4", "line": "Thùng vỡ hết, lộ ra bảng kê hàng dán dưới đáy: nơi nhận là... phòng thi!"}

const BEATS: Dictionary = {
	"d0_cold": {"day": 0, "title": "7 ngày trước", "kind": "cine", "slot": "cold_open", "at": "", "tod": "morning",
		"next": "d0_wake", "objective": "Dậy đi {name}! Sắp trễ giờ thi EOS rồi"},   # w9-hearing: the cold open (spec 17.3)
	"d0_wake": {"day": 0, "title": "Tôi là ai, đây là đâu?", "kind": "cine", "slot": "cine_d0_wake", "at": "be6_door",
		"tod": "morning", "next": "d0_race", "objective": "Dậy đi {name}! Sắp trễ giờ thi EOS rồi"},
	"d0_race": {"day": 0, "title": "Đua tới FPTU", "kind": "stage", "stage": 1, "anchor": "be6_plaza", "return": "room311",
		"replay": "seg_d0_race", "tod": "morning", "next": "d0_exam",
		"objective": "Phóng xe tới FPTU trước 07:30! Tới cột hồng trước sảnh BE6, bấm [E]",
		"texts": [["Phúc", "Ê!!! Thi EOS 8h đó, 7h05 rồi!!!"]]},
	"d0_exam": {"day": 0, "title": "Phòng 311", "kind": "stage", "stage": 7, "anchor": "room311", "return": "room311",
		"replay": "seg_d0_exam", "evidence": "E1", "intro": "cine_d0_brief", "tod": "morning", "next": "d0_exam_end",
		"objective": "Lên phòng 311 phụ Mr.T coi thi: cột hồng ở sân trong, bấm [E]",
		"texts": [["Mr.T", "{name} ơi, em lên phòng 311 phụ thầy coi thi nhé. Thấy gì lạ thì chụp lại giúp thầy."]]},
	"d0_exam_end": {"day": 0, "title": "Bằng chứng đầu tiên", "kind": "cine", "slot": "cine_d0_exam", "at": "room311",
		"tod": "morning", "next": "d0_bed", "objective": "Mr.T đang đợi ở sân trong"},
	"d0_bed": {"day": 0, "title": "Về BE6 ngủ", "kind": "bed", "anchor": "be6_bed", "tod": "sunset", "next": "d0_midnight",
		"objective": "Một ngày dài... Về BE6 đi ngủ: cột hồng trước sảnh, bấm [E]",
		"texts": [["Mr.T", "Cảm ơn em nhiều, {name}. Ảnh tai nghe thầy gửi Phòng Khảo thí rồi. Mai thầy bao cà phê, cà phê gói."],
			["Phúc", "Tối nay tao qua BE6 ngủ ké nha mày. Có mì gói chưa?"]]},
	"d0_midnight": {"day": 0, "title": "Nửa đêm ở BE6", "kind": "cine", "slot": "cine_d0_midnight", "at": "be6_door",
		"tod": "night", "next": "d0_call", "objective": "Ngủ đi... nếu ngủ được"},
	"d0_call": {"day": 0, "title": "Cuộc gọi 3 giờ sáng", "kind": "call", "days": 7, "tod": "night", "next": "d0_intro",
		"objective": "Ai gọi giờ này?"},
	"d0_intro": {"day": 0, "title": "TOANG!", "kind": "video", "slot": "ai_intro", "at": "be6_door", "tod": "morning",
		"next": "d1_start", "objective": "Đọc email của Phòng Khảo thí...",
		"texts": [["Số lạ", "Mày... còn... 7 ngày..."], ["Mr.T", "Thầy tin em. Tìm bằng chứng đi."]]},
	"d1_start": {"day": 1, "title": "Ngày 1", "kind": "day", "tod": "morning", "next": "d1_morning"},
	# day start (A2-D17): the parameterized cine_day_start with the day's first text; later days add dN_start / dN_morning
	"d1_morning": {"day": 1, "title": "Sáng Ngày 1", "kind": "cine", "slot": "cine_day_start", "at": "be6_door",
		"tod": "morning", "next": "d1_free", "objective": "Ngày mới... còn 7 ngày để minh oan",
		"texts": [["Phúc", "Ê, tao nghe chuyện rồi... tối nay gặp ở campus nhé."]]},
	# ----- Day 1 "Shipper bóng đêm" (B-D5), night on the real map -----
	# the daytime slot (Wave 9, spec 5.2): one class or one hangout, or sleep until the evening
	"d1_free": {"day": 1, "title": "Ban ngày tự do", "kind": "free", "tod": "morning", "after_tod": "sunset", "anchor": "be6_bed",
		"next": "d1_stakeout", "tonight": "Cổng chính FPTU", "tonight_note": "Mr.T hẹn 8 giờ ở cổng chính FPTU",
		"objective": "Ban ngày tự do. Tối nay 8 giờ: gặp Mr.T ở cổng chính FPTU",
		"texts": [["Mr.T", "{name}, 8 giờ tối ra cổng chính trường gặp thầy. Có vụ shipper giao tool."],
			["Mr.T", "Hội đồng kỷ luật xem cả bảng điểm tuần này đó em. Ban ngày cứ đi học cho đàng hoàng, tối mình tính."]]},
	"d1_stakeout": {"day": 1, "title": "Rình bãi xe", "kind": "mission", "mission": "stakeout", "anchor": "campus_gate",
		"intro": "cine_d1_intro", "tod": "night", "next": "d1_chase",
		"objective": "Tối nay Mr.T hẹn ở cổng chính FPTU: cột hồng trước cổng, bấm [E]"},
	"d1_chase": {"day": 1, "title": "Đuổi theo Mũ Đỏ", "kind": "mission", "mission": "chase", "anchor": "chase_start",
		"auto": true, "replay": "seg_d1_chase", "tod": "night", "next": "d1_brawl",
		"objective": "Shipper Mũ Đỏ bỏ chạy! Bám theo, đừng để cách quá 25 m"},
	"d1_brawl": {"day": 1, "title": "Ba shipper", "kind": "fight", "fight": "d1", "anchor": "west_gate", "auto": true,
		"after": "seg_d1_brawl", "flag": "d1_key", "tod": "night", "next": "d1_corridor",
		"win_line": "Mũ Đỏ đánh rơi một chiếc chìa khóa tủ đồ. Tủ ở sân trong, ghé mở thử không?",
		"objective": "Ba shipper chặn đường! Hạ hết bọn nó bằng tay không"},
	"d1_corridor": {"day": 1, "title": "Hành lang tối", "kind": "mission", "mission": "corridor", "anchor": "corridor",
		"after": "cine_d1_corridor", "tod": "night", "next": "d1_choice", "side": [LOCKER_SIDE],
		"objective": "Phúc hẹn ở sân trong. Đi qua hành lang tầng trệt: cột hồng ở sân trong, bấm [E]",
		"texts": [["Phúc", "Tao đang ở sân trong, qua hành lang tầng trệt nha. Có chuyện muốn nói."]]},
	"d1_choice": {"day": 1, "title": "Phúc thú nhận", "kind": "cine", "slot": "cine_d1_choice", "at": "", "anchor": "bench", "choice": "phuc",
		"tod": "night", "next": "d1_choice_tail", "side": [LOCKER_SIDE],
		"objective": "Phúc đang ngồi ghế đá ở sân trong: cột hồng, bấm [E]"},
	"d1_choice_tail": {"day": 1, "title": "Lựa chọn 1", "kind": "cine", "slot": "cine_d1_choice_cover", "at": "",
		"slot_by_choice": {"id": "phuc", "cover": "cine_d1_choice_cover", "report": "cine_d1_choice_report"},
		"tod": "night", "next": "d1_end", "objective": "Phúc..."},
	"d1_end": {"day": 1, "title": "Sói Xám", "kind": "cine", "slot": "cine_d1", "at": "", "tod": "night", "next": "d1_bed",
		"objective": "Điện thoại của shipper có tin nhắn lạ..."},
	"d1_bed": {"day": 1, "title": "Về BE6 ngủ", "kind": "bed", "anchor": "be6_bed", "tod": "night", "next": "d1_call",
		"side": [LOCKER_SIDE], "objective": "Khuya rồi. Về BE6 đi ngủ: cột hồng trước sảnh, bấm [E]",
		"texts": [["Mr.T", "Sói Xám, Nguyễn Xiển... thầy ghi vô sổ điểm danh rồi. Em về nghỉ đi, {name}."],
			["Phúc", "Ê, đêm nay ở Nguyễn Xiển có đua đó. Coi mục Việc phụ đi, tao ở nhà cổ vũ bằng mồm."]]},
	"d1_call": {"day": 1, "title": "Cuộc gọi 3 giờ sáng", "kind": "call", "days": 6, "tod": "night", "next": "d2_start",
		"objective": "Lại là số lạ..."},
	# ----- Day 2 "Bầy Sói" (C-D6), night on Nguyễn Xiển and under the Rạch Hầm bridge -----
	"d2_start": {"day": 2, "title": "Ngày 2", "kind": "day", "tod": "morning", "next": "d2_morning"},
	"d2_morning": {"day": 2, "title": "Sáng Ngày 2", "kind": "cine", "slot": "cine_day_start", "at": "be6_door",
		"tod": "morning", "next": "d2_free", "objective": "Ngày mới... còn 6 ngày",
		"texts": [["Anh Duy", "Ok e, a là Duy bên Khảo thí, Mr.T nhờ a support. Tối nay a trace route Bầy Sói, e qua lobby BE6 sync nhé. (Dịch: Tối nay qua sảnh BE6 gặp anh.)"]]},
	# the daytime slot (Wave 9, spec 5.2): one class or one hangout, or sleep until the evening
	"d2_free": {"day": 2, "title": "Ban ngày tự do", "kind": "free", "tod": "morning", "after_tod": "sunset", "anchor": "be6_bed",
		"next": "d2_chase", "tonight": "Bầy Sói", "tonight_note": "anh Duy hẹn ở góc sảnh BE6",
		"objective": "Ban ngày tự do. Tối nay: anh Duy hẹn ở góc sảnh BE6"},
	"d2_chase": {"day": 2, "title": "Bầy Sói", "kind": "mission", "mission": "bike_chase", "anchor": "duy_corner",
		"intro": "cine_d2_intro", "replay": "seg_d2_chase", "tod": "night", "next": "d2_drift",
		"objective": "Anh Duy đợi ở góc sảnh BE6: cột hồng, bấm [E]"},
	"d2_drift": {"day": 2, "title": "Đua với Sói Xám", "kind": "mission", "mission": "drift_duel", "anchor": "bridge_road",
		"auto": true, "tod": "night", "next": "d2_bridge",
		"objective": "Hai vòng, ai về cầu Rạch Hầm trước thì thắng. Đạp Sói Xám, drift lấy nitro!"},
	"d2_bridge": {"day": 2, "title": "Gầm cầu Rạch Hầm", "kind": "mission", "mission": "bridge", "anchor": "bridge_road",
		"auto": true, "tod": "night", "next": "d2_duel", "objective": "Sương mù dưới gầm cầu Rạch Hầm... lại gần xem"},
	"d2_duel": {"day": 2, "title": "Sói Xám", "kind": "fight", "fight": "d2", "anchor": "bridge_bank", "auto": true,
		"after": "seg_d2_boss", "tod": "night", "next": "d2_end",
		"win_line": "Sói Xám nằm đo ván. Quanh gầm cầu hình như có gì đó rơi ra...",
		"objective": "Sói Xám ra tay! Hạ đầu đàn Bầy Sói bằng tay không"},
	"d2_end": {"day": 2, "title": "Trói Sói Xám", "kind": "cine", "slot": "cine_d2", "at": "", "anchor": "bridge_pillar",
		"tod": "night", "next": "d2_bed", "side": [LEDGER_SIDE],
		"objective": "Trói Sói Xám vào trụ cầu: cột hồng, bấm [E]. Lục quanh gầm cầu thử xem"},
	"d2_bed": {"day": 2, "title": "Về BE6 ngủ", "kind": "bed", "anchor": "be6_bed", "tod": "night", "next": "d2_call",
		"side": [LEDGER_SIDE], "objective": "Hàng về bến container của Alexander. Về BE6 ngủ: cột hồng trước sảnh, bấm [E]",
		"texts": [["Anh Duy", "Log của Sói Xám a parse xong r, toàn ship về bến container. Mai a brief tiếp nha e. (Dịch: Ngủ đi.)"]]},
	"d2_call": {"day": 2, "title": "Cuộc gọi 3 giờ sáng", "kind": "call", "days": 5, "tod": "night", "next": "d3_start",
		"objective": "Lại là số lạ..."},
	# ----- Day 3 "Bến container" (C-D7), night in the container yard by the canal (FreeRoam, LairYard) -----
	"d3_start": {"day": 3, "title": "Ngày 3", "kind": "day", "tod": "morning", "next": "d3_morning"},
	"d3_morning": {"day": 3, "title": "Sáng Ngày 3", "kind": "cine", "slot": "cine_day_start", "at": "be6_door",
		"tod": "morning", "next": "d3_free", "objective": "Ngày mới... còn 5 ngày",
		"texts": [["Anh Duy", "Morning e, a đang scan camera bến container, tối nay mình deploy. (Dịch: Tối nay đi bến container.)"]]},
	# the daytime slot (Wave 9, spec 5.2): one class or one hangout, or sleep until the evening
	"d3_free": {"day": 3, "title": "Ban ngày tự do", "kind": "free", "tod": "morning", "after_tod": "sunset", "anchor": "be6_bed",
		"next": "d3_sneak", "tonight": "Bến container", "tonight_note": "anh Duy hẹn ở bến cạnh kênh",
		"objective": "Ban ngày tự do. Tối nay: bến container cạnh kênh"},
	"d3_sneak": {"day": 3, "title": "Lẻn vào bến container", "kind": "mission", "mission": "sneak", "anchor": "yard_gate",
		"intro": "cine_d3_intro", "lair": "yard", "tod": "night", "next": "d3_mannequins",
		"objective": "Bến container bên kênh, cạnh cầu Rạch Hầm: cột hồng ở cổng bãi, bấm [E]"},
	"d3_mannequins": {"day": 3, "title": "Container bí ẩn", "kind": "cine", "slot": "cine_d3_mannequins", "at": "yard_pad",
		"lair": "yard", "tod": "night", "next": "d3_gunfight", "objective": "Container kia có gì..."},
	"d3_gunfight": {"day": 3, "title": "Đấu súng ở bến", "kind": "mission", "mission": "gunfight", "anchor": "yard_mid",
		"auto": true, "lair": "yard", "replay": "seg_d3_gunfight", "tod": "night", "next": "d3_crates",
		"objective": "Lẫn vào đám ma-nơ-canh: giữ [X] đứng im khi đèn pin quét tới. Rồi núp [Ctrl] bắn trả, lên cần cẩu thả container"},
	"d3_crates": {"day": 3, "title": "Đập thùng kính", "kind": "mission", "mission": "crates", "anchor": "yard_mid",
		"auto": true, "lair": "yard", "replay": "seg_d3_crates", "flag_by_info": {"all": "d3_all_crates"}, "tod": "night",
		"next": "d3_boss", "objective": "Phá hết các thùng kính thông minh trước khi Alexander quay lại!"},
	"d3_boss": {"day": 3, "title": "Xe nâng của Alexander", "kind": "mission", "mission": "forklift", "anchor": "yard_mid",
		"lair": "yard", "after": "seg_d3_boss", "after_at": "yard_pad", "side": [MANIFEST_SIDE], "tod": "night",
		"next": "d3_end", "objective": "Alexander lái xe nâng quay lại! Ra giữa bãi: cột hồng, bấm [E]"},
	"d3_end": {"day": 3, "title": "Tên dài nhất bến", "kind": "cine", "slot": "cine_d3", "at": "yard_pad", "lair": "yard",
		"tod": "night", "next": "d3_bed", "objective": "Xe nâng lật nhào..."},
	"d3_bed": {"day": 3, "title": "Về BE6 ngủ", "kind": "bed", "anchor": "be6_bed", "lair": "yard", "tod": "night",
		"next": "d3_call", "side": [MANIFEST_SIDE],
		"objective": "Có USB Za Mẫn Labs rồi. Về BE6 ngủ: cột hồng trước sảnh, bấm [E]",
		"texts": [["Anh Duy", "USB Za Mẫn Labs à? Để a decrypt qua đêm, cá là pass 123456. (Dịch: Để anh mở USB.)"]]},
	"d3_call": {"day": 3, "title": "Cuộc gọi 3 giờ sáng", "kind": "call", "days": 4, "tod": "night", "next": "d4_start",
		"objective": "Lại là số lạ..."},
	# ----- Day 4 "Cừu nhân bản" (B-D7) -----
	"d4_start": {"day": 4, "title": "Ngày 4", "kind": "day", "tod": "morning", "next": "d4_morning"},
	"d4_morning": {"day": 4, "title": "Sáng Ngày 4", "kind": "cine", "slot": "cine_day_start", "at": "be6_door",
		"tod": "morning", "next": "d4_free", "objective": "Ngày mới... còn 4 ngày",
		"texts": [["Linh", "Tao là Linh, bạn Phúc. Trưa ra căn tin nhé."]]},
	# the daytime slot (Wave 9, spec 5.2): one class or one hangout, or sleep until noon
	"d4_free": {"day": 4, "title": "Buổi sáng tự do", "kind": "free", "tod": "morning", "after_tod": "noon", "anchor": "be6_bed",
		"next": "d4_canteen", "tonight": "Căn tin", "tonight_note": "Linh hẹn ở căn tin",
		"objective": "Buổi sáng tự do. Trưa nay: Linh hẹn ở căn tin"},
	"d4_canteen": {"day": 4, "title": "Nằm vùng căn tin", "kind": "mission", "mission": "canteen", "anchor": "canteen",
		"intro": "cine_d4_intro", "tod": "noon", "next": "d4_stare",
		"objective": "Linh đợi ở căn tin: cột hồng trước căn tin, bấm [E]"},
	"d4_stare": {"day": 4, "title": "Giờ đóng cửa", "kind": "cine", "slot": "cine_d4_stare", "at": "", "tod": "sunset",
		"next": "d4_brawl", "objective": "Căn tin im phăng phắc..."},
	"d4_brawl": {"day": 4, "title": "Bầy cừu", "kind": "fight", "fight": "d4", "anchor": "canteen", "auto": true,
		"after": "seg_d4_brawl", "tod": "sunset", "next": "d4_escape",
		"objective": "Bầy nhân bản xông tới! Hạ chúng, đừng để Dolly thoát"},
	"d4_escape": {"day": 4, "title": "Thoát khỏi tòa nhà", "kind": "horror", "anchor": "lobby", "replay": "seg_d4_escape",
		"scene": HORROR_SCENE, "tod": "night", "next": "d4_end",
		"objective": "Dolly chạy vào tòa nhà! Theo vào: cột hồng trước sảnh, bấm [E]"},
	"d4_end": {"day": 4, "title": "Dolly khai", "kind": "cine", "slot": "cine_d4", "at": "", "tod": "night", "next": "d4_bed",
		"objective": "Dolly bị dồn vào góc..."},
	"d4_bed": {"day": 4, "title": "Về BE6 ngủ", "kind": "bed", "anchor": "be6_bed", "tod": "night", "next": "d4_call",
		"objective": "Có lịch thi hộ và địa chỉ server rồi. Về BE6 ngủ: cột hồng trước sảnh, bấm [E]",
		"texts": [["Linh", "Mai tính tiếp vụ server. Ngủ ngon nha {name}, đừng đếm cừu."]]},
	"d4_call": {"day": 4, "title": "Cuộc gọi 3 giờ sáng", "kind": "call", "days": 3, "tod": "night", "next": "d5_start",
		"objective": "Lại là số lạ..."},
	"d5_start": {"day": 5, "title": "Ngày 5", "kind": "day", "tod": "morning", "next": "d5_morning"},
	"d5_morning": {"day": 5, "title": "Sáng Ngày 5", "kind": "cine", "slot": "cine_day_start", "at": "be6_door",
		"tod": "morning", "next": "d5_free", "objective": "Ngày mới... còn 3 ngày",
		"texts": [["Mr.T", "Lịch thi hộ có rồi. Hôm nay mình tính tiếp."],
			["Anh Duy", "USB decrypt xong r e, có IP server dưới hầm The Beverly. Tối a đợi ở lobby. (Dịch: Tối nay vào hầm server.)"]]},
	# ----- Day 5 "Hầm server" (C-D8), night in the server basement (its own scene, StoryBasement) -----
	# the daytime slot (Wave 9, spec 5.2): one class or one hangout, or sleep until the evening
	"d5_free": {"day": 5, "title": "Ban ngày tự do", "kind": "free", "tod": "morning", "after_tod": "sunset", "anchor": "be6_bed",
		"next": "d5_stealth", "tonight": "Hầm server", "tonight_note": "anh Duy đợi ở sảnh BE6, lối xuống hầm",
		"objective": "Ban ngày tự do. Tối nay: hầm server, anh Duy đợi ở sảnh BE6"},
	"d5_stealth": {"day": 5, "title": "Hầm server", "kind": "lair", "lair": "basement", "task": "stealth",
		"anchor": "duy_corner", "intro": "cine_d5_intro", "tod": "night", "next": "d5_monitors",
		"objective": "Anh Duy đợi ở góc sảnh BE6, lối xuống hầm ngay đó: cột hồng, bấm [E]",
		"objective_in": "Lẻn qua hầm tới phòng máy chủ, đừng để bảo vệ thấy"},
	"d5_monitors": {"day": 5, "title": "Năm mươi màn hình", "kind": "cine", "slot": "cine_d5_monitors", "at": "",
		"lair": "basement", "anchor": "duy_corner", "tod": "night", "next": "d5_gunfight",
		"objective": "Xuống hầm server: cột hồng ở góc sảnh BE6, bấm [E]"},
	"d5_gunfight": {"day": 5, "title": "Đấu súng dưới hầm", "kind": "lair", "lair": "basement", "task": "gunfight",
		"anchor": "duy_corner", "replay": "seg_d5_gunfight", "tod": "night", "next": "d5_hack",
		"objective": "Bảo vệ ập vào hầm! Giữ [Ctrl] núp sau tủ máy, bắn tủ rack dán nhãn đỏ cho đổ đè tụi nó"},
	"d5_hack": {"day": 5, "title": "Xóa Lọ Thần 9.0", "kind": "lair", "lair": "basement", "task": "hack",
		"anchor": "duy_corner", "replay": "seg_d5_hack", "tod": "night", "next": "d5_choice",
		"objective": "Gõ lệnh xóa Lọ Thần 9.0 trước khi khí chữa cháy xả, bảo vệ xông vào thì đánh trả"},
	"d5_choice": {"day": 5, "title": "Lời mời của Za Mẫn", "kind": "cine", "slot": "cine_d5_choice", "at": "",
		"lair": "basement", "anchor": "duy_corner", "choice": "zaman_offer", "tod": "night", "next": "d5_choice_tail",
		"objective": "Phòng server bốc cháy..."},
	"d5_choice_tail": {"day": 5, "title": "Lựa chọn 2", "kind": "cine", "slot": "cine_d5_choice_refuse", "at": "",
		"lair": "basement", "anchor": "duy_corner",
		"slot_by_choice": {"id": "zaman_offer", "accept": "cine_d5_choice_accept", "refuse": "cine_d5_choice_refuse"},
		"next_by_choice": {"id": "zaman_offer", "accept": "d5_end_c"}, "tod": "night", "next": "d5_duel",
		"objective": "Za Mẫn chờ câu trả lời..."},
	"d5_end_c": {"day": 5, "title": "Kẻ phản diện mới", "kind": "cine", "slot": "end_c", "at": "", "ending": "C",
		"tod": "night", "next": "", "objective": "Lọ Thần 10.0 ra mắt..."},
	"d5_duel": {"day": 5, "title": "Katana mua trên mạng", "kind": "lair", "lair": "basement", "task": "duel",
		"anchor": "duy_corner", "after": "seg_d5_boss", "evidence": "E6", "tod": "night", "next": "d5_end",
		"objective": "Za Mẫn rút katana! Đấu gậy với hắn, coi chừng sàn ướt"},
	"d5_end": {"day": 5, "title": "Dòng tiền", "kind": "cine", "slot": "cine_d5", "at": "", "lair": "basement",
		"anchor": "duy_corner", "tod": "night", "next": "d5_bed", "objective": "Log giao dịch chép xong rồi..."},
	"d5_bed": {"day": 5, "title": "Về BE6 ngủ", "kind": "bed", "anchor": "be6_bed", "tod": "night", "next": "d5_call",
		"objective": "Lọ Thần 9.0 sập rồi. Về BE6 ngủ: cột hồng trước sảnh, bấm [E]",
		"texts": [["Anh Duy", "Log giao dịch chỉ về Trà Sữa Lọ. A trace tiếp, e ngủ đi. (Dịch: Mai đi uống Trà Sữa Lọ, tiền ai nấy trả.)"]]},
	"d5_call": {"day": 5, "title": "Cuộc gọi 3 giờ sáng", "kind": "call", "days": 2, "tod": "night", "next": "d6_start",
		"objective": "Lại là số lạ..."},
	"d6_start": {"day": 6, "title": "Ngày 6", "kind": "day", "tod": "morning", "next": "d6_morning"},
	"d6_morning": {"day": 6, "title": "Sáng Ngày 6", "kind": "cine", "slot": "cine_day_start", "at": "be6_door",
		"tod": "morning", "next": "d6_free", "objective": "Ngày mới... còn 2 ngày",
		"texts": [["Phúc", "Tao kiếm được bộ đồ shipper Trà Sữa Lọ rồi, chờ tao nha."]]},
	# --- Day 6 (w4-day6) ---
	# Day 6 "Trà Sữa Lọ" (plan 2026-11-01-w4-day6.md): at night in the shop by the Rạch Hầm bridge, its own scene
	# (StoryCanal: the shop, the back room, the pier and the canal course). The shift behind the counter (shop), the back
	# room and the ledger (backroom, E7), the mirror and "Còn cái nịt" (caught), the speedboat chase (boat), choice 3 on the
	# bank (bribe: take / refuse), then back in free roam the AI clip #2 (ai_reveal), the bed and the last 3 a.m. call.
	# the daytime slot (Wave 9, spec 5.2): one class or one hangout, or sleep until the evening
	"d6_free": {"day": 6, "title": "Ban ngày tự do", "kind": "free", "tod": "morning", "after_tod": "sunset", "anchor": "be6_bed",
		"next": "d6_shop", "tonight": "Trà Sữa Lọ", "tonight_note": "Phúc đợi trước quán Trà Sữa Lọ",
		"objective": "Ban ngày tự do. Tối nay: Trà Sữa Lọ"},
	"d6_shop": {"day": 6, "title": "Shipper Trà Sữa Lọ", "kind": "lair", "lair": "canal", "task": "shop", "anchor": "lo_shop",
		"intro": "cine_d6_intro", "tod": "night", "next": "d6_backroom",
		"objective": "Phúc đợi trước quán Trà Sữa Lọ cạnh cầu Rạch Hầm: cột hồng, bấm [E]",
		"objective_in": "Đứng quầy pha đúng đơn cho khách để Thị Lọ tin mày"},
	"d6_backroom": {"day": 6, "title": "Phòng sau", "kind": "lair", "lair": "canal", "task": "backroom", "anchor": "lo_shop",
		"replay": "seg_d6_infiltrate", "evidence": "E7", "tod": "night", "next": "d6_caught",
		"objective": "Cửa sau mở rồi. Lẻn vào phòng sau, lấy sổ cái trong két"},
	"d6_caught": {"day": 6, "title": "Còn cái nịt", "kind": "cine", "slot": "cine_d6_caught", "at": "", "lair": "canal",
		"anchor": "lo_shop", "tod": "night", "next": "d6_boat", "objective": "Ai đang ngồi trước gương vậy..."},
	"d6_boat": {"day": 6, "title": "Rượt cano kênh Rạch Hầm", "kind": "lair", "lair": "canal", "task": "boat",
		"anchor": "lo_shop", "after": "seg_d6_chase", "tod": "night", "next": "d6_choice",
		"objective": "Thị Lọ ôm tiền chạy cano! Đuổi theo, húc cano của bả vào bờ"},
	"d6_choice": {"day": 6, "title": "Vali tiền", "kind": "cine", "slot": "cine_d6_choice", "at": "", "lair": "canal",
		"anchor": "lo_shop", "choice": "bribe", "tod": "night", "next": "d6_choice_tail", "objective": "Thị Lọ mở vali tiền..."},
	"d6_choice_tail": {"day": 6, "title": "Lựa chọn 3", "kind": "cine", "slot": "cine_d6_choice_refuse", "at": "",
		"lair": "canal", "anchor": "lo_shop",
		"slot_by_choice": {"id": "bribe", "take": "cine_d6_choice_take", "refuse": "cine_d6_choice_refuse"},
		"tod": "night", "next": "d6_reveal", "objective": "Thị Lọ chờ câu trả lời..."},
	"d6_reveal": {"day": 6, "title": "Lọ Academy", "kind": "video", "slot": "ai_reveal", "at": "", "tod": "night",
		"next": "d6_bed", "objective": "Bảng quảng cáo bên kênh bật sáng..."},
	"d6_bed": {"day": 6, "title": "Về BE6 ngủ", "kind": "bed", "anchor": "be6_bed", "tod": "night", "next": "d6_call",
		"objective": "Có sổ cái rồi. Về BE6 ngủ: cột hồng trước sảnh, bấm [E]",
		"texts": [["Anh Duy", "Sổ cái khớp log giao dịch, tiền chảy về Lọ Academy. (Dịch: Mai lên Lọ Academy đòi lại học phí.)"],
			["Linh", "Mai thi rồi đó {name}. Ngủ đi, cứu thế giới xong vẫn phải làm bài nha."]]},
	"d6_call": {"day": 6, "title": "Cuộc gọi 3 giờ sáng", "kind": "call", "days": 1, "tod": "night", "next": "d7_start",
		"objective": "Số lạ gọi lần cuối..."},
	# --- Day 7 (w4-day7) ---
	# Day 7 "Học thật, đậu thật" (Phase D, plan 2026-11-01-w4-day7.md): dawn; the Lọ Academy tower is its own scene
	# (StoryTower, "lair": "tower"): every tower beat is a marker at duy_corner in free roam that launches the scene, which
	# runs the floors, the boss phases and the typing one after another. The 08:00 countdown (Day7Clock) runs while a tower
	# mission runs. The last beat hands over to the endings (d7_ending, the w4-endings stream).
	"d7_start": {"day": 7, "title": "Ngày 7", "kind": "day", "tod": "dawn", "next": "d7_morning"},
	"d7_morning": {"day": 7, "title": "Sáng Ngày 7", "kind": "cine", "slot": "cine_day_start", "at": "be6_door",
		"tod": "dawn", "next": "d7_parking", "objective": "Ngày cuối... còn 1 ngày. 08:00 kỳ thi mở",
		"texts": [["Anh Duy", "Lọ Academy push tool lên hệ thống thi lúc 08:00. A đợi ở góc sảnh BE6. (Dịch: Tới 8 giờ là toang, qua gặp anh liền.)"]]},
	"d7_parking": {"day": 7, "title": "Hầm xe Lọ Academy", "kind": "lair", "lair": "tower", "task": "parking",
		"anchor": "duy_corner", "intro": "cine_d7_intro", "tod": "dawn", "next": "d7_warehouse",
		"objective": "Anh Duy đợi ở góc sảnh BE6, tới Lọ Academy trước 08:00: cột hồng, bấm [E]",
		"objective_in": "Hầm B3: đá văng hết Bầy Sói rồi lên tầng"},
	"d7_warehouse": {"day": 7, "title": "Tầng kho", "kind": "lair", "lair": "tower", "task": "warehouse",
		"anchor": "duy_corner", "tod": "dawn", "next": "d7_servers",
		"objective": "Alexander chặn tầng kho bằng xe nâng! Lên xe nâng [F], húc hông hắn"},
	"d7_servers": {"day": 7, "title": "Tầng server", "kind": "lair", "lair": "tower", "task": "servers",
		"anchor": "duy_corner", "tod": "dawn", "next": "d7_mannequins",
		"objective": "Za Mẫn quay lại với katana mới. Đấu gậy với hắn"},
	"d7_mannequins": {"day": 7, "title": "Tầng ma-nơ-canh", "kind": "lair", "lair": "tower", "task": "mannequins",
		"anchor": "duy_corner", "tod": "dawn", "next": "d7_lasers",
		"objective": "Lẻn qua phòng trưng bày tới thang máy cuối phòng, đừng để bảo vệ thấy"},
	"d7_lasers": {"day": 7, "title": "Hành lang laser", "kind": "lair", "lair": "tower", "task": "lasers",
		"anchor": "duy_corner", "replay": "seg_d7_floors", "tod": "dawn", "next": "d7_boss1",
		"objective": "Qua hành lang laser vào phòng bình cổ. Chạm tia là báo động"},
	"d7_boss1": {"day": 7, "title": "Phòng bình cổ", "kind": "lair", "lair": "tower", "task": "boss_guns",
		"anchor": "duy_corner", "replay": "seg_d7_phase1", "tod": "dawn", "next": "d7_monologue",
		"objective": "Lùm Văn Lọ! Núp sau bệ bình cổ mà bắn, bình vỡ thì đổi chỗ núp"},
	"d7_monologue": {"day": 7, "title": "Mọi thứ đều nằm trong kế hoạch", "kind": "cine", "slot": "cine_d7_monologue",
		"at": "", "lair": "tower", "anchor": "duy_corner", "tod": "dawn", "next": "d7_boss2",
		"objective": "Lùm Văn Lọ còn chiêu cuối..."},
	"d7_boss2": {"day": 7, "title": "Mất điện", "kind": "lair", "lair": "tower", "task": "boss_dark",
		"anchor": "duy_corner", "tod": "dawn", "next": "d7_boss3", "after": "seg_d7_phase2",
		"objective": "Mất điện! Bật đèn pin [F] soi thẳng vào hắn, bật 2 cầu dao [E] cho có điện lại"},
	"d7_boss3": {"day": 7, "title": "Sân thượng", "kind": "lair", "lair": "tower", "task": "boss_saber",
		"anchor": "duy_corner", "tod": "dawn", "next": "d7_typing", "after": "seg_d7_finisher",
		"objective": "Sân thượng, mưa, trực thăng rọi đèn: đấu kiếm với Lùm Văn Lọ"},
	"d7_typing": {"day": 7, "title": "Học thật, đậu thật", "kind": "lair", "lair": "tower", "task": "typing",
		"anchor": "duy_corner", "tod": "dawn", "next": "d7_ending",
		"objective": "Gõ lệnh chặn tool trước 08:00 trong lúc Anh Duy deploy bản vá"},
	# --- Endings (w4-endings) ---
	# Day 7 hands over with "next": "d7_ending". "ending": "auto": StoryDirector.resolve_ending evaluates the save
	# (evaluate_ending), StoryRoam's StoryEndingRunner plays StoryEndings.slots(X) (slot = the first one when X is A),
	# then the end summary, then the save is finished and the main menu opens.
	"d7_ending": {"day": 7, "title": "Phiên kỷ luật", "kind": "cine", "slot": "end_a", "at": "", "ending": "auto",
		"tod": "morning", "next": "", "objective": "08:00. Phiên kỷ luật bắt đầu..."},
}


## Beat by id: the table above, the synthetic free_day, or a locked placeholder "d<N>_locked" for N 1..7; {} for an
## unknown id.
static func beat(id: String) -> Dictionary:
	if BEATS.has(id):
		var b: Dictionary = (BEATS[id] as Dictionary).duplicate(true)
		b["id"] = id
		if bool(b.get("placeholder", false)):
			b["objective"] = placeholder_objective(int(b["day"]))
		return b
	if id == FREE_DAY:
		var f: Dictionary = FREE_DAY_BEAT.duplicate(true)
		f["id"] = id
		return f
	if id.length() == 9 and id.begins_with("d") and id.ends_with("_locked"):
		var n: int = int(id.substr(1, 1))
		if n >= 1 and n <= 7:
			return {"id": id, "day": n, "title": DAY_TITLES[n], "kind": "locked", "next": "",
				"objective": locked_objective(n)}
	return {}


static func locked_objective(n: int) -> String:
	return "Ngày %d: %s – %s" % [n, DAY_TITLES[clampi(n, 0, 7)], LOCKED_SUFFIX]


## B-D6: "Ngày N: <title> – sắp có trong bản cập nhật sau. Về BE6 ngủ để sang ngày tiếp."
static func placeholder_objective(n: int) -> String:
	return "%s. %s" % [locked_objective(n), PLACEHOLDER_SUFFIX]


## The beat an old save's step resumes at (A2 saves at dN_locked of a day that is now playable); `id` otherwise.
static func migrate(id: String) -> String:
	return String(MIGRATE.get(id, id))


static func first_beat() -> String:
	return FIRST


## The free beat (daytime slot) of day n, "" for Day 0 and Day 7 (spec 5.2).
static func free_beat_of(n: int) -> String:
	var id: String = "d%d_free" % n
	return id if BEATS.has(id) else ""


static func is_free(id: String) -> bool:
	return String(beat(id).get("kind", "")) == "free"


## Every beat id the registry knows (the table + placeholders 1-7).
static func all_ids() -> PackedStringArray:
	var out := PackedStringArray(BEATS.keys())
	for n: int in range(1, 8):
		out.append("d%d_locked" % n)
	return out


## [sender, text] of day N's first text (the dN_morning beat), ["Phúc", ""] when the day has none yet.
static func day_start_text(n: int) -> Array:
	var b: Dictionary = beat("d%d_morning" % n)
	var t: Array = b.get("texts", [])
	return t[0] if not t.is_empty() else ["Phúc", ""]


## Phase C: the dedicated lair scene a beat runs in ("" for free roam beats and the FreeRoam yard).
static func lair_scene(b: Dictionary) -> String:
	return String(LAIR_SCENES.get(String(b.get("lair", "")), ""))


static func evidence_name(id: String) -> String:
	return String(EVIDENCE.get(id, "???"))
