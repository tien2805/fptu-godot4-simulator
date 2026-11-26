# File: res://scripts/cine/timelines/cold_open.gd
# cold_open (19.500 s, spec 17.3, plan 2026-11-17-w9-hearing.md T4): the story's first beat d0_cold, right after the
# character creator. The rooftop of the last night in the rain, cut from seg_d7_finisher's staging (the same stage
# signature, so the stage bake already holds it): the protagonist with the staff and a man in a white suit with a sabre,
# the man seen ONLY FROM BEHIND (every camera stands on his back side, -Z of him: tests/test_cold_open.gd checks his face
# never turns to the camera), no name of his anywhere (no subtitle of his, no speaker name).
#   0.0      over his shoulder: the protagonist on guard, the staff level; he points the sabre
#   2.0      he charges; 3.4 H1 the sabre comes down on the staff, sparks (slow motion, medium)
#   4.5      knocked back a step, he squares up again; the protagonist shrugs and tosses the staff aside (6.2)
#   7.6      the protagonist hops back to a run-up mark, cracks the neck: "Đòn chân... số 21!" (9.6)
#   12.3     the sprint; the takeoff of "Đòn chân số 21"
#   13.5     FREEZE: a freeze frame in mid-air, the card "7 NGÀY TRƯỚC" (2.5 s, the card ramp)
#   16.0-19.5 tail at 1x: inserts only (the helicopter, the staff in the rain, the sky), a long fade to black over the
#            phone buzzing: the alarm of cine_d0_wake, seven days earlier. The move never lands on screen: it promises
#            the ending without spending it.
# Lightning (a flash high in the sky and a low boom) only without "Giảm hù dọa" (StoryUtil.reduce_scares(), read at build).
# Music slot cold_open: the owner's local file, else seg_d7_finisher's (CineAudio.SLOT_FALLBACK), else silence.
# Stage frame: X right, -Z forward (toward the helicopter), ground y = 0 (the roof deck); yaw in degrees.
extends CineTimeline

const R_H1: float = 3.4
const R_FREEZE: float = 13.5
const FREEZE_S: float = 2.5
const TAIL: float = 3.5
const R_TOSS: float = 6.2
const CARD := {"name": "7 NGÀY TRƯỚC", "nick": "Ngày 0, 07:04", "joke": "Lúc đó vẫn còn đang ngủ nướng...",
	"color": Color("#FF4FA3")}
## The finisher's helicopter, blocking and held props (seg_d7_finisher.gd): the same roof, seven days later.
const HELI := Vector3(0.0, 9.0, -13.0)
const HELI_YAW: float = 180.0
const AIM := Vector3(0.0, 0.9, 0.0)
const KEY_DT: float = 0.1
const ROTOR_DEG: float = 100.0
const H0 := Vector3(-0.27, 0.0, 1.9)
const L0 := Vector3(0.0, 0.0, -1.7)
const L1 := Vector3(-0.05, 0.0, 0.6)           # the charge: the sabre comes down on the staff here
const L1B := Vector3(0.05, 0.0, 0.15)          # knocked back a step by the clash
const L_MID := Vector3(0.0, 0.0, 0.0)          # where he waits for the run-up, sabre up
const H_RUN := Vector3(0.6, 0.0, 3.3)          # the run-up mark
const TAKE := Vector3(0.3, 0.0, 1.35)          # the takeoff
const SC_HIT := Vector3(0.55, 0.22, 0.27)      # where the scissor would land (relative to him; never on screen)
const TAKE_U: float = 0.3                      # scissor_takedown fraction on the freeze: rising, legs drawn up
const STAFF_ROT := Vector3(-14.0, 86.5, 0.0)
const STAFF_OFF := Vector3(0.3874, 0.1368, -0.0763)
const SABER_OFF := Vector3(0.0, 0.04, -0.05)
const STAFF_LAND := Vector3(-2.5, 0.017, 1.75)
## Lightning: flashes far up in the sky behind the helicopter (story s), each with a low boom.
const BOLT := Vector3(-8.0, 16.0, -26.0)

var calm: bool = false
var h1: float
var s_freeze: float
var s_toss: float


