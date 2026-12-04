class_name MarkEffect
extends ItemEffect
## Senter: marks a trash; destroying it while marked gives Energi.

@export var energy_reward : int = 3
@export var seconds : float = 8.0

func describe() -> String:
	return "Tandai: +%d Energi" % energy_reward

func apply(context : ItemContext) -> bool:
	if context.target_id == -1:
		return false
	context.world.add_component(context.target_id, MarkComponent.new(energy_reward, seconds))
	var node := context.world.get_node(context.target_id)
	if node:
		play_pop(context, node.position, ItemFx.ENERGY)
		if context.fx:
			context.fx.light_cone(node.position)
	return true
