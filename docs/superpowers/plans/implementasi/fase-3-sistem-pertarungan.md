# Fase 3 — Sistem pertarungan

**Tujuan:** pertarungan dimainkan dari `CombatStageDefinition`:
- arus berganti setiap gelombang dan dibelokkan batu sesuai arahnya;
- sampah di luar arus bergerak setengah kecepatan;
- sampah dibuat dari `TrashDefinition` (HP, speed, trait);
- jukung menyerang Single atau AoE 1×1, lurus atau lob;
- trait Kardus, Aki Mobil, Jaring Ikan, LimnoGuard, Eceng Gondok berjalan;
- modifier Pencemaran Besar diterapkan ke salinan stage.

Stage yang dipakai di fase ini adalah `test_stage` (F6). Fase 6 mengganti sumbernya dengan node peta.

**Branch:** `feature/fase-3-sistem-pertarungan`
**Butuh:** Fase 2 selesai, `levels/combat/stages/easy_a.tres` sudah dibuat.

Urutan sistem setelah fase ini:

```
SlowSystem → StunSystem → EnrageSystem → HyacinthSystem → CurrentMotionSystem
→ GridAttackSystem → ProjectileSystem → ContactSystem → MotionSystem → HealthSystem → RenderSyncSystem
```

---

## Langkah 3.1 — Setup pertarungan dan modifier

File baru; belum dipakai di mana pun, jadi game tetap berjalan seperti sebelumnya.

### `levels/combat/combat_setup.gd`

```gdscript
class_name CombatSetup
extends RefCounted
## Runtime copy of a stage with its modifier applied. Modifiers change this copy, never the .tres.

const BOSS_MAX_ARUS := 5
const MAX_ARUS_WITH_MODIFIER := 4

var stage : CombatStageDefinition
var rows : int = 5
var stones : Array[StoneDefinition] = []
var waves : Array[WaveDefinition] = []
var trash_hp_bonus : int = 0
var trash_speed_bonus : float = 0.0
## Hama Berlebihan: every Nth spawned trash starts with an Eceng Gondok shield (0 = off).
var hyacinth_every : int = 0
var scrap_reward : int = 0
var modifier : int = CombatModifier.Kind.NONE

static func from_stage(source : CombatStageDefinition, modifier_kind : int = CombatModifier.Kind.NONE, rng : RandomNumberGenerator = null) -> CombatSetup:
	var setup := CombatSetup.new()
	setup.stage = source
	setup.scrap_reward = source.scrap_reward
	for stone in source.stones:
		if stone:
			var copy := StoneDefinition.new()
			copy.cell = stone.cell
			copy.direction = stone.direction
			setup.stones.append(copy)
	for wave in source.waves:
		if wave:
			setup.waves.append(_copy_wave(wave))
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	CombatModifierOps.apply(setup, modifier_kind, rng)
	return setup

func is_boss() -> bool:
	return stage.is_boss()

func display_name() -> String:
	return stage.display_name

static func _copy_wave(wave : WaveDefinition) -> WaveDefinition:
	var copy := WaveDefinition.new()
	copy.spawn_interval = wave.spawn_interval
	for arus in wave.arus:
		if arus == null:
			continue
		var arus_copy := ArusSpawn.new()
		arus_copy.row = arus.row
		arus_copy.trash = arus.trash.duplicate()
		copy.arus.append(arus_copy)
	return copy
```

### `levels/combat/combat_modifier_ops.gd`

```gdscript
class_name CombatModifierOps
extends RefCounted
## Applies a Pencemaran Besar modifier to a CombatSetup.

const NARROW_ROWS := 3

static func apply(setup : CombatSetup, kind : int, rng : RandomNumberGenerator) -> void:
	setup.modifier = kind
	match kind:
		CombatModifier.Kind.SAMPAH_TEBAL:
			setup.trash_hp_bonus += 2
		CombatModifier.Kind.ALIRAN_DERAS:
			setup.trash_speed_bonus += 0.6
		CombatModifier.Kind.LEBIH_BANYAK_ARUS:
			_add_arus(setup, rng)
		CombatModifier.Kind.SUNGAI_SEMPIT:
			_narrow_river(setup)
		CombatModifier.Kind.HAMA_BERLEBIHAN:
			setup.hyacinth_every = 3

## +1 arus in every wave, on a random free row that is not blocked by a boulder at the right edge.
## Its trash copies a random existing arus of that wave.
static func _add_arus(setup : CombatSetup, rng : RandomNumberGenerator) -> void:
	var cap := CombatSetup.BOSS_MAX_ARUS if setup.is_boss() else CombatSetup.MAX_ARUS_WITH_MODIFIER
	for wave in setup.waves:
		if wave.arus.is_empty() or wave.arus.size() >= cap:
			continue
		var used := wave.arus_rows()
		var free_rows : Array[int] = []
		for row in setup.rows:
			if not used.has(row) and not _has_stone(setup, Vector2i(CombatStageDefinition.GRID_COLS - 1, row)):
				free_rows.append(row)
		if free_rows.is_empty():
			continue
		var source : ArusSpawn = wave.arus[rng.randi_range(0, wave.arus.size() - 1)]
		var extra := ArusSpawn.new()
		extra.row = free_rows[rng.randi_range(0, free_rows.size() - 1)]
		extra.trash = source.trash.duplicate()
		wave.arus.append(extra)

## Rows 1 and 5 are removed: everything in them moves one row toward the middle.
static func _narrow_river(setup : CombatSetup) -> void:
	setup.rows = NARROW_ROWS
	var stones_by_cell := {}
	for stone in setup.stones:
		stone.cell = Vector2i(stone.cell.x, _narrow_row(stone.cell.y))
		if not stones_by_cell.has(stone.cell):
			stones_by_cell[stone.cell] = stone
	setup.stones.clear()
	for stone in stones_by_cell.values():
		setup.stones.append(stone)
	for wave in setup.waves:
		var by_row := {}
		var kept : Array[ArusSpawn] = []
		for arus in wave.arus:
			var row := _narrow_row(arus.row)
			if by_row.has(row):
				by_row[row].trash.append_array(arus.trash)
			else:
				arus.row = row
				by_row[row] = arus
				kept.append(arus)
		wave.arus = kept

## Row in a 5-row river -> row in the 3-row river.
static func _narrow_row(row : int) -> int:
	return clampi(row, 1, 3) - 1

static func _has_stone(setup : CombatSetup, cell : Vector2i) -> bool:
	for stone in setup.stones:
		if stone.cell == cell:
			return true
	return false
```

