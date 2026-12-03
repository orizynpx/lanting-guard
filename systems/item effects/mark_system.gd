class_name MarkSystem
extends ECSSystem
## Senter: the mark disappears after its time.

func process(world : ECSWorld, delta : float) -> void:
	for id in world.query([MarkComponent]):
		var mark : MarkComponent = world.get_component(id, MarkComponent)
		mark.remaining -= delta
		if mark.remaining <= 0.0:
			world.remove_component(id, MarkComponent)
