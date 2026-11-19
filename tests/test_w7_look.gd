# File: res://tests/test_w7_look.gd
# Headless proofs of the Wave 7 "look" stream (plan docs/superpowers/plans/2026-11-17-w7-look.md). What a screenshot shows
# better (brightness, the sky, the signs) is in docs/shots/w7-look; this test holds what can be asserted without a window:
#   A: the night LUT lifts black to blue instead of crushing it; the pre-W7 LUT is kept as "night_deep" for the horror look;
#   B: night presets: a readable ambient on the outdoor nights, the blackout looks untouched, the fill kept out of the sky;
#   C: NightRoads: spot lamps exist and stand clear of roads' lamps, buildings and baked cinematic stages; a shadowless
#      light on the host's player and bike at night only, off under the horror look (and the pooled lights keep to roads);
#   D: spray emitters (Day 0 flood, Day 6 boat) use a soft textured dot and keep the particle scale;
#   E: the courtyard paving tiles in world space, with the coloured shapes as an alpha layer;
#   F: no emoji or symbol glyphs in the Màn 4 / Màn 5 texts and scenes, nor on the hub's close button;
#   G: the suspension email: its body is typed early, stays readable 2.5 s or more, and the stamp lands off the body;
#   H: ending D's opening lines follow the cause (missing evidence, or the bribe with all the evidence).
# Run: godot --headless --path . --script tests/test_w7_look.gd
extends SceneTree

var done: bool = false
var started: bool = false


## A stand-in for FreeRoam: NightRoads reads its parent's `player` and `bike`.
class Host:
	extends Node3D
	var player: Node3D
	var bike: Node3D


func _initialize() -> void:
	process_frame.connect(_on_frame)


func _on_frame() -> void:
	if started or done:
		return
	started = true
	await _run()


func _check(ok: bool, msg: String) -> bool:
	if not ok and not done:
		done = true
		print("FAILED: ", msg)
		quit(1)
	return ok


func _run() -> void:
	for part: Callable in [_part_a, _part_b, _part_c, _part_d, _part_e, _part_f]:
		if not part.call():
			return
	if not await _part_g():
		return
	if not _part_h():
		return
	done = true
	print("SUCCESS: W7 look: night floor LUT and presets, spot lamps and the player light, soft spray, tiled paving, plain stage texts, a readable email, ending D lines")
	quit(0)


func _lut_texel(key: String, x: int, y: int, z: int) -> Color:
	return ViceStyle.lut_sample(key, Color(float(x) / 31.0, float(y) / 31.0, float(z) / 31.0))


func _part_a() -> bool:
	var black: Color = _lut_texel("night", 0, 0, 0)
	if not _check(black.b > 0.06 and black.b > black.r + 0.04 and black.b > black.g + 0.04, "night LUT: black must come out blue, not black (%s)" % str(black)):
		return false
	var dark: Color = _lut_texel("night", 4, 4, 4)   # input (0.13, 0.13, 0.13): dark asphalt under moonlight
	if not _check(dark.r > 0.05 and dark.g > 0.05 and dark.b > 0.14, "night LUT: a dark grey is crushed (%s)" % str(dark)):
		return false
	var deep: Color = _lut_texel("night_deep", 4, 4, 4)
	if not _check(deep.r < 0.05 and deep.b < dark.b - 0.05, "night_deep LUT: the pre-W7 crushed shadows are kept for the horror look (%s)" % str(deep)):
		return false
	var white: Color = _lut_texel("day", 31, 31, 31)
	var near: Color = _lut_texel("day", 27, 27, 27)   # input 0.87
	if not _check(near.r < 0.97 and near.g < 0.96 and white.r > 0.98, "day LUT: near-whites must not clip to white (%s)" % str(near)):
		return false
	print("  A: night LUT black -> %s, dark grey -> %s (night_deep %s); day 0.87 -> %s" % [str(black), str(dark), str(deep), str(near)])
	return true


