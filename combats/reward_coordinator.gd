class_name RewardCoordinator
extends RefCounted
## Picks the reward card for a won combat and saves the deck when the reward screen closes.

signal victory_confirmed(next_level_path : String)

var _reward_phase : RewardPhase
var _deck : Deck
var _next_level_path : String

func _init(reward_phase : RewardPhase, deck : Deck, next_level_path : String) -> void:
	_reward_phase = reward_phase
	_deck = deck
	_next_level_path = next_level_path
	_reward_phase.card_taken.connect(_on_card_taken)
	_reward_phase.skipped.connect(_on_skipped)
	_reward_phase.closed.connect(_on_closed)

## category: CombatStageDefinition.Category of the node that was won.
func show_victory_reward(category : int, scrap_gained : int) -> void:
	_reward_phase.owned_items = RunDeckOps.item_cards(_deck.get_all_cards())
	_reward_phase.show_offer("Pencemaran Dibersihkan!", scrap_gained, _pick_card(category))

func _pick_card(category : int) -> CardResource:
	var config := RunManager.get_config()
	var pool : Array[CardResource] = []
	if category == CombatStageDefinition.Category.PENCEMARAN_BESAR:
		pool = RunManager.filter_ownable_cards(config.jukung_pool)
	else:
		pool = config.item_pool.duplicate()
	if pool.is_empty():
		return null
	return pool[randi_range(0, pool.size() - 1)]

var _given_up : Array[CardResource] = []

func _on_card_taken(card : CardResource, replaced_card : CardResource) -> void:
	_deck.add_card(card)
	if replaced_card:
		_given_up.append(replaced_card)

## Recycling Bin: scrap for skipping a reward.
func _on_skipped() -> void:
	var bonus := RunManager.module_value(HouseModuleDefinition.Effect.SKIP_REWARD_SCRAP)
	if bonus > 0:
		RunManager.add_scrap(bonus)

func _on_closed() -> void:
	if RunManager.has_active_run():
		var cards := _deck.get_all_cards()
		for card in _given_up:
			var index := cards.find(card)
			if index != -1:
				cards.remove_at(index)
		RunManager.set_deck(cards)
	victory_confirmed.emit(_next_level_path)
