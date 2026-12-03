# Fase 2 — Resource data

**Tujuan:** setiap sheet punya jenis resource, sehingga data bisa diisi lewat Inspector (sekarang) atau
importer (Fase 8). Fase ini **hanya membuat struktur data**; perilakunya dipakai mulai Fase 3. Kode lama
tetap jalan: field lama di `CardResource` dan `EventOptionResource` baru dihapus di Fase 4 dan 6.

**Branch:** `feature/fase-2-resource-data`

Peta resource:

```
CombatStageDefinition        (sheet Pertarungan)
├─ categories : [Category]   Pencemaran / Pencemaran Besar / Sumber Pencemaran
├─ tier                      Easy / Medium / Hard / Boss
├─ stones : [StoneDefinition]          sel + arah (Up/Down)
└─ waves : [WaveDefinition]            1–3
     └─ arus : [ArusSpawn]             baris + urutan TrashDefinition
TrashDefinition              (sheet Sampah)   HP, speed, tekstur, traits : [TrashTrait]
CardResource                 (sheet Jukung, Barang)   + target mode, proyektil, item_target, item_effect : ItemEffect
HouseModuleDefinition        (sheet Mod. Rumah)
CombatModifier               (sheet Mod. Pertarungan)
EventOptionResource          (sheet Peristiwa)   + effects : [EventEffect], post_text
RunConfig                    pool stage, Barang, jukung, modul, peristiwa
```

---

## Langkah 2.1 — Sampah dan trait

### Komponen trait (`common/components/trash traits/`)

Komponen data untuk setiap trait, dipakai sistem di Fase 3. Contoh `energy_drop_component.gd`:

```gdscript
class_name EnergyDropComponent extends RefCounted
## Kardus: chance to give Energi when destroyed.

var chance: float
var amount: int

func _init(chance: float = 0.2, amount: int = 1) -> void:
	self.chance = chance
	self.amount = amount
```

GDScript hanya mengizinkan satu `class_name` per file, jadi buat **lima file** di folder
`common/components/trash traits/`:

| File | Isi |
|---|---|
| `energy_drop_component.gd` | kode di atas |
| `explode_component.gd` | `class_name ExplodeComponent`: `damage : int = 2`, `radius_tiles : int = 1`, `exploded : bool = false` |
| `net_component.gd` | `class_name NetComponent`: `stun_seconds : float = 2.0` |
| `enrage_component.gd` | `class_name EnrageComponent`: `hp_ratio : float = 0.5`, `speed_mult : float = 2.0`, `triggered : bool = false` |
| `water_hyacinth_component.gd` | `class_name WaterHyacinthComponent`: `shield_hp : int = 3`, `speed_penalty : float = 0.2`, `host_id : int = -1` |

Pola untuk file lainnya sama: field + `_init` dengan default seperti tabel. Contoh
`explode_component.gd`:

```gdscript
class_name ExplodeComponent extends RefCounted
## Aki Mobil: explodes when destroyed or when it hits a jukung, damaging nearby jukung.

var damage: int
var radius_tiles: int
## Set when it has exploded, so it explodes only once.
var exploded: bool = false

func _init(damage: int = 2, radius_tiles: int = 1) -> void:
	self.damage = damage
	self.radius_tiles = radius_tiles
```

> Kerusakan ledakan Aki Mobil tidak ada di sheet; default 2 dengan radius 1 tile. Tambahkan ke
> `data/keputusan.md`.

### `entities/trash/traits/trash_trait.gd`

```gdscript
class_name TrashTrait
extends Resource
## Base class for a trash special trait (sheet "Sampah", column Special Trait).
## A trait adds its component when the trash spawns; its system (Fase 3) does the work.

func apply_to(_world : ECSWorld, _entity_id : int) -> void:
	pass
```

Buat lima subclass di folder yang sama:

