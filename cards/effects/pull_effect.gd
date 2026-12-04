class_name PullEffect
extends ItemEffect
## Kait Tarik Tambang: pulls a trash one tile closer (to the left).

@export var tiles : int = 1

func describe() -> String:
	return "Tarik %d tile" % tiles

func apply(context : ItemContext) -> bool:
	if context.target_id == -1:
		return false
	var node := context.world.get_node(context.target_id)
	var from := node.position if node else Vector2.ZERO
	if not TrashMoveOps.shift(context.world, context.grid, context.target_id, -tiles):
		return false
	if node:
		var to : Vector2 = (context.world.get_component(context.target_id, TransformComponent) as TransformComponent).position
		ItemFx.slide(node, from, to, 0.25)
		play_pop(context, to)
		if context.fx:
			# The rope comes from the river's left edge (the house side), on the trash's row.
			context.fx.rope(Vector2(context.grid.origin.x, from.y), from)
			context.fx.splash(to)
	return true
