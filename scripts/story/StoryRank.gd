# File: res://scripts/story/StoryRank.gd
# Wave 3 ranks S / A / B / C (spec 2026-10-27 W-3, plan docs/superpowers/plans/2026-10-30-w3-shared.md T6): static data
# and scoring, plain text only (the letters "S", "A", "B", "C"; no emoji or star glyphs).
#
# ===== API =====
#   StoryRank.report(beat_id, stats, info := {}) -> String   "S" | "A" | "B" | "C", "" for an unranked beat
#   StoryRank.evaluate(beat_id, stats, info := {}) -> Dictionary   {"letter", "score" (0..100), "lines": [{"key",
#       "label", "value" (text), "k" (0..1), "weight"}]} ({} for an unranked beat): the results card reads it
#   StoryRank.best(beat_id) -> String     the best letter recorded (StoryDirector.ranks or the chapter unlock file)
#   StoryRank.better(a, b) -> bool        letter a beats b ("" loses to every letter)
#   StoryRank.MISSIONS                    thresholds per ranked beat id (22 beats of Days 1-6; Day 0 stages keep their own)
# ===============
# Stats (StoryMission.stats; T7 fills them): "time" (s on the mission clock, failed attempts included), "dmg" (HP lost),
# "fails" (retries), "ko" (takedowns where the mission counts them). info = the mission's done info (the optional
# objective reads it).
# Criteria per beat (each scored 0..1, then weighted): time [par S, par C] (s: at or under par S = 1, at or over par C = 0,
# linear between) weight 30; dmg [S, C] (HP) weight 25; fails [S, C] (default [0, 2]: one retry = half) weight 25; the
# optional objective and ko share weight 20 (10 each when both apply): ko [C, S] (at or above S = 1), opt {"key", "want"}
# (equal), {"key", "max"} (at most) or {"key", "min"} (at least). A criterion the beat does not list, or whose value is
# missing from the stats / info, does not apply: its weight goes to the others (the total is renormalised).
# Score = 100 * sum(w * k) / sum(w); S >= 85, A >= 65, B >= 45, else C.
# Thresholds: the stake-out, the foot chase, the canteen, the bike chase and the drift race calibrated by T10 (the
# sloppy-bot harnesses, table in the plan; the bike chase re-calibrated on wave3 after d2fix); the brawls, the corridor and
# the bridge set by w5-complete T5 from tests/sim_story_brawls.gd (plan 2026-11-03-w5-complete.md table); the escape ranks
# the catches only, by design (a Continue can split the run, so no time); Days 3 and 5 set on wave3 from sim_day3 / sim_day5 (the
# day plans' integration tables); Day 6 from sim_day6 (plan 2026-11-01-w4-day6.md T8; the boat's "dmg" is the hull lost).
class_name StoryRank
extends RefCounted

const LETTERS: Array[String] = ["S", "A", "B", "C"]
const S_AT: float = 85.0
const A_AT: float = 65.0
const B_AT: float = 45.0
const W_TIME: float = 30.0
const W_DMG: float = 25.0
const W_FAILS: float = 25.0
const W_EXTRA: float = 20.0
const FAILS_DEFAULT: Array = [0, 2]
## Card labels (Vietnamese, plain text).
const LABELS: Dictionary = {"time": "Thời gian", "dmg": "Máu mất", "fails": "Thử lại", "ko": "Hạ gục", "opt": "Mục tiêu phụ"}
const OPT_LABELS: Dictionary = {"seen": "Không bị để ý", "shortcut": "Đi đường tắt", "spotted": "Không bị phát hiện",
	"all": "Đập hết thùng", "wrong": "Không giao nhầm món", "leaks": "Không để lọt dữ liệu",
	"breach_clean": "Chặn đột kích không mất máu", "qte_clean": "Kết liễu ngay lần đầu", "domino": "Đổ tủ đè bảo vệ",
	"crane": "Dùng cần cẩu hạ địch", "noticed": "Không để bảo vệ nghi ngờ",
	"staggers": "Rọi đèn chói mắt Lọ"}   # Day 7 (w4-day7)
const T_YES: String = "Đạt"
const T_NEXT: String = "Lên hạng %s: %s"
const T_TOP: String = "Hạng cao nhất của nhiệm vụ này"
const T_NO: String = "Chưa"

