class_name MarkComponent extends RefCounted
## Senter: destroying this trash while marked gives Energi.

var energy_reward: int
var remaining: float

func _init(energy_reward: int = 3, remaining: float = 8.0) -> void:
	self.energy_reward = energy_reward
	self.remaining = remaining
