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

@export_group("Item queue")
## Item cards at the front of the queue that can be played (Clash Royale style); the rest are shaded.
@export_range(1, 4) var item_queue_ready_cards : int = 2
## Seconds a card waits after moving into a playable spot before it can be played.
@export_range(0.0, 10.0, 0.1, "suffix:s") var item_queue_wait_seconds : float = 2.0

@export_group("Content pools")
@export var stages : Array[CombatStageDefinition] = []
## Item cards offered after a Pencemaran and at the Pasar.
@export var item_pool : Array[CardResource] = []
## Jukung blueprints offered after a Pencemaran Besar and at the Pasar.
@export var jukung_pool : Array[CardResource] = []
@export var module_pool : Array[HouseModuleDefinition] = []
@export var event_pool : Array[EventResource] = []
