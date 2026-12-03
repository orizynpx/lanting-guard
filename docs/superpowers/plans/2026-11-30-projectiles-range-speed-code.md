# Projectiles, attack patterns, game speed — Implementation Guide (full code)

Builds on the river grid (`2026-11-30-river-grid-code.md`). New files are given in full;
existing files show exactly what to replace. Open the editor after adding files so the new
`class_name`s register.

## Rules (decisions)

- A boat's range is a **text pattern** (multi-line string) on its card. `J` is the boat, `X` is a
  cell it can hit, any other character (`.`, space, `-`) is an empty cell. The first character of
  every line is the same column. Example:
  ```
  XX
  JXXX
  XX
  ```
  hits: above, above-right, three tiles to the right, below, below-right. Patterns may reach in any
  direction; cells outside the river grid are ignored. The cone sensor is removed.
- A boat fires only when a trash stands in one of its pattern cells, at the **nearest** one, then waits `attack_cooldown` seconds.
- The boat fires a **projectile** (the dart sprite) straight at that trash at 192 px/s (8 tiles/s
  horizontally), rotated to face its flight direction. It hits the **first living trash** it passes,
  deals the boat's `attack_damage`, and disappears. If it flies past the farthest pattern cell, it disappears.
- A trash counts as being in a row by the cell its position is in (`world_to_cell`), so trash
  that is mid-turn between rows belongs to whichever row it is currently over.
- **Range preview**: the pattern cells are shown when a placed boat is clicked, while a placed boat
  is dragged, and while a boat card is dragged from the hand. While dragging, the preview sits on the
  cell the boat would snap to: yellow if it can be dropped there, red if not.
- **Speed button**: one button cycling 1x → 2x → 4x → 16x → 1x via `Engine.time_scale`.
  Speed resets to 1x when the combat ends (win, lose, or leaving the scene).


**About commits:** Godot 4 creates a `.uid` file next to every new script. Commit it together with the script (adding the folder or using the `*` pattern below does that). Commit only after the editor shows no script errors. Each step leaves the game runnable, so you can test before every commit.

---

## Step 1 — Components

New file `common/components/grid attack/grid_attack_component.gd`:

```gdscript
class_name GridAttackComponent extends RefCounted

var offsets: Array[Vector2i] ## cells the boat can hit, relative to its own cell (parsed from the pattern)
var damage: int
var cooldown: float
var timer: float

func _init(offsets: Array[Vector2i] = [], damage: int = 5, cooldown: float = 1.0, timer: float = 0.0) -> void:
	self.offsets = offsets
	self.damage = damage
	self.cooldown = cooldown
	self.timer = timer
```

New file `combats/attack_pattern.gd`:

```gdscript
class_name AttackPattern
extends RefCounted
## Turns a text attack pattern into cell offsets relative to the boat.
## J = the boat, X = a cell it can hit, any other character ('.', space, '-') = empty.
## The first character of every line is the same column, e.g.
##   XX
##   JXXX
##   XX
## -> (0,-1) (1,-1) (1,0) (2,0) (3,0) (0,1) (1,1)

const BOAT := "J"
const HIT := "X"

static func parse(pattern : String) -> Array[Vector2i]:
	var lines := pattern.replace("\r", "").split("\n")
	var boat := Vector2i(-1, -1)
	var hits : Array[Vector2i] = []
	for y in lines.size():
		var line : String = lines[y]
		for x in line.length():
			var symbol := line[x].to_upper()
			if symbol == BOAT:
				boat = Vector2i(x, y)
			elif symbol == HIT:
				hits.append(Vector2i(x, y))
	if boat == Vector2i(-1, -1):
		push_warning("Attack pattern has no 'J': \"%s\"" % pattern)
		return []
	var offsets : Array[Vector2i] = []
	for hit in hits:
		offsets.append(hit - boat)
	return offsets
```

New file `common/components/projectile/projectile_component.gd`:

```gdscript
class_name ProjectileComponent extends RefCounted

var damage: int
var velocity: Vector2 ## world px per second
var max_distance: float ## disappears after flying this far
var travelled: float

func _init(damage: int = 5, velocity: Vector2 = Vector2.ZERO, max_distance: float = 0.0, travelled: float = 0.0) -> void:
	self.damage = damage
	self.velocity = velocity
	self.max_distance = max_distance
	self.travelled = travelled
```

**Commit**
```bash
git add "common/components/grid attack"
git add "common/components/projectile"
git add "combats/attack_pattern.gd*"
git commit -m "feat(combat): add attack patterns, grid attack and projectile components"
```

---

