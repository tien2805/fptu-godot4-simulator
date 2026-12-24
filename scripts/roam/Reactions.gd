# File: res://scripts/roam/Reactions.gd
# How the world answers the player (Wave 8 stream world, spec 2026-11-17-waves-8-9-master-design.md section 10.1). A
# RoamExtras system, in story free roam and in KHÁM PHÁ CAMPUS alike. All lines go through the one shared bubble
# (PedestrianSpawner.request_line, its 4 s gap stays). Five parts:
#   1. Comments (2 Hz, one pedestrian at a time: the nearest standing or walking one within COMMENT_M): the pools of
#      Pedestrian.PED_LINES "c_*" by what the player is doing (context_kind: the bike passing within SPEED_NEAR_M above
#      SPEED_KMH, riding on a footway, holding the sầu riêng, holding the loa kẹo kéo, sprinting on campus, out at night
#      in the estate), or else a line about the bought outfit he wears (Outfits, at most every OUTFIT_S, two lines per
#      outfit in turn), or else one ambient line by zone at most every AMBIENT_S. The same pool waits SAME_KIND_S.
#   2. Snitches: with a star and no officer seeing the player, a near pedestrian that has seen the player for SNITCH_SEE_S
#      may point and shout a "c_snitch" line (SNITCH_CHANCE, once per SNITCH_GAP_S) and calls
#      WantedDirector.report_sighting(player): the search centre moves there. Never with Perks "no_snitch" on (the
#      outfit "Ninja chống nắng").
#   3. Phones out: a person knocked out or launched (4 Hz watch of the near pedestrians going down): each bystander
#      within FILM_M films (FILM_CHANCE, Pedestrian.film, instead of fleeing); CLIP_DELAY_S later a text from Phúc (story)
#      or a flash line (KHÁM PHÁ CAMPUS) from CLIP_LINES by the weapon in hand; the likes go to the stat clip_likes.
#   4. Horns: RoamTraffic.blocked (a vehicle waited RoamTraffic.BLOCKED_S behind the player or the bike): "Tránh ra coi!"
#      over it, once per HONK_GAP_S in the scene (stream sound plays the horn on the same signal).
#   5. Escape: WantedDirector.escaped (the stars ran out on their own; never WantedDirector.clear(), which a mission
#      start or community service calls) with no bust and not busy(): the card "CẮT ĐUÔI THÀNH CÔNG" and
#      Payouts.ESCAPE_PER_STAR per peak star (Progress.earn), at most once per Payouts.ESCAPE_GAP_S of the game's clock
#      (a static timestamp, so a FreeRoam rebuild does not reset it); the stat escapes. WantedDirector.busted: the stat
#      busts.
# Silent in a cinematic, a mission hold (HudSlots.quiet) and a story mission. No allocation in _process. The random rolls
# use rng (seeded; tests set it). No GameFX / StageManager / StoryDirector identifiers here.
class_name Reactions
extends Node

const COMMENT_S: float = 0.5
const WATCH_S: float = 0.25
const COMMENT_M: float = 8.0
const SPEED_NEAR_M: float = 6.0
const SPEED_KMH: float = 80.0
const AMBIENT_S: float = 40.0
const SAME_KIND_S: float = 8.0
const OUTFIT_S: float = 22.0
const K_OUTFIT: String = "c_outfit"
const SNITCH_SEE_S: float = 2.0
const SNITCH_CHANCE: float = 0.35
const SNITCH_GAP_S: float = 10.0
const SNITCH_M: float = 25.0
const FILM_M: float = 12.0
const FILM_CHANCE: float = 0.15
const FILM_S: float = 5.0
const CLIP_DELAY_S: float = 60.0
const HONK_GAP_S: float = 3.0
const HONK_LINE: String = "Tránh ra coi!"
const HONK_SHOW_S: float = 1.6
const CARD_S: float = 2.6
const CLIP_FROM: String = "Phúc"
const T_ESCAPE: String = "CẮT ĐUÔI THÀNH CÔNG · +%d Cóc Vàng mỗi sao"
const T_ESCAPE_PAY: String = "+%d Cóc Vàng (%d sao)"
## The clip texts by the weapon in hand at the knockout (%s: the likes, "2,3k").
const CLIP_LINES: Dictionary = {
	"durian": "Clip bạn ném sầu riêng được %s tim",
	"dep": "Clip dép bay của bạn lên xu hướng khu phố, %s tim",
	"loa": "Clip loa kẹo kéo của bạn làm cả xóm nhảy, %s tim",
	"punch": "Clip bạn tung cú đấm thần sầu được %s tim",
	"bike": "Clip bạn phóng xe ẩu bị đăng lên nhóm cư dân, %s tim",
	"other": "Có người quay bạn đăng lên mạng, được %s tim",
}

