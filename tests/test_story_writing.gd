# File: res://tests/test_story_writing.gd
# The writing rules of Wave 11 stream story2 (spec 17.8), scanned from the sources:
#   A  action radio lines are at most 60 characters: StoryRadio.SCRIPTS, CastD7.RADIO, StoryVariants' swaps, LiftRide, and
#      every radio(...) / radio_as(...) call (and the constants it names) of every scripts/story/missions/*.gd
#   B  "cái nịt" is said twice in the whole story: Day 6's punchline and ending E's last line; no title or credits card
#      names it
#   C  the morning line: another one each day, none on Day 7; the choice prompts: one short question; Lọ's recording
#   D  the fail card: 2-3 lines per kind of fail, never the same one twice in a row
# Run:  godot --headless --path . --script tests/test_story_writing.gd
extends SceneTree

const CAP: int = 60
const MISSIONS: String = "res://scripts/story/missions/"
const TIMELINES: String = "res://scripts/cine/timelines/"
var fails: int = 0
var _str_re: RegEx = RegEx.create_from_string("\"((?:[^\"\\\\]|\\\\.)*)\"")


func _check(ok: bool, msg: String) -> void:
	if ok:
		print("  ok   ", msg)
	else:
		fails += 1
		print("  FAIL ", msg)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("--- STORY WRITING ---")
	_a_radio()
	_b_nit()
	_c_lines()
	_d_fail()
	print("--- STORY WRITING: %s ---" % ("SUCCESS" if fails == 0 else "FAIL (%d)" % fails))
	quit(0 if fails == 0 else 1)


## From `at` (an opening bracket) to its closing one, strings skipped.
static func _span(src: String, at: int) -> String:
	var depth: int = 0
	var i: int = at
	var in_str: bool = false
	while i < src.length():
		var ch: String = src[i]
		if in_str:
			if ch == "\\":
				i += 1
			elif ch == "\"":
				in_str = false
		elif ch == "\"":
			in_str = true
		elif ch in ["(", "[", "{"]:
			depth += 1
		elif ch in [")", "]", "}"]:
			depth -= 1
			if depth == 0:
				return src.substr(at, i - at + 1)
		i += 1
	return src.substr(at)


func _strings(src: String) -> Array[String]:
	var out: Array[String] = []
	for m: RegExMatch in _str_re.search_all(src):
		out.append(m.get_string(1).replace("\\\"", "\""))
	return out


## Every literal a mission file can put on the radio.
func _radio_strings(src: String) -> Array[String]:
	var out: Array[String] = []
	var call_re: RegEx = RegEx.create_from_string("(?<!func )\\b(radio|radio_as|_phuc|linh)\\(")
	var name_re: RegEx = RegEx.create_from_string("\\b[A-Z][A-Z0-9_]{2,}\\b")
	for line_m: RegExMatch in call_re.search_all(src):
		var args: String = _span(src, line_m.get_end() - 1)
		out.append_array(_strings(args))
		for nm: RegExMatch in name_re.search_all(args):
			var c: int = src.find("const %s" % nm.get_string())
			if c < 0:
				continue
			var eq: int = src.find("=", c)
			var br: int = src.find("[", eq)
			var eol: int = src.find("\n", eq)
			out.append_array(_strings(_span(src, br) if br >= 0 and br < eol else src.substr(eq, eol - eq)))
	return out


func _a_radio() -> void:
	print("A. radio")
	var bad: Array[String] = []
	var n: int = 0
	for table: Dictionary in [StoryRadio.SCRIPTS, CastD7.RADIO]:
		for id: String in table:
			for r: Array in table[id]:
				n += 1
				for s: String in [String(r[2]), String(r[3])]:
					if s.length() > CAP:
						bad.append("%s: %s (%d)" % [id, s, s.length()])
	for s2: String in StoryVariants.LINH_FOR_PHUC.values() + [StoryVariants.TRACKER_LINE[2], StoryVariants.TRACKER_LINE_EASY[2]]:
		if s2.length() > CAP:
			bad.append("variant: %s (%d)" % [s2, s2.length()])
	for fl: String in LiftRide.LINES:
		for r2: Array in LiftRide.LINES[fl]:
			if String(r2[2]).length() > CAP:
				bad.append("lift: " + String(r2[2]))
	var files: int = 0
	var lits: int = 0
	for f: String in DirAccess.get_files_at(MISSIONS):
		if not f.ends_with(".gd"):
			continue
		files += 1
		for s3: String in _radio_strings(FileAccess.get_file_as_string(MISSIONS + f)):
			lits += 1
			if s3.length() > CAP:
				bad.append("%s: %s (%d)" % [f, s3, s3.length()])
	_check(n >= 40 and files > 25 and lits > 80, "scanned %d scripted rows, %d mission files, %d radio strings" % [n, files, lits])
	_check(bad.is_empty(), "every radio line is at most %d characters\n        %s" % [CAP, "\n        ".join(PackedStringArray(bad))])


