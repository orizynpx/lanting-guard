class_name CombatSfx
extends RefCounted
## Combat sound effects that are not tied to one card or trash kind: trash hits and destruction
## (each trash kind has its own sounds in its TrashDefinition), jukung hits, sinking and placing,
## and the house being hit. Unit attacks play from GridAttackSystem, items from CardPlayController.

const JUKUNG_PLACED : AudioStream = preload("res://assets/audio/sfx/LG_Splash.mp3")
const JUKUNG_HIT : AudioStream = preload("res://assets/audio/sfx/LG_Wood.mp3")
const JUKUNG_SUNK : AudioStream = preload("res://assets/audio/sfx/LG_WoodDestroy.mp3")
const HOUSE_HIT : AudioStream = preload("res://assets/audio/sfx/LG_Wood.mp3")

var _world : ECSWorld
var _player_id : int

func _init(world : ECSWorld, player_id : int, lifecycle : EntityLifecycleHandler, card_play : CardPlayController) -> void:
	_world = world
	_player_id = player_id
	world.entity_damaged.connect(_on_entity_damaged)
	lifecycle.trash_destroyed.connect(_on_trash_destroyed)
	lifecycle.unit_sunk.connect(func(_id : int) -> void: Sfx.play(JUKUNG_SUNK))
	card_play.unit_placed.connect(func(_id : int, _card : CardResource) -> void: Sfx.play(JUKUNG_PLACED))

func _on_entity_damaged(entity_id : int, _amount : int) -> void:
	var health : HealthComponent = _world.get_component(entity_id, HealthComponent)
	if health == null or health.current <= 0:
		return # the destroy / sink sound plays instead
	if entity_id == _player_id:
		Sfx.play(HOUSE_HIT)
	elif _world.has_component(entity_id, CurrentFollowerComponent):
		var definition := _definition(entity_id)
		if definition:
			Sfx.play(definition.hit_sfx)
	elif _world.has_component(entity_id, GridAttackComponent):
		Sfx.play(JUKUNG_HIT, -4.0)

func _on_trash_destroyed(entity_id : int) -> void:
	var definition := _definition(entity_id)
	if definition:
		Sfx.play(definition.destroy_sfx)

func _definition(entity_id : int) -> TrashDefinition:
	var node := _world.get_node(entity_id) as EnemyEntity
	return node.definition if node else null