> Keputusan default (catat di `data/keputusan.md`): *Lebih Banyak Arus* menambah 1 arus **di setiap
> gelombang**, isi sampahnya menyalin arus lain di gelombang itu.

**Cek:** proyek terbuka tanpa error di Output.

**Commit**
```bash
git add levels/combat/combat_setup.gd* levels/combat/combat_modifier_ops.gd*
git commit -m "feat(combat): combat setup with modifiers applied to a stage copy" -m "Fase 3.1"
```

---

## Langkah 3.2 — Komponen dan helper baru

### `common/components/stun/stun_component.gd`

```gdscript
class_name StunComponent extends RefCounted
## Cannot move (trash) or attack (jukung) while remaining > 0.

var remaining: float

func _init(remaining: float = 1.0) -> void:
	self.remaining = remaining
```

### `common/components/hyacinth shield/hyacinth_shield_component.gd`

```gdscript
class_name HyacinthShieldComponent extends RefCounted
## Eceng Gondok merged into a trash: absorbs hits first (no carry-over) and slows the trash.

var hp: int
var speed_penalty: float

func _init(hp: int = 3, speed_penalty: float = 0.2) -> void:
	self.hp = hp
	self.speed_penalty = speed_penalty
```

### `systems/stun/stun_system.gd`

```gdscript
class_name StunSystem
extends ECSSystem

func process(world : ECSWorld, delta : float) -> void:
	for id in world.query([StunComponent]):
		var stun : StunComponent = world.get_component(id, StunComponent)
		stun.remaining -= delta
		if stun.remaining <= 0.0:
			world.remove_component(id, StunComponent)

## Stuns an entity, keeping the longer of the current and the new duration.
static func apply(world : ECSWorld, entity_id : int, seconds : float) -> void:
	var stun : StunComponent = world.get_component(entity_id, StunComponent)
	if stun == null:
		world.add_component(entity_id, StunComponent.new(seconds))
	else:
		stun.remaining = maxf(stun.remaining, seconds)
```

### `combats/trash_damage.gd`

```gdscript
class_name TrashDamage
extends RefCounted
## Damage rules for trash.
## - A lone Eceng Gondok cannot be targeted.
## - A shield (merged Eceng Gondok) takes hits first; extra damage does not carry over.

static func is_targetable(world : ECSWorld, id : int) -> bool:
	if world.has_component(id, WaterHyacinthComponent):
		return false
	var health : HealthComponent = world.get_component(id, HealthComponent)
	return health != null and health.current > 0

static func targetable_trash(world : ECSWorld) -> Array:
	var result := []
	for id in world.query([CurrentFollowerComponent, HealthComponent, TransformComponent]):
		if is_targetable(world, id):
			result.append(id)
	return result

static func apply(world : ECSWorld, id : int, amount : int) -> void:
	if amount <= 0 or not is_targetable(world, id):
		return
	var shield : HyacinthShieldComponent = world.get_component(id, HyacinthShieldComponent)
	if shield:
		shield.hp -= amount
		if shield.hp <= 0:
			world.remove_component(id, HyacinthShieldComponent)
		world.entity_damaged.emit(id, amount)
		return
	var health : HealthComponent = world.get_component(id, HealthComponent)
	health.current = maxi(0, health.current - amount)
	world.entity_damaged.emit(id, amount)

static func trash_in_cell(world : ECSWorld, grid : RiverGrid, cell : Vector2i) -> Array:
	var result := []
	for id in targetable_trash(world):
		var xform : TransformComponent = world.get_component(id, TransformComponent)
		if grid.world_to_cell(xform.position) == cell:
			result.append(id)
	return result

## AoE 1x1: every targetable trash on the tile.
static func damage_cell(world : ECSWorld, grid : RiverGrid, cell : Vector2i, amount : int) -> void:
	for id in trash_in_cell(world, grid, cell):
		apply(world, id, amount)

static func first_in_cell(world : ECSWorld, grid : RiverGrid, cell : Vector2i) -> int:
	var ids := trash_in_cell(world, grid, cell)
	return ids[0] if not ids.is_empty() else -1
```

