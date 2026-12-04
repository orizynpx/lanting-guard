class_name MoveJukungEffect
extends ItemEffect
## Dayung: moves a jukung to an empty tile next to it.

@export var distance : int = 1

const DIRECTIONS : Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]

func describe() -> String:
	return "Pindah jukung %d tile" % distance

func needs_destination() -> bool:
	return true

func destination_offsets(context : ItemContext) -> Array[Vector2i]:
	var result : Array[Vector2i] = []
	var grid_pos : GridPositionComponent = context.world.get_component(context.target_id, GridPositionComponent)
	if grid_pos == null:
		return result
	for direction in DIRECTIONS:
		var offset := direction * distance
		if context.grid.can_place_boat(grid_pos.cell + offset):
			result.append(offset)
	return result

func apply(context : ItemContext) -> bool:
	var grid_pos : GridPositionComponent = context.world.get_component(context.target_id, GridPositionComponent)
	if grid_pos == null:
		return false
	if not destination_offsets(context).has(context.cell - grid_pos.cell):
		return false
	var node := context.world.get_node(context.target_id)
	var from := node.position if node else Vector2.ZERO
	if not context.units.move_unit(context.target_id, context.grid.cell_to_world(context.cell)):
		return false
	if node:
		var to := context.grid.cell_to_world(context.cell)
		ItemFx.slide(node, from, to, 0.3)
		ItemFx.tilt(node, to.x - from.x if not is_equal_approx(to.x, from.x) else to.y - from.y)
		play_pop(context, to)
		if context.fx:
			context.fx.splash(from)
	return true