## Step 2 — Projectile entity and spawner

New file `entities/projectiles/projectile_entity.gd`:

```gdscript
class_name ProjectileEntity
extends ECSEntity
## A dart fired by a boat. Movement and hits are handled by ProjectileSystem.

const TEXTURE := preload("res://assets/sprites/projectile_dart.png")
## The dart art points up; this turns it to point along +x. Set to 0.0 for art that points right.
const SPRITE_ROTATION := PI * 0.5

func setup(ecs_world : ECSWorld, from : Vector2, projectile : ProjectileComponent) -> void:
	position = from
	rotation = projectile.velocity.angle()
	var sprite := Sprite2D.new()
	sprite.texture = TEXTURE
	sprite.rotation = SPRITE_ROTATION
	add_child(sprite)
	_register(ecs_world)
	world.add_component(entity_id, projectile)
```

New file `combats/projectile_spawner.gd`:

```gdscript
class_name ProjectileSpawner
extends RefCounted
## Creates projectile entities under the World node (systems are RefCounted and can't add nodes).

var _parent : Node
var _speed : float

func _init(parent : Node, speed : float = 192.0) -> void:
	_parent = parent
	_speed = speed

func spawn(world : ECSWorld, from : Vector2, target : Vector2, damage : int, max_distance : float) -> void:
	var direction := (target - from).normalized()
	if direction == Vector2.ZERO:
		direction = Vector2.RIGHT
	var projectile := ProjectileEntity.new()
	_parent.add_child(projectile)
	projectile.setup(world, from, ProjectileComponent.new(damage, direction * _speed, max_distance))
```

**Commit**
```bash
git add "entities/projectiles"
git add "combats/projectile_spawner.gd*"
git commit -m "feat(combat): add projectile entity and spawner"
```

---

## Step 3 — Systems

New file `systems/grid attack/grid_attack_system.gd`:

```gdscript
class_name GridAttackSystem
extends ECSSystem
## Boats fire at the nearest living trash standing in one of their pattern cells.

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
		if attack.timer > 0.0 or attack.offsets.is_empty():
			continue
		var grid_pos : GridPositionComponent = world.get_component(id, GridPositionComponent)
		var xform : TransformComponent = world.get_component(id, TransformComponent)
		var target_id := _find_target(world, trash_ids, grid_pos.cell, xform.position, attack.offsets)
		if target_id == -1:
			continue
		var target_xform : TransformComponent = world.get_component(target_id, TransformComponent)
		_projectiles.spawn(world, xform.position, target_xform.position, attack.damage, _max_distance(attack.offsets))
		attack.timer = attack.cooldown

func _find_target(world : ECSWorld, trash_ids : Array, boat_cell : Vector2i, boat_pos : Vector2, offsets : Array[Vector2i]) -> int:
	var best_id := -1
	var best_distance := INF
	for trash_id in trash_ids:
		var health : HealthComponent = world.get_component(trash_id, HealthComponent)
		var xform : TransformComponent = world.get_component(trash_id, TransformComponent)
		if health == null or xform == null or health.current <= 0:
			continue
		var cell := _grid.world_to_cell(xform.position)
		if not _grid.is_in_bounds(cell) or not offsets.has(cell - boat_cell):
			continue
		var distance := boat_pos.distance_to(xform.position)
		if distance < best_distance:
			best_distance = distance
			best_id = trash_id
	return best_id

## Distance to the farthest pattern cell plus half a cell; darts disappear after flying this far.
func _max_distance(offsets : Array[Vector2i]) -> float:
	var farthest := 0.0
	for offset in offsets:
		farthest = maxf(farthest, (Vector2(offset) * _grid.cell_size).length())
	return farthest + _grid.cell_size.length() * 0.5
```

New file `systems/projectile/projectile_system.gd`:

```gdscript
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
```

**Commit**
```bash
git add "systems/grid attack"
git add "systems/projectile"
git commit -m "feat(combat): add grid attack and projectile systems"
```

---

## Step 4 — Boats use grid range instead of the cone

Replace the whole `entities/units/player_unit_entity.gd`:

```gdscript
class_name PlayerUnitEntity
extends ECSEntity

@export var max_health : int = 30
@export var move_speed : float = 144.0
@export var attack_damage : int = 10
@export_multiline var attack_pattern : String = "JXXX" ## J = boat, X = hit cell (see AttackPattern)
@export var attack_cooldown : float = 1.0
@export var texture: Texture2D

var _selected : bool = false
var _drag_invalid : bool = false

const HEALTH_BAR_WIDTH := 14
const HEALTH_BAR_HEIGHT := 2.0
const HEALTH_BAR_Y_OFFSET := -12.0

func setup(ecs_world : ECSWorld) -> void:
	$Sprite2D.texture = texture
	_register(ecs_world)
	world.add_component(entity_id, HealthComponent.new(max_health, max_health))
	world.add_component(entity_id, FactionComponent.new(FactionComponent.FactionType.PLAYER))
	world.add_component(entity_id, MotionComponent.new(move_speed, Vector2.ZERO, position))
	world.add_component(entity_id, GridAttackComponent.new(AttackPattern.parse(attack_pattern), attack_damage, attack_cooldown))
	queue_redraw()

func move_to(target_position : Vector2) -> void:
	if entity_id == -1:
		return
	var motion : MotionComponent = world.get_component(entity_id, MotionComponent)
	if motion:
		motion.destination = target_position

func set_drag_position(new_position : Vector2, valid_drop : bool) -> void:
	if entity_id == -1:
		return
	_drag_invalid = not valid_drop
	var xform : TransformComponent = world.get_component(entity_id, TransformComponent)
	if xform:
		xform.position = new_position
	var motion : MotionComponent = world.get_component(entity_id, MotionComponent)
	if motion:
		motion.velocity = Vector2.ZERO
		motion.destination = new_position
	position = new_position
	queue_redraw()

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

func set_selected(value : bool) -> void:
	_selected = value
	if not value:
		_drag_invalid = false
	queue_redraw()

func _process(_delta : float) -> void:
	queue_redraw()

func _draw() -> void:
	if entity_id == -1 or world == null:
		return

	if _selected:
		var indicator_color := Color(1, 0.25, 0.25, 0.35) if _drag_invalid else Color(1, 1, 0, 0.35)
		draw_circle(Vector2.ZERO, 10.0, indicator_color)

	var health : HealthComponent = world.get_component(entity_id, HealthComponent)
	if health == null:
		return
	var top_left := Vector2(-HEALTH_BAR_WIDTH * 0.5, HEALTH_BAR_Y_OFFSET)
	var ratio : float = clampf(float(health.current) / float(maxi(health.max, 1)), 0.0, 1.0)
	draw_rect(Rect2(top_left, Vector2(HEALTH_BAR_WIDTH, HEALTH_BAR_HEIGHT)), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(top_left, Vector2(HEALTH_BAR_WIDTH * ratio, HEALTH_BAR_HEIGHT)), Color(0.25, 0.9, 0.35, 1.0))
	draw_rect(Rect2(top_left, Vector2(HEALTH_BAR_WIDTH, HEALTH_BAR_HEIGHT)), Color(0, 0, 0, 1.0), false, 1.0)
```

`combats/unit_placement_service.gd` — in `place_unit`, replace these four lines:

```gdscript
	unit.sensor_radius = card.unit_sensor_radius
	unit.sensor_fov_degrees = card.unit_sensor_fov_degrees
	unit.attack_damage = card.unit_attack_damage
	unit.attack_pattern = card.unit_attack_pattern
```

with:

```gdscript
	unit.attack_damage = card.unit_attack_damage
	unit.attack_pattern = card.unit_attack_pattern
```

`cards/card_resource.gd` — in the Unit group, delete `unit_sensor_radius`, `unit_sensor_fov_degrees`
and `unit_attack_range`, and add:

```gdscript
## Attack range as text: J = the boat, X = a cell it can hit, '.' or space = empty.
@export_multiline var unit_attack_pattern : String = "JXXX"
```

Card files — delete the old `unit_attack_range = ...` line from each .tres, then set
**Unit Attack Pattern** in the Inspector (it is a multi-line text box):

| Card | Pattern |
|---|---|
| `jukung_striker.tres` | `JX` |
| `jukung_sumpit.tres` | `JXXXX` |
| `jukung_wall.tres` | `JX` |

These keep today's behaviour. Some variations you could try:

```
Spread shot      Cross           Behind too      Long lane
XX               .X.             XJXX            JXXXXXXX
JXXX             XJX
XX               .X.
```

(Use `.` for empty cells; leading spaces also work but are easy to lose when editing.)

`scenes/game_scene/stage/combat_stage.gd` — in `_ready()`, replace the `systems = [...]` block with:

```gdscript
	var projectile_spawner := ProjectileSpawner.new(world_node)
	systems = [
		SlowSystem.new(),
		CurrentMotionSystem.new(_grid),
		GridAttackSystem.new(_grid, projectile_spawner),
		ProjectileSystem.new(),
		ContactSystem.new(),
		MotionSystem.new(),
		HealthSystem.new(),
		RenderSyncSystem.new(),
	]
```

