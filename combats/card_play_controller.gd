class_name CardPlayController
extends RefCounted
## Plays a card dropped on the river: jukung cards place a jukung (preparation), item cards apply
## their effect to a target (during a wave). Dayung needs a second tap for the destination tile.

signal unit_placed(entity_id : int, card : CardResource)
## A two-step item is waiting for its destination; `offsets` are relative to `origin_cell`.
signal destination_requested(origin_cell : Vector2i, offsets : Array[Vector2i])
signal destination_finished

var _phase_controller : CombatPhaseController
var _unit_placement : UnitPlacementService
var _world : ECSWorld
var _hand_ui : HandUI
var _drop_zone : DropZoneValidator
var _scrap : ScrapEconomy
var _energy : EnergyEconomy
var _slots : SlotEconomy
var _grid : RiverGrid
var _parent : Node

var _pending_card : CardResource
var _pending_card_ui : CardUI
var _pending_context : ItemContext
## Feedback animations for item effects (set by the combat stage).
var fx : ItemFx

func _init(
	phase_controller : CombatPhaseController,
	unit_placement : UnitPlacementService,
	world : ECSWorld,
	hand_ui : HandUI,
	drop_zone : DropZoneValidator,
	scrap : ScrapEconomy,
	energy : EnergyEconomy,
	slots : SlotEconomy,
	grid : RiverGrid,
	parent : Node
) -> void:
	_phase_controller = phase_controller
	_unit_placement = unit_placement
	_world = world
	_hand_ui = hand_ui
	_drop_zone = drop_zone
	_scrap = scrap
	_energy = energy
	_slots = slots
	_grid = grid
	_parent = parent

func handle_play(card : CardResource, drop_position : Vector2, card_ui : CardUI) -> void:
	if not _drop_zone.is_within_battlefield(drop_position):
		_hand_ui.cancel_play(card_ui)
		return
	if card.type == CardResource.CardType.UNIT:
		_play_unit(card, drop_position, card_ui)
	else:
		_play_item(card, drop_position, card_ui)

func has_pending() -> bool:
	return _pending_card != null

## Second tap of a two-step item (Dayung). Any tap resolves it: a valid tile plays the card,
## anything else cancels it.
func handle_pending_press(world_pos : Vector2) -> void:
	var card := _pending_card
	var card_ui := _pending_card_ui
	var context := _pending_context
	_clear_pending()
	context.position = world_pos
	context.cell = _grid.world_to_cell(world_pos)
	if _phase_controller.is_combat() and _energy.can_afford(card.energy_cost) and card.item_effect.apply(context):
		_energy.spend(card.energy_cost)
		Sfx.play(card.item_sfx)
		_hand_ui.confirm_play(card_ui)

func cancel_pending() -> void:
	_clear_pending()

func _play_unit(card : CardResource, drop_position : Vector2, card_ui : CardUI) -> void:
	if not _phase_controller.is_preparation() or not _scrap.can_afford(card.scrap_cost) or not _slots.can_afford(card.unit_slot_cost):
		_hand_ui.cancel_play(card_ui)
		return
	var entity_id := _unit_placement.place_unit(card, drop_position)
	if entity_id == -1:
		_hand_ui.cancel_play(card_ui)
		return
	_scrap.spend(card.scrap_cost)
	_slots.occupy(card.unit_slot_cost)
	unit_placed.emit(entity_id, card)
	_hand_ui.confirm_play(card_ui)

func _play_item(card : CardResource, drop_position : Vector2, card_ui : CardUI) -> void:
	if not _phase_controller.is_combat() or card.item_effect == null or not _energy.can_afford(card.energy_cost):
		_hand_ui.cancel_play(card_ui)
		return
	var context := ItemTargeting.build(card, drop_position, _world, _grid, _energy, _unit_placement, _parent)
	if context:
		context.fx = fx
	if context == null:
		_hand_ui.cancel_play(card_ui)
		return
	if card.item_effect.needs_destination():
		var offsets := card.item_effect.destination_offsets(context)
		_hand_ui.cancel_play(card_ui)
		if offsets.is_empty():
			return
		card_ui.set_playable(false)
		_pending_card = card
		_pending_card_ui = card_ui
		_pending_context = context
		var grid_pos : GridPositionComponent = _world.get_component(context.target_id, GridPositionComponent)
		destination_requested.emit(grid_pos.cell, offsets)
		return
	if not card.item_effect.apply(context):
		_hand_ui.cancel_play(card_ui)
		return
	_energy.spend(card.energy_cost)
	Sfx.play(card.item_sfx)
	_hand_ui.confirm_play(card_ui)

func _clear_pending() -> void:
	if _pending_card_ui and is_instance_valid(_pending_card_ui):
		_pending_card_ui.set_playable(true)
	_pending_card = null
	_pending_card_ui = null
	_pending_context = null
	destination_finished.emit()
