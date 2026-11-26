# File: res://tests/test_story_hearing.gd
# Headless test of "Phiên kỷ luật" (spec 17.5, plan 2026-11-17-w9-hearing.md T1), StoryHearing driven by manual steps:
#   - every evidence set (all 128 subsets of E1-E7), with and without the bribe, played by a bot that presents the right
#     piece: "ĐÃ BÁC BỎ N/7" is StoryHearing.expected(state) and each claim's outcome is plan(state);
#   - the first-n sets (0 to 7 pieces) with and without the bribe, played by four more bots: wrong then right, two wrong
#     pieces (Anh Duy presents), no input at all (the 10 s timeout: Anh Duy presents), and a held [Esc] skip: the count is
#     the same every time;
#   - StoryDirector.evaluate_ending(state) is the same before and after, and the state is never written;
#   - the timeout fires at TIMEOUT s; the bribe: Thị Lọ's photo, E7 struck out on its card, the line, the claim stands;
#   - a skip held inside Anh Duy's help or the photo still gives the count; keys 1-7 and the keypad present; a gamepad's
#     focus is on a usable card when a claim comes up;
#   - every text shown is plain (no emoji, no decorative symbol, no ellipsis glyph); the node frees itself and emits
#     finished once; the tree's pause state comes back.
# Run:  bash tools/gdtest.sh tests/test_story_hearing.gd
extends SceneTree

const DT: float = 0.1
const ALL7: Array[String] = ["E1", "E2", "E3", "E4", "E5", "E6", "E7"]
var fails: Array[String] = []
var frames: int = 0
var sd: Node
var runs: int = 0


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)
		print("  ✗ ", msg)


func _plain(s: String) -> bool:
	for i: int in s.length():
		var c: int = s.unicode_at(i)
		if c >= 0x2000 and not (c in [0x2013, 0x2014]):   # en / em dash only: no ellipsis glyph, no symbols, no emoji
			return false
	return true


func _state(ev: Array, bribe: bool) -> Dictionary:
	var e: Array[String] = []
	for x: Variant in ev:
		e.append(String(x))
	return {"evidence": e, "choices": {"phuc": "cover", "zaman_offer": "refuse", "bribe": "take" if bribe else "refuse"},
		"study_ranks": {}}


## Plays one hearing to its end with `bot` ("right" | "wrong_right" | "wrong2" | "idle" | "skip"). Returns the hearing's
## result {refuted, outcomes, lines, finished, skipped, steps, claim_t_at_help}.
func _play(st: Dictionary, bot: String) -> Dictionary:
	var h: StoryHearing = StoryHearing.open(root, st, {"manual": true, "audio": false})
	var done: Array = [0, false]
	h.finished.connect(func(sk: bool) -> void:
		done[0] += 1
		done[1] = sk)
	var tried: Dictionary = {}
	var help_t: Array[float] = []
	var n: int = 0
	var out: Dictionary = {}
	while is_instance_valid(h) and h.phase != "done" and n < 4000:
		if h.phase == "claim" and h.t >= StoryHearing.ARM_S and h.can_break(h.index):
			var right: String = String((StoryHearing.CLAIMS[h.index] as Dictionary)["id"])
			var wrong: String = ""
			for id: String in ALL7:
				if id != right and h.usable(id):
					wrong = id
					break
			var k: int = int(tried.get(h.index, 0))
			match bot:
				"right":
					h.present(right)
				"wrong_right":
					if k == 0 and wrong != "":
						_check(h.present(wrong) and h.phase == "wrong" and h.reply_label.text.ends_with(StoryHearing.T_WRONG), "a wrong piece: Mr.T's line")
					else:
						h.present(right)
					tried[h.index] = k + 1
				"wrong2":   # two wrong pieces (with only the right one in hand: nothing, the timeout helps)
					if wrong != "" and k < 2:
						h.present(wrong)
						tried[h.index] = k + 1
		if h.phase == "duy" and h.t < 1e-6:
			help_t.append(h.claim_t)
		if bot == "skip" and n == 25:
			h.force_skip_hold = true
		if h.phase == "end" and out.is_empty():
			out = {"refuted": h.refuted, "outcomes": h.outcomes.duplicate(), "end": h.end_label.text, "lines": h.lines_shown.duplicate(),
				"skipped": h.skipped}
		h.step(DT)
		n += 1
	_check(not is_instance_valid(h) or h.is_queued_for_deletion(), "%s: the hearing frees itself" % bot)
	out["finished"] = int(done[0])
	out["fin_skipped"] = bool(done[1])
	out["steps"] = n
	out["help_t"] = help_t
	runs += 1
	return out


