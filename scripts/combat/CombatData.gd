# File: res://scripts/combat/CombatData.gd
# Story Phase B unarmed Vovinam combat (spec 2026-10-25-story-phase-b-days-1-4-design.md, B-D1 / B-D2): every number of the
# player's moves and the melee enemies, the archetype table (courier / clone / dolly; Phase C: soi_xam), the game texts, the
# code-pose library laid over the rigged bodies by CombatPose (the Phase C "sw_*" staff / katana poses live in SwordData),
# and play_clip() (a Quaternius pack clip fitted to a gameplay duration so its impact frame lands on the move's hit time).
# Times are game seconds (Engine.time_scale applies) unless named "real".
# Plain text only in the strings below (owner rule 2026-10-25: no emoji or decorative symbols; key glyphs in hints only).
class_name CombatData
extends RefCounted

# ----- player -----
const PLAYER_HP: float = 100.0
const REGEN_DELAY: float = 4.0           # no damage for 4 s -> regenerate
const REGEN_RATE: float = 10.0           # HP per second
const COMBO_GRACE: float = 0.5           # next light press this long after a move ends continues the combo
const CHAIN_AFTER_HIT: float = 0.06      # a queued light / heavy starts this long after the impact
const LUNGE_MAX: float = 1.2             # m: an attack steps toward (and follows) a target out of reach, per move
## Wave 8 (spec 16.6) dash-in: the opener on a locked target farther than reach + DASH_GAP_M slides at DASH_SPEED for up
## to DASH_MAX_S (the move's clock waits, so its hit frame comes that much later); dash and lunge DASH_TOTAL_M at most.
const DASH_GAP_M: float = 0.9
const DASH_SPEED: float = 12.0
const DASH_MAX_S: float = 0.2
const DASH_TOTAL_M: float = 4.0
const LUNGE_DECEL: float = 18.0          # = ThirdPersonController.DECEL (impulse v0 = sqrt(2 * decel * d))
## Wave 8 (spec 16.5 batch 2): the clips are the library's jab / cross / hook (AnimLibrary.SWAP); from / hit_at are the
## fallback pack clips' (Punch_Left, Punch_Right, Sword_Slash), the library clips fit with their own (AnimLibrary.CLIPS).
const LIGHT: Array[Dictionary] = [
	{"id": "jab", "clip": "jab", "from": 0.25, "hit_at": 0.57, "dur": 0.34, "hit": 0.18, "dmg": 8.0, "stagger": 16.0, "reach": 1.5, "half_deg": 60.0, "push": 0.25},
	{"id": "cross", "clip": "cross", "from": 0.25, "hit_at": 0.57, "dur": 0.38, "hit": 0.20, "dmg": 10.0, "stagger": 20.0, "reach": 1.5, "half_deg": 60.0, "push": 0.3},
	{"id": "elbow", "clip": "hook", "from": 0.2, "hit_at": 0.5, "dur": 0.50, "hit": 0.24, "dmg": 14.0, "stagger": 30.0, "reach": 1.4, "half_deg": 60.0, "push": 0.6},
]
## Đá tạt: sweeping roundhouse, hits every enemy in its arc, breaks blocks.
const HEAVY: Dictionary = {"id": "heavy", "clip": "kick", "from": 0.1, "hit_at": 0.5, "dur": 0.72, "hit": 0.36, "dmg": 18.0, "stagger": 40.0,
	"reach": 2.0, "half_deg": 70.0, "push": 1.2, "breaks_block": true}
## Automatic counter-strike of a perfect block (lands at once on the attacker).
const COUNTER: Dictionary = {"id": "counter", "clip": "punch", "from": 0.4, "hit_at": 0.57, "dur": 0.4, "hit": 0.06, "dmg": 12.0, "stagger": 45.0,
	"push": 0.8, "stun": 0.6}