var roam: Node3D = null
var player: Node3D = null
var spawner: Node = null           # PedestrianSpawner (request_line, pedestrians(), zone_at)
var weapons: Node = null           # WeaponDirector (current slot)
var wanted: Node = null            # WantedDirector
var traffic: Node = null           # RoamTraffic
var rng := RandomNumberGenerator.new()
## Tests: every line asked for [kind, text shown or ""], every clip message, the escape cards (the last LOG_MAX each).
const LOG_MAX: int = 64
var said: Array = []
var clips: Array[String] = []
var cards: Array[String] = []
var honks: int = 0
var popup: PanelContainer = null
var honk_label: Label3D = null

var _t_comment: float = 0.0
var _t_watch: float = 0.0
var _clock: float = 0.0
var _amb_t: float = -1000.0
var _kind_t: Dictionary = {}       # kind -> clock of its last line
var _outfit_i: int = 0             # which of the outfit's two lines comes next
var _snitch_t: float = -1000.0
var _snitch_ped: Node3D = null
var _snitch_seen: float = 0.0
var _down: Dictionary = {}         # instance id -> the watch pass that last saw that pedestrian down
var _pass: int = 0
var _pending: Array = []           # [due clock, cause]
var _honk_t: float = -1000.0
var _honk_left: float = 0.0
var _card_left: float = 0.0
var _peak: int = 0
var _was_busted: bool = false
static var _escape_at: float = -100000.0   # now_s() of the last paid escape (static: survives FreeRoam rebuilds)
static var _skew_s: float = 0.0             # advance() moves the static clock too (tests)
var _ray: PhysicsRayQueryParameters3D = null


static func attach(r: Node3D) -> Node:
	if r == null or r.get("player") == null:
		return null
	var n := Reactions.new()
	n.name = "Reactions"
	r.add_child(n)
	n.setup({"roam": r, "player": r.get("player"), "spawner": r.get("pedestrians"), "weapons": r.get("weapons"),
		"wanted": r.get("wanted"), "traffic": r.get("traffic")})
	return n


## opts: roam, player, spawner, weapons, wanted, traffic (any may be null), seed.
func setup(opts: Dictionary) -> void:
	roam = opts.get("roam")
	player = opts.get("player")
	spawner = opts.get("spawner")
	weapons = opts.get("weapons")
	wanted = opts.get("wanted")
	traffic = opts.get("traffic")
	rng.seed = int(opts.get("seed", 1017))
	if wanted != null:
		wanted.connect("stars_changed", _on_stars_changed)
		wanted.connect("cleared", _on_cleared)
		if wanted.has_signal("escaped"):
			wanted.connect("escaped", _on_escaped)
		wanted.connect("busted", _on_busted)
	if traffic != null and traffic.has_signal("blocked"):
		traffic.connect("blocked", _on_blocked)
	_ray = PhysicsRayQueryParameters3D.new()
	_ray.collide_with_areas = false


func _process(delta: float) -> void:
	_clock += delta
	if _honk_left > 0.0:
		_honk_left -= delta
		if _honk_left <= 0.0 and honk_label != null:
			honk_label.visible = false
	if _card_left > 0.0:
		_card_left -= delta
		if (_card_left <= 0.0 or HudSlots.quiet()) and popup != null:
			_card_left = 0.0
			popup.visible = false
	_t_watch -= delta
	if _t_watch <= 0.0:
		_t_watch = WATCH_S
		watch_step()
	_t_comment -= delta
	if _t_comment <= 0.0:
		_t_comment = COMMENT_S
		comment_step(COMMENT_S)


