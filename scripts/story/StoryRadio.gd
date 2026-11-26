# File: res://scripts/story/StoryRadio.gd
# Radio chatter and typed text presentation (master plan 2026-10-29 Q5 "information moves to radio chatter during gameplay",
# plan 2026-10-29-w2-story T4). A small Node that types a line into a Label letter by letter with the speaker's blip voice
# (DialogueVoice) and shows the "Dịch:" line once the line is complete:
#   say(label, speaker_id, line, dich)      radio line: "<PREFIX>: line" + "\nDịch: dich" (Anh Duy keeps "ANH DUY (bộ đàm)")
#   type_text(label, head, body, tail, voice)  any typed text (the phone toast: head "Phúc: ", no tail)
#   step(dt)                                 advances the typing on the host's clock (missions: their mission clock)
#   reveal() / done() / min_secs()           the whole text at once / typing finished / the time a line needs on screen
# StoryMission.radio() / radio_as() use it; SCRIPTS holds the chatter each mission beat plays on its own clock (lines cut
# from the dialogue cinematics, Q5 pacing): [t (mission seconds), speaker id, line, dich ("" = none), keep]. A line waits
# while another radio line is on screen. Mission streams may add or replace a beat's lines here.
# Wave 8 (spec 17.1): the optional fifth field `true` = "keep on retry": after THỬ LẠI only the lines that carry an
# instruction play again (StoryMission skips the others, keep_on_retry()). The Day 7 lines live in CastD7.RADIO (four
# fields): there Anh Duy's lines are the instructions (each has its "Dịch:" line) and Lọ's are taunts, so lines() gives
# Anh Duy's the fifth field.
# Wave 9 (stream dojo, spec 17.2): when Anh Duy's "Dịch:" line carries a key ("Giữ [X] đứng im", "giữ E"), it shows
# at once, first, while the jargon types under it, and the radio panel (the label's PanelContainer) is highlighted with
# KEY_BORDER until a line without a key comes (has_key(), key_first).
class_name StoryRadio
extends Node

const PREFIX: Dictionary = {"anh_duy": "ANH DUY (bộ đàm)", "mr_t": "MR.T (điện thoại)", "linh": "LINH (tai nghe)",
	"phuc": "PHÚC (điện thoại)", "chu_bay": "CHÚ BẢY (bộ đàm)",
	"thi_lo": "THỊ LỌ (loa)"}
