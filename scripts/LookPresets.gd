# File: res://scripts/LookPresets.gd
# Q3 look presets (master plan 2026-10-29 section Q3; plan docs/superpowers/plans/2026-10-29-q3-look.md, Task 1): per scene
# and per mission lighting, grading, fog and glow, layered ON TOP of ViceStyle and the GameFX quality levels.
#
# How it layers (never fights ViceStyle):
#   - each "env owner" (FreeRoam, a lair scene...) keeps a base layer (set_base) and a stack of pushed presets (apply /
#     restore) in metas; the top of the stack wins, else the base, else no preset;
#   - rendering puts a SHALLOW copy of the owner's base Environment (the one ViceStyle or the scene built: sky and LUT stay
#     shared) on the owner's first WorldEnvironment, with the preset values written over it; no preset = the base
#     environment comes back as it was;
#   - when the scene rebuilds its environment (ViceStyle.apply at a time-of-day or quality change), GameFX
#     .upgrade_scene_visuals calls refresh(owner): the new environment becomes the base and the active preset is written
#     over it again;
#   - key light = the owner's first DirectionalLight3D (colour, energy, shadow opacity; the direction stays the scene's);
#     its own values are kept in a meta and come back when no preset sets a key; fill light = a shadowless
#     DirectionalLight3D "LookFill" made under the owner on demand, hidden when the preset has no fill.
# Values are conservative on purpose (nobody looks at renders before the owner): glow only for emissives (HDR threshold
# >= 1.25 at night, 2.4 by day), exposure within +-0.1 of the ViceStyle look, fog close to the look's own.
# Quality 0 (GameFX THẤP) drops the two widest glow levels (cheaper blur).
# Static only; the GameFX autoload is reached through the root (class_name scripts compile before autoloads in tests).
class_name LookPresets
extends RefCounted

const FILL_NAME: String = "LookFill"
## Open-night ambient in the classic art style (no LUT there to lift the blacks): see _render.
const AMB_CLASSIC: float = 0.7
## Day 3 container yard ambient (fix round): the yard has its own floodlights and holds a scare scene, so it sits under
## the open night's 0.42 and uses the half-lifted LUT "night_mid" (story_10: mean 17 before Wave 7, 45 with the open
## night's values; the lifted LUT, not the ambient, was most of that). The hide itself pushes "port_hide".
const PORT_AMB: float = 0.31

