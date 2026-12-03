class_name StunSystem
extends ECSSystem

func process(world : ECSWorld, delta : float) -> void:
	for id in world.query([StunComponent]):
		var stun : StunComponent = world.get_component(id, StunComponent)
		stun.remaining -= delta
		if stun.remaining <= 0.0:
			world.remove_component(id, StunComponent)

## Stuns an entity, keeping the longer of the current and the new duration.
static func apply(world : ECSWorld, entity_id : int, seconds : float) -> void:
	var stun : StunComponent = world.get_component(entity_id, StunComponent)
	if stun == null:
		world.add_component(entity_id, StunComponent.new(seconds))
	else:
		stun.remaining = maxf(stun.remaining, seconds)