func _part_b() -> bool:
	for n: String in ["night_city", "tokyo_drift"]:
		var p: Dictionary = LookPresets.PRESETS[n]
		if not _check(float(p["amb"]) >= 0.4 and float(p["amb"]) <= 0.6 and (p["amb_col"] as Color).b > (p["amb_col"] as Color).r, "%s: ambient %.2f not in the readable blue band" % [n, float(p["amb"])]):
			return false
	# the yard sits under the open night, the mannequin hide under the yard (darkness is the mechanic there)
	var port: float = float(LookPresets.PRESETS["port_night"]["amb"])
	var hide: float = float(LookPresets.PRESETS["port_hide"]["amb"])
	if not _check(port >= 0.28 and port < float(LookPresets.PRESETS["night_city"]["amb"]) and hide >= 0.18 and hide < port and int(LookPresets.PRESETS["port_hide"].get("prio", 0)) > 0,
			"port_night %.2f / port_hide %.2f: the yard under the open night, the hide under the yard, with priority" % [port, hide]):
		return false
	for n2: String in ["server_blackout", "penthouse_blackout"]:
		if not _check(float(LookPresets.PRESETS[n2]["amb"]) <= 0.08, "%s: a blackout look must stay dark" % n2):
			return false
	if not _check(float(LookPresets.PRESETS["penthouse_blackout_gentle"]["amb"]) > float(LookPresets.PRESETS["penthouse_blackout"]["amb"]),
			"Giảm hù dọa: the gentle blackout must stay brighter than the blackout"):
		return false
	if not _check(String(LookPresets.PRESETS["campus_horror"].get("lut", "")) == "night_deep", "campus_horror must keep the old night LUT"):
		return false
	print("  B: outdoor night ambient 0.4-0.6, blackouts dark, the horror corridor on night_deep")
	return true