const READ_PAD: float = 1.6     # seconds a line stays after it finished typing (min_secs)
const KEY_BORDER := Color("#FFD23F")
const KEY_BORDER_W: int = 3
const VOICE_DB: float = -10.0
## beat id -> [[t, speaker, line, dich (, keep on retry)], ...] (mission clock seconds, in order)
const SCRIPTS: Dictionary = {
	"d1_stakeout": [
		[9.0, "mr_t", "Chụp rõ mặt shipper đủ 3 cảnh là được. Đừng xông vào nha em.", "", true],
		[24.0, "mr_t", "Bãi xe có bảo vệ đi tuần đó em. Thấy ổng thì núp phía bên kia xe.", "", true]],
	"d1_chase": [
		[12.0, "chu_bay", "Thằng mũ đỏ chạy về phía cổng Tây đó con! Lu đuổi không kịp!", ""]],
	"d2_chase": [
		[14.0, "anh_duy", "Tụi nó ping nhau 2h, payload trên Nguyễn Xiển, chạy convoy.", "Hàng đi cả đoàn trên Nguyễn Xiển."],
		[46.0, "anh_duy", "Con Sói Xám lag 200ms đó e, aggro nó là nó tilt liền.", "Chọc tức nó là nó chạy ẩu.", true]],
	"d2_bridge": [
		[8.0, "anh_duy", "Đàn em nó về hết rồi, gầm cầu chỉ còn mình nó, 1v1 đi e.", "Chỉ còn mình nó, đánh tay đôi đi."]],
	"d3_gunfight": [
		[16.0, "anh_duy", "Hàng của Alexander order từ một IP lạ lắm, a đang trace.", "Có người khác đứng sau Alexander."]],
	"d3_crates": [
		[20.0, "anh_duy", "Mỗi thùng kính là một suất thi hộ đó e, smash hết.", "Đập hết, đừng chừa thùng nào.", true]],
	"d5_stealth": [
		[10.0, "anh_duy", "Server nằm sau phòng UPS, ping 10.13.0.7 là đúng chỗ.", "Đi tới phòng máy cuối hầm.", true]],
	"d5_gunfight": [
		[12.0, "anh_duy", "Za Mẫn deploy guard theo sprint đó e, hết wave là hết.", "Bắn hết đợt này là xong.", true]],
	"d6_shop": [
		[24.0, "anh_duy", "Cam quán push lên cloud của bả 5s một lần, a loop feed cũ rồi, e cứ diễn tự nhiên.", "Anh che camera rồi, cứ làm như nhân viên thật.", true],
		[58.0, "phuc", "Tao ngồi quán cà phê đối diện nè. Bả cứ ngó ra cửa hoài, chắc đang chờ hàng.", ""]],
	"d6_backroom": [
		[4.0, "anh_duy", "Hộp nhạc trong đó hay tự kêu, con guard sẽ chạy lại tắt. Lúc nó quay lưng thì men tường trái ra két.", "Hộp nhạc kêu thì bảo vệ ra tắt: lúc đó đi sát tường trái ra két.", true],
		[14.0, "anh_duy", "Két đời cũ, a brute force mã giùm. E đứng sát rồi giữ E là xong.", "Đứng sát két, giữ E, anh lo phần mã.", true]],
	"d6_boat": [
		[16.0, "anh_duy", "Cano bả độ máy, top speed hơn e một xíu. Đừng nhả ga là bám được.", "Cano bà ta nhanh hơn chút, cứ giữ ga.", true],
		[44.0, "phuc", "Tao đứng trên cầu thấy tụi mày nè! Phía trước có sà lan bắn pháo bông, coi chừng pháo lạc!", "", true]],
}

var label: Label
var head: String = ""
var body: String = ""
var tail: String = ""
var voice: String = ""
var cps: float = 30.0
var t: float = 0.0
var n: int = 0
var blips: int = 0
var player: AudioStreamPlayer
## Wave 9: the line on the label now put its keyed "Dịch:" first (tests).
var key_first: bool = false
var _lit: PanelContainer = null            # the highlighted panel and its stylebox before
var _lit_sb: StyleBox = null
static var _key_re: RegEx = null


## The radio lines of a beat (copy; [] when it has none). Day 7 lines: CastD7 (w4-day7), Anh Duy's kept on retry.
static func lines(beat_id: String) -> Array:
	var out: Array
	if SCRIPTS.has(beat_id):
		out = (SCRIPTS[beat_id] as Array).duplicate(true)
	else:
		out = (CastD7.RADIO.get(beat_id, []) as Array).duplicate(true)   # Day 7 lines: CastD7 (w4-day7)
		for row: Variant in out:
			var r: Array = row
			if r.size() == 4:
				r.append(String(r[1]) == "anh_duy")
	return StoryVariants.radio_lines(beat_id, out)   # w9-hearing: the choice variants (spec 17.6); the keep flag rides along


## Wave 8 (spec 17.1): a line that plays again after THỬ LẠI (its fifth field; rows without one do not).
static func keep_on_retry(row: Array) -> bool:
	return row.size() > 4 and bool(row[4])


static func prefix(speaker_id: String) -> String:
	if CastD7.RADIO_PREFIX.has(speaker_id) and not PREFIX.has(speaker_id):   # Day 7 (w4-day7): Lọ on the speakers
		return String(CastD7.RADIO_PREFIX[speaker_id])
	return String(PREFIX.get(speaker_id, StoryCast.speaker(speaker_id).to_upper() if StoryCast.has(speaker_id) else speaker_id.to_upper()))


## The full text of a radio line (what the label shows once typed).
static func radio_text(speaker_id: String, line: String, dich: String) -> String:
	return "%s: %s" % [prefix(speaker_id), line] + ("\nDịch: %s" % dich if dich != "" else "")


func _init(bus: String = "Voice") -> void:   # Wave 8 (spec 15.8): voices on the Voice bus (under SFX)
	name = "StoryRadio"
	player = AudioStreamPlayer.new()
	player.name = "Voice"
	player.bus = CinePlayer._bus(bus)
	player.volume_db = VOICE_DB
	add_child(player)


