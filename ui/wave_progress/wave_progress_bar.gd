class_name WaveProgressBar
extends Control
## Combat progress (48x9 gameplay px, drawn at 5x): one segment per wave, filling from the right
## (where the trash comes from) toward the left as waves are cleared. The bar keeps its size;
## more waves = more segment ticks.

const PX := PixelArt.SCALE
const EMPTY : Texture2D = preload("res://assets/sprites/ui/hud/progress_bar_wave_empty.png")
const FILLED : Texture2D = preload("res://assets/sprites/ui/hud/progress_bar_wave_filled.png")
const SIZE := Vector2i(48, 9)
## Columns (gameplay px) of the fill channel: x 2..45, rows 2..5.
const FILL_LEFT := 2
const FILL_RIGHT := 45
const FILL_TOP := 2
const FILL_ROWS := 4
const FILLED_EDGE := Color(0.141, 0.322, 0.231, 1)
## Wave dividers on the empty bar: the bar's light wood colour, so the segments read before any fill.
const EMPTY_TICK := Color(0.859, 0.643, 0.388, 1)

var waves : int = 1
var ratio : float = 0.0

func _init() -> void:
	custom_minimum_size = Vector2(SIZE) * PX
	mouse_filter = Control.MOUSE_FILTER_PASS

func set_state(new_waves : int, new_ratio : float) -> void:
	new_waves = maxi(1, new_waves)
	new_ratio = clampf(new_ratio, 0.0, 1.0)
	if new_waves == waves and is_equal_approx(new_ratio, ratio):
		return
	waves = new_waves
	ratio = new_ratio
	queue_redraw()

func _draw() -> void:
	draw_texture_rect(EMPTY, Rect2(Vector2.ZERO, Vector2(SIZE) * PX), false)
	var span := FILL_RIGHT - FILL_LEFT + 1
	var columns := floori(ratio * span)
	var fill_left := FILL_RIGHT + 1 - columns
	if columns > 0:
		var src := Rect2(fill_left, 0, columns, SIZE.y)
		draw_texture_rect_region(FILLED, Rect2(src.position * PX, src.size * PX), src)
		if columns < span:
			# Close the cut end of the fill with the fill's outline colour.
			_column(fill_left, FILLED_EDGE)
	for i in range(1, waves):
		var x := FILL_RIGHT + 1 - roundi(float(i) * span / waves)
		if x >= fill_left and columns > 0:
			_column(x, FILLED_EDGE)
		else:
			# Inside the empty channel only (rows 3-4), so the bar's frame stays intact.
			_column(x, EMPTY_TICK, FILL_TOP + 1, FILL_ROWS - 2)

func _column(x : int, color : Color, top : int = FILL_TOP, rows : int = FILL_ROWS) -> void:
	draw_rect(Rect2(Vector2(x, top) * PX, Vector2(1, rows) * PX), color)
