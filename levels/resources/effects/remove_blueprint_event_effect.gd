class_name RemoveBlueprintEventEffect
extends EventEffect
## Removes one jukung blueprint from the deck.

func describe() -> String:
	return "Buang 1 cetak biru jukung"

func can_apply() -> bool:
	return _unit_indexes().size() >= 2

func apply() -> void:
	var indexes := _unit_indexes()
	if indexes.size() < 2:
		return
	var deck : Array[CardResource] = RunManager.get_deck().duplicate()
	deck.remove_at(indexes[randi_range(0, indexes.size() - 1)])
	RunManager.set_deck(deck)

func _unit_indexes() -> Array[int]:
	var result : Array[int] = []
	var deck := RunManager.get_deck()
	for i in deck.size():
		if deck[i].type == CardResource.CardType.UNIT:
			result.append(i)
	return result
