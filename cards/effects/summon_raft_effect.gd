class_name SummonRaftEffect
extends ItemEffect
## Rakit Bambu: summons a raft that only blocks trash; gone at the next preparation.

@export var health : int = 7

func describe() -> String:
	return "Rakit %d HP" % health
