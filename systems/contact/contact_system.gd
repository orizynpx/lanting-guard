class_name ContactSystem
extends ECSSystem
## Trash touching a boat or the base deals its current HP as damage and is destroyed.
## Trash that reaches the base gives no scrap.

func process(world : ECSWorld, _delta : float) -> void:
	for id in world.query([ContactComponent, HealthComponent]):
		var contact : ContactComponent = world.get_component(id, ContactComponent)
		var health : HealthComponent = world.get_component(id, HealthComponent)
		if health.current <= 0:
			world.remove_component(id, ContactComponent)
			continue
		var target_health : HealthComponent = world.get_component(contact.target_id, HealthComponent)
		if target_health == null:
			# Target (e.g. a boat) is already gone: let the trash keep flowing.
			world.remove_component(id, ContactComponent)
			continue
		if contact.is_base:
			world.remove_component(id, ScrapRewardComponent)
		var damage := health.current
		target_health.current = maxi(0, target_health.current - damage)
		world.entity_damaged.emit(contact.target_id, damage)
		health.current = 0
