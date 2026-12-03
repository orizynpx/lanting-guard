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
		return true
	health.max += bonus_hp
	health.current += bonus_hp
	context.world.add_component(context.target_id, JukungShieldComponent.new(bonus_hp, seconds))
	return true