```gdscript
# entities/trash/traits/energy_drop_trait.gd
class_name EnergyDropTrait
extends TrashTrait
## Kardus: 20% chance to give 1 Energi when destroyed.

@export_range(0.0, 1.0) var chance : float = 0.2
@export var amount : int = 1

func apply_to(world : ECSWorld, entity_id : int) -> void:
	world.add_component(entity_id, EnergyDropComponent.new(chance, amount))
```

```gdscript
# entities/trash/traits/explode_trait.gd
class_name ExplodeTrait
extends TrashTrait
## Aki Mobil: explodes when destroyed or on hitting a jukung.

@export var damage : int = 2
@export var radius_tiles : int = 1

func apply_to(world : ECSWorld, entity_id : int) -> void:
	world.add_component(entity_id, ExplodeComponent.new(damage, radius_tiles))
```

```gdscript
# entities/trash/traits/net_trait.gd
class_name NetTrait
extends TrashTrait
## Jaring Ikan Bekas: a jukung it hits cannot attack for a while.

@export var stun_seconds : float = 2.0

func apply_to(world : ECSWorld, entity_id : int) -> void:
	world.add_component(entity_id, NetComponent.new(stun_seconds))
```

```gdscript
# entities/trash/traits/enrage_trait.gd
class_name EnrageTrait
extends TrashTrait
## LimnoGuard Rusak: speed multiplier becomes 2.0 at 50% HP.

@export_range(0.0, 1.0) var hp_ratio : float = 0.5
@export var speed_mult : float = 2.0

func apply_to(world : ECSWorld, entity_id : int) -> void:
	world.add_component(entity_id, EnrageComponent.new(hp_ratio, speed_mult))
```

```gdscript
# entities/trash/traits/water_hyacinth_trait.gd
class_name WaterHyacinthTrait
extends TrashTrait
## Eceng Gondok: may spawn outside arus, cannot be attacked alone, merges with other trash as a shield.

@export var shield_hp : int = 3
@export var speed_penalty : float = 0.2

func apply_to(world : ECSWorld, entity_id : int) -> void:
	world.add_component(entity_id, WaterHyacinthComponent.new(shield_hp, speed_penalty))
```

### `entities/trash/trash_definition.gd`

```gdscript
class_name TrashDefinition
extends Resource
## One kind of trash (sheet "Sampah").

@export var display_name : String = ""
@export var max_health : int = 1
## 1.0 = 0.5 tile per second.
@export var speed_mult : float = 1.0
@export var texture : Texture2D
@export var traits : Array[TrashTrait] = []

func has_trait(trait_script : Script) -> bool:
	for t in traits:
		if t and t.get_script() == trait_script:
			return true
	return false
```

**Cek:** FileSystem → klik kanan `entities/trash/definitions/` (buat foldernya) → *Create New → Resource…*
→ `TrashDefinition` → simpan sebagai `botol_plastik.tres`: Display Name `Botol Plastik`, Max Health 2,
Speed Mult 1.4. Buat juga `kardus.tres` (HP 3, speed 1.0, Traits → New `EnergyDropTrait`). Tidak ada error.

**Commit**
```bash
git add "common/components/trash traits" entities/trash
git commit -m "feat(data): add trash definition and trash trait resources" -m "Fase 2.1"
```

---

## Langkah 2.2 — Stage pertarungan

### `levels/combat/stone_definition.gd`

```gdscript
class_name StoneDefinition
extends Resource
## A boulder (sheet "Pertarungan", Boulder Positions). Bends the arus up or down.

enum Direction { UP, DOWN }

## Column, row. 0-based (sheet "Row 2 Col 4" = Vector2i(3, 1)).
@export var cell : Vector2i = Vector2i(4, 2)
@export var direction : Direction = Direction.DOWN

func direction_vector() -> Vector2i:
	return Vector2i(0, -1) if direction == Direction.UP else Vector2i(0, 1)
```

### `levels/combat/arus_spawn.gd`

