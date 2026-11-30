# River Grid Combat Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace free-form combat movement with a 4×9 river grid where trash rides cell currents, stones bend currents, boats block trash, and the base sits in column -1.

**Architecture:** A `RiverGrid` service (RefCounted, `combats/`) owns geometry, stone/boat occupancy and the per-cell flow field. New data-only components (`GridPositionComponent`, `CurrentFollowerComponent`, `SlowComponent`, `ContactComponent`) and stateless systems (`SlowSystem`, `CurrentMotionSystem`, `ContactSystem`) drive trash. Existing services (spawner, placement, selection, drop zone, item effects) are switched to grid cells.

**Tech Stack:** Godot 4.7, GDScript, project ECS (`ecs/`).

**Spec:** `docs/superpowers/specs/2026-11-30-river-grid-design.md`

## Global Constraints

- Gameplay layer 320×144: `WorldViewportContainer.stretch = true`, `stretch_shrink = 5`; no `size_2d_override`.
- Text only in the HUD `CanvasLayer`, never inside `WorldViewport`.
- Grid: `rows = 4`, `cols = 9`, `cell_size = 24.0`, `origin = Vector2(96, 40)`; row 0 = top; column -1 = base.
- Base current speed `0.5` tiles/s; trash speed = `0.5 × speed_mult × slow multiplier (if any)`.
- Default flow LEFT `Vector2i(-1, 0)`. Cell right of a stone: DOWN `Vector2i(0, 1)` if stone row ≤ 1, UP `Vector2i(0, -1)` if row ≥ 2; if the deflected cell is a stone or out of bounds use the other vertical; if both blocked, LEFT.
- Contact (boat or base) when `progress >= 0.5` toward the blocked cell; damage = trash `HealthComponent.current`; trash HP set to 0. Base contact removes `ScrapRewardComponent` first (no scrap).
- Slow: `item_slow_multiplier` for `item_slow_duration` s; re-slow keeps `min(multiplier)` and `max(remaining)`.
- ECS style: components `class_name X extends RefCounted` with typed fields and `_init` defaults; systems `extends ECSSystem` overriding `process(world, delta)`; no gameplay logic in entity nodes.
- Old world was 200×90; any pixel distance carried over from it (sensor radius, attack range, item radius) is multiplied by `1.6`.

## Review Focus

1. **Every column-8 cell is a stone** → `spawn_rows()` must fall back to all rows so waves still spawn and clear. (Task 2)
2. **Boat destroyed while a second trash is mid-contact with it** → that trash must resume flowing, not freeze or crash. (Task 5)
3. **Trash killed by a boat's attack in the same frame it contacts** → no contact damage, scrap still awarded. (Task 5)
4. **Base HP lower than trash HP** → lanting HP clamps at 0 and `player_died` fires once. (Task 5)
5. **Tapping/dropping a boat back on its own cell** → valid move, not "occupied". (Task 2, Task 7)

## Running tests

No test framework exists; Task 1 adds a tiny runner. Run from the project root:

`godot --headless --path . -s tests/test_runner.gd`

Expected on success: last line `ALL PASSED (<n> tests)`, exit code 0. Failures print `FAIL <file>::<test>: <message>` and exit code 1.

---

### Task 1: Test runner and `ECSWorld.remove_component`

**Files:**
- Create: `tests/test_runner.gd`, `tests/test_case.gd`, `tests/unit/test_ecs_world.gd`
- Modify: `ecs/ecs_world.gd`
- Note: do not add a `.gdignore` to `tests/`; the scripts must be importable.

**Interfaces:**
- Produces: `TestCase` base class with `assert_eq(actual, expected, msg := "")`, `assert_true(cond, msg := "")`, `assert_almost(actual: float, expected: float, eps := 0.001, msg := "")`; failures recorded in `failures : Array[String]`.
- Produces: `ECSWorld.remove_component(entity_id : int, type : Script) -> void`.

- [ ] **Step 1: Write the runner and base class.**
  `tests/test_case.gd`: `class_name TestCase extends RefCounted` with the asserts above (each appends a message to `failures` on mismatch).
  `tests/test_runner.gd`: `extends SceneTree`; in `_initialize()` list `res://tests/unit/` with `DirAccess`, load every `test_*.gd`, for each method whose name starts with `test_` create a fresh instance, call it, collect `failures`; print `FAIL file::method: msg` per failure, then `ALL PASSED (n tests)` or `FAILED (k of n)`; `quit(0 or 1)`.

