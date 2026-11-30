# River Grid Combat — Design

Date: 2026-11-30
Status: draft, awaiting approval

## Intent

Replace free-form combat movement with a 4-row × 9-column river grid. Each cell is a
current. Trash (formerly "enemies") rides the current toward the rumah lanting; stones
bend the current; boats (jukung) block trash. This makes trash paths readable and
plannable, so boat and stone placement becomes the core puzzle, in the spirit of
Plants vs Zombies lanes.

## Goals

- Trash moves cell to cell on a 4×9 grid, following each cell's current.
- Default current flows right → left.
- A stone turns the current up or down, depending on the stone's position.
- Trash that touches a boat damages the boat and is destroyed.
- Trash that reaches the base damages the lanting by the trash's current HP and is destroyed.
- Each trash type has max HP and a speed multiplier.
- Everything follows the existing ECS pattern (data-only components, stateless systems,
  ECSEntity nodes registering components in `setup()`, helpers in `combats/`).

## Non-goals

- Final art for the grid, currents, or stones (debug drawing is enough).
- Player-placed stones (possible later via item cards).
- Rebalancing card numbers beyond rescaling distances to the new world size.

## Anti-goals

- Trash chasing or attacking boats on its own (it only damages on contact).
- Gameplay logic inside entity nodes or `_process`; logic lives in systems.

## Constraints

- Gameplay layer is 320×144 (WorldViewport with `stretch_shrink = 5`). This migration
  is a prerequisite and is the first step of the plan.
- Text stays in the HUD CanvasLayer, outside WorldViewport.
- Godot 4.7, GDScript, existing `ECSWorld` / `ECSSystem` / `ECSEntity`.

## Approaches considered

- **A. Flow-field grid (chosen).** A grid service stores each cell's flow direction,
  recomputed only when stones change. Trash reads its cell's direction. One source of
  truth for movement, debug drawing and future path previews.
- **B. Per-trash look-ahead.** Each trash checks the cell ahead and turns at stones. Fewer
  files, but direction lives only inside trash, so drawing currents or previews duplicates
  the logic. Rejected for that reason.

## Rules (decided)

- Grid: 4 rows × 9 columns. Row 0 is the top. Column 0 is the leftmost river column.
- The base (rumah lanting) has its own column, **column -1**, spanning all 4 rows.
  Trash that moves from column 0 into column -1 hits the base.
- Default flow of every cell: LEFT.
- Stones come from the level layout (combat config), not from the player.
- Stone deflection: the cell directly right of a stone flows UP if the stone is in rows
  2–3, DOWN if it is in rows 0–1. Stone cells themselves are blocked.
- Boats occupy one cell each and block trash. When trash enters a boat's cell, the boat
  takes damage and the trash is destroyed.
- When trash moves into column -1 (the base), lanting HP −= trash current HP, trash destroyed.
- Trash stats: `max_health`, `speed_mult`. Base current speed is **0.5 tiles per second**;
  trash moves at `0.5 × speed_mult × active slow multiplier` tiles per second.
- Slow is **temporary**: a slow card applies `item_slow_multiplier` for `item_slow_duration`
  seconds (both already exist on `CardResource`; the duration is currently unused), then
  the trash returns to normal speed.

## Calls made by Claude (please check)

1. **Contact damage = trash's current HP**, for both boats and the base. Consistent with
   the base rule; rewards chipping trash before contact.
2. **Scrap:** trash destroyed by boat contact or by boat attacks gives scrap; trash that
   reaches the base gives none.
3. **Boats keep shooting** with the existing ConeSensor/Combat systems (ranges rescaled).
   Trash loses its ConeSensor and Combat components: it never attacks.
4. **Several trash may share a cell**; no queueing.
5. **Deflection blocked:** if the deflected cell is a stone or out of bounds, use the opposite vertical direction; if both are blocked, keep LEFT (trash
   then hits the stone cell and stops there until the layout changes — level designers
   should avoid this).
6. **Spawning:** trash appears just right of column 8 in a random row whose column-8 cell
   is not a stone, then enters column 8.
