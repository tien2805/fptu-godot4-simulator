# File: res://tests/test_sky_dome.gd
# Wave 11 look3 (spec 14.9, 14.11), headless: the Xavalo City sky, the clouds, the skyline.
#   A: every look (indoor too) gives a sky_vice material with its own top / horizon / band colours; a big disc at dawn and
#      sunset, a moon with stars at night only; the shader uses no TIME and no LIGHT input and leaves the detail out of the
#      radiance pass; the Sky never runs in real-time mode.
#   B: SkyDome on a stub scene: attached without a _process, tinted per look, follows a time-of-day change and the "mây"
#      row, hides in classic, passes a picked set on; its boxes stay small and far from the ground (cinematic clutter).
#   C: overcast goes to the sky, the clouds and the ring, and back.
# Run:  godot --headless --path . --script tests/test_sky_dome.gd
extends SceneTree

var failed: bool = false
var frames: int = 0
var r: Node3D
var r2: Node3D


func _initialize() -> void:
	process_frame.connect(_on_frame)


func _on_frame() -> void:
	frames += 1
	match frames:
		1:
			r = _scene()
			r2 = _scene()
		4:                       # GameFX has dressed the new nodes by now
			_a()
			_b()
		8:
			_end()


func _end() -> void:
	r.free()
	r2.free()
	_check(SkyDome.set_clouds("A") and SkyDome._live.is_empty(), "a freed dome is forgotten")
	LookSwitch.remove_row("may")
	if not failed:
		print("✅ SUCCESS: SKY DOME")
	quit(1 if failed else 0)


func _check(ok: bool, msg: String) -> bool:
	if not ok:
		print("❌ FAILED: " + msg)
		failed = true
	return ok


static func _p(m: ShaderMaterial, k: String) -> Variant:
	return m.get_shader_parameter(StringName(k))


func _a() -> void:
	var code: String = FileAccess.get_file_as_string(ViceStyle.SKY_SHADER)
	var body: String = ""
	for line: String in code.split("\n"):
		body += line.get_slice("//", 0) + "\n"
	_check(not body.contains("TIME") and not body.contains("LIGHT0") and not body.contains("POSITION"), "the sky shader uses no TIME, light or position input")
	_check(body.contains("if (!AT_CUBEMAP_PASS)"), "the disc and the stars skip the radiance pass")
	for look: String in ViceStyle.LOOKS.keys():
		_check(ViceStyle.SKY.has(look), "look %s has its sky row" % look)
		var p: Dictionary = ViceStyle.LOOKS[look]
		var e: Environment = ViceStyle._build_environment(look, p)
		var m: ShaderMaterial = e.sky.sky_material as ShaderMaterial
		if not _check(m != null and m.shader != null, "%s: a shader sky" % look):
			continue
		_check(e.sky.process_mode != Sky.PROCESS_MODE_REALTIME, "%s: the radiance map is not rendered every frame" % look)
		_check(_p(m, "top_col") == p["top"] and _p(m, "horizon_col") == p["horizon"], "%s keeps the look's top and horizon colours" % look)
		_check(_p(m, "band_col") != p["horizon"] and float(_p(m, "band_amount")) > 0.0, "%s has a third band" % look)
		_check((float(_p(m, "stars")) > 0.0) == (look == "night") and bool(_p(m, "moon")) == (look == "night"), "%s: stars and moon at night only" % look)
		var deg: float = rad_to_deg(float(_p(m, "disc_size")))
		if look in ["dawn", "sunset"]:
			_check(deg > 2.5 and float(_p(m, "halo")) >= 0.2, "%s: a large sun with a halo (%.1f deg)" % [look, deg])
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-float(p["elev"]), float(p["azim"]), 0.0)
		if look != "night":
			_check((_p(m, "disc_dir") as Vector3).distance_to(sun.basis.z) < 0.01, "%s: the disc stands where the light comes from" % look)
		sun.free()


