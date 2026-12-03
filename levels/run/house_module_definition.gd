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