func _part_c() -> bool:
	var md: MapData = MapData.load_default()
	if not _check(md != null, "map data"):
		return false
	var host := Host.new()
	host.player = Node3D.new()
	host.bike = Node3D.new()
	host.add_child(host.player)
	host.add_child(host.bike)
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = Environment.new()
	host.add_child(we)
	root.add_child(host)
	var nr := NightRoads.new()
	host.add_child(nr)
	nr.build(md, ["vinhomes", "corridor", "campus"], MapData.poly(md.landmark("campus_plot")))
	var rings: Array = NightRoads.spot_rings(md)
	if not _check(rings.size() == 4 and nr.spot_count() >= 10, "spot lamps: %d rings, %d lamps (want 4 rings, 10+ lamps)" % [rings.size(), nr.spot_count()]):
		return false
	var discs: PackedVector3Array = NightRoads.spot_clear_discs()
	for i: int in range(nr.spot_count()):
		var b: Vector3 = nr.spot_base[i]
		var c := Vector2(b.x, b.z)
		for d: Vector3 in discs:
			if not _check(c.distance_to(Vector2(d.x, d.y)) >= d.z - 0.01, "spot lamp %d stands inside a baked cinematic stage (%.1f m from its centre, clear %.1f)" % [i, c.distance_to(Vector2(d.x, d.y)), d.z]):
				return false
		for j: int in range(nr.lamp_count()):
			var o: Vector3 = nr.lamp_base[j]
			if absf(o.x - b.x) < NightRoads.MIN_GAP and not _check(c.distance_to(Vector2(o.x, o.z)) >= NightRoads.MIN_GAP - 0.01, "spot lamp %d is %.1f m from a road lamp" % [i, c.distance_to(Vector2(o.x, o.z))]):
				return false
	for bd: Dictionary in md.buildings(""):
		var poly: PackedVector2Array = MapData.poly(bd.get("outer", []))
		if poly.size() < 3:
			continue
		var box: Rect2 = MapBuilder._bbox(poly)
		for i2: int in range(nr.spot_count()):
			var c2 := Vector2(nr.spot_base[i2].x, nr.spot_base[i2].z)
			if box.has_point(c2) and not _check(not Geometry2D.is_point_in_polygon(c2, poly), "spot lamp %d stands inside building %s" % [i2, str(bd.get("id", 0))]):
				return false
	# day: nothing lit; night: a light on the player and on the bike, no shadows
	nr.set_night(false)
	var pl: OmniLight3D = host.player.get_node_or_null(NightRoads.SELF_NAME) as OmniLight3D
	var bl: OmniLight3D = host.bike.get_node_or_null(NightRoads.SELF_NAME) as OmniLight3D
	if not _check(pl != null and bl != null and not pl.visible and not bl.visible, "day: the lights round the player / bike must exist and be off"):
		return false
	for sp: MultiMeshInstance3D in nr.spot_pools:
		if not _check(not sp.visible, "day: a spot pool shows"):
			return false
	nr.viewer_override = nr.spot_head[0] + Vector3(0.0, -5.0, 0.0)
	nr.set_night(true)
	if not _check(pl.visible and bl.visible and not pl.shadow_enabled and not bl.shadow_enabled and pl.omni_range <= 12.0, "night: the lights round the player / bike (no shadows, short range)"):
		return false
	for sp2: MultiMeshInstance3D in nr.spot_pools:
		if not _check(sp2.visible, "night: a spot pool is hidden"):
			return false
	var at_spot: bool = false
	for l: OmniLight3D in nr.lights:
		if l.visible and l.global_position.distance_to(nr.spot_head[0] + Vector3(0.0, -0.35, 0.0)) < 0.01:
			at_spot = true
	if not _check(at_spot, "night: no real light at the nearest spot lamp"):
		return false
	if not _check(host.player.find_children("*", "Light3D", true, false).size() == 1, "one light on the player"):
		return false
	# the horror look: no light round the player, real lights on road lamps only
	# (NightRoads listens to the host's look: nothing is polled, the push itself switches the lights)
	LookPresets.apply("campus_horror", host)
	if not _check(nr.dark_look and not pl.visible and not bl.visible, "campus_horror: the light round the player must go off"):
		return false
	for l2: OmniLight3D in nr.lights:
		if l2.visible:
			var on_road: bool = false
			for j2: int in range(nr.lamp_count()):
				if l2.global_position.distance_to(nr.lamp_head[j2] + Vector3(0.0, -0.35, 0.0)) < 0.01:
					on_road = true
					break
			if not _check(on_road, "campus_horror: a real light sits on a spot lamp or a globe"):
				return false
	LookPresets.restore(host, "campus_horror")
	if not _check(not nr.dark_look and pl.visible, "after the horror look: the light round the player comes back"):
		return false
	# the mannequin hide's look does the same; a cinematic keeps the player light's state but takes the real lights off the
	# spot lamps (the cinematics were staged without them)
	LookPresets.apply("port_hide", host)
	if not _check(nr.dark_look and not pl.visible, "port_hide: the light round the player must go off"):
		return false
	LookPresets.restore(host, "port_hide")
	LookPresets.set_cine(host, true)
	var spot_lit: bool = false
	for l3: OmniLight3D in nr.lights:
		if l3.visible and l3.global_position.distance_to(nr.spot_head[0] + Vector3(0.0, -0.35, 0.0)) < 0.01:
			spot_lit = true
	if not _check(nr.in_cine and not spot_lit, "in a cinematic: a real light still sits on the spot lamp next to the viewer"):
		return false
	LookPresets.set_cine(host, false)
	if not _check(not nr.in_cine and pl.visible, "after the cinematic: back to the night lights"):
		return false
	print("  C: %d spot lamps in %d rings (clear of stages, buildings, road lamps); player / bike lights at night, off under campus_horror" % [nr.spot_count(), rings.size()])
	host.queue_free()
	return true


func _spray_ok(p: CPUParticles3D, what: String) -> bool:
	var qm: QuadMesh = p.mesh as QuadMesh
	var m: StandardMaterial3D = (qm.material if qm else null) as StandardMaterial3D
	return _check(m != null and m.albedo_texture != null and m.billboard_keep_scale and m.albedo_color.a <= 0.6
		and qm.size.x * p.scale_amount_max <= 0.6, "%s: untextured or oversized droplets (texture %s, keep scale %s, %.2f m)" % [what,
		str(m.albedo_texture if m else null), str(m.billboard_keep_scale if m else false), (qm.size.x * p.scale_amount_max) if qm else -1.0])


