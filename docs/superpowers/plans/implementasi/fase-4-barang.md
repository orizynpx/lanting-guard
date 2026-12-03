# Fase 4 — Barang

**Tujuan:** kartu Barang dimainkan ke satu target sesuai sheet (1 Tile, 1 Sampah, 1 Jukung, Pemain) dan
10 efeknya bekerja. Sistem radius lama (`ItemCardEffect`, `item_damage`, `item_radius`, …) dihapus.

**Branch:** `feature/fase-4-barang`
**Butuh:** Fase 3 selesai.

| Barang | Target | Efek |
|---|---|---|
| Bola Lumpur | Tile | Tile lumpur 8 dtk; sampah yang lewat: speed mult −0,6 selama 5 dtk |
| Lunta | Sampah | Stun 4 dtk |
| Ububan | Sampah | Dorong mundur 2 tile (ke kanan) |
| Kait Tarik Tambang | Sampah | Tarik 1 tile mendekat (ke kiri) |
| Palu | Jukung | Heal 2 HP |
| Senter | Sampah | Tandai 8 dtk; hancur saat bertanda → +3 Energi |
| Dapra | Jukung | +2 HP selama 6 dtk; sekali selamat dari fatal damage dengan 1 HP |
| Dayung | Jukung → Tile | Pindahkan jukung 1 tile ke kiri/atas/kanan/bawah yang kosong |
| Rakit Bambu | Tile | Rakit 7 HP tanpa damage; hilang saat fase persiapan |
| Jamu/Obat Kuat | Pemain | +2 Energi; regenerasi Energi setengah selama 10 dtk |

Urutan sistem setelah fase ini (tambahan ditandai `+`):

```
SlowSystem → StunSystem → +MarkSystem → +MudTileSystem → EnrageSystem → HyacinthSystem
→ CurrentMotionSystem → GridAttackSystem → ProjectileSystem → ContactSystem → +JukungShieldSystem
→ MotionSystem → HealthSystem → RenderSyncSystem
```

---

## Langkah 4.1 — Konteks, komponen, dan sistem pendukung

### a. `cards/effects/item_context.gd`

```gdscript
class_name ItemContext
extends RefCounted
## Everything an item effect needs: the combat world and the chosen target.

var world : ECSWorld
var grid : RiverGrid
var energy : EnergyEconomy
var units : UnitPlacementService
## World node, parent of spawned visuals (mud tiles, rafts).
var parent : Node
## Where the card was dropped (world space) and that cell.
var position : Vector2
var cell : Vector2i
## The chosen trash or jukung (-1 for tile and player targets).
var target_id : int = -1
```

### b. `cards/effects/item_effect.gd` — tambahkan di bawah `describe()`:

```gdscript
## Does the effect. Returns false if the target is not valid (the card goes back to the hand and no
## Energi is spent).
func apply(_context : ItemContext) -> bool:
	return false

## True for effects that need a second tap (Dayung: pick a jukung, then a tile).
func needs_destination() -> bool:
	return false

## Offsets around the target the player may choose from in the second tap.
func destination_offsets(_context : ItemContext) -> Array[Vector2i]:
	return []
```

### c. Komponen baru

`common/components/item effects/` — satu file per kelas, pola sama dengan komponen lain:

| File | `class_name` | Field (default) |
|---|---|---|
| `mud_tile_component.gd` | `MudTileComponent` | `cell : Vector2i`, `speed_delta : float = -0.6`, `slow_seconds : float = 5.0`, `remaining : float = 8.0` |
| `speed_delta_component.gd` | `SpeedDeltaComponent` | `delta : float = 0.0`, `remaining : float = 0.0` |
| `mark_component.gd` | `MarkComponent` | `energy_reward : int = 3`, `remaining : float = 8.0` |
| `jukung_shield_component.gd` | `JukungShieldComponent` | `bonus_hp : int = 2`, `remaining : float = 6.0`, `saved : bool = false` |

