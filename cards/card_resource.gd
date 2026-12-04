class_name CardResource
extends Resource

enum CardType { ITEM, UNIT }
enum TargetMode { SINGLE, AOE_TILE }
enum ProjectileKind { STRAIGHT, LOB }
enum ItemTarget { TILE, TRASH, JUKUNG, PLAYER }

@export var card_name : String = "Card"
@export var card_id : String = ""
@export var type : CardType = CardType.UNIT
@export var texture : Texture2D
@export var description : String = ""
@export var scrap_cost : int = 0
@export var energy_cost : int = 1
@export var shop_price : int = 50
@export var upgraded : bool = false

@export_group("Unit")
@export var unit_scene : PackedScene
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
## Played every time the jukung attacks.
@export var unit_attack_sfx : AudioStream

@export_group("Item")
@export var item_target : ItemTarget = ItemTarget.TRASH
@export var item_effect : ItemEffect
## Played when the item is used (its effect applied).
@export var item_sfx : AudioStream

func is_unique() -> bool:
	return type == CardType.UNIT
