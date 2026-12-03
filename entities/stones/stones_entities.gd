class_name StoneEntity
extends ECSEntity
## A boulder. Blocks its cell and bends the arus (see RiverGrid).
## Sprite frames are 40x28: the 24x20 cell plus 8 px on the left, right and top (none below),
## so the cell sits at (8, 8) inside the frame and the frame's bottom edge is the cell's bottom edge.

const TEXTURE_UP : Texture2D = preload("res://assets/sprites/arena/boulder_upward.png")
const TEXTURE_DOWN : Texture2D = preload("res://assets/sprites/arena/boulder_down.png")
const FRAME_SIZE := Vector2(40, 28)
const FRAME_COUNT := 3
## Where the cell's top-left corner is inside a frame.
const CELL_OFFSET := Vector2(8, 8)
const CELL_SIZE := Vector2(24, 20)

## Animation speed in frames per second.
@export var fps : float = 6.0

var _texture : Texture2D = TEXTURE_DOWN
var _time := 0.0
var _frame := 0

func setup(ecs_world : ECSWorld, grid : RiverGrid, stone : StoneDefinition) -> void:
	position = grid.cell_to_world(stone.cell)
	_texture = TEXTURE_UP if stone.direction == StoneDefinition.Direction.UP else TEXTURE_DOWN
	_register(ecs_world)
	world.add_component(entity_id, GridPositionComponent.new(stone.cell, stone.cell))
	queue_redraw()

func _process(delta : float) -> void:
	_time += delta
	var frame := int(_time * fps) % FRAME_COUNT
	if frame != _frame:
		_frame = frame
		queue_redraw()

func _draw() -> void:
	# position is the cell centre; the cell's top-left is -CELL_SIZE / 2 from it.
	var top_left := -CELL_SIZE * 0.5 - CELL_OFFSET
	var source := Rect2(Vector2(_frame * FRAME_SIZE.x, 0), FRAME_SIZE)
	draw_texture_rect_region(_texture, Rect2(top_left, FRAME_SIZE), source)
