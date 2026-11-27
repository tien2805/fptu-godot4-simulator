# File: res://scripts/story/missions/MissionFight.gd
# The Phase B story brawls on MeleeFight (spec B-D1 / B-D2, B-D5 beat 5, B-D7 beat 6), forced unarmed:
#   d1  three couriers (Mũ Đỏ, Mũ Xanh, Mũ Vàng) at the west gate, start line "Gét gô!";
#   d4  sheep-masked clones in two waves in front of the canteen, Cừu Dolly joins the second and flees at 30 % HP (Wave 10:
#       one clone of the second is "armed" with a tray: every swing red, he drops it when dazed or thrown);
#   d2  (Phase C, spec C-D6 beat 6 / C-D4) Sói Xám alone on the bank under the Rạch Hầm bridge: the soi_xam mini-boss
#       archetype (fast 4-hit chains, LED-eye glow before every attack, a howl buff at 50 %, the boss bar).
# The player and the enemies stand around the beat's anchor (free spots). MeleeFight `won` = done (the beat's "after"
# cinematic follows), `lost` (the player down) = fail "TOANG!"; retry() = MeleeFight.retry() from its checkpoint (the
# wave in progress, full HP); abort() stops the fight.
# Wave 2 (plan 2026-10-29-w2-early.md Task 6): d1 and d4 get an ArenaDressing (parked bikes and a vendor table to slam
# into, helmets and lids / trays and chairs on the floor through the MeleeFight "props" option; d4: [E] flips a canteen
# table, food throwers in wave 2) and one escalation beat each: d1 calls in reinforcements (two more couriers on Thường,
# one on Dễ, a preview cut on them), d4 turns into the food fight at wave 2.
class_name MissionFight
extends StoryMission

const RING_M: float = 5.5
const T_DOWN: String = "Bị hạ đo ván rồi!"
const D1_LINE: String = "Gét gô!"
const D4_LINE: String = "Bầy cừu xông lên!"
const D2_LINE: String = "Đầu đàn thì sao? Vào đây!"
const D1_BACKUP_LINE: String = "Gọi thêm anh em! Mũ Tím, Mũ Cam, vô!"

var fight: MeleeFight
var centre: Vector3 = Vector3.ZERO
var kind: String = "d1"
var arena: ArenaDressing
var escalated: bool = false
var _tuned_easy: bool = false          # the difficulty the waves are tuned for (see _reset)


## W5 sloppy-bot tuning (tests/sim_story_brawls.gd, plan 2026-11-03-w5-complete.md T5), per fight kind:
## [enemy damage factor Thường, Dễ, enemy HP factor Thường, Dễ]. Only these story brawls read it; the archetypes stay
## shared (Day 5 / Day 7 duels, the side Vovinam fights).
## Wave 7 (T5, the same harness, 12 seeds, after the input fixes and CombatData.PRESSURE / HEAVY_MIX): d1's Thường damage
## 0.8 -> 1.0 (0.58 fails with 0.8, 1.5 with 1.0) and d2's 1.15 -> 1.6, HP 1.3 -> 1.5 (Sói Xám is a boss: no heavy mix;
## 1.35 / 1.3 left him at 0.5 fails, as before the wave; 1.6 / 1.5: 1.17 over 24 seeds).
const TUNE: Dictionary = {"d1": [1.0, 0.6, 1.0, 0.9], "d4": [0.65, 0.5, 0.9, 0.8], "d2": [1.6, 1.0, 1.5, 1.0]}
## wave8 perks-on balance: the fight kinds whose heavy hits count in hits (MeleeEnemy stats "heavy_in_hits"): Sói
## Xám's red-ring heavies take the same share of the bar with any perk, as MissionBossDark's lunge does, so Bụng thép,
## Sườn bì chả and Bún bò help against his light hits only. Thường, sloppy bot, 32 seeds, every perk on: 0.69 fails
## with the heavies scaled like any hit (under the 0.7 floor), 1.41 counted in hits; perks off 1.92 over 24 seeds.
const HEAVY_IN_HITS: Array[String] = ["d2"]
## Per-archetype stat overrides in a fight kind (both difficulties): Dolly's 0.2 s tell, 45 % side-steps and 3-hit chains
## every 0.5-1.2 s (next to two clones and the food throwers) stalled the sloppy bot at wave 2 of the canteen brawl.
## Wave 10 fight2: the canteen's armed clone swings a tray (the archetype's own is a street stool).
const TUNE_FOE: Dictionary = {"d4": {"dolly": {"windup": 0.25, "dodge_chance": 0.35, "chain": 2, "cooldown": Vector2(0.8, 1.6)},
	"armed": {"prop": "tray"}}}
