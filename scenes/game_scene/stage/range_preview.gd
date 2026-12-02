class_name RangePreview
extends Node2D
## Highlights a boat's attack pattern: its own cell (outlined) and every pattern cell inside the grid.

const VALID := Color(1, 1, 0, 0.25)
const INVALID := Color(1, 0.25, 0.25, 0.25)
const CELL_OUTLINE := Color(1, 1, 1, 0.6)

var grid : RiverGrid

var _cell : Vector2i = Vector2i.ZERO
var _offsets : Array[Vector2i] = []
var _valid : bool = true

func _ready() -> void:
	visible = false

func show_range(cell : Vector2i, offsets : Array[Vector2i], valid : bool = true) -> void:
	_cell = cell
	_offsets = offsets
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
	for offset in _offsets:
		var target := _cell + offset
		if grid.is_in_bounds(target):
			draw_rect(Rect2(grid.cell_to_world(target) - size * 0.5, size), color)