const SPEED_CAP: Dictionary = {"light": 0.8, "heavy": 0.4, "counter": 0.4, "finisher": 0.0, "hitstun": 0.4, "block": 1.2, "down": 0.0}
## The perfect block (counter) window: block pressed at most this long before the hit lands. Wave 7 (plan
## 2026-11-17-w7-input.md): 0.3 s on Thường and 0.4 s on Dễ (it was 0.2 s for both, on a 0.38-0.45 s tell with no cue);
## read it through perfect_block_s(). The gold counter cue opens with this window (PlayerCombat.cue_enemy).
const PERFECT_BLOCK_S: float = 0.3
const PERFECT_BLOCK_EASY_S: float = 0.4
## Q must have been up this long for a press to arm the perfect window (no mashing). Wave 7 fix round (review item 7):
## 0.25 -> 0.3 s, as long as the Thường window, so tapping Q in a rhythm does not counter light hits without reading them.
const BLOCK_REARM_S: float = 0.3
const HITSTUN_S: float = 0.35
const HEAVY_KNOCK_POWER: float = 3.0     # an unblockable heavy knocks the player down (ThirdPersonController.knock_down)
const DODGE_HOSTILE_M: float = 6.0       # Space dodge-rolls when a hostile is this close (jumps otherwise)
const DODGE_S: float = 0.5
const DODGE_SPEED: float = 6.5
const DODGE_IFRAMES: float = 0.35
const DODGE_COOLDOWN: float = 0.15       # after the roll ends
const DODGE_COOLDOWN_ARMED: float = 0.35 # ... with a weapon in the hand (Wave 7: chained rolls are no shield in a gunfight)
## Wave 7 input rules (plan 2026-11-17-w7-input.md): a press the state cannot take yet is kept this long and comes out on
## the first frame that can take it (an attack: after a roll, a flinch, a finisher or a throw; a roll: also after the
## cooldown and on landing). The roll waits longer because its wait includes the cooldown and the whole flinch (HITSTUN_S
## plus a frame or two: a dodge pressed on the frame of the hit still rolls out of the flinch).
const INPUT_BUFFER_S: float = 0.2
const DODGE_BUFFER_S: float = 0.4
const LOCK_RANGE: float = 7.0
const LOCK_HALF_DEG: float = 75.0
const LOCK_CLOSE: float = 2.5            # fallback: anyone this close, any direction
const FINISHER_RANGE: float = 2.2
const FINISHER_S: float = 1.0
const FINISHER_IMPACT: float = 0.35
const FINISHER_DMG: float = 35.0         # archetypes whose finisher does not knock out (Dolly)
const SLOWMO_SCALE: float = 0.3
const SLOWMO_REAL_S: float = 0.3
## Wave 10 fight2 (spec 16.5): the flow takedown ([E] with the FlowMeter full, on a foe who is up within FINISHER_RANGE):
## a kick that knocks him out at FLOW_IMPACT, FLOW_S in all (invulnerable, as the finisher).
const FLOW_S: float = 0.55
const FLOW_IMPACT: float = 0.2
## ... the ground finisher ([E] on a foe lying after a knock-down, within FINISHER_RANGE; once per knock-down): GROUND_S
## long, the impact at GROUND_IMPACT: a knockout under GROUND_KO_FRAC of his HP (not a boss, nor a foe a finisher does not
## knock out), else GROUND_DMG. He stays down until it lands: the last foe no longer makes the player wait for his get-up.
## A boss is the ground finisher's on Dễ only (MeleeEnemy.can_be_grounded).
const GROUND_S: float = 0.8
const GROUND_IMPACT: float = 0.45
const GROUND_KO_FRAC: float = 0.4
const GROUND_DMG: float = 30.0
## Pedestrians / officers in free roam (Phase W rules, W-D3): the unarmed reach and arc, combo window.
const PED_REACH: float = 1.6
const PED_HALF_DEG: float = 50.0
const PED_COMBO_S: float = 1.5