## Wave 7 (plan 2026-11-17-w7-input.md T5): a fight kind's own enemy pressure, in place of the difficulty's
## (CombatData.PRESSURE / HEAVY_MIX): "tempo" = [Thường, Dễ] factor on the enemies' think and cooldown times, "heavy_mix"
## false = their heavy_chance as written. The canteen food fight sits on a cliff with the sloppy bot: a knock-down there
## is followed by buns it cannot guard, and the full Thường pressure took it from 0.75 to 2.3-3.5 fails with runs of 7-8.
const TUNE_PRESSURE: Dictionary = {"d4": {"tempo": [0.9, 1.0], "heavy_mix": false}}


## The spawn opts' "stats" (light / heavy damage scaled) and "hp_scale" for an archetype in this fight kind.
static func tuned(fight_kind: String, arch: String) -> Dictionary:
	var t: Array = TUNE.get(fight_kind, [1.0, 1.0, 1.0, 1.0])
	var a: Dictionary = CombatData.archetype(arch)
	var k: float = float(Difficulty.pick(t[0], t[1]))
	var st: Dictionary = {"light_dmg": float(a["light_dmg"]) * k, "heavy_dmg": float(a["heavy_dmg"]) * k}
	st.merge((TUNE_FOE.get(fight_kind, {}) as Dictionary).get(arch, {}), true)
	var tp: Dictionary = TUNE_PRESSURE.get(fight_kind, {})
	if tp.has("tempo"):
		st["tempo"] = float(Difficulty.pick((tp["tempo"] as Array)[0], (tp["tempo"] as Array)[1]))
	if tp.has("heavy_mix"):
		st["heavy_mix"] = bool(tp["heavy_mix"])
	if fight_kind in HEAVY_IN_HITS:
		st["heavy_in_hits"] = true
	return {"stats": st, "hp_scale": float(Difficulty.pick(t[2], t[3]))}


## Reinforcements of the d1 escalation (Thường 2, Dễ 1).
static func d1_backup() -> int:
	return int(Difficulty.pick(2, 1))


## Fight centre: opts "centre" (Vector3, tests / StoryRoam: the beat anchor), else the player's spot.
func _start() -> void:
	kind = String(beat.get("fight", "d1"))
	_tuned_easy = Difficulty.easy
	var c: Variant = opts.get("centre", null)
	centre = c if c is Vector3 else (player.global_position if player else Vector3.ZERO)
	var face: Variant = opts.get("face", null)
	var yaw: float = float(face) if face != null else (player.facing_yaw() if player else 0.0)
	teleport_player(free_spot(centre), yaw)
	fight = MeleeFight.new()
	fight.name = "Fight"
	add_child(fight)
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var props: Array = ArenaDressing.props_for(kind, centre, fwd) if kind in ["d1", "d4"] else []
	for pd: Dictionary in props:
		pd["at"] = _floor(free_spot(pd["at"], 3))
	fight.setup({"roam": roam, "force_unarmed": true, "max_attackers": 2, "auto_checkpoint": true,
		"start_line": {"d1": D1_LINE, "d2": D2_LINE}.get(kind, D4_LINE), "seed": int(opts.get("seed", 11)), "props": props,
		"street_spots": false})   # Wave 10 fight2: the story arenas have their own objects (ArenaDressing)
	if kind in ["d1", "d4"]:
		arena = ArenaDressing.new()
		add_child(arena)
		arena.setup(kind, self, fight, centre, fwd)
	if kind == "d2":
		fight.add_wave(_ring([["soi_xam", "soi_xam", "Sói Xám"]], fwd))
	elif kind == "d1":
		fight.add_wave(_ring([["courier", "courier_do", "Mũ Đỏ"], ["courier", "courier_xanh", "Mũ Xanh"],
			["courier", "courier_vang", "Mũ Vàng"]], fwd))
		var backup: Array = [["courier", "courier_xanh", "Mũ Tím"], ["courier", "courier_vang", "Mũ Cam"]]
		fight.add_wave(_ring(backup.slice(0, d1_backup()), -fwd))
	else:
		fight.add_wave(_ring([["clone", "clone_masked", "Nhân bản"], ["clone", "clone_masked", "Nhân bản"],
			["clone", "clone_masked", "Nhân bản"], ["clone", "clone_masked", "Nhân bản"]], fwd))
		fight.add_wave(_ring([["dolly", "dolly", "Cừu Dolly"], ["armed", "clone_masked", "Nhân bản"],   # Wave 10: one with a tray
			["clone", "clone_masked", "Nhân bản"]], fwd))
	fight.won.connect(_on_won)
	fight.lost.connect(_on_lost)
	fight.wave_started.connect(_on_wave)
	fight.enemy_ko.connect(func(_e: MeleeEnemy) -> void: add_stat("ko"))   # Wave 3 ranks
	fight.wave_started.connect(func(_i: int) -> void: mark_ko_checkpoint())   # Wave 3 ranks: the wave checkpoint
	fight.start()
	set_info(_info())