Contoh `mud_tile_component.gd`:

```gdscript
class_name MudTileComponent extends RefCounted
## Bola Lumpur: a muddy tile that slows trash passing over it.

var cell: Vector2i
var speed_delta: float
var slow_seconds: float
var remaining: float

func _init(cell: Vector2i = Vector2i.ZERO, speed_delta: float = -0.6, slow_seconds: float = 5.0, remaining: float = 8.0) -> void:
	self.cell = cell
	self.speed_delta = speed_delta
	self.slow_seconds = slow_seconds
	self.remaining = remaining
```

### d. `entities/tiles/mud_tile_entity.gd`

```gdscript
class_name MudTileEntity
extends ECSEntity
## Visual of a Bola Lumpur tile. Lifetime and effect are handled by MudTileSystem.

const COLOR := Color(0.45, 0.3, 0.15, 0.55)

var _size : Vector2

func setup(ecs_world : ECSWorld, grid : RiverGrid, tile : MudTileComponent) -> void:
	position = grid.cell_to_world(tile.cell)
	_size = grid.cell_size
	_register(ecs_world)
	world.add_component(entity_id, tile)
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(-_size * 0.5, _size), COLOR)
```

### e. Sistem

```gdscript
# systems/item effects/mud_tile_system.gd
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
		node.queue_free()
```

```gdscript
# systems/item effects/mark_system.gd
class_name MarkSystem
extends ECSSystem
## Senter: the mark disappears after its time.

func process(world : ECSWorld, delta : float) -> void:
	for id in world.query([MarkComponent]):
		var mark : MarkComponent = world.get_component(id, MarkComponent)
		mark.remaining -= delta
		if mark.remaining <= 0.0:
			world.remove_component(id, MarkComponent)
```

```gdscript
# systems/item effects/jukung_shield_system.gd
class_name JukungShieldSystem
extends ECSSystem
## Dapra: once per shield, a jukung that would be destroyed survives with 1 HP.
## When the shield ends, the bonus HP is taken back (never below 1).
## Runs after ContactSystem and before HealthSystem.

func process(world : ECSWorld, delta : float) -> void:
	for id in world.query([JukungShieldComponent, HealthComponent]):
		var shield : JukungShieldComponent = world.get_component(id, JukungShieldComponent)
		var health : HealthComponent = world.get_component(id, HealthComponent)
		if health.current <= 0 and not shield.saved:
			health.current = 1
			shield.saved = true
		shield.remaining -= delta
		if shield.remaining <= 0.0:
			health.max = maxi(1, health.max - shield.bonus_hp)
			health.current = clampi(health.current, 1, health.max) if health.current > 0 else 0
			world.remove_component(id, JukungShieldComponent)
```

### f. `combats/trash_move_ops.gd`

```gdscript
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
```

### g. `combats/energy_economy.gd` — regenerasi diperlambat (Jamu)

1. Tambahkan field:

```gdscript
var _regen_multiplier : float = 1.0
var _regen_multiplier_seconds : float = 0.0
```

2. Ganti `process`:

```gdscript
func process(delta : float) -> void:
	var step := delta
	if _regen_multiplier_seconds > 0.0:
		_regen_multiplier_seconds -= delta
		step *= _regen_multiplier
	if not _regenerating or energy >= max_energy:
		return
	_regen_accumulator += step
	while _regen_accumulator >= regen_interval_seconds and energy < max_energy:
		_regen_accumulator -= regen_interval_seconds
		energy += 1
		energy_changed.emit(energy, max_energy)
```

3. Tambahkan:

```gdscript
## Jamu: Energi regenerates at `multiplier` speed for `seconds`.
func slow_regen(multiplier : float, seconds : float) -> void:
	_regen_multiplier = multiplier
	_regen_multiplier_seconds = maxf(_regen_multiplier_seconds, seconds)
```

### h. `combats/unit_placement_service.gd` — rakit

1. Tambahkan konstanta dan field:

