# File: res://tests/test_no_real_brands.gd
# The guard of spec 2026-11-17-waves-8-9-master-design.md section 18.4 (owner decision D5: real brands become funny
# fictional names, real place names stay):
#   A. every string literal in scripts/**/*.gd (comments are not checked: they are for developers);
#   B. the text values (text, placeholder_text, tooltip_text, title) of every scenes/**/*.tscn;
#   C. the display fields of the map data (POIs, areas, buildings; the raw OpenStreetMap "name" stays as data);
#   D. the file names under assets/textures/;
#   E. no emoji or decorative symbol in the text values of the scenes (the rule of test_w7_look._symbols, extended from
#      the Màn 4 / Màn 5 scenes to every scene, the stage scenes included);
#   F. every string literal of the texture generators that draw text: res://generate_*.py and the tools/**/*.py that use
#      Pillow's ImageDraw (Python comments and docstrings are not checked), reported as path:line.
# FORBIDDEN is the left column of spec 18.2, the usual chains and the bike makers of test_owner_bike.gd. Internal ids the
# player never sees may keep a real word (spec 18.1): ALLOWED_IDS are accepted only as a whole literal ("monster" is the
# inventory key, "indomie" the Màn 5 shop id, "SevenElevenStore" a node name of Stage5_Canteen.tscn, "Sting" and
# "Sting%d" the horror code's audio bus and players). Text is lower-cased with String.to_lower() before matching (PCRE
# caseless matching does not fold Vietnamese capitals such as Ò or Ở), so every pattern is written in lower case.
# CASE_FORBIDDEN is matched on the original text, case-sensitive: a capitalised name whose lower-case form is ordinary
# dev text (the Màn 5 shop id "sting", the cine notes "no sting", the CineMoves move id "grab"). "Apple Color Emoji"
# (GameFX's emoji font fallback) is a font name, allowed as a whole literal.
# Texture names: the image files only; a .import file is Godot's metadata (the integrator removes orphaned ones).
# The patterns are checked on themselves first (POSITIVE must all hit, NEGATIVE must all pass), so a typo in a pattern
# cannot make the guard silently pass.
# Run:  bash tools/gdtest.sh tests/test_no_real_brands.gd
extends SceneTree

const FORBIDDEN: Array[String] = [
	"7-?eleven", "seven ?eleven", "vin ?bus", "monster", "sting dâu", "indomie", "viettel", "vinaphone", "mobifone",
	"apple watch", "passio\\b", "win ?mart", "\\bvin ?mart\\b", "\\bgs ?25\\b", "bách h(?:óa|oá) xanh(?! lè)", "vincom",
	"highlands", "gong ?cha\\b", "long châu", "pharmacity", "decathlon", "napoli", "co\\.? ?op ?(?:food|mart|xtra)",
	"breadtalk", "king ?food", "mixui", "thegioinem", "hicar\\b", "jabil", "techcombank", "nam a bank", "\\bacb\\b",
	"honda", "yamaha", "suzuki", "\\bsirius\\b", "\\bjupiter\\b", "exciter", "vinfast",
	"circle ?k\\b", "family ?mart", "ministop", "starbucks", "phúc long", "trung nguyên", "katinat", "\\bkfc\\b", "lotteria",
	"jollibee", "mcdonald", "lotte ?mart", "\\baeon\\b", "coca[- ]?cola", "pepsi", "red ?bull", "bò húc",
	"trà xanh (?:0|không) độ", "phở 24", "thế giới di động", "điện máy xanh", "grab ?(?:bike|car|food)", "shopee", "lazada",
	"gojek", "võ trọng nghĩa", "vtn architects?", "milano", "castrol", "motul",
	"iphone", "samsung", "\\bzalo\\b", "facebook", "tik ?tok", "youtube", "\\bgoogle\\b", "\\bapple\\b", "\\bxiaomi\\b", "\\boppo\\b",
	"\\bmomo\\b", "vin ?wonders",
]
const CASE_FORBIDDEN: Array[String] = ["\\b(?:Sting|STING)\\b", "\\b(?:Grab|GRAB)\\b"]
const ALLOWED_IDS: Array[String] = ["monster", "indomie", "SevenElevenStore", "Sting", "Sting%d", "Apple Color Emoji"]
## File-name slugs (lower case, letters and digits only) that must not name a texture.
const FORBIDDEN_SLUGS: Array[String] = ["seveneleven", "7eleven", "vinbus", "bachhoaxanh", "highlands", "winmart", "gs25",
	"vincom", "monster", "indomie", "viettel", "passio", "circlek", "familymart", "ministop", "starbucks", "pepsi",
	"cocacola", "redbull", "honda", "yamaha", "milano"]
