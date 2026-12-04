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
	# Spreads out from the impact.
	scale = Vector2(0.2, 0.2)
	create_tween().tween_property(self, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	queue_redraw()

## Called by MudTileSystem when the mud runs out: shrinks and fades, then frees itself.
func expire() -> void:
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.3)
	tween.parallel().tween_property(self, "scale", Vector2(0.6, 0.6), 0.3)
	tween.tween_callback(queue_free)

func _draw() -> void:
	draw_rect(Rect2(-_size * 0.5, _size), COLOR)
