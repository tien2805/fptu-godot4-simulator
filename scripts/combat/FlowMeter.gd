# File: res://scripts/combat/FlowMeter.gd
# Wave 10 stream fight2 (spec 2026-11-17-waves-8-9-master-design.md 16.5): the fight's flow, a counter that climbs on
# clean hits and drops on a hit taken. PlayerCombat owns one (combat.flow) and feeds it:
#   add()        +1 per landed strike (not blocked, dodged or ignored; a counter, the heavy kick on each foe in its arc),
#                per throw, per finisher of any kind (not the flow takedown itself);
#   hit_taken()  back to 0 (any hit that hurt the player);
#   tick(dt)     back to 0 after IDLE_S without a gain.
# At THRESHOLD the counter is full(): [E] near a foe who is up (not a boss) is the flow takedown, which spend()s it. The
# HUD shows it as "x12" (CombatHUD) from x2. best: the highest count of the fight (reset_fight() at a fight's start; the
# story rank card shows it, weight 0). reached: how many times the count reached the threshold this fight (the sims log
# it: the threshold goes up when a sloppy player reaches it more than once a fight). enabled false (a Drill runs): nothing
# counts, never full. No allocation, no node, no autoload.
class_name FlowMeter
extends RefCounted

const THRESHOLD: int = 8
const IDLE_S: float = 2.5

var count: int = 0
var best: int = 0
var reached: int = 0
var gains: int = 0
var resets: int = 0
var threshold: int = THRESHOLD
var enabled: bool = true
var _idle: float = 0.0


func add(n: int = 1) -> void:
	if not enabled or n <= 0:
		return
	var before: int = count
	count += n
	gains += n
	_idle = 0.0
	best = maxi(best, count)
	if before < threshold and count >= threshold:
		reached += 1


func hit_taken() -> void:
	if count > 0:
		resets += 1
	count = 0
	_idle = 0.0


func tick(dt: float) -> void:
	if count <= 0:
		return
	_idle += dt
	if _idle >= IDLE_S:
		count = 0
		_idle = 0.0
		resets += 1


func full() -> bool:
	return enabled and count >= threshold


## Seconds since the last gain (0 when the counter is empty).
func idle_s() -> float:
	return _idle if count > 0 else 0.0


func spend() -> void:
	count = 0
	_idle = 0.0


## A Drill starts (off) or ends (on) (PlayerCombat): off, the count goes back to 0 and nothing counts until on again.
func set_enabled(on: bool) -> void:
	enabled = on
	if not on:
		count = 0
		_idle = 0.0


func reset_fight() -> void:
	count = 0
	best = 0
	reached = 0
	_idle = 0.0
