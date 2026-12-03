class_name HpEventEffect
extends EventEffect
## Changes the house HP.

@export var amount : int = 0

func describe() -> String:
	return "%+d HP" % amount

func apply() -> void:
	if amount > 0:
		RunManager.heal(amount)
	elif amount < 0:
		RunManager.apply_damage(mini(-amount, RunManager.get_hp() - 1))
