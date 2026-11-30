class_name DropZoneValidator
extends RefCounted
## The battlefield is the river grid: drops are valid only on a grid cell.

var _grid : RiverGrid

func _init(grid : RiverGrid) -> void:
	_grid = grid

func is_within_battlefield(world_position : Vector2) -> bool:
	return _grid.is_in_bounds(_grid.world_to_cell(world_position))