### `combats/trash_trait_ops.gd`

```gdscript
class_name TrashTraitOps
extends RefCounted
## What trash traits do when trash explodes or is destroyed.

## Aki Mobil: damages every jukung within radius_tiles of its cell. Explodes only once.
static func explode(world : ECSWorld, grid : RiverGrid, trash_id : int) -> void:
	var explode_comp : ExplodeComponent = world.get_component(trash_id, ExplodeComponent)
	var xform : TransformComponent = world.get_component(trash_id, TransformComponent)
	if explode_comp == null or xform == null or explode_comp.exploded:
		return
	explode_comp.exploded = true
	var center := grid.world_to_cell(xform.position)
	for id in world.query([FactionComponent, GridPositionComponent, HealthComponent]):
		var faction : FactionComponent = world.get_component(id, FactionComponent)
		if faction.type != FactionComponent.FactionType.PLAYER:
			continue
		var cell : Vector2i = (world.get_component(id, GridPositionComponent) as GridPositionComponent).cell
		if absi(cell.x - center.x) > explode_comp.radius_tiles or absi(cell.y - center.y) > explode_comp.radius_tiles:
			continue
		var health : HealthComponent = world.get_component(id, HealthComponent)
		health.current = maxi(0, health.current - explode_comp.damage)
		world.entity_damaged.emit(id, explode_comp.damage)

## Called just before a destroyed trash is removed.
static func on_destroyed(world : ECSWorld, grid : RiverGrid, trash_id : int, energy : EnergyEconomy) -> void:
	var drop : EnergyDropComponent = world.get_component(trash_id, EnergyDropComponent)
	if drop and randf() < drop.chance:
		energy.gain(drop.amount)
	explode(world, grid, trash_id)
```

**Cek:** tidak ada error di Output.

**Commit**
```bash
git add common/components/stun "common/components/hyacinth shield" systems/stun combats/trash_damage.gd* combats/trash_trait_ops.gd*
git commit -m "feat(combat): stun, hyacinth shield and trash damage helpers" -m "Fase 3.2"
```

---

## Langkah 3.3 — Arus per gelombang, batu berarah, sampah dari data

Langkah ini paling besar karena grid, spawner, sampah, dan `combat_stage.gd` harus berubah bersamaan
supaya game bisa jalan lagi.

### a. `combats/river_grids.gd` (ganti seluruh isi)

```gdscript
class_name RiverGrid
extends RefCounted
## River grid: geometry, boulders, boat occupancy, the current of every cell and the arus of the
## active wave. Cells are Vector2i(column, row). Row 0 is the top. Column -1 is the base.

signal arus_changed

const LEFT := Vector2i(-1, 0)
const CELL_SIZE := Vector2(24, 20)
const VIEW_HEIGHT := 144.0
const ORIGIN_X := 100.0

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

## The grid is centred vertically in the 320x144 view, so a 3-row river (Sungai Sempit) moves down.
func _init(rows : int = 5, cols : int = 9, cell_size : Vector2 = CELL_SIZE, base_speed : float = 0.5) -> void:
	self.rows = rows
	self.cols = cols
	self.cell_size = cell_size
	self.base_speed = base_speed
	origin = Vector2(ORIGIN_X, (VIEW_HEIGHT - rows * cell_size.y) / 2.0)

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
```

### b. `entities/stones/stones_entities.gd` (ganti seluruh isi)

```gdscript
class_name StoneEntity
extends ECSEntity
## A boulder. Blocks its cell and bends the arus (see RiverGrid).

const SIZE := Vector2(18, 14)
const COLOR := Color(0.24, 0.24, 0.28, 1.0)
const ARROW_COLOR := Color(1, 1, 1, 0.7)

var _bend : Vector2i = Vector2i.ZERO

func setup(ecs_world : ECSWorld, grid : RiverGrid, stone : StoneDefinition) -> void:
	position = grid.cell_to_world(stone.cell)
	_bend = stone.direction_vector()
	_register(ecs_world)
	world.add_component(entity_id, GridPositionComponent.new(stone.cell, stone.cell))
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(-SIZE * 0.5, SIZE), COLOR)
	var tip := Vector2(0, 4 * _bend.y)
	draw_line(-tip, tip, ARROW_COLOR, 1.0)
	draw_line(tip, tip + Vector2(-2, -2 * _bend.y), ARROW_COLOR, 1.0)
	draw_line(tip, tip + Vector2(2, -2 * _bend.y), ARROW_COLOR, 1.0)
```

### c. `scenes/game_scene/stage/river_grid_debug_view.gd`

1. Tambahkan konstanta `const ARUS := Color(0.3, 0.75, 1.0, 0.18)`.
2. Ganti `_ready()`:

```gdscript
func _ready() -> void:
	if grid:
		grid.arus_changed.connect(queue_redraw)
	queue_redraw()
```

3. Di `_draw()`, tepat setelah baris checkerboard (`draw_rect(Rect2(grid.origin + ...`), tambahkan:

```gdscript
			if grid.is_arus_cell(cell):
				draw_rect(Rect2(grid.origin + Vector2(cell) * grid.cell_size, size), ARUS)
```

