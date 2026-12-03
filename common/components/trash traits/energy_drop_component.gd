class_name EnergyDropComponent extends RefCounted
## Kardus: chance to give Energi when destroyed.

var chance: float
var amount: int

func _init(chance: float = 0.2, amount: int = 1) -> void:
	self.chance = chance
	self.amount = amount