## exposure: tonemap exposure; glow / glow_strength / thr / cap / bloom: glow intensity, strength, HDR threshold, HDR
## luminance cap, bloom; fog / fog_begin / fog_end / fog_density: depth fog colour, begin, end (m) and density at the end;
## brightness / contrast / sat: adjustments; amb / amb_col: ambient energy and colour; key: {col, energy, shadow}
## (shadow = shadow opacity); fill: {col, energy, elev, azim} (degrees, no shadows); prio: a pushed preset with a higher
## prio than the ones pushed after it stays the active one (default 0: the last pushed wins); lut: a ViceStyle.lut() key that
## replaces the base look's split-tone LUT (only when the base environment has one, that is in the vice style);
## amb_classic: the ambient energy in the classic art style (outside cinematics).
## Wave 7 (2026-11-17, tuned on real screenshots, tools/shots): the outdoor night presets (night_city, tokyo_drift,
## port_night) carry a brighter blue-purple ambient (0.42, was 0.3-0.32) over ViceStyle's lifted night LUT; the horror
## and blackout presets keep their own darkness (campus_horror also keeps the old night LUT through "lut").
## cine: values that replace the preset's own while the owner hosts a cinematic (set_cine). The cinematics were staged and
## reviewed on the light of before Wave 7 and multiply the scene's exposure and ambient by their own factors, so every
## preset whose ambient (or key, exposure, contrast) changed in Wave 7 carries its old values here: a cinematic gets the
## ambient energy and colour it always had, whatever the gameplay look does. The night presets also give their cinematics
## the night LUT of before Wave 7 ("lut": "night_deep"): on a dark frame the lifted LUT alone raised the mean by 35-90 %
## (cine_06, cine_09, night_ghost_boat) and turned the shadows of warm walls lilac.
const PRESETS: Dictionary = {
	# Free roam at night (and Day 2 outside the chase): warm sodium fill under the moon, violet haze, neon and lamp heads
	# glow (threshold 1.4 < their emission, > lit asphalt and lane paint).
	"night_city": {"exposure": 1.05, "glow": 0.7, "glow_strength": 1.0, "thr": 1.4, "cap": 3.0, "bloom": 0.0,
		"fog": Color("#33204f"), "fog_begin": 35.0, "fog_end": 650.0, "fog_density": 0.85,
		"brightness": 1.0, "contrast": 1.05, "sat": 1.12, "amb": 0.42, "amb_classic": AMB_CLASSIC, "amb_col": Color("#5a5ec8"),
		"key": {"col": Color("#9db4ff"), "energy": 0.3, "shadow": 0.5},
		"fill": {"col": Color("#ffb36b"), "energy": 0.1, "elev": 22.0, "azim": 30.0},
		"cine": {"amb": 0.32, "amb_col": Color("#4f3f8f"), "key": {"col": Color("#8ea6ff"), "energy": 0.32, "shadow": 0.5}, "lut": "night_deep"}},
	# W11 look3 (spec 14.10): RainNight's "Đêm mưa": night_city with the fog pulled in to 300 m, a little more colour, and
	# reflections on screen ("ssr") at quality CAO only.
	"rain_night": {"exposure": 1.05, "glow": 0.75, "glow_strength": 1.0, "thr": 1.4, "cap": 3.0, "bloom": 0.0,
		"fog": Color("#2c2148"), "fog_begin": 20.0, "fog_end": 300.0, "fog_density": 0.88,
		"brightness": 1.0, "contrast": 1.05, "sat": 1.2, "amb": 0.42, "amb_col": Color("#5a5ec8"), "ssr": true,
		"key": {"col": Color("#9db4ff"), "energy": 0.26, "shadow": 0.4},
		"fill": {"col": Color("#ffb36b"), "energy": 0.1, "elev": 22.0, "azim": 30.0}},
	# Day 2 chase and duel: cyan key, magenta back fill, stronger glow on headlights and LED eyes (threshold 1.25).
	"tokyo_drift": {"exposure": 1.08, "glow": 0.85, "glow_strength": 1.05, "thr": 1.25, "cap": 4.0, "bloom": 0.0,
		"fog": Color("#2a1450"), "fog_begin": 30.0, "fog_end": 550.0, "fog_density": 0.85,
		"brightness": 1.0, "contrast": 1.08, "sat": 1.22, "amb": 0.42, "amb_classic": AMB_CLASSIC, "amb_col": Color("#4a48b4"),
		"key": {"col": Color("#7fd4ff"), "energy": 0.3, "shadow": 0.5},
		"fill": {"col": Color("#ff4fd0"), "energy": 0.12, "elev": 15.0, "azim": 20.0},
		"cine": {"amb": 0.3, "amb_col": Color("#3d3a9a"), "lut": "night_deep"}},
	# Day 3 container yard: orange sodium floodlight fill, grey-blue sea haze closer in.
	"port_night": {"exposure": 1.02, "glow": 0.65, "glow_strength": 1.0, "thr": 1.45, "cap": 3.0, "bloom": 0.0,
		"fog": Color("#3a3046"), "fog_begin": 25.0, "fog_end": 450.0, "fog_density": 0.9,
		"brightness": 1.0, "contrast": 1.06, "sat": 1.08, "amb": PORT_AMB, "amb_col": Color("#5e5490"),
		"key": {"col": Color("#9fb0ff"), "energy": 0.28, "shadow": 0.5},
		"fill": {"col": Color("#ffa04a"), "energy": 0.16, "elev": 35.0, "azim": 120.0}, "lut": "night_mid",
		"cine": {"amb": 0.3, "amb_col": Color("#56487a"), "lut": "night_deep"}},
	# Day 3, the mannequin hide (pushed by MissionYardGunfight while the line-up is swept): a scare scene, where darkness is
	# the mechanic, stays darker than the yard around it: dimmer ambient and moon, so the white mannequins are silhouettes
	# with red eyes and the guards' torches are the light. NightRoads switches the light round the player off under it.
	"port_hide": {"exposure": 1.02, "glow": 0.65, "glow_strength": 1.0, "thr": 1.45, "cap": 3.0, "bloom": 0.0,
		"fog": Color("#3a3046"), "fog_begin": 25.0, "fog_end": 450.0, "fog_density": 0.9,
		"brightness": 1.0, "contrast": 1.06, "sat": 1.08, "amb": 0.22, "amb_col": Color("#5e5490"),
		"key": {"col": Color("#9fb0ff"), "energy": 0.18, "shadow": 0.5},
		"fill": {"col": Color("#ffa04a"), "energy": 0.16, "elev": 35.0, "azim": 120.0}, "prio": 1,
		"cine": {"amb": 0.3, "amb_col": Color("#56487a"), "key": {"col": Color("#9fb0ff"), "energy": 0.28, "shadow": 0.5}, "lut": "night_deep"}},
	# Day 5 basement (no sun of its own): red emergency haze, a faint blue screen-glow fill from the monitor wall side.
	"server_red": {"exposure": 1.0, "glow": 0.75, "glow_strength": 1.0, "thr": 1.3, "cap": 3.0, "bloom": 0.0,
		"fog": Color("#3a0a10"), "fog_begin": 4.0, "fog_end": 45.0, "fog_density": 0.4,
		"brightness": 1.0, "contrast": 1.06, "sat": 1.05, "amb": 0.85, "amb_col": Color("#665068"),
		"fill": {"col": Color("#6f8cff"), "energy": 0.12, "elev": 10.0, "azim": 0.0},
		"cine": {"amb": 0.5, "amb_col": Color("#5a4458"), "contrast": 1.1}},
	# Phase D Day 6: blue water night, warm festival fill.
	"canal_night": {"exposure": 1.05, "glow": 0.75, "glow_strength": 1.0, "thr": 1.35, "cap": 3.0, "bloom": 0.0,
		"fog": Color("#2a2a55"), "fog_begin": 30.0, "fog_end": 600.0, "fog_density": 0.85,
		"brightness": 1.0, "contrast": 1.04, "sat": 1.15, "amb": 0.3, "amb_col": Color("#4a4a95"),
		"key": {"col": Color("#9ab8ff"), "energy": 0.3, "shadow": 0.5},
		"fill": {"col": Color("#ffcf7a"), "energy": 0.12, "elev": 20.0, "azim": 160.0}},
	# Phase D Day 7: gold and black, dramatic contrast (the blackout is the scene's own flashlight and lightning).
	"penthouse": {"exposure": 1.02, "glow": 0.6, "glow_strength": 1.0, "thr": 1.5, "cap": 3.0, "bloom": 0.0,
		"fog": Color("#1a1410"), "fog_begin": 20.0, "fog_end": 300.0, "fog_density": 0.6,
		"brightness": 1.0, "contrast": 1.08, "sat": 1.0, "amb": 0.8, "amb_col": Color("#7d6c4e"),
		"key": {"col": Color("#ffd68a"), "energy": 0.6, "shadow": 0.6},
		"fill": {"col": Color("#2a2a40"), "energy": 0.1, "elev": 25.0, "azim": 200.0},
		"cine": {"amb": 0.35, "amb_col": Color("#6b5a3a"), "contrast": 1.15, "exposure": 0.98}},
	# Campus / free roam by day (Days 1 and 4): warm sun, softer shadows (a cool sky fill lifts them); the "slight bloom" is glow 0.5 on emissives only.
	# Threshold 2.4 and no bloom like ViceStyle's day / noon look (lower or bloom puts halos on sunlit lane paint and mats).
	# W7 (real screenshots): the day was flat and its whites clipped (white walls and light skin read as plaster): less
	# exposure and ambient, a warmer and stronger sun with deeper, bluer shadows, so sunlit and shaded faces differ.
	"campus_day": {"exposure": 1.06, "glow": 0.5, "glow_strength": 1.0, "thr": 2.4, "cap": 12.0, "bloom": 0.0,
		"fog": Color("#e2eef0"), "fog_begin": 140.0, "fog_end": 1800.0, "fog_density": 0.9,
		"brightness": 1.0, "contrast": 1.03, "sat": 1.18, "amb": 0.85, "amb_col": Color("#c6d8ec"),
		"key": {"col": Color("#ffe9c8"), "energy": 1.7, "shadow": 0.72},
		"fill": {"col": Color("#bcd8ff"), "energy": 0.15, "elev": 35.0, "azim": -30.0}},
	# Wave 2 (plan 2026-10-29-w2-early.md Task 7): the Day 1 corridor walk and the Day 4 night building. Cold fluorescent
	# grade, desaturated, harder contrast, close dark fog (the far end of a corridor dissolves), glow only on the tubes and
	# exit signs (threshold 1.2); no key or fill of its own (the scene's lamps and the flashlight light it).
	"campus_horror": {"exposure": 1.0, "glow": 0.8, "glow_strength": 1.0, "thr": 1.2, "cap": 3.0, "bloom": 0.0,
		"fog": Color("#0b1016"), "fog_begin": 4.0, "fog_end": 38.0, "fog_density": 0.75,
		"brightness": 0.98, "contrast": 1.12, "sat": 0.82, "amb": 0.4, "amb_col": Color("#4b5d70"), "lut": "night_deep"},
	# Wave 3 Day 5 (plan 2026-10-30-w3-day5.md T1): the blackout in the server hall. Near-black ambient, close black fog,
	# the glow threshold at its floor and the glow up so only the emissives read (rack LEDs, monitors, the red strips, the
	# guards' smart-glasses dots); a faint blue fill keeps silhouettes against the LEDs.
	"server_blackout": {"exposure": 0.95, "glow": 0.95, "glow_strength": 1.15, "thr": 1.2, "cap": 4.0, "bloom": 0.0,
		"fog": Color("#05060a"), "fog_begin": 3.0, "fog_end": 28.0, "fog_density": 0.6,
		"brightness": 0.96, "contrast": 1.15, "sat": 0.95, "amb": 0.07, "amb_col": Color("#2a3048"),
		"fill": {"col": Color("#4a5cff"), "energy": 0.04, "elev": 10.0, "azim": 0.0}},
	# ... and the katana duel under the sprinklers: a red key (the emergency light through the water), a little red-grey
	# fog (the spray), the glow kept for the wet speculars of the puddles and the burning racks.
	"server_sprinkler": {"exposure": 1.0, "glow": 0.85, "glow_strength": 1.05, "thr": 1.25, "cap": 3.5, "bloom": 0.0,
		"fog": Color("#4a1a1e"), "fog_begin": 2.0, "fog_end": 24.0, "fog_density": 0.55,
		"brightness": 1.0, "contrast": 1.12, "sat": 1.0, "amb": 0.42, "amb_col": Color("#6a3a44"),
		"key": {"col": Color("#ff4a3a"), "energy": 0.5, "shadow": 0.5},
		"fill": {"col": Color("#ff5a40"), "energy": 0.22, "elev": 55.0, "azim": 180.0}},
	# Phase D Day 7 (w4-day7): the vase gallery's blackout (only the flashlight, the emissives and the speakers' rings read;
	# a faint gold fill keeps the plinths' silhouettes) ...
	"penthouse_blackout": {"exposure": 0.95, "glow": 0.95, "glow_strength": 1.15, "thr": 1.2, "cap": 4.0, "bloom": 0.0,
		"fog": Color("#060504"), "fog_begin": 3.0, "fog_end": 30.0, "fog_density": 0.6,
		"brightness": 0.96, "contrast": 1.15, "sat": 0.9, "amb": 0.06, "amb_col": Color("#3a3020"),
		"fill": {"col": Color("#d4af37"), "energy": 0.03, "elev": 12.0, "azim": 0.0}},
	# ... and the same under "Giảm hù dọa" (GameFX.reduce_scares): a brighter ambient and fill, the hall readable without the beam
	"penthouse_blackout_gentle": {"exposure": 1.0, "glow": 0.95, "glow_strength": 1.1, "thr": 1.2, "cap": 4.0, "bloom": 0.0,
		"fog": Color("#0c0a07"), "fog_begin": 6.0, "fog_end": 40.0, "fog_density": 0.45,
		"brightness": 1.0, "contrast": 1.1, "sat": 0.9, "amb": 0.2, "amb_col": Color("#4a4030"),
		"fill": {"col": Color("#d4af37"), "energy": 0.1, "elev": 12.0, "azim": 0.0}},
	# ... and the rooftop duel in the rain: a cold blue key (the city under the storm), the helicopter's searchlight is the
	# warm hard light, rain haze close in, the glow kept for the wet speculars and the saber.
	"rooftop_rain": {"exposure": 1.0, "glow": 0.85, "glow_strength": 1.05, "thr": 1.25, "cap": 3.5, "bloom": 0.0,
		"fog": Color("#1c2430"), "fog_begin": 6.0, "fog_end": 90.0, "fog_density": 0.6,
		"brightness": 1.0, "contrast": 1.12, "sat": 0.92, "amb": 0.34, "amb_col": Color("#46566e"),
		"key": {"col": Color("#9fb8ff"), "energy": 0.35, "shadow": 0.5},
		"fill": {"col": Color("#ffd68a"), "energy": 0.12, "elev": 60.0, "azim": 180.0}},
}

