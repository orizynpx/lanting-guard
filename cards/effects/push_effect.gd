class_name PushEffect
extends ItemEffect
## Ububan: pushes a trash back (to the right).

@export var tiles : int = 2

func describe() -> String:
	return "Dorong %d tile" % tiles

# PullEffect
func apply(context : ItemContext) -> bool:
	if context.target_id == -1:
		return false
	return TrashMoveOps.shift(context.world, context.grid, context.target_id, -tiles)
