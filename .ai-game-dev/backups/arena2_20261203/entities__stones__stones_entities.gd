class_name StoneEntity
extends ECSEntity
## A boulder. Blocks its cell and bends the arus (see RiverGrid).

const SIZE := Vector2(18, 14)
const COLOR := Color(0.24, 0.24, 0.28, 1.0)
const ARROW_COLOR := Color(1, 1, 1, 0.7)

var _bend : Vector2i = Vector2i.ZERO

func setup(ecs_world : ECSWorld, grid : RiverGrid, stone : StoneDefinition) -> void:
	position = grid.cell_to_world(stone.cell)
	_bend = stone.direction_vector()
	_register(ecs_world)
	world.add_component(entity_id, GridPositionComponent.new(stone.cell, stone.cell))
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(-SIZE * 0.5, SIZE), COLOR)
	var tip := Vector2(0, 4 * _bend.y)
	draw_line(-tip, tip, ARROW_COLOR, 1.0)
	draw_line(tip, tip + Vector2(-2, -2 * _bend.y), ARROW_COLOR, 1.0)
	draw_line(tip, tip + Vector2(2, -2 * _bend.y), ARROW_COLOR, 1.0)
