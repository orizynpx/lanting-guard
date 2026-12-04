class_name PushEffect
extends ItemEffect
## Ububan: pushes a trash back (to the right).

@export var tiles : int = 2

func describe() -> String:
	return "Dorong %d tile" % tiles

# PullEffect
func apply(context : ItemContext) -> bool:
	if context.target_id == -1:
		return false
	var node := context.world.get_node(context.target_id)
	var from := node.position if node else Vector2.ZERO
	if not TrashMoveOps.shift(context.world, context.grid, context.target_id, tiles):
		return false
	if node:
		var to : Vector2 = (context.world.get_component(context.target_id, TransformComponent) as TransformComponent).position
		ItemFx.slide(node, from, to, 0.25)
		play_pop(context, from)
		if context.fx:
			context.fx.splash(from)
	return true
