class_name RiverGrid
extends RefCounted
## River grid: geometry, stone/boat occupancy and the current (flow) of every cell.
## Cells are Vector2i(column, row). Row 0 is the top. Column -1 is the base (rumah lanting).

const LEFT := Vector2i(-1, 0)
const UP := Vector2i(0, -1)
const DOWN := Vector2i(0, 1)
const DOWN_LEFT := Vector2i(-1, 1)
const UP_LEFT := Vector2i(-1, -1)

var rows : int
var cols : int
var cell_size : Vector2
var origin : Vector2
var base_speed : float ## tiles per second
var base_entity_id : int = -1

var _stones : Dictionary = {} # Vector2i -> true
var _flow : Dictionary = {} # Vector2i -> Vector2i (cells not listed flow LEFT)
var _boat_cells : Dictionary = {} # Vector2i -> entity_id
var _boat_by_id : Dictionary = {} # entity_id -> Vector2i

func _init(rows : int = 4, cols : int = 9, cell_size : Vector2 = Vector2(24, 20), origin : Vector2 = Vector2(100, 32), base_speed : float = 0.5) -> void:
	self.rows = rows
	self.cols = cols
	self.cell_size = cell_size
	self.origin = origin
	self.base_speed = base_speed

## Geometry

func is_in_bounds(cell : Vector2i) -> bool:
	return cell.x >= 0 and cell.x < cols and cell.y >= 0 and cell.y < rows

## Center of a cell. Also valid outside the grid (column -1, column `cols`).
func cell_to_world(cell : Vector2i) -> Vector2:
	return origin + (Vector2(cell) + Vector2(0.5, 0.5)) * cell_size

func world_to_cell(pos : Vector2) -> Vector2i:
	var local := (pos - origin) / cell_size
	return Vector2i(floori(local.x), floori(local.y))

## Center of the base column (-1), spanning all rows.
func base_position() -> Vector2:
	return Vector2(origin.x - cell_size.x * 0.5, origin.y + rows * cell_size.y * 0.5)
	
## Stones and currents

func set_stones(cells : Array[Vector2i]) -> void:
	_stones.clear()
	for cell in cells:
		_stones[cell] = true
	_rebuild_flow()

func is_stone(cell : Vector2i) -> bool:
	return _stones.has(cell)

func flow_at(cell : Vector2i) -> Vector2i:
	return _flow.get(cell, LEFT)

## The cell right of a stone sends trash diagonally past the stone: down-left if the stone is in
## the top half, up-left otherwise. If that cell is blocked, try the other diagonal; if both are
## blocked, keep LEFT.
func _rebuild_flow() -> void:
	_flow.clear()
	for stone : Vector2i in _stones:
		var target := stone + Vector2i(1, 0)
		if not _is_open(target):
			continue
		var preferred := DOWN_LEFT if stone.y < rows / 2 else UP_LEFT
		var fallback := UP_LEFT if preferred == DOWN_LEFT else DOWN_LEFT
		if _is_open(target + preferred):
			_flow[target] = preferred
		elif _is_open(target + fallback):
			_flow[target] = fallback

func _is_open(cell : Vector2i) -> bool:
	return is_in_bounds(cell) and not is_stone(cell)

## Boats

func place_boat(cell : Vector2i, entity_id : int) -> void:
	remove_boat(entity_id)
	_boat_cells[cell] = entity_id
	_boat_by_id[entity_id] = cell

func remove_boat(entity_id : int) -> void:
	if not _boat_by_id.has(entity_id):
		return
	_boat_cells.erase(_boat_by_id[entity_id])
	_boat_by_id.erase(entity_id)

func boat_at(cell : Vector2i) -> int:
	return _boat_cells.get(cell, -1)

func can_place_boat(cell : Vector2i, ignore_entity_id : int = -1) -> bool:
	if not _is_open(cell):
		return false
	var occupant := boat_at(cell)
	return occupant == -1 or occupant == ignore_entity_id

## Spawning

## Rows whose last column is not a stone. Falls back to every row so waves can't stall.
func spawn_rows() -> Array[int]:
	var result : Array[int] = []
	for row in rows:
		if not is_stone(Vector2i(cols - 1, row)):
			result.append(row)
	if result.is_empty():
		for row in rows:
			result.append(row)
	return result