func _sr(r: float) -> float:
	return clock.story_at(r)


func build() -> void:
	slot = "cold_open"
	length = 19.5
	mood = "punchy"
	fade_in = 0.6
	fade_out = 1.4
	calm = StoryUtil.reduce_scares()
	# seg_d7_finisher's stage, key for key (CineStageBake signature be6_center|3930,-440|21|28,24|30); at night here
	stage = {"at": Vector2(3930.0, -440.0), "size": Vector2(28.0, 24.0), "yaw_deg": 21.0, "landmark": "be6_center",
		"near": 30.0, "tod": "night", "exposure": 1.25, "ambient": 1.3}
	actor("hero", StoryUtil.hero_opts({"preset": "player", "seed": 2805}), StoryUtil.hero_name(), Color("#F37021"))
	actor("lo", CastD7.opts("van_lo"), "Người áo trắng", CastD7.COLOR)   # never his name (no line either): the ending keeps it
	hit("H1", R_H1 - 0.2, "medium", "the sabre comes down on the staff, sparks", {"r": R_H1, "att": "lo:saber", "tgt": "hero:staff"})
	villain("FREEZE", R_FREEZE, FREEZE_S, CARD)
	clock.length = length
	clock.build()
	story_end = float(clock.ramp("FREEZE")["s1"]) + TAIL
	clock.story_end = story_end
	h1 = story_time("H1")
	s_freeze = story_time("FREEZE")
	s_toss = _sr(R_TOSS)
	CastD7.dress(self, "lo")
	_props()
	_hero()
	_lo()
	_shots()
	_fx_sfx()
	sub(9.6, 1.8, "hero", "Đòn chân... số 21!")
	joke(R_FREEZE, "the freeze frame mid-air: 7 NGÀY TRƯỚC, and back then the protagonist was still asleep")


func _props() -> void:
	prop("roof", "roof_deck", Vector3.ZERO, 0.0, {"set": true, "half": 12.0})
	prop("rain", "rain", Vector3.ZERO, 0.0, {"extents": Vector3(9.0, 0.2, 9.0)})
	var hp: Array = []
	var rp: Array = []
	var lp: Array = []
	var aim_rot: Vector3 = _aim_rot(HELI + _rot_y(CinePropsD7.LIGHT_AT, HELI_YAW), AIM)
	var n: int = int(ceil(story_end / KEY_DT))
	for i: int in n + 1:
		var s: float = minf(float(i) * KEY_DT, story_end)
		var pos: Vector3 = HELI + Vector3(0.0, sin(s * 1.3) * 0.25, 0.0)
		var rot := Vector3(0.0, HELI_YAW, 0.0)
		var b := Basis.from_euler(rot * (PI / 180.0))
		hp.append([s, pos, rot])
		rp.append([s, pos + b * CinePropsD7.ROTOR_AT, rot + Vector3(0.0, ROTOR_DEG * float(i), 0.0)])
		lp.append([s, pos + b * CinePropsD7.LIGHT_AT, aim_rot])
	prop("heli", "helicopter", HELI, HELI_YAW, {"rotor": false, "path": hp})
	prop("rotor", "heli_rotor", HELI + _rot_y(CinePropsD7.ROTOR_AT, HELI_YAW), HELI_YAW, {"path": rp})
	prop("searchlight", "searchlight", HELI + _rot_y(CinePropsD7.LIGHT_AT, HELI_YAW), HELI_YAW,
		{"path": lp, "energy": 9.0, "range": 24.0, "angle": 14.0})
	# the staff, tossed aside (the finisher's toss from H0: it lands flat on the deck)
	var toss_from: Vector3 = H0 + Vector3(0.344, 1.437, -0.357)
	prop("staff_drop", "staff", STAFF_LAND, 200.0, {"show_at": s_toss, "arc": 0.4,
		"path": [[s_toss, toss_from, STAFF_ROT], [s_toss + 0.18, toss_from + Vector3(-0.95, 0.15, 0.0), STAFF_ROT + Vector3(10.0, 20.0, 0.0)],
			[s_toss + 0.5, STAFF_LAND, Vector3(0.0, 200.0, 0.0)], [s_toss + 0.51, STAFF_LAND, Vector3(0.0, 200.0, 0.0)]]})


