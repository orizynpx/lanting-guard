class_name SwapRandomItemEventEffect
extends EventEffect
## Swaps a random item card for a different random item.

func describe() -> String:
	return "Tukar 1 barang acak"

func can_apply() -> bool:
	return not _candidates().is_empty()

func apply() -> void:
	var candidates := _candidates()
	if candidates.is_empty():
		return
	var deck : Array[CardResource] = RunManager.get_deck().duplicate()
	var item_indexes : Array[int] = []
	for i in deck.size():
		if deck[i].type == CardResource.CardType.ITEM:
			item_indexes.append(i)
	if not item_indexes.is_empty():
		deck.remove_at(item_indexes[randi_range(0, item_indexes.size() - 1)])
	deck.append(candidates[randi_range(0, candidates.size() - 1)])
	RunManager.set_deck(deck)

func _candidates() -> Array[CardResource]:
	var owned := {}
	for card in RunManager.get_deck():
		owned[card.card_id] = true
	var result : Array[CardResource] = []
	for card in RunManager.get_config().item_pool:
		if card and not owned.has(card.card_id):
			result.append(card)
	return result