### d. `entities/enemies/enemy_entity.gd` (ganti seluruh isi)

```gdscript
class_name EnemyEntity
extends ECSEntity
## Trash. Built from a TrashDefinition; rides the river current and never attacks.

const HEALTH_BAR_WIDTH := 12.0
const HEALTH_BAR_HEIGHT := 2.0
const HEALTH_BAR_Y_OFFSET := -10.0
const SHIELD_COLOR := Color(0.35, 0.85, 0.35, 1.0)

var definition : TrashDefinition

func setup(ecs_world : ECSWorld, grid : RiverGrid, trash : TrashDefinition, row : int, hp_bonus : int = 0, speed_bonus : float = 0.0) -> void:
	definition = trash
	if trash.texture:
		$Sprite2D.texture = trash.texture
		$Sprite2D.hframes = 1
	var spawn_cell := Vector2i(grid.cols, row)
	position = grid.cell_to_world(spawn_cell)
	_register(ecs_world)
	var max_hp := trash.max_health + hp_bonus
	world.add_component(entity_id, HealthComponent.new(max_hp, max_hp))
	world.add_component(entity_id, FactionComponent.new(FactionComponent.FactionType.ENEMY))
	world.add_component(entity_id, GridPositionComponent.new(spawn_cell, spawn_cell + RiverGrid.LEFT))
	world.add_component(entity_id, CurrentFollowerComponent.new(trash.speed_mult + speed_bonus))
	for t in trash.traits:
		if t:
			t.apply_to(world, entity_id)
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
	if world.has_component(entity_id, HyacinthShieldComponent):
		draw_arc(Vector2.ZERO, 9.0, 0.0, TAU, 16, SHIELD_COLOR, 1.0)
```

### e. `combats/wave_spawner.gd` (ganti seluruh isi)

```gdscript
class_name WaveSpawner
extends RefCounted
## Spawns each wave of a CombatSetup: one queue per arus, one trash every spawn_interval seconds.
## Driven by process(delta) from the stage, so it follows the game speed.

signal wave_started(wave : int, total_waves : int)
signal wave_cleared(wave : int)
signal all_waves_cleared

const FIRST_SPAWN_DELAY := 0.5
const HYACINTH_SHIELD_HP := 3
const HYACINTH_SPEED_PENALTY := 0.2

## 1-based number of the running or last wave; 0 before the first wave.
var current_wave : int = 0

var _world : ECSWorld
var _parent : Node
var _enemy_scene : PackedScene
var _grid : RiverGrid
var _setup : CombatSetup
var _queues : Array = [] # { "row": int, "trash": Array, "next": int, "timer": float }
var _spawning : bool = false
var _alive : int = 0
var _spawned_total : int = 0

func _init(world : ECSWorld, parent : Node, enemy_scene : PackedScene, grid : RiverGrid, setup : CombatSetup) -> void:
	_world = world
	_parent = parent
	_enemy_scene = enemy_scene
	_grid = grid
	_setup = setup

func total_waves() -> int:
	return _setup.waves.size()

func has_more_waves() -> bool:
	return current_wave < total_waves()

## The wave the player is preparing for, or null if none is left.
func upcoming_wave() -> WaveDefinition:
	if current_wave < total_waves():
		return _setup.waves[current_wave]
	return null

## Shows the upcoming wave's arus on the grid, so jukung can be placed against them.
func preview_upcoming_wave() -> void:
	var wave := upcoming_wave()
	var rows : Array[int] = []
	if wave:
		rows = wave.arus_rows()
	_grid.set_arus_rows(rows)

func start_next_wave() -> void:
	var wave := upcoming_wave()
	if wave == null:
		return
	current_wave += 1
	_grid.set_arus_rows(wave.arus_rows())
	_queues.clear()
	for arus in wave.arus:
		if arus:
			_queues.append({ "row": arus.row, "trash": arus.trash, "next": 0, "timer": FIRST_SPAWN_DELAY })
	_spawning = true
	wave_started.emit(current_wave, total_waves())

func process(delta : float) -> void:
	if not _spawning:
		return
	var interval := _setup.waves[current_wave - 1].spawn_interval
	var any_left := false
	for queue in _queues:
		var trash : Array = queue["trash"]
		if queue["next"] >= trash.size():
			continue
		any_left = true
		queue["timer"] -= delta
		while queue["timer"] <= 0.0 and queue["next"] < trash.size():
			_spawn(trash[queue["next"]], queue["row"])
			queue["next"] += 1
			queue["timer"] += interval
	if not any_left:
		_spawning = false
		_check_wave_done()

func _spawn(trash : TrashDefinition, row : int) -> void:
	if _enemy_scene == null or trash == null:
		return
	var enemy : EnemyEntity = _enemy_scene.instantiate()
	_parent.add_child(enemy)
	enemy.setup(_world, _grid, trash, row, _setup.trash_hp_bonus, _setup.trash_speed_bonus)
	_spawned_total += 1
	if _setup.hyacinth_every > 0 and _spawned_total % _setup.hyacinth_every == 0:
		_world.add_component(enemy.entity_id, HyacinthShieldComponent.new(HYACINTH_SHIELD_HP, HYACINTH_SPEED_PENALTY))
	_alive += 1
	enemy.tree_exited.connect(_on_enemy_node_freed, CONNECT_ONE_SHOT)

func _on_enemy_node_freed() -> void:
	_alive -= 1
	_check_wave_done()

func _check_wave_done() -> void:
	if _spawning or _alive > 0 or current_wave == 0:
		return
	if has_more_waves():
		wave_cleared.emit(current_wave)
	else:
		all_waves_cleared.emit()
```

