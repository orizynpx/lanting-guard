class_name ShieldEffect
extends ItemEffect
## Dapra: +HP for a while and survives one fatal hit with 1 HP.

@export var bonus_hp : int = 2
@export var seconds : float = 6.0

func describe() -> String:
	return "+%d HP, cegah karam" % bonus_hp
