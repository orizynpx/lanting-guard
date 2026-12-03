class_name ExplodeTrait
extends TrashTrait
## Aki Mobil: explodes when destroyed or on hitting a jukung.

@export var damage : int = 2
@export var radius_tiles : int = 1

func apply_to(world : ECSWorld, entity_id : int) -> void:
	world.add_component(entity_id, ExplodeComponent.new(damage, radius_tiles))