# ----- enemies -----
const TELEGRAPH_S: float = 0.5
const DAZE_S: float = 2.5
const STAGGER_S: float = 0.4
const GUARD_BREAK_S: float = 0.8
const KNOCKDOWN_LIE_S: float = 1.2
const GETUP_S: float = 0.9
const FLEE_S: float = 3.0
const STAGGER_DECAY_DELAY: float = 1.5
const STAGGER_DECAY: float = 15.0        # per second
const BLOCKED_RECOVER_ADD: float = 0.35
const BLOCK_CHIP_STAGGER: float = 4.0
const ENGAGE_TIMEOUT: float = 3.0
## Light attacks are read from a wind-up pose (jab_windup_r / _l) held over the whole WINDUP: the tell starts `windup` +
## ENEMY_LIGHT.hit before the impact (0.38-0.45 s with the archetype windups below; CHAIN_WINDUP for a chained punch).
const CHAIN_WINDUP: float = 0.2
const HELD_MAX_S: float = 1.5            # an enemy held for a finisher that never lands is let go
const STUCK_S: float = 4.0               # wedged / off the ring this long (or fallen 1 s): back to its spawn point
const FALL_BELOW_M: float = 3.0          # this far below its spawn point = fallen
const LEASH_M: float = 35.0              # this far from the player = lost
const RESPAWN_MAX: int = 2               # then it counts as knocked out
const ENEMY_RADIUS: float = 0.3
const ENEMY_HEIGHT: float = 1.7
const SEPARATION_M: float = 1.3
const KO_STARS_S: float = 5.0
## Wave 7 balance (plan 2026-11-17-w7-input.md T5). The input fixes (the kept roll, the 0.3 s counter window, the guard
## held through a counter-strike) make the player's defence more reliable: with them the sloppy bot's fails on Thường fell
## under the 1-3 band in every melee fight. The answer is enemy pressure, not undoing the fixes: on Thường every melee
## enemy takes less time between its attacks (its think interval and its cooldown after an attack x PRESSURE.x). Dễ keeps
## the old times (PRESSURE.y = 1). MeleeEnemy reads pressure_k() where it rolls those two times.
const PRESSURE: Vector2 = Vector2(0.8, 1.0)   # Thường, Dễ
## ... and its attacks are red heavies more often (heavy_chance x HEAVY_MIX.x, at most HEAVY_MIX_CAP): the counter cue makes
## light attacks easy to answer, a heavy still needs the roll.
const HEAVY_MIX: Vector2 = Vector2(1.5, 1.0)  # Thường, Dễ
const HEAVY_MIX_CAP: float = 0.55
const ENEMY_LIGHT: Dictionary = {"clip": "punch", "from": 0.25, "hit_at": 0.57, "dur": 0.45, "hit": 0.18}
const ENEMY_LIGHT_ALT: Dictionary = {"clip": "punch_l", "from": 0.25, "hit_at": 0.57, "dur": 0.45, "hit": 0.18}
const ENEMY_HEAVY: Dictionary = {"clip": "kick", "from": 0.15, "hit_at": 0.5, "dur": 0.6, "hit": 0.2}
## Wave 10 fight2: the armed foe's overhead swing (after the 0.5 s red telegraph, like any heavy) and the thrower's lob
## (the slipper leaves his hand at "hit").
const ENEMY_PROP: Dictionary = {"clip": "chop", "from": 0.1, "hit_at": 0.5, "dur": 0.6, "hit": 0.2}
## Wave 11 (spec 16.7): the brute's grab, behind the 0.5 s red telegraph (never blocked, roll out of it): it holds the
## player at GRAB_GAP_M until he mashes the left button grab_presses() times (then the brute reels GRAB_STUN_S), or for
## GRAB_HOLD_S (then he shoves him off, a light hit). A brute grabs again after GRAB_CD_S at the earliest.
const ENEMY_GRAB: Dictionary = {"clip": "punch", "from": 0.25, "hit_at": 0.57, "dur": 0.5, "hit": 0.2}
const GRAB_PRESSES: Vector2i = Vector2i(8, 6)   # Thường, Dễ
const GRAB_HOLD_S: float = 4.0
const GRAB_CD_S: float = 8.0
const GRAB_GAP_M: float = 0.75
const GRAB_ARMS_DOWN: float = 0.45       # rad, the pose "grab_down"
const GRAB_STUN_S: float = 1.0
const GRAB_FREE_S: float = 0.35          # nobody hits him in the first moments after he tears loose
const ENEMY_THROW: Dictionary = {"clip": "punch", "from": 0.25, "hit_at": 0.57, "dur": 0.45, "hit": 0.18}
## The thrower's slipper: the arc's height; a kick (any heavy) meets one on its way down within SLIPPER_KICK_M in front
## and sends it back to him in SLIPPER_BACK_S, where it hits like SLIPPER_BACK.
const SLIPPER_ARC_M: float = 1.4
const SLIPPER_KICK_M: float = 2.4
const SLIPPER_BACK_S: float = 0.4
const SLIPPER_BACK: Dictionary = {"kind": "slipper_back", "dmg": 12.0, "stagger": 40.0, "push": 0.6, "breaks_block": true}
## Archetypes (B-D2). look = CharacterBuilder opts (callers merge their own "body" opts over it: helmet colours, masks...).
const ARCHETYPES: Dictionary = {
	"courier": {"hp": 70.0, "stagger_max": 60.0, "speed": 3.8, "circle_speed": 1.3, "circle_r": 3.0, "reach": 1.3,
		"light_dmg": 8.0, "heavy_dmg": 20.0, "heavy_chance": 0.3, "windup": 0.26, "recover": 0.8, "chain": 2,
		"block_chance": 0.3, "dodge_chance": 0.0, "think": Vector2(0.5, 1.2), "cooldown": Vector2(0.8, 1.8),
		"taunt_chance": 0.15, "flee_at": 0.0, "finisher_ko": true,
		"look": {"preset": "rider", "body": "hoodie", "backpack": false, "female": false}},
	"clone": {"hp": 45.0, "stagger_max": 45.0, "speed": 3.5, "circle_speed": 1.2, "circle_r": 3.2, "reach": 1.3,
		"light_dmg": 7.0, "heavy_dmg": 18.0, "heavy_chance": 0.25, "windup": 0.27, "recover": 0.9, "chain": 1,
		"block_chance": 0.15, "dodge_chance": 0.0, "think": Vector2(0.6, 1.4), "cooldown": Vector2(1.0, 2.2),
		"taunt_chance": 0.25, "flee_at": 0.0, "finisher_ko": true,
		"look": {"preset": "student_m", "seed": 4040, "female": false, "backpack": false, "glasses": false}},
	"dolly": {"hp": 150.0, "stagger_max": 90.0, "speed": 4.8, "circle_speed": 2.0, "circle_r": 2.8, "reach": 1.35,
		"light_dmg": 9.0, "heavy_dmg": 22.0, "heavy_chance": 0.4, "windup": 0.2, "recover": 0.55, "chain": 3,
		"block_chance": 0.1, "dodge_chance": 0.45, "think": Vector2(0.3, 0.8), "cooldown": Vector2(0.5, 1.2),
		"taunt_chance": 0.2, "flee_at": 0.3, "finisher_ko": false,
		"look": {"preset": "student_f", "seed": 777, "female": true, "backpack": false}},
	## Phase C (spec C-D4, Day 2): the Bầy Sói leader, an unarmed mini-boss. Fast 4-hit chains (light tell 0.2 + 0.18 s, the
	## follow-through shortened by attack_speed: a hit every 0.52 s), the
	## LED eyes glow before every attack, a howl at 50 % HP buffs him; the finisher does not knock him out; boss bar.
	"soi_xam": {"hp": 220.0, "stagger_max": 110.0, "speed": 5.2, "circle_speed": 2.2, "circle_r": 2.7, "reach": 1.35,
		"light_dmg": 8.0, "heavy_dmg": 20.0, "heavy_chance": 0.3, "windup": 0.2, "recover": 0.55, "chain": 4, "attack_speed": 1.4,
		"block_chance": 0.25, "dodge_chance": 0.2, "think": Vector2(0.3, 0.7), "cooldown": Vector2(0.5, 1.1),
		"taunt_chance": 0.1, "flee_at": 0.0, "finisher_ko": false, "boss": true, "glow": true, "howl_at": 0.5,
		"howl": {"speed": 1.25, "circle_speed": 1.25, "light_dmg": 1.3, "heavy_dmg": 1.3, "windup": 0.85, "recover": 0.7,
			"cooldown": 0.7, "think": 0.7, "chain": 1},
		"howl_line": "Sói Xám nổi điên rồi!", "sfx": ["howl"], "label": "Sói Xám",
		"look": {"preset": "rider", "body": "hoodie", "helmet_color": Color("#7D848C"), "seed": 2020, "female": false, "backpack": false}},
	## Wave 10 fight2: three foes that play differently (MeleeEnemy reads the keys).
	## "armed": a tray or a stool in his hand (stats "prop": an ImprovisedWeapon kind), every swing a red, unblockable heavy
	## ("always_heavy": the 0.5 s telegraph) with 1.9 m of reach. Dazed, knocked down (a throw too) or out, he drops it (the
	## player can pick it up) and fights on with the "unarmed" stats.
	"armed": {"hp": 55.0, "stagger_max": 50.0, "speed": 3.3, "circle_speed": 1.1, "circle_r": 3.4, "reach": 1.9,
		"light_dmg": 8.0, "heavy_dmg": 16.0, "heavy_chance": 0.25, "always_heavy": true, "windup": 0.22, "recover": 1.0, "chain": 1,
		"block_chance": 0.1, "dodge_chance": 0.0, "think": Vector2(0.7, 1.5), "cooldown": Vector2(1.1, 2.2),
		"taunt_chance": 0.2, "flee_at": 0.0, "finisher_ko": true, "prop": "stool",
		"unarmed": {"reach": 1.3, "always_heavy": false},
		"look": {"preset": "student_m", "seed": 4242, "female": false, "backpack": false, "glasses": false}},
	## "brute": big and slow. A hit under "poise" damage does not stagger him (it hurts, he keeps coming); the kick (any
	## block-breaking hit), a counter or a throw does.
	"brute": {"hp": 90.0, "stagger_max": 80.0, "speed": 2.9, "circle_speed": 0.9, "circle_r": 3.0, "reach": 1.4,
		"light_dmg": 10.0, "heavy_dmg": 24.0, "heavy_chance": 0.3, "windup": 0.25, "recover": 1.1, "chain": 1,
		"block_chance": 0.05, "dodge_chance": 0.0, "think": Vector2(0.7, 1.5), "cooldown": Vector2(1.0, 2.0),
		"taunt_chance": 0.2, "flee_at": 0.0, "finisher_ko": true, "poise": 20.0, "scale": 1.15, "grab": 0.35,
		"look": {"preset": "student_m", "seed": 5151, "female": false, "backpack": false, "glasses": false}},
	## "thrower": keeps about 6 m away (circle_r: he backs off when the player comes closer) and lobs slippers ("ranged":
	## a fly-second arc that hits within hit_r of where it lands; block it, roll, or kick it back). Under "min" he punches.
	"thrower": {"hp": 40.0, "stagger_max": 40.0, "speed": 3.4, "circle_speed": 1.4, "circle_r": 6.0, "reach": 1.3,
		"light_dmg": 7.0, "heavy_dmg": 16.0, "heavy_chance": 0.15, "windup": 0.25, "recover": 0.8, "chain": 1,
		"block_chance": 0.1, "dodge_chance": 0.1, "think": Vector2(0.7, 1.4), "cooldown": Vector2(0.9, 1.8),
		"taunt_chance": 0.3, "flee_at": 0.0, "finisher_ko": true,
		"ranged": {"dmg": 9.0, "fly": 0.6, "min": 2.0, "max": 9.0, "hit_r": 0.8},
		"look": {"preset": "student_m", "seed": 6262, "female": false, "backpack": false, "glasses": true}},
}
const HOWL_S: float = 1.4              # Sói Xám's howl (armoured)
const DODGE_SIDE_S: float = 0.3          # enemy side-step (Dolly)
const DODGE_SIDE_SPEED: float = 6.0