## Tests move the clock instead of waiting.
func advance(secs: float) -> void:
	_clock += secs
	_skew_s += secs


## The clock of the escape cap: the game's run time in seconds (plus what tests advanced).
static func now_s() -> float:
	return float(Time.get_ticks_msec()) * 0.001 + _skew_s


func busy() -> bool:
	if HudSlots.quiet():
		return true
	if roam != null and is_instance_valid(roam):
		if roam.get("cine_player") != null:
			return true
		if roam.has_method("story_mission_active") and bool(roam.call("story_mission_active")):
			return true
	return false


# ---------------------------------------------------------------------------
# 1. Comments
# ---------------------------------------------------------------------------
## The pool for a situation (pure, for tests). s: mounted, bike_kmh, bike_dist (bike to the pedestrian), footway,
## slot ("durian" / "loa" / ...), sprinting, zone (PedWalkGraph.ZONE_*), night. "" = nothing special.
static func context_kind(s: Dictionary) -> String:
	var mounted: bool = bool(s.get("mounted", false))
	if mounted and float(s.get("bike_kmh", 0.0)) > SPEED_KMH and float(s.get("bike_dist", INF)) <= SPEED_NEAR_M:
		return "c_speed"
	if mounted and bool(s.get("footway", false)):
		return "c_footway"
	if not mounted:
		var slot: String = String(s.get("slot", ""))
		if slot == "durian":
			return "c_durian"
		if slot == "loa":
			return "c_loa"
		if bool(s.get("sprinting", false)) and int(s.get("zone", -1)) == PedWalkGraph.ZONE_CAMPUS:
			return "c_sprint"
	if bool(s.get("night", false)) and int(s.get("zone", -1)) == PedWalkGraph.ZONE_RESIDENTIAL:
		return "c_night"
	return ""


static func ambient_kind(zone: int) -> String:
	match zone:
		PedWalkGraph.ZONE_CAMPUS:
			return "c_amb_campus"
		PedWalkGraph.ZONE_RESIDENTIAL:
			return "c_amb_res"
	return "c_amb_road"


func _slot_name() -> String:
	if weapons == null or not is_instance_valid(weapons):
		return ""
	match int(weapons.get("current")):
		WeaponData.Slot.DURIAN:
			return "durian"
		WeaponData.Slot.LOA:
			return "loa"
		WeaponData.Slot.DEP:
			return "dep"
		WeaponData.Slot.UNARMED:
			return "punch"
	return "other"


func _mounted() -> bool:
	return roam != null and bool(roam.get("mounted"))


func _bike() -> Node3D:
	return roam.get("bike") as Node3D if roam != null else null


func _pos() -> Vector3:
	if _mounted() and _bike() != null:
		return _bike().global_position
	return player.global_position if player != null else Vector3.ZERO


func _night() -> bool:
	return roam != null and String(roam.get("tod_preset")) == "night"


## The bike over a footway (the ray under it hits the "Footways" mesh's collider).
func _on_footway() -> bool:
	var b: Node3D = _bike()
	if b == null or not b.is_inside_tree():
		return false
	_ray.from = b.global_position + Vector3(0.0, 1.0, 0.0)
	_ray.to = b.global_position - Vector3(0.0, 2.0, 0.0)
	_ray.exclude = [(b as CollisionObject3D).get_rid()] if b is CollisionObject3D else []
	var hit: Dictionary = b.get_world_3d().direct_space_state.intersect_ray(_ray)
	if hit.is_empty():
		return false
	var c: Object = hit.get("collider")
	return c is Node and (c as Node).get_parent() != null and String((c as Node).get_parent().name).begins_with("Footways")


