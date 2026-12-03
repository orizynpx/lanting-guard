# River Grid — Implementation Guide (full code)

Spec: `docs/superpowers/specs/2026-11-30-river-grid-design.md`
Branch: `feature/river-grid` (already created; spec + plan committed).

Apply the steps in order. New files are given in full; existing files show exactly what to replace.
After each step, open the project in the editor once so Godot registers new `class_name`s.


**About commits:** Godot 4 creates a `.uid` file next to every new script. Commit it together with the script (adding the folder or using the `*` pattern below does that). Commit only after the editor shows no script errors. Steps 6–7 change constructors that `combat_stage.gd` only switches to in Step 8, so the game runs again after Step 8; the commits in between are checkpoints.

---

## Step 1 — ECSWorld: remove a single component

`ecs/ecs_world.gd` — add this function (e.g. below `add_component`):

```gdscript
func remove_component(entity_id : int, type : Script) -> void:
	if _components.has(type):
		_components[type].erase(entity_id)
	if _entity_types.has(entity_id):
		_entity_types[entity_id].erase(type)
```

(Already on disk: `tests/test_case.gd`, `tests/test_runner.gd`, `tests/unit/test_ecs_world.gd`, and `run_tests.bat`.
Double-click `run_tests.bat`; it writes `tests_out.txt` — last line should be `ALL PASSED (3 tests)`.)

**Commit**
```bash
git add "ecs/ecs_world.gd"
git add "tests"
git add "run_tests.bat"
git commit -m "feat(ecs): add remove_component and headless test runner"
```

---

## Step 2 — RiverGrid service

New file `combats/river_grid.gd`:

```gdscript
class_name RiverGrid
extends RefCounted
## River grid: geometry, stone/boat occupancy and the current (flow) of every cell.
## Cells are Vector2i(column, row). Row 0 is the top. Column -1 is the base (rumah lanting).

const LEFT := Vector2i(-1, 0)
const UP := Vector2i(0, -1)
const DOWN := Vector2i(0, 1)

var rows : int
var cols : int
var cell_size : float
var origin : Vector2
var base_speed : float ## tiles per second
var base_entity_id : int = -1

var _stones : Dictionary = {} # Vector2i -> true
var _flow : Dictionary = {} # Vector2i -> Vector2i (cells not listed flow LEFT)
var _boat_cells : Dictionary = {} # Vector2i -> entity_id
var _boat_by_id : Dictionary = {} # entity_id -> Vector2i

func _init(rows : int = 4, cols : int = 9, cell_size : float = 24.0, origin : Vector2 = Vector2(96, 40), base_speed : float = 0.5) -> void:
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
	return Vector2(origin.x - cell_size * 0.5, origin.y + rows * cell_size * 0.5)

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

## The cell right of a stone turns DOWN if the stone is in the top half, UP if in the
## bottom half. If that way is blocked, try the other way; if both are blocked, keep LEFT.
func _rebuild_flow() -> void:
	_flow.clear()
	for stone : Vector2i in _stones:
		var target := stone + Vector2i(1, 0)
		if not _is_open(target):
			continue
		var preferred := DOWN if stone.y < rows / 2 else UP
		var fallback := UP if preferred == DOWN else DOWN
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
```

**Commit**
(If you named the file differently, e.g. `river_grids.gd`, the pattern still matches.)

```bash
git add "combats/river_grid*"
git commit -m "feat(combat): add RiverGrid flow field service"
```

---

## Step 3 — Components and timed slow

New file `common/components/grid position/grid_position_component.gd`:

```gdscript
class_name GridPositionComponent extends RefCounted

var cell: Vector2i
var next_cell: Vector2i
var progress: float ## 0..1 from cell toward next_cell

func _init(cell: Vector2i = Vector2i.ZERO, next_cell: Vector2i = Vector2i.ZERO, progress: float = 0.0) -> void:
	self.cell = cell
	self.next_cell = next_cell
	self.progress = progress
```

