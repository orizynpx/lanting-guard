class_name HandUI
extends VBoxContainer
## Cards of the combat panel, stacked top to bottom.
## - Jukung blueprints (preparation): all shown; a played blueprint stays (one blueprint, many jukung).
## - Item queue (combat), like Clash Royale: the first `ready_cards` places are the hand, the rest of
##   the item cards wait in line below it (greyed). Playing a hand card leaves its place empty; the
##   next card in line charges IN ITS OWN PLACE for `wait_seconds` (game time), then moves up into
##   the empty place, and the played card rejoins the back of the line.

signal card_play_requested(card : CardResource, drop_global_position : Vector2, card_ui : CardUI)
signal card_drag_started(card : CardResource, global_position : Vector2)
signal card_drag_updated(card : CardResource, global_position : Vector2)
signal card_drag_ended(card : CardResource)

@export var card_ui_scene : PackedScene
## Item queue tuning (combat_stage copies the run's RunConfig values in here).
@export var ready_cards : int = 2
@export var wait_seconds : float = 2.0

const CARD_SIZE := Vector2(160, 90)

var deck : Deck
var drag_layer : Node = null
var _unit_card_uis : Array[CardUI] = []
## Hand places: a CardUI, or null while the place waits for the next card.
var _slots : Array = []
var _slot_placeholders : Array[Control] = []
## Item cards waiting in line, front first.
var _line : Array[CardUI] = []
## Played cards on their way back: { "slot": int, "card": CardUI, "left": float }, oldest first.
var _cooldowns : Array[Dictionary] = []
var _items_active : bool = false
## Energi held (with the fraction regenerating), fed in every frame by the stage.
var _energy : float = INF
## Whole Energi that can be spent right now.
var _energy_whole : int = 1 << 30

func setup(new_deck : Deck, new_drag_layer : Node = null) -> void:
	deck = new_deck
	drag_layer = new_drag_layer
	for card in deck.get_unit_pool():
		_unit_card_uis.append(create_card_ui(card))
	var items := deck.take_all(CardResource.CardType.ITEM)
	items.shuffle()
	for i in ready_cards:
		var placeholder := Control.new()
		placeholder.custom_minimum_size = CARD_SIZE
		placeholder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		placeholder.visible = false
		add_child(placeholder)
		_slot_placeholders.append(placeholder)
		_slots.append(null)
	for card in items:
		var ui := create_card_ui(card)
		ui.visible = false
		_line.append(ui)
	for i in ready_cards:
		if not _line.is_empty():
			_slots[i] = _line.pop_front()
	_refresh()

func create_card_ui(card : CardResource) -> CardUI:
	var ui : CardUI = card_ui_scene.instantiate()
	add_child(ui)
	ui.setup(card)
	ui.drag_layer = drag_layer
	ui.drag_started.connect(_on_card_drag_started)
	ui.drag_updated.connect(_on_card_drag_updated)
	ui.drag_ended.connect(_on_card_drag_ended)
	return ui

func _process(delta : float) -> void:
	if not _items_active or _cooldowns.is_empty():
		return
	for cooldown in _cooldowns:
		cooldown["left"] = maxf(0.0, cooldown["left"] - delta)
	var arrived : Array[CardUI] = []
	while not _cooldowns.is_empty() and _cooldowns[0]["left"] <= 0.0:
		var card := _finish_cooldown(_cooldowns.pop_front())
		if card:
			arrived.append(card)
	_refresh()
	# A card that moves up from the line pops; if Energi is short it pops later, once affordable.
	for card in arrived:
		if card.is_affordable():
			card.pop_ready()

## The next card in line moves up into the emptied place; the played card goes to the back.
## Returns the card that moved into the place.
func _finish_cooldown(cooldown : Dictionary) -> CardUI:
	_line.append(cooldown["card"])
	var card : CardUI = _line.pop_front()
	_slots[cooldown["slot"]] = card
	return card

## Hand cards show whether the Energi covers their cost (combat_stage calls this every frame).
func set_energy(energy : float, whole : int) -> void:
	_energy = energy
	_energy_whole = whole
	for card in _slots:
		if card:
			_apply_energy(card)

func _apply_energy(card : CardUI) -> void:
	var cost := card.card.energy_cost
	if cost <= 0 or _energy_whole >= cost:
		card.set_energy_ratio(1.0)
	else:
		card.set_energy_ratio(minf(_energy / float(cost), 0.99))

## Kept for the stage's phase logic: the queue never draws.
func refill_hand() -> void:
	pass

func _on_card_drag_started(card_ui : CardUI, pointer_position : Vector2) -> void:
	card_drag_started.emit(card_ui.card, pointer_position)

func _on_card_drag_updated(card_ui : CardUI, pointer_position : Vector2) -> void:
	card_drag_updated.emit(card_ui.card, pointer_position)

func _on_card_drag_ended(card_ui : CardUI, drop_global_position : Vector2) -> void:
	card_drag_ended.emit(card_ui.card)
	card_play_requested.emit(card_ui.card, drop_global_position, card_ui)

func confirm_play(card_ui : CardUI) -> void:
	card_ui.return_to_hand()
	var slot := _slots.find(card_ui)
	if slot != -1:
		_slots[slot] = null
		var cooldown := { "slot": slot, "card": card_ui, "left": wait_seconds }
		if wait_seconds <= 0.0:
			_finish_cooldown(cooldown)
		else:
			_cooldowns.append(cooldown)
	_refresh()

func cancel_play(card_ui : CardUI) -> void:
	card_ui.return_to_hand()
	_refresh()

## Orders the children (blueprints, hand places, line) and sets every card's look.
func _refresh() -> void:
	var cooling : Array = _cooldowns.map(func(c : Dictionary) -> CardUI: return c["card"])
	var order : Array[Control] = []
	order.append_array(_unit_card_uis)
	for i in _slots.size():
		var card : CardUI = _slots[i]
		order.append(card if card else _slot_placeholders[i])
		_slot_placeholders[i].visible = _items_active and card == null
		if card:
			card.visible = _items_active
			card.set_wait(0.0)
			card.set_playable(_items_active)
			_apply_energy(card)
	for i in _line.size():
		var card := _line[i]
		order.append(card)
		card.visible = _items_active
		card.set_playable(false)
		card.set_energy_ratio(1.0)
		# The first cards in line charge for the empty places, oldest wait first.
		if i < _cooldowns.size() and wait_seconds > 0.0:
			card.set_wait(_cooldowns[i]["left"] / wait_seconds)
		else:
			card.set_wait(0.0)
	for card in cooling:
		(card as CardUI).visible = false
		order.append(card)
	var index := 0
	for node in order:
		if is_instance_valid(node) and node.get_parent() == self:
			move_child(node, index)
			index += 1

## Shows the face of the panel for a phase type (UNIT = preparation, ITEM = combat).
func show_type(type : int) -> void:
	_items_active = type == CardResource.CardType.ITEM
	for ui in _unit_card_uis:
		ui.visible = not _items_active
		ui.set_playable(not _items_active)
	_refresh()

## Compatibility with the stage: playable type follows the shown face.
func set_playable_type(type : int) -> void:
	show_type(type)

## Cards held by the panel that are no longer in the deck's piles (every item card).
func get_cards_in_hand() -> Array[CardResource]:
	var result : Array[CardResource] = []
	for card in _slots:
		if card:
			result.append((card as CardUI).card)
	for ui in _line:
		result.append(ui.card)
	for cooldown in _cooldowns:
		result.append((cooldown["card"] as CardUI).card)
	return result