Delete the cone/old combat code (nothing references it after this step):
- `systems/cone sensor/` and `common/components/cone sensor/`
- `systems/combat/` and `common/components/combat/`

**Commit**
(`git add` on the deleted folders records the deletions.)

```bash
git add "entities/units"
git add "combats/unit_placement_service.gd"
git add "cards"
git add "scenes/game_scene/stage/combat_stage.gd"
git add "systems/cone sensor"
git add "systems/combat"
git add "common/components/cone sensor"
git add "common/components/combat"
git commit -m "refactor(combat): replace cone sensor with grid-based range and projectiles"
```

---

## Step 5 — Range preview (click or drag a boat)

New file `scenes/game_scene/stage/range_preview.gd`:

```gdscript
class_name RangePreview
extends Node2D
## Highlights a boat's attack pattern: its own cell (outlined) and every pattern cell inside the grid.

const VALID := Color(1, 1, 0, 0.25)
const INVALID := Color(1, 0.25, 0.25, 0.25)
const CELL_OUTLINE := Color(1, 1, 1, 0.6)

var grid : RiverGrid

var _cell : Vector2i = Vector2i.ZERO
var _offsets : Array[Vector2i] = []
var _valid : bool = true

func _ready() -> void:
	visible = false

func show_range(cell : Vector2i, offsets : Array[Vector2i], valid : bool = true) -> void:
	_cell = cell
	_offsets = offsets
	_valid = valid
	visible = true
	queue_redraw()

func hide_range() -> void:
	visible = false

func _draw() -> void:
	if grid == null:
		return
	var size := grid.cell_size
	draw_rect(Rect2(grid.cell_to_world(_cell) - size * 0.5, size), CELL_OUTLINE, false, 1.0)
	var color := VALID if _valid else INVALID
	for offset in _offsets:
		var target := _cell + offset
		if grid.is_in_bounds(target):
			draw_rect(Rect2(grid.cell_to_world(target) - size * 0.5, size), color)
```

`combats/unit_selection_controller.gd`:

1. Add next to the other signals:
```gdscript
signal drag_moved(unit_id : int, position : Vector2)
```
2. In `handle_motion`, right after the `node.set_drag_position(...)` line, add:
```gdscript
		drag_moved.emit(_drag_unit_id, position)
```

`scenes/game_scene/stage/combat_stage.gd`:

1. Add next to `var _grid`:
```gdscript
var _range_preview : RangePreview
```
2. At the end of `_spawn_grid_visuals()`, add (sits just above the checkerboard, under boats/trash/darts):
```gdscript
	_range_preview = RangePreview.new()
	_range_preview.grid = _grid
	world_node.add_child(_range_preview)
	world_node.move_child(_range_preview, 1)
```
3. In `_build_controllers()`, right after `_selection = UnitSelectionController.new(...)`, add:
```gdscript
	_selection.selection_changed.connect(_on_selection_changed)
	_selection.drag_moved.connect(_on_unit_drag_moved)
```
4. Replace the three card-drag functions:
```gdscript
func _on_card_drag_started(card : CardResource, global_position : Vector2) -> void:
	if card.type == CardResource.CardType.UNIT:
		_update_unit_card_preview(card, global_position)
		return
	if not _phase_controller.is_combat():
		return
	drop_preview.begin(card, global_position)

func _on_card_drag_updated(card : CardResource, global_position : Vector2) -> void:
	if card.type == CardResource.CardType.UNIT:
		_update_unit_card_preview(card, global_position)
		return
	drop_preview.update_target(global_position)

func _on_card_drag_ended(_card : CardResource) -> void:
	_range_preview.hide_range()
	drop_preview.finish()
```
5. Add these functions (e.g. under a `## Range preview` heading):
```gdscript
func _update_unit_card_preview(card : CardResource, global_position : Vector2) -> void:
	var cell := _grid.world_to_cell(_screen_to_world(global_position))
	if not _phase_controller.is_preparation() or not _grid.is_in_bounds(cell):
		_range_preview.hide_range()
		return
	_range_preview.show_range(cell, AttackPattern.parse(card.unit_attack_pattern), _grid.can_place_boat(cell))

func _on_selection_changed(unit_id : int) -> void:
	if unit_id == -1:
		_range_preview.hide_range()
		return
	var grid_pos : GridPositionComponent = world.get_component(unit_id, GridPositionComponent)
	var attack : GridAttackComponent = world.get_component(unit_id, GridAttackComponent)
	if grid_pos == null or attack == null:
		return
	_range_preview.show_range(grid_pos.cell, attack.offsets)

func _on_unit_drag_moved(unit_id : int, position : Vector2) -> void:
	var attack : GridAttackComponent = world.get_component(unit_id, GridAttackComponent)
	var cell := _grid.world_to_cell(position)
	if attack == null or not _grid.is_in_bounds(cell):
		_range_preview.hide_range()
		return
	_range_preview.show_range(cell, attack.offsets, _unit_placement.can_move_to(unit_id, position))
```