### f. `scenes/game_scene/stage/combat_stage.gd`

1. **Export:** hapus `spawn_interval`, `enemies_per_wave`, `total_waves`, `stone_cells`, `grid_origin`,
   `victory_scrap`. Biarkan `enemy_scene` (scene sampah generik). Tambahkan:

```gdscript
## Stage used when this scene runs without a map node (F6). Fase 6 reads the node's stage instead.
@export var test_stage : CombatStageDefinition = preload("res://levels/combat/stages/easy_a.tres")
@export var test_modifier : CombatModifier.Kind = CombatModifier.Kind.NONE
```

2. Hapus `@onready var spawn_timer : Timer = %SpawnTimer` (node `SpawnTimer` di scene boleh dihapus).
3. Tambahkan field `var _setup : CombatSetup` di bawah `var _grid : RiverGrid`.
4. Di awal `_ready()`, ganti dua baris pembuatan `_grid` dengan:

```gdscript
	_setup = _build_setup()
	_grid = RiverGrid.new(_setup.rows)
	_grid.set_stones(_setup.stones)
```

5. Tambahkan fungsi:

```gdscript
func _build_setup() -> CombatSetup:
	for problem in test_stage.validate():
		push_warning(problem)
	return CombatSetup.from_stage(test_stage, test_modifier)
```

6. Di `_spawn_grid_visuals()`, ganti loop batu dengan:

```gdscript
	for stone in _setup.stones:
		var stone_entity := StoneEntity.new()
		world_node.add_child(stone_entity)
		stone_entity.setup(world, _grid, stone)
```

7. Di `_build_controllers()`, ganti pembuatan `_wave_spawner` dengan:

```gdscript
	_wave_spawner = WaveSpawner.new(world, world_node, enemy_scene, _grid, _setup)
```

8. Di `_physics_process`, tambahkan `_wave_spawner.process(delta)` tepat sebelum loop `for system in systems:`.
9. Di `_apply_phase`, cabang `PREPARATION`, tambahkan di baris pertama:

```gdscript
		_wave_spawner.preview_upcoming_wave()
		_hud.show_wave(_wave_spawner.current_wave + 1, _wave_spawner.total_waves())
```

10. Di `_on_all_waves_cleared()`, ganti `_scrap.collect(victory_scrap)` dengan `_scrap.collect(_setup.scrap_reward)`.

**Cek (F6):**
- Saat persiapan, arus gelombang 1 Easy A (baris 2) berwarna biru muda; arus belok mengikuti panah batu.
- Mulai: sampah Easy A muncul satu per satu di arus, setiap 2 detik.
- Gelombang 2: arus baris 2 dan 4 menyala saat persiapan; sampah muncul di dua arus.
- Menang: Scrap +10 (scrap_reward Easy A).
- Ganti **Test Modifier** ke `Sungai Sempit`: grid jadi 3 baris di tengah layar, arus dan batu ikut pindah.

**Commit**
```bash
git add combats/river_grids.gd entities/stones entities/enemies combats/wave_spawner.gd scenes/game_scene/stage
git commit -m "feat(combat): arus per wave, directional boulders and data-driven trash" -m "Fase 3.3"
```

---

## Langkah 3.4 — Gerak di luar arus, stun, dan trait sampah

### a. `systems/current motion/current_motion_system.gd` (ganti seluruh isi)

```gdscript
class_name CurrentMotionSystem
extends ECSSystem
## Moves trash cell to cell along the current.
## Speed (tiles/s) = grid.base_speed * (speed_mult - shield penalty) * slow, halved outside an arus.
## Stunned trash does not move. When the next cell is a jukung or the base (column -1), trash stops
## halfway and gets a ContactComponent.

const OFF_ARUS_MULTIPLIER := 0.5
const MIN_SPEED_MULT := 0.1

var _grid : RiverGrid

func _init(grid : RiverGrid) -> void:
	_grid = grid

func process(world : ECSWorld, delta : float) -> void:
	for id in world.query([GridPositionComponent, CurrentFollowerComponent, TransformComponent]):
		if world.has_component(id, ContactComponent) or world.has_component(id, StunComponent):
			continue
		var grid_pos : GridPositionComponent = world.get_component(id, GridPositionComponent)
		var follower : CurrentFollowerComponent = world.get_component(id, CurrentFollowerComponent)
		var mult := follower.speed_mult
		var shield : HyacinthShieldComponent = world.get_component(id, HyacinthShieldComponent)
		if shield:
			mult -= shield.speed_penalty
		var speed := _grid.base_speed * maxf(mult, MIN_SPEED_MULT)
		var slow : SlowComponent = world.get_component(id, SlowComponent)
		if slow:
			speed *= slow.multiplier
		if not _grid.is_arus_cell(grid_pos.cell):
			speed *= OFF_ARUS_MULTIPLIER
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

### b. `systems/trash traits/enrage_system.gd`

```gdscript
class_name EnrageSystem
extends ECSSystem
## LimnoGuard Rusak: at or below hp_ratio of max HP, its speed multiplier becomes speed_mult.

