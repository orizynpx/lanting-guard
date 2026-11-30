class_name StoneEntity
extends ECSEntity
## A stone in the river. Blocks its cell and bends the current (see RiverGrid).

const SIZE := 18.0
const COLOR := Color(0.24, 0.24, 0.28, 1.0)

func setup(ecs_world : ECSWorld, grid : RiverGrid, cell : Vector2i) -> void:
	position = grid.cell_to_world(cell)
	_register(ecs_world)
	world.add_component(entity_id, GridPositionComponent.new(cell, cell))
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2(-SIZE, -SIZE) * 0.5, Vector2(SIZE, SIZE)), COLOR)