- [ ] **Step 2: Write failing tests** in `tests/unit/test_ecs_world.gd` (`extends TestCase`):
  - `test_remove_component_drops_only_that_type`: entity with `HealthComponent` and `FactionComponent`; remove `HealthComponent` → `has_component(id, HealthComponent) == false`, `has_component(id, FactionComponent) == true`, `query([HealthComponent]) == []`.
  - `test_remove_component_then_destroy_is_safe`: remove then `destroy_entity` → no error, `get_all_entities() == []`.
  - `test_remove_missing_component_is_noop`.

- [ ] **Step 3: Run tests** → FAIL (`remove_component` not found).

- [ ] **Step 4: Implement `remove_component(entity_id : int, type : Script) -> void`** in `ecs/ecs_world.gd`: erase from `_components[type]` and from `_entity_types[entity_id]`; no-op if absent.

- [ ] **Step 5: Run tests** → PASS.

- [ ] **Step 6: Commit** `feat(ecs): add remove_component and headless test runner`

---

### Task 2: `RiverGrid` service

**Files:**
- Create: `combats/river_grid.gd`, `tests/unit/test_river_grid.gd`

**Interfaces:**
- Produces `class_name RiverGrid extends RefCounted`:
  - constants `LEFT := Vector2i(-1, 0)`, `UP := Vector2i(0, -1)`, `DOWN := Vector2i(0, 1)`
  - fields `rows : int`, `cols : int`, `cell_size : float`, `origin : Vector2`, `base_speed : float`, `base_entity_id : int = -1`
  - `_init(rows := 4, cols := 9, cell_size := 24.0, origin := Vector2(96, 40), base_speed := 0.5)`
  - `is_in_bounds(cell : Vector2i) -> bool`
  - `cell_to_world(cell : Vector2i) -> Vector2` — cell center; valid for out-of-bounds cells (column -1, column `cols`)
  - `world_to_cell(pos : Vector2) -> Vector2i` — floor division
  - `base_position() -> Vector2` — center of column -1 spanning all rows: `Vector2(origin.x - cell_size / 2, origin.y + rows * cell_size / 2)`
  - `set_stones(cells : Array[Vector2i]) -> void` (stores, then rebuilds flow), `is_stone(cell : Vector2i) -> bool`
  - `flow_at(cell : Vector2i) -> Vector2i` — LEFT for any out-of-bounds cell
  - `place_boat(cell : Vector2i, entity_id : int) -> void`, `remove_boat(entity_id : int) -> void`, `boat_at(cell : Vector2i) -> int` (-1 if none)
  - `can_place_boat(cell : Vector2i, ignore_entity_id := -1) -> bool` — in bounds, not stone, and empty or occupied by `ignore_entity_id`
  - `spawn_rows() -> Array[int]` — rows whose column `cols - 1` is not a stone; all rows if that would be empty

- [ ] **Step 1: Write failing tests** (`tests/unit/test_river_grid.gd`):
  - `test_cell_to_world_center`: `cell_to_world(Vector2i(0, 0)) == Vector2(108, 52)`; `cell_to_world(Vector2i(8, 3)) == Vector2(300, 124)`; `cell_to_world(Vector2i(-1, 0)) == Vector2(84, 52)`.
  - `test_world_to_cell_round_trip`: for every in-bounds cell, `world_to_cell(cell_to_world(c)) == c`; `world_to_cell(Vector2(95, 50)).x == -1`.
  - `test_base_position`: `== Vector2(84, 88)`.
  - `test_default_flow_is_left`: no stones → every cell `LEFT`.
  - `test_stone_top_half_deflects_down`: stone `(4, 1)` (x=col, y=row) → `flow_at(Vector2i(5, 1)) == DOWN`, others LEFT.
  - `test_stone_bottom_half_deflects_up`: stone `(4, 2)` → `flow_at(Vector2i(5, 2)) == UP`.
  - `test_deflect_falls_back_when_blocked`: stones `(4, 0)` and `(5, 1)` → cell `(5, 0)` would go DOWN into stone `(5,1)` → `UP` is out of bounds → `LEFT`. Stones `(4, 1)`, `(5, 2)` → `(5, 1)` falls back to `UP`.
  - `test_stone_in_last_column_has_no_right_cell`: stone `(8, 0)` → no error, `flow_at(Vector2i(8,0))` irrelevant, all others LEFT.
  - `test_boat_occupancy`: `place_boat((2,1), 7)` → `boat_at((2,1)) == 7`; `can_place_boat((2,1)) == false`; `can_place_boat((2,1), 7) == true`; `remove_boat(7)` → `boat_at == -1`.
  - `test_cannot_place_on_stone_or_outside`: stone `(3,3)` → `can_place_boat((3,3)) == false`; `can_place_boat((-1,0)) == false`; `can_place_boat((9,0)) == false`.
  - `test_spawn_rows_skip_stones` : stone `(8,2)` → `[0, 1, 3]`.
  - `test_spawn_rows_fallback_when_all_blocked`: stones at `(8,0..3)` → `[0, 1, 2, 3]`.

