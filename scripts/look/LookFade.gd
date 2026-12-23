# File: res://scripts/look/LookFade.gd
# Wave 11 look3 (spec 14.11): the time of day changes with a FADE_S cross-fade. FreeRoam.set_time_of_day calls cross(self)
# before it changes anything: the last drawn frame is laid over the new one, under every HUD layer, and fades out. Nothing
# happens headless, outside the tree, before the roam is ready, while the tree is paused, in a cinematic (its own black
# frame hides the change) or in a story mission. A running fade goes at once (drop) when a CinePlayer enters the roam, the
# tree pauses or a story mission starts: its tween would stand still and the old picture would cover what follows.
class_name LookFade
extends CanvasLayer

const FADE_S: float = 1.5
const LAYER: int = -1

static var _live: WeakRef = null

var picture: TextureRect
var _roam: Node


static func allowed(roam: Node) -> bool:
	return roam != null and roam.is_inside_tree() and roam.is_node_ready() and DisplayServer.get_name() != "headless" \
		and not roam.get_tree().paused and roam.get("cine_player") == null and not _in_mission(roam)


static func _in_mission(roam: Node) -> bool:
	return roam.has_method("story_mission_active") and bool(roam.call("story_mission_active"))


## Returns the fade, or null when it stays out.
static func cross(roam: Node) -> LookFade:
	if not allowed(roam):
		return null
	var img: Image = roam.get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		return null
	return lay(roam, ImageTexture.create_from_image(img))


## The picture over the world for FADE_S. A second change during the fade replaces the first.
static func lay(roam: Node, tex: Texture2D) -> LookFade:
	var old: LookFade = _live.get_ref() as LookFade if _live != null else null
	if old != null:
		old.drop()
	var f := LookFade.new()
	f.name = "LookFade"
	f.layer = LAYER
	f.picture = TextureRect.new()
	f.picture.texture = tex
	f.picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	f.picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	f.add_child(f.picture)
	f._roam = roam
	roam.add_child(f)
	roam.child_entered_tree.connect(f._on_roam_child)
	_live = weakref(f)
	var tw: Tween = f.create_tween()
	tw.tween_property(f.picture, "modulate:a", 0.0, FADE_S).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(f.queue_free)
	return f


## Gone now: hidden in this frame, freed at its end.
func drop() -> void:
	if is_queued_for_deletion():
		return
	visible = false
	queue_free()


func _on_roam_child(n: Node) -> void:
	if n is CinePlayer:
		drop()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		drop()


## Only while the fade lives (FADE_S).
func _process(_delta: float) -> void:
	if _in_mission(_roam):
		drop()