static func _rot_y(v: Vector3, yaw_deg: float) -> Vector3:
	return Basis(Vector3.UP, deg_to_rad(yaw_deg)) * v


static func _aim_rot(from: Vector3, to: Vector3) -> Vector3:
	var d: Vector3 = (to - from).normalized()
	return Vector3(rad_to_deg(asin(clampf(d.y, -1.0, 1.0))), rad_to_deg(atan2(-d.x, -d.z)), 0.0)


func _hero() -> void:
	key("hero", 0.0, H0, 0.0)
	move("hero", 0.0, "staff_guard")
	hold("hero", 0.0, s_toss, "staff", {"mid": "Wrist.L", "offset": STAFF_OFF, "rot": STAFF_ROT})
	look("hero", 0.0, s_freeze, "lo")
	expr("hero", 0.0, "angry")
	# H1: the staff meets the sabre
	key("hero", h1 - 0.5, H0, 0.0)
	strike("hero", "H1", "chair_smash")
	move("hero", h1 + 0.35, "staff_guard", {"fade": 0.25})
	# the shrug, the staff tossed aside: it is legs from here on
	move("hero", s_toss, "shrug", {"fade": 0.15})
	move("hero", s_toss + 0.45, "fight_idle", {"fade": 0.2})
	expr("hero", s_toss - 0.2, "done")
	expr("hero", s_toss + 0.4, "angry")
	# the hop back to the run-up mark, the neck, the line
	key("hero", _sr(7.6), H0, 0.0)
	key("hero", _sr(8.2), H_RUN, CineTimeline.face(H_RUN, L_MID), {"arc": 0.12})
	move("hero", _sr(9.0), "neck_crack", {"fade": 0.15})
	move("hero", _sr(9.0) + 0.8, "fight_idle", {"fade": 0.2})
	# the sprint and the takeoff; the freeze catches the leap rising (the scissor's own jump arc)
	var s_take: float = s_freeze - TAKE_U * float(CineMoves.MOVES["scissor_takedown"]["dur"])
	var hit_at: Vector3 = L_MID + SC_HIT
	key("hero", _sr(12.3), H_RUN, CineTimeline.face(H_RUN, TAKE))
	move("hero", _sr(12.25), "sprint", {"fade": 0.12})
	key("hero", s_take, TAKE, CineTimeline.face(TAKE, hit_at))
	move("hero", s_take, "scissor_takedown", {"fade": 0.06})
	key("hero", s_take + 0.66, hit_at, 0.0, {"mode": "linear"})
	key("hero", s_take + 1.2, hit_at + Vector3(0.5, -0.22, 0.3), 0.0)
	move("hero", s_take + 1.2, "fight_idle", {"fade": 0.2})


func _lo() -> void:
	key("lo", 0.0, L0, 180.0)
	move("lo", 0.0, "point")
	hold("lo", 0.0, story_end, "saber", {"offset": SABER_OFF})
	look("lo", 0.0, story_end, "hero")
	# the charge, the sabre high: H1
	key("lo", _sr(2.1), L0, 180.0)
	move("lo", _sr(2.1), "jog", {"fade": 0.15})
	key("lo", h1, L1, CineTimeline.face(L1, H0))
	strike("lo", "H1", "katana_slash")
	move("lo", h1 + 0.3, "startled", {"fade": 0.08})
	key("lo", h1 + 0.5, L1B, CineTimeline.face(L1B, H0))
	move("lo", h1 + 0.7, "head_shake", {"fade": 0.15})
	# squares up again, sabre up, and waits for the run-up (always facing the protagonist: his back to every camera)
	key("lo", _sr(6.0), L1B, CineTimeline.face(L1B, H0))
	key("lo", _sr(7.0), L_MID, CineTimeline.face(L_MID, H0))
	move("lo", _sr(5.8), "fight_idle", {"fade": 0.3})
	key("lo", _sr(8.4), L_MID, CineTimeline.face(L_MID, H_RUN))
	key("lo", _sr(12.6), L_MID, CineTimeline.face(L_MID, TAKE))


