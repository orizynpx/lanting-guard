class_name SummonRaftEffect
extends ItemEffect
## Rakit Bambu: summons a raft that only blocks trash; gone at the next preparation.

@export var health : int = 7
@export var texture : Texture2D

func describe() -> String:
	return "Rakit %d HP" % health

func apply(context : ItemContext) -> bool:
	var raft_id := context.units.summon_raft(context.cell, health, texture)
	if raft_id == -1:
		return false
	if context.fx:
		context.fx.drop_in(context.world.get_node(raft_id))
	return true