```gdscript
const RAFT_SCENE := preload("res://entities/units/player_unit_entity.tscn")

## Rakit Bambu: summoned jukung that cost no slot and vanish at the next preparation phase.
var summoned_ids : Array[int] = []
```

2. Tambahkan fungsi:

```gdscript
func summon_raft(cell : Vector2i, health : int, texture : Texture2D) -> int:
	if not _grid.can_place_boat(cell):
		return -1
	var raft : PlayerUnitEntity = RAFT_SCENE.instantiate()
	raft.max_health = health
	raft.attack_damage = 0
	raft.attack_pattern = "J"
	raft.texture = texture
	_parent.add_child(raft)
	raft.position = _grid.cell_to_world(cell)
	raft.setup(_world)
	_world.add_component(raft.entity_id, GridPositionComponent.new(cell, cell))
	_grid.place_boat(cell, raft.entity_id)
	summoned_ids.append(raft.entity_id)
	return raft.entity_id

## Removes every summoned raft (called when a preparation phase starts).
func clear_summons() -> void:
	for id in summoned_ids.duplicate():
		_grid.remove_boat(id)
		var node := _world.get_node(id)
		_world.destroy_entity(id)
		if node and is_instance_valid(node):
			node.queue_free()
	summoned_ids.clear()
```

3. Di awal `release_unit`, tambahkan (rakit yang hancur tidak mengunci slot):

```gdscript
	if entity_id in summoned_ids:
		summoned_ids.erase(entity_id)
		_grid.remove_boat(entity_id)
		return null
```

**Cek:** proyek terbuka tanpa error.

**Commit**
```bash
git add cards/effects "common/components/item effects" entities/tiles "systems/item effects" combats/trash_move_ops.gd* combats/energy_economy.gd combats/unit_placement_service.gd
git commit -m "feat(items): item context and supporting components and systems" -m "Fase 4.1"
```

---

## Langkah 4.2 — Isi `apply()` di setiap efek

Tambahkan fungsi berikut ke file efek masing-masing (`cards/effects/`).

**MudTileEffect** (Bola Lumpur):

```gdscript
func apply(context : ItemContext) -> bool:
	if not context.grid.is_in_bounds(context.cell) or context.grid.is_stone(context.cell):
		return false
	var tile := MudTileEntity.new()
	context.parent.add_child(tile)
	context.parent.move_child(tile, 2)
	tile.setup(context.world, context.grid, MudTileComponent.new(context.cell, speed_delta, slow_seconds, tile_seconds))
	return true
```

**StunEffect** (Lunta):

```gdscript
func apply(context : ItemContext) -> bool:
	if context.target_id == -1:
		return false
	StunSystem.apply(context.world, context.target_id, seconds)
	return true
```

**PushEffect** (Ububan) dan **PullEffect** (Kait Tarik Tambang):

```gdscript
# PushEffect
func apply(context : ItemContext) -> bool:
	if context.target_id == -1:
		return false
	return TrashMoveOps.shift(context.world, context.grid, context.target_id, tiles)
```

```gdscript
# PullEffect
func apply(context : ItemContext) -> bool:
	if context.target_id == -1:
		return false
	return TrashMoveOps.shift(context.world, context.grid, context.target_id, -tiles)
```

**HealJukungEffect** (Palu):

```gdscript
func apply(context : ItemContext) -> bool:
	var health : HealthComponent = context.world.get_component(context.target_id, HealthComponent)
	if health == null or health.current >= health.max:
		return false
	health.current = mini(health.max, health.current + amount)
	return true
```

**MarkEffect** (Senter):

```gdscript
func apply(context : ItemContext) -> bool:
	if context.target_id == -1:
		return false
	context.world.add_component(context.target_id, MarkComponent.new(energy_reward, seconds))
	return true
```

**ShieldEffect** (Dapra):

