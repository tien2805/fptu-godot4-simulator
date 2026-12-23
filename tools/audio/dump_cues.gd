# File: tools/audio/dump_cues.gd
# Writes every synthesized sound effect of the game to WAV files, with the time each took to build, so the sounds can be
# measured (tools/audio/cue_report.py) and compared before and after a change; the owner can also just play the files.
# Sound effects only: the game never synthesizes music. Nothing is read from or written to user://.
# Run:  CUE_OUT=C:/some/folder bash tools/gdtest.sh tools/audio/dump_cues.gd
#   <bank>__<cue>.wav and times.tsv (file, milliseconds) land in CUE_OUT.
extends SceneTree

const GFX: Array[String] = ["tick", "beep", "pop", "hit", "thud", "drum", "miss", "error", "heart", "success", "cash", "whoosh",
	"shutter", "growl", "ring", "alarm", "jump", "slide", "typing", "explode"]

var out: String = ""
var rows: PackedStringArray = ["file\tms"]


func _initialize() -> void:
	out = OS.get_environment("CUE_OUT")
	if out == "":
		print("FAILED dump_cues: set CUE_OUT to a folder")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out)
	await process_frame
	WeaponAudio.sfx_dir = "user://no_such_sfx/"
	for c: String in CineAudio.SFX_CUES:
		_put("cine", c, func() -> AudioStreamWAV: return CineAudio._synth_sfx(c))
	for c: String in StoryAudio.CUES + StoryAudio.EXTRA + StoryAudio.POLISH:
		_put("story", c, func() -> AudioStreamWAV: return StoryAudio.synth(c))
	for c: String in WeaponAudio.CUES:
		_put("weapon", c, func() -> AudioStreamWAV: return WeaponAudio.synth(c))
	for c: String in ImpactAudio.CUES:
		_put("impact", c, func() -> AudioStreamWAV: return ImpactAudio.synth(c))
	for c: String in SwordAudio.CUES:
		_put("sword", c, func() -> AudioStreamWAV: return SwordAudio.synth(c))
	for c: String in GunAudio.CUES:
		_put("gun", c, func() -> AudioStreamWAV: return GunAudio._synth(c))
	for c: String in SfxVary.VARIANT_CUES:
		for v: int in range(1, SfxVary.VARIANTS):
			_put("variant", "%s_%d" % [c, v], func() -> AudioStreamWAV: return SfxVary.synth_variant(c, v))
	var st: Dictionary = StingerAudio.build_all()
	for c: String in st.keys():
		_put("stinger", c, func() -> AudioStreamWAV: return st[c])
	for c: String in AmbienceSynth.BEDS + AmbienceSynth.SHOTS:
		_put("amb", c, func() -> AudioStreamWAV: return AmbienceSynth.build([c]).get(c))
	var steps: Dictionary = Footsteps.build_banks()
	for s: String in steps.keys():
		_put("step", s, func() -> AudioStreamWAV: return (steps[s] as Array)[0])
	_put("voice", "hero_m", func() -> AudioStreamWAV: return DialogueVoice.synth_bank("hero_m")[0])
	var fx: Node = root.get_node_or_null(^"GameFX")
	for c: String in GFX:
		_put("gfx", c, func() -> AudioStreamWAV: return fx.call("_synth", c))
	var f := FileAccess.open(out.path_join("times.tsv"), FileAccess.WRITE)
	f.store_string("\n".join(rows) + "\n")
	f.close()
	print("SUCCESS dump_cues: %d cues in %s" % [rows.size() - 1, out])
	quit(0)


func _put(bank: String, cue: String, make: Callable) -> void:
	var t0: int = Time.get_ticks_usec()
	var w: AudioStreamWAV = make.call()
	var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	if w == null:
		print("  no stream: %s %s" % [bank, cue])
		return
	var n: String = "%s__%s.wav" % [bank, cue]
	w.save_to_wav(out.path_join(n))
	rows.append("%s\t%.2f" % [n, ms])
