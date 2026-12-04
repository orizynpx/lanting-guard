class_name HealJukungEffect
extends ItemEffect
## Palu: heals a jukung.

@export var amount : int = 2

func describe() -> String:
	return "Heal %d HP" % amount

func apply(context : ItemContext) -> bool:
	var health : HealthComponent = context.world.get_component(context.target_id, HealthComponent)
	if health == null or health.current >= health.max:
		return false
	var healed := mini(health.max, health.current + amount) - health.current
	health.current += healed
	var node := context.world.get_node(context.target_id)
	if node:
		play_pop(context, node.position, ItemFx.HEAL)
		ItemFx.pop(node)
		ItemFx.flash(node)
		if context.fx:
			context.fx.float_text(node.position, "+%d HP" % healed, ItemFx.HEAL)
	return true