## FreeRoam base preset per time of day (GameFX.TOD_PRESETS keys): night = night_city, morning / noon = campus_day; dawn and
## sunset keep ViceStyle's own look.
const ROAM_TOD: Dictionary = {"night": "night_city", "morning": "campus_day", "noon": "campus_day"}


static func names() -> Array:
	return PRESETS.keys()


static func has(name: String) -> bool:
	return PRESETS.has(name)


static func for_roam_tod(tod: String) -> String:
	return String(ROAM_TOD.get(tod, ""))


## Pushes `name` on the owner's stack and renders it (unknown names are ignored).
static func apply(name: String, env_owner: Node) -> void:
	if env_owner == null or not PRESETS.has(name):
		return
	var st: Array = (env_owner.get_meta("look_stack", []) as Array).duplicate()
	st.append(name)
	env_owner.set_meta("look_stack", st)
	_render(env_owner)


## Pops the last `name` from the owner's stack ("" = the top) and renders what is below.
static func restore(env_owner: Node, name: String = "") -> void:
	if env_owner == null or not is_instance_valid(env_owner):
		return
	var st: Array = (env_owner.get_meta("look_stack", []) as Array).duplicate()
	if st.is_empty():
		return
	var i: int = st.size() - 1 if name == "" else st.rfind(name)
	if i < 0:
		return
	st.remove_at(i)
	env_owner.set_meta("look_stack", st)
	_render(env_owner)


