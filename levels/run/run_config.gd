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

@export_group("Content pools")
@export var stages : Array[CombatStageDefinition] = []
## Item cards offered after a Pencemaran and at the Pasar.
@export var item_pool : Array[CardResource] = []
## Jukung blueprints offered after a Pencemaran Besar and at the Pasar.
@export var jukung_pool : Array[CardResource] = []
@export var module_pool : Array[HouseModuleDefinition] = []
@export var event_pool : Array[EventResource] = []
