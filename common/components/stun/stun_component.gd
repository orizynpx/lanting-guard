class_name StunComponent extends RefCounted
## Cannot move (trash) or attack (jukung) while remaining > 0.

var remaining: float

func _init(remaining: float = 1.0) -> void:
	self.remaining = remaining
