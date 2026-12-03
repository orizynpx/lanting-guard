class_name RunManager
extends Resource

const STATE_NAME : String = "RunManager"
const FILE_PATH : String = "res://levels/run/run_manager.gd"
const DEFAULT_CONFIG_PATH : String = "res://levels/run/default_run_config.tres"

@export var in_progress : bool = false
@export var config_path : String = ""
@export var current_hp : int = 0
@export var max_hp : int = 0
@export var scrap : int = 0
@export var deck : Array[CardResource] = []
@export var max_energy : int = 4
@export var wave_energy : int = 2
@export var energy_regen_seconds : float = 4.0
@export var max_slots : int = 5
@export var modules : Array[HouseModuleDefinition] = []
## Dermaga Overclocking: extra Slot Jukung for the next combat only.
@export var next_combat_bonus_slots : int = 0

@export var map_data : Dictionary = {}
@export var current_node_id : String = ""
@export var visited_node_ids : Array = []
@export var floor_index : int = 0
@export var map_seed : int = 0
## True from entering a map node until it is finished (back on the map). Leaving to the main menu
## in between keeps it true, so Continue re-enters that node instead of skipping it.
@export var node_in_progress : bool = false
## Run values when the node was entered; restored when the node is re-entered via Continue.
@export var node_entry_snapshot : Dictionary = {}

static func _state() -> RunManager:
	return GlobalState.get_or_create_state(STATE_NAME, FILE_PATH)

## Run Lifecycle

static func has_active_run() -> bool:
	return GlobalState.has_state(STATE_NAME) and _state().in_progress

## Starts a run from `config` and generates its map.
static func start_new_run(config : RunConfig, run_seed : int = -1) -> void:
	RunLifecycleOps.start_new_run(_state(), config, run_seed)
	GlobalState.save()

static func end_run() -> void:
	RunLifecycleOps.end(_state())
	GlobalState.save()

static func clear_run() -> void:
	RunLifecycleOps.clear(_state())
	GlobalState.save()

## Health

static func get_hp() -> int:
	return _state().current_hp

static func get_max_hp() -> int:
	return _state().max_hp

static func sync_hp(current : int, max_hp_value : int) -> void:
	RunHealthOps.sync(_state(), current, max_hp_value)
	GlobalState.save()

static func apply_damage(amount : int) -> int:
	var result := RunHealthOps.apply_damage(_state(), amount)
	GlobalState.save()
	return result

static func heal(amount : int) -> int:
	var result := RunHealthOps.heal(_state(), amount)
	GlobalState.save()
	return result

static func is_alive() -> bool:
	return RunHealthOps.is_alive(_state())

## Scrap

static func get_scrap() -> int:
	return _state().scrap

static func add_scrap(amount : int) -> void:
	RunScrapOps.add(_state(), amount)
	GlobalState.save()

static func spend_scrap(amount : int) -> bool:
	var result := RunScrapOps.spend(_state(), amount)
	GlobalState.save()
	return result

## Combat stats

static func get_max_energy() -> int:
	return _state().max_energy

static func get_wave_energy() -> int:
	return _state().wave_energy

static func get_energy_regen_seconds() -> float:
	return _state().energy_regen_seconds

static func get_max_slots() -> int:
	return _state().max_slots

## House modules

static func get_modules() -> Array[HouseModuleDefinition]:
	return _state().modules

static func owns_module(module_id : String) -> bool:
	return RunModuleOps.owns(_state(), module_id)

static func add_module(module : HouseModuleDefinition) -> bool:
	var result := RunModuleOps.add(_state(), module)
	if result:
		GlobalState.save()
	return result

## Sum of `value` of every owned module with this effect (0 if none).
static func module_value(effect : HouseModuleDefinition.Effect) -> int:
	return RunModuleOps.total_value(_state(), effect)

