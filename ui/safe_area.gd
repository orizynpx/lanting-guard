extends Node
## Screen padding rule (gameplay pixels): left 16, top 4, right 8, bottom 4.
## Left and right swap when the camera hole is on the right. Rechecked twice a second because
## Sensor Landscape can flip the screen at any time.

signal changed(mirrored : bool)

const SCALE : int = 5 ## 320x144 gameplay -> 1600x720 screen
const PAD_LEFT : int = 16
const PAD_TOP : int = 4
const PAD_RIGHT : int = 8
const PAD_BOTTOM : int = 4
## Set to true to test the mirrored layout on a PC.
const DEBUG_FORCE_MIRRORED : bool = false

var mirrored : bool = false

func _ready() -> void:
	var timer := Timer.new()
	timer.wait_time = 0.5
	timer.process_mode = Node.PROCESS_MODE_ALWAYS
	timer.ignore_time_scale = true
	timer.timeout.connect(_refresh)
	add_child(timer)
	timer.start()
	_refresh()

## Padding in gameplay pixels, already swapped when mirrored.
func left() -> int:
	return PAD_RIGHT if mirrored else PAD_LEFT

func right() -> int:
	return PAD_LEFT if mirrored else PAD_RIGHT

func top() -> int:
	return PAD_TOP

func bottom() -> int:
	return PAD_BOTTOM

func _refresh() -> void:
	var now := DEBUG_FORCE_MIRRORED or _camera_hole_on_right()
	if now != mirrored:
		mirrored = now
		changed.emit(mirrored)

func _camera_hole_on_right() -> bool:
	var screen_width := DisplayServer.window_get_size().x
	for cutout in DisplayServer.get_display_cutouts():
		if cutout.get_center().x > screen_width * 0.5:
			return true
	return false