## Old texture files the fix round stopped loading; the integrator removes them with git rm at the merge (coordinator
## decision) and drops the entry here. The guard notes them instead of failing (no script, scene or tool loads them).
const PENDING_REMOVAL: Array[String] = []
const POSITIVE: Array[String] = ["7-Eleven", "7-ELEVEN FPTU CAMPUS", "VINBUS · D2", "Monster Energy", "MONSTER x2",
	"Sting dâu", "Mì trộn Indomie", "4G VIETTEL", "Apple Watch", "PASSIO COFFEE", "Passio", "WinMart+", "GS25", "Bách Hóa XANH",
	"TTTM Vincom", "Highlands Coffee", "Gong Cha", "Nhà thuốc Long Châu", "Pharmacity", "Decathlon", "Napoli Coffee",
	"Co.op Food S3.02", "BreadTalk", "King Food Mart", "Mixui", "Thegioinem.com", "Hicar Thủ Đức", "Jabil Vietnam",
	"Honda Wave", "Circle K", "BÒ HÚC", "Trà xanh 0 độ", "PHỞ 24", "GrabBike",
	"KTS VÕ TRỌNG NGHĨA", "VTN ARCHITECTS", "MILANO COFFEE", "THAY NHỚT CASTROL", "Nhớt Motul",
	"Mua lon Sting", "STING 330ML",
	"iPhone 15", "SAMSUNG Galaxy", "nhắn Zalo nha", "Facebook", "TikTok", "Tik Tok", "YouTube", "Google Maps", "đặt Grab về",
	"GRAB", "Apple", "Xiaomi", "OPPO Reno", "ví MoMo", "VinWonders", "VIN WONDERS"]
const NEGATIVE: Array[String] = ["Cóc Mart 24h", "CÓC MART 24H", "VèoBus", "VÈOBUS · D2 → VINHOMES", "Quái Thú",
	"Chích Dâu", "Mì trộn Inđômì", "4G VIỆT TÈO", "Việt Tèo Post", "đồng hồ Táo Cắn Dở", "Phê Xỉu Coffee", "ThuaMart+",
	"GS52", "Bách Hoá XANH LÈ", "TTTM VinMall", "VinMall Grand Park", "Lowlands Coffee", "Gong Trà", "Nhà thuốc Long Chầu",
	"Pharmacitea", "Decathlón", "Napoly Coffee", "Cô Óp Food S3.02", "BreadTám", "Vua Food Mart", "Mì Xui", "Thế Giới Nằm",
	"Vinhomes Grand Park", "The Beverly", "Trường Đại Học FPT", "HUTECH", "Masteri", "Sting", "Sting%d", "grab_item",
	"Trà xanh Âm Độ", "Wave 7", "Saigon Hi-tech Park", "Apple Color Emoji", "sting", "no sting, toang sting",
	"Stinger", "passion", "grab", "grab_hold", "pineapple", "opponent", "Googly"]

var fails: Array[String] = []
var _res: Array[RegEx] = []
var _cres: Array[RegEx] = []
var _lit_re := RegEx.new()
var _tscn_re := RegEx.new()


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)
		print("  FAIL: " + msg)


## The first forbidden pattern found in `t` ("" = clean).
func _brand(t: String) -> String:
	if ALLOWED_IDS.has(t):
		return ""
	for i: int in _cres.size():
		if _cres[i].search(t) != null:
			return CASE_FORBIDDEN[i]
	var low: String = t.to_lower()
	for i: int in _res.size():
		if _res[i].search(low) != null:
			return FORBIDDEN[i]
	return ""