New file `common/components/current follower/current_follower_component.gd`:

```gdscript
class_name CurrentFollowerComponent extends RefCounted

var speed_mult: float

func _init(speed_mult: float = 1.0) -> void:
	self.speed_mult = speed_mult
```

New file `common/components/slow/slow_component.gd`:

```gdscript
class_name SlowComponent extends RefCounted

var multiplier: float
var remaining: float

func _init(multiplier: float = 1.0, remaining: float = 0.0) -> void:
	self.multiplier = multiplier
	self.remaining = remaining
```

New file `common/components/contact/contact_component.gd`:

```gdscript
class_name ContactComponent extends RefCounted

var target_id: int
var is_base: bool

func _init(target_id: int = -1, is_base: bool = false) -> void:
	self.target_id = target_id
	self.is_base = is_base
```

New file `systems/slow/slow_system.gd`:

```gdscript
class_name SlowSystem
extends ECSSystem

func process(world : ECSWorld, delta : float) -> void:
	for id in world.query([SlowComponent]):
		var slow : SlowComponent = world.get_component(id, SlowComponent)
		slow.remaining -= delta
		if slow.remaining <= 0.0:
			world.remove_component(id, SlowComponent)

## Adds a slow, or merges with an active one: strongest multiplier, longest time left.
static func apply(world : ECSWorld, entity_id : int, multiplier : float, duration : float) -> void:
	var slow : SlowComponent = world.get_component(entity_id, SlowComponent)
	if slow == null:
		world.add_component(entity_id, SlowComponent.new(multiplier, duration))
		return
	slow.multiplier = minf(slow.multiplier, multiplier)
	slow.remaining = maxf(slow.remaining, duration)
```

`combats/item_card_effect.gd` — replace `_apply_crowd_control` with:

```gdscript
static func _apply_crowd_control(world : ECSWorld, card : CardResource, target_position : Vector2) -> void:
	for id in world.query([TransformComponent, FactionComponent, CurrentFollowerComponent]):
		var faction : FactionComponent = world.get_component(id, FactionComponent)
		if faction.type != FactionComponent.FactionType.ENEMY:
			continue
		var xform : TransformComponent = world.get_component(id, TransformComponent)
		if xform.position.distance_to(target_position) > card.item_radius:
			continue
		SlowSystem.apply(world, id, card.item_slow_multiplier, card.item_slow_duration)
```

and in `_find_lock_on_ally` change the default `max_distance : float = 220.0` to `352.0`.

**Commit**
```bash
git add "common/components/grid position"
git add "common/components/current follower"
git add "common/components/slow"
git add "common/components/contact"
git add "systems/slow"
git add "combats/item_card_effect.gd"
git commit -m "feat(combat): add grid components and timed slow"
```

---

## Step 4 — Trash follows the current

New file `systems/current motion/current_motion_system.gd`:

```gdscript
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
```

**Commit**
```bash
git add "systems/current motion"
git commit -m "feat(combat): move trash along river currents"
```

---

## Step 5 — Contact damage

New file `systems/contact/contact_system.gd`:

```gdscript
class_name ContactSystem
extends ECSSystem
## Trash touching a boat or the base deals its current HP as damage and is destroyed.
## Trash that reaches the base gives no scrap.

func process(world : ECSWorld, _delta : float) -> void:
	for id in world.query([ContactComponent, HealthComponent]):
		var contact : ContactComponent = world.get_component(id, ContactComponent)
		var health : HealthComponent = world.get_component(id, HealthComponent)
		if health.current <= 0:
			world.remove_component(id, ContactComponent)
			continue
		var target_health : HealthComponent = world.get_component(contact.target_id, HealthComponent)
		if target_health == null:
			# Target (e.g. a boat) is already gone: let the trash keep flowing.
			world.remove_component(id, ContactComponent)
			continue
		if contact.is_base:
			world.remove_component(id, ScrapRewardComponent)
		var damage := health.current
		target_health.current = maxi(0, target_health.current - damage)
		world.entity_damaged.emit(contact.target_id, damage)
		health.current = 0
```