func _part_d() -> bool:
	var holder := Node3D.new()
	root.add_child(holder)
	var boat: CPUParticles3D = PlayerBoat.make_spray(holder, Vector3.ZERO)
	if not _spray_ok(boat, "boat spray"):
		return false
	var src: String = FileAccess.get_file_as_string("res://scripts/RoadSetPieces.gd")
	var i0: int = src.find("func _build_spray()")
	var body: String = src.substr(i0, 700) if i0 >= 0 else ""
	if not _check(body.contains("FxPool._soft()") and body.contains("billboard_keep_scale = true"), "flood spray: the droplet material must use the soft dot and keep the particle scale"):
		return false
	holder.queue_free()
	print("  D: boat and flood spray: soft dot, kept scale")
	return true


func _part_e() -> bool:
	var m: Dictionary = FPTUCampusBuilder.make_materials()
	var old: StandardMaterial3D = m.get("paving") as StandardMaterial3D
	var tile: StandardMaterial3D = m.get("paving_tile") as StandardMaterial3D
	var patch: ShaderMaterial = m.get("paving_patch") as ShaderMaterial
	# "paving" is shared with the Night Building's courtyard: it must stay the plan texture on the box's own UVs
	if not _check(old != null and not old.uv1_triplanar and old.albedo_texture != null and is_equal_approx(old.uv1_scale.x, 1.6), "the shared paving material changed (the Night Building uses it)"):
		return false
	if not _check(tile != null and tile.uv1_triplanar and is_equal_approx(tile.uv1_scale.x, 1.0 / FPTUCampusBuilder.PAVING_TILE_M) and tile.albedo_texture != null
			and tile.albedo_texture.get_width() == FPTUCampusBuilder.PAVING_TILE_PX, "the courtyard slab must tile %.0f m tiles in world space" % FPTUCampusBuilder.PAVING_TILE_M):
		return false
	var img: Image = tile.albedo_texture.get_image()
	var mid: Color = img.get_pixel(64, 64)
	var joint: Color = img.get_pixel(0, 64)
	if not _check(absf(mid.r - mid.b) < 0.05 and mid.r > 0.55 and joint.r < mid.r - 0.15 and img.get_pixel(3, 64).is_equal_approx(mid), "the tile: grey with a thin darker joint (%s / %s)" % [str(mid), str(joint)]):
		return false
	if not _check(patch != null and patch.shader != null and patch.get_shader_parameter("plan") is Texture2D and (patch.get_shader_parameter("plan") as Texture2D).get_width() == old.albedo_texture.get_width(), "the terracotta layer: a shader over the plan texture"):
		return false
	# the cut-out rule of the shader (red over green, on linear colour): terracotta and its joints in, grey and cream out
	var ins: Array = [Color8(190, 84, 60), Color8(65, 29, 20)]
	var outs: Array = [Color8(155, 157, 159), Color8(34, 34, 35), Color8(221, 199, 142)]
	for c: Color in ins:
		var k: float = c.srgb_to_linear().r / maxf(c.srgb_to_linear().g, 0.004)
		if not _check(smoothstep(2.2, 3.4, k) > 0.95, "terracotta %s is cut out of its own layer (k %.2f)" % [c.to_html(false), k]):
			return false
	for c2: Color in outs:
		var k2: float = c2.srgb_to_linear().r / maxf(c2.srgb_to_linear().g, 0.004)
		if not _check(smoothstep(2.2, 3.4, k2) < 0.01, "%s must not be painted terracotta (k %.2f)" % [c2.to_html(false), k2]):
			return false
	print("  E: courtyard: %.0f m grey tiles in world space, the terracotta layer cut from the plan; the shared paving material untouched" % FPTUCampusBuilder.PAVING_TILE_M)
	return true


