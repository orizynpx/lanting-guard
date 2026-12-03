class_name ReplaceItemEventEffect
extends EventEffect
## Replaces one item card in the deck with `card`.

@export var card : CardResource

func describe() -> String:
	return "Ganti 1 barang dengan %s" % card.card_name if card else ""