## Per ranked beat: "time" [par S, par C] s, "dmg" [S, C] HP, "fails" [S, C], "ko" [C, S], "opt" {key, want | max | min}.
const MISSIONS: Dictionary = {
	# Day 1 (T10 calibration)
	"d1_stakeout": {"time": [30.0, 90.0], "opt": {"key": "seen", "max": 0}},
	"d1_chase": {"time": [55.0, 110.0], "opt": {"key": "shortcut", "want": true}},
	"d1_brawl": {"time": [55.0, 150.0], "dmg": [80.0, 350.0]},   # w5 sim: clean 49-63 s, 90-130 HP; Thường mean 80-93 s, 1.1 fails
	"d1_corridor": {"time": [35.0, 90.0]},   # w5 sim: the walk takes 30 s at the pace cap (MIN_S); dawdling costs
	# Day 2
	"d2_chase": {"time": [100.0, 150.0], "fails": [0.0, 1.5], "ko": [0, 10]},   # re-calibrated on wave3 after d2fix (fewer takedowns)
	"d2_drift": {"time": [70.0, 160.0], "ko": [2, 8]},
	"d2_bridge": {"time": [12.0, 40.0]},   # w5 sim: 10-12 s to the bank
	"d2_duel": {"time": [45.0, 150.0], "dmg": [100.0, 400.0]},   # w5 sim: clean 29-51 s, 40-180 HP; Thường mean 85 s, 1.0 fails
	# Day 3 (set on wave3 from the sim_day3 re-tune on the merged gun core; table in the day3 plan)
	"d3_sneak": {"time": [60.0, 180.0], "dmg": [0.0, 200.0], "opt": {"key": "spotted", "want": false}},
	"d3_gunfight": {"time": [150.0, 350.0], "dmg": [50.0, 400.0], "opt": {"key": "crane", "want": true}},
	"d3_crates": {"time": [30.0, 70.0], "dmg": [0.0, 120.0], "opt": {"key": "all", "want": true}},
	"d3_boss": {"time": [80.0, 200.0], "dmg": [80.0, 400.0], "opt": {"key": "crane", "want": true}},
	# Day 4
	"d4_canteen": {"time": [35.0, 150.0], "opt": {"key": "wrong", "max": 0}},
	"d4_brawl": {"time": [70.0, 200.0], "dmg": [130.0, 500.0]},   # w5 sim: clean 63-94 s, 120-170 HP; Thường mean 148 s, 2.3 fails
	"d4_escape": {"fails": [0.0, 4.0]},   # the catches only (no time across a Continue): 0 S, 1 A, 2 B, 3+ C
	# Day 5 (set on wave3 from the sim_day5 re-tune on the merged gun core; table in the day5 plan)
	"d5_stealth": {"time": [75.0, 180.0], "dmg": [0.0, 150.0], "opt": {"key": "spotted", "want": false}},
	"d5_gunfight": {"time": [120.0, 300.0], "dmg": [40.0, 300.0], "opt": {"key": "domino", "min": 1}},
	"d5_hack": {"time": [110.0, 200.0], "dmg": [0.0, 40.0], "opt": {"key": "breach_clean", "want": true}},
	"d5_duel": {"time": [35.0, 110.0], "dmg": [20.0, 200.0], "opt": {"key": "qte_clean", "want": true}},
	# Day 6 (set from sim_day6, T8 table in the day6 plan; "dmg" of the boat = the hull lost, failed attempts included)
	"d6_shop": {"time": [50.0, 170.0], "opt": {"key": "wrong", "max": 0}},
	"d6_backroom": {"time": [25.0, 90.0], "fails": [0.0, 4.0], "opt": {"key": "noticed", "want": false}},   # ~20 s a try
	"d6_boat": {"time": [66.0, 95.0], "dmg": [30.0, 160.0], "ko": [3, 8]},
	# Day 7 (w4-day7): the bosses, the server room and the typing set from sim_day7 (plan 2026-11-01-w4-day7.md T5 table:
	# par S near the sloppy bot's clean runs, par C past its mean with retries); the four floors stay provisional (no bot yet)
	"d7_parking": {"time": [50.0, 130.0], "fails": [0.0, 1.5], "ko": [0, 1]},   # sim: clean 38-72 s; ko only adds (a takedown = full)
	"d7_warehouse": {"time": [80.0, 210.0], "dmg": [150.0, 600.0]},   # sim (w5-day7 T5, a ram 0.2 of his bar): clean 67-121 s, ~120-240 HP lost; Thường mean 159 s
	"d7_servers": {"time": [30.0, 100.0], "dmg": [20.0, 200.0], "opt": {"key": "qte_clean", "want": true}},   # sim: clean 35-49 s
	"d7_mannequins": {"time": [30.0, 75.0], "dmg": [0.0, 150.0], "opt": {"key": "spotted", "want": false}},   # sim: 32-50 s (seen, then the fight)
	"d7_lasers": {"time": [18.0, 45.0], "fails": [0.0, 3.0]},   # sim: clean 16-20 s, a retry ~10-15 s
	"d7_boss1": {"time": [60.0, 200.0], "dmg": [40.0, 300.0]},   # sim: clean 55-88 s, ~130 HP lost; mean 110 s with retries
	"d7_boss2": {"time": [35.0, 100.0], "dmg": [0.0, 150.0], "opt": {"key": "staggers", "min": 2}},   # sim: clean 35-43 s; a lunge is 50 HP
	"d7_boss3": {"time": [45.0, 130.0], "dmg": [20.0, 200.0], "opt": {"key": "qte_clean", "want": true}},   # sim: clean 41-53 s
	"d7_typing": {"time": [45.0, 130.0], "opt": {"key": "leaks", "max": 0}},   # sim: clean 44-46 s, a retry ~45 s
}