## Emoji, dingbats, arrows-as-emoji, the open box and variation selectors (plain arrows U+2190..2193 are the game's key names).
func _symbols(text: String) -> String:
	var bad: String = ""
	for i: int in range(text.length()):
		var c: int = text.unicode_at(i)
		if c >= 0x1F000 or (c >= 0x2600 and c <= 0x27BF) or (c >= 0x2B00 and c <= 0x2BFF) or (c >= 0x2300 and c <= 0x23FF) \
				or c == 0x2423 or c == 0xFE0F or c == 0x2026:
			bad += char(c)
	return bad


func _part_f() -> bool:
	for path: String in ["res://scripts/Stage4_Vovinam.gd", "res://scripts/Stage5_Canteen.gd", "res://scenes/Stage4_Vovinam.tscn", "res://scenes/Stage5_Canteen.tscn"]:
		var bad: String = _symbols(FileAccess.get_file_as_string(path))
		if not _check(bad == "", "%s still has emoji / symbol glyphs: %s" % [path, bad]):
			return false
	var sm: String = FileAccess.get_file_as_string("res://scripts/StageManager.gd")
	var i0: int = sm.find("quick_close.text")
	var line: String = sm.substr(i0, sm.find("\n", i0) - i0) if i0 >= 0 else ""
	if not _check(line != "" and _symbols(line) == "" and line.contains("[ESC]"), "the hub close button text: %s" % line):
		return false
	for it: Dictionary in (load("res://scripts/Stage5_Canteen.gd") as GDScript).get_script_constant_map()["SHOP_ITEMS"]:
		if not _check(not it.has("icon") and _symbols(String(it["name"])) == "", "shop item %s carries an icon" % String(it["id"])):
			return false
	print("  F: no emoji in the Màn 4 / Màn 5 texts and scenes, nor on the hub close button")
	return true


func _part_g() -> bool:
	var cs: Script = load("res://scripts/story/StoryIntroCards.gd")
	var typed_at: float = float((cs.get("TYPE") as Array)[1])
	var gone_at: float = float((cs.get("EMAIL") as Array)[1])
	var stamp_at: float = float(cs.get("STAMP_AT"))
	if not _check(gone_at - typed_at >= 2.5 and stamp_at - typed_at >= 1.5, "the email body is readable %.1f s (want 2.5+), %.1f s before the stamp (want 1.5+)" % [gone_at - typed_at, stamp_at - typed_at]):
		return false
	var cards: StoryIntroCards = StoryIntroCards.new()
	root.add_child(cards)
	cards.update(stamp_at + 0.5)
	await process_frame
	await process_frame
	if not is_instance_valid(cards):
		return false
	cards.update(stamp_at + 0.5)
	var body: Rect2 = cards.email_body.get_global_rect()
	var st: Rect2 = cards.stamp.get_global_rect()
	# the stamp is tilted 12 degrees about its centre: its lowest corner dips by half its width times sin(12 deg)
	var dip: float = st.size.x * 0.5 * sin(deg_to_rad(12.0)) + st.size.y * 0.5 * (cos(deg_to_rad(12.0)) - 1.0)
	var stamp_bottom: float = st.get_center().y + st.size.y * 0.5 + dip
	var cover: float = clampf((stamp_bottom - body.position.y) / maxf(body.size.y, 1.0), 0.0, 1.0)
	if not _check(cards.stamp.visible and cards.email_box.visible and body.size.y > 20.0 and cover <= 0.2,
			"the stamp covers %.0f %% of the email body's height (body %s, stamp %s)" % [cover * 100.0, str(body), str(st)]):
		return false
	var card: Rect2 = cards.email_box.get_global_rect()
	if not _check(stamp_bottom > card.position.y + 20.0 and st.get_center().y < body.position.y, "the stamp must still land on the card's header (stamp y %.0f..%.0f, card %.0f..%.0f, body from %.0f)" % [st.position.y, stamp_bottom, card.position.y, card.end.y, body.position.y]):
		return false
	print("  G: email readable %.1f s, stamp %.1f s after it is typed, covering %.0f %% of the body's height (stamp y %.0f..%.0f, card %.0f..%.0f, body from %.0f)" % [gone_at - typed_at, stamp_at - typed_at, cover * 100.0, st.position.y, stamp_bottom, card.position.y, card.end.y, body.position.y])
	cards.queue_free()
	return true