func _b_nit() -> void:
	print("B. cái nịt")
	var said: Array[String] = []
	# review M8: whole calls, cards too (a credits card spans lines, and its title gave the last line away)
	var call_re: RegEx = RegEx.create_from_string("\\t(sub|card)\\(")
	for f: String in DirAccess.get_files_at(TIMELINES):
		if f.ends_with(".gd"):
			var text: String = FileAccess.get_file_as_string(TIMELINES + f)
			for m: RegExMatch in call_re.search_all(text):
				var row: String = _span(text, m.get_end() - 1)
				if row.to_lower().contains("cái nịt"):
					said.append("%s %s%s" % [f, m.get_string(1), row])
	_check(said.size() == 2 and said[0].begins_with("cine_d6_caught.gd sub(") and said[1].begins_with("end_e.gd sub("),
		"twice, both spoken: Day 6 and ending E, on no card (%s)" % str(said))
	var src: String = FileAccess.get_file_as_string(TIMELINES + "end_e.gd")
	_check(src.rfind("\tsub(") == src.find("\tsub(20.6") and src.substr(src.rfind("\tsub("), 60).contains("Còn cái nịt!"), "and it is the last line of ending E")


func _c_lines() -> void:
	print("C. mornings, prompts, the recording")
	var c: Dictionary = (load(TIMELINES + "cine_day_start.gd") as GDScript).get_script_constant_map().get("MORNING", {})
	var seen: Dictionary = {}
	for d: int in range(1, 7):
		seen[String(c.get(d, ""))] = true
	_check(seen.size() == 6 and not seen.has("") and String(c.get(1)) == "Hôm nay chắc yên bình..." and not c.has(7), "six mornings, six lines, none on Day 7")
	_check(String(c.get(6, "")).length() < 12, "Day 6 is a sigh (%s)" % String(c.get(6, "")))
	var re: RegEx = RegEx.create_from_string("\"prompt\": \"([^\"]*)\"")
	for f: String in ["cine_d1_choice.gd", "cine_d5_choice.gd", "cine_d6_choice.gd"]:
		var m: RegExMatch = re.search(FileAccess.get_file_as_string(TIMELINES + f))
		var p: String = m.get_string(1) if m else ""
		_check(p.length() > 10 and p.length() <= 45 and p.ends_with("?") and p.contains(", hay "), "%s: %s" % [f, p])
	var typing: Array = (CastD7.RADIO["d7_typing"] as Array).filter(func(r: Array) -> bool: return r[1] == "van_lo")
	_check(typing.size() == 2 and typing[0][2] == "Đây là tin nhắn thu sẵn." and typing[1][2] == "Nếu em nghe được thì thầy đang nằm sàn.", "Lọ's recording during the typing")


func _d_fail() -> void:
	print("D. the fail card")
	var titles: Dictionary = {}
	var re: RegEx = RegEx.create_from_string("const (T_LO|T_TOANG|T_TITLE): String = \"([^\"]*)\"")
	for f: String in DirAccess.get_files_at(MISSIONS):
		if f.ends_with(".gd"):
			for m: RegExMatch in re.search_all(FileAccess.get_file_as_string(MISSIONS + f)):
				titles[m.get_string(2)] = f
	titles["TOANG!"] = "StoryMission"
	titles[Day7Clock.T_TITLE] = "Day7Clock"
	for t: String in titles:
		var rows: Array = StoryFail.QUIPS.get(t, [])
		_check(rows.size() >= 2 and rows.size() <= 3, "%s (%s): %d lines" % [t, titles[t], rows.size()])
	for t2: String in StoryFail.QUIPS:
		var last: String = ""
		var again: bool = false
		for i: int in 7:
			var q: String = StoryFail.next_quip(t2)
			again = again or q == last or q == "" or q.length() > CAP
			last = q
		_check(not again, "%s: another line each time" % t2)
	_check(StoryFail.next_quip("nope") == "", "no line for an unknown title")
