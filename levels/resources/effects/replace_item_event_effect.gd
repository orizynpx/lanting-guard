class_name ReplaceItemEventEffect
extends EventEffect
## Replaces one item card in the deck with `card`.

@export var card : CardResource

func describe() -> String:
	return "Ganti 1 barang dengan %s" % card.card_name if card else ""

func apply() -> void:
	if card == null:
		return
	var deck : Array[CardResource] = RunManager.get_deck().duplicate()
	var item_indexes : Array[int] = []
	for i in deck.size():
		if deck[i].type == CardResource.CardType.ITEM:
			item_indexes.append(i)
	if not item_indexes.is_empty():
		deck.remove_at(item_indexes[randi_range(0, item_indexes.size() - 1)])
	deck.append(card)
	RunManager.set_deck(deck)