func _subs_text(tl: CineTimeline) -> String:
	var out: String = ""
	for s: Dictionary in tl.subs:
		out += String(s["text"]) + "\n"
	return out


## The story's own state decides (end_d._bribed -> StoryDirector.ending_state): set in memory on the autoload, put back.
func _end_d_from_story() -> bool:
	var sd: Node = root.get_node_or_null("StoryDirector")
	if not _check(sd != null and sd.has_method("ending_state"), "no StoryDirector autoload"):
		return false
	var ev0: Array = (sd.get("evidence") as Array).duplicate()
	var ch0: Dictionary = (sd.get("choices") as Dictionary).duplicate(true)
	var all7: Array[String] = ["E1", "E2", "E3", "E4", "E5", "E6", "E7"]
	var ok: bool = true
	for case: Array in [[all7, "take", true], [all7, "refuse", false], [all7.slice(0, 5), "take", false]]:
		var ev: Array[String] = []
		ev.assign(case[0])
		sd.set("evidence", ev)
		var ch: Dictionary = ch0.duplicate(true)
		ch["bribe"] = String(case[1])
		sd.set("choices", ch)
		var tl: CineTimeline = CineTimeline.load_slot("end_d")
		var text: String = _subs_text(tl)
		var bribe_lines: bool = text.contains("vali") and not text.contains("Bằng chứng chưa đủ")
		if bribe_lines != bool(case[2]):
			ok = false
			_check(false, "end_d with %d pieces and bribe '%s': bribe lines %s, want %s" % [(case[0] as Array).size(), String(case[1]), str(bribe_lines), str(case[2])])
			break
	var back: Array[String] = []
	back.assign(ev0)
	sd.set("evidence", back)
	sd.set("choices", ch0)
	return ok


func _part_h() -> bool:
	if not _end_d_from_story():
		return false
	var gd: GDScript = load("res://scripts/cine/timelines/end_d.gd") as GDScript
	var all7: Array = ["E1", "E2", "E3", "E4", "E5", "E6", "E7"]
	if not _check(gd.call("bribe_path", {"evidence": all7, "choices": {"bribe": "take"}}) and not gd.call("bribe_path", {"evidence": all7.slice(0, 5), "choices": {"bribe": "take"}})
			and not gd.call("bribe_path", {"evidence": all7, "choices": {"bribe": "refuse"}}), "end_d.bribe_path: only the bribe with all 7 pieces"):
		return false
	var plain: CineTimeline = gd.new()
	plain.set("bribed", false)
	plain.build()
	var bribe: CineTimeline = gd.new()
	bribe.set("bribed", true)
	bribe.build()
	var tp: String = _subs_text(plain)
	var tb: String = _subs_text(bribe)
	if not _check(tp.contains("Bằng chứng chưa đủ") and not tp.contains("vali"), "ending D without the bribe must keep the missing-evidence lines"):
		return false
	if not _check(tb.contains("vali") and not tb.contains("Bằng chứng chưa đủ") and not tb.contains("Còn thiếu"), "ending D on the bribe path still blames missing evidence:\n%s" % tb):
		return false
	if not _check(plain.subs.size() == bribe.subs.size() and is_equal_approx(plain.length, bribe.length), "both versions of ending D keep the same timing"):
		return false
	for i: int in range(plain.subs.size()):
		if not _check(is_equal_approx(float(plain.subs[i]["r"]), float(bribe.subs[i]["r"])) and is_equal_approx(float(plain.subs[i]["dur"]), float(bribe.subs[i]["dur"])), "ending D line %d moved" % i):
			return false
	print("  H: ending D: missing-evidence lines by default, the suitcase lines on the bribe path, same timing")
	return true
