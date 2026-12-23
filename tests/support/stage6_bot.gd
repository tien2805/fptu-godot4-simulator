# File: res://tests/support/stage6_bot.gd
# The typing bot of Màn 6 (scripts/Stage6_CapstoneBoss.gd), used by tests/test_stage6_capstone.gd and
# tests/sim_stage6_capstone.gd.   each step:  bot.step(dt); stage._process(dt)
# The sloppy bot (spec 8.6): 45 words a minute (0.27 s a character, a symbol takes half as long again) with 5 % typos,
# always types the lowest word, uses a skill every 4 s and phones the sleeper, reads a conflict in 1.5 s and picks the
# right side 80 % of the time (a decoy is recognised 65 %), takes a random card after 1 to 3.5 s, remembers the
# council's word right 65 % of the time. clean = 70 words a minute and no mistakes (the scripted win).
extends RefCounted

const CHAR_S: float = 60.0 / (45.0 * 5.0)
const TYPO: float = 0.05
const GIT_READ_S: float = 1.5
const GIT_RIGHT: float = 0.8
const DECOY_RIGHT: float = 0.65
const MEM_RIGHT: float = 0.65
const SYMBOLS: String = "->:=./"

var st: Node
var clean: bool = false
var rng := RandomNumberGenerator.new()
var next_key: float = 0.0
var next_skill: float = 3.0
var git_seen: float = -1.0
var git_idx: int = -1
var card_at: float = -1.0
var mem_word: String = ""
var mem_say: String = ""
var phoned: int = 0
var t: float = 0.0


func _init(stage: Node, seed_v: int, clean_v: bool = false) -> void:
	st = stage
	clean = clean_v
	rng.seed = seed_v


func _ok(p: float) -> bool:
	return clean or rng.randf() < p


func key(keycode: int, unicode: int = 0) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	ev.keycode = keycode
	ev.unicode = unicode
	ev.pressed = true
	st.call("_unhandled_input", ev)


func type_char(ch: String) -> void:
	if ch == " ":
		key(KEY_SPACE, 32)
	elif ch >= "1" and ch <= "3":
		key(KEY_1 + int(ch) - 1, ch.unicode_at(0))     # a digit is also a card key: the stage must tell them apart
	else:
		key(KEY_A, ch.unicode_at(0))


func _char_time(ch: String) -> float:
	return (0.17 if clean else CHAR_S) * (1.5 if SYMBOLS.contains(ch) else 1.0)


func step(dt: float) -> void:
	t += dt
	var state: int = st.get("state")
	match state:
		2:
			_git()
		6:
			_memory()
		1, 3:
			_fight(state)


func _git() -> void:
	var idx: int = st.get("conflict_idx")
	if idx != git_idx:
		git_idx = idx
		git_seen = t
	if t - git_seen < GIT_READ_S:
		return
	var right: int = int(((st.get("conflicts") as Array)[idx] as Dictionary)["correct"])
	var pick: int = right
	if right == KEY_DOWN:
		if not _ok(DECOY_RIGHT):
			pick = KEY_LEFT
	elif not _ok(GIT_RIGHT):
		pick = KEY_RIGHT if right == KEY_LEFT else KEY_LEFT
	git_seen = t + 100.0
	key(pick)


func _memory() -> void:
	var word: String = String((st.get("mem") as Dictionary)["word"])
	if word != mem_word:
		mem_word = word
		mem_say = word if _ok(MEM_RIGHT) else word.left(-1) + "x"
	if bool(st.get("mem_shown")):
		next_key = t + 0.4
		return
	if t < next_key:
		return
	var typed: String = st.get("mem_typed")
	if typed.length() >= mem_say.length():
		key(KEY_ENTER)
		return
	var ch: String = mem_say[typed.length()]
	next_key = t + _char_time(ch)
	type_char(ch)


## The word being typed goes on with a digit: finish that first, it would not take a card.
func _digit_next() -> bool:
	var typed: String = st.get("typed")
	var locked: Dictionary = st.get("locked")
	return typed != "" and not locked.is_empty() and str(locked["word"]).substr(typed.length(), 1).is_valid_int()


func _fight(state: int) -> void:
	var hand: Array = st.get("hand")
	if hand.is_empty():
		card_at = -1.0
	elif card_at < 0.0:
		card_at = t + (0.5 if clean else rng.randf_range(1.0, 3.5))
	elif t >= card_at and not _digit_next():
		key(KEY_1 + rng.randi() % hand.size())
		return
	if float(st.get("card_pause")) > 0.0:
		return
	if bool(st.get("phone_active")):
		if t >= next_key:
			next_key = t + 0.125              # [Space] at 8 a second
			key(KEY_SPACE, 32)
		return
	var members: Array = st.get("members")
	if t >= next_skill:
		next_skill = t + 4.0
		if not bool(members[3]["awake"]) and float(st.get("phone_cd")) <= 0.0 and not bool(members[3]["down"]):
			st.call("_select_member", 3)
			phoned += 1
		key(KEY_ENTER)
		key(KEY_TAB)
		next_key = maxf(next_key, t + 0.3)
		return
	if t < next_key:
		return
	var typed: String = st.get("typed")
	var target: Dictionary = {}
	if state == 3:
		target = st.get("final_bullet")
		if target.is_empty() or bool(target.get("dead", false)):
			return                             # the next command is not on screen yet
	var locked: Dictionary = st.get("locked")
	if target.is_empty() and not locked.is_empty() and not bool(locked.get("dead", false)):
		target = locked
	if target.is_empty():
		var best_y: float = -1.0
		for b: Dictionary in st.get("bullets"):
			if not bool(b.get("dead", false)) and float(b["y"]) > best_y:
				best_y = float(b["y"])
				target = b
	if target.is_empty():
		next_key = t + CHAR_S
		return
	var word: String = str(target["word"]).to_lower()
	if not word.begins_with(typed):
		key(KEY_ESCAPE)
		next_key = t + CHAR_S
		return
	if typed.length() >= word.length():
		return
	var ch: String = word[typed.length()]
	next_key = t + _char_time(ch)
	if not _ok(1.0 - TYPO):
		ch = "q" if ch != "q" else "j"
	type_char(ch)