## Emoji, dingbats, arrows-as-emoji, the open box, variation selectors and the ellipsis glyph (test_w7_look._symbols:
## plain arrows U+2190..2193 are the game's key names and stay allowed).
func _symbols(text: String) -> String:
	var bad: String = ""
	for i: int in range(text.length()):
		var c: int = text.unicode_at(i)
		if c >= 0x1F000 or (c >= 0x2600 and c <= 0x27BF) or (c >= 0x2B00 and c <= 0x2BFF) or (c >= 0x2300 and c <= 0x23FF) \
				or c == 0x2423 or c == 0xFE0F or c == 0x2026:
			bad += char(c)
	return bad


func _files(dir: String, ext: String, out: Array[String]) -> void:
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(ext):
			out.append(dir.path_join(f))
	for d: String in DirAccess.get_directories_at(dir):
		_files(dir.path_join(d), ext, out)


func _initialize() -> void:
	print("--- TEST no real brands (spec 18.4) ---")
	for p: String in FORBIDDEN:
		var re := RegEx.new()
		_check(re.compile("(?i)" + p) == OK, "pattern compiles: " + p)
		_res.append(re)
	for p: String in CASE_FORBIDDEN:
		var cre := RegEx.new()
		_check(cre.compile(p) == OK, "pattern compiles: " + p)
		_cres.append(cre)
	# comments first, so a quote inside a comment never opens a string; then triple-quoted, then plain strings
	_lit_re.compile("#[^\\n]*|\"\"\"[\\s\\S]*?\"\"\"|'''[\\s\\S]*?'''|\"(?:[^\"\\\\\\n]|\\\\.)*\"|'(?:[^'\\\\\\n]|\\\\.)*'")
	_tscn_re.compile("(?m)^(?:text|placeholder_text|tooltip_text|title)\\s*=\\s*\"((?:[^\"\\\\]|\\\\.)*)\"")
	# 0. the patterns on themselves
	for s: String in POSITIVE:
		_check(_brand(s) != "", "self-check: '%s' must be caught" % s)
	for s: String in NEGATIVE:
		_check(_brand(s) == "", "self-check: '%s' must pass (caught by '%s')" % [s, _brand(s)])
	_check(_brand("monster") == "" and _brand("indomie") == "" and _brand("Monster") != "" and _brand("SevenElevenStore x") != ""
		and _brand("Sting") == "" and _brand("Sting bus") != "",
		"only the exact id literals are allowed")
	# A. string literals in scripts
	var gds: Array[String] = []
	_files("res://scripts", ".gd", gds)
	var n_lit: int = 0
	for path: String in gds:
		var src: String = FileAccess.get_file_as_string(path)
		for m: RegExMatch in _lit_re.search_all(src):
			var tok: String = m.get_string()
			if tok.begins_with("#"):
				continue
			var q: int = 3 if (tok.begins_with("\"\"\"") or tok.begins_with("'''")) else 1
			var body: String = tok.substr(q, tok.length() - 2 * q)
			n_lit += 1
			var b: String = _brand(body)
			if b != "":
				var line: int = src.substr(0, m.get_start()).count("\n") + 1
				_check(false, "%s:%d string '%s' names a real brand (%s)" % [path, line, body.left(80), b])
	_check(gds.size() > 200 and n_lit > 10000, "scanned the scripts (%d files, %d literals)" % [gds.size(), n_lit])
	# B + E. scene text values
	var scenes: Array[String] = []
	_files("res://scenes", ".tscn", scenes)
	var n_txt: int = 0
	var n_stage: int = 0
	for path: String in scenes:
		var src2: String = FileAccess.get_file_as_string(path)
		if path.get_file().begins_with("Stage"):
			n_stage += 1
		for m2: RegExMatch in _tscn_re.search_all(src2):
			var val: String = m2.get_string(1)
			n_txt += 1
			var b2: String = _brand(val)
			if b2 != "":
				_check(false, "%s text '%s' names a real brand (%s)" % [path, val.left(80), b2])
			var sym: String = _symbols(val)
			if sym != "":
				_check(false, "%s text '%s' has emoji / symbol glyphs: %s" % [path, val.left(60).replace("\n", " "), sym])
	_check(n_stage >= 6 and n_txt > 50, "scanned the scenes (%d files, %d stage scenes, %d text values)" % [scenes.size(), n_stage, n_txt])
	# C. map display fields
	var md: MapData = MapData.load_default()
	_check(md != null, "mapdata.json loads")
	var n_disp: int = 0
	if md:
		for group: Array in [md.pois(), md.areas(), md.buildings()]:
			for e: Dictionary in group:
				# MapBuilder shows the raw OSM name when display is empty, so that name is checked instead
				var disp: String = String(e.get("display", ""))
				if disp == "":
					disp = String(e.get("name", ""))
				if disp == "":
					continue
				n_disp += 1
				var b3: String = _brand(disp)
				if b3 != "":
					_check(false, "map display '%s' (OSM '%s') names a real brand (%s)" % [disp, String(e.get("name", "")), b3])
		_check(n_disp > 100, "scanned the map displays (%d)" % n_disp)
	# D. texture file names
	var tex: PackedStringArray = DirAccess.get_files_at("res://assets/textures")
	var n_tex: int = 0
	for f: String in tex:
		if f.ends_with(".import"):
			continue
		n_tex += 1
		var low: String = f.to_lower()
		var slug: String = ""
		for i: int in low.length():
			var c: int = low.unicode_at(i)
			if (c >= 97 and c <= 122) or (c >= 48 and c <= 57):
				slug += char(c)
		for bad: String in FORBIDDEN_SLUGS:
			if slug.contains(bad):
				if PENDING_REMOVAL.has(f):
					print("  note: texture file '%s' (%s) waits for git rm at the merge" % [f, bad])
					continue
				_check(false, "texture file '%s' names a real brand (%s)" % [f, bad])
	_check(n_tex > 50, "scanned the texture folder (%d images)" % n_tex)
	# F. the texture generators' string literals (the text they draw on signs)
	var pys: Array[String] = []
	for f2: String in DirAccess.get_files_at("res://"):
		if f2.begins_with("generate_") and f2.ends_with(".py"):
			pys.append("res://" + f2)
	var tool_pys: Array[String] = []
	_files("res://tools", ".py", tool_pys)
	for tp: String in tool_pys:
		if FileAccess.get_file_as_string(tp).contains("ImageDraw"):
			pys.append(tp)
	var n_py_lit: int = 0
	for path: String in pys:
		var src3: String = FileAccess.get_file_as_string(path)
		for m3: RegExMatch in _lit_re.search_all(src3):
			var tok3: String = m3.get_string()
			if tok3.begins_with("#"):
				continue
			var q3: int = 3 if (tok3.begins_with("\"\"\"") or tok3.begins_with("'''")) else 1
			if q3 == 3:
				# a docstring (a triple-quoted string alone at the start of its line) is developer text, like a comment
				var line_start: int = src3.rfind("\n", m3.get_start() - 1) + 1
				if src3.substr(line_start, m3.get_start() - line_start).strip_edges() == "":
					continue
			var body3: String = tok3.substr(q3, tok3.length() - 2 * q3)
			n_py_lit += 1
			var b5: String = _brand(body3)
			if b5 != "":
				var line3: int = src3.substr(0, m3.get_start()).count("\n") + 1
				_check(false, "%s:%d string '%s' names a real brand (%s)" % [path, line3, body3.left(80), b5])
	_check(pys.size() >= 8 and n_py_lit > 500, "scanned the texture generators (%d files, %d literals)" % [pys.size(), n_py_lit])
	if fails.is_empty():
		print("SUCCESS: NO REAL BRANDS (%d scripts / %d literals, %d scene texts, %d map displays, %d texture images, %d generators / %d literals)" % [gds.size(), n_lit, n_txt, n_disp, n_tex, pys.size(), n_py_lit])
		quit(0)
	else:
		print("FAILED: %d problem(s)" % fails.size())
		quit(1)
