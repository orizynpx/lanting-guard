class_name ReplaceItemEventEffect
extends EventEffect
## Gives the item `card`, like a battle reward: with free item room it is simply added; with a
## full item deck the player picks which owned item it replaces (the event opens ItemReplaceScreen
## and calls apply_replacing with the choice).

@export var card : CardResource

func describe() -> String:
	if card == null:
		return ""
	if RunManager.has_active_run() and RunManager.is_item_deck_full():
		return "Ganti 1 barang dengan %s" % card.card_name
	return "Dapat %s" % card.card_name

## True when applying needs the player to choose an item to give up first.
func needs_choice() -> bool:
	return card != null and RunManager.is_item_deck_full() and not RunManager.get_item_cards().is_empty()

## Without a choice (room left in the item deck): adds the card.
func apply() -> void:
	apply_replacing(null)

## Replaces `old_card` with `card`, or adds `card` when `old_card` is null.
func apply_replacing(old_card : CardResource) -> void:
	if card == null:
		return
	if old_card and RunManager.replace_card(old_card, card):
		return
	RunManager.add_card(card)
