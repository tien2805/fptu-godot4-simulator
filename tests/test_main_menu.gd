# File: res://tests/test_main_menu.gd
# Test headless MENU CHÍNH: scene nạp được, đủ nút (story Phase A2, A2-D6: TIẾP TỤC chỉ hiện khi có bản lưu, CỐT TRUYỆN
# MỚI hỏi ghi đè khi có bản lưu, CHỌN CẢNH chỉ hiện khi đã mở cảnh, không còn Bắt đầu ngày mới / Chọn màn / nhật ký), mở/đóng Hướng dẫn (có khối "Nguồn dữ liệu bản đồ" OSM +
# Microsoft, cả bảng nằm gọn trong viewport), đổi mức đồ hoạ (lưu user://settings.cfg), bảng cài đặt có hàng
# "Phong cách đồ hoạ" (Vice City / Cổ điển, đổi qua UI áp lại nền menu; chú thích nút mức đồ hoạ ở menu chính và menu
# tạm dừng đổi theo phong cách, vice không quảng cáo SDFGI / SSAO) + "Vệt sáng (trails)", thẻ tạm dừng mở
# cài đặt vẫn gọn trong viewport,
# hàng "Giảm hù dọa" ở cả hai bảng cài đặt, rồi "Cốt truyện mới" (không có bản lưu) mở màn tạo nhân vật (Esc không mở
# menu tạm dừng ở đó). Bản lưu dùng file tạm (StoryDirector.save_path), không đụng bản lưu thật.
# Chạy:  godot --headless --path . --script tests/test_main_menu.gd
extends SceneTree

const TmpUser: Script = preload("res://tests/support/tmp_user.gd")

var menu: Node
var frames: int = 0
var started: bool = false
var panel_size: Vector2 = Vector2.ZERO
var sm: Node
var fx: Node
var sd: Node
var TMP_SAVE: String = "user://test_main_menu_story_%d.cfg" % OS.get_process_id()
var TMP_UNLOCKS: String = "user://test_main_menu_unlocks_%d.cfg" % OS.get_process_id()
var TMP_CHAPTERS: String = "user://test_main_menu_chapters_%d.cfg" % OS.get_process_id()
## GameFX.settings_path during the test: never the owner's settings.cfg.
var TMP_SETTINGS: String = TmpUser.file("settings.cfg")

func _initialize() -> void:
	for pair: Array in [["StageManager", "res://scripts/StageManager.gd"], ["GameFX", "res://scripts/GameFX.gd"]]:
		if not root.has_node(pair[0]):
			var s: Script = load(pair[1])
			var n: Node = s.new()
			n.name = pair[0]
			root.add_child(n)
	sm = root.get_node("StageManager")
	fx = root.get_node("GameFX")
	sd = root.get_node("StoryDirector")
	fx.set("settings_path", TMP_SETTINGS)
	sd.set("save_path", TMP_SAVE)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_SAVE))
	StoryChapters.unlocks_path = TMP_UNLOCKS   # chapter select records on temp files too
	StoryChapters.chapters_path = TMP_CHAPTERS
	for p: String in [TMP_UNLOCKS, TMP_CHAPTERS]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	var packed: PackedScene = load("res://scenes/MainMenu.tscn")
	menu = packed.instantiate()
	root.add_child(menu)
	current_scene = menu
	print("--- TEST MENU CHÍNH ---")
	started = true

func _fail(msg: String) -> void:
	print("❌ FAILED: ", msg)
	TmpUser.cleanup()
	quit(1)

