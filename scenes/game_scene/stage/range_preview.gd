class_name RangePreview
extends Node2D
## Highlights the tiles a boat can hit: its own cell (outlined) and range_tiles cells to the right.

const VALID := Color(1, 1, 0, 0.25)
const INVALID := Color(1, 0.25, 0.25, 0.25)
const CELL_OUTLINE := Color(1, 1, 1, 0.6)

var grid : RiverGrid

var _cell : Vector2i = Vector2i.ZERO
var _range_tiles : int = 0
var _valid : bool = true

func _ready() -> void:
	visible = false

func show_range(cell : Vector2i, range_tiles : int, valid : bool = true) -> void:
	_cell = cell
	_range_tiles = range_tiles
	_valid = valid
	visible = true
	queue_redraw()

func hide_range() -> void:
	visible = false

func _draw() -> void:
	if grid == null:
		return
	var size := grid.cell_size
	draw_rect(Rect2(grid.cell_to_world(_cell) - size * 0.5, size), CELL_OUTLINE, false, 1.0)
	var color := VALID if _valid else INVALID
	for i in range(1, _range_tiles + 1):
		var target := _cell + Vector2i(i, 0)
		if not grid.is_in_bounds(target):
			break
		draw_rect(Rect2(grid.cell_to_world(target) - size * 0.5, size), color)