```gdscript
class_name ArusSpawn
extends Resource
## One arus in a wave and the trash that enters through it, in order.

## Grid row, 0-based (sheet "Row 2" = 1).
@export_range(0, 4) var row : int = 2
@export var trash : Array[TrashDefinition] = []
```

### `levels/combat/wave_definition.gd`

```gdscript
class_name WaveDefinition
extends Resource
## One wave (gelombang): the arus that are active and the trash each one spawns.

@export var arus : Array[ArusSpawn] = []
## Seconds between two trash in the same arus.
@export var spawn_interval : float = 2.0

func arus_rows() -> Array[int]:
	var rows : Array[int] = []
	for a in arus:
		if a:
			rows.append(a.row)
	return rows

func total_trash() -> int:
	var total := 0
	for a in arus:
		if a:
			total += a.trash.size()
	return total

## Distinct trash kinds of this wave, in first-seen order (for the "view trash" panel).
func trash_kinds() -> Array[TrashDefinition]:
	var kinds : Array[TrashDefinition] = []
	for a in arus:
		if a == null:
			continue
		for t in a.trash:
			if t and not kinds.has(t):
				kinds.append(t)
	return kinds
```

### `levels/combat/combat_stage_definition.gd`

```gdscript
class_name CombatStageDefinition
extends Resource
## A designed combat stage (sheet "Pertarungan").

enum Category { PENCEMARAN, PENCEMARAN_BESAR, SUMBER_PENCEMARAN }
enum Tier { EASY, MEDIUM, HARD, BOSS }

const CATEGORY_LABELS := {
	Category.PENCEMARAN: "Pencemaran",
	Category.PENCEMARAN_BESAR: "Pencemaran Besar",
	Category.SUMBER_PENCEMARAN: "Sumber Pencemaran",
}
const GRID_COLS := 9
const GRID_ROWS := 5
const MAX_WAVES := 3
## Arus per wave for stages that are not Sumber Pencemaran (GDD: 1–3).
const MAX_ARUS := 3

@export var display_name : String = ""
## Node types this stage can be used for. Medium/Hard stages may list both Pencemaran and Pencemaran Besar.
@export var categories : Array[Category] = [Category.PENCEMARAN]
@export var tier : Tier = Tier.EASY
@export var stones : Array[StoneDefinition] = []
@export var waves : Array[WaveDefinition] = []
@export var scrap_reward : int = 10

func is_boss() -> bool:
	return categories.has(Category.SUMBER_PENCEMARAN)

## Problems with this stage (empty = valid). Printed as warnings when the stage loads.
func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	var prefix := "Stage '%s': " % display_name

	if categories.is_empty():
		problems.append(prefix + "belum punya kategori.")
	if is_boss() and categories.size() > 1:
		problems.append(prefix + "Sumber Pencemaran tidak boleh punya kategori lain.")
	if waves.is_empty() or waves.size() > MAX_WAVES:
		problems.append(prefix + "jumlah gelombang harus 1–3 (sekarang %d)." % waves.size())
	if is_boss() and waves.size() != MAX_WAVES:
		problems.append(prefix + "Sumber Pencemaran harus punya tepat 3 gelombang.")

	var stone_cells := {}
	for s in stones:
		if s == null:
			problems.append(prefix + "ada batu kosong.")
			continue
		if s.cell.x < 0 or s.cell.x >= GRID_COLS or s.cell.y < 0 or s.cell.y >= GRID_ROWS:
			problems.append(prefix + "batu %s di luar grid 9x5." % str(s.cell))
		stone_cells[s.cell] = true

	var max_arus := GRID_ROWS if is_boss() else MAX_ARUS
	for w in waves.size():
		var wave := waves[w]
		var label := prefix + "gelombang %d " % (w + 1)
		if wave == null or wave.arus.is_empty():
			problems.append(label + "tidak punya arus.")
			continue
		if wave.arus.size() > max_arus:
			problems.append(label + "punya %d arus (maks %d)." % [wave.arus.size(), max_arus])
		var rows := {}
		for a in wave.arus:
			if a == null:
				problems.append(label + "punya arus kosong.")
				continue
			if rows.has(a.row):
				problems.append(label + "memakai baris %d dua kali." % (a.row + 1))
			rows[a.row] = true
			if a.trash.is_empty():
				problems.append(label + "arus baris %d tidak punya sampah." % (a.row + 1))
			if a.trash.has(null):
				problems.append(label + "arus baris %d punya sampah kosong." % (a.row + 1))
			if stone_cells.has(Vector2i(GRID_COLS - 1, a.row)):
				problems.append(label + "arus baris %d tertutup batu di kolom terakhir." % (a.row + 1))
	return problems
```