func _shots() -> void:
	ots_shot("S1", 0.0, "lo", "hero", {"side": 1.0})
	shot("S2", _sr(2.0), "static", "wide from behind him: the charge at the protagonist",
		{"pos": Vector3(-1.7, 1.7, -4.8), "look": Vector3(-0.15, 1.2, 1.2), "fov": 50.0, "subj": ["hero"]})
	shot("S3", _sr(R_H1 - 0.3), "static", "slow motion, low behind his right shoulder: the sabre on the staff, sparks",
		{"pos": L1 + Vector3(1.15, 0.95, -1.7), "look": Vector3(-0.2, 1.25, 1.35), "fov": 42.0, "subj": ["hero"]})
	ots_shot("S4", _sr(4.5), "lo", "hero", {"side": -1.0})
	shot("S5", _sr(5.9), "static", "past his back: the shrug, the staff tossed aside",
		{"pos": Vector3(1.15, 1.5, -0.4), "look": H0 + Vector3(0.0, 1.45, 0.0), "fov": 40.0, "subj": ["hero"]})
	shot("S6", _sr(7.4), "static", "high and wide behind him: the hop back to the run-up mark",
		{"pos": Vector3(-1.5, 2.3, -4.0), "look": Vector3(0.3, 1.1, 2.6), "fov": 52.0, "subj": ["hero"]})
	shot("S7", _sr(8.9), "static", "long lens past his hip: the neck crack, the line",
		{"pos": Vector3(1.05, 0.75, -1.5), "look": H_RUN + Vector3(0.0, 1.45, 0.0), "fov": 30.0, "subj": ["hero"]})
	shot("S8", _sr(12.1), "static", "low behind him: the sprint straight at us",
		{"pos": Vector3(-1.3, 0.8, -1.9), "look": Vector3(0.4, 1.2, 2.0), "fov": 50.0, "subj": ["hero"]})
	shot("S9", _sr(13.15), "static", "low, side-behind: the takeoff, frozen mid-air under the card",
		{"pos": Vector3(2.3, 0.5, -1.8), "look": Vector3(0.35, 2.0, 1.15), "fov": 54.0, "subj": ["hero"]})
	shot("I1", s_freeze + 0.01, "static", "insert: the helicopter in the rain, the searchlight",
		{"pos": Vector3(-3.0, 1.0, -3.0), "look": HELI + Vector3(0.0, -0.5, 0.0), "fov": 46.0, "subj": []})
	shot("I2", _sr(17.2), "static", "insert: the tossed staff in a puddle, rain hammering the deck",
		{"pos": Vector3(-4.2, 1.0, -0.5), "look": STAFF_LAND + Vector3(0.0, 0.05, 0.0), "fov": 38.0, "subj": []})
	shot("I3", _sr(18.4), "static", "insert: up into the rain and the dark sky, the fade to black",
		{"pos": Vector3(0.5, 1.5, -3.5), "look": Vector3(2.0, 14.0, -20.0), "fov": 55.0, "subj": []})


func _fx_sfx() -> void:
	sfx_at(0.0, "engine_roar", -16.0)
	sfx_at(h1 - 0.15, "whoosh_down", -6.0)
	sfx_at("H1", "sword_clang", 0.0)
	fx_at("H1", "sparks", "lo:Wrist.R", {"power": 1.0})
	sfx_at(s_toss + 0.5, "impact_light", -9.0)
	sfx_at(_sr(9.0) + 0.36, "neck_crack", -4.0)
	sfx_at(s_freeze - 0.25, "whoosh_down", -3.0)
	sfx_at(s_freeze, "freeze_tick", -2.0)
	sfx_at(story_end - 1.3, "phone_buzz", -6.0)   # the alarm of cine_d0_wake, seven days earlier
	if not calm:
		for s: float in [_sr(0.9), _sr(5.3), s_freeze]:
			fx_at(s, "flash", BOLT, {"power": 2.0})
			sfx_at(s + 0.15, "sub_boom", -8.0)
