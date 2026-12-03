class_name StunEffect
extends ItemEffect
## Lunta: the trash cannot move.

@export var seconds : float = 4.0

func describe() -> String:
	return "Stun %d dtk" % int(seconds)

func apply(context : ItemContext) -> bool:
	if context.target_id == -1:
		return false
	StunSystem.apply(context.world, context.target_id, seconds)
	return true