static func is_ranked(beat_id: String) -> bool:
	return MISSIONS.has(beat_id)


## The letter for a finished beat ("" when the beat is not ranked).
static func report(beat_id: String, stats: Dictionary, info: Dictionary = {}) -> String:
	var ev: Dictionary = evaluate(beat_id, stats, info)
	return String(ev.get("letter", ""))


## The letter of a score 0..100.
static func letter_of(score: float) -> String:
	if score >= S_AT - 1e-4:
		return "S"
	if score >= A_AT - 1e-4:
		return "A"
	if score >= B_AT - 1e-4:
		return "B"
	return "C"


## The full evaluation (the results card's lines). {} for an unranked beat.
static func evaluate(beat_id: String, stats: Dictionary, info: Dictionary = {}) -> Dictionary:
	if not MISSIONS.has(beat_id):
		return {}
	var m: Dictionary = MISSIONS[beat_id]
	var lines: Array = []
	if m.has("time") and stats.has("time"):
		var t: float = float(stats["time"])
		lines.append({"key": "time", "label": LABELS["time"], "value": _clock(t), "k": _down(t, m["time"]), "weight": W_TIME})
	if m.has("dmg") and stats.has("dmg"):
		var d: float = float(stats["dmg"])
		lines.append({"key": "dmg", "label": LABELS["dmg"], "value": str(roundi(d)), "k": _down(d, m["dmg"]), "weight": W_DMG})
	var f: int = int(stats.get("fails", 0))
	lines.append({"key": "fails", "label": LABELS["fails"], "value": str(f), "k": _down(float(f), m.get("fails", FAILS_DEFAULT)), "weight": W_FAILS})
	var extra: Array = []
	if m.has("ko") and stats.has("ko"):
		var ko: float = float(stats["ko"])
		var kr: Array = m["ko"]
		extra.append({"key": "ko", "label": LABELS["ko"], "value": str(roundi(ko)), "k": _up(ko, kr)})
	if m.has("opt"):
		var o: Dictionary = m["opt"]
		var key: String = String(o.get("key", ""))
		if info.has(key):
			var ok: bool = _opt_met(o, info[key])
			extra.append({"key": "opt", "label": String(OPT_LABELS.get(key, LABELS["opt"])), "value": T_YES if ok else T_NO, "k": 1.0 if ok else 0.0})
	for e: Dictionary in extra:
		e["weight"] = W_EXTRA / float(extra.size())
		lines.append(e)
	var wsum: float = 0.0
	var acc: float = 0.0
	for l: Dictionary in lines:
		wsum += float(l["weight"])
		acc += float(l["weight"]) * float(l["k"])
	var score: float = 100.0 * acc / wsum if wsum > 0.0 else 0.0
	if info.has("best_flow"): lines.append({"key": "flow", "label": "Chuỗi tốt nhất", "value": "x%d" % int(info["best_flow"]), "k": 1.0, "weight": 0.0})
	return {"letter": letter_of(score), "score": score, "lines": lines, "beat": beat_id}