## Spawns spread on an arc in front of the player: [archetype, cast id, label] each.
func _ring(list: Array, fwd: Vector3) -> Array:
	var out: Array = []
	var n: int = list.size()
	for i: int in n:
		var a: float = (float(i) - float(n - 1) * 0.5) * 0.7
		var dir: Vector3 = fwd.rotated(Vector3.UP, a)
		var at: Vector3 = free_spot(centre + dir * RING_M, 4)
		var cast_id: String = String(list[i][1])
		var o: Dictionary = {"label": String(list[i][2]), "body_fn": func(_look: Dictionary) -> Node3D: return StoryCast.build(cast_id),
			"seed": 100 + i}
		o.merge(tuned(kind, String(list[i][0])))
		out.append({"archetype": String(list[i][0]), "at": at, "opts": o})
	return out


func _info() -> String:
	if fight == null:
		return ""
	return "Đợt %d/%d · Còn %d đối thủ" % [fight.wave + 1, fight.waves.size(), fight.alive().size()]


func _floor(p: Vector3) -> Vector3:
	return Vector3(p.x, ground_y(p), p.z)


## The escalation beat at wave 2: d1 reinforcements (a line, a preview cut), d4 the food fight. Every enemy's slam into a
## table splashes soup (ArenaDressing.on_slammed).
func _on_wave(i: int) -> void:
	if arena:
		for e: Variant in fight.enemies:
			var me: MeleeEnemy = e
			if not me.slammed.is_connected(arena.on_slammed):
				me.slammed.connect(arena.on_slammed)
	if i < 1 or escalated:
		return
	escalated = true
	if kind == "d1":
		popup(D1_BACKUP_LINE, 2.2, WARN)
		cues_played.append("backup")
		var first: Variant = fight.enemies[0] if not fight.enemies.is_empty() else null
		var d: CameraDirector = CameraDirector.live()
		if first != null and d != null and (first as Node3D).is_inside_tree():
			d.preview_cut(first as Node3D, 0.6)
		if arena:
			arena.cuts += 1
	elif kind == "d4" and arena:
		arena.start_food_fight()


func _tick(dt: float) -> void:
	if arena:
		arena.tick(dt)
		if kind == "d4" and arena.flip_target() >= 0:
			set_prompt(ArenaDressing.T_FLIP)
		else:
			set_prompt("")
	if fight and int(clock * 10.0) % 3 == 0:
		set_info(_info())


func _unhandled_input(event: InputEvent) -> void:
	if state != "running" or arena == null or not (event is InputEventKey):
		return
	var k: InputEventKey = event
	if k.pressed and not k.echo and k.physical_keycode == KEY_E and arena.try_flip():
		get_viewport().set_input_as_handled()


func _on_won() -> void:
	var info: Dictionary = {"ko": fight.ko_total}
	if fight.combat:
		info["best_flow"] = fight.combat.flow.best   # Wave 10 fight2: the rank card's "Chuỗi tốt nhất" line (weight 0)
	finish(info)


func _on_lost() -> void:
	fail(T_DOWN)


func _reset() -> void:
	if arena:
		arena.reset()
	if fight and Difficulty.easy != _tuned_easy:
		# Wave 7: the fail card can switch to Chế độ Dễ and retry. The waves were tuned for the difficulty the fight
		# started on, so tune them again for the retry (it used to apply only from the next mission).
		_tuned_easy = Difficulty.easy
		for w: Variant in fight.waves:
			for s: Variant in (w as Array):
				var d: Dictionary = s
				(d["opts"] as Dictionary).merge(tuned(kind, String(d.get("archetype", ""))), true)
	if fight:
		fight.retry()
	if fight and fight.wave < 1:
		escalated = false
	elif fight and kind == "d4" and arena:
		arena.start_food_fight()   # retry from the food-fight wave: the throwers are back


func _cleanup() -> void:
	if arena and is_instance_valid(arena):
		arena.stop_food_fight()
		arena.queue_free()
	arena = null
	if fight and is_instance_valid(fight):
		fight.stop()
		fight.queue_free()
	fight = null
