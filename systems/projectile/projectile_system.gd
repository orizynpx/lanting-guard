class_name ProjectileSystem
extends ECSSystem
## Moves projectiles along their velocity. The first living trash they pass takes the damage.
## Hits are checked along the whole segment travelled this tick, so fast game speeds can't skip trash.

const HIT_RADIUS := 6.0

func process(world : ECSWorld, delta : float) -> void:
	var trash_ids := world.query([CurrentFollowerComponent, HealthComponent, TransformComponent])
	for id in world.query([ProjectileComponent, TransformComponent]):
		var projectile : ProjectileComponent = world.get_component(id, ProjectileComponent)
		var xform : TransformComponent = world.get_component(id, TransformComponent)
		var from := xform.position
		var to := from + projectile.velocity * delta
		var target_id := _first_hit(world, trash_ids, from, to)
		if target_id != -1:
			var health : HealthComponent = world.get_component(target_id, HealthComponent)
			health.current = maxi(0, health.current - projectile.damage)
			world.entity_damaged.emit(target_id, projectile.damage)
			_despawn(world, id)
			continue
		projectile.travelled += from.distance_to(to)
		if projectile.travelled > projectile.max_distance:
			_despawn(world, id)
			continue
		xform.position = to

## The living trash nearest to `from` whose center is within HIT_RADIUS of the segment from -> to.
func _first_hit(world : ECSWorld, trash_ids : Array, from : Vector2, to : Vector2) -> int:
	var segment := to - from
	var length_sq := segment.length_squared()
	var best_id := -1
	var best_t := INF
	for trash_id in trash_ids:
		var health : HealthComponent = world.get_component(trash_id, HealthComponent)
		var xform : TransformComponent = world.get_component(trash_id, TransformComponent)
		if health == null or xform == null or health.current <= 0:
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
