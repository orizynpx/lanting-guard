class_name TrashDamage
extends RefCounted
## Damage rules for trash.
## - A lone Eceng Gondok cannot be targeted.
## - A shield (merged Eceng Gondok) takes hits first; extra damage does not carry over.

static func is_targetable(world : ECSWorld, id : int) -> bool:
	if world.has_component(id, WaterHyacinthComponent):
		return false
	var health : HealthComponent = world.get_component(id, HealthComponent)
	return health != null and health.current > 0

static func targetable_trash(world : ECSWorld) -> Array:
	var result := []
	for id in world.query([CurrentFollowerComponent, HealthComponent, TransformComponent]):
		if is_targetable(world, id):
			result.append(id)
	return result

static func apply(world : ECSWorld, id : int, amount : int) -> void:
	if amount <= 0 or not is_targetable(world, id):
		return
	var shield : HyacinthShieldComponent = world.get_component(id, HyacinthShieldComponent)
	if shield:
		shield.hp -= amount
		if shield.hp <= 0:
			world.remove_component(id, HyacinthShieldComponent)
		world.entity_damaged.emit(id, amount)
		return
	var health : HealthComponent = world.get_component(id, HealthComponent)
	health.current = maxi(0, health.current - amount)
	world.entity_damaged.emit(id, amount)

static func trash_in_cell(world : ECSWorld, grid : RiverGrid, cell : Vector2i) -> Array:
	var result := []
	for id in targetable_trash(world):
		var xform : TransformComponent = world.get_component(id, TransformComponent)
		if grid.world_to_cell(xform.position) == cell:
			result.append(id)
	return result

## AoE 1x1: every targetable trash on the tile.
static func damage_cell(world : ECSWorld, grid : RiverGrid, cell : Vector2i, amount : int) -> void:
	for id in trash_in_cell(world, grid, cell):
		apply(world, id, amount)

static func first_in_cell(world : ECSWorld, grid : RiverGrid, cell : Vector2i) -> int:
	var ids := trash_in_cell(world, grid, cell)
	return ids[0] if not ids.is_empty() else -1
