class_name MudTileEffect
extends ItemEffect
## Bola Lumpur: turns a tile into mud that slows trash passing through.

@export var speed_delta : float = -0.6
@export var slow_seconds : float = 5.0
@export var tile_seconds : float = 8.0

func describe() -> String:
	return "Lumpur %d dtk" % int(tile_seconds)
