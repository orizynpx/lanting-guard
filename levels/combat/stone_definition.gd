class_name StoneDefinition
extends Resource
## A boulder (sheet "Pertarungan", Boulder Positions). Bends the arus up or down.

enum Direction { UP, DOWN }

## Column, row. 0-based (sheet "Row 2 Col 4" = Vector2i(3, 1)).
@export var cell : Vector2i = Vector2i(4, 2)
@export var direction : Direction = Direction.DOWN

func direction_vector() -> Vector2i:
	return Vector2i(0, -1) if direction == Direction.UP else Vector2i(0, 1)
