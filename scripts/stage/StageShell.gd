# File: res://scripts/stage/StageShell.gd
# Wave 9 stream class (spec 2026-11-17-waves-8-9-master-design.md 8.0): the one shell every study stage calls instead of
# its own result modal. Static, no autoload identifiers (it compiles before the autoloads in a --script test): StageManager
# and StoryDirector are reached through /root.
#
# ===== API =====
#   StageShell.level() -> int           the class level being played, 1 to 5 (1 outside a class). It reads
#                                       StageManager.story_context["level"] when the context has "class" (stream week's
#                                       launch_class sets both); force_level (tests, shots) wins when > 0.
#   StageShell.class_id() -> String     the context's "class" ("" outside a class)
#   StageShell.easy() -> bool           Difficulty.easy (Chế độ Dễ)
#   StageShell.free_misses() -> int     Perks.add("class_free_miss") + story_context["free_misses"] (the run's "ĐÚNG GIỜ",
#                                       spec 8.2: stream dojo sets it before the class)
#   StageShell.late() -> bool           story_context["late"] (the run's "TRỄ 5 PHÚT": the class starts one life down)
#   StageShell.finish(stage_id, info) -> StoryRankCard
#       info: "won" (bool), "score" (int), "rank" ("S" | "A" | "B" | "C"; a fail sends "C"), "lines" ([[label, value,
#       next_rank_need], ...]: one per criterion, next_rank_need = what the next letter needs on that line, "" = nothing),
#       optional "title" (the card's sub title), "detail" (the record line), "caught" (a fail by being caught: "BỊ BẮT"),
#       "tip" (a fail's one-line tip), "host" (the stage node: the card is its child and goes with it), "next" (Callable:
#       the free mode's "MÀN TIẾP"), "retry" (Callable: replaces the scene reload), "headline" (replaces the
#       headline outside the story: Màn 1's "PRESENT!" / "ABSENT!").
#       Retry: info "retry" when given, else the host's shell_retry() when it has one (Màn 3: start_session() again in
#       place, no reload of the campus), else a reload of the stage scene.
#       It reports through StageManager.report_stage_result (result["shell"] = true: the old card of _apply_result_card is
#       skipped), then shows the story's rank card (StoryRankCard): the headline (StageManager.result_banner_title), the
#       letter, one line per criterion, what the next letter needs, the Cóc Vàng line, and in a class "Lên cấp N", the
#       reward ("MỞ NĂNG LỰC: Phản đòn chuẩn") and the grade / GPA lines. Three modes:
#         "class": story_context has "class": actions [Enter] / [R] / [V] (StoryDirector.class_card_actions(stage_id,
#                  result) replaces them when stream week provides it; StoryDirector.gpa_line() gives the GPA line);
#         "story": a story beat runs this stage (launch_stage_beat: context "stage" = stage_id, no "class"): the card is
#                  passive (no keys, no clock) and StoryDirector's own result layer has the buttons, as before;
#         "free":  the hub, the main menu or a campus hotspot: [Enter] MÀN TIẾP / VỀ CAMPUS, [R] CHƠI LẠI, [V] CHỌN MÀN.
#       Retry is instant from the card ([Enter] on a fail, [R] on a pass).
#   StageShell.impact(node, tier, opts := {}) -> Dictionary   the story's Impact recipe (light / heavy / finisher) on a
#                                       stage node (opts go to Impact.hit: "pos", "no_sound", ...)
#   StageShell.reward(class_id, level) -> Dictionary   {"kind": "perk" | "item", "id", "name"} of spec 7.2 ({} = none),
#                                       read from stream week's StoryClasses.reward_id / reward_name (the one reward table);
#                                       {} when that script is not there
#   StageShell.retry_in_place() -> bool  the stage of the last finish (or the current scene) starts again in place through
#                                       its shell_retry() (Màn 3: start_session()); the open card closes. false when the
#                                       stage cannot (the caller reloads the scene). Stream week's story retry keys call it.
#   StageShell.grade_points(rank) -> float   S 4.0, A 3.5, B 2.5, C 1.5 (the GPA points of spec 5.3; StoryWeek owns the
#                                       week's GPA, this is only the line on the card)
#   StageShell.last: Dictionary          the last finish (tests): the result plus "mode", "headline", "extra", "actions"
#   StageShell.last_card                 the last card
#   StageShell.class_lines_fn: Callable  optional (stream week): f(stage_id, result, info) -> Array[String] replaces the
#                                       class lines
# ===============
# The level is never raised here: StoryDirector.on_class_result (stream week) raises Progress "class.<id>", unlocks the
# reward and pays. The card only shows what that pass gives, from the level recorded before the report.
class_name StageShell
extends RefCounted

