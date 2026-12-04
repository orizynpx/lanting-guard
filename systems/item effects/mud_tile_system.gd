class_name MudTileSystem
extends ECSSystem
## Mud tiles expire after their time; trash on a mud tile gets a temporary speed penalty.
## Also counts down every SpeedDeltaComponent.

var _grid : RiverGrid

func _init(grid : RiverGrid) -> void:
	_grid = grid

func process(world : ECSWorld, delta : float) -> void:
	for tile_id in world.query([MudTileComponent]):
		var tile : MudTileComponent = world.get_component(tile_id, MudTileComponent)
		tile.remaining -= delta
		if tile.remaining <= 0.0:
			_remove(world, tile_id)
			continue
		for trash_id in world.query([CurrentFollowerComponent, GridPositionComponent]):
			var grid_pos : GridPositionComponent = world.get_component(trash_id, GridPositionComponent)
			if grid_pos.cell == tile.cell:
				_apply_speed_delta(world, trash_id, tile.speed_delta, tile.slow_seconds)
	for id in world.query([SpeedDeltaComponent]):
		var speed_delta : SpeedDeltaComponent = world.get_component(id, SpeedDeltaComponent)
		speed_delta.remaining -= delta
		if speed_delta.remaining <= 0.0:
			world.remove_component(id, SpeedDeltaComponent)

static func _apply_speed_delta(world : ECSWorld, id : int, amount : float, seconds : float) -> void:
	var current : SpeedDeltaComponent = world.get_component(id, SpeedDeltaComponent)
	if current == null:
		world.add_component(id, SpeedDeltaComponent.new(amount, seconds))
	else:
		current.delta = minf(current.delta, amount)
		current.remaining = maxf(current.remaining, seconds)

func _remove(world : ECSWorld, id : int) -> void:
	var node := world.get_node(id)
	world.destroy_entity(id)
	if node and is_instance_valid(node):
		if node.has_method("expire"):
			node.expire()
		else:
			node.queue_free()
