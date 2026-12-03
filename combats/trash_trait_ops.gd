class_name TrashTraitOps
extends RefCounted
## What trash traits do when trash explodes or is destroyed.

## Aki Mobil: damages every jukung within radius_tiles of its cell. Explodes only once.
static func explode(world : ECSWorld, grid : RiverGrid, trash_id : int) -> void:
	var explode_comp : ExplodeComponent = world.get_component(trash_id, ExplodeComponent)
	var xform : TransformComponent = world.get_component(trash_id, TransformComponent)
	if explode_comp == null or xform == null or explode_comp.exploded:
		return
	explode_comp.exploded = true
	var center := grid.world_to_cell(xform.position)
	for id in world.query([FactionComponent, GridPositionComponent, HealthComponent]):
		var faction : FactionComponent = world.get_component(id, FactionComponent)
		if faction.type != FactionComponent.FactionType.PLAYER:
			continue
		var cell : Vector2i = (world.get_component(id, GridPositionComponent) as GridPositionComponent).cell
		if absi(cell.x - center.x) > explode_comp.radius_tiles or absi(cell.y - center.y) > explode_comp.radius_tiles:
			continue
		var health : HealthComponent = world.get_component(id, HealthComponent)
		health.current = maxi(0, health.current - explode_comp.damage)
		world.entity_damaged.emit(id, explode_comp.damage)

## Called just before a destroyed trash is removed.
static func on_destroyed(world : ECSWorld, grid : RiverGrid, trash_id : int, energy : EnergyEconomy) -> void:
	var drop : EnergyDropComponent = world.get_component(trash_id, EnergyDropComponent)
	if drop and randf() < drop.chance:
		energy.gain(drop.amount)
	var mark : MarkComponent = world.get_component(trash_id, MarkComponent)
	if mark:
		energy.gain(mark.energy_reward)
	explode(world, grid, trash_id)
