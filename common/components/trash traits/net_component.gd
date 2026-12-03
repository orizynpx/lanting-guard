class_name NetComponent extends RefCounted
## Jaring Ikan Bekas: a jukung it hits cannot attack for a while.

var stun_seconds: float

func _init(stun_seconds: float = 2.0) -> void:
	self.stun_seconds = stun_seconds