```gdscript
func apply(context : ItemContext) -> bool:
	var health : HealthComponent = context.world.get_component(context.target_id, HealthComponent)
	if health == null:
		return false
	var shield : JukungShieldComponent = context.world.get_component(context.target_id, JukungShieldComponent)
	if shield:
		shield.remaining = maxf(shield.remaining, seconds)
		return true
	health.max += bonus_hp
	health.current += bonus_hp
	context.world.add_component(context.target_id, JukungShieldComponent.new(bonus_hp, seconds))
	return true
```

**MoveJukungEffect** (Dayung) — dua langkah:

```gdscript
const DIRECTIONS : Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]

func needs_destination() -> bool:
	return true

func destination_offsets(context : ItemContext) -> Array[Vector2i]:
	var result : Array[Vector2i] = []
	var grid_pos : GridPositionComponent = context.world.get_component(context.target_id, GridPositionComponent)
	if grid_pos == null:
		return result
	for direction in DIRECTIONS:
		var offset := direction * distance
		if context.grid.can_place_boat(grid_pos.cell + offset):
			result.append(offset)
	return result

func apply(context : ItemContext) -> bool:
	var grid_pos : GridPositionComponent = context.world.get_component(context.target_id, GridPositionComponent)
	if grid_pos == null:
		return false
	if not destination_offsets(context).has(context.cell - grid_pos.cell):
		return false
	return context.units.move_unit(context.target_id, context.grid.cell_to_world(context.cell))
```

**SummonRaftEffect** (Rakit Bambu) — ganti export `raft_scene` dengan tekstur:

```gdscript
@export var health : int = 7
@export var texture : Texture2D

func apply(context : ItemContext) -> bool:
	return context.units.summon_raft(context.cell, health, texture) != -1
```

**JamuEffect** (Jamu/Obat Kuat):

```gdscript
func apply(context : ItemContext) -> bool:
	context.energy.gain(energy)
	context.energy.slow_regen(regen_multiplier, seconds)
	return true
```

**Commit**
```bash
git add cards/effects
git commit -m "feat(items): implement the ten item effects from the data sheet" -m "Fase 4.2"
```

---

## Langkah 4.3 — Memainkan Barang ke target

### a. `combats/item_targeting.gd`

```gdscript
class_name ItemTargeting
extends RefCounted
## Finds what an item card dropped at a world position targets (sheet "Barang", column Target).

## How close (world px) a drop must be to a trash to pick it.
const PICK_RADIUS := 12.0

## Returns null when the drop has no valid target for the card.
static func build(card : CardResource, world_pos : Vector2, world : ECSWorld, grid : RiverGrid, energy : EnergyEconomy, units : UnitPlacementService, parent : Node) -> ItemContext:
	var context := ItemContext.new()
	context.world = world
	context.grid = grid
	context.energy = energy
	context.units = units
	context.parent = parent
	context.position = world_pos
	context.cell = grid.world_to_cell(world_pos)
	match card.item_target:
		CardResource.ItemTarget.TILE:
			if not grid.is_in_bounds(context.cell) or grid.is_stone(context.cell):
				return null
		CardResource.ItemTarget.TRASH:
			context.target_id = find_trash(world, world_pos)
			if context.target_id == -1:
				return null
		CardResource.ItemTarget.JUKUNG:
			context.target_id = grid.boat_at(context.cell)
			if context.target_id == -1:
				return null
	return context

static func find_trash(world : ECSWorld, world_pos : Vector2) -> int:
	var best_id := -1
	var best_distance := PICK_RADIUS
	for id in world.query([CurrentFollowerComponent, TransformComponent, HealthComponent]):
		var xform : TransformComponent = world.get_component(id, TransformComponent)
		var distance := xform.position.distance_to(world_pos)
		if distance <= best_distance:
			best_distance = distance
			best_id = id
	return best_id
```

### b. `combats/card_play_controller.gd` (ganti seluruh isi)

