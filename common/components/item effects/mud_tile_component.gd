class_name MudTileComponent extends RefCounted
## Bola Lumpur: a muddy tile that slows trash passing over it.

var cell: Vector2i
var speed_delta: float
var slow_seconds: float
var remaining: float

func _init(cell: Vector2i = Vector2i.ZERO, speed_delta: float = -0.6, slow_seconds: float = 5.0, remaining: float = 8.0) -> void:
	self.cell = cell
	self.speed_delta = speed_delta
	self.slow_seconds = slow_seconds
	self.remaining = remaining