7. **Direction is decided at cell centers:** trash travels center to center and reads the
   current of the cell it has just reached. **Contact** (boat or base) happens when trash
   reaches the edge of its cell (progress 0.5 toward the blocked cell), so it visibly bumps.
   Stones are only placed at stage start, so the flow is rebuilt once per combat.
8. **Slow stacking:** a new slow on already-slowed trash keeps the stronger (lower)
   multiplier and refreshes the duration to the longer of the two remaining times.
9. **Grid geometry defaults:** cell 24×24 px, origin (96, 40) in world space → grid covers
   x 96–312, y 40–136, matching the mockup. Exported so they can be tuned.
10. **Boat placement** snaps to the cell under the drop point; invalid on stones, occupied
    cells, or outside the grid. Move/retract keep working as now, snapping to cells.

## Architecture

### Components (`common/components/`)
- `GridPositionComponent` — `cell : Vector2i`, `next_cell : Vector2i`, `progress : float` (0–1 between cells).
- `CurrentFollowerComponent` — `speed_mult : float`.
- `SlowComponent` — `multiplier : float`, `remaining : float`; removed when it expires.
- `ContactComponent` — added to trash by `CurrentMotionSystem` when it touches a boat or
  the base: `target_id : int`, `is_base : bool`. Stone/boat occupancy lives in `RiverGrid`
  (no obstacle component needed).

### Service (`combats/river_grid.gd`, RefCounted)
- Holds `rows`, `cols`, `cell_size`, `origin`, `base_speed` (= 0.5 tiles/s).
- `cell_to_world(cell) -> Vector2`, `world_to_cell(pos) -> Vector2i`, `is_in_bounds(cell)`.
- Occupancy: `stone_cells`, `boat_cells` (cell → entity_id).
- `flow : Array` of directions; `rebuild_flow()` applies the stone rule; called when stones change.

### Systems (`systems/`), order in `combat_stage.gd`
1. `CurrentMotionSystem` — for `[GridPositionComponent, CurrentFollowerComponent, TransformComponent]`:
   advance `progress`; on arrival set `cell = next_cell`, pick `next_cell` from flow; update
   `TransformComponent.position` by lerping cell centers; emit contact when `next_cell` holds
   a boat or is left of column 0.
1b. `SlowSystem` — ticks `SlowComponent.remaining`, removes it at 0. Runs before
   `CurrentMotionSystem`, which multiplies speed by the active slow if present.
2. `ContactSystem` — resolves boat and base contacts: damage target by trash HP, set trash
   HP to 0 (base contact marks "no scrap").
3. existing `ConeSensorSystem`, `CombatSystem`, `HealthSystem`, `RenderSyncSystem`.
   `MotionSystem` stays for boats only.

### Entities
- `EnemyEntity` → trash: registers Health, Faction(ENEMY), GridPosition, CurrentFollower,
  ScrapReward. No Motion/ConeSensor/Combat.
- New `StoneEntity` (`entities/stones/`): GridPosition, placeholder sprite; registered in `RiverGrid` as a stone.
- `PlayerUnitEntity`: gains GridPosition on placement; registered in `RiverGrid` as a boat.

### Changes to existing code
- `ECSWorld`: add `remove_component(entity_id, type)` (needed to expire `SlowComponent`;
  the framework has no way to remove a single component today).
- `WaveSpawner`: spawns into a grid row via `RiverGrid` instead of SpawnPoints.
- `UnitPlacementService` / `UnitSelectionController` / `DropZoneValidator`: snap to cells,
  keep `RiverGrid.boat_cells` in sync.
- `EntityLifecycleHandler`: skip scrap for base-contact deaths; free boat cells on death/retract.
- `ItemCardEffect`: radii rescaled to the 320×144 world; crowd control adds/refreshes a
  `SlowComponent` instead of permanently changing speed.
- `CombatStage`: exported `stone_cells : Array[Vector2i]`, builds `RiverGrid`, spawns stones.
- Debug draw node: grid lines and a flow arrow per cell.

## Left to the builder
- Rescaled sensor/attack ranges.
- Placeholder visuals for stones and the debug overlay.