**Commit**
```bash
git add "scenes/game_scene/stage/range_preview.gd*"
git add "combats/unit_selection_controller.gd"
git add "scenes/game_scene/stage/combat_stage.gd"
git commit -m "feat(combat): show boat range on click and drag"
```

---

## Step 6 — Game speed button

New file `combats/game_speed_controller.gd`:

```gdscript
class_name GameSpeedController
extends RefCounted
## Cycles combat speed 1x -> 2x -> 4x -> 16x -> 1x by scaling Engine.time_scale.

signal speed_changed(multiplier : float)

const SPEEDS : Array[float] = [1.0, 2.0, 4.0, 16.0]

var _index : int = 0

func current() -> float:
	return SPEEDS[_index]

func cycle() -> void:
	_index = (_index + 1) % SPEEDS.size()
	_apply()

func reset() -> void:
	_index = 0
	_apply()

func _apply() -> void:
	Engine.time_scale = SPEEDS[_index]
	speed_changed.emit(SPEEDS[_index])
```

Scene `combat_stage.tscn`:
1. Add a `Button` named `SpeedButton` under `HUD/SafeAreaMarginContainer`; tick **Access as Unique Name**.
2. Anchors Preset **Top Right**; `Offset Left` = -80, `Offset Top` = 16, `Offset Right` = -16, `Offset Bottom` = 56.
3. `Text` = `1x`; Theme Overrides → Font Sizes → `Font Size` = 12.
4. On `HUD/SafeAreaMarginContainer/MarginContainer` (status row), set `Margin Right` = **96** so the row never runs under the button.

`scenes/game_scene/stage/combat_stage.gd`:

1. Add with the other `@onready` vars:
```gdscript
@onready var speed_button : Button = %SpeedButton
```
2. Add with the other `var _...` fields:
```gdscript
var _speed : GameSpeedController
```
3. At the end of `_build_controllers()`, add:
```gdscript
	_speed = GameSpeedController.new()
	_speed.speed_changed.connect(_on_speed_changed)
	speed_button.pressed.connect(_speed.cycle)
	_speed.reset()
```
4. Add this function (e.g. in the HUD section):
```gdscript
func _on_speed_changed(multiplier : float) -> void:
	speed_button.text = "%dx" % int(multiplier)
```
5. In `_exit_tree()`, add:
```gdscript
	Engine.time_scale = 1.0
```
6. In `_on_all_waves_cleared()` and `_on_player_died()`, right after `_game_over = true`, add:
```gdscript
	_speed.reset()
```

**Commit**
```bash
git add "combats/game_speed_controller.gd*"
git add "scenes/game_scene/stage/combat_stage.gd"
git add "scenes/game_scene/stage/combat_stage.tscn"
git commit -m "feat(combat): add 1x/2x/4x/16x speed button"
```

---

## Step 7 — Check in game

- Click a placed boat: its cell is outlined and its pattern cells light up (Striker/Wall 1 tile ahead, Sumpit 4 tiles ahead).
- Drag a placed boat or a boat card over the grid: the preview follows the cell under your finger,
  yellow where it can be dropped, red on a stone or another boat; it disappears on drop.
- In combat, a boat fires a dart only when trash is in one of its pattern cells; trash elsewhere is ignored.
- Give a boat the `XX / JXXX / XX` pattern: it also fires up/down/diagonally, and the dart faces its flight direction.
- A pattern without `J` prints a warning and the boat never fires.
- Darts hit the first trash they reach, which loses the boat's damage; no dart passes through a hit trash.
- Speed button cycles 1x/2x/4x/16x; trash, darts, spawning and energy all speed up; at 16x darts still hit.
- After winning or losing, the reward/lose screen runs at 1x.

Notes:
- At 16x each physics tick covers ~0.27 s of game time. Projectile hits are checked over the whole
  distance travelled, so they don't skip trash; trash contact is clamped at the half-tile point, so it
  doesn't skip boats either.
- If the dart points the wrong way, change `SPRITE_ROTATION` in `projectile_entity.gd` (0, PI*0.5, PI, -PI*0.5).
