class_name JukungShieldSystem
extends ECSSystem
## Dapra: once per shield, a jukung that would be destroyed survives with 1 HP.
## When the shield ends, the bonus HP is taken back (never below 1).
## Runs after ContactSystem and before HealthSystem.

func process(world : ECSWorld, delta : float) -> void:
	for id in world.query([JukungShieldComponent, HealthComponent]):
		var shield : JukungShieldComponent = world.get_component(id, JukungShieldComponent)
		var health : HealthComponent = world.get_component(id, HealthComponent)
		if health.current <= 0 and not shield.saved:
			health.current = 1
			shield.saved = true
		shield.remaining -= delta
		if shield.remaining <= 0.0:
			health.max = maxi(1, health.max - shield.bonus_hp)
			health.current = clampi(health.current, 1, health.max) if health.current > 0 else 0
			world.remove_component(id, JukungShieldComponent)
