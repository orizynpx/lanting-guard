# Fase 1 — Fondasi: bug, scrap, run, Energi

**Tujuan:** jukung bisa hancur lagi, scrap hanya dari menang, setiap New Game (termasuk setelah kalah)
memulai run dengan peta baru, stat run (Energi, slot) tersimpan di run, dan Energi sesuai GDD
(maks 4, +1 tiap 4 detik, 2 di awal gelombang).

**Branch:** `feature/fase-1-fondasi`

---

## Langkah 1.1 — Jukung tidak lagi kebal

**Masalah:** `_unit_placement.heal_all_units()` ada di `_physics_process`, jadi HP semua jukung dipulihkan
setiap frame dan jukung tidak pernah hancur.

`scenes/game_scene/stage/combat_stage.gd`:

1. Di `_physics_process`, **hapus** baris `_unit_placement.heal_all_units()`.
2. Ganti `_on_wave_cleared` dengan:

```gdscript
func _on_wave_cleared(_wave : int) -> void:
	if _game_over:
		return
	_unit_placement.heal_all_units()
	_phase_controller.set_phase(CombatPhaseController.Phase.PREPARATION)
	phase_button.visible = true
```

**Cek (F6 di `combat_stage.tscn`):** taruh satu jukung di jalur sampah. HP-nya berkurang saat ditabrak dan
jukung hilang saat HP 0. Setelah gelombang selesai, jukung yang masih ada kembali ke HP penuh.

**Commit**
```bash
git add scenes/game_scene/stage/combat_stage.gd
git commit -m "fix(combat): heal boats only after a cleared wave" -m "Fase 1.1"
```

---

## Langkah 1.2 — Scrap hanya dari menang

Perubahan di working tree (`entity_lifecycle_handler.gd`, `enemy_entity.gd`, `contact_system.gd`,
`combat_stage.gd`) sudah benar. Lengkapi:

1. Hapus folder `common/components/scrap reward/` (tidak ada lagi yang memakainya).
2. `systems/contact/contact_system.gd`: hapus baris komentar `## Trash that reaches the base gives no scrap.`

Nilai `victory_scrap` di `combat_stage.gd` dipakai sementara; Fase 6 menggantinya dengan `scrap_reward`
dari stage.

**Cek:** menghancurkan sampah tidak menambah Scrap. Setelah gelombang terakhir, Scrap bertambah 25.

**Commit**
```bash
git add combats/entity_lifecycle_handler.gd entities/enemies/enemy_entity.gd systems/contact/contact_system.gd scenes/game_scene/stage/combat_stage.gd "common/components/scrap reward"
git commit -m "fix(economy): scrap only from winning a combat" -m "Fase 1.2"
```

---

## Langkah 1.3 — Stat run dan satu tempat untuk memulai run

**Masalah:** run dimulai oleh `_start_fresh_run()` di file addon Maaack, dan hanya dipanggil oleh
`main_menu_with_animations`. Setelah kalah, game membuka `main_menu.tscn` biasa yang `new_game()`-nya tidak
memulai run, sehingga peta kosong.

### a. `levels/run/run_config.gd` (ganti seluruh isi)

```gdscript
class_name RunConfig
extends Resource
## Starting values of a new run.

@export var starting_deck : Array[CardResource] = []
@export var starting_hp : int = 100

@export_group("Combat stats")
## Maximum Energi (GDD: 4).
@export var starting_max_energy : int = 4
## Energi given at the start of every wave (GDD: 2).
@export var starting_wave_energy : int = 2
## Seconds to regenerate 1 Energi (GDD: 4).
@export var energy_regen_seconds : float = 4.0
## Maximum Slot Jukung (GDD: 5).
@export var starting_max_slots : int = 5
```

### b. `levels/run/run_lifecycle_ops.gd` (ganti seluruh isi)

