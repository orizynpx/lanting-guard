class_name GridAttackSystem
extends ECSSystem
## Boats fire at the nearest living trash standing in one of their pattern cells.

var _grid : RiverGrid
var _projectiles : ProjectileSpawner

func _init(grid : RiverGrid, projectiles : ProjectileSpawner) -> void:
	_grid = grid
	_projectiles = projectiles

func process(world : ECSWorld, delta : float) -> void:
	var trash_ids := world.query([CurrentFollowerComponent, HealthComponent, TransformComponent])
	for id in world.query([GridAttackComponent, GridPositionComponent, TransformComponent]):
		if world.has_component(id, StunComponent):
			continue
		var attack : GridAttackComponent = world.get_component(id, GridAttackComponent)
		attack.timer = maxf(0.0, attack.timer - delta)
		if attack.timer > 0.0 or attack.offsets.is_empty():
			continue
		var grid_pos : GridPositionComponent = world.get_component(id, GridPositionComponent)
		var xform : TransformComponent = world.get_component(id, TransformComponent)
		var target_id := _find_target(world, trash_ids, grid_pos.cell, xform.position, attack.offsets)
		if target_id == -1:
			continue
		var target_xform : TransformComponent = world.get_component(target_id, TransformComponent)
		_projectiles.spawn(world, xform.position, target_xform.position, attack.damage, _max_distance(attack.offsets))
		attack.timer = attack.cooldown

func _find_target(world : ECSWorld, trash_ids : Array, boat_cell : Vector2i, boat_pos : Vector2, offsets : Array[Vector2i]) -> int:
	var best_id := -1
	var best_distance := INF
	for trash_id in trash_ids:
		var health : HealthComponent = world.get_component(trash_id, HealthComponent)
		var xform : TransformComponent = world.get_component(trash_id, TransformComponent)
		if health == null or xform == null or health.current <= 0:
			continue
		var cell := _grid.world_to_cell(xform.position)
		if not _grid.is_in_bounds(cell) or not offsets.has(cell - boat_cell):
			continue
		var distance := boat_pos.distance_to(xform.position)
		if distance < best_distance:
			best_distance = distance
			best_id = trash_id
	return best_id

## Distance to the farthest pattern cell plus half a cell; darts disappear after flying this far.
func _max_distance(offsets : Array[Vector2i]) -> float:
	var farthest := 0.0
	for offset in offsets:
		farthest = maxf(farthest, (Vector2(offset) * _grid.cell_size).length())
	return farthest + _grid.cell_size.length() * 0.5
