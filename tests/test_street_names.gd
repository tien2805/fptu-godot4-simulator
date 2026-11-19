# File: res://tests/test_street_names.gd
# StreetNames (spec 18.3): the lists by kind, no duplicate, the named fixtures are in the lists, pick() is stable and
# wraps, an unknown kind is empty, and every name is plain text (no emoji, no decorative symbol, no ellipsis glyph).
# Run:  bash tools/gdtest.sh tests/test_street_names.gd
extends SceneTree

var fails: Array[String] = []


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)
		print("  FAIL: " + msg)


func _initialize() -> void:
	print("--- TEST StreetNames ---")
	_check(StreetNames.FOOD.size() == 10 and StreetNames.DRINKS.size() == 7 and StreetNames.SERVICES.size() == 9
		and StreetNames.SHOPS.size() == 10 and StreetNames.TRANSPORT.size() == 1 and StreetNames.STORY.size() == 2,
		"list sizes of spec 18.3 (10 food, 7 drinks, 9 services, 10 shops, 1 transport, 2 story)")
	var all: Array[String] = StreetNames.all_names()
	_check(all.size() == 39, "all_names() has 39 names (got %d)" % all.size())
	var seen: Dictionary = {}
	for n: String in all:
		_check(not seen.has(n), "duplicate name '%s'" % n)
		seen[n] = true
		_check(n.strip_edges() == n and n != "", "name '%s' has no stray spaces" % n)
		for i: int in n.length():
			var c: int = n.unicode_at(i)
			_check(c < 0x2000, "name '%s' has a symbol U+%04X" % [n, c])
	for fixed: String in [StreetNames.CAMPUS_SHOP, StreetNames.CAMPUS_CAFE, StreetNames.BUS]:
		_check(StreetNames.has_name(fixed), "fixture '%s' is in the lists" % fixed)
	_check(StreetNames.CAMPUS_SHOP == "Cóc Mart 24h" and StreetNames.BUS == "VèoBus" and StreetNames.CAMPUS_CAFE == "Phê Xỉu Coffee",
		"the spec's campus shop, bus and cafe names")
	for k: String in StreetNames.KINDS:
		_check(not StreetNames.of_kind(k).is_empty(), "kind '%s' has names" % k)
	_check(StreetNames.of_kind("casino").is_empty() and StreetNames.pick("casino", 3) == "", "an unknown kind is empty")
	_check(StreetNames.pick("food", 7) == StreetNames.pick("food", 7), "pick() is stable")
	_check(StreetNames.pick("food", 10) == StreetNames.FOOD[0] and StreetNames.pick("food", -1) == StreetNames.FOOD[9],
		"pick() wraps both ways")
	_check(not StreetNames.has_name("7-Eleven") and not StreetNames.has_name("VinBus"), "no real brand in the lists")
	if fails.is_empty():
		print("SUCCESS: STREET NAMES OK (%d names)" % all.size())
		quit(0)
	else:
		print("FAILED: %d problem(s)" % fails.size())
		quit(1)
