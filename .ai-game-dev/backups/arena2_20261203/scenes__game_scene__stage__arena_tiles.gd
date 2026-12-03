class_name ArenaTiles
extends Node2D
## Dark tiles of the arena grid, in a checkerboard whose bottom-right cell is dark.
## The sprite is 26x22 on a canonical 24x20 cell: it is centred on the cell and the extra pixel on
## each side overflows. All tiles share one clock, so every dark tile shows the same frame.

const TEXTURE : Texture2D = preload("res://assets/sprites/arena/dark_tile.png")
const FRAME_COUNT := 6
const FRAME_SIZE := Vector2(26, 22)

## Animation speed in frames per second.
@export var fps : float = 8.0

var grid : RiverGrid
var _time := 0.0
var _frame := 0

func _process(delta : float) -> void:
	_time += delta
	var frame := int(_time * fps) % FRAME_COUNT
	if frame != _frame:
		_frame = frame
		queue_redraw()

func _draw() -> void:
	if grid == null:
		return
	var source := Rect2(Vector2(_frame * FRAME_SIZE.x, 0), FRAME_SIZE)
	for row in grid.rows:
		for col in grid.cols:
			if not is_dark(col, row):
				continue
			var top_left := (grid.cell_to_world(Vector2i(col, row)) - FRAME_SIZE * 0.5).round()
			draw_texture_rect_region(TEXTURE, Rect2(top_left, FRAME_SIZE), source)

## True for the cells that get a dark tile. The bottom-right cell is always dark.
func is_dark(col : int, row : int) -> bool:
	return (col + row) % 2 == (grid.cols - 1 + grid.rows - 1) % 2