const MAX_LEVEL: int = 5
## class id -> the stage that plays it (spec 7.1)
const CLASS_STAGE: Dictionary = {"vovinam": 4, "lop_hoc": 3, "do_an": 6, "can_tin": 5, "coi_thi": 7}
const CLASS_NAME: Dictionary = {"vovinam": "Võ đường Vovinam", "lop_hoc": "Lớp học", "do_an": "Đồ án Capstone",
	"can_tin": "Ca phụ căn tin", "coi_thi": "Trợ giảng coi thi"}
## Spec 7.2 rewards: ONE table, stream week's StoryClasses (reward_id / reward_name), read by path so this branch runs
## without it (no reward line then).
const CLASSES_PATH: String = "res://scripts/story/StoryClasses.gd"
const POINTS: Dictionary = {"S": 4.0, "A": 3.5, "B": 2.5, "C": 1.5}

const T_LEVEL_UP: String = "Lên cấp %d"
const T_LEVEL_AGAIN: String = "Ôn lại cấp %d"
const T_PERK: String = "MỞ NĂNG LỰC: %s"
const T_ITEM: String = "NHẬN ĐỒ: %s"
const T_GRADE: String = "Điểm buổi học: %s (%s)"
const T_CLASS_FAIL: String = "Chưa qua cấp %d. Thử lại ngay, không mất buổi."
const T_NEXT: String = "Lên hạng %s: %s"
const T_TOP: String = "Hạng cao nhất của màn này"
const T_COINS: String = "+%d Cóc Vàng"
const T_LEVEL_TITLE: String = "%s · cấp %d/%d"
const A_CONTINUE: String = "TIẾP TỤC"
const A_NEXT: String = "MÀN TIẾP"
const A_ROAM: String = "VỀ CAMPUS"
const A_RETRY: String = "THỬ LẠI"
const A_REPLAY: String = "CHƠI LẠI"
const A_BACK: String = "VỀ"
const A_HUB: String = "CHỌN MÀN"
const LETTERS: Array[String] = ["S", "A", "B", "C"]

## > 0: the level every stage plays (tests, the screenshot tool), whatever the context.
static var force_level: int = 0
static var last: Dictionary = {}
static var last_card: StoryRankCard = null
static var class_lines_fn: Callable = Callable()
## The host of the last finish (retry_in_place).
static var last_host: WeakRef = null


static func _sm() -> Node:
	var ml: MainLoop = Engine.get_main_loop()
	return (ml as SceneTree).root.get_node_or_null("StageManager") if ml is SceneTree else null


static func _sd() -> Node:
	var ml: MainLoop = Engine.get_main_loop()
	return (ml as SceneTree).root.get_node_or_null("StoryDirector") if ml is SceneTree else null


static func context() -> Dictionary:
	var sm: Node = _sm()
	if sm == null:
		return {}
	var c: Variant = sm.get("story_context")
	return c if c is Dictionary else {}


static func class_id() -> String:
	return String(context().get("class", ""))


static func level() -> int:
	if force_level > 0:
		return clampi(force_level, 1, MAX_LEVEL)
	var c: Dictionary = context()
	if not c.has("class"):
		return 1
	return clampi(int(c.get("level", 1)), 1, MAX_LEVEL)


