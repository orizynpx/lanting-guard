class_name ProjectileSystem
extends ECSSystem
## Moves projectiles right along their row. The first living trash they pass takes the damage.
## Hits are checked over the whole distance travelled this tick, so fast game speeds can't skip trash.

const HIT_RADIUS := 4.0

var _grid : RiverGrid

func _init(grid : RiverGrid) -> void:
	_grid = grid

func process(world : ECSWorld, delta : float) -> void:
	var trash_ids := world.query([CurrentFollowerComponent, HealthComponent, TransformComponent])
	for id in world.query([ProjectileComponent, TransformComponent]):
		var projectile : ProjectileComponent = world.get_component(id, ProjectileComponent)
		var xform : TransformComponent = world.get_component(id, TransformComponent)
		var from_x := xform.position.x
		var to_x := from_x + projectile.speed * delta
		var target_id := _first_hit(world, trash_ids, projectile.row, from_x - HIT_RADIUS, to_x + HIT_RADIUS)
		if target_id != -1:
			var health : HealthComponent = world.get_component(target_id, HealthComponent)
			health.current = maxi(0, health.current - projectile.damage)
			world.entity_damaged.emit(target_id, projectile.damage)
			_despawn(world, id)
			continue
		if to_x > projectile.max_x:
			_despawn(world, id)
			continue
		xform.position.x = to_x

func _first_hit(world : ECSWorld, trash_ids : Array, row : int, min_x : float, max_x : float) -> int:
	var best_id := -1
	var best_x := INF
	for trash_id in trash_ids:
		var health : HealthComponent = world.get_component(trash_id, HealthComponent)
		var xform : TransformComponent = world.get_component(trash_id, TransformComponent)
		if health == null or xform == null or health.current <= 0:
			continue
		if _grid.world_to_cell(xform.position).y != row:
			continue
		if xform.position.x < min_x or xform.position.x > max_x:
			continue
		if xform.position.x < best_x:
			best_x = xform.position.x
			best_id = trash_id
	return best_id

func _despawn(world : ECSWorld, id : int) -> void:
	var node := world.get_node(id)
	world.destroy_entity(id)
	if node and is_instance_valid(node):
		node.queue_free()
