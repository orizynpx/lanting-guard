class_name StunEffect
extends ItemEffect
## Lunta: the trash cannot move.

@export var seconds : float = 4.0

func describe() -> String:
	return "Stun %d dtk" % int(seconds)
