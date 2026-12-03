class_name EnrageTrait
extends TrashTrait
## LimnoGuard Rusak: speed multiplier becomes 2.0 at 50% HP.

@export_range(0.0, 1.0) var hp_ratio : float = 0.5
@export var speed_mult : float = 2.0

func apply_to(world : ECSWorld, entity_id : int) -> void:
	world.add_component(entity_id, EnrageComponent.new(hp_ratio, speed_mult))
