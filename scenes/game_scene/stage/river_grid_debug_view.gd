class_name RiverGridDebugView
extends Node2D
## Placeholder visual: the base column.
## The checkerboard is drawn by ArenaTiles, the active arus by ArusCurrents.

const BASE := Color(0.6, 0.3, 0.2, 0.25)

var grid : RiverGrid

func _ready() -> void:
	if grid:
		grid.arus_changed.connect(queue_redraw)
	queue_redraw()

func _draw() -> void:
	if grid == null:
		return
	draw_rect(Rect2(Vector2(grid.origin.x - grid.cell_size.x, grid.origin.y), Vector2(grid.cell_size.x, grid.rows * grid.cell_size.y)), BASE)
