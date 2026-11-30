class_name ContactComponent extends RefCounted

var target_id: int
var is_base: bool

func _init(target_id: int = -1, is_base: bool = false) -> void:
	self.target_id = target_id
	self.is_base = is_base