```gdscript
class_name RunLifecycleOps
extends RefCounted

static func start_new_run(state : RunManager, config : RunConfig, run_seed : int) -> void:
	state.in_progress = true
	state.max_hp = config.starting_hp
	state.current_hp = config.starting_hp
	state.scrap = 0
	state.deck = RunDeckOps.dedupe_unit_cards(config.starting_deck)
	state.card_removals = 0
	state.max_energy = config.starting_max_energy
	state.wave_energy = config.starting_wave_energy
	state.energy_regen_seconds = config.energy_regen_seconds
	state.max_slots = config.starting_max_slots
	state.map_seed = run_seed if run_seed != -1 else randi()
	state.map_data = MapGenerator.generate(state.map_seed)
	state.current_node_id = ""
	state.visited_node_ids = []
	state.floor_index = 0

static func end(state : RunManager) -> void:
	state.in_progress = false

static func clear(state : RunManager) -> void:
	state.in_progress = false
	state.current_hp = 0
	state.max_hp = 0
	state.scrap = 0
	state.deck = []
	state.card_removals = 0
	state.max_energy = 0
	state.wave_energy = 0
	state.energy_regen_seconds = 0.0
	state.max_slots = 0
	state.map_data = {}
	state.current_node_id = ""
	state.visited_node_ids = []
	state.floor_index = 0
	state.map_seed = 0
```

### c. `levels/run/run_manager.gd`

1. Tambahkan di bawah `@export var card_removals : int = 0`:

```gdscript
@export var max_energy : int = 4
@export var wave_energy : int = 2
@export var energy_regen_seconds : float = 4.0
@export var max_slots : int = 5
```

2. Ganti `start_new_run` dengan:

```gdscript
## Starts a run from `config` and generates its map.
static func start_new_run(config : RunConfig, run_seed : int = -1) -> void:
	RunLifecycleOps.start_new_run(_state(), config, run_seed)
	GlobalState.save()
```

3. Tambahkan bagian baru (misalnya setelah bagian `## Scrap`):

```gdscript
## Combat stats

static func get_max_energy() -> int:
	return _state().max_energy

static func get_wave_energy() -> int:
	return _state().wave_energy

static func get_energy_regen_seconds() -> float:
	return _state().energy_regen_seconds

static func get_max_slots() -> int:
	return _state().max_slots
```

### d. `addons/maaacks_game_template/base/nodes/menus/main_menu/main_menu.gd`

Ganti `_start_fresh_run()` (peta sekarang dibuat oleh `RunManager`):

```gdscript
func _start_fresh_run() -> void:
	RunManager.start_new_run(run_config)
```

### e. `scenes/menus/main_menu/main_menu.gd` (menu setelah kalah)

1. Ganti `new_game()`:

```gdscript
func new_game() -> void:
	if confirm_new_game and continue_game_button.visible:
		new_game_confirmation.show()
	else:
		_start_fresh_run()
		GameState.reset()
		load_game_scene()
```

2. Ganti `_on_new_game_confirmation_confirmed()`:

```gdscript
func _on_new_game_confirmation_confirmed() -> void:
	_start_fresh_run()
	GameState.reset()
	load_game_scene()
```

3. Hapus fungsi `_start_new_run()`, baris `run_config = preload(...)` di `_ready()`, dan komentar
   `## Starting deck and HP for a new run.` yang tidak punya baris di bawahnya.

### f. `levels/run/default_run_config.tres`

Buka di Inspector. Grup **Combat Stats** muncul dengan nilai 4 / 2 / 4.0 / 5; biarkan.

**Cek:**
1. Main menu → New Game → peta muncul dan node pertama bisa dipilih.
2. Kalah di pertarungan → kembali ke main menu → New Game → peta baru muncul (tidak kosong).

**Commit**
```bash
git add levels/run/run_config.gd levels/run/run_lifecycle_ops.gd levels/run/run_manager.gd addons/maaacks_game_template/base/nodes/menus/main_menu/main_menu.gd scenes/menus/main_menu/main_menu.gd levels/run/default_run_config.tres
git commit -m "fix(run): every new game starts a run with a generated map" -m "Fase 1.3"
```

---

## Langkah 1.4 — Energi dan slot dari stat run

### a. `combats/energy_economy.gd` (ganti seluruh isi)