**Commit**
```bash
git add "systems/contact"
git commit -m "feat(combat): resolve trash contact with boats and base"
```

---

## Step 6 — Trash, stones, spawner, drop zone, debug view

Replace the whole `entities/enemies/enemy_entity.gd`:

```gdscript
class_name EnemyEntity
extends ECSEntity
## Trash: rides the river current; never attacks.

@export var max_health : int = 20
@export var speed_mult : float = 1.0
@export var scrap_reward : int = 10
@export var texture : Texture2D

const HEALTH_BAR_WIDTH := 12.0
const HEALTH_BAR_HEIGHT := 2.0
const HEALTH_BAR_Y_OFFSET := -10.0

func setup(ecs_world : ECSWorld, grid : RiverGrid, row : int) -> void:
	if texture:
		$Sprite2D.texture = texture
	var spawn_cell := Vector2i(grid.cols, row)
	position = grid.cell_to_world(spawn_cell)
	_register(ecs_world)
	world.add_component(entity_id, HealthComponent.new(max_health, max_health))
	world.add_component(entity_id, FactionComponent.new(FactionComponent.FactionType.ENEMY))
	world.add_component(entity_id, GridPositionComponent.new(spawn_cell, spawn_cell + RiverGrid.LEFT))
	world.add_component(entity_id, CurrentFollowerComponent.new(speed_mult))
	world.add_component(entity_id, ScrapRewardComponent.new(scrap_reward))
	queue_redraw()

func _process(_delta : float) -> void:
	queue_redraw()

func _draw() -> void:
	if entity_id == -1 or world == null:
		return
	var health : HealthComponent = world.get_component(entity_id, HealthComponent)
	if health == null:
		return
	var top_left := Vector2(-HEALTH_BAR_WIDTH * 0.5, HEALTH_BAR_Y_OFFSET)
	var ratio : float = clampf(float(health.current) / float(maxi(health.max, 1)), 0.0, 1.0)
	draw_rect(Rect2(top_left, Vector2(HEALTH_BAR_WIDTH, HEALTH_BAR_HEIGHT)), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(top_left, Vector2(HEALTH_BAR_WIDTH * ratio, HEALTH_BAR_HEIGHT)), Color(0.9, 0.25, 0.25, 1.0))
	draw_rect(Rect2(top_left, Vector2(HEALTH_BAR_WIDTH, HEALTH_BAR_HEIGHT)), Color(0, 0, 0, 1.0), false, 1.0)
```

New file `entities/stones/stone_entity.gd` (script only; created from code, no .tscn needed):

```gdscript
class_name StoneEntity
extends ECSEntity
## A stone in the river. Blocks its cell and bends the current (see RiverGrid).

const SIZE := 18.0
const COLOR := Color(0.24, 0.24, 0.28, 1.0)

func setup(ecs_world : ECSWorld, grid : RiverGrid, cell : Vector2i) -> void:
	position = grid.cell_to_world(cell)
	_register(ecs_world)
	world.add_component(entity_id, GridPositionComponent.new(cell, cell))
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2(-SIZE, -SIZE) * 0.5, Vector2(SIZE, SIZE)), COLOR)
```

New file `scenes/game_scene/stage/river_grid_debug_view.gd`:

```gdscript
class_name RiverGridDebugView
extends Node2D
## Placeholder visuals: checkerboard cells, base column, and one arrow per cell current.

const LIGHT := Color(1, 1, 1, 0.10)
const DARK := Color(0, 0, 0, 0.10)
const BASE := Color(0.6, 0.3, 0.2, 0.25)
const ARROW := Color(1, 1, 1, 0.55)

var grid : RiverGrid

func _ready() -> void:
	queue_redraw()

func _draw() -> void:
	if grid == null:
		return
	var size := Vector2.ONE * grid.cell_size
	draw_rect(Rect2(Vector2(grid.origin.x - grid.cell_size, grid.origin.y), Vector2(grid.cell_size, grid.rows * grid.cell_size)), BASE)
	for row in grid.rows:
		for col in grid.cols:
			var cell := Vector2i(col, row)
			draw_rect(Rect2(grid.origin + Vector2(cell) * grid.cell_size, size), LIGHT if (col + row) % 2 == 0 else DARK)
			if not grid.is_stone(cell):
				_draw_arrow(grid.cell_to_world(cell), Vector2(grid.flow_at(cell)))

func _draw_arrow(center : Vector2, direction : Vector2) -> void:
	var head := center + direction * 3.0
	var side := Vector2(-direction.y, direction.x)
	draw_line(center - direction * 3.0, head, ARROW, 1.0)
	draw_line(head, head - direction * 2.0 + side * 2.0, ARROW, 1.0)
	draw_line(head, head - direction * 2.0 - side * 2.0, ARROW, 1.0)
```

`combats/wave_spawner.gd` — three changes:

1. Replace the fields `var _spawn_points : Node2D` and `var _target_node : Node2D` with:
```gdscript
var _grid : RiverGrid
```
2. Replace `_init` with:
```gdscript
func _init(
	world : ECSWorld,
	parent : Node,
	enemy_scene : PackedScene,
	grid : RiverGrid,
	spawn_timer : Timer,
	spawn_interval : float,
	enemies_per_wave : int,
	total_waves_ : int
) -> void:
	_world = world
	_parent = parent
	_enemy_scene = enemy_scene
	_grid = grid
	_spawn_timer = spawn_timer
	_spawn_interval = spawn_interval
	_enemies_per_wave = enemies_per_wave
	total_waves = total_waves_
	_spawn_timer.timeout.connect(_on_spawn_timer_timeout)
```
3. Replace `_spawn_enemy` with:
```gdscript
func _spawn_enemy() -> void:
	if _enemy_scene == null:
		return
	var enemy : EnemyEntity = _enemy_scene.instantiate()
	_parent.add_child(enemy)
	enemy.setup(_world, _grid, _grid.spawn_rows().pick_random())
	_enemies_alive += 1
	enemy.tree_exited.connect(_on_enemy_node_freed, CONNECT_ONE_SHOT)
```

Replace the whole `combats/drop_zone_validator.gd`:

```gdscript
class_name DropZoneValidator
extends RefCounted
## The battlefield is the river grid: drops are valid only on a grid cell.

var _grid : RiverGrid

func _init(grid : RiverGrid) -> void:
	_grid = grid

func is_within_battlefield(world_position : Vector2) -> bool:
	return _grid.is_in_bounds(_grid.world_to_cell(world_position))
```

**Commit**
```bash
git add "entities/enemies"
git add "entities/stones"
git add "scenes/game_scene/stage/river_grid_debug_view.gd*"
git add "combats/wave_spawner.gd"
git add "combats/drop_zone_validator.gd"
git commit -m "feat(combat): spawn trash and stones on the river grid"
```

---

## Step 7 — Boats snap to cells

Replace the whole `combats/unit_placement_service.gd`:

```gdscript
class_name UnitPlacementService
extends RefCounted

var placed_unit_ids : Array[int] = []
var placed_unit_cards : Dictionary = {} # entity_id -> CardResource

var _world : ECSWorld
var _parent : Node
var _grid : RiverGrid

func _init(world : ECSWorld, parent : Node, grid : RiverGrid) -> void:
	_world = world
	_parent = parent
	_grid = grid

func place_unit(card : CardResource, drop_position : Vector2) -> int:
	if card.unit_scene == null:
		return -1
	var cell := _grid.world_to_cell(drop_position)
	if not _grid.can_place_boat(cell):
		return -1
	var unit : PlayerUnitEntity = card.unit_scene.instantiate()
	unit.max_health = card.unit_max_health
	unit.move_speed = card.unit_move_speed
	unit.sensor_radius = card.unit_sensor_radius
	unit.sensor_fov_degrees = card.unit_sensor_fov_degrees
	unit.attack_damage = card.unit_attack_damage
	unit.attack_range = card.unit_attack_range
	unit.attack_cooldown = card.unit_attack_cooldown
	_parent.add_child(unit)
	unit.position = _grid.cell_to_world(cell)
	unit.texture = card.texture
	unit.setup(_world)
	_world.add_component(unit.entity_id, GridPositionComponent.new(cell, cell))
	_grid.place_boat(cell, unit.entity_id)
	placed_unit_ids.append(unit.entity_id)
	placed_unit_cards[unit.entity_id] = card
	return unit.entity_id

## True if the boat may be dropped at `position` (its own cell counts as free).
func can_move_to(entity_id : int, position : Vector2) -> bool:
	return _grid.can_place_boat(_grid.world_to_cell(position), entity_id)

## Moves the boat to the cell under `position`, or snaps it back to its own cell.
func move_unit(entity_id : int, position : Vector2) -> bool:
	var grid_pos : GridPositionComponent = _world.get_component(entity_id, GridPositionComponent)
	var node := _world.get_node(entity_id)
	if grid_pos == null or node == null:
		return false
	var moved := can_move_to(entity_id, position)
	if moved:
		var cell := _grid.world_to_cell(position)
		_grid.place_boat(cell, entity_id)
		grid_pos.cell = cell
		grid_pos.next_cell = cell
	if node.has_method("snap_to"):
		node.snap_to(_grid.cell_to_world(grid_pos.cell))
	return moved

func find_unit_at(position : Vector2) -> int:
	return _grid.boat_at(_grid.world_to_cell(position))

## Called when a placed unit dies or is retracted. Frees its cell and returns its card.
func release_unit(entity_id : int) -> CardResource:
	if entity_id not in placed_unit_ids:
		return null
	_grid.remove_boat(entity_id)
	placed_unit_ids.erase(entity_id)
	var card : CardResource = placed_unit_cards.get(entity_id)
	placed_unit_cards.erase(entity_id)
	return card
```

`combats/unit_selection_controller.gd` — two replacements:

1. In `handle_motion`, replace the last line:
```gdscript
		node.set_drag_position(position, _drop_zone.is_within_battlefield(position))
```
with:
```gdscript
		node.set_drag_position(position, _unit_placement.can_move_to(_drag_unit_id, position))
```
2. Replace `_finalize_move_or_retract` with:
```gdscript
func _finalize_move_or_retract(unit_id : int, position : Vector2) -> void:
	if _drop_zone.is_within_battlefield(position):
		_unit_placement.move_unit(unit_id, position)
	else:
		unit_retracted.emit(unit_id)
```

`entities/units/player_unit_entity.gd`:

- Change the defaults (old world was 200×90, new is 320×144 → ×1.6):
```gdscript
@export var move_speed : float = 144.0
@export var sensor_radius : float = 352.0
@export var attack_range : float = 320.0
```
```gdscript
const HEALTH_BAR_WIDTH := 14
const HEALTH_BAR_HEIGHT := 2.0
const HEALTH_BAR_Y_OFFSET := -12.0
```
- In `_draw`, change the selection circle radius `20.0` to `10.0`.
- Add this method (e.g. below `set_drag_position`):
```gdscript
## Places the boat exactly on a cell center (used after dragging).
func snap_to(target_position : Vector2) -> void:
	if entity_id == -1:
		return
	_drag_invalid = false
	var xform : TransformComponent = world.get_component(entity_id, TransformComponent)
	if xform:
		xform.position = target_position
	var motion : MotionComponent = world.get_component(entity_id, MotionComponent)
	if motion:
		motion.velocity = Vector2.ZERO
		motion.destination = target_position
	position = target_position
	queue_redraw()
```

`cards/card_resource.gd` — change the defaults (×1.6):
```gdscript
@export var unit_move_speed : float = 144.0
@export var unit_sensor_radius : float = 352.0
@export var unit_attack_range : float = 320.0
...
@export var item_radius : float = 192.0
```