static func easy() -> bool:
	return Difficulty.easy


static func free_misses() -> int:
	return maxi(0, int(round(Perks.add("class_free_miss"))) + int(context().get("free_misses", 0)))


static func late() -> bool:
	return bool(context().get("late", false))


static func reward(cid: String, lvl: int) -> Dictionary:
	if cid == "" or lvl < 1 or lvl > MAX_LEVEL or not ResourceLoader.exists(CLASSES_PATH):
		return {}
	var scr: Script = load(CLASSES_PATH) as Script
	if scr == null or not _has_static(scr, "reward_id"):
		return {}
	var id: String = String(scr.call("reward_id", cid, lvl))
	var nm: String = String(scr.call("reward_name", cid, lvl)) if _has_static(scr, "reward_name") else ""
	if id == "" or nm == "":
		return {}
	return {"kind": "perk" if id.begins_with("perk.") else "item", "id": id, "name": nm}


static func _has_static(scr: Script, fn: String) -> bool:
	for m: Dictionary in scr.get_script_method_list():
		if String(m.get("name", "")) == fn:
			return true
	return false


static func grade_points(rank: String) -> float:
	return float(POINTS.get(rank, 0.0))


## "3,5": the decimal comma of the game's Vietnamese text.
static func num_vi(v: float) -> String:
	return ("%.1f" % v).replace(".", ",")


## "class" | "story" | "free" for a finish of `stage_id` now.
static func mode_for(stage_id: int) -> String:
	var c: Dictionary = context()
	if c.has("class"):
		return "class"
	if not c.is_empty() and int(c.get("stage", -1)) == stage_id:
		return "story"
	return "free"


## The story's Impact recipe for one of a stage's few hits (a strike, a spill, a boss hit, a booking).
static func impact(node: Node, tier: String, extra: Dictionary = {}) -> Dictionary:
	if node == null or not is_instance_valid(node) or not node.is_inside_tree():
		return {}
	var opts: Dictionary = extra.duplicate()
	if node is Node3D:
		opts["pos"] = opts.get("pos", (node as Node3D).global_position + Vector3.UP)
		if (node as Object).has_method("impact_react"):
			opts["target"] = node
	return Impact.hit(node, tier, opts)


