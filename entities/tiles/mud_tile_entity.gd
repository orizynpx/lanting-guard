class_name MudTileEntity
extends ECSEntity
## Visual of a Bola Lumpur tile. Lifetime and effect are handled by MudTileSystem.

const COLOR := Color(0.45, 0.3, 0.15, 0.55)

var _size : Vector2

func setup(ecs_world : ECSWorld, grid : RiverGrid, tile : MudTileComponent) -> void:
	position = grid.cell_to_world(tile.cell)
	_size = grid.cell_size
	_register(ecs_world)
	world.add_component(entity_id, tile)
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(-_size * 0.5, _size), COLOR)