# ----- Q2 combat feel (plan 2026-10-29-q2-feel.md T2; tiers in Impact.TIERS) -----
const SLAM_DMG: float = 10.0             # an enemy knocked into a wall, a table or a car
const SLAM_ARM_S: float = 0.6            # after a heavy / finisher knockback the enemy slams into what it meets this long
const SLAM_SPEED: float = 2.2            # m/s of knockback at least for a slam
const THROW_RANGE: float = 1.5           # [E] grabs a staggered / blocking / recovering enemy this close
const THROW_S: float = 0.6
const THROW_IMPACT: float = 0.28         # the release, into the move
const THROW_ENV_IMPACT: float = 0.6       # Wave 11: a foe grabbed next to a marked object is held this long: [E] again = its finisher
const THROW_SPEED: float = 6.0           # m/s along the throw (about 3.5 m with the slide)
const THROW_UP: float = 3.2
const THROW_DMG: float = 14.0
const TUMBLE_UP: float = 4.4             # a knockout's comic flying tumble: up ...
const TUMBLE_BACK: float = 5.0           # ... and back (m/s; kept in the air, decelerated on the floor)
const TUMBLE_BOUNCE: float = 0.35        # the floor bounce keeps this much of the landing speed
const TUMBLE_PIVOT := Vector3(0.0, 0.9, 0.0)
const REACT_S: float = 0.35              # a directional hit reaction pose
const PICKUP_R: float = 1.6              # [E] picks up an improvised weapon this close
const ARMOR_PUSH: float = 1.1            # a heavy hit (the staff thrust) on an armoured wind-up / swing still pushes this far

