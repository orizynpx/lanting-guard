class_name WaterHyacinthTrait
extends TrashTrait
## Eceng Gondok: may spawn outside arus, cannot be attacked alone, merges with other trash as a shield.

@export var shield_hp : int = 3
@export var speed_penalty : float = 0.2

func apply_to(world : ECSWorld, entity_id : int) -> void:
	world.add_component(entity_id, WaterHyacinthComponent.new(shield_hp, speed_penalty))