func process(world : ECSWorld, _delta : float) -> void:
	for id in world.query([EnrageComponent, HealthComponent, CurrentFollowerComponent]):
		var enrage : EnrageComponent = world.get_component(id, EnrageComponent)
		if enrage.triggered:
			continue
		var health : HealthComponent = world.get_component(id, HealthComponent)
		if health.current <= health.max * enrage.hp_ratio:
			var follower : CurrentFollowerComponent = world.get_component(id, CurrentFollowerComponent)
			follower.speed_mult = enrage.speed_mult
			enrage.triggered = true
```

### c. `systems/trash traits/hyacinth_system.gd`

```gdscript
class_name HyacinthSystem
extends ECSSystem
## Eceng Gondok: when it touches another trash it merges into it as a shield and disappears.

const MERGE_DISTANCE := 8.0

func process(world : ECSWorld, _delta : float) -> void:
	for id in world.query([WaterHyacinthComponent, TransformComponent]):
		var hyacinth : WaterHyacinthComponent = world.get_component(id, WaterHyacinthComponent)
		var pos : Vector2 = (world.get_component(id, TransformComponent) as TransformComponent).position
		for other in world.query([CurrentFollowerComponent, HealthComponent, TransformComponent]):
			if other == id or world.has_component(other, WaterHyacinthComponent) or world.has_component(other, HyacinthShieldComponent):
				continue
			var other_pos : Vector2 = (world.get_component(other, TransformComponent) as TransformComponent).position
			if pos.distance_to(other_pos) > MERGE_DISTANCE:
				continue
			world.add_component(other, HyacinthShieldComponent.new(hyacinth.shield_hp, hyacinth.speed_penalty))
			_remove(world, id)
			break

func _remove(world : ECSWorld, id : int) -> void:
	var node := world.get_node(id)
	world.destroy_entity(id)
	if node and is_instance_valid(node):
		node.queue_free()
```

### d. `systems/contact/contact_system.gd` (ganti seluruh isi)

```gdscript
class_name ContactSystem
extends ECSSystem
## Trash touching a jukung or the base deals its current HP as damage and is destroyed.
## - A lone Eceng Gondok sinks without damage.
## - Jaring Ikan Bekas stuns the jukung it hits; Aki Mobil explodes on hitting a jukung.

var _grid : RiverGrid

func _init(grid : RiverGrid) -> void:
	_grid = grid

func process(world : ECSWorld, _delta : float) -> void:
	for id in world.query([ContactComponent, HealthComponent]):
		var contact : ContactComponent = world.get_component(id, ContactComponent)
		var health : HealthComponent = world.get_component(id, HealthComponent)
		if health.current <= 0:
			world.remove_component(id, ContactComponent)
			continue
		var target_health : HealthComponent = world.get_component(contact.target_id, HealthComponent)
		if target_health == null:
			# Target (e.g. a jukung) is already gone: let the trash keep flowing.
			world.remove_component(id, ContactComponent)
			continue
		if world.has_component(id, WaterHyacinthComponent):
			health.current = 0
			continue
		if not contact.is_base:
			var net : NetComponent = world.get_component(id, NetComponent)
			if net:
				StunSystem.apply(world, contact.target_id, net.stun_seconds)
			TrashTraitOps.explode(world, _grid, id)
		var damage := health.current
		target_health.current = maxi(0, target_health.current - damage)
		world.entity_damaged.emit(contact.target_id, damage)
		health.current = 0
```

### e. `combats/entity_lifecycle_handler.gd`

1. Tambahkan signal di bawah `signal player_died`:

```gdscript
## Emitted just before a destroyed trash is removed (its components are still readable).
signal trash_destroyed(entity_id : int)
```

2. Di `_on_entity_died`, tepat setelah blok `if entity_id == _player_id: ... return`, tambahkan:

```gdscript
	if _world.has_component(entity_id, CurrentFollowerComponent):
		trash_destroyed.emit(entity_id)
```

### f. `systems/grid attack/grid_attack_system.gd`

Supaya jukung yang terkena Jaring Ikan berhenti menyerang, tambahkan di awal loop `process`
(tepat setelah `for id in world.query(...)`). Langkah 3.5 mengganti file ini seluruhnya.

```gdscript
		if world.has_component(id, StunComponent):
			continue
```

### g. `scenes/game_scene/stage/combat_stage.gd`

1. Ganti daftar `systems = [...]` di `_ready()`:

```gdscript
	systems = [
		SlowSystem.new(),
		StunSystem.new(),
		EnrageSystem.new(),
		HyacinthSystem.new(),
		CurrentMotionSystem.new(_grid),
		GridAttackSystem.new(_grid, projectile_spawner),
		ProjectileSystem.new(),
		ContactSystem.new(_grid),
		MotionSystem.new(),
		HealthSystem.new(),
		RenderSyncSystem.new(),
	]
```

2. Di `_build_controllers()`, setelah `_lifecycle.player_died.connect(_on_player_died)`:

```gdscript
	_lifecycle.trash_destroyed.connect(_on_trash_destroyed)
```

3. Tambahkan fungsi (bagian `## Entity lifecycle`):