```gdscript
class_name CardPlayController
extends RefCounted
## Plays a card dropped on the river: jukung cards place a jukung (preparation), item cards apply
## their effect to a target (during a wave). Dayung needs a second tap for the destination tile.

signal unit_placed(entity_id : int, card : CardResource)
## A two-step item is waiting for its destination; `offsets` are relative to `origin_cell`.
signal destination_requested(origin_cell : Vector2i, offsets : Array[Vector2i])
signal destination_finished

var _phase_controller : CombatPhaseController
var _unit_placement : UnitPlacementService
var _world : ECSWorld
var _hand_ui : HandUI
var _drop_zone : DropZoneValidator
var _scrap : ScrapEconomy
var _energy : EnergyEconomy
var _slots : SlotEconomy
var _grid : RiverGrid
var _parent : Node

var _pending_card : CardResource
var _pending_card_ui : CardUI
var _pending_context : ItemContext

func _init(
	phase_controller : CombatPhaseController,
	unit_placement : UnitPlacementService,
	world : ECSWorld,
	hand_ui : HandUI,
	drop_zone : DropZoneValidator,
	scrap : ScrapEconomy,
	energy : EnergyEconomy,
	slots : SlotEconomy,
	grid : RiverGrid,
	parent : Node
) -> void:
	_phase_controller = phase_controller
	_unit_placement = unit_placement
	_world = world
	_hand_ui = hand_ui
	_drop_zone = drop_zone
	_scrap = scrap
	_energy = energy
	_slots = slots
	_grid = grid
	_parent = parent

func handle_play(card : CardResource, drop_position : Vector2, card_ui : CardUI) -> void:
	if not _drop_zone.is_within_battlefield(drop_position):
		_hand_ui.cancel_play(card_ui)
		return
	if card.type == CardResource.CardType.UNIT:
		_play_unit(card, drop_position, card_ui)
	else:
		_play_item(card, drop_position, card_ui)

func has_pending() -> bool:
	return _pending_card != null

## Second tap of a two-step item (Dayung). Any tap resolves it: a valid tile plays the card,
## anything else cancels it.
func handle_pending_press(world_pos : Vector2) -> void:
	var card := _pending_card
	var card_ui := _pending_card_ui
	var context := _pending_context
	_clear_pending()
	context.position = world_pos
	context.cell = _grid.world_to_cell(world_pos)
	if _phase_controller.is_combat() and _energy.can_afford(card.energy_cost) and card.item_effect.apply(context):
		_energy.spend(card.energy_cost)
		_hand_ui.confirm_play(card_ui)

func cancel_pending() -> void:
	_clear_pending()

func _play_unit(card : CardResource, drop_position : Vector2, card_ui : CardUI) -> void:
	if not _phase_controller.is_preparation() or not _scrap.can_afford(card.scrap_cost) or not _slots.can_afford(card.unit_slot_cost):
		_hand_ui.cancel_play(card_ui)
		return
	var entity_id := _unit_placement.place_unit(card, drop_position)
	if entity_id == -1:
		_hand_ui.cancel_play(card_ui)
		return
	_scrap.spend(card.scrap_cost)
	_slots.occupy(card.unit_slot_cost)
	unit_placed.emit(entity_id, card)
	_hand_ui.confirm_play(card_ui)

func _play_item(card : CardResource, drop_position : Vector2, card_ui : CardUI) -> void:
	if not _phase_controller.is_combat() or card.item_effect == null or not _energy.can_afford(card.energy_cost):
		_hand_ui.cancel_play(card_ui)
		return
	var context := ItemTargeting.build(card, drop_position, _world, _grid, _energy, _unit_placement, _parent)
	if context == null:
		_hand_ui.cancel_play(card_ui)
		return
	if card.item_effect.needs_destination():
		var offsets := card.item_effect.destination_offsets(context)
		_hand_ui.cancel_play(card_ui)
		if offsets.is_empty():
			return
		card_ui.set_playable(false)
		_pending_card = card
		_pending_card_ui = card_ui
		_pending_context = context
		var grid_pos : GridPositionComponent = _world.get_component(context.target_id, GridPositionComponent)
		destination_requested.emit(grid_pos.cell, offsets)
		return
	if not card.item_effect.apply(context):
		_hand_ui.cancel_play(card_ui)
		return
	_energy.spend(card.energy_cost)
	_hand_ui.confirm_play(card_ui)

func _clear_pending() -> void:
	if _pending_card_ui and is_instance_valid(_pending_card_ui):
		_pending_card_ui.set_playable(true)
	_pending_card = null
	_pending_card_ui = null
	_pending_context = null
	destination_finished.emit()
```

