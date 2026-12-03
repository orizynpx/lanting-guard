class_name SummonRaftEffect
extends ItemEffect
## Rakit Bambu: summons a raft that only blocks trash; gone at the next preparation.

@export var health : int = 7
@export var texture : Texture2D

func describe() -> String:
	return "Rakit %d HP" % health

func apply(context : ItemContext) -> bool:
	return context.units.summon_raft(context.cell, health, texture) != -1
