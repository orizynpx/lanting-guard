class_name PushEffect
extends ItemEffect
## Ububan: pushes a trash back (to the right).

@export var tiles : int = 2

func describe() -> String:
	return "Dorong %d tile" % tiles