### c. `combats/trash_trait_ops.gd` — Senter

Di `on_destroyed`, tambahkan sebelum `explode(...)`:

```gdscript
	var mark : MarkComponent = world.get_component(trash_id, MarkComponent)
	if mark:
		energy.gain(mark.energy_reward)
```

### d. `systems/current motion/current_motion_system.gd` — lumpur

Di `process`, setelah blok `if shield: mult -= shield.speed_penalty`, tambahkan:

```gdscript
		var speed_delta : SpeedDeltaComponent = world.get_component(id, SpeedDeltaComponent)
		if speed_delta:
			mult += speed_delta.delta
```

### e. `entities/enemies/enemy_entity.gd` — tanda Senter

Di akhir `_draw()`, tambahkan:

```gdscript
	if world.has_component(entity_id, MarkComponent):
		draw_circle(Vector2(0, HEALTH_BAR_Y_OFFSET - 4), 1.5, Color(1, 0.9, 0.2))
```

### f. `scenes/game_scene/stage/combat_stage.gd`

1. Daftar `systems`:

```gdscript
	systems = [
		SlowSystem.new(),
		StunSystem.new(),
		MarkSystem.new(),
		MudTileSystem.new(_grid),
		EnrageSystem.new(),
		HyacinthSystem.new(),
		CurrentMotionSystem.new(_grid),
		GridAttackSystem.new(_grid, projectile_spawner),
		ProjectileSystem.new(_grid),
		ContactSystem.new(_grid),
		JukungShieldSystem.new(),
		MotionSystem.new(),
		HealthSystem.new(),
		RenderSyncSystem.new(),
	]
```

2. Pembuatan `_card_play` di `_build_controllers()`:

```gdscript
	_card_play = CardPlayController.new(_phase_controller, _unit_placement, world, hand_ui, drop_zone, _scrap, _energy, _slots, _grid, world_node)
	_card_play.destination_requested.connect(_on_item_destination_requested)
	_card_play.destination_finished.connect(_range_preview.hide_range)
```

3. Tambahkan fungsi:

```gdscript
func _on_item_destination_requested(origin_cell : Vector2i, offsets : Array[Vector2i]) -> void:
	_range_preview.show_range(origin_cell, offsets)
```

4. Di `_unhandled_input`, di cabang **press** (mouse dan sentuhan), sebelum `_selection.handle_press(...)`:

```gdscript
			if _card_play.has_pending():
				_card_play.handle_pending_press(_screen_to_world(event.global_position))
				return
```

   (untuk `InputEventScreenTouch` pakai `event.position`).

5. Di `_apply_phase`, cabang `PREPARATION`, tambahkan:

```gdscript
		_card_play.cancel_pending()
		_unit_placement.clear_summons()
```

6. `_on_card_drag_started`/`_on_card_drag_updated`: tidak berubah. `drop_preview` diperbarui di Langkah 4.4.