- [ ] **Step 2: Run tests** → FAIL (class not found).
- [ ] **Step 3: Implement `RiverGrid`** per Interfaces. Flow stored as `Dictionary` `Vector2i -> Vector2i` rebuilt in `set_stones`; boats as `Dictionary` cell → id. Deflection rule exactly as in Global Constraints.
- [ ] **Step 4: Run tests** → PASS.
- [ ] **Step 5: Commit** `feat(combat): add RiverGrid flow field service`

---

### Task 3: Grid components and `SlowSystem`

**Files:**
- Create: `common/components/grid position/grid_position_component.gd`, `common/components/current follower/current_follower_component.gd`, `common/components/slow/slow_component.gd`, `common/components/contact/contact_component.gd`, `systems/slow/slow_system.gd`, `tests/unit/test_slow_system.gd`
- Modify: `combats/item_card_effect.gd`

**Interfaces:**
- `GridPositionComponent`: `cell : Vector2i`, `next_cell : Vector2i`, `progress : float`; `_init(cell := Vector2i.ZERO, next_cell := Vector2i.ZERO, progress := 0.0)`
- `CurrentFollowerComponent`: `speed_mult : float`; `_init(speed_mult := 1.0)`
- `SlowComponent`: `multiplier : float`, `remaining : float`; `_init(multiplier := 1.0, remaining := 0.0)`
- `ContactComponent`: `target_id : int`, `is_base : bool`; `_init(target_id := -1, is_base := false)`
- `SlowSystem.process(world, delta)`: decrements `remaining`; at `<= 0` calls `world.remove_component(id, SlowComponent)`.
- `SlowSystem.apply(world : ECSWorld, entity_id : int, multiplier : float, duration : float) -> void` (static): adds, or merges with `min(multiplier)` / `max(remaining)`.
- `ItemCardEffect._apply_crowd_control`: targets ENEMY entities with `[TransformComponent, FactionComponent, CurrentFollowerComponent]` within `item_radius`; calls `SlowSystem.apply(world, id, card.item_slow_multiplier, card.item_slow_duration)`. No longer touches `MotionComponent`.

- [ ] **Step 1: Write failing tests** (`tests/unit/test_slow_system.gd`):
  - `test_slow_expires`: apply `(0.5, 1.0)`; `process(world, 0.6)` → still has `SlowComponent`, `remaining ≈ 0.4`; `process(world, 0.5)` → no `SlowComponent`.
  - `test_reslow_keeps_strongest_and_longest`: apply `(0.5, 1.0)` then `(0.3, 0.4)` → `multiplier ≈ 0.3`, `remaining ≈ 1.0`; apply `(0.8, 3.0)` → `multiplier ≈ 0.3`, `remaining ≈ 3.0`.
  - `test_crowd_control_card_adds_timed_slow`: ENEMY entity at `(100, 50)` with `CurrentFollowerComponent`; `CardResource` with `item_effect_type = CROWD_CONTROL`, `item_radius = 30`, `item_slow_multiplier = 0.3`, `item_slow_duration = 3.0`; `ItemCardEffect.apply(world, card, Vector2(100, 50))` → `SlowComponent.multiplier ≈ 0.3`, `remaining ≈ 3.0`, `CurrentFollowerComponent.speed_mult ≈ 1.0` (unchanged).
- [ ] **Step 2: Run tests** → FAIL.
- [ ] **Step 3: Implement** the four components, `SlowSystem`, and the `ItemCardEffect` change.
- [ ] **Step 4: Run tests** → PASS.
- [ ] **Step 5: Commit** `feat(combat): add grid components and timed slow`

---

### Task 4: `CurrentMotionSystem`