```gdscript
func _on_trash_destroyed(entity_id : int) -> void:
	TrashTraitOps.on_destroyed(world, _grid, entity_id, _energy)
```

**Cek (F6):** buat stage tes `levels/combat/stages/test_traits.tres` dengan satu gelombang, arus baris 3,
berisi Kardus, Jaring Ikan Bekas, Aki Mobil, LimnoGuard Rusak, Eceng Gondok, Botol Plastik (buat
`TrashDefinition`-nya dengan trait masing-masing), dan satu batu di jalurnya. Pasang sebagai **Test Stage**.
- Sampah yang dibelokkan batu keluar dari arus bergerak setengah kecepatan.
- Jaring Ikan menabrak jukung: jukung berhenti menembak ±2 detik.
- Aki Mobil menabrak atau dihancurkan: jukung dalam radius 1 tile kehilangan 2 HP.
- LimnoGuard di bawah setengah HP bergerak jauh lebih cepat.
- Eceng Gondok menyentuh sampah lain: menghilang, sampah itu mendapat lingkaran hijau (perisai). Jukung
  harus menghancurkan perisai dulu; Eceng Gondok sendirian tidak ditembak dan tenggelam tanpa damage.
- Kardus kadang menambah 1 Energi saat dihancurkan.

**Commit**
```bash
git add "systems/current motion" "systems/trash traits" systems/contact combats/entity_lifecycle_handler.gd "systems/grid attack" scenes/game_scene/stage levels/combat/stages entities/trash/definitions
git commit -m "feat(combat): half speed outside arus and trash special traits" -m "Fase 3.4"
```

---

## Langkah 3.5 — Target Single / AoE 1×1 dan serangan lob

### a. `common/components/grid attack/grid_attack_component.gd` (ganti seluruh isi)

```gdscript
class_name GridAttackComponent extends RefCounted

var offsets: Array[Vector2i] ## cells the jukung can hit, relative to its own cell
var damage: int
var cooldown: float
var timer: float
var aoe: bool ## AoE (1x1): damages every trash on the target tile
var lob: bool ## Arcs over trash to the target tile

func _init(offsets: Array[Vector2i] = [], damage: int = 1, cooldown: float = 1.0, aoe: bool = false, lob: bool = false, timer: float = 0.0) -> void:
	self.offsets = offsets
	self.damage = damage
	self.cooldown = cooldown
	self.aoe = aoe
	self.lob = lob
	self.timer = timer
```

### b. `common/components/projectile/projectile_component.gd` (ganti seluruh isi)

```gdscript
class_name ProjectileComponent extends RefCounted

var damage: int
var velocity: Vector2 ## world px per second (straight shots)
var max_distance: float
var travelled: float
var aoe: bool
var lob: bool
var start: Vector2
var target: Vector2
var flight_seconds: float ## lob only
var elapsed: float

func _init(damage: int = 1, velocity: Vector2 = Vector2.ZERO, max_distance: float = 0.0, aoe: bool = false, lob: bool = false, start: Vector2 = Vector2.ZERO, target: Vector2 = Vector2.ZERO, flight_seconds: float = 0.0) -> void:
	self.damage = damage
	self.velocity = velocity
	self.max_distance = max_distance
	self.aoe = aoe
	self.lob = lob
	self.start = start
	self.target = target
	self.flight_seconds = flight_seconds
	self.travelled = 0.0
	self.elapsed = 0.0
```

### c. `combats/projectile_spawner.gd` — ganti `spawn`:

```gdscript
func spawn(world : ECSWorld, from : Vector2, target : Vector2, damage : int, max_distance : float, aoe : bool = false, lob : bool = false) -> void:
	var direction := (target - from).normalized()
	if direction == Vector2.ZERO:
		direction = Vector2.RIGHT
	var flight_seconds := from.distance_to(target) / _speed if lob else 0.0
	var projectile := ProjectileEntity.new()
	_parent.add_child(projectile)
	projectile.setup(world, from, ProjectileComponent.new(damage, direction * _speed, max_distance, aoe, lob, from, target, flight_seconds))
```

### d. `entities/projectiles/projectile_entity.gd` (ganti seluruh isi)

```gdscript
class_name ProjectileEntity
extends ECSEntity
## A shot fired by a jukung. Movement and hits are handled by ProjectileSystem;
## this node only draws it (with an arc for lobbed shots).

const TEXTURE := preload("res://assets/sprites/projectile_dart.png")
## The dart art points up; this turns it to point along +x. Set to 0.0 for art that points right.
const SPRITE_ROTATION := PI * 0.5
const LOB_HEIGHT := 18.0

var _sprite : Sprite2D

func setup(ecs_world : ECSWorld, from : Vector2, projectile : ProjectileComponent) -> void:
	position = from
	rotation = projectile.velocity.angle()
	_sprite = Sprite2D.new()
	_sprite.texture = TEXTURE
	_sprite.rotation = SPRITE_ROTATION
	add_child(_sprite)
	_register(ecs_world)
	world.add_component(entity_id, projectile)

func _process(_delta : float) -> void:
	if entity_id == -1 or world == null or _sprite == null:
		return
	var projectile : ProjectileComponent = world.get_component(entity_id, ProjectileComponent)
	if projectile and projectile.lob:
		var t := clampf(projectile.elapsed / maxf(projectile.flight_seconds, 0.01), 0.0, 1.0)
		_sprite.position = Vector2(0, -sin(t * PI) * LOB_HEIGHT).rotated(-rotation)
```

