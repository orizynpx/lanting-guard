class_name HpEventEffect
extends EventEffect
## Changes the house HP.

@export var amount : int = 0

func describe() -> String:
	return "%+d HP" % amount
