class_name EnergyDropTrait
extends TrashTrait
## Kardus: 20% chance to give 1 Energi when destroyed.

@export_range(0.0, 1.0) var chance : float = 0.2
@export var amount : int = 1

func apply_to(world : ECSWorld, entity_id : int) -> void:
	world.add_component(entity_id, EnergyDropComponent.new(chance, amount))