### e. `systems/projectile/projectile_system.gd` (ganti seluruh isi)

```gdscript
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
```

### f. `systems/grid attack/grid_attack_system.gd` (ganti seluruh isi)

```gdscript
class_name GridAttackSystem
extends ECSSystem
## Jukung fire at the nearest targetable trash standing in one of their pattern cells.
## Stunned jukung (Jaring Ikan) do not fire. AoE and lobbed shots aim at the tile centre.

var _grid : RiverGrid
var _projectiles : ProjectileSpawner

func _init(grid : RiverGrid, projectiles : ProjectileSpawner) -> void:
	_grid = grid
	_projectiles = projectiles

func process(world : ECSWorld, delta : float) -> void:
	var trash_ids := TrashDamage.targetable_trash(world)
	for id in world.query([GridAttackComponent, GridPositionComponent, TransformComponent]):
		if world.has_component(id, StunComponent):
			continue
		var attack : GridAttackComponent = world.get_component(id, GridAttackComponent)
		attack.timer = maxf(0.0, attack.timer - delta)
		if attack.timer > 0.0 or attack.offsets.is_empty() or attack.damage <= 0:
			continue
		var grid_pos : GridPositionComponent = world.get_component(id, GridPositionComponent)
		var xform : TransformComponent = world.get_component(id, TransformComponent)
		var target_id := _find_target(world, trash_ids, grid_pos.cell, xform.position, attack.offsets)
		if target_id == -1:
			continue
		var target_pos : Vector2 = (world.get_component(target_id, TransformComponent) as TransformComponent).position
		if attack.aoe or attack.lob:
			target_pos = _grid.cell_to_world(_grid.world_to_cell(target_pos))
		_projectiles.spawn(world, xform.position, target_pos, attack.damage, _max_distance(attack.offsets), attack.aoe, attack.lob)
		attack.timer = attack.cooldown

func _find_target(world : ECSWorld, trash_ids : Array, boat_cell : Vector2i, boat_pos : Vector2, offsets : Array[Vector2i]) -> int:
	var best_id := -1
	var best_distance := INF
	for trash_id in trash_ids:
		var xform : TransformComponent = world.get_component(trash_id, TransformComponent)
		if xform == null:
			continue
		var cell := _grid.world_to_cell(xform.position)
		if not _grid.is_in_bounds(cell) or not offsets.has(cell - boat_cell):
			continue
		var distance := boat_pos.distance_to(xform.position)
		if distance < best_distance:
			best_distance = distance
			best_id = trash_id
	return best_id

## Distance to the farthest pattern cell plus half a cell; straight shots disappear after flying this far.
func _max_distance(offsets : Array[Vector2i]) -> float:
	var farthest := 0.0
	for offset in offsets:
		farthest = maxf(farthest, (Vector2(offset) * _grid.cell_size).length())
	return farthest + _grid.cell_size.length() * 0.5
```

### g. `entities/units/player_unit_entity.gd`

1. Tambahkan export di bawah `attack_cooldown`:

```gdscript
@export var target_mode : CardResource.TargetMode = CardResource.TargetMode.SINGLE
@export var projectile : CardResource.ProjectileKind = CardResource.ProjectileKind.STRAIGHT
```

2. Di `setup()`, ganti baris `GridAttackComponent.new(...)`:

```gdscript
	var aoe := target_mode == CardResource.TargetMode.AOE_TILE
	var lob := projectile == CardResource.ProjectileKind.LOB
	world.add_component(entity_id, GridAttackComponent.new(AttackPattern.parse(attack_pattern), attack_damage, attack_cooldown, aoe, lob))
```

### h. `combats/unit_placement_service.gd`

Di `place_unit`, setelah `unit.attack_cooldown = card.unit_attack_cooldown`:

```gdscript
	unit.target_mode = card.unit_target_mode
	unit.projectile = card.unit_projectile
```

### i. `combat_stage.gd`

Di daftar `systems`, ganti `ProjectileSystem.new()` dengan `ProjectileSystem.new(_grid)`.

**Cek (F6):**
- Sudur Sumpit (Single): satu sampah terkena per tembakan.
- Ubah satu jukung ke Target Mode `AoE Tile`: saat dua sampah berada di tile yang sama, keduanya terkena.
- Ubah ke Projectile `Lob`: proyektil melengkung, melewati sampah di depan, dan mendarat di tile target.
- Jukung yang terkena Jaring Ikan tidak menembak selama stun.

**Commit**
```bash
git add "common/components/grid attack" common/components/projectile combats/projectile_spawner.gd entities/projectiles systems/projectile "systems/grid attack" entities/units combats/unit_placement_service.gd scenes/game_scene/stage/combat_stage.gd
git commit -m "feat(combat): single and aoe tile targets with straight and lobbed shots" -m "Fase 3.5"
```

---

## Selesai Fase 3

- Slot jukung yang karam sudah terkunci sampai pertarungan selesai (`SlotEconomy.lose`); Pasta Termal
  ditambahkan di Fase 5.
- `git log --oneline --grep "Fase 3"` menampilkan 5 commit.
