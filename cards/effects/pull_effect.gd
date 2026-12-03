class_name PullEffect
extends ItemEffect
## Kait Tarik Tambang: pulls a trash one tile closer (to the left).

@export var tiles : int = 1

func describe() -> String:
	return "Tarik %d tile" % tiles

func apply(context : ItemContext) -> bool:
	if context.target_id == -1:
		return false
	return TrashMoveOps.shift(context.world, context.grid, context.target_id, -tiles)