func _near_peds(p: Vector3, r: float) -> Array:
	var out: Array = []
	if spawner == null or not is_instance_valid(spawner):
		return out
	for v: Variant in spawner.call("pedestrians"):
		if not is_instance_valid(v):
			continue
		var ped: Pedestrian = v as Pedestrian
		if ped == null or not ped.is_inside_tree() or ped.lod_far:
			continue
		var d: float = Vector2(ped.global_position.x - p.x, ped.global_position.z - p.z).length()
		if d <= r:
			out.append([d, ped])
	out.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	return out


## The 2 Hz step (tests call it): a snitch first, else one comment.
func comment_step(dt: float = COMMENT_S) -> void:
	if player == null or spawner == null or busy():
		_snitch_ped = null
		return
	var p: Vector3 = _pos()
	if _snitch_step(p, dt):
		return
	var near: Array = _near_peds(p, COMMENT_M)
	var ped: Pedestrian = null
	var d: float = INF
	for e: Array in near:
		var q: Pedestrian = e[1]
		if q.can_react_emote():
			ped = q
			d = float(e[0])
			break
	if ped == null:
		return
	var zone: int = int(spawner.call("zone_at", p))
	var kind: String = context_kind({"mounted": _mounted(), "bike_kmh": float(_bike().get("current_speed_ms")) * 3.6 if _bike() else 0.0,
		"bike_dist": d, "footway": _mounted() and _on_footway(), "slot": _slot_name(), "zone": zone, "night": _night(),
		"sprinting": not _mounted() and bool(player.get("is_sprinting"))})
	if kind == "" and not _mounted() and _clock - float(_kind_t.get(K_OUTFIT, -1000.0)) >= OUTFIT_S:
		var text: String = Outfits.line(Outfits.current(), _outfit_i)
		if text != "":
			if _say(ped, K_OUTFIT, text):
				_kind_t[K_OUTFIT] = _clock
				_outfit_i += 1
			return
	if kind == "":
		if _clock - _amb_t < AMBIENT_S:
			return
		kind = ambient_kind(zone)
	if _clock - float(_kind_t.get(kind, -1000.0)) < SAME_KIND_S:
		return
	if _say(ped, kind):
		_kind_t[kind] = _clock
		if kind.begins_with("c_amb"):
			_amb_t = _clock


## text: a line that is not in Pedestrian.PED_LINES (an outfit's): the shared bubble is asked for with an ambient pool, so
## its gap and its place hold, then shows the text instead.
func _say(ped: Node3D, kind: String, text: String = "") -> bool:
	var ok: Variant = spawner.call("request_line", ped, kind if text == "" else "c_amb_road")
	var shown: bool = ok is bool and bool(ok)
	if shown and text != "" and spawner.get("_bubble"):
		(spawner.get("_bubble") as Label3D).text = text
	said.append([kind, String((spawner.get("_bubble") as Label3D).text) if shown and spawner.get("_bubble") else ""])
	if said.size() > LOG_MAX:
		said.remove_at(0)
	return shown


# ---------------------------------------------------------------------------
# 2. Snitches
# ---------------------------------------------------------------------------
func _snitch_step(p: Vector3, dt: float) -> bool:
	if wanted == null or not is_instance_valid(wanted) or int(wanted.get("stars")) <= 0 or bool(wanted.get("seen")) \
			or String(wanted.get("state")) != "free" or Perks.on("no_snitch"):
		_snitch_ped = null
		_snitch_seen = 0.0
		return false
	if _snitch_ped == null or not is_instance_valid(_snitch_ped) or (_snitch_ped as Pedestrian).is_down() \
			or _snitch_ped.global_position.distance_to(p) > SNITCH_M:
		_snitch_ped = null
		_snitch_seen = 0.0
		for e: Array in _near_peds(p, SNITCH_M):
			if (e[1] as Pedestrian).can_react_emote():
				_snitch_ped = e[1]
				break
		if _snitch_ped == null:
			return false
	if not _sees(_snitch_ped, p):
		_snitch_seen = 0.0
		return false
	_snitch_seen += dt
	if _snitch_seen < SNITCH_SEE_S or _clock - _snitch_t < SNITCH_GAP_S:
		return false
	_snitch_seen = 0.0
	if rng.randf() >= SNITCH_CHANCE:
		_snitch_t = _clock - SNITCH_GAP_S * 0.5   # a failed roll waits half the gap
		return false
	return snitch(_snitch_ped as Pedestrian, p)


