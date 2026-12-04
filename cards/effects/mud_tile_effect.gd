class_name MudTileEffect
extends ItemEffect
## Bola Lumpur: turns a tile into mud that slows trash passing through.

@export var speed_delta : float = -0.6
@export var slow_seconds : float = 5.0
@export var tile_seconds : float = 8.0

func describe() -> String:
	return "Lumpur %d dtk" % int(tile_seconds)

func apply(context : ItemContext) -> bool:
	if not context.grid.is_in_bounds(context.cell) or context.grid.is_stone(context.cell):
		return false
	var tile := MudTileEntity.new()
	context.parent.add_child(tile)
	context.parent.move_child(tile, 2)
	tile.setup(context.world, context.grid, MudTileComponent.new(context.cell, speed_delta, slow_seconds, tile_seconds))
	var pos := context.grid.cell_to_world(context.cell)
	play_pop(context, pos, ItemFx.MUD)
	if context.fx:
		context.fx.splash(pos, ItemFx.MUD, 10)
	return true