```gdscript
class_name EnergyEconomy
extends RefCounted
## Energi for item cards. GDD: max 4, +1 every 4 seconds, 2 at the start of each wave,
## nothing carried over to the next wave. Values come from the run.

signal energy_changed(current : int, max_energy : int)

const DEFAULT_MAX_ENERGY : int = 4
const DEFAULT_WAVE_ENERGY : int = 2
const DEFAULT_REGEN_INTERVAL_SECONDS : float = 4.0

var max_energy : int = DEFAULT_MAX_ENERGY
var wave_energy : int = DEFAULT_WAVE_ENERGY
var regen_interval_seconds : float = DEFAULT_REGEN_INTERVAL_SECONDS
var energy : int = 0

var _regenerating : bool = false
var _regen_accumulator : float = 0.0

func initialize(
	starting_max_energy : int = DEFAULT_MAX_ENERGY,
	starting_wave_energy : int = DEFAULT_WAVE_ENERGY,
	starting_regen_interval_seconds : float = DEFAULT_REGEN_INTERVAL_SECONDS
) -> void:
	max_energy = starting_max_energy
	wave_energy = starting_wave_energy
	regen_interval_seconds = starting_regen_interval_seconds
	energy = 0
	_regenerating = false
	_regen_accumulator = 0.0
	energy_changed.emit(energy, max_energy)

## Called when a wave starts: Energi resets to the wave's starting amount.
func begin_phase() -> void:
	energy = mini(wave_energy, max_energy)
	_regen_accumulator = 0.0
	_regenerating = true
	energy_changed.emit(energy, max_energy)

## Called when a wave ends: leftover Energi is not carried over.
func end_phase() -> void:
	_regenerating = false
	_regen_accumulator = 0.0
	energy = 0
	energy_changed.emit(energy, max_energy)

func process(delta : float) -> void:
	if not _regenerating or energy >= max_energy:
		return
	_regen_accumulator += delta
	while _regen_accumulator >= regen_interval_seconds and energy < max_energy:
		_regen_accumulator -= regen_interval_seconds
		energy += 1
		energy_changed.emit(energy, max_energy)

func can_afford(amount : int) -> bool:
	return energy >= amount

func spend(amount : int) -> bool:
	if not can_afford(amount):
		return false
	energy -= amount
	energy_changed.emit(energy, max_energy)
	return true

## Adds Energi up to the maximum (used by item effects in Fase 4).
func gain(amount : int) -> void:
	energy = mini(max_energy, energy + amount)
	energy_changed.emit(energy, max_energy)
```

### b. `scenes/game_scene/stage/combat_stage.gd`

1. Di akhir `_build_controllers()`, ganti tiga baris

```gdscript
	_scrap.initialize()
	_energy.initialize()
	_slots.initialize()
```

dengan

```gdscript
	_init_economies()
```

2. Tambahkan fungsi ini di bawah `_build_controllers()`:

```gdscript
## Energi, slot and scrap start from the run's stats (or the test config when run with F6).
func _init_economies() -> void:
	_scrap.initialize()
	if RunManager.has_active_run():
		_energy.initialize(RunManager.get_max_energy(), RunManager.get_wave_energy(), RunManager.get_energy_regen_seconds())
		_slots.initialize(RunManager.get_max_slots())
	else:
		_energy.initialize(test_run_config.starting_max_energy, test_run_config.starting_wave_energy, test_run_config.energy_regen_seconds)
		_slots.initialize(test_run_config.starting_max_slots)
```

**Cek:**
- Saat persiapan: `Energy: 0/4`.
- Mulai gelombang: `Energy: 2/4`, lalu bertambah 1 setiap 4 detik sampai 4.
- Gelombang selesai lalu gelombang berikutnya: kembali ke 2, tidak membawa sisa.
- `Slot: 0/5` di awal.

**Commit**
```bash
git add combats/energy_economy.gd scenes/game_scene/stage/combat_stage.gd
git commit -m "fix(energy): energy and slots follow the gameplay doc and run stats" -m "Fase 1.4"
```

---

## Langkah 1.5 — Bersih-bersih kode lama

1. Hapus folder:
   - `systems/cone sensor/`
   - `systems/combat/`
   - `common/components/cone sensor/`
   - `common/components/combat/`
2. `entities/house/player_entity.tscn`: hapus node **Label** ("BASE"). Teks tidak boleh ada di dalam
   gameplay viewport.
3. Buka proyek di editor; pastikan tidak ada error "Could not find type" di panel Output.

**Cek:** F6 di `combat_stage.tscn` berjalan seperti sebelumnya.

**Commit**
```bash
git add "systems/cone sensor" systems/combat "common/components/cone sensor" common/components/combat entities/house/player_entity.tscn
git commit -m "chore: remove cone sensor, old combat system and base label" -m "Fase 1.5"
```

---

## Selesai Fase 1

```bash
git log --oneline --grep "Fase 1"
```

harus menampilkan 5 commit (1.1–1.5). Merge `feature/fase-1-fondasi` ke branch kerja utama.