# ----- texts (plain, Vietnamese) -----
const T_HP: String = "Máu"
const T_COUNTER: String = "PHẢN ĐÒN"
const T_COUNTER_KEY: String = "[Q]"      # over the attacker while the counter window is open (key glyph: a control hint)
const T_FINISHER_PROMPT: String = "[E] Hạ gục"
const T_FINISHED: String = "HẠ GỤC"
const T_GUARD_BREAK: String = "PHÁ THẾ THỦ"
const T_TECH: String = "[Space] lăn dậy"   # Wave 8: once per knock-down, when the tech roll opens (key glyph: a control hint)
const T_UNARMED_ONLY: String = "Nhiệm vụ này chỉ dùng tay không"
## Control hint under the HP bar during a fight (key glyphs: allowed in control hints).
const T_CONTROLS: String = "[Chuột trái] đấm · [Chuột phải] đá tạt · [Q] hoặc [F] đỡ · [Space] lăn né · [E] hạ gục, ném, nhặt đồ"
## Refusals while a fight runs (MeleeFight / FreeRoam).
const T_FIGHT_BIKE: String = "Đang đánh nhau, chưa lấy xe được"
const T_FIGHT_PHONE: String = "Đang đánh nhau, chưa xem điện thoại được"
const T_FIGHT_EMOTE: String = "Đang đánh nhau, không phải lúc diễn"
## Q2: slams, throws, improvised weapons.
const T_SLAM: Dictionary = {"wall": "ĐẬP TƯỜNG", "car": "ĐẬP XE", "table": "ĐẬP BÀN", "enemy": "HẠ CẢ CHÙM"}
const T_THROW: String = "QUẬT NGÃ"
const T_PROP_BREAK: String = "GÃY RỒI"
const T_PICKUP: String = "[E] Nhặt %s"
const T_THROW_PROMPT: String = "[E] Ném"
## Wave 10 fight2: the flow ("x12" beside the HP bar) and its takedown.
const T_FLOW_COUNT: String = "x%d"
const T_FLOW_PROMPT: String = "[E] Hạ nhanh"
const T_FLOW: String = "HẠ NHANH"
## ... the ground finisher and the environmental finishers (Finishers.KINDS): their [E] prompt and their popup.
const T_GROUND_PROMPT: String = "[E] Giáng chỏ"
const T_GROUND: String = "GIÁNG CHỎ!"
const T_ENV_PROMPT: Dictionary = {"bin": "[E] Úp thùng rác", "cart": "[E] Úp xe bánh mì", "stools": "[E] Quật vào ghế",
	"bike": "[E] Quật vào xe máy", "fridge": "[E] Quật vào tủ lạnh", "rack": "[E] Quật vào giá khay", "wall": "[E] Ép vào tường",
	"behind": "[E] Khóa ngủ"}
