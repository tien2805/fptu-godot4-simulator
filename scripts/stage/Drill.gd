# File: res://scripts/stage/Drill.gd
# The call-and-answer engine of the dojo and the warm-ups (Wave 9 stream dojo, spec 2026-11-17-waves-8-9-master-design.md
# 8.4 and 17.2). A drill is a list of calls; each call is shown, then opened, then answered by real game events that the
# host forwards (note()), or missed.
#
# ===== API =====
#   var d := Drill.new(); host.add_child(d)
#   d.setup({"calls": [call, ...],        # see CALL below, in order
#       "bpm": 100.0,                     # the drum: one beat = 60 / bpm seconds, x "slow" (Dễ: 1.3, the bars 30 % longer)
#       "slow": 1.0,
#       "demo_beats": 2,                  # the master's demonstration: one bar of two beats before the call opens (0 = none)
#       "gap_s": 0.45,                    # between two calls
#       "repeat": true,                   # a missed call comes again once, then counts as a miss
#       "feed": Callable(call, n),        # the host feeds the call when it opens (n = 0) and, untimed, again every
#                                         #   "refeed_s" (n = 1, 2...) while it is not answered (the partner's next punch)
#       "refeed_s": 0.0,
#       "hold": Callable() -> bool})     # true = not ready yet: the demonstration goes on (beats and all) until false
#                                         #   (the partner still getting up after a throw)
#   d.start(); d.stop()
#   Drill.any_running() -> bool       a drill started and not ended or freed (Wave 10 fight2: the flow, the ground and the
#                                     environmental finishers are off then; the plain finisher stays)
#   d.note(event, n := 1)                 # a game event: counts toward the open call's "need" (other events are ignored)
#   d.close_miss()                        # the host saw the call fail now (the partner's punch landed): missed at once
#   d.advance(dt)                         # its clock (auto_tick = false: the host or a test ticks it)
#   d.skip()                              # end now (a warm-up's held [Tab]); finished fires with "skipped" = true
#   signals: beat(i) on every beat of a demonstration and of an open timed call (the host plays the drum),
#            shown(call, again) the demonstration starts (again = the repeat), opened(call) the banner shows the input,
#            answered(call), missed(call, final), finished(tally)
#   d.tally() -> {"calls", "answered", "missed", "first_try", "hits_taken", "time", "by_id": {id: [answered, total]},
#                 "latency" (sum of answer times / window), "skipped"}
# CALL: {"id": String, "say": the master's shout ("Đấm ba đòn!"), "key": the input line ("chuột trái x3"),
#        "need": {event: count} (all of them, in any order, while the call is open), "beats": the window in beats
#        (0 = untimed: open until answered, a warm-up prompt) or "secs" (seconds x slow), "then": {event: count}
#        an optional second stage that only counts after "need" is met (Né rồi quật: a dodge, then a throw),
#        "fed": true = the answer waits on the partner's strike (a counter, a roll): its time is his, not a latency;
#        with "then", the latency counts from the second stage's start (Né rồi quật: the throw after the roll)}
# demo_beats 0 (the belt exam's tells, the warm-ups): no demonstration, a call opens at once (no "shown").
# Events the hosts send: "light" (a punch landed), "guard_break" (the kick broke the guard), "finisher", "counter",
# "dodge" (a red strike rolled through), "throw", "pick" (an improvised weapon picked up), "prop_hit", "aim", "shot",
# "reload", "cover", "roll", "lift", "toss" (the warm-ups), "key_a", "key_d", "key_space", "key_q", "key_e" (the belt
# exam's tells) and "hit_taken" (any hit on the player: counted, never needed).
# No node lookups, no allocation per frame, no autoload identifiers (it compiles before the autoloads in tests).
# ===============
class_name Drill
extends Node

signal beat(i: int)
signal shown(call: Dictionary, again: bool)
signal opened(call: Dictionary)
signal answered(call: Dictionary)
signal missed(call: Dictionary, final: bool)
signal finished(tally: Dictionary)

enum Phase {IDLE, DEMO, OPEN, GAP, DONE}

