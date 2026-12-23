# File: res://scripts/TypingCore.gd
# The rules of the Stage 6 typing engine (Màn 6 "Capstone 23:59"), shared by the stage and its Phase C story mode StoryHack
# (spec C-D8 beat 6: the error words become Lọ Thần's processes). A "bullet" is a Dictionary {"word", "lane", "y" (0 top ..
# 1 bottom), "dead"}; typing locks the lowest live bullet whose word starts with what was typed, a full word destroys it.
#   find_prefix(pool, prefix, alive)  the lowest live bullet (largest y) whose word starts with prefix (lower case), {} if none
#   mult(combo)                       damage multiplier: x1, x2 from combo 6, x3 from combo 12
#   damage(word, by_typing, m, short_perk)  word length x 6 x multiplier when typed (x 4, no multiplier, otherwise); a typed
#                                     word of SHORT_LEN letters or fewer x Perks typing_short_dmg (Đồ án 1, w9-allies) when
#                                     short_perk (Màn 6 only: StoryHack passes false, wave8 perks-on balance)
# Wave 11 (stages2, spec 8.6), used by Màn 6 only for now:
#   CARDS / deal_cards(n, taken, rng)   the upgrade cards ("Code review", "Pair programming", ...) and a random hand
#   fall_k(cards, lane, my_lane)        fall speed factor of a lane (Code review: the player's lane 20 % slower)
#   self_pops(cards, word, y)           Caffeine: a word of SHORT_LEN letters or fewer blows up at POP_Y
#   twins(pool, b, lanes, alive)        Pair programming: the live bullets with b's word in the paired lanes (not b)
#   TOKENS / is_token(word) / shape_k(word) / typable(word)   the symbol tokens of wave 3: double damage, and only
#                                       characters of the unshifted US row plus - : = >
class_name TypingCore
extends RefCounted


static func find_prefix(pool: Array, prefix: String, alive: Callable) -> Dictionary:
	var best: Dictionary = {}
	var best_y: float = -1.0
	for v: Variant in pool:
		var b: Dictionary = v
		if not bool(alive.call(b)):
			continue
		if str(b["word"]).to_lower().begins_with(prefix) and float(b["y"]) > best_y:
			best_y = float(b["y"])
			best = b
	return best


static func mult(combo: int) -> int:
	return 1 + mini(combo / 6, 2)


const SHORT_LEN: int = 4


static func damage(word: String, by_typing: bool, m: int, short_perk: bool = true) -> int:
	var d: int = word.length() * (6 if by_typing else 4) * (m if by_typing else 1)
	return roundi(d * Perks.mul("typing_short_dmg")) if short_perk and by_typing and word.length() <= SHORT_LEN else d


# ---------------------------------------------------------------------------
# Wave 11: cards and word shapes
# ---------------------------------------------------------------------------
const CARDS: Dictionary = {
	"review": {"name": "Code review", "desc": "làn của bạn rơi chậm 20 %"},
	"pair": {"name": "Pair programming", "desc": "hai làn kề dùng chung từ"},
	"caffeine": {"name": "Caffeine", "desc": "từ 4 ký tự trở xuống tự nổ"},
	"extension": {"name": "Deadline extension", "desc": "+5 giây"},
}
const REVIEW_K: float = 0.8
const POP_Y: float = 0.45
const EXTENSION_S: float = 5.0

const TOKENS: Array[String] = ["null->ptr", "i:=0", "git rebase -i", "x=>y", "rm -rf", "n=n-1", "k:=42", "--force",
	"npm ci", "a.b=1"]
const TOKEN_K: int = 2
## The unshifted US row and letters, a space, and the four symbols spec 8.6 allows. No [ or ]: Telex turns them into ơ, ư.
const TYPABLE: String = "abcdefghijklmnopqrstuvwxyz0123456789 `\\;',./-:=>"


## `n` different cards, none of `taken`.
static func deal_cards(n: int, taken: Array, rng: RandomNumberGenerator) -> Array[String]:
	var left: Array[String] = []
	for id: String in CARDS:
		if not (id in taken):
			left.append(id)
	var out: Array[String] = []
	while out.size() < n and not left.is_empty():
		var i: int = rng.randi() % left.size()
		out.append(left[i])
		left.remove_at(i)
	return out


static func fall_k(cards: Array, lane: int, my_lane: int) -> float:
	return REVIEW_K if "review" in cards and lane == my_lane else 1.0


static func self_pops(cards: Array, word: String, y: float) -> bool:
	return "caffeine" in cards and word.length() <= SHORT_LEN and y >= POP_Y


static func twins(pool: Array, b: Dictionary, lanes: Array, alive: Callable) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not (int(b.get("lane", -1)) in lanes):
		return out
	for v: Variant in pool:
		var o: Dictionary = v
		if not is_same(o, b) and int(o["lane"]) in lanes and str(o["word"]) == str(b["word"]) and bool(alive.call(o)):
			out.append(o)
	return out


## Which of [1] [2] [3] a key event means (0 to 2; -1 = none of them, or nothing new). Read by the key's place on the
## keyboard (top row or keypad), not by its letter. A Vietnamese input tool may swallow the press (VNI: [E] [1] = é) but
## not the release, so a release without a press counts as the press. `held`: the digits down now, kept by the caller.
static func digit_key(event: InputEventKey, held: Array[int]) -> int:
	var i: int = [KEY_1, KEY_2, KEY_3].find(event.physical_keycode)
	if i < 0:
		i = [KEY_KP_1, KEY_KP_2, KEY_KP_3].find(event.physical_keycode)
	if i < 0 or event.is_echo():
		return -1
	if event.is_pressed():
		if not held.has(i):
			held.append(i)
		return i
	if held.has(i):
		held.erase(i)
		return -1
	return i


static func is_token(word: String) -> bool:
	return word in TOKENS


static func shape_k(word: String) -> int:
	return TOKEN_K if is_token(word) else 1


static func typable(word: String) -> bool:
	for ch: String in word:
		if not TYPABLE.contains(ch):
			return false
	return true
