extends CanvasLayer
## Autoload "SceneFader": a fade to black before every scene change and a fade back in after it.
## SceneLoader (ui/scene_fader/fading_scene_loader.gd) awaits fade_out() before changing scenes;
## the fade in runs on SceneTree.scene_changed, so any scene change gets it.

const OUT_SECONDS := 0.25
const IN_SECONDS := 0.3

var _rect : ColorRect
var _tween : Tween

func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rect = ColorRect.new()
	_rect.color = Color(0, 0, 0, 0)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_rect)
	get_tree().scene_changed.connect(fade_in)

## Fades to black; await it before changing the scene. Blocks input while dark.
func fade_out() -> void:
	_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	await _fade_to(1.0, OUT_SECONDS)

func fade_in() -> void:
	await _fade_to(0.0, IN_SECONDS)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _fade_to(alpha : float, seconds : float) -> void:
	if _tween:
		_tween.kill()
	if is_equal_approx(_rect.color.a, alpha):
		return
	_tween = create_tween().set_ignore_time_scale(true)
	_tween.tween_property(_rect, "color:a", alpha, seconds * absf(_rect.color.a - alpha))
	await _tween.finished
