class_name GridPositionComponent extends RefCounted

var cell: Vector2i
var next_cell: Vector2i
var progress: float ## 0..1 from cell toward next_cell

func _init(cell: Vector2i = Vector2i.ZERO, next_cell: Vector2i = Vector2i.ZERO, progress: float = 0.0) -> void:
	self.cell = cell
	self.next_cell = next_cell
	self.progress = progress
