class_name SlowSystem
extends ECSSystem

func process(world : ECSWorld, delta : float) -> void:
	for id in world.query([SlowComponent]):
		var slow : SlowComponent = world.get_component(id, SlowComponent)
		slow.remaining -= delta
		if slow.remaining <= 0.0:
			world.remove_component(id, SlowComponent)

## Adds a slow, or merges with an active one: strongest multiplier, longest time left.
static func apply(world : ECSWorld, entity_id : int, multiplier : float, duration : float) -> void:
	var slow : SlowComponent = world.get_component(entity_id, SlowComponent)
	if slow == null:
		world.add_component(entity_id, SlowComponent.new(multiplier, duration))
		return
	slow.multiplier = minf(slow.multiplier, multiplier)
	slow.remaining = maxf(slow.remaining, duration)
