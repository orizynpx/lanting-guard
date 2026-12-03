class_name ArusSpawn
extends Resource
## One arus in a wave and the trash that enters through it, in order.

## Grid row, 0-based (sheet "Row 2" = 1).
@export_range(0, 4) var row : int = 2
@export var trash : Array[TrashDefinition] = []
