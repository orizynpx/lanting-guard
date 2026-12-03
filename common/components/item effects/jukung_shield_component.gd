class_name JukungShieldComponent extends RefCounted
## Dapra: bonus HP for a while; the jukung survives one fatal hit with 1 HP.

var bonus_hp: int
var remaining: float
## Set once the shield has saved the jukung.
var saved: bool = false

func _init(bonus_hp: int = 2, remaining: float = 6.0) -> void:
	self.bonus_hp = bonus_hp
	self.remaining = remaining
