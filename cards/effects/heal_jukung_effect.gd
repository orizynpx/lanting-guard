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
	health.current = mini(health.max, health.current + amount)
	return true