static func filter_unowned_modules(pool : Array[HouseModuleDefinition]) -> Array[HouseModuleDefinition]:
	var result : Array[HouseModuleDefinition] = []
	for module in pool:
		if module and not owns_module(module.module_id):
			result.append(module)
	return result

## Overclocking

static func add_next_combat_bonus_slots(amount : int) -> void:
	_state().next_combat_bonus_slots += amount
	GlobalState.save()

## Returns the bonus and clears it (called once when a combat starts).
static func take_next_combat_bonus_slots() -> int:
	var amount := _state().next_combat_bonus_slots
	_state().next_combat_bonus_slots = 0
	GlobalState.save()
	return amount

## Deck

static func get_deck() -> Array[CardResource]:
	return _state().deck

static func set_deck(cards : Array[CardResource]) -> void:
	RunDeckOps.set_deck(_state(), cards)
	GlobalState.save()

static func add_card(card : CardResource) -> bool:
	var result := RunDeckOps.add_card(_state(), card)
	if result:
		GlobalState.save()
	return result

## Swaps one copy of an owned item card for `new_card` (the 4-item limit, see RunDeckOps.MAX_ITEM_CARDS).
static func replace_card(old_card : CardResource, new_card : CardResource) -> bool:
	var result := RunDeckOps.replace_card(_state(), old_card, new_card)
	if result:
		GlobalState.save()
	return result

static func get_item_cards() -> Array[CardResource]:
	return RunDeckOps.item_cards(_state().deck)

static func is_item_deck_full() -> bool:
	return RunDeckOps.item_count(_state().deck) >= RunDeckOps.MAX_ITEM_CARDS

static func can_add_card(card : CardResource) -> bool:
	return RunDeckOps.can_add_card(_state(), card)

static func owns_unit_card(card_id : String) -> bool:
	return RunDeckOps.owns_unit_card(_state(), card_id)

static func filter_ownable_cards(pool : Array[CardResource]) -> Array[CardResource]:
	var result : Array[CardResource] = []
	for card in pool:
		if can_add_card(card):
			result.append(card)
	return result

## Map progress

## The RunConfig this run started from (pools for rewards, shop and events).
static func get_config() -> RunConfig:
	var path := _state().config_path
	return load(path if not path.is_empty() else DEFAULT_CONFIG_PATH)

## The map node the player is on (empty if none).
static func get_current_node() -> Dictionary:
	return _state().map_data.get("nodes", {}).get(_state().current_node_id, {})

static func get_map_data() -> Dictionary:
	return _state().map_data

static func set_map_data(data : Dictionary) -> void:
	_state().map_data = data
	GlobalState.save()

static func get_current_node_id() -> String:
	return _state().current_node_id

static func set_current_node_id(node_id : String) -> void:
	RunMapProgressOps.set_current_node_id(_state(), node_id)
	GlobalState.save()

## Enters a map node: marks it current and in progress, and remembers the run values to resume from.
static func enter_node(node_id : String) -> void:
	var state := _state()
	RunMapProgressOps.set_current_node_id(state, node_id)
	state.node_in_progress = true
	state.node_entry_snapshot = RunMapProgressOps.snapshot(state)
	GlobalState.save()

## The current node is done (the player is back on the map).
static func complete_current_node() -> void:
	var state := _state()
	state.node_in_progress = false
	state.node_entry_snapshot = {}
	GlobalState.save()

static func is_node_in_progress() -> bool:
	return has_active_run() and _state().node_in_progress

## Puts the run back as it was when the unfinished node was entered (Continue after leaving mid-node).
static func restore_node_entry() -> void:
	RunMapProgressOps.restore(_state(), _state().node_entry_snapshot)
	GlobalState.save()

static func get_visited_node_ids() -> Array:
	return _state().visited_node_ids

static func get_floor_index() -> int:
	return _state().floor_index

static func set_floor_index(value : int) -> void:
	_state().floor_index = value
	GlobalState.save()

static func get_map_seed() -> int:
	return _state().map_seed