## A "Dịch:" line that names a key: a bracketed key ("[X]", "[Chuột trái]") or "giữ / bấm / nhấn" and one capital letter.
static func has_key(dich: String) -> bool:
	if _key_re == null:
		_key_re = RegEx.create_from_string("\\[[^\\]]{1,16}\\]|(^|\\s)([Gg]iữ|[Bb]ấm|[Nn]hấn)\\s+[A-Z]($|[\\s,.!])")
	return _key_re.search(dich) != null


## A radio line typed into lbl with the speaker's voice. Anh Duy's keyed "Dịch:" line: first, at once, the panel lit.
func say(lbl: Label, speaker_id: String, line: String, dich: String = "") -> void:
	var v: String = DialogueVoice.voice_for(speaker_id, StoryCast.speaker(speaker_id) if StoryCast.has(speaker_id) else "")
	key_first = speaker_id == "anh_duy" and dich != "" and has_key(dich)
	if key_first:
		type_text(lbl, "Dịch: %s\n%s: " % [dich, prefix(speaker_id)], line, "", v)
	else:
		type_text(lbl, prefix(speaker_id) + ": ", line, ("\nDịch: %s" % dich) if dich != "" else "", v)
	_light(lbl, key_first)


## Types body after head (always shown); tail (e.g. the "Dịch:" line) shows once body is complete. voice "" = silent.
func type_text(lbl: Label, h: String, b: String, tl: String = "", v: String = "") -> void:
	label = lbl
	head = h
	body = b
	tail = tl
	voice = v
	t = 0.0
	n = 0
	if v != "":
		DialogueVoice.warm([v])
	cps = float(DialogueVoice.profile(v if v != "" else "generic")["cps"])
	if label:
		# fix round: shape the full text and only hide the untyped glyphs, so the label (and the HUD slot around it) has
		# its final size from the first letter: no stack below or beside it jumps while the line types
		label.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
		label.text = head + body + tail
	_apply()


func step(dt: float) -> void:
	if label == null or not is_instance_valid(label) or done():
		return
	t += dt
	var nn: int = DialogueVoice.chars_at(body, t, cps)
	if nn > n:
		var words: PackedStringArray = DialogueVoice.new_words(body, n, nn)
		if not words.is_empty() and voice != "":
			_blip(words[words.size() - 1])
		n = nn
		_apply()


func _blip(word: String) -> void:
	blips += 1
	var st: AudioStream = DialogueVoice.blip(voice, word)
	if st == null or not player.is_inside_tree():
		return
	player.stream = st
	player.play()


func reveal() -> void:
	n = body.length()
	_apply()


func done() -> bool:
	return n >= body.length()


## Seconds the current text needs on screen: typing at the voice's speed plus READ_PAD.
func min_secs() -> float:
	return float(body.length()) / maxf(cps, 1.0) + READ_PAD


## The typed part (tests).
func typed() -> String:
	return body.substr(0, n)


## The label's panel (its PanelContainer parent) highlighted while a keyed instruction shows; back when it is not.
func _light(lbl: Label, on: bool) -> void:
	if _lit != null and is_instance_valid(_lit):
		if _lit_sb != null:
			_lit.add_theme_stylebox_override("panel", _lit_sb)
		else:
			_lit.remove_theme_stylebox_override("panel")
	_lit = null
	_lit_sb = null
	var pc: PanelContainer = lbl.get_parent() as PanelContainer if lbl != null and is_instance_valid(lbl) else null
	if not on or pc == null:
		return
	var sb: StyleBox = pc.get_theme_stylebox("panel")
	_lit = pc
	_lit_sb = sb if pc.has_theme_stylebox_override("panel") else null
	var lit: StyleBoxFlat = (sb.duplicate() as StyleBoxFlat) if sb is StyleBoxFlat else StyleBoxFlat.new()
	lit.border_color = KEY_BORDER
	lit.set_border_width_all(KEY_BORDER_W)
	pc.add_theme_stylebox_override("panel", lit)


func _apply() -> void:
	if label == null or not is_instance_valid(label):
		return
	label.visible_characters = -1 if done() else head.length() + n
