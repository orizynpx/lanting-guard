class_name CurrentMotionSystem
extends ECSSystem
## Moves trash cell to cell along the river current.
## Speed (tiles/s) = grid.base_speed * speed_mult * active slow multiplier.
## When the next cell is a boat or the base (column -1), trash stops halfway and gets a ContactComponent.

var _grid : RiverGrid

func _init(grid : RiverGrid) -> void:
	_grid = grid

func process(world : ECSWorld, delta : float) -> void:
	for id in world.query([GridPositionComponent, CurrentFollowerComponent, TransformComponent]):
		if world.has_component(id, ContactComponent):
			continue
		var grid_pos : GridPositionComponent = world.get_component(id, GridPositionComponent)
		var follower : CurrentFollowerComponent = world.get_component(id, CurrentFollowerComponent)
		var speed := _grid.base_speed * follower.speed_mult
		var slow : SlowComponent = world.get_component(id, SlowComponent)
		if slow:
			speed *= slow.multiplier
		_advance(world, id, grid_pos, speed * delta)
		var xform : TransformComponent = world.get_component(id, TransformComponent)
		xform.position = _grid.cell_to_world(grid_pos.cell).lerp(_grid.cell_to_world(grid_pos.next_cell), grid_pos.progress)

func _advance(world : ECSWorld, id : int, grid_pos : GridPositionComponent, step : float) -> void:
	while step > 0.0:
		if _grid.is_stone(grid_pos.next_cell):
			return
		var is_base := grid_pos.next_cell.x < 0
		var boat_id := _grid.boat_at(grid_pos.next_cell)
		if is_base or boat_id != -1:
			grid_pos.progress = minf(grid_pos.progress + step, 0.5)
			if grid_pos.progress >= 0.5:
				var target_id := _grid.base_entity_id if is_base else boat_id
				world.add_component(id, ContactComponent.new(target_id, is_base))
			return
		grid_pos.progress += step
		step = 0.0
		if grid_pos.progress >= 1.0:
			step = grid_pos.progress - 1.0
			grid_pos.progress = 0.0
			grid_pos.cell = grid_pos.next_cell
			grid_pos.next_cell = grid_pos.cell + _grid.flow_at(grid_pos.cell)