**Cek (F6):** isi starter deck uji dengan semua Barang (lihat 4.5), lalu di tengah gelombang:
- Bola Lumpur di tile: kotak cokelat 8 dtk; sampah yang lewat melambat.
- Lunta di sampah: sampah berhenti 4 dtk.
- Ububan: sampah mundur 2 tile ke kanan; Kait: maju 1 tile ke kiri.
- Palu di jukung yang terluka: +2 HP. Di jukung penuh: kartu kembali, Energi tidak berkurang.
- Senter: titik kuning; sampah hancur dalam 8 dtk → +3 Energi.
- Dapra: jukung +2 HP; tabrakan mematikan → tersisa 1 HP sekali.
- Dayung: jatuhkan di jukung → empat tile kosong di sekitarnya menyala → ketuk salah satu → jukung pindah.
- Rakit Bambu: rakit muncul, menahan sampah, hilang saat persiapan berikutnya, tidak memakai slot.
- Jamu: +2 Energi, lalu Energi bertambah lebih lambat 10 dtk.

**Commit**
```bash
git add combats/item_targeting.gd* combats/card_play_controller.gd combats/trash_trait_ops.gd "systems/current motion" entities/enemies scenes/game_scene/stage/combat_stage.gd
git commit -m "feat(items): play item cards on tile, trash, jukung or player targets" -m "Fase 4.3"
```

---

## Langkah 4.4 — Kartu dan preview target

### a. `scenes/game_scene/card/card_ui.gd` — ganti isi `setup()` bagian label

```gdscript
func setup(new_card : CardResource) -> void:
	card = new_card
	if name_label:
		name_label.text = card.card_name
	if type_label:
		type_label.text = "JUKUNG" if card.type == CardResource.CardType.UNIT else "BARANG"
	if art_rect and card.texture:
		art_rect.texture = card.texture
	if stat_label:
		if card.type == CardResource.CardType.UNIT:
			stat_label.text = "HP %d  DMG %d  Slot %d" % [card.unit_max_health, card.unit_attack_damage, card.unit_slot_cost]
		else:
			var effect_text := card.item_effect.describe() if card.item_effect else ""
			stat_label.text = "%s  Energi %d" % [effect_text, card.energy_cost]
```

### b. `scenes/game_scene/card/card_drop_preview.gd` (ganti seluruh isi)

```gdscript
class_name CardDropPreview
extends Control
## While an item card is dragged, highlights what it would hit: a tile, a trash or a jukung.

const VALID := Color(0.35, 1.0, 0.45)
const INVALID := Color(1.0, 0.3, 0.3)

var world : ECSWorld
var grid : RiverGrid
var world_to_screen : Callable
var screen_to_world : Callable

var _card : CardResource
var _screen_position : Vector2

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false

func begin(card : CardResource, screen_position : Vector2) -> void:
	if card == null or card.type != CardResource.CardType.ITEM:
		return
	_card = card
	visible = true
	update_target(screen_position)

func update_target(screen_position : Vector2) -> void:
	if _card == null:
		return
	_screen_position = screen_position
	queue_redraw()

func finish() -> void:
	_card = null
	visible = false
	queue_redraw()

func _draw() -> void:
	if _card == null or world == null or grid == null:
		return
	var world_pos : Vector2 = screen_to_world.call(_screen_position)
	var cell := grid.world_to_cell(world_pos)
	match _card.item_target:
		CardResource.ItemTarget.TILE:
			var ok := grid.is_in_bounds(cell) and not grid.is_stone(cell)
			_draw_cell(cell, VALID if ok else INVALID)
		CardResource.ItemTarget.TRASH:
			var trash_id := ItemTargeting.find_trash(world, world_pos)
			if trash_id != -1:
				var xform : TransformComponent = world.get_component(trash_id, TransformComponent)
				_draw_ring(world_to_screen.call(xform.position), VALID)
			else:
				_draw_ring(_screen_position, INVALID)
		CardResource.ItemTarget.JUKUNG:
			var ok := grid.boat_at(cell) != -1
			_draw_cell(cell, VALID if ok else INVALID)
		CardResource.ItemTarget.PLAYER:
			_draw_ring(_screen_position, VALID)

func _draw_cell(cell : Vector2i, color : Color) -> void:
	var top_left : Vector2 = world_to_screen.call(grid.origin + Vector2(cell) * grid.cell_size)
	var bottom_right : Vector2 = world_to_screen.call(grid.origin + Vector2(cell + Vector2i.ONE) * grid.cell_size)
	var rect := Rect2(top_left, bottom_right - top_left)
	draw_rect(rect, Color(color.r, color.g, color.b, 0.25))
	draw_rect(rect, color, false, 3.0)

func _draw_ring(center : Vector2, color : Color) -> void:
	draw_arc(center, 30.0, 0.0, TAU, 32, color, 3.0, true)
```