## The criterion lines ("label: value") and the next-letter line of `info`.
static func _line_texts(info: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for l: Variant in info.get("lines", []):
		var a: Array = l
		if a.size() >= 2:
			out.append("%s: %s" % [String(a[0]), String(a[1])])
	return out


static func _next_text(info: Dictionary, won: bool) -> String:
	if not won:
		return String(info.get("tip", ""))
	var rank: String = String(info.get("rank", "C"))
	var i: int = LETTERS.find(rank)
	if i == 0:
		return T_TOP
	var needs: Array[String] = []
	for l: Variant in info.get("lines", []):
		var a: Array = l
		if a.size() >= 3 and String(a[2]) != "":
			needs.append(String(a[2]))
	if i < 0 or needs.is_empty():
		return ""
	return T_NEXT % [LETTERS[i - 1], ", ".join(needs)]


## The class lines of a finish: level up and the reward, the grade, the week's GPA (stream week), or the fail line.
static func class_lines(stage_id: int, result: Dictionary, info: Dictionary, prev_level: int) -> Array[String]:
	if class_lines_fn.is_valid():
		var got: Variant = class_lines_fn.call(stage_id, result, info)
		if got is Array:
			var arr: Array[String] = []
			for s: Variant in got:
				arr.append(String(s))
			return arr
	var out: Array[String] = []
	var lvl: int = int(result.get("level", 1))
	var won: bool = String(result.get("result", "")) == "win"
	if not won:
		var sdf: Node = _sd()   # integrator line (w9-week): the week's fail line follows the slot rules
		var fl: String = String(sdf.call("class_fail_line")) if sdf != null and sdf.has_method("class_fail_line") else ""
		out.append(fl if fl != "" else T_CLASS_FAIL % lvl)
		return out
	if lvl > prev_level:
		out.append(T_LEVEL_UP % lvl)
		var rw: Dictionary = reward(String(result.get("class", "")), lvl)
		if not rw.is_empty():
			out.append((T_PERK if String(rw["kind"]) == "perk" else T_ITEM) % String(rw["name"]))
	else:
		out.append(T_LEVEL_AGAIN % lvl)
	var rank: String = String(result.get("rank", "C"))
	out.append(T_GRADE % [rank, num_vi(grade_points(rank))])
	var sd: Node = _sd()
	if sd != null and sd.has_method("gpa_line"):
		var g: String = String(sd.call("gpa_line"))
		if g != "":
			out.append(g)
	return out


static func finish(stage_id: int, info: Dictionary) -> StoryRankCard:
	var won: bool = bool(info.get("won", false))
	var rank: String = String(info.get("rank", "C")) if won else "C"
	var mode: String = mode_for(stage_id)
	var cid: String = class_id()
	var lvl: int = level()
	var prev_level: int = Progress.level("class." + cid) if cid != "" else 0
	var result: Dictionary = {"result": "win" if won else "fail", "score": int(info.get("score", 0)), "rank": rank,
		"detail": String(info.get("detail", "")), "shell": true, "lines": info.get("lines", []), "level": lvl}
	if bool(info.get("caught", false)):
		result["caught"] = true
	if cid != "":
		result["class"] = cid
	var sm: Node = _sm()
	if sm != null:
		sm.call("report_stage_result", stage_id, result)
		if mode != "story" and sm.has_method("_hide_roam_return"):
			sm.call("_hide_roam_return")     # the card has its own VỀ CAMPUS
	var headline: String = String(sm.call("result_banner_title", result)) if sm != null else ("QUA MÔN!" if won else "TRƯỢT MÔN")
	if mode != "story" and String(info.get("headline", "")) != "":
		headline = String(info["headline"])
	var title: String = String(info.get("title", ""))
	if cid != "":
		title = T_LEVEL_TITLE % [String(CLASS_NAME.get(cid, cid)), lvl, MAX_LEVEL]
	var card: StoryRankCard = StoryRankCard.make_lines(rank if won else "", title, _line_texts(info), _next_text(info, won))
	card.headline = headline
	card.headline_col = Color("#FFD23F") if won else (Color("#8FF6FF") if bool(info.get("caught", false)) else Color("#FF5F7E"))
	var extra: Array[String] = []
	var paid: int = int(result.get("coins", 0)) + int(result.get("class_pay", 0))
	if paid > 0:
		extra.append(T_COINS % paid)
	if mode == "class":
		extra.append_array(class_lines(stage_id, result, info, prev_level))
	card.extra_texts = extra
	if mode == "story":
		card.passive = true
	else:
		card.actions = _actions(stage_id, mode, won, result, info)
	var host: Node = info.get("host", null)
	if host == null or not is_instance_valid(host) or not host.is_inside_tree():
		var ml: MainLoop = Engine.get_main_loop()
		if ml is SceneTree:
			var tree: SceneTree = ml
			host = tree.current_scene if tree.current_scene != null else tree.root
	if host != null:
		host.add_child(card)
	var labels: Array[String] = []
	for a: Dictionary in card.actions:
		labels.append("[%s] %s" % [String(a["key"]), String(a["label"])])
	last = result.duplicate()
	last["mode"] = mode
	last["headline"] = headline
	last["extra"] = extra
	last["actions"] = labels
	last["texts"] = card.texts()
	last_card = card
	last_host = weakref(host) if host != null else null
	return card


## The stage again in place, without a scene reload: the host of the last finish (else the current scene) when it has
## shell_retry(). Closes the open card. false when there is no such stage (the caller reloads the scene).
static func retry_in_place() -> bool:
	var host: Node = (last_host.get_ref() as Node) if last_host != null else null
	if host == null or not is_instance_valid(host) or not host.has_method("shell_retry"):
		var ml: MainLoop = Engine.get_main_loop()
		host = (ml as SceneTree).current_scene if ml is SceneTree else null
	if host == null or not is_instance_valid(host) or not host.has_method("shell_retry"):
		return false
	if is_instance_valid(last_card):
		if last_card.is_open:
			last_card.skip()
		else:
			last_card.queue_free()
	host.call("shell_retry")
	return true


## The card's actions: [{"key": "Enter" | "R" | "V", "label", "fn": Callable}].
static func _actions(stage_id: int, mode: String, won: bool, result: Dictionary, info: Dictionary) -> Array:
	var sd: Node = _sd()
	if mode == "class" and sd != null and sd.has_method("class_card_actions"):
		var got: Variant = sd.call("class_card_actions", stage_id, result)
		if got is Array and not (got as Array).is_empty():
			return got
	var host: Node = info.get("host", null)
	var retry_fn: Callable = info.get("retry", Callable())
	if not retry_fn.is_valid():
		if host != null and is_instance_valid(host) and host.has_method("shell_retry"):
			retry_fn = func() -> void: host.call("shell_retry")      # in place: no scene reload
		else:
			retry_fn = func() -> void: retry(host)
	var out: Array = []
	if mode == "class":
		var c: Dictionary = context()
		if won:
			out.append({"key": "Enter", "label": A_BACK, "fn": func() -> void: go_back(c.get("win_xf", null))})
			out.append({"key": "R", "label": A_REPLAY, "fn": retry_fn})
		else:
			out.append({"key": "Enter", "label": A_RETRY, "fn": retry_fn})
			out.append({"key": "V", "label": A_BACK, "fn": func() -> void: go_back(c.get("fail_xf", null))})
		return out
	var sm: Node = _sm()
	var from_roam: bool = sm != null and bool(sm.get("return_to_roam"))
	var next_fn: Callable = info.get("next", Callable())
	if won:
		if from_roam:
			out.append({"key": "Enter", "label": A_ROAM, "fn": func() -> void: go_back(null)})
		elif next_fn.is_valid():
			out.append({"key": "Enter", "label": A_NEXT, "fn": next_fn})
		else:
			out.append({"key": "Enter", "label": A_HUB, "fn": open_hub})
		out.append({"key": "R", "label": A_REPLAY, "fn": retry_fn})
	else:
		out.append({"key": "Enter", "label": A_RETRY, "fn": retry_fn})
		out.append({"key": "V", "label": A_ROAM if from_roam else A_HUB, "fn": (func() -> void: go_back(null)) if from_roam else open_hub})
	if not from_roam and (won and next_fn.is_valid()):
		out.append({"key": "V", "label": A_HUB, "fn": open_hub})
	return out


## Instant retry: the stage scene again, same context.
static func retry(host: Node) -> void:
	var ml: MainLoop = Engine.get_main_loop()
	if not (ml is SceneTree):
		return
	var tree: SceneTree = ml
	if tree.current_scene != null:
		tree.reload_current_scene()
	elif host != null and is_instance_valid(host) and host.scene_file_path != "":
		var parent: Node = host.get_parent()
		var path: String = host.scene_file_path
		host.queue_free()
		var n: Node = (load(path) as PackedScene).instantiate()
		parent.add_child(n)


## Back to the open world (beside `xf` when it is a Transform3D, else the hotspot spot StageManager kept).
static func go_back(xf: Variant) -> void:
	var sm: Node = _sm()
	if sm == null:
		return
	if xf is Transform3D:
		sm.set("roam_spawn", xf)
	sm.call("go_to_roam")


static func open_hub() -> void:
	var sm: Node = _sm()
	if sm != null:
		sm.call("open_stage_select")
