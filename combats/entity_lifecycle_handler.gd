class_name EntityLifecycleHandler
extends RefCounted

signal player_died
## Emitted just before a destroyed trash is removed (its components are still readable).
signal trash_destroyed(entity_id : int)
## A placed jukung or summoned raft sank (HP reached 0).
signal unit_sunk(entity_id : int)

var _world : ECSWorld
var _player_id : int
var _deck : Deck
var _unit_placement : UnitPlacementService
var _selection : UnitSelectionController
var _slots : SlotEconomy

func _init(
	world : ECSWorld,
	player_id : int,
	deck : Deck,
	unit_placement : UnitPlacementService,
	selection : UnitSelectionController,
	slots : SlotEconomy
) -> void:
	_world = world
	_player_id = player_id
	_deck = deck
	_unit_placement = unit_placement
	_selection = selection
	_slots = slots
	world.entity_died.connect(_on_entity_died)

func _on_entity_died(entity_id : int) -> void:
	if entity_id == _player_id:
		player_died.emit()
		return

	if _world.has_component(entity_id, CurrentFollowerComponent):
		trash_destroyed.emit(entity_id)

	if entity_id in _unit_placement.placed_unit_ids or entity_id in _unit_placement.summoned_ids:
		unit_sunk.emit(entity_id)

	var returned_card := _unit_placement.release_unit(entity_id)
	if returned_card:
		_slots.lose(returned_card.unit_slot_cost)

	_selection.clear_selection_if(entity_id)
	# Sunk jukung and destroyed trash burst into their pixels (a retracted jukung does not).
	var node := _world.get_node(entity_id)
	if node is Node2D:
		ShatterEffect.burst(node)
	_destroy(entity_id)

func retract_unit(entity_id: int) -> void:
	var card := _unit_placement.release_unit(entity_id)
	if card:
		_slots.release(card.unit_slot_cost)
	_selection.clear_selection_if(entity_id)
	_destroy(entity_id)

func _destroy(entity_id : int) -> void:
	var node := _world.get_node(entity_id)
	_world.destroy_entity(entity_id)
	if node and is_instance_valid(node):
		node.queue_free()