**Files:**
- Create: `systems/current motion/current_motion_system.gd`, `tests/unit/test_current_motion_system.gd`

**Interfaces:**
- Consumes: `RiverGrid` (Task 2), components (Task 3).
- Produces: `class_name CurrentMotionSystem extends ECSSystem`; `_init(grid : RiverGrid)`; `process(world, delta)` over `[GridPositionComponent, CurrentFollowerComponent, TransformComponent]`, skipping entities that already have `ContactComponent`.

Per entity each frame:
1. `speed = grid.base_speed * speed_mult * (slow.multiplier if SlowComponent else 1.0)` tiles/s; `step = speed * delta`.
2. Loop while `step > 0`:
   - If `grid.is_stone(next_cell)`: stop (trash waits; only reachable via the both-blocked fallback).
   - Blocked target: `next_cell.x == -1` → base (`target = grid.base_entity_id`, `is_base = true`); `grid.boat_at(next_cell) != -1` → that boat. If blocked: `progress = minf(progress + step, 0.5)`; if `progress >= 0.5` add `ContactComponent(target, is_base)`; stop.
   - Else `progress += step`, `step = 0`; if `progress >= 1.0`: `step = (progress - 1.0)`, `progress = 0.0`, `cell = next_cell`, `next_cell = cell + grid.flow_at(cell)` and loop again (so a fast trash can reach contact in the same frame).
3. `TransformComponent.position = grid.cell_to_world(cell).lerp(grid.cell_to_world(next_cell), progress)`; `rotation` left at 0.

- [ ] **Step 1: Write failing tests** (grid default, `base_entity_id = 99`; helper `_spawn(world, cell, next_cell, mult := 1.0) -> int`):
  - `test_moves_half_tile_per_second`: from `cell (9,1) → next (8,1)`, `process(1.0)` → `progress ≈ 0.5`, position `≈ Vector2(312, 76)`.
  - `test_speed_mult_scales`: mult `2.0`, `process(1.0)` → arrives at `(8,1)`, `next_cell == (7,1)`, `progress ≈ 0.0`.
  - `test_slow_scales_speed`: add `SlowComponent(0.5, 5.0)`, `process(1.0)` → `progress ≈ 0.25`.
  - `test_turns_at_stone`: stones `[(4,1)]`; place at `cell (6,1) → (5,1)`, mult `2.0`, `process(1.0)` → `cell == (5,1)`, `next_cell == (5,2)`.
  - `test_boat_contact_at_half`: boat id 7 at `(7,1)`; trash `cell (8,1) → (7,1)`, `process(1.0)` (progress 0.5) → has `ContactComponent` with `target_id == 7`, `is_base == false`; `progress ≈ 0.5`; second `process(1.0)` → `progress` still `0.5`.
  - `test_base_contact`: trash `cell (0,2) → (-1,2)`, `process(1.0)` → `ContactComponent.target_id == 99`, `is_base == true`.
- [ ] **Step 2: Run tests** → FAIL.
- [ ] **Step 3: Implement `CurrentMotionSystem`.**
- [ ] **Step 4: Run tests** → PASS.
- [ ] **Step 5: Commit** `feat(combat): move trash along river currents`

---

### Task 5: `ContactSystem`

**Files:**
- Create: `systems/contact/contact_system.gd`, `tests/unit/test_contact_system.gd`

**Interfaces:**
- Produces: `class_name ContactSystem extends ECSSystem`; `process(world, delta)` over `[ContactComponent, HealthComponent]`.
  - Trash `current <= 0` (already killed): remove `ContactComponent`, nothing else.
  - Target missing `HealthComponent` (destroyed): remove `ContactComponent` (trash resumes next frame).
  - Else: if `is_base`, `world.remove_component(trash, ScrapRewardComponent)`; `target.current = maxi(0, target.current - trash.current)`; emit `world.entity_damaged(target_id, damage)`; `trash.current = 0`.

- [ ] **Step 1: Write failing tests:**
  - `test_boat_takes_trash_current_hp`: boat HP 30/30, trash HP 12/20 + `ContactComponent(boat)` → boat `18`, trash `0`, trash still has `ScrapRewardComponent`.
  - `test_base_contact_removes_scrap`: base HP 100, trash HP 20 + `ScrapRewardComponent(10)` + `ContactComponent(base, true)` → base `80`, trash `0`, no `ScrapRewardComponent`.
  - `test_base_hp_clamps_at_zero`: base HP 5, trash 20 → base `0`.
  - `test_missing_target_releases_trash`: `ContactComponent(target_id = 555)` (no such entity) → trash HP unchanged, `ContactComponent` removed.
  - `test_dead_trash_deals_no_damage`: trash HP 0 → boat HP unchanged, scrap reward kept.