Card files (×1.6) — edit in the Inspector or the .tres:

| File | Property | Old → New |
|---|---|---|
| `cards/units/jukung_striker.tres` | unit_move_speed / unit_attack_range | 30 → 48 / 30 → 48 |
| `cards/units/jukung_sumpit.tres` | unit_move_speed / unit_attack_range | 30 → 48 / 100 → 160 |
| `cards/units/jukung_wall.tres` | unit_move_speed / unit_attack_range | 30 → 48 / 10 → 16 |
| `cards/items/hujan_damak.tres` | item_radius | 130 → 208 |

**Commit**
```bash
git add "combats/unit_placement_service.gd"
git add "combats/unit_selection_controller.gd"
git add "entities/units"
git add "cards"
git commit -m "feat(combat): snap boats to river grid cells"
```

---

## Step 8 — Wire it into CombatStage

`scenes/game_scene/stage/combat_stage.gd`:

1. Exports: delete `hand_area_height` and `player_bottom_margin`, and add:
```gdscript
@export var stone_cells : Array[Vector2i] = [Vector2i(7, 0)]
```
2. Delete `@onready var spawn_points : Node2D = %SpawnPoints`.
3. Add next to the other `var _...` fields:
```gdscript
var _grid : RiverGrid
```
4. At the start of `_ready()`, replace the `systems = [...]` block and the two lines that compute `viewport_size` / `player.position` with:
```gdscript
	_grid = RiverGrid.new()
	_grid.set_stones(stone_cells)
	systems = [
		SlowSystem.new(),
		CurrentMotionSystem.new(_grid),
		ContactSystem.new(),
		MotionSystem.new(),
		ConeSensorSystem.new(),
		CombatSystem.new(),
		HealthSystem.new(),
		RenderSyncSystem.new(),
	]
	player.position = _grid.base_position()
```
5. Right after `_player_id = player.entity_id`, add:
```gdscript
	_grid.base_entity_id = _player_id
	_spawn_grid_visuals()
```
6. Add these functions (e.g. above `_build_controllers`):
```gdscript
func _spawn_grid_visuals() -> void:
	var debug_view := RiverGridDebugView.new()
	debug_view.grid = _grid
	world_node.add_child(debug_view)
	world_node.move_child(debug_view, 0)
	for cell in stone_cells:
		var stone := StoneEntity.new()
		world_node.add_child(stone)
		stone.setup(world, _grid, cell)
```
7. In `_build_controllers()`, replace these three constructions:
```gdscript
	_wave_spawner = WaveSpawner.new(
		world, world_node, enemy_scene, _grid, spawn_timer,
		spawn_interval, enemies_per_wave, total_waves
	)
```
```gdscript
	_unit_placement = UnitPlacementService.new(world, world_node, _grid)

	var drop_zone := DropZoneValidator.new(_grid)
```

In `combat_stage.tscn`: delete the `SpawnPoints` node (and its 3 markers) under `World`.

**Commit**
```bash
git add "scenes/game_scene/stage/combat_stage.gd"
git add "scenes/game_scene/stage/combat_stage.tscn"
git commit -m "feat(combat): wire river grid into combat stage"
```

---

## Step 9 — Check in game (F6 on combat_stage.tscn)

- A 4×9 checkerboard sits at the right; the base column (brown tint) is left of it; the house sits in that column.
- The stone is at column 7, row 0; the arrow right of it points down, every other arrow points left.
- Boat cards snap to cells; dropping on the stone or on another boat cancels; dragging a boat off the grid retracts it.
- Start Combat: trash appears at the right edge, moves 1 tile every 2 s (× speed_mult), turns down after the stone.
- Trash touching a boat: boat loses HP equal to the trash's HP, trash disappears, scrap goes up.
- Trash reaching the house: lanting HP drops by the trash's HP, no scrap.
- A slow card slows trash for its duration, then speed returns to normal.

