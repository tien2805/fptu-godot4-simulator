# File: res://tests/test_hud_slots.gd
# Headless test of HudSlots (scripts/ui/HudSlots.gd), the one owner of HUD positions (Wave 7, stream hud):
#   1. the six stacks start at their screen edge and follow `order`, with GAP px between claims;
#   2. a hidden claim (its own visible, or its CanvasLayer's) takes no room, and showing it again lays the stack out again;
#   3. a claim that would touch a rect of an earlier stack is pushed along its own stack (a wide top-left line under a
#      wide top-centre panel, a wide bottom-right name over the bottom-centre bar): problems() stays empty;
#   4. a claim that grows (a label that gets more text, "fit") moves its neighbours on the next frame;
#   5. hold / drop: {"roam": true} claims hide while a mission holds the screen, quiet() tells the rest; freeing the
#      holder drops the hold;
#   6. a freed control leaves its slot; a viewport resize lays out again (1280x720 -> 1280x800, the 16:10 design size
#      under the "expand" aspect);
#   7. nothing is laid out when nothing changed (layouts counter).
#   8. fix round: a typed radio line (StoryRadio) has its final height from the first letter, so the claims beside it do
#      not move while it types; a stack taller than the screen stays on the screen (every push is clamped).
# Run:  godot --headless --path . --script tests/test_hud_slots.gd
extends SceneTree

var frames: int = 0
var phase: int = 0
var layer: CanvasLayer
var layer2: CanvasLayer
var boxes: Dictionary = {}
var holder: Node
var fails: int = 0
var count_mark: int = 0


func _initialize() -> void:
	root.size = Vector2i(1280, 720)
	print("--- TEST HUD SLOTS ---")


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
		print("  ✗ ", msg)


func _box(n: String, size: Vector2, slot: int, order: int = 0, opts: Dictionary = {}, on: CanvasLayer = null) -> Control:
	var c := ColorRect.new()
	c.name = n
	c.custom_minimum_size = size
	c.size = size
	(on if on else layer).add_child(c)
	HudSlots.claim(c, slot, order, opts)
	boxes[n] = c
	return c


func _r(n: String) -> Rect2:
	return HudSlots.rect_of(boxes[n])


