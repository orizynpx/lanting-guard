class_name ContactSystem
extends ECSSystem
## Trash touching a jukung or the base deals its current HP as damage and is destroyed.
## - A lone Eceng Gondok sinks without damage.
## - Jaring Ikan Bekas stuns the jukung it hits; Aki Mobil explodes on hitting a jukung.

var _grid : RiverGrid

func _init(grid : RiverGrid) -> void:
	_grid = grid

func process(world : ECSWorld, _delta : float) -> void:
	for id in world.query([ContactComponent, HealthComponent]):
		var contact : ContactComponent = world.get_component(id, ContactComponent)
		var health : HealthComponent = world.get_component(id, HealthComponent)
		if health.current <= 0:
			world.remove_component(id, ContactComponent)
			continue
		var target_health : HealthComponent = world.get_component(contact.target_id, HealthComponent)
		if target_health == null:
			# Target (e.g. a jukung) is already gone: let the trash keep flowing.
			world.remove_component(id, ContactComponent)
			continue
		if world.has_component(id, WaterHyacinthComponent):
			health.current = 0
			continue
		if not contact.is_base:
			var net : NetComponent = world.get_component(id, NetComponent)
			if net:
				StunSystem.apply(world, contact.target_id, net.stun_seconds)
			TrashTraitOps.explode(world, _grid, id)
		var trash_hp := health.current
		if contact.is_base:
			target_health.current = maxi(0, target_health.current - trash_hp)
			world.entity_damaged.emit(contact.target_id, trash_hp)
			health.current = 0
			continue
		var jukung_hp := target_health.current
		target_health.current = maxi(0, jukung_hp - trash_hp)
		health.current = maxi(0, trash_hp - jukung_hp)
		world.entity_damaged.emit(contact.target_id, trash_hp)
		world.entity_damaged.emit(id, jukung_hp)
		world.remove_component(id, ContactComponent)
