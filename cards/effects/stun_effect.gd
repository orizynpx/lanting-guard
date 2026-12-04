class_name StunEffect
extends ItemEffect
## Lunta: the trash cannot move.

@export var seconds : float = 4.0

func describe() -> String:
	return "Stun %d dtk" % int(seconds)

func apply(context : ItemContext) -> bool:
	if context.target_id == -1:
		return false
	StunSystem.apply(context.world, context.target_id, seconds)
	var node := context.world.get_node(context.target_id)
	if node:
		play_pop(context, node.position)
		ItemFx.pop(node)
		if context.fx:
			context.fx.float_text(node.position, "Terjerat!")
	return true
