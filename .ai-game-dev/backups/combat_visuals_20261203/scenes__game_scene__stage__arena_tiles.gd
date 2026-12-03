class_name ArenaTiles
extends Node2D
## Tiles of the arena grid, in a checkerboard whose bottom-right cell is dark.
## - Dark cells get dark_tile.png. All dark tiles share one clock, so they show the same frame.
## - Every cell now and then plays its shine once (dark_tile_shine on dark cells, light_tile_shine
##   on light cells), each cell on its own random timer.
## Frames are 26x22 on a canonical 24x20 cell: centred on the cell, the extra pixel on each side overflows.

const DARK_TILE : Texture2D = preload("res://assets/sprites/arena/dark_tile.png")
const DARK_SHINE : Texture2D = preload("res://assets/sprites/arena/dark_tile_shine.png")
const LIGHT_SHINE : Texture2D = preload("res://assets/sprites/arena/light_tile_shine.png")
const FRAME_COUNT := 6
const FRAME_SIZE := Vector2(26, 22)

## Dark tile animation speed in frames per second.
@export var fps : float = 8.0
## Shine animation speed in frames per second.
@export var shine_fps : float = 10.0
## Seconds between two shines of the same cell (random in this range).
@export var shine_interval_min : float = 2.0
@export var shine_interval_max : float = 8.0

var grid : RiverGrid
var _time := 0.0
var _frame := 0
## Per cell: seconds until its next shine, or -1 while it plays.
var _shine_wait : Dictionary = {} # Vector2i -> float
## Per cell: seconds since its shine started (only while playing).
var _shine_time : Dictionary = {} # Vector2i -> float
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	if grid == null:
		return
	for row in grid.rows:
		for col in grid.cols:
			# Random first wait so the cells do not start together.
			_shine_wait[Vector2i(col, row)] = _rng.randf_range(0.0, shine_interval_max)

func _process(delta : float) -> void:
	_time += delta
	_frame = int(_time * fps) % FRAME_COUNT
	for cell : Vector2i in _shine_wait.keys():
		if _shine_time.has(cell):
			_shine_time[cell] += delta
			if _shine_time[cell] * shine_fps >= FRAME_COUNT:
				_shine_time.erase(cell)
				_shine_wait[cell] = _rng.randf_range(shine_interval_min, shine_interval_max)
		else:
			_shine_wait[cell] -= delta
			if _shine_wait[cell] <= 0.0:
				_shine_time[cell] = 0.0
	queue_redraw()

func _draw() -> void:
	if grid == null:
		return
	var tile_source := _source(_frame)
	for row in grid.rows:
		for col in grid.cols:
			var cell := Vector2i(col, row)
			var rect := Rect2(_top_left(cell), FRAME_SIZE)
			var dark := is_dark(col, row)
			if dark:
				draw_texture_rect_region(DARK_TILE, rect, tile_source)
			if _shine_time.has(cell):
				var shine_frame := mini(int(_shine_time[cell] * shine_fps), FRAME_COUNT - 1)
				draw_texture_rect_region(DARK_SHINE if dark else LIGHT_SHINE, rect, _source(shine_frame))

## True for the cells that get a dark tile. The bottom-right cell is always dark.
func is_dark(col : int, row : int) -> bool:
	return (col + row) % 2 == (grid.cols - 1 + grid.rows - 1) % 2

func _top_left(cell : Vector2i) -> Vector2:
	return (grid.cell_to_world(cell) - FRAME_SIZE * 0.5).round()

func _source(frame : int) -> Rect2:
	return Rect2(Vector2(frame * FRAME_SIZE.x, 0), FRAME_SIZE)