func _scene() -> Node3D:
	var n := Node3D.new()
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = Environment.new()
	n.add_child(we)
	n.add_child(DirectionalLight3D.new())
	get_root().add_child(n)
	return n


func _b() -> void:
	ViceStyle.apply(r, "morning", 2, true)
	SkyDome.set_clouds("A")
	var d: SkyDome = SkyDome.attach(r) as SkyDome
	r.add_child(d)
	_check(d.visible and d.look == "day", "the dome starts on the scene's look (%s)" % d.look)
	_check(not d.has_method("_process") and not d.ring.has_method("_process"), "no _process")
	_check(d.find_children("*", "MeshInstance3D", true, false).size() == 2, "two draw calls: the clouds and the ring")
	for mi: MeshInstance3D in [d.clouds, d.ring]:
		var box: AABB = mi.global_transform * mi.get_aabb()
		_check(box.size.length() < 5.0 and box.position.y < -100.0, "%s: a small box out of the way" % mi.name)
		_check(mi.extra_cull_margin >= SkyDome.CULL_M and mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "%s: never culled, no shadow" % mi.name)
	var m: ShaderMaterial = d.clouds.material_override
	var ring: ShaderMaterial = d.ring.mat
	_check(_p(m, "clouds") is Texture2D and _p(ring, "skyline") is Texture2D, "both textures load")
	var day_lit: Color = _p(m, "lit_col")
	for t: Array in [["dawn", "dawn"], ["sunset", "sunset"], ["night", "night"]]:
		ViceStyle.apply(r, String(t[0]), 2, true)
		_check(d.look == String(t[1]) and _p(m, "lit_col") == SkyDome.CLOUDS[t[1]]["lit"], "%s: the clouds follow the time of day" % t[0])
	_check(day_lit != _p(m, "lit_col") and float(_p(ring, "dots")) > 0.5, "night: other clouds, lit windows on the horizon")
	ViceStyle.apply(r, "noon", 2, true)
	_check(float(_p(ring, "dots")) == 0.0, "no lit windows at noon")
	# the row
	_check(LookSwitch.has_row("may") and LookSwitch.row_keys().has("may"), "the mây row is registered")
	var few: float = float(_p(m, "cover"))
	_check(LookSwitch.pick("may", "B", false) and float(_p(m, "cover")) > few + 0.1, "many clouds cover more")
	_check(LookSwitch.describe("may") == "LOOK · mây B · nhiều mây", "label: %s" % LookSwitch.describe("may"))
	_check(not LookSwitch.pick("may", "C", false), "an unknown set is refused")
	ViceStyle.apply(r, "sunset", 2, true)
	_check(float(_p(m, "cover")) == float(SkyDome.COVER["B"]), "the pick outlives a time-of-day change")
	LookSwitch.pick("may", "A", false)
	# overcast
	d.set_overcast(1.0)
	_check(float(_p(SkyDome.sky_of(r), "overcast")) == 1.0 and (_p(m, "lit_col") as Color).is_equal_approx(SkyDome.RAIN_CLOUDS["lit"]), "overcast reaches the sky and the clouds")
	ViceStyle.apply(r, "night", 2, true)
	_check(float(_p(SkyDome.sky_of(r), "overcast")) == 1.0, "... and the rebuilt sky too")
	d.set_overcast(0.0)
	_check(float(_p(SkyDome.sky_of(r), "overcast")) == 0.0 and (_p(m, "lit_col") as Color).is_equal_approx(SkyDome.CLOUDS["night"]["lit"]), "and back")
	# another scene's look does not touch it; classic hides it
	ViceStyle.apply(r2, "noon", 2, true)
	_check(d.look == "night", "another scene's look is not ours")
	ViceStyle.restore_classic(r)
	_check(not d.visible, "classic style: no dome")
	ViceStyle.apply(r, "noon", 2, true)
	_check(d.visible and d.look == "day", "back in Xavalo City")
