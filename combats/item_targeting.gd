class_name ItemTargeting
extends RefCounted
## Finds what an item card dropped at a world position targets (sheet "Barang", column Target).

## How close (world px) a drop must be to a trash to pick it.
const PICK_RADIUS := 12.0

## Returns null when the drop has no valid target for the card.
static func build(card : CardResource, world_pos : Vector2, world : ECSWorld, grid : RiverGrid, energy : EnergyEconomy, units : UnitPlacementService, parent : Node) -> ItemContext:
	var context := ItemContext.new()
	context.card = card
	context.world = world
	context.grid = grid
	context.energy = energy
	context.units = units
	context.parent = parent
	context.position = world_pos
	context.cell = grid.world_to_cell(world_pos)
	match card.item_target:
		CardResource.ItemTarget.TILE:
			if not grid.is_in_bounds(context.cell) or grid.is_stone(context.cell):
				return null
		CardResource.ItemTarget.TRASH:
			context.target_id = find_trash(world, world_pos)
			if context.target_id == -1:
				return null
		CardResource.ItemTarget.JUKUNG:
			context.target_id = grid.boat_at(context.cell)
			if context.target_id == -1:
				return null
	return context

static func find_trash(world : ECSWorld, world_pos : Vector2) -> int:
	var best_id := -1
	var best_distance := PICK_RADIUS
	for id in world.query([CurrentFollowerComponent, TransformComponent, HealthComponent]):
		var xform : TransformComponent = world.get_component(id, TransformComponent)
		var distance := xform.position.distance_to(world_pos)
		if distance <= best_distance:
			best_distance = distance
			best_id = id
	return best_id