**Cek:** buat `levels/combat/stages/easy_a.tres` (`CombatStageDefinition`) dari sheet:
- Display Name `Easy A`, Categories `[Pencemaran]`, Tier `Easy`, Scrap Reward 10
- Stones: `(3, 1) Down`, `(4, 3) Up` (Row 2 Col 4 → kolom 3, baris 1)
- Waves[0]: Arus `[row 1: Botol Plastik, Kayu Hanyut, Kaleng Soda]`
- Waves[1]: Arus `[row 1: Botol Plastik, Ban Mobil, Botol Kaca]`, `[row 3: Kayu Hanyut, Popok Bayi, Botol Plastik]`

Buat `TrashDefinition` yang dibutuhkan (Kayu Hanyut 8/0.4, Kaleng Soda 3/1.4, Ban Mobil 8/0.6,
Botol Kaca 5/0.8, Popok Bayi 3/0.8). File `easy_a.tres` dipakai untuk tes di Fase 3.

**Commit**
```bash
git add levels/combat entities/trash/definitions
git commit -m "feat(data): add combat stage, wave, arus and boulder resources" -m "Fase 2.2"
```

---

## Langkah 2.3 — Modifier pertarungan

### `levels/combat/combat_modifier.gd`

```gdscript
class_name CombatModifier
extends RefCounted
## Combat modifiers of Pencemaran Besar (sheet "Mod. Pertarungan").

enum Kind { NONE, SAMPAH_TEBAL, ALIRAN_DERAS, LEBIH_BANYAK_ARUS, SUNGAI_SEMPIT, HAMA_BERLEBIHAN }

const LABELS := {
	Kind.NONE: "",
	Kind.SAMPAH_TEBAL: "Sampah Tebal",
	Kind.ALIRAN_DERAS: "Aliran Deras",
	Kind.LEBIH_BANYAK_ARUS: "Lebih Banyak Arus",
	Kind.SUNGAI_SEMPIT: "Sungai Sempit",
	Kind.HAMA_BERLEBIHAN: "Hama Berlebihan",
}

const DESCRIPTIONS := {
	Kind.NONE: "",
	Kind.SAMPAH_TEBAL: "HP sampah +2",
	Kind.ALIRAN_DERAS: "Kecepatan sampah +0,6",
	Kind.LEBIH_BANYAK_ARUS: "+1 arus",
	Kind.SUNGAI_SEMPIT: "Ukuran sungai berkurang 2 baris",
	Kind.HAMA_BERLEBIHAN: "Sebagian sampah terjerat eceng gondok",
}

## Every kind a Pencemaran Besar can roll.
static func rollable() -> Array[int]:
	return [Kind.SAMPAH_TEBAL, Kind.ALIRAN_DERAS, Kind.LEBIH_BANYAK_ARUS, Kind.SUNGAI_SEMPIT, Kind.HAMA_BERLEBIHAN]
```

**Commit**
```bash
git add levels/combat/combat_modifier.gd*
git commit -m "feat(data): add combat modifier definitions" -m "Fase 2.3"
```

---

## Langkah 2.4 — Jukung dan Barang di `CardResource`