## The pedestrian points, shouts a snitch line and reports the player at p (tests call it).
func snitch(ped: Pedestrian, p: Vector3) -> bool:
	_snitch_t = _clock
	ped.react_emote("shout", p, 1.6)
	_say(ped, "c_snitch")
	if wanted != null and wanted.has_method("report_sighting"):
		wanted.call("report_sighting", p)
	return true


func _sees(ped: Node3D, p: Vector3) -> bool:
	if not ped.is_inside_tree():
		return false
	_ray.from = ped.global_position + Vector3(0.0, 1.6, 0.0)
	_ray.to = p + Vector3(0.0, 1.2, 0.0)
	var ex: Array[RID] = []
	for b: Variant in [ped, player, _bike()]:
		if b is CollisionObject3D:
			ex.append((b as CollisionObject3D).get_rid())
	_ray.exclude = ex
	return ped.get_world_3d().direct_space_state.intersect_ray(_ray).is_empty()


# ---------------------------------------------------------------------------
# 3. Phones out, and the clip text a minute later
# ---------------------------------------------------------------------------
## The 4 Hz step (tests call it): who went down since the last step, and the clip messages that are due.
func watch_step() -> void:
	if not _pending.is_empty() and _clock >= float(_pending[0][0]) and not busy():
		var e: Array = _pending.pop_front()
		send_clip(String(e[1]))
	if spawner == null or not is_instance_valid(spawner) or player == null:
		return
	var p: Vector3 = _pos()
	_pass += 1
	var n_down: int = 0
	for v: Variant in spawner.call("pedestrians"):
		if not is_instance_valid(v):
			continue
		var ped: Pedestrian = v as Pedestrian
		if ped == null:
			continue
		var id: int = ped.get_instance_id()
		var down: bool = ped.is_down() and (ped.state == Pedestrian.State.KNOCKED_OUT or ped.state == Pedestrian.State.LAUNCHED)
		if down:
			n_down += 1
			if not _down.has(id) and ped.global_position.distance_to(p) <= 60.0:
				knocked(ped)
			_down[id] = _pass
		elif _down.has(id):
			_down.erase(id)
	if _down.size() > n_down:   # pedestrians freed while down: forget them (bounded)
		for id: Variant in _down.keys():
			if int(_down[id]) != _pass:
				_down.erase(id)


## Someone was knocked out or launched: the bystanders within FILM_M film (FILM_CHANCE each); when one did, the clip
## message is queued. Returns how many film.
func knocked(victim: Node3D, cause: String = "") -> int:
	if cause == "":
		cause = "bike" if _mounted() else _slot_name()
	var n: int = 0
	for e: Array in _near_peds(victim.global_position, FILM_M):
		var ped: Pedestrian = e[1]
		if ped == victim or ped.is_down():
			continue
		if rng.randf() < FILM_CHANCE and ped.film(victim.global_position, FILM_S):
			n += 1
	if n > 0 and _pending.size() < 3:
		_pending.append([_clock + CLIP_DELAY_S, cause])
	return n


## "2,3k" above a thousand.
static func likes_text(n: int) -> String:
	if n >= 1000:
		return ("%.1f" % (float(n) / 1000.0)).replace(".", ",") + "k"
	return str(n)


func send_clip(cause: String) -> String:
	var likes: int = rng.randi_range(300, 5000)
	var text: String = String(CLIP_LINES.get(cause, CLIP_LINES["other"])) % likes_text(likes)
	Progress.add_stat("clip_likes", float(likes))
	clips.append(text)
	if clips.size() > LOG_MAX:
		clips.remove_at(0)
	var sr: Node = roam.get("story_roam") as Node if roam != null else null
	var sd: Node = get_node_or_null("/root/StoryDirector")
	if sr != null and sd != null and bool(sd.get("active")):
		sd.call("add_text", CLIP_FROM, text)
	elif roam != null and roam.has_method("flash_hint"):
		roam.call("flash_hint", text)
	return text