func _process(_d: float) -> bool:
	if not started:
		return false
	frames += 1
	match frames:
		10:
			for key: String in ["btn_continue", "btn_story", "btn_chapters", "btn_roam", "btn_guide", "btn_settings", "btn_quit"]:
				if menu.get(key) == null:
					_fail("thiếu nút " + key)
					return true
			for gone: String in ["btn_start", "btn_hub", "journal_rows"]:
				if menu.get(gone) != null:
					_fail("A2-D6: %s phải bị bỏ" % gone)
					return true
			if (menu.get("btn_chapters") as Button).visible:
				_fail("chưa mở cảnh nào mà vẫn hiện CHỌN CẢNH")
				return true
			if (menu.get("btn_continue") as Button).visible:
				_fail("không có bản lưu mà vẫn hiện TIẾP TỤC")
				return true
			if (menu.get("btn_story") as Button).text != "CỐT TRUYỆN":
				_fail("nhãn nút cốt truyện mới sai")
				return true
			print("  nút menu OK (TIẾP TỤC ẩn khi chưa lưu); focus = ", str(get_root().gui_get_focus_owner()))
			menu.call("_show_guide")
			if not (menu.get("guide_panel") as Control).visible:
				_fail("bảng hướng dẫn không hiện")
				return true
		13:
			# Bảng hướng dẫn (đã dàn trang) có khối "Nguồn dữ liệu bản đồ" và nằm gọn trong viewport
			var gp: Control = menu.get("guide_panel")
			var credits: Label = gp.find_child("MapCreditsText", true, false) as Label
			if credits == null or not credits.is_visible_in_tree():
				_fail("bảng hướng dẫn thiếu khối Nguồn dữ liệu bản đồ")
				return true
			if not (credits.text.contains("© OpenStreetMap contributors (ODbL)") and credits.text.contains("Building footprints © Microsoft (CDLA-Permissive-2.0)")):
				_fail("ghi công bản đồ sai: " + credits.text)
				return true
			var vp: Rect2 = root.get_visible_rect()
			var r: Rect2 = gp.get_global_rect()
			print("  bảng hướng dẫn %s trong viewport %s, ghi công: %s" % [str(r), str(vp), credits.text.replace("\n", " | ")])
			if not vp.grow(1.0).encloses(r):
				_fail("bảng hướng dẫn tràn khỏi viewport: %s" % str(r))
				return true
			menu.call("_hide_modals")
			if (menu.get("guide_panel") as Control).visible:
				_fail("bảng hướng dẫn không đóng")
				return true
			print("  hướng dẫn mở/đóng OK")
		20:
			menu.call("_set_quality", 1)
			if int(fx.get("visual_quality")) != 1:
				_fail("visual_quality không đổi")
				return true
			if not FileAccess.file_exists(TMP_SETTINGS):
				_fail("settings.cfg chưa được lưu")
				return true
			menu.call("_set_quality", 2)
			print("  đổi mức đồ hoạ + lưu settings OK")
			menu.call("_show_settings")
		23:
			# Bảng cài đặt bốn thẻ (Wave 7): gọn trong viewport, hàng phong cách đồ hoạ + gợi ý, không còn "Vệt sáng"
			var sp: Control = menu.get("settings_panel")
			var view: Node = menu.get("settings_view")
			var vp2: Rect2 = root.get_visible_rect()
			if not vp2.grow(1.0).encloses(sp.get_global_rect()):
				_fail("bảng cài đặt tràn khỏi viewport: %s" % str(sp.get_global_rect()))
				return true
			for tab: String in ["display", "audio", "controls", "gameplay"]:
				if sp.find_child("Tab_" + tab, true, false) == null or sp.find_child("Page_" + tab, true, false) == null:
					_fail("bảng cài đặt thiếu thẻ " + tab)
					return true
			if not (sp.find_child("Page_display", true, false) as Control).visible:
				_fail("bảng cài đặt phải mở ở thẻ Hiển thị")
				return true
			var opt: OptionButton = sp.find_child("ArtStyleOption", true, false) as OptionButton
			var hint: Label = sp.find_child("ArtStyleHint", true, false) as Label
			if opt == null or hint == null:
				_fail("bảng cài đặt thiếu hàng phong cách đồ hoạ / gợi ý")
				return true
			if sp.find_child("TrailsCheck", true, false) != null:
				_fail("ô Vệt sáng (không có tác dụng) phải bị bỏ")
				return true
			for nm: String in ["FullscreenCheck", "AspectCheck", "FrameCapOption", "VSyncCheck", "RenderScaleSlider", "RimLightCheck", "MouseSensSlider", "InvertYCheck", "WheelKeyOption", "ShakeSlider", "FlashSlider", "VolumeMusic"]:
				if sp.find_child(nm, true, false) == null:
					_fail("bảng cài đặt thiếu " + nm)
					return true
			# thẻ Lối chơi giữ Chế độ Dễ và hai ô hù dọa
			var page_play: Node = sp.find_child("Page_gameplay", true, false)
			for nm2: String in ["EasyModeCheck", "ReduceScaresCheck", "RandomScaresCheck"]:
				if page_play.find_child(nm2, true, false) == null:
					_fail("thẻ Lối chơi thiếu " + nm2)
					return true
			panel_size = sp.size
			var scares: CheckButton = sp.find_child("ReduceScaresCheck", true, false) as CheckButton
			if scares == null or scares.text != "Giảm hù dọa":
				_fail("bảng cài đặt thiếu ô Giảm hù dọa (A2-D14)")
				return true
			var rnd: CheckButton = sp.find_child("RandomScaresCheck", true, false) as CheckButton
			if rnd == null or rnd.text != "Hù dọa ngẫu nhiên":
				_fail("bảng cài đặt thiếu ô Hù dọa ngẫu nhiên")
				return true
			var easy: CheckButton = sp.find_child("EasyModeCheck", true, false) as CheckButton
			if easy == null or easy.text != "Chế độ Dễ":
				_fail("bảng cài đặt thiếu ô Chế độ Dễ (Q6)")
				return true
			if opt.item_count != 2 or opt.get_item_text(0) != "Xavalo City" or opt.get_item_text(1) != "Cổ điển":
				_fail("OptionButton phong cách phải có 'Xavalo City' / 'Cổ điển'")
				return true
			if not hint.text.contains("Cổ điển áp dụng đầy đủ khi vào lại màn"):
				_fail("gợi ý phong cách sai: %s" % hint.text)
				return true
			# Đổi phong cách qua UI rồi đổi lại (settings.cfg của người chơi giữ nguyên lựa chọn cũ)
			var orig: String = String(fx.get("art_style"))
			var other: String = "classic" if orig == "vice" else "vice"
			for st: String in [other, orig]:
				var idx: int = 0 if st == "vice" else 1
				opt.select(idx)
				opt.item_selected.emit(idx)
				if String(fx.get("art_style")) != st:
					_fail("chọn %s không đổi GameFX.art_style" % st)
					return true
				var vice_on: bool = menu.has_meta("vice_look")
				if vice_on != (st == "vice") or String(menu.get_meta("visual_preset", "")) != "dawn":
					_fail("đổi sang %s không áp lại preset dawn của menu (vice_look=%s)" % [st, str(menu.get_meta("vice_look", ""))])
					return true
				# vice = người PS2 (CharacterBuilder.ps2, đầu tỉ lệ thật: head_scale_default 1.0), spec vice-people-and-movement
				if CharacterBuilder.toon != (st == "classic") or CharacterBuilder.ps2 != (st == "vice") or not is_equal_approx(CharacterBuilder.head_scale_default, 1.3 if st == "classic" else 1.0):
					_fail("%s: CharacterBuilder.toon / ps2 / head_scale_default sai" % st)
					return true
				# Nút mức đồ hoạ (menu chính + menu tạm dừng) đổi chú thích theo phong cách: vice không quảng cáo SDFGI / SSAO
				var pause_btns: Array = sm.get("pause_quality_buttons")
				for q: int in range(3):
					var cap: PackedStringArray = fx.call("quality_caption", q)
					var mb: Button = sp.find_child("QualityButton%d" % q, true, false) as Button
					if mb == null or pause_btns.size() != 3:
						_fail("thiếu nút mức đồ hoạ ở menu chính / menu tạm dừng")
						return true
					var pb: Button = pause_btns[q]
					if not mb.text.contains(cap[0]) or not mb.text.contains(cap[1]) or not pb.text.contains(cap[1]):
						_fail("%s: chú thích nút mức %d chưa đổi theo phong cách (%s | %s, cần %s)" % [st, q, mb.text.replace("\n", " / "), pb.text.replace("\n", " / "), " · ".join(cap)])
						return true
					if st == "vice" and (mb.text.contains("SDFGI") or mb.text.contains("SSAO") or pb.text.contains("SDFGI") or pb.text.contains("SSAO")):
						_fail("vice: nút mức đồ hoạ còn quảng cáo tính năng cổ điển: %s" % mb.text)
						return true
				print("  %s: quality buttons %s" % [st, " | ".join(PackedStringArray([(sp.find_child("QualityButton0", true, false) as Button).text.replace("\n", " · "), (sp.find_child("QualityButton2", true, false) as Button).text.replace("\n", " · ")]))])
			var cfg := ConfigFile.new()
			cfg.load(TMP_SETTINGS)
			if String(cfg.get_value("video", "art_style", "")) != orig:
				_fail("settings.cfg không lưu video/art_style")
				return true
			# một thiết lập mới qua UI: giới hạn khung hình 120 rồi trả về 60, lưu vào file
			var cap: OptionButton = sp.find_child("FrameCapOption", true, false) as OptionButton
			for want: int in [120, 60]:
				for i: int in range(cap.item_count):
					if int(cap.get_item_metadata(i)) == want:
						cap.select(i)
						cap.item_selected.emit(i)
				cfg.load(TMP_SETTINGS)
				if int(fx.get("frame_cap")) != want or int(cfg.get_value("video", "frame_cap", -1)) != want:
					_fail("chọn giới hạn %d khung hình không đổi / không lưu GameFX.frame_cap" % want)
					return true
			var cap_hint: Label = sp.find_child("FrameCapOptionHint", true, false) as Label
			if cap_hint == null or cap_hint.text != SettingsPanel.frame_cap_hint(SettingsPanel.screen_hz(), int(fx.get("frame_cap"))):
				_fail("gợi ý giới hạn khung hình phải theo màn hình (%s)" % (cap_hint.text if cap_hint else "không có"))
				return true
			var sens: HSlider = sp.find_child("MouseSensSlider", true, false) as HSlider
			sens.value = 1.5
			if not is_equal_approx(UserPrefs.mouse_sens, 1.5):
				_fail("thanh độ nhạy chuột không đổi UserPrefs.mouse_sens")
				return true
			sens.value = 1.0
			# kéo chuột: áp dụng ngay từng nấc nhưng chỉ ghi settings.cfg một lần, khi thả (drag_ended)
			cfg.load(TMP_SETTINGS)
			var sens_file0: float = float(cfg.get_value("controls", "mouse_sens", -1.0))
			sens.drag_started.emit()
			sens.value = 1.7
			sens.value = 1.8
			cfg.load(TMP_SETTINGS)
			if not is_equal_approx(UserPrefs.mouse_sens, 1.8) or not is_equal_approx(float(cfg.get_value("controls", "mouse_sens", -1.0)), sens_file0):
				_fail("kéo thanh độ nhạy: phải áp dụng ngay nhưng chưa ghi file (%.2f, file %.2f)" % [UserPrefs.mouse_sens, float(cfg.get_value("controls", "mouse_sens", -1.0))])
				return true
			sens.drag_ended.emit(true)
			cfg.load(TMP_SETTINGS)
			if not is_equal_approx(float(cfg.get_value("controls", "mouse_sens", -1.0)), 1.8):
				_fail("thả thanh độ nhạy: phải ghi settings.cfg")
				return true
			var vm: HSlider = sp.find_child("VolumeMusic", true, false) as HSlider
			var vm0: float = vm.value
			vm.drag_started.emit()
			vm.value = 0.3
			cfg.load(TMP_SETTINGS)
			if not is_equal_approx(float(fx.call("get_volume", "Music")), 0.3) or is_equal_approx(float(cfg.get_value("audio", "vol_music", -1.0)), 0.3):
				_fail("kéo thanh Nhạc: phải áp dụng ngay nhưng chưa ghi file")
				return true
			vm.drag_ended.emit(true)
			cfg.load(TMP_SETTINGS)
			if not is_equal_approx(float(cfg.get_value("audio", "vol_music", -1.0)), 0.3):
				_fail("thả thanh Nhạc: phải ghi settings.cfg")
				return true
			vm.value = vm0
			sens.value = 1.0
			var shake_hint: bool = false
			for lb: Node in sp.find_children("*", "Label", true, false):
				if (lb as Label).text.contains("trừ cảnh phim"):
					shake_hint = true
			if not shake_hint:
				_fail("gợi ý Rung màn hình phải nói rõ: trừ cảnh phim")
				return true
			view.call("show_tab", "controls")
			print("  bảng cài đặt bốn thẻ: phong cách %s <-> %s áp lại menu, giới hạn khung hình + độ nhạy chuột lưu OK" % [orig, other])
		24:
			# đổi thẻ: bảng giữ nguyên kích thước (các trang cuộn trong một chiều cao cố định) và vẫn gọn trong viewport
			var sp4: Control = menu.get("settings_panel")
			if not sp4.size.is_equal_approx(panel_size) or not root.get_visible_rect().grow(1.0).encloses(sp4.get_global_rect()):
				_fail("đổi thẻ làm bảng cài đặt đổi kích thước / tràn viewport: %s (trước %s)" % [str(sp4.get_global_rect()), str(panel_size)])
				return true
			menu.call("_hide_modals")
			print("  bảng cài đặt giữ kích thước %s khi đổi thẻ OK" % str(panel_size))
		25:
			# Menu tạm dừng mở hộp cài đặt (có thêm hàng phong cách) vẫn nằm gọn trong màn 720 px
			sm.call("pause_game")
			sm.call("open_pause_tab", "controls")
		27:
			var box: Control = sm.get("pause_settings_box")
			var card: Node = box
			while card and not (card is PanelContainer):
				card = card.get_parent()
			var r2: Rect2 = (card as Control).get_global_rect()
			print("  thẻ tạm dừng + cài đặt: %s trong %s" % [str(r2), str(root.get_visible_rect())])
			if box.find_child("ArtStyleOption", true, false) == null:
				_fail("menu tạm dừng thiếu hàng phong cách đồ hoạ")
				return true
			if box.find_child("ReduceScaresCheck", true, false) == null:
				_fail("menu tạm dừng thiếu ô Giảm hù dọa")
				return true
			if box.find_child("RandomScaresCheck", true, false) == null:
				_fail("menu tạm dừng thiếu ô Hù dọa ngẫu nhiên")
				return true
			if box.find_child("EasyModeCheck", true, false) == null:
				_fail("menu tạm dừng thiếu ô Chế độ Dễ")
				return true
			if not root.get_visible_rect().grow(1.0).encloses(r2):
				_fail("thẻ tạm dừng tràn khỏi viewport khi mở cài đặt: %s" % str(r2))
				return true
			sm.call("resume_game")
		30:
			# có bản lưu (Ngày 0, file tạm): TIẾP TỤC hiện, CỐT TRUYỆN hỏi ghi đè
			sd.set("nav_enabled", false)
			sd.call("new_story", {"female": false, "name": "Test"})
			sd.set("nav_enabled", true)
			sd.call("reset_state")
			menu.call("_refresh_story_buttons")
			var bc: Button = menu.get("btn_continue")
			if not bc.visible or bc.text != "TIẾP TỤC – NGÀY 0":
				_fail("có bản lưu mà TIẾP TỤC không hiện đúng: %s" % bc.text)
				return true
			if not (menu.get("btn_chapters") as Button).visible:
				_fail("đã mở cảnh d0_wake mà CHỌN CẢNH không hiện")
				return true
			(menu.get("btn_story") as Button).emit_signal("pressed")
			var cp: Control = menu.get("confirm_panel")
			if not cp.visible or (menu.get("confirm_label") as Label).text != "Ghi đè bản lưu Ngày 0?":
				_fail("cốt truyện mới khi đã có bản lưu không hỏi ghi đè")
				return true
		32:
			var focus: Control = get_root().gui_get_focus_owner()
			if focus == null or focus.name != "ConfirmNo":
				_fail("hộp hỏi ghi đè không nhận focus bàn phím (focus = %s)" % str(focus))
				return true
			var cp: Control = menu.get("confirm_panel")
			menu.call("_hide_modals")
			if cp.visible:
				_fail("hộp hỏi ghi đè không đóng")
				return true
			print("  bản lưu: TIẾP TỤC – NGÀY 0 + hỏi ghi đè OK")
		40:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_SAVE))
			menu.call("_refresh_story_buttons")
			if (menu.get("btn_continue") as Button).visible:
				_fail("xoá bản lưu mà TIẾP TỤC vẫn hiện")
				return true
			(menu.get("btn_story") as Button).emit_signal("pressed")
		120:
			var cs: Node = current_scene
			print("  sau Cốt truyện mới: current_scene = ", (cs.name if cs else "null"))
			if cs == null or cs.name != "CharacterCreator":
				_fail("không mở màn tạo nhân vật")
				return true
			if bool(sm.call("_can_pause")):
				_fail("Esc mở menu tạm dừng ở màn tạo nhân vật")
				return true
			DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_SAVE))
			for p: String in [TMP_UNLOCKS, TMP_CHAPTERS]:
				DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
			StoryChapters.unlocks_path = StoryChapters.UNLOCKS_PATH
			StoryChapters.chapters_path = StoryChapters.CHAPTERS_PATH
			TmpUser.cleanup()
			print("✅ SUCCESS: MAIN MENU → GUIDE/SETTINGS WORK, CONTINUE ONLY WITH A SAVE, NEW STORY OPENS THE CREATOR")
			quit(0)
			return true
	if frames > 600:
		_fail("timeout")
		return true
	return false
