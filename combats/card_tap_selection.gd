class_name CardTapSelection
extends RefCounted
## Tap-to-select for hand cards: a drag that barely moves selects the card instead of playing it.
## The next tap on the river plays the selected card there.

signal selection_changed(card : CardResource)

## Screen pixels; below this a drag counts as a tap.
const TAP_DISTANCE : float = 12.0
const HIGHLIGHT := Color(1.0, 1.0, 0.55)

var _drag_start : Vector2
var _card : CardResource
var _card_ui : CardUI

func drag_started(global_position : Vector2) -> void:
	_drag_start = global_position

func is_tap(global_position : Vector2) -> bool:
	return _drag_start.distance_to(global_position) < TAP_DISTANCE

## Tapping the selected card again clears the selection.
func toggle(card : CardResource, card_ui : CardUI) -> void:
	if _card_ui == card_ui:
		clear()
		return
	clear()
	_card = card
	_card_ui = card_ui
	if is_instance_valid(_card_ui):
		_card_ui.modulate = HIGHLIGHT
	selection_changed.emit(_card)

func clear() -> void:
	if is_instance_valid(_card_ui):
		_card_ui.modulate = Color.WHITE
	var had_card := _card != null
	_card = null
	_card_ui = null
	if had_card:
		selection_changed.emit(null)

func has_selection() -> bool:
	return _card != null and is_instance_valid(_card_ui)

func card() -> CardResource:
	return _card

func card_ui() -> CardUI:
	return _card_ui
