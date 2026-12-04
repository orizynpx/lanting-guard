class_name ShieldEffect
extends ItemEffect
## Dapra: +HP for a while and survives one fatal hit with 1 HP.

@export var bonus_hp : int = 2
@export var seconds : float = 6.0

func describe() -> String:
	return "+%d HP, cegah karam" % bonus_hp

func apply(context : ItemContext) -> bool:
	var health : HealthComponent = context.world.get_component(context.target_id, HealthComponent)
	if health == null:
		return false
	var shield : JukungShieldComponent = context.world.get_component(context.target_id, JukungShieldComponent)
	if shield:
		shield.remaining = maxf(shield.remaining, seconds)
	else:
		health.max += bonus_hp
		health.current += bonus_hp
		context.world.add_component(context.target_id, JukungShieldComponent.new(bonus_hp, seconds))
	var node := context.world.get_node(context.target_id)
	if node:
		play_pop(context, node.position, PlayerUnitEntity.SHIELD_COLOR)
		ItemFx.pop(node)
		if context.fx:
			context.fx.float_text(node.position, "Perisai +%d HP" % bonus_hp, PlayerUnitEntity.SHIELD_COLOR)
	return true