### c. `combat_stage.gd`

Setelah `drop_preview.world_to_screen = _world_to_screen` di `_ready()`, tambahkan:

```gdscript
	drop_preview.screen_to_world = _screen_to_world
```

Dan setelah `_grid` dibuat (awal `_ready()`): `drop_preview.grid = _grid`.

**Cek:** saat menyeret Barang: Tile → kotak hijau/merah di sel; Sampah → lingkaran di sampah terdekat;
Jukung → kotak di jukung; kartu menampilkan teks efek dan Energi.

**Commit**
```bash
git add scenes/game_scene/card scenes/game_scene/stage/combat_stage.gd
git commit -m "feat(items): card text and drop preview follow item targets" -m "Fase 4.4"
```

---

## Langkah 4.5 — Hapus sistem Barang lama dan isi data Barang

1. Hapus `combats/item_card_effect.gd` (dan `.uid`-nya).
2. `cards/card_resource.gd`:
   - Hapus `enum ItemEffectType` dan field `item_effect_type`, `item_damage`, `item_radius`,
     `item_heal_amount`, `item_slow_multiplier`, `item_slow_duration`.
   - Di `create_upgraded()`, hapus seluruh blok `else: match upgraded_card.item_effect_type: ...`
     (upgrade kartu dihapus di Fase 6; untuk sekarang Barang hanya mendapat potongan Energi).
3. Buat atau perbarui `.tres` Barang di `cards/items/` (nilai dari sheet). Untuk setiap file: isi
   **Card Name**, **Type** `Item`, **Energy Cost**, **Item Target**, **Item Effect** → New efek yang sesuai.
   Simpan ulang supaya field lama hilang dari file.

| File | Energy | Target | Item Effect |
|---|---|---|---|
| `bola_lumpur.tres` | 2 | Tile | `MudTileEffect` |
| `lunta.tres` | 2 | Trash | `StunEffect` |
| `ububan.tres` | 1 | Trash | `PushEffect` |
| `palu.tres` (ganti `palureka.tres`) | 3 | Jukung | `HealJukungEffect` |
| `senter.tres` | 1 | Trash | `MarkEffect` |
| `dapra.tres` | 2 | Jukung | `ShieldEffect` |
| `dayung.tres` | 2 | Jukung | `MoveJukungEffect` |
| `kait_tarik_tambang.tres` | 1 | Trash | `PullEffect` |
| `rakit_bambu.tres` | 4 | Tile | `SummonRaftEffect` (Texture: placeholder) |
| `jamu.tres` | 0 | Player | `JamuEffect` |

4. Hapus `hujan_damak.tres` (tidak ada di sheet), lalu keluarkan dari `default_run_config.tres`.
5. Isi `default_run_config.tres` → Starting Deck: Sudur Sumpit, Patai Parang, Bola Lumpur, Lunta, Lunta, Ububan
   (Patai Parang dibuat di Fase 8; sampai saat itu pakai jukung yang ada).

**Cek:** tidak ada error "Invalid get index 'item_effect_type'" di mana pun; semua Barang bisa dimainkan.

**Commit**
```bash
git add combats cards levels/run/default_run_config.tres
git commit -m "refactor(items): remove radius-based item system and add item cards from the sheet" -m "Fase 4.5"
```

---

## Selesai Fase 4

`git log --oneline --grep "Fase 4"` menampilkan 5 commit.