## The owner's base layer ("" = none), rendered at once when it changes.
static func set_base(env_owner: Node, name: String) -> void:
	if env_owner == null:
		return
	var n: String = name if PRESETS.has(name) else ""
	if String(env_owner.get_meta("look_base", "")) == n and env_owner.has_meta("look_rendered"):
		return
	env_owner.set_meta("look_base", n)
	_render(env_owner)


## Re-renders after the scene rebuilt its environment (GameFX.upgrade_scene_visuals). Nothing to do for an owner that
## never had a preset.
static func refresh(env_owner: Node) -> void:
	if env_owner == null or not env_owner.has_meta("look_rendered"):
		return
	_render(env_owner)


## The owner starts (true) or ends (false) hosting a cinematic: presets with a "cine" entry render with those values.
## Hosts call it under the black frame, before they multiply the exposure / ambient by the timeline's factors, and again
## after they put their own values back.
static func set_cine(env_owner: Node, on: bool) -> void:
	if env_owner == null or not is_instance_valid(env_owner) or env_owner.has_meta("look_cine") == on:
		return
	if on:
		env_owner.set_meta("look_cine", true)
	else:
		env_owner.remove_meta("look_cine")
	if env_owner.has_meta("look_rendered"):
		_render(env_owner)


static func in_cine(env_owner: Node) -> bool:
	return env_owner != null and env_owner.has_meta("look_cine")


