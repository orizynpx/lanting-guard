class_name EnergyEconomy
extends RefCounted
## Energi for item cards, filled like elixir in Clash Royale. GDD: max 4, +1 every 4 seconds,
## 2 at the start of each wave, nothing carried over to the next wave. Values come from the run.
##
## Overflow (Luapan): while the bar is full, regeneration keeps going into an outer bar worth
## OVERFLOW_CAPACITY Energi. Half full: +1 Slot Jukung, full: +2 more (+3 in total) until the combat
## (the whole map node) ends; after that the outer bar stays full and stops filling. Overflow Energi
## is never spendable, and spending Energi empties the overflow (it starts over once the bar is full
## again; bonuses already earned are kept). Overflow progress is kept between waves.

signal energy_changed(current : int, max_energy : int)
## Extra Slot Jukung granted by the overflow (1 at half, 2 more when full).
signal overflow_bonus_slots(amount : int)

const DEFAULT_MAX_ENERGY : int = 4
const DEFAULT_WAVE_ENERGY : int = 2
const DEFAULT_REGEN_INTERVAL_SECONDS : float = 4.0
const OVERFLOW_CAPACITY : float = 4.0
const OVERFLOW_HALF_BONUS : int = 1
const OVERFLOW_FULL_BONUS : int = 2

enum OverflowState { AVAILABLE, HALF_GRANTED, DONE }

## Overflow in Energi units, 0..OVERFLOW_CAPACITY.
var overflow : float = 0.0
var _overflow_state : int = OverflowState.AVAILABLE

var max_energy : int = DEFAULT_MAX_ENERGY
var wave_energy : int = DEFAULT_WAVE_ENERGY
var regen_interval_seconds : float = DEFAULT_REGEN_INTERVAL_SECONDS
var energy : int = 0

var _regenerating : bool = false
var _regen_accumulator : float = 0.0
var _regen_multiplier : float = 1.0
var _regen_multiplier_seconds : float = 0.0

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
	overflow = 0.0
	_overflow_state = OverflowState.AVAILABLE
	energy_changed.emit(energy, max_energy)

## Called when a wave starts: Energi resets to the wave's starting amount.
func begin_phase() -> void:
	energy = mini(wave_energy, max_energy)
	_regen_accumulator = 0.0
	_regenerating = true
	energy_changed.emit(energy, max_energy)

## Called when a wave ends: leftover Energi is not carried over (the overflow is).
func end_phase() -> void:
	_regenerating = false
	_regen_accumulator = 0.0
	energy = 0
	energy_changed.emit(energy, max_energy)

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
		if energy >= max_energy:
			_regen_accumulator = 0.0
		return
	_process_overflow(step)

func _process_overflow(step : float) -> void:
	if _overflow_state == OverflowState.DONE:
		return
	overflow = minf(OVERFLOW_CAPACITY, overflow + step / regen_interval_seconds)
	if overflow >= OVERFLOW_CAPACITY * 0.5 and _overflow_state == OverflowState.AVAILABLE:
		_overflow_state = OverflowState.HALF_GRANTED
		overflow_bonus_slots.emit(OVERFLOW_HALF_BONUS)
	if overflow >= OVERFLOW_CAPACITY:
		_overflow_state = OverflowState.DONE
		overflow_bonus_slots.emit(OVERFLOW_FULL_BONUS)

## Energi including the part of the next point being filled (for the bar), 0..max_energy.
func progress() -> float:
	if not _regenerating or energy >= max_energy:
		return float(energy)
	return minf(float(max_energy), energy + _regen_accumulator / regen_interval_seconds)

func overflow_done() -> bool:
	return _overflow_state == OverflowState.DONE

func is_regenerating() -> bool:
	return _regenerating

func can_afford(amount : int) -> bool:
	return energy >= amount

## Spends regular Energi; an unfinished overflow starts over from empty.
func spend(amount : int) -> bool:
	if not can_afford(amount):
		return false
	energy -= amount
	energy_changed.emit(energy, max_energy)
	if amount > 0 and _overflow_state != OverflowState.DONE:
		overflow = 0.0
	return true

## True while Jamu slows the regeneration (the Energi bar is dimmed).
func is_regen_slowed() -> bool:
	return _regen_multiplier_seconds > 0.0

## Jamu: Energi regenerates at `multiplier` speed for `seconds`.
func slow_regen(multiplier : float, seconds : float) -> void:
	_regen_multiplier = multiplier
	_regen_multiplier_seconds = maxf(_regen_multiplier_seconds, seconds)

## Adds Energi up to the maximum (item effects).
func gain(amount : int) -> void:
	energy = mini(max_energy, energy + amount)
	energy_changed.emit(energy, max_energy)