const T_ENV: Dictionary = {"bin": "VÀO THÙNG!", "cart": "TRẮNG NHƯ BỘT!", "stools": "SẬP GHẾ!", "bike": "BÍP BÍP!",
	"fridge": "LON LĂN TỨ TUNG!", "rack": "MƯA KHAY!", "wall": "ĐẬP TƯỜNG", "behind": "NGỦ NGON NHÉ"}
## ... a slipper kicked back at its thrower.
const T_KICK_BACK: String = "TRẢ DÉP!"
## Wave 11: the brute's grab: the popup, the mash prompt (key glyph: a control hint; the presses left), tearing loose.
const T_GRAB: String = "BỊ TÚM!"
const T_GRAB_MASH: String = "Bấm liên tục [Chuột trái] · còn %d"
const T_GRAB_FREE: String = "THOÁT RỒI!"
const T_CONTROLS_PROP: String = "[Chuột trái] vụt · [Chuột phải] đập mạnh · [Q] hoặc [F] đỡ · [Space] lăn né · [E] hạ gục, ném"

# ----- sounds (CineAudio A1 cues, WeaponAudio Phase W cues) -----
const CINE_CUES: Array[String] = ["impact_light", "impact_medium", "impact_heavy", "groan", "body_fall", "whoosh_down"]

## Men's native clip lengths (s) the "from" / "hit_at" windows above are authored on; women's files stretch every clip.
const REF_LEN: Dictionary = {"Punch_Left": 0.8333, "Punch_Right": 0.8333, "Sword_Slash": 1.0333, "Kick_Right": 0.9333,
	"Kick_Left": 0.9333, "HitRecieve": 0.5667, "HitRecieve_2": 0.5667, "Roll": 1.3333, "Death": 1.0667}
const UPPER_JOINTS: Array[String] = ["torso", "head", "shoulder_l", "shoulder_r", "elbow_l", "elbow_r"]
static var _pose_cache: Dictionary = {}
static var _howl_scratch: Dictionary = {}
static var _react_scratch: Dictionary = {}


## Wave 11: the presses that break the brute's grab.
static func grab_presses() -> int:
	return GRAB_PRESSES.y if Difficulty.easy else GRAB_PRESSES.x


## The factor on the melee enemies' time between attacks for the current difficulty (see PRESSURE).
static func pressure_k() -> float:
	return float(Difficulty.pick(PRESSURE.x, PRESSURE.y))


## An archetype's heavy_chance on the current difficulty (see HEAVY_MIX).
static func heavy_chance(base: float) -> float:
	var k: float = float(Difficulty.pick(HEAVY_MIX.x, HEAVY_MIX.y))
	return base if k <= 1.0 else minf(base * k, maxf(base, HEAVY_MIX_CAP))