## The values of preset `name` as rendered (its "cine" entry merged over it when cine is true). {} for an unknown name.
static func values(name: String, cine: bool = false) -> Dictionary:
	var p: Dictionary = PRESETS.get(name, {})
	if cine and p.has("cine"):
		p = p.duplicate()
		p.merge(p["cine"] as Dictionary, true)
	return p


## cb(active preset name: String, in cinematic: bool) is called after every render of the owner (a look pushed, popped,
## the base changed, a cinematic started or ended). NightRoads listens instead of polling the look.
static func watch(env_owner: Node, cb: Callable) -> void:
	if env_owner == null:
		return
	var w: Array = (env_owner.get_meta("look_watchers", []) as Array).duplicate()
	if not w.has(cb):
		w.append(cb)
	env_owner.set_meta("look_watchers", w)


static func unwatch(env_owner: Node, cb: Callable) -> void:
	if env_owner == null or not is_instance_valid(env_owner) or not env_owner.has_meta("look_watchers"):
		return
	var w: Array = (env_owner.get_meta("look_watchers") as Array).duplicate()
	w.erase(cb)
	env_owner.set_meta("look_watchers", w)


## The preset in effect on the owner ("" = none).
static func active(env_owner: Node) -> String:
	if env_owner == null:
		return ""
	var st: Array = env_owner.get_meta("look_stack", [])
	if not st.is_empty():
		# the last pushed wins, except that a preset with a higher "prio" stays on top of later pushes (the mannequin hide
		# keeps its dark look when the yard's LookZone pushes port_night after it)
		var best: String = String(st[st.size() - 1])
		var bp: int = int((PRESETS.get(best, {}) as Dictionary).get("prio", 0))
		for i: int in range(st.size() - 2, -1, -1):
			var pr: int = int((PRESETS.get(String(st[i]), {}) as Dictionary).get("prio", 0))
			if pr > bp:
				best = String(st[i])
				bp = pr
		return best
	return String(env_owner.get_meta("look_base", ""))


