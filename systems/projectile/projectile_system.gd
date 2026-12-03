class_name ProjectileSystem
extends ECSSystem
## Straight shots fly until they pass a trash (hits are checked along the whole segment of the tick,
## so fast game speeds can't skip trash). Lobbed shots ignore trash on the way and land on their tile.
## AoE shots damage every trash on the tile they hit.

const HIT_RADIUS := 6.0

var _grid : RiverGrid

func _init(grid : RiverGrid) -> void:
	_grid = grid

func process(world : ECSWorld, delta : float) -> void:
	var trash_ids := TrashDamage.targetable_trash(world)
	for id in world.query([ProjectileComponent, TransformComponent]):
		var projectile : ProjectileComponent = world.get_component(id, ProjectileComponent)
		var xform : TransformComponent = world.get_component(id, TransformComponent)
		if projectile.lob:
			_process_lob(world, id, projectile, xform, delta)
			continue
		var from := xform.position
		var to := from + projectile.velocity * delta
		var target_id := _first_hit(world, trash_ids, from, to)
		if target_id != -1:
			if projectile.aoe:
				var hit_pos : Vector2 = (world.get_component(target_id, TransformComponent) as TransformComponent).position
				TrashDamage.damage_cell(world, _grid, _grid.world_to_cell(hit_pos), projectile.damage)
			else:
				TrashDamage.apply(world, target_id, projectile.damage)
			_despawn(world, id)
			continue
		projectile.travelled += from.distance_to(to)
		if projectile.travelled > projectile.max_distance:
			_despawn(world, id)
			continue
		xform.position = to

func _process_lob(world : ECSWorld, id : int, projectile : ProjectileComponent, xform : TransformComponent, delta : float) -> void:
	projectile.elapsed += delta
	var t := clampf(projectile.elapsed / maxf(projectile.flight_seconds, 0.01), 0.0, 1.0)
	xform.position = projectile.start.lerp(projectile.target, t)
	if t < 1.0:
		return
	var cell := _grid.world_to_cell(projectile.target)
	if projectile.aoe:
		TrashDamage.damage_cell(world, _grid, cell, projectile.damage)
	else:
		var target_id := TrashDamage.first_in_cell(world, _grid, cell)
		if target_id != -1:
			TrashDamage.apply(world, target_id, projectile.damage)
	_despawn(world, id)

## The trash nearest to `from` whose center is within HIT_RADIUS of the segment from -> to.
func _first_hit(world : ECSWorld, trash_ids : Array, from : Vector2, to : Vector2) -> int:
	var segment := to - from
	var length_sq := segment.length_squared()
	var best_id := -1
	var best_t := INF
	for trash_id in trash_ids:
		var xform : TransformComponent = world.get_component(trash_id, TransformComponent)
		if xform == null or not TrashDamage.is_targetable(world, trash_id):
			continue
		var t := 0.0
		if length_sq > 0.0:
			t = clampf((xform.position - from).dot(segment) / length_sq, 0.0, 1.0)
		if xform.position.distance_to(from + segment * t) > HIT_RADIUS:
			continue
		if t < best_t:
			best_t = t
			best_id = trash_id
	return best_id

func _despawn(world : ECSWorld, id : int) -> void:
	var node := world.get_node(id)
	world.destroy_entity(id)
	if node and is_instance_valid(node):
		node.queue_free()
