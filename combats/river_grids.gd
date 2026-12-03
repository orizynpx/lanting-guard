class_name RiverGrid
extends RefCounted
## River grid: geometry, boulders, boat occupancy, the current of every cell and the arus of the
## active wave. Cells are Vector2i(column, row). Row 0 is the top. Column -1 is the base.

signal arus_changed

const LEFT := Vector2i(-1, 0)
const CELL_SIZE := Vector2(24, 20)
## Gameplay view before upscale (320x144 -> 1600x720).
const VIEW_SIZE := Vector2(320, 144)
## Gap between the grid's bottom edge and the bottom unsafe area.
const GRID_BOTTOM_GAP := 12.0

var rows : int
var cols : int
var cell_size : Vector2
var origin : Vector2
var base_speed : float ## tiles per second
var base_entity_id : int = -1

var _stones : Dictionary = {} # Vector2i -> Vector2i bend (0,-1) up or (0,1) down
var _flow : Dictionary = {} # Vector2i -> Vector2i (cells not listed flow LEFT)
var _arus_rows : Array[int] = []
var _arus_cells : Dictionary = {} # Vector2i -> true
var _boat_cells : Dictionary = {} # Vector2i -> entity_id
var _boat_by_id : Dictionary = {} # entity_id -> Vector2i

## Anchored on the bottom-right cell: its right edge touches the right unsafe area (SafeArea.PAD_RIGHT)
## and its bottom edge sits GRID_BOTTOM_GAP above the bottom unsafe area (SafeArea.PAD_BOTTOM).
## With 9x5 cells of 24x20 the grid is 216x100 px at (96, 28). Fewer rows (Sungai Sempit) stay
## centred on the full 5-row river: the removed rows are the outer ones (rows 1 and 5).
const FULL_ROWS := 5

func _init(rows : int = 5, cols : int = 9, cell_size : Vector2 = CELL_SIZE, base_speed : float = 0.5) -> void:
	self.rows = rows
	self.cols = cols
	self.cell_size = cell_size
	self.base_speed = base_speed
	origin = Vector2(
		VIEW_SIZE.x - SafeArea.PAD_RIGHT - cols * cell_size.x,
		VIEW_SIZE.y - SafeArea.PAD_BOTTOM - GRID_BOTTOM_GAP - FULL_ROWS * cell_size.y)
	origin.y += floorf((FULL_ROWS - rows) * 0.5) * cell_size.y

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

## Boulders and currents

func set_stones(stones : Array[StoneDefinition]) -> void:
	_stones.clear()
	for stone in stones:
		if stone:
			_stones[stone.cell] = stone.direction_vector()
	_rebuild_flow()
	_rebuild_arus()

func is_stone(cell : Vector2i) -> bool:
	return _stones.has(cell)

func flow_at(cell : Vector2i) -> Vector2i:
	return _flow.get(cell, LEFT)

## The cell right of a boulder sends trash diagonally past it, up or down as the boulder says.
## If that cell is blocked, the other diagonal; if both are blocked, LEFT.
func _rebuild_flow() -> void:
	_flow.clear()
	for stone : Vector2i in _stones:
		var target := stone + Vector2i(1, 0)
		if not _is_open(target):
			continue
		var bend : Vector2i = _stones[stone]
		var preferred := Vector2i(-1, bend.y)
		var fallback := Vector2i(-1, -bend.y)
		if _is_open(target + preferred):
			_flow[target] = preferred
		elif _is_open(target + fallback):
			_flow[target] = fallback

func _is_open(cell : Vector2i) -> bool:
	return is_in_bounds(cell) and not is_stone(cell)

## Arus of the active wave

func set_arus_rows(arus_rows : Array[int]) -> void:
	_arus_rows = arus_rows.duplicate()
	_rebuild_arus()
	arus_changed.emit()

func get_arus_rows() -> Array[int]:
	return _arus_rows.duplicate()

## True if the cell is on an arus (bent by boulders). Cells right of the grid count for arus rows.
func is_arus_cell(cell : Vector2i) -> bool:
	if cell.x >= cols:
		return _arus_rows.has(cell.y)
	return _arus_cells.has(cell)

## Each arus starts at the right edge of its row and follows the current to the base.
func _rebuild_arus() -> void:
	_arus_cells.clear()
	for row in _arus_rows:
		var cell := Vector2i(cols - 1, row)
		var steps := 0
		while is_in_bounds(cell) and not is_stone(cell) and steps < cols * rows:
			_arus_cells[cell] = true
			cell += flow_at(cell)
			steps += 1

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