## The fill light of the owner (null before a preset with a fill was rendered).
static func fill_light(env_owner: Node) -> DirectionalLight3D:
	return env_owner.get_node_or_null(FILL_NAME) as DirectionalLight3D if env_owner else null


# ---------------------------------------------------------------------------
# Rendering
# ---------------------------------------------------------------------------
static func _render(owner: Node) -> void:
	var name: String = active(owner)
	var cine: bool = owner.has_meta("look_cine")
	var p: Dictionary = values(name, cine)
	owner.set_meta("look_rendered", true)
	var we: WorldEnvironment = _world_env(owner)
	if we:
		var cur: Environment = we.environment
		var ours: Environment = _meta(owner, "look_env") as Environment
		var base: Environment = _meta(owner, "look_base_env") as Environment
		if cur != ours or base == null:
			base = cur                                   # the scene (ViceStyle) built a new environment: it is the base now
		if p.is_empty() or base == null:
			if ours != null and cur == ours and base != null:
				we.environment = base
			_drop_meta(owner, ["look_env", "look_base_env"])
		else:
			var e: Environment = base.duplicate(false) as Environment
			_write_env(e, p, _quality())
			# the classic style has no split-tone LUT, so the night floor that the vice LUT gives must come from the
			# ambient there (never in a cinematic: those keep the light they were staged in)
			if not cine and p.has("amb_classic") and _classic():
				e.ambient_light_energy = float(p["amb_classic"])
			we.environment = e
			owner.set_meta("look_env", e)
			owner.set_meta("look_base_env", base)
	_write_key(_key_light(owner), p.get("key", {}))
	_write_fill(owner, p.get("fill", {}))
	if owner.has_meta("look_watchers"):
		for cb: Callable in owner.get_meta("look_watchers"):
			if cb.is_valid():
				cb.call(name, cine)


static func _write_env(e: Environment, p: Dictionary, q: int) -> void:
	e.tonemap_exposure = float(p["exposure"])
	e.glow_enabled = true
	e.glow_intensity = float(p["glow"])
	e.glow_strength = float(p["glow_strength"])
	e.glow_hdr_threshold = float(p["thr"])
	e.glow_hdr_luminance_cap = float(p["cap"])
	e.glow_bloom = float(p["bloom"])
	if bool(p.get("ssr", false)):
		e.ssr_enabled = q >= 2
		e.ssr_max_steps = 32
		e.ssr_fade_in = 0.2
		e.ssr_fade_out = 2.0
	if q <= 0:
		e.set_glow_level(3, 0.0)
		e.set_glow_level(4, 0.0)
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_light_color = p["fog"]
	e.fog_depth_begin = float(p["fog_begin"])
	e.fog_depth_end = float(p["fog_end"])
	e.fog_density = float(p["fog_density"])
	e.adjustment_enabled = true
	e.adjustment_brightness = float(p["brightness"])
	e.adjustment_contrast = float(p["contrast"])
	e.adjustment_saturation = float(p["sat"])
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = p["amb_col"]
	e.ambient_light_energy = float(p["amb"])
	if p.has("lut") and e.adjustment_color_correction != null:
		e.adjustment_color_correction = ViceStyle.lut(String(p["lut"]))


## Key light: k empty = the light's own values back. Its own values are re-read whenever someone else changed the light
## since the last write (ViceStyle._apply_sun at a time-of-day change).
static func _write_key(key: DirectionalLight3D, k: Dictionary) -> void:
	if key == null:
		return
	var wrote: Dictionary = key.get_meta("look_key_set", {})
	if wrote.is_empty() or not _key_matches(key, wrote):
		key.set_meta("look_key_base", _read_key(key))
	var base: Dictionary = key.get_meta("look_key_base", {})
	if k.is_empty():
		if not wrote.is_empty() and _key_matches(key, wrote) and not base.is_empty():
			key.light_color = base["col"]
			key.light_energy = float(base["energy"])
			key.shadow_opacity = float(base["shadow"])
		for m: String in ["look_key_set", "look_key_base"]:
			if key.has_meta(m):
				key.remove_meta(m)
		return
	key.light_color = k["col"]
	key.light_energy = float(k["energy"])
	key.shadow_opacity = float(k.get("shadow", key.shadow_opacity))
	key.set_meta("look_key_set", _read_key(key))