var calls: Array[Dictionary] = []
var bpm: float = 100.0
var slow: float = 1.0
var demo_beats: int = 2
var gap_s: float = 0.45
var repeat: bool = true
var feed: Callable = Callable()
var refeed_s: float = 0.0
var hold: Callable = Callable()
## false: the host (or a test) calls advance(dt) itself.
var auto_tick: bool = true

var phase: int = Phase.IDLE
var index: int = -1
var again: bool = false
var t: float = 0.0
var clock: float = 0.0
var beat_i: int = 0
var got: Dictionary = {}
var stage2: bool = false
var feeds: int = 0
var n_answered: int = 0
var n_missed: int = 0
var n_first: int = 0
var hits_taken: int = 0
var latency: float = 0.0
var skipped: bool = false
var by_id: Dictionary = {}
var _beat_t: float = 0.0
var _refeed_t: float = 0.0
var _repeat_next: bool = false
var _t2: float = 0.0                     # t when the open call's "then" stage began
## Wave 10 fight2: the drills started and not ended (any_running()).
static var _live: Array = []


func setup(opts: Dictionary) -> void:
	calls.clear()
	for c: Variant in opts.get("calls", []):
		calls.append((c as Dictionary).duplicate(true))
	bpm = float(opts.get("bpm", bpm))
	slow = float(opts.get("slow", slow))
	demo_beats = int(opts.get("demo_beats", demo_beats))
	gap_s = float(opts.get("gap_s", gap_s))
	repeat = bool(opts.get("repeat", repeat))
	feed = opts.get("feed", Callable())
	refeed_s = float(opts.get("refeed_s", refeed_s))
	hold = opts.get("hold", Callable())


## Seconds of one beat (Dễ: x slow).
func beat_s() -> float:
	return 60.0 / maxf(bpm, 1.0) * slow


## The window of call c in seconds (0 = untimed): "secs" x slow when the call has it, else "beats" beats.
func window_s(c: Dictionary) -> float:
	if c.has("secs"):
		return float(c["secs"]) * slow
	return float(c.get("beats", 0)) * beat_s()


## A drill runs somewhere (one started and not ended, stopped or freed): PlayerCombat's flow and ground finisher and
## Finishers are off then. Freed drills are dropped from the list on the way.
static func any_running() -> bool:
	for i: int in range(_live.size() - 1, -1, -1):
		var d: Variant = _live[i]
		if not is_instance_valid(d):
			_live.remove_at(i)
		elif (d as Drill).running():
			return true
	return false


func start() -> void:
	if not _live.has(self):
		_live.append(self)
	index = -1
	clock = 0.0
	n_answered = 0
	n_missed = 0
	n_first = 0
	hits_taken = 0
	latency = 0.0
	skipped = false
	again = false
	_repeat_next = false
	by_id.clear()
	for c: Dictionary in calls:
		var id: String = String(c.get("id", ""))
		if not by_id.has(id):
			by_id[id] = [0, 0]
		(by_id[id] as Array)[1] = int((by_id[id] as Array)[1]) + 1
	_next()


func stop() -> void:
	phase = Phase.DONE
	_live.erase(self)


func _exit_tree() -> void:
	_live.erase(self)


func skip() -> void:
	if phase == Phase.DONE or phase == Phase.IDLE:
		return
	skipped = true
	_end()


func running() -> bool:
	return phase != Phase.IDLE and phase != Phase.DONE


## The call being shown or open ({} between calls).
func current() -> Dictionary:
	if index < 0 or index >= calls.size():
		return {}
	return calls[index]


func is_open() -> bool:
	return phase == Phase.OPEN


## Seconds left of the open timed call (-1 = untimed or not open).
func time_left() -> float:
	if phase != Phase.OPEN:
		return -1.0
	var w: float = window_s(current())
	return maxf(0.0, w - t) if w > 0.0 else -1.0


## What the open call still needs: {event: count left} (the "then" stage once "need" is met).
func left() -> Dictionary:
	var out: Dictionary = {}
	var c: Dictionary = current()
	if c.is_empty():
		return out
	var need: Dictionary = c.get("then", {}) if stage2 else c.get("need", {})
	for k: Variant in need.keys():
		var l: int = int(need[k]) - int(got.get(k, 0))
		if l > 0:
			out[k] = l
	return out