- [ ] **Step 2: Run tests** → FAIL.
- [ ] **Step 3: Implement `ContactSystem`.**
- [ ] **Step 4: Run tests** → PASS.
- [ ] **Step 5: Commit** `feat(combat): resolve trash contact with boats and base`

---

### Task 6: 320×144 world, trash and stone entities, grid spawner

**Files:**
- Modify: `scenes/game_scene/stage/combat_stage.tscn`, `scenes/game_scene/stage/combat_stage.gd`, `assets/shaders/water_background.gdshader`, `entities/enemies/enemy_entity.gd`, `entities/enemies/enemy_entity.tscn`, `combats/wave_spawner.gd`, `combats/drop_zone_validator.gd`
- Create: `entities/stones/stone_entity.gd`, `entities/stones/stone_entity.tscn`, `scenes/game_scene/stage/river_grid_debug_view.gd`

**Interfaces:**
- Consumes: Tasks 2–5.
- `EnemyEntity`: exports `max_health := 20`, `speed_mult := 1.0`, `scrap_reward := 10`, `texture`; `setup(ecs_world : ECSWorld, grid : RiverGrid, row : int) -> void` sets `position = grid.cell_to_world(Vector2i(grid.cols, row))` and registers `HealthComponent`, `FactionComponent(ENEMY)`, `GridPositionComponent(Vector2i(grid.cols, row), Vector2i(grid.cols - 1, row))`, `CurrentFollowerComponent(speed_mult)`, `ScrapRewardComponent`. Remove motion/sensor/combat exports and the debug cone; health bar `HEALTH_BAR_WIDTH = 12.0`, `HEALTH_BAR_Y_OFFSET = -10.0`.
- `StoneEntity extends ECSEntity`: `setup(ecs_world : ECSWorld, grid : RiverGrid, cell : Vector2i)` — position at cell center, registers `GridPositionComponent(cell, cell)`; placeholder `Sprite2D`/`Polygon2D` 20×20 dark grey.
- `WaveSpawner._init(world, parent, enemy_scene, grid : RiverGrid, spawn_timer, spawn_interval, enemies_per_wave, total_waves_)` — `spawn_points` and `target_node` params removed; `_spawn_enemy` picks `grid.spawn_rows().pick_random()`.
- `DropZoneValidator._init(grid : RiverGrid)`; `is_within_battlefield(pos) -> bool` = `grid.is_in_bounds(grid.world_to_cell(pos))`.
- `RiverGridDebugView extends Node2D`: `var grid : RiverGrid`; `_draw()` checkerboard fills (alpha 0.15) and a 6-px line + head per cell in `flow_at` direction.
- `CombatStage`: export `stone_cells : Array[Vector2i] = [Vector2i(7, 0)]`; builds `_grid := RiverGrid.new()`, sets `_grid.base_entity_id = _player_id`, `set_stones(stone_cells)`, spawns a `StoneEntity` per cell under `World`; `player.position = _grid.base_position()`. Systems order: `SlowSystem, CurrentMotionSystem.new(_grid), ContactSystem, MotionSystem, ConeSensorSystem, CombatSystem, HealthSystem, RenderSyncSystem`. Remove `spawn_points`, `hand_area_height`, `player_bottom_margin` usage.

- [ ] **Step 1: Scene migration in the editor (manual).** `WorldViewportContainer`: `stretch_shrink = 5`. `WorldViewport`: `size_2d_override = (0,0)`, `size_2d_override_stretch = false`. Move `BackgroundColor` to be `WorldViewport`'s first child (before `World`): anchors Full Rect, offsets 0, rotation 0, mouse filter Ignore. Delete `SpawnPoints`. Add `RiverGridDebugView` as `World`'s first child with `unique_name_in_owner`.
- [ ] **Step 2: Shader.** In `water_background.gdshader` `fragment()`, replace `vec2 uv = UV;` with `vec2 uv = vec2(UV.y, 1.0 - UV.x);`.
- [ ] **Step 3: Coordinate conversion.** In `combat_stage.gd`, `_screen_to_world` / `_world_to_screen` use `Vector2(world_viewport.size)` instead of `size_2d_override`.
- [ ] **Step 4: Implement** entity, stone, spawner, drop zone, debug view and `CombatStage` wiring per Interfaces.
- [ ] **Step 5: Run unit tests** → still `ALL PASSED`.
- [ ] **Step 6: Manual check (F6 on `combat_stage.tscn`, window 1600×720).** Expected: grid of 4×9 cells at right side; stone at column 7 row 0; arrow right of it points down; HUD text crisp; pressing Start Combat spawns trash at the right edge that moves ~1 cell per 2 s and bends below the stone; trash reaching the house lowers HP by its remaining HP and gives no scrap.
- [ ] **Step 7: Commit** `feat(combat): run trash on 320x144 river grid`