# ---------------------------------------------------------------------------
# 4. Horns
# ---------------------------------------------------------------------------
func _on_blocked(index: int, _secs: float) -> void:
	if _clock - _honk_t < HONK_GAP_S or traffic == null:
		return
	var vs: Array = traffic.get("vehicles")
	if index < 0 or index >= vs.size():
		return
	var body: Node3D = vs[index].body
	if body == null or not body.is_inside_tree():
		return
	_honk_t = _clock
	honks += 1
	if honk_label == null:
		honk_label = Label3D.new()
		honk_label.name = "HonkLine"
		honk_label.text = HONK_LINE
		honk_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		honk_label.font_size = 48
		honk_label.pixel_size = 0.006
		honk_label.outline_size = 12
		honk_label.modulate = Color("#FFE066")
		honk_label.outline_modulate = Color("#1B0F33")
		honk_label.no_depth_test = true
		add_child(honk_label)
	honk_label.global_position = body.global_position + Vector3(0.0, 2.4, 0.0)
	honk_label.visible = true
	_honk_left = HONK_SHOW_S


# ---------------------------------------------------------------------------
# 5. Escape and busts
# ---------------------------------------------------------------------------
func _on_stars_changed(stars: int) -> void:
	if stars > 0 and _peak == 0:
		_was_busted = false
	_peak = maxi(_peak, stars)


func _on_busted(_catcher: String = "") -> void:
	_was_busted = true
	Progress.add_stat("busts", 1.0)


## Any end of the stars (an escape or clear()): forgets the peak and the bust. Pays nothing (see _on_escaped).
func _on_cleared() -> void:
	_peak = 0
	_was_busted = false


## The escape (WantedDirector.escaped, sent before cleared): pays ESCAPE_PER_STAR per peak star once per ESCAPE_GAP_S,
## shows the card. Nothing after a bust or while busy() (a cinematic, a mission hold, a story mission). Returns the
## Cóc Vàng paid.
func _on_escaped(peak: int = 0) -> int:
	var pk: int = maxi(peak, _peak)
	if pk <= 0 or _was_busted or busy():
		return 0
	if now_s() - _escape_at < Payouts.ESCAPE_GAP_S:
		return 0
	_escape_at = now_s()
	var cv: int = Payouts.ESCAPE_PER_STAR * pk
	Progress.add_stat("escapes", 1.0)
	Progress.earn(cv, "cắt đuôi")
	var text: String = (T_ESCAPE % Payouts.ESCAPE_PER_STAR) + "
" + (T_ESCAPE_PAY % [cv, pk])
	cards.append(text)
	if cards.size() > LOG_MAX:
		cards.remove_at(0)
	_show_card(text)
	return cv


func _show_card(text: String) -> void:
	var hud: Node = roam.get("hud") as Node if roam != null else null
	if hud == null:
		return
	if popup == null:
		popup = PanelContainer.new()
		popup.name = "EscapeCard"
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.1, 0.05, 0.2, 0.92)
		sb.border_color = Color("#3FF2FF")
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(10)
		sb.content_margin_left = 22.0
		sb.content_margin_right = 22.0
		sb.content_margin_top = 12.0
		sb.content_margin_bottom = 12.0
		popup.add_theme_stylebox_override("panel", sb)
		popup.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l := Label.new()
		l.name = "Text"
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 20)
		l.add_theme_color_override("font_color", Color("#F4F1FF"))
		l.add_theme_color_override("font_outline_color", Color("#1B0F33"))
		l.add_theme_constant_override("outline_size", 3)
		popup.add_child(l)
		hud.add_child(popup)
	(popup.get_node("Text") as Label).text = text
	popup.reset_size()
	var vp: Vector2 = popup.get_viewport_rect().size
	popup.position = Vector2((vp.x - popup.size.x) * 0.5, vp.y * 0.2)
	popup.visible = true
	_card_left = CARD_S
