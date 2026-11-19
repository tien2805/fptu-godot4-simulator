# File: res://scripts/RaceLegs.gd
# The leg clock of Màn 1 (Wave 8 stream ride, spec 2026-11-17-waves-8-9-master-design.md 8.1 and the race row of 17.1):
# the 5.5 km race is split at two checkpoint gates into three legs. Each leg has a share of the stage budget; the
# deadlines add up (leg i must be done by the sum of the budgets up to i), so time saved on one leg carries into the next.
# Running out of time on a leg restarts that leg from its gate with the race clock put back to where it was when the leg
# began (the same time as the first try). The third time-out on the same leg: in the story beat d0_race the clock is
# switched off and the player rides on to a rank C ("pass_late"); outside the story it is the old ABSENT card ("absent").
# Pure bookkeeping (no nodes): HUDManager owns one and RoadEvents moves the bike.
class_name RaceLegs
extends RefCounted

const TRIES: int = 3
## Each leg's share of the stage budget (Thường deadlines 104 / 213 / 240 s), tuned with the sloppy bot
## (tests/test_stage1_race.gd -- --sloppy): its legs take 88-101 / 103-110 / 25 s on the owner's bike.
const SHARES: Array[float] = [0.433, 0.454, 0.113]

var budget: float = 0.0
var deadlines: Array[float] = []
var leg: int = 0
var entry: Array[float] = [0.0, 0.0, 0.0]
var entry_bonus: Array[float] = [0.0, 0.0, 0.0]
var entry_penalty: Array[float] = [0.0, 0.0, 0.0]
var fails: Array[int] = [0, 0, 0]
var restarts: int = 0
var untimed: bool = false
## Seconds the successful try of each leg took (filled as the legs are done; the last one on finish()).
var times: Array[float] = [0.0, 0.0, 0.0]


func _init(total: float = 0.0, shares: Array[float] = SHARES) -> void:
	setup(total, shares)


func setup(total: float, shares: Array[float] = SHARES) -> void:
	budget = total
	deadlines.clear()
	var sum: float = 0.0
	var acc: float = 0.0
	for s: float in shares:
		sum += s
	for s: float in shares:
		acc += s
		deadlines.append(total * acc / maxf(sum, 0.001))


func count() -> int:
	return deadlines.size()


## The deadline of the current leg on the race clock.
func deadline() -> float:
	return deadlines[mini(leg, deadlines.size() - 1)] if not deadlines.is_empty() else budget


## Seconds left on the current leg at race time `elapsed` (INF while untimed).
func time_left(elapsed: float) -> float:
	return INF if untimed else deadline() - elapsed


func timed_out(elapsed: float) -> bool:
	return not untimed and elapsed >= deadline()


## A split gate is passed at race time `elapsed`: the next leg begins (bonus / penalty totals kept for its restarts).
func next_leg(elapsed: float, bonus: float = 0.0, penalty: float = 0.0) -> void:
	if leg >= deadlines.size() - 1:
		return
	times[leg] = elapsed - entry[leg]
	leg += 1
	entry[leg] = elapsed
	entry_bonus[leg] = bonus
	entry_penalty[leg] = penalty


## The finish line at race time `elapsed`.
func finish(elapsed: float) -> void:
	times[leg] = elapsed - entry[leg]


## A time-out on the current leg: "restart" (go back to the leg's gate; the race clock goes back to entry[leg]),
## "pass_late" (story: no more clock, rank C at the gate) or "absent" (outside the story: the run is lost).
func on_timeout(story: bool) -> String:
	fails[leg] += 1
	if fails[leg] >= TRIES:
		if story:
			untimed = true
			return "pass_late"
		return "absent"
	restarts += 1
	return "restart"


## The race clock a restart of the current leg puts back.
func restart_elapsed() -> float:
	return entry[leg]
