class_name GridAttackSystem
extends ECSSystem
## Boats fire at the nearest trash ahead of them (to the right) in their own row,
## within range_tiles tiles.

var _grid : RiverGrid
var _projectiles : ProjectileSpawner

func _init(grid : RiverGrid, projectiles : ProjectileSpawner) -> void:
	_grid = grid
	_projectiles = projectiles

func process(world : ECSWorld, delta : float) -> void:
	var trash_ids := world.query([CurrentFollowerComponent, HealthComponent, TransformComponent])
	for id in world.query([GridAttackComponent, GridPositionComponent, TransformComponent]):
		var attack : GridAttackComponent = world.get_component(id, GridAttackComponent)
		attack.timer = maxf(0.0, attack.timer - delta)
		if attack.timer > 0.0:
			continue
		var grid_pos : GridPositionComponent = world.get_component(id, GridPositionComponent)
		var xform : TransformComponent = world.get_component(id, TransformComponent)
		var max_x := xform.position.x + (attack.range_tiles + 0.5) * _grid.cell_size.x
		if _find_target(world, trash_ids, grid_pos.cell.y, xform.position.x, max_x) == -1:
			continue
		_projectiles.spawn(world, xform.position, grid_pos.cell.y, attack.damage, max_x)
		attack.timer = attack.cooldown

func _find_target(world : ECSWorld, trash_ids : Array, row : int, min_x : float, max_x : float) -> int:
	var best_id := -1
	var best_x := INF
	for trash_id in trash_ids:
		var health : HealthComponent = world.get_component(trash_id, HealthComponent)
		var xform : TransformComponent = world.get_component(trash_id, TransformComponent)
		if health == null or xform == null or health.current <= 0:
			continue
		if _grid.world_to_cell(xform.position).y != row:
			continue
		if xform.position.x <= min_x or xform.position.x > max_x:
			continue
		if xform.position.x < best_x:
			best_x = xform.position.x
			best_id = trash_id
	return best_id