func _check_run(st: Dictionary, bot: String, r: Dictionary, label: String) -> void:
	var want: int = StoryHearing.expected(st)
	_check(int(r.get("refuted", -1)) == want, "%s %s: refuted %d, expected %d" % [label, bot, int(r.get("refuted", -1)), want])
	_check(String(r.get("end", "")) == StoryHearing.T_END % want, "%s %s: the end line reads '%s'" % [label, bot, String(r.get("end", ""))])
	_check(int(r.get("finished", 0)) == 1, "%s %s: finished once" % [label, bot])
	var plan: Array[String] = StoryHearing.plan(st)
	var oc: Array = r.get("outcomes", [])
	_check(oc.size() == 7, "%s %s: one outcome per claim (%s)" % [label, bot, str(oc)])
	for i: int in mini(oc.size(), 7):
		var o: String = String(oc[i])
		var ok: bool = (o in ["right", "helped"]) if plan[i] == "refute" else (o == plan[i])
		_check(ok, "%s %s: claim %d is %s (plan %s)" % [label, bot, i + 1, o, plan[i]])
		if bot == "right" and plan[i] == "refute":
			_check(o == "right", "%s right: claim %d presented by the player" % [label, i + 1])
		if bot in ["idle", "wrong2"] and plan[i] == "refute":
			_check(o == "helped", "%s %s: Anh Duy presents claim %d" % [label, bot, i + 1])
	for l: Variant in r.get("lines", []):
		_check(_plain(String(l)), "%s %s: plain text '%s'" % [label, bot, String(l)])


func _process(_d: float) -> bool:
	frames += 1
	if frames < 2:
		return false
	print("--- TEST STORY HEARING (Phiên kỷ luật: counts, outcomes, timeout, bribe, skip, evaluate_ending untouched) ---")
	sd = root.get_node("StoryDirector")
	_static_rules()
	paused = false
	# every subset, the player presenting the right piece
	for mask: int in 128:
		var ev: Array = []
		for i: int in 7:
			if mask & (1 << i):
				ev.append(ALL7[i])
		for bribe: bool in [false, true]:
			var st: Dictionary = _state(ev, bribe)
			var before: String = String(sd.call("evaluate_ending", st))
			var copy: Dictionary = st.duplicate(true)
			var r: Dictionary = _play(st, "right")
			_check_run(st, "right", r, "set %s%s" % [str(ev), " +bribe" if bribe else ""])
			_check(String(sd.call("evaluate_ending", st)) == before and st == copy, "set %s: evaluate_ending and the state untouched" % str(ev))
	# the first-n sets with the other bots
	for nn: int in 8:
		var ev2: Array = ALL7.slice(0, nn)
		for bribe2: bool in [false, true]:
			var st2: Dictionary = _state(ev2, bribe2)
			var before2: String = String(sd.call("evaluate_ending", st2))
			for bot: String in ["wrong_right", "wrong2", "idle", "skip"]:
				var r2: Dictionary = _play(st2, bot)
				_check_run(st2, bot, r2, "first %d%s" % [nn, " +bribe" if bribe2 else ""])
				if bot == "skip":
					_check(bool(r2.get("skipped", false)) and bool(r2.get("fin_skipped", false)), "first %d: the skip is reported" % nn)
				if bot == "idle":
					for ht: Variant in r2.get("help_t", []):
						_check(absf(float(ht) - StoryHearing.TIMEOUT) < 1e-3, "first %d: Anh Duy presents at the %.0f s timeout (%.2f)" % [nn, StoryHearing.TIMEOUT, float(ht)])
					_check((r2.get("help_t", []) as Array).size() == StoryHearing.expected(st2), "first %d: one timeout per refutable claim" % nn)
			_check(String(sd.call("evaluate_ending", st2)) == before2, "first %d: evaluate_ending untouched" % nn)
	_bribe_screen()
	_skips_and_keys()
	_pause_state()
	print("  %d hearings played" % runs)
	if fails.is_empty():
		print("✅ SUCCESS: STORY HEARING (all 128 evidence sets with and without the bribe, five bots, timeout, struck E7, skip, plain text)")
		quit(0)
	else:
		print("❌ FAILED: %d issues" % fails.size())
		quit(1)
	return true


