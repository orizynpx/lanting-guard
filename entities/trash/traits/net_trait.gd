class_name NetTrait
extends TrashTrait
## Jaring Ikan Bekas: a jukung it hits cannot attack for a while.

@export var stun_seconds : float = 2.0

func apply_to(world : ECSWorld, entity_id : int) -> void:
	world.add_component(entity_id, NetComponent.new(stun_seconds))
