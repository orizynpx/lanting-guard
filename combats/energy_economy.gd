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

func can_afford(amount : int) -> bool:
	return energy >= amount

func spend(amount : int) -> bool:
	if not can_afford(amount):
		return false
	energy -= amount
	energy_changed.emit(energy, max_energy)
	return true

## Jamu: Energi regenerates at `multiplier` speed for `seconds`.
func slow_regen(multiplier : float, seconds : float) -> void:
	_regen_multiplier = multiplier
	_regen_multiplier_seconds = maxf(_regen_multiplier_seconds, seconds)

## Adds Energi up to the maximum (used by item effects in Fase 4).
func gain(amount : int) -> void:
	energy = mini(max_energy, energy + amount)
	energy_changed.emit(energy, max_energy)
