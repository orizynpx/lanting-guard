class_name RiverGridDebugView
extends Node2D
## Placeholder visuals: checkerboard cells, base column, and one arrow per cell current.

const LIGHT := Color(1, 1, 1, 0.10)
const DARK := Color(0, 0, 0, 0.10)
const BASE := Color(0.6, 0.3, 0.2, 0.25)
const ARROW := Color(1, 1, 1, 0.55)
const ARUS := Color(0.3, 0.75, 1.0, 0.18)

var grid : RiverGrid

func _ready() -> void:
	if grid:
		grid.arus_changed.connect(queue_redraw)
	queue_redraw()

func _draw() -> void:
	if grid == null:
		return
	var size := grid.cell_size
	draw_rect(Rect2(Vector2(grid.origin.x - grid.cell_size.x, grid.origin.y), Vector2(grid.cell_size.x, grid.rows * grid.cell_size.y)), BASE)
	for row in grid.rows:
		for col in grid.cols:
			var cell := Vector2i(col, row)
			draw_rect(Rect2(grid.origin + Vector2(cell) * grid.cell_size, size), LIGHT if (col + row) % 2 == 0 else DARK)
			if grid.is_arus_cell(cell):
				draw_rect(Rect2(grid.origin + Vector2(cell) * grid.cell_size, size), ARUS)
			if not grid.is_stone(cell):
				_draw_arrow(grid.cell_to_world(cell), Vector2(grid.flow_at(cell)).normalized())

func _draw_arrow(center : Vector2, direction : Vector2) -> void:
	var head := center + direction * 3.0
	var side := Vector2(-direction.y, direction.x)
	draw_line(center - direction * 3.0, head, ARROW, 1.0)
	draw_line(head, head - direction * 2.0 + side * 2.0, ARROW, 1.0)
	draw_line(head, head - direction * 2.0 - side * 2.0, ARROW, 1.0)