### a. Efek Barang: `cards/effects/item_effect.gd`

```gdscript
class_name ItemEffect
extends Resource
## Base class for what an item card does (sheet "Barang"). Subclasses hold the sheet's numbers;
## Fase 4 adds the behaviour.

## Short text shown on the card, e.g. "Stun 4 dtk".
func describe() -> String:
	return ""
```

Buat subclass di `cards/effects/` (satu file per kelas):

| File | `class_name` | Export (default dari sheet) | `describe()` |
|---|---|---|---|
| `mud_tile_effect.gd` | `MudTileEffect` | `speed_delta : float = -0.6`, `slow_seconds : float = 5.0`, `tile_seconds : float = 8.0` | `"Lumpur %d dtk" % tile_seconds` |
| `stun_effect.gd` | `StunEffect` | `seconds : float = 4.0` | `"Stun %d dtk" % seconds` |
| `push_effect.gd` | `PushEffect` | `tiles : int = 2` | `"Dorong %d tile" % tiles` |
| `pull_effect.gd` | `PullEffect` | `tiles : int = 1` | `"Tarik %d tile" % tiles` |
| `heal_jukung_effect.gd` | `HealJukungEffect` | `amount : int = 2` | `"Heal %d HP" % amount` |
| `mark_effect.gd` | `MarkEffect` | `energy_reward : int = 3`, `seconds : float = 8.0` | `"Tandai: +%d Energi" % energy_reward` |
| `shield_effect.gd` | `ShieldEffect` | `bonus_hp : int = 2`, `seconds : float = 6.0` | `"+%d HP, cegah karam" % bonus_hp` |
| `move_jukung_effect.gd` | `MoveJukungEffect` | `distance : int = 1` | `"Pindah jukung %d tile" % distance` |
| `summon_raft_effect.gd` | `SummonRaftEffect` | `health : int = 7`, `raft_scene : PackedScene` | `"Rakit %d HP" % health` |
| `jamu_effect.gd` | `JamuEffect` | `energy : int = 2`, `regen_multiplier : float = 0.5`, `seconds : float = 10.0` | `"+%d Energi" % energy` |

Contoh lengkap satu file:

```gdscript
class_name StunEffect
extends ItemEffect
## Lunta: the trash cannot move.

@export var seconds : float = 4.0

func describe() -> String:
	return "Stun %d dtk" % int(seconds)
```

### b. `cards/card_resource.gd`

1. Tambahkan enum di bawah enum yang sudah ada:

```gdscript
enum TargetMode { SINGLE, AOE_TILE }
enum ProjectileKind { STRAIGHT, LOB }
enum ItemTarget { TILE, TRASH, JUKUNG, PLAYER }
```

2. Di grup **Unit**, ganti default supaya sesuai skala sheet, lalu tambahkan dua field:

```gdscript
@export var unit_max_health : int = 4
@export var unit_slot_cost : int = 1
@export var unit_move_speed : float = 144.0
@export var unit_attack_damage : int = 1
## Attack range as text: J = the boat, X = a cell it can hit, '.' or space = empty.
@export_multiline var unit_attack_pattern : String = "JX"
@export var unit_attack_cooldown : float = 1.0
## Single = one trash; AoE (1x1) = every trash on the target tile.
@export var unit_target_mode : TargetMode = TargetMode.SINGLE
## Lob = arcs over trash to the target tile (Getek Katapel).
@export var unit_projectile : ProjectileKind = ProjectileKind.STRAIGHT
```

3. Di grup **Item**, tambahkan **di atas** field lama (field lama dihapus di Fase 4):

```gdscript
@export var item_target : ItemTarget = ItemTarget.TRASH
@export var item_effect : ItemEffect
```

**Cek:** buka `cards/units/sudur_sumpit.tres`; field Target Mode dan Projectile muncul. Buka
`cards/items/lunta.tres`, set Item Target `Trash`, Item Effect → New `StunEffect`. Tidak ada error.