static func _read_key(key: DirectionalLight3D) -> Dictionary:
	return {"col": key.light_color, "energy": key.light_energy, "shadow": key.shadow_opacity}


static func _key_matches(key: DirectionalLight3D, d: Dictionary) -> bool:
	return key.light_color.is_equal_approx(d["col"]) and is_equal_approx(key.light_energy, float(d["energy"])) \
		and is_equal_approx(key.shadow_opacity, float(d["shadow"]))


static func _write_fill(owner: Node, f: Dictionary) -> void:
	var fill: DirectionalLight3D = owner.get_node_or_null(FILL_NAME) as DirectionalLight3D
	if f.is_empty():
		if fill:
			fill.visible = false
		return
	if fill == null:
		if not (owner is Node3D):
			return
		fill = DirectionalLight3D.new()
		fill.name = FILL_NAME
		fill.set_meta("look_fill", true)
		fill.light_specular = 0.0          # a fill lifts shadows; no second highlight
		owner.add_child(fill)
	fill.visible = true
	fill.shadow_enabled = false            # every render: never a second sun (ViceStyle skips it, see ViceStyle._find_first)
	# W7: the procedural sky draws a sun disc for every directional light; the dim fill showed as a grey-brown blob in the
	# morning sky (world_01, world_19). Light only: it lights the scene and stays out of the sky.
	fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	fill.light_indirect_energy = 0.0
	fill.light_color = f["col"]
	fill.light_energy = float(f["energy"])
	fill.rotation_degrees = Vector3(-float(f.get("elev", 30.0)), float(f.get("azim", 0.0)), 0.0)


# ---------------------------------------------------------------------------
# Lookups
# ---------------------------------------------------------------------------
## The owner's WorldEnvironment: a direct child named "WorldEnvironment" (FreeRoam, the lair scenes), else the first one
## in the tree (cached in a meta while valid).
static func _world_env(owner: Node) -> WorldEnvironment:
	var c: Variant = _meta(owner, "look_we")
	if is_instance_valid(c) and c is WorldEnvironment:
		return c
	var we: WorldEnvironment = owner.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we == null:
		we = _find_first(owner, "WorldEnvironment", false) as WorldEnvironment
	if we:
		owner.set_meta("look_we", we)
	return we


static func _key_light(owner: Node) -> DirectionalLight3D:
	var c: Variant = _meta(owner, "look_key")
	if is_instance_valid(c) and c is DirectionalLight3D:
		return c
	var k: DirectionalLight3D = owner.get_node_or_null("DirectionalLight3D") as DirectionalLight3D
	if k == null or k.has_meta("look_fill"):
		k = _find_first(owner, "DirectionalLight3D", true) as DirectionalLight3D
	if k:
		owner.set_meta("look_key", k)
	return k


static func _find_first(node: Node, cls: String, skip_fill: bool) -> Node:
	if node.is_class(cls) and not (skip_fill and node.has_meta("look_fill")):
		return node
	for c: Node in node.get_children():
		var r: Node = _find_first(c, cls, skip_fill)
		if r:
			return r
	return null


static func _meta(owner: Node, key: String) -> Variant:
	return owner.get_meta(key) if owner.has_meta(key) else null


static func _drop_meta(owner: Node, keys: Array) -> void:
	for k: String in keys:
		if owner.has_meta(k):
			owner.remove_meta(k)


static func _classic() -> bool:
	var ml: SceneTree = Engine.get_main_loop() as SceneTree
	if ml and ml.root:
		var g: Node = ml.root.get_node_or_null("GameFX")
		if g:
			return String(g.get("art_style")) == "classic"
	return false


static func _quality() -> int:
	var ml: SceneTree = Engine.get_main_loop() as SceneTree
	if ml and ml.root:
		var g: Node = ml.root.get_node_or_null("GameFX")
		if g:
			return int(g.get("visual_quality"))
	return 2