func note(event: String, n: int = 1) -> void:
	if event == "hit_taken":
		hits_taken += n
		return
	if phase != Phase.OPEN:
		return
	var c: Dictionary = current()
	var need: Dictionary = c.get("then", {}) if stage2 else c.get("need", {})
	if not need.has(event):
		return
	got[event] = int(got.get(event, 0)) + n
	for k: Variant in need.keys():
		if int(got.get(k, 0)) < int(need[k]):
			return
	if not stage2 and not (c.get("then", {}) as Dictionary).is_empty():
		stage2 = true
		_t2 = t
		got.clear()
		return
	_answer()


func close_miss() -> void:
	if phase == Phase.OPEN:
		_miss()


func _physics_process(delta: float) -> void:
	if auto_tick:
		advance(delta)


func advance(dt: float) -> void:
	if phase == Phase.IDLE or phase == Phase.DONE:
		return
	clock += dt
	t += dt
	match phase:
		Phase.DEMO:
			_tick_beats(dt)
			if t >= float(demo_beats) * beat_s() and not (hold.is_valid() and bool(hold.call())):
				_open()
		Phase.OPEN:
			var w: float = window_s(current())
			if w > 0.0:
				_tick_beats(dt)
				if t >= w:
					_miss()
			elif refeed_s > 0.0:
				_refeed_t -= dt
				if _refeed_t <= 0.0:
					_refeed_t = refeed_s
					feeds += 1
					if feed.is_valid():
						feed.call(current(), feeds)
		Phase.GAP:
			if t >= gap_s:
				_next()


func _tick_beats(dt: float) -> void:
	_beat_t -= dt
	if _beat_t <= 0.0:
		_beat_t += beat_s()
		beat_i += 1
		beat.emit(beat_i)


func _show() -> void:
	got.clear()
	stage2 = false
	if demo_beats <= 0:
		_open()
		return
	phase = Phase.DEMO
	t = 0.0
	beat_i = 0
	_beat_t = 0.0
	_tick_beats(0.0)
	shown.emit(current(), again)


func _open() -> void:
	phase = Phase.OPEN
	t = 0.0
	got.clear()
	stage2 = false
	beat_i = 0
	_beat_t = beat_s()
	feeds = 0
	_refeed_t = refeed_s
	opened.emit(current())
	if feed.is_valid() and phase == Phase.OPEN:
		feed.call(current(), 0)


func _answer() -> void:
	var c: Dictionary = current()
	n_answered += 1
	if not again:
		n_first += 1
	var w: float = window_s(c)
	if w > 0.0 and not bool(c.get("fed", false)):
		latency += clampf(t / w, 0.0, 1.0)
	elif w > 0.0 and stage2:
		latency += clampf((t - _t2) / maxf(w - _t2, 0.01), 0.0, 1.0)
	var id: String = String(c.get("id", ""))
	if by_id.has(id):
		(by_id[id] as Array)[0] = int((by_id[id] as Array)[0]) + 1
	phase = Phase.GAP
	t = 0.0
	answered.emit(c)


func _miss() -> void:
	var c: Dictionary = current()
	var final: bool = again or not repeat
	phase = Phase.GAP
	t = 0.0
	if final:
		n_missed += 1
		latency += 1.0
	else:
		_repeat_next = true
	missed.emit(c, final)


func _next() -> void:
	if _repeat_next:
		_repeat_next = false
		again = true                         # the same call once more
	else:
		again = false
		index += 1
	if index >= calls.size():
		_end()
		return
	_show()


func _end() -> void:
	phase = Phase.DONE
	_live.erase(self)
	finished.emit(tally())


func tally() -> Dictionary:
	return {"calls": calls.size(), "answered": n_answered, "missed": n_missed, "first_try": n_first,
		"hits_taken": hits_taken, "time": clock, "by_id": by_id.duplicate(true), "latency": latency, "skipped": skipped}