**Commit**
```bash
git add cards
git commit -m "feat(data): jukung target mode, projectile and item effect resources" -m "Fase 2.4"
```

---

## Langkah 2.5 — Modifikasi Rumah

### `levels/run/house_module_definition.gd`

```gdscript
class_name HouseModuleDefinition
extends Resource
## A house module (sheet "Mod. Rumah"): a permanent upgrade bought at the Pasar Terapung.

enum Effect { MAX_HP, MAX_SLOTS, MAX_ENERGY, WAVE_ENERGY, SKIP_REWARD_SCRAP, THERMAL_PASTE }

@export var module_id : String = ""
@export var display_name : String = ""
@export_multiline var description : String = ""
@export var texture : Texture2D
@export var price : int = 50
@export var effect : Effect = Effect.MAX_HP
## Amount for the effect (HP, slots, Energi, scrap). Thermal Paste: uses per combat.
@export var value : int = 1
```

**Commit**
```bash
git add levels/run/house_module_definition.gd*
git commit -m "feat(data): add house module resource" -m "Fase 2.5"
```

---

## Langkah 2.6 — Efek Peristiwa

### `levels/resources/effects/event_effect.gd`

```gdscript
class_name EventEffect
extends Resource
## One consequence of an event option (sheet "Peristiwa"). Fase 6 adds apply().

## Text shown under the option, e.g. "-10 HP".
func describe() -> String:
	return ""
```

Subclass di folder yang sama:

| File | `class_name` | Export | `describe()` |
|---|---|---|---|
| `hp_event_effect.gd` | `HpEventEffect` | `amount : int = 0` | `"%+d HP" % amount` |
| `scrap_event_effect.gd` | `ScrapEventEffect` | `amount : int = 0` | `"%+d Rongsokan" % amount` |
| `replace_item_event_effect.gd` | `ReplaceItemEventEffect` | `card : CardResource` | `"Ganti 1 barang dengan %s" % card.card_name` |
| `remove_blueprint_event_effect.gd` | `RemoveBlueprintEventEffect` | — | `"Buang 1 cetak biru jukung"` |
| `swap_random_item_event_effect.gd` | `SwapRandomItemEventEffect` | — | `"Tukar 1 barang acak"` |
| `random_module_event_effect.gd` | `RandomModuleEventEffect` | — | `"Dapat 1 modul rumah acak"` |

### `levels/resources/event_option_resource.gd`

Tambahkan di bawah `@export var scrap_cost`:

```gdscript
## Consequences of choosing this option, in order (replaces the Success/Failure groups in Fase 6).
@export var effects : Array[EventEffect] = []
## Dialogue shown after choosing.
@export_multiline var post_text : String = ""
```

**Commit**
```bash
git add levels/resources
git commit -m "feat(data): add event effect resources" -m "Fase 2.6"
```

---

## Langkah 2.7 — Pool di `RunConfig`

`levels/run/run_config.gd`, tambahkan di akhir file:

```gdscript
@export_group("Content pools")
@export var stages : Array[CombatStageDefinition] = []
## Item cards offered after a Pencemaran and at the Pasar.
@export var item_pool : Array[CardResource] = []
## Jukung blueprints offered after a Pencemaran Besar and at the Pasar.
@export var jukung_pool : Array[CardResource] = []
@export var module_pool : Array[HouseModuleDefinition] = []
@export var event_pool : Array[EventResource] = []
```

Buka `default_run_config.tres` dan masukkan `easy_a.tres` ke **Stages** untuk tes.

**Commit**
```bash
git add levels/run/run_config.gd levels/run/default_run_config.tres
git commit -m "feat(run): content pools in the run config" -m "Fase 2.7"
```

---

## Selesai Fase 2

Game berjalan persis seperti sebelumnya (data baru belum dipakai). `git log --oneline --grep "Fase 2"`
menampilkan 7 commit.