## The perfect-block window of the current difficulty (Thường 0.3 s, Dễ 0.4 s).
static func perfect_block_s() -> float:
	return float(Difficulty.pick(PERFECT_BLOCK_S, PERFECT_BLOCK_EASY_S)) + minf(Perks.add("counter_window"), PERFECT_BLOCK_S * Perks.CAP)   # w9-allies: Vovinam 3


static func archetype(id: String) -> Dictionary:
	return ARCHETYPES.get(id, ARCHETYPES["clone"])


## Play a pack clip (CharacterBuilder.PACK_CLIP name) on a rigged body for `dur` game seconds. With hit_at >= 0 the clip
## starts at `from` (s, men's timing) and runs at the speed that puts clip time hit_at at `hit_t` seconds; otherwise it is
## stretched to fill dur. Bodies without an AnimationPlayer just play the named clip.
static func play_clip(model: Node3D, clip: String, dur: float, from: float = 0.0, hit_at: float = -1.0, hit_t: float = -1.0) -> void:
	if model == null:
		return
	var an: Node = CharacterBuilder.get_animator(model)
	var ap: AnimationPlayer = an.get("player") as AnimationPlayer if an else null
	# Wave 10 (batch 3): a blade clip the body cannot play from the library plays today's clip (AnimLibrary.FALLBACK)
	if AnimLibrary.FALLBACK.has(clip) and AnimLibrary.lib_anim(ap, clip) == "":
		clip = String(AnimLibrary.FALLBACK[clip])
		if clip == "":
			return
	CharacterBuilder.play(model, clip, dur)
	# Wave 8 (AnimLibrary): a baked library clip fits with its own start and impact (CLIPS "from" / "hit"); the move's
	# from / hit_at belong to today's pack clip, so the hit lands at the same game time on either clip
	var lib_e: Dictionary = AnimLibrary.entry_of(String(ap.current_animation)) if ap else {}
	if not lib_e.is_empty():
		var lf: float = float(lib_e.get("from", 0.0))
		var span: float = maxf(ap.get_animation(ap.current_animation).length - lf, 0.01)
		var lh: float = float(lib_e.get("hit", -1.0))
		if hit_at >= 0.0 and hit_t > 0.0 and lh > lf:
			ap.speed_scale = clampf((lh - lf) / hit_t, 0.2, 4.0)
		elif dur > 0.0:
			ap.speed_scale = clampf(span / dur, 0.2, 4.0)
		return
	var anim: String = String(CharacterBuilder.PACK_CLIP.get(clip, ""))
	if ap == null or anim == "" or not ap.has_animation(anim):
		return
	var length: float = ap.get_animation(anim).length
	var k: float = length / float(REF_LEN.get(anim, length))
	var speed: float = 1.0
	if hit_at >= 0.0 and hit_t > 0.0:
		speed = maxf((hit_at - from) * k, 0.01) / hit_t
	elif dur > 0.0:
		speed = maxf(length - from * k, 0.01) / dur
	if from > 0.0:
		ap.seek(from * k, true)
	ap.speed_scale = clampf(speed, 0.2, 4.0)


## Code pose {CharacterBuilder joint: Euler (character frame)} for CombatPose at progress u (0..1; loops: phase).
## Static poses are cached (no allocation per frame).
static func pose(pose_name: String, u: float) -> Dictionary:
	match pose_name:
		"guard", "block", "windup", "brace", "jab_windup_r", "jab_windup_l":
			if not _pose_cache.has(pose_name):
				_pose_cache[pose_name] = _static_pose(pose_name)
			return _pose_cache[pose_name]
		"stunned", "taunt", "dodge_lean", "hip_throw", "winded", "grab":   # grab: Wave 10 fight2, the sleeper hold
			return CineMoves.code_pose(pose_name, u)
		"grab_down":             # Wave 11: the brute's hold: "grab" with the arms reaching down onto a smaller man's shoulders
			var gd: Dictionary = CineMoves.code_pose("grab", u)
			for s: String in ["shoulder_l", "shoulder_r"]:
				gd[s] = (gd[s] as Vector3) - Vector3(GRAB_ARMS_DOWN, 0.0, 0.0)
			return gd
		"react_front", "react_back", "react_l", "react_r":
			return _react_pose(pose_name, u)
		"howl":                  # Sói Xám: head thrown back, arms spread, a tremble (loop phase u; one reused Dictionary)
			var k: float = sin(u * TAU * 3.0) * 0.05
			var h: Dictionary = _howl_scratch
			h["torso"] = Vector3(-0.3, 0.0, k)
			h["head"] = Vector3(-0.75 + k, 0.0, 0.0)
			h["shoulder_l"] = Vector3(0.45, 0.0, -1.15 - k)
			h["elbow_l"] = Vector3(0.5, 0.0, 0.0)
			h["shoulder_r"] = Vector3(0.45, 0.0, 1.15 + k)
			h["elbow_r"] = Vector3(0.5, 0.0, 0.0)
			return h
	if pose_name.begins_with("sw_"):
		return SwordData.pose(pose_name, u)   # Phase C staff and katana poses
	return {}