func _static_rules() -> void:
	_check(StoryHearing.CLAIMS.size() == 7, "seven claims")
	for i: int in 7:
		_check(String((StoryHearing.CLAIMS[i] as Dictionary)["id"]) == ALL7[i], "claim %d is broken by %s" % [i + 1, ALL7[i]])
	_check(StoryHearing.expected(_state(ALL7, false)) == 7 and StoryHearing.expected(_state(ALL7, true)) == 6
		and StoryHearing.expected(_state([], true)) == 0 and StoryHearing.expected(_state(["E7"], true)) == 0
		and StoryHearing.expected(_state(["E1", "E1", "E9"], false)) == 1, "expected(): found pieces, E7 out after the bribe, no junk")
	_check(StoryHearing.plan(_state(ALL7, true))[6] == "struck" and StoryHearing.plan(_state(["E1"], false))[1] == "stands", "plan(): struck and stands")
	for c: Dictionary in StoryHearing.CLAIMS:
		_check(_plain(String(c["claim"])) and _plain(String(c["rebut"])), "claim text plain: %s" % String(c["claim"]))
	for t: String in [StoryHearing.T_PROMPT, StoryHearing.T_WRONG, StoryHearing.T_DUY, StoryHearing.T_STRUCK, StoryHearing.T_INTRO,
			StoryHearing.T_PHOTO, StoryHearing.T_HEADER, StoryHearing.T_END, StoryHearing.T_KEYS, StoryHearing.LAWYER]:
		_check(_plain(t), "plain: %s" % t)
	_check(StoryHearing.T_HEADER % 3 == "PHIÊN KỶ LUẬT · LẬP LUẬN 3/7" and StoryHearing.T_END % 5 == "ĐÃ BÁC BỎ 5/7"
		and StoryHearing.T_PROMPT == "Chọn bằng chứng để phản bác", "the spec's header, prompt and end line")


## The bribe on screen: claim 7 opens with the photo, E7's card is struck out, the line, the claim stands.
func _bribe_screen() -> void:
	var h: StoryHearing = StoryHearing.open(root, _state(ALL7, true), {"manual": true, "audio": false})
	var e7: Button = h.cards["E7"]
	_check(e7.disabled and e7.text.contains(StoryHearing.T_STRUCK_CARD), "bribe: E7's card reads Bị loại and cannot be presented (%s)" % e7.text)
	_check(not h.present("E7"), "bribe: E7 cannot be presented")
	var strike: Control = e7.get_node_or_null("Strike") as Control
	_check(strike != null and not strike.visible, "bribe: the strike line waits for claim 7")
	var saw_photo: bool = false
	var saw_struck: bool = false
	var n: int = 0
	while h.phase != "end" and n < 3000:
		if h.phase == "claim" and h.t >= StoryHearing.ARM_S and h.can_break(h.index):
			h.present(String((StoryHearing.CLAIMS[h.index] as Dictionary)["id"]))
		if h.phase == "photo":
			saw_photo = saw_photo or (h.photo.visible and h.index == 6 and strike.visible)
			_check(h.reply_label.text.count("Thị Lọ") == 1, "bribe: the photo's line says her name once (%s)" % h.reply_label.text)
		if h.phase == "stands" and h.index == 6:
			saw_struck = saw_struck or (h.reply_label.text == StoryHearing.T_STRUCK and h.verdict_label.text == StoryHearing.T_STANDS)
		h.step(DT)
		n += 1
	_check(saw_photo, "bribe: claim 7 opens with Thị Lọ's photo and E7 struck on screen")
	_check(is_equal_approx(h.photo.anchor_left, 1.0) and h.photo.offset_right < 0.0 and h.photo.offset_left >= -380.0,
		"bribe: the photo sits at the right end of the panel, clear of the claim and the reply")
	_check(saw_struck, "bribe: 'Bằng chứng số 7 bị loại...' and LẬP LUẬN ĐỨNG VỮNG")
	_check(h.refuted == 6 and h.end_label.text == "ĐÃ BÁC BỎ 6/7", "bribe: ĐÃ BÁC BỎ 6/7")
	# a missing piece reads Chưa có, and the claim stands without waiting for the timeout
	var h2: StoryHearing = StoryHearing.open(root, _state(["E2"], false), {"manual": true, "audio": false})
	_check(h2.cards["E1"].disabled and (h2.cards["E1"] as Button).text.contains(StoryHearing.T_MISSING_CARD), "a missing piece reads Chưa có")
	var k: int = 0
	while h2.phase != "nothing" and k < 200:
		h2.step(DT)
		k += 1
	_check(h2.index == 0 and h2.prompt_label.text == StoryHearing.T_NOTHING and h2.verdict_label.text == StoryHearing.T_STANDS
		and h2.claim_t < StoryHearing.TIMEOUT, "missing E1: Không có gì để phản bác, the claim stands at once")
	h.queue_free()
	h2.queue_free()


