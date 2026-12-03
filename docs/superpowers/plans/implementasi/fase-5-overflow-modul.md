# Fase 5 — Overflow Energi dan Modifikasi Rumah

**Tujuan:**
- **Overflow:** Energi terus beregenerasi saat bar penuh ke bar Overflow (4 slot). Setengah penuh →
  +1 Slot Jukung, penuh → +2 lagi (total +3) sampai pertarungan selesai. Sekali per pertarungan; batal
  jika Energi dipakai saat Overflow sedang berjalan.
- **Modifikasi Rumah:** modul yang dimiliki mengubah stat run secara permanen (HP, slot, Energi) atau
  memberi efek pasif (Recycling Bin, Pasta Termal).

**Branch:** `feature/fase-5-overflow-modul`
**Butuh:** Fase 1 (stat run) dan Fase 2 (`HouseModuleDefinition`).

Keputusan default (catat di `data/keputusan.md`):
- Progres Overflow kembali 0 di akhir setiap gelombang (seperti Energi), slot bonus yang sudah didapat tetap.
- Memakai Energi saat Overflow berjalan membatalkan Overflow **untuk sisa pertarungan**; slot yang sudah
  didapat tetap.

---

## Langkah 5.1 — Overflow Energi

### a. `combats/energy_economy.gd`

1. Tambahkan di bawah signal yang ada:

```gdscript
signal overflow_changed(value : int, capacity : int)
## Extra Slot Jukung granted by the overflow (1 at half, 2 more when full).
signal overflow_bonus_slots(amount : int)
```

2. Tambahkan konstanta dan field:

```gdscript
const OVERFLOW_CAPACITY : int = 4
const OVERFLOW_HALF_BONUS : int = 1
const OVERFLOW_FULL_BONUS : int = 2

enum OverflowState { AVAILABLE, HALF_GRANTED, DONE, CANCELLED }

var overflow : int = 0
var _overflow_state : int = OverflowState.AVAILABLE
var _overflow_accumulator : float = 0.0
```

3. Di `initialize()`, sebelum `energy_changed.emit(...)`:

```gdscript
	overflow = 0
	_overflow_state = OverflowState.AVAILABLE
	_overflow_accumulator = 0.0
	overflow_changed.emit(overflow, OVERFLOW_CAPACITY)
```

4. Di `end_phase()`, tambahkan di akhir:

```gdscript
	if _overflow_state != OverflowState.DONE:
		overflow = 0
		_overflow_accumulator = 0.0
		overflow_changed.emit(overflow, OVERFLOW_CAPACITY)
```

5. Ganti `process()` (versi Fase 4 dengan Jamu):

```gdscript
func process(delta : float) -> void:
	var step := delta
	if _regen_multiplier_seconds > 0.0:
		_regen_multiplier_seconds -= delta
		step *= _regen_multiplier
	if not _regenerating:
		return
	if energy < max_energy:
		_regen_accumulator += step
		while _regen_accumulator >= regen_interval_seconds and energy < max_energy:
			_regen_accumulator -= regen_interval_seconds
			energy += 1
			energy_changed.emit(energy, max_energy)
		return
	_process_overflow(step)

## The bar is full: keep regenerating into the overflow bar while the overflow is still possible.
func _process_overflow(step : float) -> void:
	if _overflow_state == OverflowState.DONE or _overflow_state == OverflowState.CANCELLED:
		return
	_overflow_accumulator += step
	while _overflow_accumulator >= regen_interval_seconds and overflow < OVERFLOW_CAPACITY:
		_overflow_accumulator -= regen_interval_seconds
		overflow += 1
		overflow_changed.emit(overflow, OVERFLOW_CAPACITY)
		if overflow * 2 >= OVERFLOW_CAPACITY and _overflow_state == OverflowState.AVAILABLE:
			_overflow_state = OverflowState.HALF_GRANTED
			overflow_bonus_slots.emit(OVERFLOW_HALF_BONUS)
		if overflow >= OVERFLOW_CAPACITY:
			_overflow_state = OverflowState.DONE
			overflow_bonus_slots.emit(OVERFLOW_FULL_BONUS)
```

6. Ganti `spend()`:

```gdscript
func spend(amount : int) -> bool:
	if not can_afford(amount):
		return false
	energy -= amount
	energy_changed.emit(energy, max_energy)
	if amount > 0 and overflow > 0 and (_overflow_state == OverflowState.AVAILABLE or _overflow_state == OverflowState.HALF_GRANTED):
		_overflow_state = OverflowState.CANCELLED
		overflow = 0
		_overflow_accumulator = 0.0
		overflow_changed.emit(overflow, OVERFLOW_CAPACITY)
	return true
```

### b. `combats/slot_economy.gd` — tambahkan:

```gdscript
## Temporary extra slots until the combat ends (Overflow, Overclocking).
func add_bonus(amount : int) -> void:
	max_slots += amount
	slots_changed.emit(used_slots, max_slots)
```

### c. `combats/combat_hud.gd`

Tambahkan field `var _overflow : int = 0` dan ganti `show_energy`:

```gdscript
func show_energy(current : int, max_energy : int) -> void:
	_last_energy = Vector2i(current, max_energy)
	_refresh_energy()

func show_overflow(value : int, _capacity : int) -> void:
	_overflow = value
	_refresh_energy()

func _refresh_energy() -> void:
	if _energy_label == null:
		return
	var text := "Energi: %d/%d" % [_last_energy.x, _last_energy.y]
	if _overflow > 0:
		text += " (+%d)" % _overflow
	_energy_label.text = text
```

serta field `var _last_energy : Vector2i = Vector2i.ZERO`.

### d. `scenes/game_scene/stage/combat_stage.gd` — di `_build_controllers()` setelah `_energy` dibuat:

```gdscript
	_energy.overflow_changed.connect(func(value : int, capacity : int) -> void: _hud.show_overflow(value, capacity))
	_energy.overflow_bonus_slots.connect(func(amount : int) -> void: _slots.add_bonus(amount))
```

(`_hud` dibuat setelah `_energy`; lambda ini baru dipanggil saat permainan berjalan, jadi aman.)

**Cek (F6):** jangan pakai Barang. Setelah Energi 4/4, label menunjukkan `(+1)`, `(+2)`, … Saat `+2`,
Slot naik 1 (mis. `0/6`); saat `+4`, naik 2 lagi (`0/8`). Ulangi, dan saat `(+1)` mainkan Barang:
tanda `(+…)` hilang dan tidak muncul lagi di pertarungan itu.

**Commit**
```bash
git add combats/energy_economy.gd combats/slot_economy.gd combats/combat_hud.gd scenes/game_scene/stage/combat_stage.gd
git commit -m "feat(energy): energy overflow grants extra jukung slots" -m "Fase 5.1"
```

---

## Langkah 5.2 — Modul di run

### a. `levels/run/run_manager.gd`

1. Tambahkan export:

```gdscript
@export var modules : Array[HouseModuleDefinition] = []
## Dermaga Overclocking: extra Slot Jukung for the next combat only.
@export var next_combat_bonus_slots : int = 0
```

2. Tambahkan bagian:

```gdscript
## House modules

static func get_modules() -> Array[HouseModuleDefinition]:
	return _state().modules

static func owns_module(module_id : String) -> bool:
	return RunModuleOps.owns(_state(), module_id)

static func add_module(module : HouseModuleDefinition) -> bool:
	var result := RunModuleOps.add(_state(), module)
	if result:
		GlobalState.save()
	return result

## Sum of `value` of every owned module with this effect (0 if none).
static func module_value(effect : HouseModuleDefinition.Effect) -> int:
	return RunModuleOps.total_value(_state(), effect)

static func filter_unowned_modules(pool : Array[HouseModuleDefinition]) -> Array[HouseModuleDefinition]:
	var result : Array[HouseModuleDefinition] = []
	for module in pool:
		if module and not owns_module(module.module_id):
			result.append(module)
	return result

## Overclocking

static func add_next_combat_bonus_slots(amount : int) -> void:
	_state().next_combat_bonus_slots += amount
	GlobalState.save()

## Returns the bonus and clears it (called once when a combat starts).
static func take_next_combat_bonus_slots() -> int:
	var amount := _state().next_combat_bonus_slots
	_state().next_combat_bonus_slots = 0
	GlobalState.save()
	return amount
```

### b. `levels/run/run_module_ops.gd`

