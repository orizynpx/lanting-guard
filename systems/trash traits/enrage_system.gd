class_name EnrageSystem
extends ECSSystem
## LimnoGuard Rusak: at or below hp_ratio of max HP, its speed multiplier becomes speed_mult.

func process(world : ECSWorld, _delta : float) -> void:
	for id in world.query([EnrageComponent, HealthComponent, CurrentFollowerComponent]):
		var enrage : EnrageComponent = world.get_component(id, EnrageComponent)
		if enrage.triggered:
			continue
		var health : HealthComponent = world.get_component(id, HealthComponent)
		if health.current <= health.max * enrage.hp_ratio:
			var follower : CurrentFollowerComponent = world.get_component(id, CurrentFollowerComponent)
			follower.speed_mult = enrage.speed_mult
			enrage.triggered = true