---

### Task 7: Boats snap to cells

**Files:**
- Modify: `combats/unit_placement_service.gd`, `combats/unit_selection_controller.gd`, `scenes/game_scene/stage/combat_stage.gd`, `cards/units/*.tres`, `entities/units/player_unit_entity.gd`, `cards/card_resource.gd`, `cards/items/*.tres`
- Test: `tests/unit/test_unit_placement_service.gd`

**Interfaces:**
- `UnitPlacementService._init(world, parent, grid : RiverGrid)`.
- `place_unit(card, drop_position) -> int`: `cell = grid.world_to_cell(drop_position)`; return -1 if `not grid.can_place_boat(cell)`; spawn at `grid.cell_to_world(cell)`; add `GridPositionComponent(cell, cell)`; `grid.place_boat(cell, id)`.
- `can_move_to(entity_id : int, position : Vector2) -> bool` = `grid.can_place_boat(grid.world_to_cell(position), entity_id)`.
- `move_unit(entity_id : int, position : Vector2) -> bool`: if movable, update grid (`remove_boat` + `place_boat`) and `GridPositionComponent.cell/next_cell`, call node `move_to(cell center)`; else call node `move_to` its current cell center and return false.
- `find_unit_at(position) -> int` = `grid.boat_at(grid.world_to_cell(position))`.
- `release_unit(entity_id)` also calls `grid.remove_boat(entity_id)`.
- `UnitSelectionController`: drag preview validity uses `_unit_placement.can_move_to(id, position)`; `_finalize_move_or_retract` calls `_unit_placement.move_unit` when the drop is inside the grid, otherwise emits `unit_retracted`.
- Rescale ×1.6: `CardResource` defaults `unit_sensor_radius 352.0`, `unit_attack_range 320.0`, `item_radius 192.0`; same factor on overrides in `cards/units/*.tres` and `cards/items/*.tres` (e.g. Jukung Sumpit `unit_attack_range 100 → 160`). `PlayerUnitEntity` defaults likewise; `HEALTH_BAR_Y_OFFSET = -12.0`, selection circle radius `10.0`.

- [ ] **Step 1: Write failing tests** (instantiate `res://entities/units/player_unit_entity.tscn` via a `CardResource` with `unit_scene` set; parent is a plain `Node2D` added to the runner's `root`):
  - `test_place_snaps_to_cell_center`: drop at `(110, 60)` → node position `== Vector2(108, 52)`, `grid.boat_at((0,0)) == id`.
  - `test_place_rejected_on_occupied_and_stone`: second drop in `(0,0)` → `-1`; stone `(2,2)` drop at its center → `-1`.
  - `test_move_to_own_cell_is_valid`: `can_move_to(id, Vector2(108, 52)) == true`.
  - `test_move_updates_grid`: `move_unit(id, cell_to_world((3,1)))` → `true`, `boat_at((0,0)) == -1`, `boat_at((3,1)) == id`.
  - `test_release_frees_cell`: `release_unit(id)` → `boat_at((3,1)) == -1`.
- [ ] **Step 2: Run tests** → FAIL.
- [ ] **Step 3: Implement** the service, selection controller and rescaling changes; pass `_grid` from `CombatStage`.
- [ ] **Step 4: Run tests** → PASS.
- [ ] **Step 5: Manual check.** Drag a boat card onto the grid → snaps to the cell; dropping on the stone or another boat cancels; drag a placed boat to another cell → it moves there; drag it off the grid → retracted, slot freed. In combat, trash hitting a boat damages it by the trash's HP, the trash vanishes and scrap increases; a destroyed boat frees its cell and later trash flows through.
- [ ] **Step 6: Commit** `feat(combat): snap boats to river grid cells`