## Wave 7 (stream hud): what the NEXT letter needs, as one plain line for the results card ("" for an unranked beat or an
## empty evaluation; T_TOP at S). With every other criterion unchanged, the value of the criterion with the most to gain
## that lifts the score to the next letter ("Lên hạng A: Thời gian dưới 2:47"); when one criterion is not enough, the two
## with the most to gain are named ("Lên hạng B: cải thiện Máu mất và Thời gian").
static func next_hint(ev: Dictionary) -> String:
	var beat_id: String = String(ev.get("beat", ""))
	var lines: Array = ev.get("lines", [])
	if not MISSIONS.has(beat_id) or lines.is_empty():
		return ""
	var i: int = LETTERS.find(String(ev.get("letter", "")))
	if i < 0:
		return ""
	if i == 0:
		return T_TOP
	var next: String = LETTERS[i - 1]
	var need: float = S_AT if next == "S" else (A_AT if next == "A" else B_AT)
	var wsum: float = 0.0
	var acc: float = 0.0
	var first: Dictionary = {}
	var second: Dictionary = {}
	for l: Dictionary in lines:
		var w: float = float(l["weight"])
		var k: float = float(l["k"])
		wsum += w
		acc += w * k
		var gain: float = w * (1.0 - k)
		if gain <= 1e-6:
			continue
		if first.is_empty() or gain > float(first["weight"]) * (1.0 - float(first["k"])):
			second = first
			first = l
		elif second.is_empty() or gain > float(second["weight"]) * (1.0 - float(second["k"])):
			second = l
	if first.is_empty():
		return ""
	var missing: float = need * wsum / 100.0 - acc          # weighted k still needed
	var fw: float = float(first["weight"])
	if fw * (1.0 - float(first["k"])) >= missing - 1e-6:
		return T_NEXT % [next, _goal_text(MISSIONS[beat_id], first, clampf(float(first["k"]) + missing / fw + 0.005, 0.0, 1.0))]
	var names: String = String(first["label"])
	if not second.is_empty():
		names += " và " + String(second["label"])
	return T_NEXT % [next, "cải thiện " + names]


## "Thời gian dưới 2:47": the value of criterion `line` that scores k (0..1) on beat data m.
static func _goal_text(m: Dictionary, line: Dictionary, k: float) -> String:
	var label: String = String(line["label"])
	match String(line["key"]):
		"time":
			var r: Array = m["time"]
			return "%s dưới %s" % [label, _clock(floorf(float(r[1]) - k * (float(r[1]) - float(r[0]))))]
		"dmg":
			var d: Array = m["dmg"]
			var v: int = int(floorf(float(d[1]) - k * (float(d[1]) - float(d[0]))))
			return "không mất máu" if v <= 0 else "%s dưới %d" % [label, v]
		"fails":
			var f: Array = m.get("fails", FAILS_DEFAULT)
			var n: int = int(floorf(float(f[1]) - k * (float(f[1]) - float(f[0]))))
			return "không phải thử lại" if n <= 0 else "%s tối đa %d lần" % [label, n]
		"ko":
			var ko: Array = m["ko"]
			return "%s từ %d" % [label, int(ceilf(float(ko[0]) + k * (float(ko[1]) - float(ko[0]))))]
	return "làm được \"%s\"" % label


## A value where less is better: [good, bad] -> 1 at or under good, 0 at or over bad.
static func _down(v: float, r: Variant) -> float:
	var a: Array = r
	var good: float = float(a[0])
	var bad: float = float(a[1])
	if bad <= good:
		return 1.0 if v <= good else 0.0
	return clampf((bad - v) / (bad - good), 0.0, 1.0)


## A value where more is better: [bad, good] -> 0 at or under bad, 1 at or over good.
static func _up(v: float, r: Array) -> float:
	var bad: float = float(r[0])
	var good: float = float(r[1])
	if good <= bad:
		return 1.0 if v >= good else 0.0
	return clampf((v - bad) / (good - bad), 0.0, 1.0)


static func _opt_met(o: Dictionary, v: Variant) -> bool:
	if o.has("want"):
		return v == o["want"]
	if o.has("max"):
		return float(v) <= float(o["max"]) + 1e-6
	if o.has("min"):
		return float(v) >= float(o["min"]) - 1e-6
	return bool(v)


## "1:05" (minutes:seconds).
static func _clock(t: float) -> String:
	var s: int = maxi(0, roundi(t))
	return "%d:%02d" % [s / 60, s % 60]


## true when letter a beats b ("" loses to every letter, equal letters do not beat each other).
static func better(a: String, b: String) -> bool:
	var ia: int = LETTERS.find(a)
	if ia < 0:
		return false
	var ib: int = LETTERS.find(b)
	return ib < 0 or ia < ib


## The best of two letters ("" when neither is a letter).
static func best_of(a: String, b: String) -> String:
	return a if better(a, b) or (LETTERS.has(a) and a == b) else (b if LETTERS.has(b) else "")


## The best letter recorded for a beat: StoryDirector.ranks (this save) or the chapter unlock file (every playthrough).
static func best(beat_id: String) -> String:
	var ml: MainLoop = Engine.get_main_loop()
	var tree: SceneTree = ml as SceneTree
	var sd: Node = tree.root.get_node_or_null("StoryDirector") if tree != null else null
	var r: String = ""
	if sd != null and "ranks" in sd:
		r = String((sd.get("ranks") as Dictionary).get(beat_id, ""))
	return best_of(r, StoryChapters.best_rank(beat_id))