## Review N5: a skip held inside Anh Duy's help and inside Thị Lọ's photo gives the state's count; keys 1-7 and the
## keypad present through _unhandled_input; a gamepad's focus sits on a usable card when a claim comes up.
func _skips_and_keys() -> void:
	for at: String in ["duy", "photo"]:
		var st: Dictionary = _state(ALL7, at == "photo")
		var h: StoryHearing = StoryHearing.open(root, st, {"manual": true, "audio": false})
		var skipped_in: String = ""
		var n: int = 0
		while is_instance_valid(h) and h.phase != "end" and h.phase != "done" and n < 4000:
			if h.phase == "claim" and at == "photo" and h.t >= StoryHearing.ARM_S and h.can_break(h.index):
				h.present(String((StoryHearing.CLAIMS[h.index] as Dictionary)["id"]))
			if h.phase == at:
				h.force_skip_hold = true
			var was: String = h.phase
			h.step(DT)
			if h.skipped and skipped_in == "":
				skipped_in = was
			n += 1
		_check(skipped_in == at, "the skip landed inside %s (%s)" % [at, skipped_in])
		_check(h.skipped and h.refuted == StoryHearing.expected(st) and h.outcomes.size() == 7 and h.end_label.text == StoryHearing.T_END % StoryHearing.expected(st),
			"a skip held inside %s: ĐÃ BÁC BỎ %d/7 (%s)" % [at, StoryHearing.expected(st), str(h.outcomes)])
		_check(not h.outcomes.has("right") or at == "photo", "skip inside %s: the helped claim counts as helped" % at)
		h.queue_free()
	var k: StoryHearing = StoryHearing.open(root, _state(ALL7, false), {"manual": true, "audio": false})
	var m: int = 0
	while not (k.phase == "claim" and k.t >= StoryHearing.ARM_S) and m < 600:
		k.step(DT)
		m += 1
	_check(root.gui_get_focus_owner() == k.cards["E1"], "a claim comes up: the focus on the first usable card (a gamepad)")
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_1
	ev.pressed = true
	k._unhandled_input(ev)
	_check(k.phase == "right" and k.outcomes.size() == 1 and k.outcomes[0] == "right", "key 1 presents E1 against claim 1 (%s)" % k.phase)
	m = 0
	while not (k.phase == "claim" and k.index == 1 and k.t >= StoryHearing.ARM_S) and m < 900:
		k.step(DT)
		m += 1
	var ev2 := InputEventKey.new()
	ev2.physical_keycode = KEY_KP_2
	ev2.pressed = true
	k._unhandled_input(ev2)
	_check(k.phase == "right" and k.outcomes.size() == 2, "keypad 2 presents E2 against claim 2 (%s)" % k.phase)
	var ev3 := InputEventKey.new()
	ev3.physical_keycode = KEY_3
	ev3.pressed = true
	k._unhandled_input(ev3)
	_check(k.outcomes.size() == 2, "a key outside a claim does nothing")
	k.queue_free()


## The tree's pause state: paused while open, given back on close (and when it was paused before, it stays paused).
func _pause_state() -> void:
	paused = false
	var h: StoryHearing = StoryHearing.open(root, _state(["E1"], false), {"manual": true, "audio": false})
	_check(paused, "the hearing pauses the world")
	h.force_skip_hold = true
	var n: int = 0
	while is_instance_valid(h) and h.phase != "done" and n < 200:
		h.step(DT)
		n += 1
	_check(not paused, "the pause state comes back after the hearing")
	paused = true
	var h2: StoryHearing = StoryHearing.open(root, _state([], false), {"manual": true, "audio": false})
	h2.force_skip_hold = true
	n = 0
	while is_instance_valid(h2) and h2.phase != "done" and n < 200:
		h2.step(DT)
		n += 1
	_check(paused, "a world paused before stays paused (the ending runner's own pause)")
	paused = false
