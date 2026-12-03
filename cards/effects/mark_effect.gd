class_name MarkEffect
extends ItemEffect
## Senter: marks a trash; destroying it while marked gives Energi.

@export var energy_reward : int = 3
@export var seconds : float = 8.0

func describe() -> String:
	return "Tandai: +%d Energi" % energy_reward