```gdscript
class_name RunModuleOps
extends RefCounted
## House modules: permanent stat changes are applied once when the module is added.

static func owns(state : RunManager, module_id : String) -> bool:
	for module in state.modules:
		if module and module.module_id == module_id:
			return true
	return false

static func add(state : RunManager, module : HouseModuleDefinition) -> bool:
	if module == null or owns(state, module.module_id):
		return false
	state.modules.append(module)
	match module.effect:
		HouseModuleDefinition.Effect.MAX_HP:
			state.max_hp += module.value
			state.current_hp += module.value
		HouseModuleDefinition.Effect.MAX_SLOTS:
			state.max_slots += module.value
		HouseModuleDefinition.Effect.MAX_ENERGY:
			state.max_energy += module.value
		HouseModuleDefinition.Effect.WAVE_ENERGY:
			state.wave_energy += module.value
	return true

static func total_value(state : RunManager, effect : HouseModuleDefinition.Effect) -> int:
	var total := 0
	for module in state.modules:
		if module and module.effect == effect:
			total += module.value
	return total
```

### c. `levels/run/run_lifecycle_ops.gd`

Di `start_new_run` dan `clear`, tambahkan:

```gdscript
	state.modules = []
	state.next_combat_bonus_slots = 0
```

### d. Pasta Termal: `combats/slot_economy.gd`

1. Tambahkan field `var protected_losses : int = 0`.
2. Ganti `lose()`:

```gdscript
## A jukung sank: its slots stay locked until the combat ends, unless Pasta Termal protects it.
func lose(cost : int) -> void:
	if protected_losses > 0:
		protected_losses -= 1
		release(cost)
		return
	used_slots = maxi(0, used_slots - cost)
	max_slots = maxi(0, max_slots - cost)
	slots_changed.emit(used_slots, max_slots)
```

### e. `combat_stage.gd` — `_init_economies()`, cabang `has_active_run()`:

```gdscript
		_slots.initialize(RunManager.get_max_slots() + RunManager.take_next_combat_bonus_slots())
		_slots.protected_losses = RunManager.module_value(HouseModuleDefinition.Effect.THERMAL_PASTE)
```

**Cek:** belum bisa dites lewat Pasar (Fase 6). Tes cepat: di `_ready()` sementara panggil
`RunManager.add_module(load("res://levels/run/modules/nozzle_impor.tres"))` saat run aktif → Slot jadi 7.
Hapus baris tes sebelum commit.

**Commit**
```bash
git add levels/run combats/slot_economy.gd scenes/game_scene/stage/combat_stage.gd
git commit -m "feat(module): house modules change run stats; thermal paste protects one sunk jukung" -m "Fase 5.2"
```

---

## Langkah 5.3 — Tujuh modul

Buat di `levels/run/modules/` (`HouseModuleDefinition`). Harga default 50 (Fase 0, keputusan #9).

| File | Module Id | Display Name | Effect | Value | Description |
|---|---|---|---|---|---|
| `pagar_besi.tres` | `pagar-besi` | Pagar Besi | Max Hp | 5 | HP maksimal rumah lanting +5. |
| `nozzle_impor.tres` | `nozzle-impor` | Nozzle Impor | Max Slots | 2 | Kapasitas +2. |
| `power_supply_unit.tres` | `power-supply-unit` | Power Supply Unit | Max Slots | 4 | Kapasitas +4. |
| `air_conditioner.tres` | `air-conditioner` | Air Conditioner | Max Energy | 2 | Energi maksimal +2. |
| `tandon_air.tres` | `tandon-air` | Tandon Air | Wave Energy | 1 | Mulai tiap gelombang dengan 3 Energi. |
| `recycling_bin.tres` | `recycling-bin` | Tempat Sampah Daur Ulang | Skip Reward Scrap | 5 | +5 Rongsokan setiap melewati hadiah pertarungan. |
| `pasta_termal.tres` | `pasta-termal` | Pasta Termal | Thermal Paste | 1 | Jukung pertama yang karam tiap pertarungan tidak mengunci Kapasitas. |

Masukkan ketujuhnya ke **Module Pool** di `default_run_config.tres`.

**Commit**
```bash
git add levels/run/modules levels/run/default_run_config.tres
git commit -m "feat(content): seven house modules from the data sheet" -m "Fase 5.3"
```