func _process(_d: float) -> bool:
	frames += 1
	match phase:
		0:
			layer = CanvasLayer.new()
			root.add_child(layer)
			layer2 = CanvasLayer.new()
			root.add_child(layer2)
			_box("tl0", Vector2(200, 40), HudSlots.TOP_LEFT, 0)
			_box("tl1", Vector2(120, 30), HudSlots.TOP_LEFT, 1)
			_box("tc1", Vector2(600, 50), HudSlots.TOP_CENTER, 1)
			_box("tc0", Vector2(440, 58), HudSlots.TOP_CENTER, 0)
			_box("tr0", Vector2(230, 80), HudSlots.TOP_RIGHT, 0, {"roam": true})
			_box("tr1", Vector2(236, 70), HudSlots.TOP_RIGHT, 10, {}, layer2)
			_box("bl0", Vector2(200, 200), HudSlots.BOTTOM_LEFT, 0)
			_box("bl1", Vector2(420, 80), HudSlots.BOTTOM_LEFT, 1)
			_box("bc0", Vector2(640, 60), HudSlots.BOTTOM_CENTER, 0)
			_box("bc1", Vector2(220, 10), HudSlots.BOTTOM_CENTER, 1)
			_box("br0", Vector2(250, 58), HudSlots.BOTTOM_RIGHT, 0)
			phase = 1
			frames = 0
		1:
			if frames < 3:
				return false
			var s: float = HudSlots.SIDE
			var g: float = HudSlots.GAP
			_check(_r("tl0").position == Vector2(s, HudSlots.TOP), "top-left starts at the corner: %s" % _r("tl0"))
			_check(is_equal_approx(_r("tl1").position.y, _r("tl0").end.y + g) and _r("tl1").position.x == s, "top-left stacks down by order: %s" % _r("tl1"))
			_check(_r("tc0").position == Vector2(420.0, HudSlots.TOP), "top-centre is centred, order 0 first even when claimed later: %s" % _r("tc0"))
			_check(is_equal_approx(_r("tc1").position.y, _r("tc0").end.y + g) and _r("tc1").position.x == 340.0, "top-centre order 1 under order 0: %s" % _r("tc1"))
			_check(is_equal_approx(_r("tr0").end.x, 1280.0 - s) and _r("tr0").position.y == HudSlots.TOP, "top-right hugs the right edge: %s" % _r("tr0"))
			_check(is_equal_approx(_r("tr1").position.y, _r("tr0").end.y + g) and is_equal_approx(_r("tr1").end.x, 1280.0 - s), "a claim on another CanvasLayer stacks in the same slot: %s" % _r("tr1"))
			_check(is_equal_approx(_r("bl0").end.y, 720.0 - HudSlots.BOTTOM) and _r("bl0").position.x == s, "bottom-left starts at the bottom: %s" % _r("bl0"))
			_check(is_equal_approx(_r("bl1").end.y, _r("bl0").position.y - g), "bottom-left stacks upward: %s" % _r("bl1"))
			_check(is_equal_approx(_r("bc0").end.y, 720.0 - HudSlots.BOTTOM) and _r("bc0").position.x == 320.0, "bottom-centre is centred: %s" % _r("bc0"))
			_check(is_equal_approx(_r("bc1").end.y, _r("bc0").position.y - g), "bottom-centre stacks upward: %s" % _r("bc1"))
			_check(_r("br0").end.is_equal_approx(Vector2(1280.0 - s, 720.0 - HudSlots.BOTTOM)), "bottom-right corner: %s" % _r("br0"))
			_check((boxes["tc0"] as Control).global_position == _r("tc0").position, "the control really sits at its rect")
			_check(HudSlots.problems().is_empty(), "no problems in the plain layout: %s" % str(HudSlots.problems()))
			# 2. hidden claims take no room
			(boxes["tc0"] as Control).visible = false
			layer2.visible = false
			phase = 2
			frames = 0
		2:
			if frames < 3:
				return false
			_check(_r("tc0") == Rect2() and _r("tc1").position.y == HudSlots.TOP, "a hidden claim gives its place to the next: %s" % _r("tc1"))
			_check(_r("tr1") == Rect2(), "a claim under a hidden CanvasLayer is not placed")
			(boxes["tc0"] as Control).visible = true
			layer2.visible = true
			# 3. wide claims: pushed past the rects of earlier stacks
			_box("tl_wide", Vector2(440, 44), HudSlots.TOP_LEFT, 2)
			_box("br_wide", Vector2(620, 50), HudSlots.BOTTOM_RIGHT, 1)
			_box("tr_wide", Vector2(390, 26), HudSlots.TOP_RIGHT, 20)
			phase = 3
			frames = 0
		3:
			if frames < 3:
				return false
			_check(_r("tc0").position.y == HudSlots.TOP, "showing the claim again restores the stack")
			_check(_r("tl_wide").position.y >= _r("tc1").end.y + HudSlots.GAP - 0.01, "a 440 px top-left line goes below the 600 px centre panel: %s vs %s" % [_r("tl_wide"), _r("tc1")])
			_check(_r("br_wide").end.y <= _r("bc1").position.y - HudSlots.GAP + 0.01, "a 620 px bottom-right name goes above the bottom-centre stack: %s vs %s" % [_r("br_wide"), _r("bc1")])
			_check(_r("tr_wide").position.y >= _r("tr1").end.y + HudSlots.GAP - 0.01 and not _r("tr_wide").intersects(_r("tc1")), "a 390 px top-right line clears the centre panel: %s" % _r("tr_wide"))
			_check(HudSlots.problems().is_empty(), "no two claims intersect: %s" % str(HudSlots.problems()))
			# 4. a "fit" label that grows
			var l := Label.new()
			l.name = "toast"
			l.text = "Ngắn"
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size = Vector2(300.0, 0.0)
			layer.add_child(l)
			HudSlots.claim(l, HudSlots.TOP_LEFT, 1, {"fit": true})
			boxes["toast"] = l
			phase = 4
			frames = 0
		4:
			if frames < 3:
				return false
			count_mark = int(_r("toast").size.y)
			(boxes["toast"] as Label).text = "Một dòng mục tiêu rất dài để nhãn phải xuống dòng nhiều lần: tới cột hồng trước căn tin, gặp Linh, rồi quay về BE6 trước khi trời tối, nhớ né bảo vệ."
			phase = 5
			frames = 0
		5:
			if frames < 4:
				return false
			_check(_r("toast").size.y > float(count_mark) + 10.0, "the label grew with its text: %d -> %s" % [count_mark, _r("toast")])
			_check(_r("tl_wide").position.y >= _r("toast").end.y + HudSlots.GAP - 0.01, "the claim under it moved down: %s" % _r("tl_wide"))
			_check(HudSlots.problems().is_empty(), "still no intersection after the growth: %s" % str(HudSlots.problems()))
			# 5. hold / drop
			_check(not HudSlots.quiet(), "not quiet before a hold")
			holder = Node.new()
			root.add_child(holder)
			HudSlots.hold(holder)
			phase = 6
			frames = 0
		6:
			if frames < 3:
				return false
			_check(HudSlots.quiet(), "quiet while a mission holds the screen")
			_check(not (boxes["tr0"] as Control).visible and _r("tr0") == Rect2(), "a roam claim is hidden while held")
			_check(_r("tr1").position.y == HudSlots.TOP, "the mission-neutral claim moves to the top of the stack: %s" % _r("tr1"))
			holder.free()
			phase = 7
			frames = 0
		7:
			if frames < 3:
				return false
			_check(not HudSlots.quiet(), "freeing the holder drops the hold")
			_check((boxes["tr0"] as Control).visible and _r("tr0").position.y == HudSlots.TOP, "the roam claim is back: %s" % _r("tr0"))
			# 6. a freed control leaves; a resize lays out again
			(boxes["tl0"] as Control).free()
			boxes.erase("tl0")
			root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND   # the 16:10 panel: 1280x800 design pixels
			root.size = Vector2i(1280, 800)
			phase = 8
			frames = 0
		8:
			if frames < 4:
				return false
			_check(_r("tl1").position.y == HudSlots.TOP, "the freed claim's place is taken: %s" % _r("tl1"))
			_check(is_equal_approx(_r("bc0").end.y, 800.0 - HudSlots.BOTTOM), "the bottom stacks follow the new height: %s" % _r("bc0"))
			_check(HudSlots.problems().is_empty(), "sound at 1280x800: %s" % str(HudSlots.problems()))
			count_mark = HudSlots.instance().layouts
			phase = 9
			frames = 0
		9:
			if frames < 10:
				return false
			_check(HudSlots.instance().layouts == count_mark, "no layout while nothing changes (%d -> %d)" % [count_mark, HudSlots.instance().layouts])
			# 8. a typed radio line keeps its height; a long prompt beside it does not jump
			var panel := PanelContainer.new()
			panel.name = "radio"
			layer.add_child(panel)
			panel.custom_minimum_size = Vector2(560, 0)
			var lbl := Label.new()
			lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			panel.add_child(lbl)
			HudSlots.claim(panel, HudSlots.BOTTOM_LEFT, 1, {"fit": true})
			boxes["radio"] = panel
			_box("prompt", Vector2(600, 30), HudSlots.BOTTOM_CENTER, 5)
			var typer := StoryRadio.new("UI")
			root.add_child(typer)
			boxes["typer"] = typer
			typer.type_text(lbl, "Linh: ", "Bên trái có hai bảo vệ đang đi tuần, đợi họ quay lưng rồi mới chạy qua dãy tủ server thứ ba, đừng để đèn pin rọi trúng.")
			typer.step(0.05)
			phase = 10
			frames = 0
		10:
			if frames < 3:
				return false
			count_mark = int(_r("radio").size.y * 1000.0 + _r("prompt").position.y)
			(boxes["typer"] as StoryRadio).step(60.0)
			_check((boxes["typer"] as StoryRadio).done(), "the line has typed out")
			phase = 11
			frames = 0
		11:
			if frames < 3:
				return false
			var now: int = int(_r("radio").size.y * 1000.0 + _r("prompt").position.y)
			_check(now == count_mark and _r("radio").size.y > 40.0, "the radio has its final height from the first letter and the prompt does not move (%d -> %d, %s)" % [count_mark, now, _r("radio")])
			# a stack taller than the screen: every claim stays on it
			for i: int in range(4):
				_box("tall%d" % i, Vector2(500, 260), HudSlots.BOTTOM_CENTER, 10 + i)
			phase = 12
			frames = 0
		12:
			if frames < 3:
				return false
			var screen := Rect2(Vector2.ZERO, root.get_visible_rect().size)
			var out: Array[String] = []
			for i: int in range(4):
				if not screen.grow(0.5).encloses(_r("tall%d" % i)):
					out.append("tall%d %s" % [i, _r("tall%d" % i)])
			_check(out.is_empty(), "a stack taller than the screen stays on it (%s)" % str(out))
			HudSlots.reset()
			if fails == 0:
				print("✅ SUCCESS: HUD SLOTS STACK, PUSH PAST EACH OTHER, GO QUIET FOR A MISSION AND FOLLOW RESIZES")
				quit(0)
			else:
				print("❌ FAILED: %d checks" % fails)
				quit(1)
			return true
	return false
