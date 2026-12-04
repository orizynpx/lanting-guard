class_name ItemEffect
extends Resource
## Base class for what an item card does (sheet "Barang"). Subclasses hold the sheet's numbers;
## Fase 4 adds the behaviour.

## Short text shown on the card, e.g. "Stun 4 dtk".
func describe() -> String:
	return ""

## Pop of the item art and an impact ring at `pos` (no-op without fx).
static func play_pop(context : ItemContext, pos : Vector2, ring_color : Color = Color.WHITE) -> void:
	if context.fx:
		context.fx.item_pop(pos, context.card.texture if context.card else null, ring_color)

## Does the effect. Returns false if the target is not valid (the card goes back to the hand and no
## Energi is spent).
func apply(_context : ItemContext) -> bool:
	return false

## True for effects that need a second tap (Dayung: pick a jukung, then a tile).
func needs_destination() -> bool:
	return false

## Offsets around the target the player may choose from in the second tap.
func destination_offsets(_context : ItemContext) -> Array[Vector2i]:
	return []
