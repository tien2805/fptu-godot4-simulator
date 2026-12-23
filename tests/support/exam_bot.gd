# File: res://tests/support/exam_bot.gd
# The sloppy proctor of the Extra "Trợ giảng coi thi" (Wave 11 stream stages3), for tests/sim_exam_shifts.gd and
# tests/test_stage_extra_eos.gd. It plays the real StageExtra_EOSExam in its `sim` mode (no effects), stepping tick(DT):
#   - eyes: on foot it sees a tell within 7 m and 55 degrees of where it faces (earbuds and watches within 4.5 m); on the CCTV
#     the whole room (small things within 7 m of the camera); every tell it sees needs REACT s before it acts;
#   - WRONG of its reads are wrong: a tell taken for nothing, a stretch taken for a tell (a wasted photo), the decoy's photo
#     taken for proof, a swapped tag passed over, a typing error on the list taken for a swap;
#   - hands: it walks 4.2 m/s in straight lines (the desks are not solid in the game), needs AIM_S to put the mouse on a desk
#     in the CCTV view, INSPECT_S to open, read and sign a report, TAG_S to compare a tag with the seat list, CODE_S
#     more for the code when the name is not the listed one (a swap has both wrong, a misprint one);
#   - head: it goes to the desk it suspects and waits there for the next tell (GIVE_UP_S at most), else patrols; it opens the
#     CCTV in BURST_S bursts while it has no suspect; out of photos it signs for a student it saw twice.
# The bot reads the stage's state only through what it "sees". play(stage) -> {"won", "caught", "wrong", "photos", "rep",
# "left"}: one attempt. The stage's `rng` and the bot's are both seeded: the same seed gives the same exam.
extends RefCounted

const DT: float = 1.0 / 30.0
const REACT: float = 0.35
const WRONG: float = 0.10
const AIM_S: float = 0.45
const INSPECT_S: float = 1.4
const TAG_S: float = 1.6
const CODE_S: float = 0.6
const GIVE_UP_S: float = 11.0
const BURST_S: float = 7.0
const WALK_S: float = 8.0
const SPEED: float = 4.2
const STOP_M: float = 0.9                # under half the 2.35 m between two rows: the desk it walked to is the nearest one
const NONE: int = 0
const PHONE: int = 2
const EARBUD: int = 3
const WATCH: int = 4
const SWAP: int = 5

var rng := RandomNumberGenerator.new()
var react: float = REACT
var wrong: float = WRONG
var st: Node
var t: float = 0.0
var pos := Vector2.ZERO
var face := Vector2(0.0, -1.0)
var notice: Dictionary = {}              # desk -> {"at", "read"} while its tell or stretch runs
var suspects: Dictionary = {}            # desk -> {"since" (s it is being watched), "n" (tells seen)}
var cleared: Dictionary = {}             # desk -> true: read and let go
var checked: Dictionary = {}             # desk -> true: tag compared
var known_swap: int = -1
var busy: float = 0.0
var act: Callable = Callable()
var mode_t: float = 0.0
var way: int = 0


func _init(seed_v: int, react_s: float = REACT, wrong_p: float = WRONG) -> void:
	rng.seed = seed_v
	react = react_s
	wrong = wrong_p


func play(stage: Node) -> Dictionary:
	st = stage
	pos = Vector2.ZERO
	face = Vector2(0.0, -1.0)
	mode_t = rng.randf_range(2.0, 6.0)
	while not bool(st.is_stage_ended):
		st.tick(DT)
		t += DT
		if st.is_stage_ended:
			break
		_look()
		mode_t -= DT
		if busy > 0.0:
			busy -= DT
			if busy <= 0.0 and act.is_valid():
				var a: Callable = act
				act = Callable()
				a.call()
			continue
		_decide()
	return {"won": bool(st.won), "caught": int(st.caught), "wrong": int(st.wrong_books), "photos": int(st.photos_used), "rep": int(st.reputation), "left": float(st.time_left)}


func _slip() -> bool:
	return rng.randf() < wrong


func _do(secs: float, fn: Callable) -> void:
	busy = secs
	act = fn


func _at(i: int) -> Vector2:
	var p: Vector3 = (st.stations[i]["node"] as Node3D).position
	return Vector2(p.x, p.z + 0.6)


func _sees(i: int) -> bool:
	var small: bool = int(st.stations[i]["tell"]) in [EARBUD, WATCH]
	if st.is_cctv:
		return not small or _at(i).distance_to(Vector2(5.55, 4.6)) <= 7.0
	var d: Vector2 = _at(i) - pos
	return d.length() <= (4.5 if small else 7.0) and (d.length() < 0.8 or absf(face.angle_to(d)) < deg_to_rad(55.0))


func _look() -> void:
	for s: Dictionary in st.stations:
		var i: int = s["idx"]
		var on: bool = s["tell_active"] or (float(s["fidget"]) > 0.0 and not s["booked"])
		if not on:
			notice.erase(i)
		elif not notice.has(i) and _sees(i):
			var tell: bool = s["tell_active"]
			var read: bool = not _slip() if tell else _slip()
			notice[i] = {"at": t, "read": read}
			if read and not cleared.has(i):
				if not suspects.has(i):
					suspects[i] = {"since": 0.0, "n": 0}
				suspects[i]["n"] += 1


