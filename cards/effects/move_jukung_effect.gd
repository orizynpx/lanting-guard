class_name MoveJukungEffect
extends ItemEffect
## Dayung: moves a jukung to an empty tile next to it.

@export var distance : int = 1

func describe() -> String:
	return "Pindah jukung %d tile" % distance
