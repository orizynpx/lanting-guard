class_name HyacinthSystem
extends ECSSystem
## Eceng Gondok: when it touches another trash it merges into it as a shield and disappears.

const MERGE_DISTANCE := 8.0

func process(world : ECSWorld, _delta : float) -> void:
	for id in world.query([WaterHyacinthComponent, TransformComponent]):
		var hyacinth : WaterHyacinthComponent = world.get_component(id, WaterHyacinthComponent)
		var pos : Vector2 = (world.get_component(id, TransformComponent) as TransformComponent).position
		for other in world.query([CurrentFollowerComponent, HealthComponent, TransformComponent]):
			if other == id or world.has_component(other, WaterHyacinthComponent) or world.has_component(other, HyacinthShieldComponent):
				continue
			var other_pos : Vector2 = (world.get_component(other, TransformComponent) as TransformComponent).position
			if pos.distance_to(other_pos) > MERGE_DISTANCE:
				continue
			world.add_component(other, HyacinthShieldComponent.new(hyacinth.shield_hp, hyacinth.speed_penalty))
			_remove(world, id)
			break

func _remove(world : ECSWorld, id : int) -> void:
	var node := world.get_node(id)
	world.destroy_entity(id)
	if node and is_instance_valid(node):
		node.queue_free()