func _nearest() -> int:
	var best: int = -1
	var bd: float = float(st.INSPECT_RANGE)
	for s: Dictionary in st.stations:
		var d: float = pos.distance_to(_at(s["idx"]))
		if d < bd:
			bd = d
			best = s["idx"]
	return best


func _open(i: int) -> bool:
	return not st.stations[i]["booked"] and not cleared.has(i)


func _shoot(i: int) -> void:
	if not st.stations[i]["booked"]:
		st._take_photo(i)
		if int(st.stations[i]["evidence"]) == 0:
			suspects.erase(i)                 # "đang làm bài bình thường"


func _sign(i: int) -> void:
	var s: Dictionary = st.stations[i]
	var guilty: bool = not s["decoy"]
	if _slip():
		guilty = not guilty
	if guilty:
		st._book(i, false)
	elif s["decoy"]:
		cleared[i] = true                     # a real cheat misread is looked at once more
	if not _open(i):
		suspects.erase(i)


func _decide() -> void:
	var near: int = _nearest()
	var photos: int = int(st.max_photos()) - int(st.photos_used)
	# a report ready to sign
	for s: Dictionary in st.stations:
		var i: int = s["idx"]
		if int(s["evidence"]) > 0 and _open(i) and (st.is_cctv or i == near):
			_do(INSPECT_S, _sign.bind(i))
			return
	# a tell running now
	for i: int in notice:
		if bool(notice[i]["read"]) and t - float(notice[i]["at"]) >= react and _open(i) and photos > 0 and int(st.stations[i]["evidence"]) == 0:
			if st.is_cctv:
				_do(AIM_S, _shoot.bind(i))
				return
			elif i == near:
				_shoot(i)
				return
	if photos <= 0:
		for i: int in suspects:
			if int(suspects[i]["n"]) >= 2 and _open(i) and (st.is_cctv or i == near):
				_do(INSPECT_S, st._book.bind(i, true))
				return
	# the CCTV in bursts
	if st.is_cctv:
		if mode_t <= 0.0:
			st._toggle_cctv()
			mode_t = WALK_S
		return
	if suspects.is_empty() and mode_t <= 0.0 and float(st.cctv_left) > 0.5:
		st._toggle_cctv()
		mode_t = BURST_S
		busy = 0.4
		return
	var goal: int = _goal()
	# tags against the seat list, at the desk in front
	if bool(st.rules()["swap"]) and near != -1 and near == goal and not checked.has(near) and _open(near) and pos.distance_to(_at(near)) < 1.6:
		checked[near] = true
		var tag: Dictionary = st.stations[near]
		_do(TAG_S + (CODE_S if tag["name"] != tag["list_name"] else 0.0), _compare.bind(near))
		return
	if goal == -1:
		return
	var to: Vector2 = _at(goal) - pos
	if to.length() > STOP_M:
		face = to.normalized()
		pos += face * SPEED * DT
	elif suspects.has(goal):
		face = to.normalized() if to.length() > 0.3 else face
		suspects[goal]["since"] = float(suspects[goal]["since"]) + DT
		if float(suspects[goal]["since"]) > GIVE_UP_S:
			suspects.erase(goal)


func _compare(i: int) -> void:
	var s: Dictionary = st.stations[i]
	var bad: bool = int(s["tell"]) == SWAP
	if (bad or s["typo"]) and _slip():
		bad = not bad
	if bad:
		if int(s["tell"]) == SWAP and rng.randf() < 0.5:        # half the time it reads whose seat this is
			for o: Dictionary in st.stations:
				if o["list_name"] == s["name"]:
					known_swap = o["idx"]
		_do(INSPECT_S, st._book.bind(i, false, true))


## The desk to walk to: the nearest suspect, the other half of a found swap, the next unread tag, else the patrol.
func _goal() -> int:
	var best: int = -1
	var bd: float = 1e9
	for i: int in suspects:
		var d: float = pos.distance_to(_at(i))
		if _open(i) and d < bd:
			bd = d
			best = i
	if best != -1:
		return best
	if known_swap != -1 and _open(known_swap) and not checked.has(known_swap):
		return known_swap
	if bool(st.rules()["swap"]):
		for s: Dictionary in st.stations:
			var d: float = pos.distance_to(_at(s["idx"]))
			if not checked.has(s["idx"]) and _open(s["idx"]) and d < bd:
				bd = d
				best = s["idx"]
		if best != -1:
			return best
	# the patrol: the back row's two middle desks, then the front's (it looks along the room both ways)
	var n: int = (st.stations as Array).size()
	var stops: Array[int] = [n - 3, 1, 2, n - 2]
	if pos.distance_to(_at(stops[way])) < 1.3:
		way = (way + 1) % stops.size()
	return stops[way]