## Q2 directional hit reactions, played once (u 0..1): a snap away from the hit in the first 18 %, then back.
## front: recoil back, head snapped back, arms flung up; back: lurch forward, arms back; r (hit on the right side): twist and
## lean to the left, the head turned away; l: the mirror. One reused Dictionary (no allocation per frame).
static func _react_pose(pose_name: String, u: float) -> Dictionary:
	var k: float = smoothstep(0.0, 0.18, u) if u < 0.18 else 1.0 - smoothstep(0.18, 1.0, u)
	var h: Dictionary = _react_scratch
	h.clear()
	match pose_name:
		"react_front":
			h["torso"] = Vector3(0.42 * k, 0.0, 0.0)
			h["head"] = Vector3(0.5 * k, 0.0, 0.0)
			h["shoulder_l"] = Vector3(0.9 * k, 0.0, -0.55 * k)
			h["shoulder_r"] = Vector3(0.9 * k, 0.0, 0.55 * k)
			h["elbow_l"] = Vector3(0.8 * k, 0.0, 0.0)
			h["elbow_r"] = Vector3(0.8 * k, 0.0, 0.0)
		"react_back":
			h["torso"] = Vector3(-0.5 * k, 0.0, 0.0)
			h["head"] = Vector3(-0.35 * k, 0.0, 0.0)
			h["shoulder_l"] = Vector3(-0.55 * k, 0.0, -0.35 * k)
			h["shoulder_r"] = Vector3(-0.55 * k, 0.0, 0.35 * k)
		"react_r", "react_l":
			var s: float = 1.0 if pose_name == "react_r" else -1.0
			h["torso"] = Vector3(0.12 * k, 0.45 * k * s, 0.32 * k * s)
			h["head"] = Vector3(0.1 * k, 0.55 * k * s, 0.22 * k * s)
			h["shoulder_l" if s > 0.0 else "shoulder_r"] = Vector3(0.6 * k, 0.0, -0.8 * k * s)
			h["shoulder_r" if s > 0.0 else "shoulder_l"] = Vector3(0.35 * k, 0.0, 0.3 * k * s)
	return h


static func _static_pose(pose_name: String) -> Dictionary:
	match pose_name:
		"guard":                 # the fighting stance's arms and torso only (legs keep walking)
			var st: Dictionary = CineMoves.code_pose("stance", 0.0)
			var out: Dictionary = {}
			for j: String in UPPER_JOINTS:
				if st.has(j):
					out[j] = st[j]
			return out
		"block":                 # forearms up in front of the face
			return CineMoves.code_pose("block", 0.5)
		"windup":                # telegraphed heavy: weight back, right arm cocked high, left arm out front
			return {"torso": Vector3(0.22, 0.7, 0.0), "head": Vector3(-0.12, -0.45, 0.0),
				"shoulder_r": Vector3(0.5, 0.0, 1.25), "elbow_r": Vector3(2.2, 0.0, 0.0),
				"shoulder_l": Vector3(1.25, 0.0, -0.3), "elbow_l": Vector3(1.4, 0.0, 0.0)}
		"jab_windup_r":          # light attack tell: the punching fist pulled back to the cheek, shoulders turned, weight back
			return {"torso": Vector3(0.18, 0.5, 0.0), "head": Vector3(-0.1, -0.35, 0.0),
				"shoulder_r": Vector3(0.35, 0.0, 0.55), "elbow_r": Vector3(2.35, 0.0, 0.0),
				"shoulder_l": Vector3(1.3, 0.0, -0.2), "elbow_l": Vector3(1.3, 0.0, 0.0)}
		"jab_windup_l":          # the same, left fist (mirror: sides swapped, y and z negated)
			var m: Dictionary = {}
			var r: Dictionary = _static_pose("jab_windup_r")
			for j: String in r.keys():
				var v: Vector3 = r[j]
				var k: String = j.replace("_r", "_X").replace("_l", "_r").replace("_X", "_l")
				m[k] = Vector3(v.x, -v.y, -v.z)
			return m
		"brace":                 # hit while blocking: arms crossed tight, leaning in
			var b: Dictionary = CineMoves.code_pose("block", 0.5).duplicate()
			b["torso"] = Vector3(-0.25, 0.0, 0.0)
			return b
	return {}
