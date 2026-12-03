class_name TrashMoveOps
extends RefCounted
## Moves trash along its row (Ububan pushes right, Kait Tarik Tambang pulls left).
## Stops before a boulder, a jukung, the base or the right edge.

static func shift(world : ECSWorld, grid : RiverGrid, id : int, tiles : int) -> bool:
	var grid_pos : GridPositionComponent = world.get_component(id, GridPositionComponent)
	var xform : TransformComponent = world.get_component(id, TransformComponent)
	if grid_pos == null or xform == null or tiles == 0:
		return false
	var step := signi(tiles)
	var cell := grid_pos.cell
	for i in absi(tiles):
		var next := cell + Vector2i(step, 0)
		if next.x < 0 or next.x >= grid.cols or grid.is_stone(next) or grid.boat_at(next) != -1:
			break
		cell = next
	if cell == grid_pos.cell:
		return false
	grid_pos.cell = cell
	grid_pos.progress = 0.0
	grid_pos.next_cell = cell + grid.flow_at(cell)
	world.remove_component(id, ContactComponent)
	xform.position = grid.cell_to_world(cell)
	return true
