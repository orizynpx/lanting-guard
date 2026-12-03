class_name ArusCurrents
extends Node2D
## Shows the active arus: on every arus cell a current sprite slides from where the arus enters the
## cell to where it leaves, then repeats. Each cell takes the same time, so the end of one cell is the
## start of the next and the stream looks continuous.
## Straight cells: right edge -> centre -> left edge. Bend cells (next to a boulder): the path turns at
## the centre and the sprite rotates smoothly from the incoming to the outgoing direction.

const TEXTURE : Texture2D = preload("res://assets/sprites/arena/current.png")
const FRAME_COUNT := 3
const FRAME_SIZE := Vector2(26, 22)
## The sprite points left; rotations are measured from this direction.
const SPRITE_ANGLE := PI
## Half-width (px) of the stretch around the cell centre where a bend rotates.
const TURN_BLEND := 5.0

## Seconds a current takes to cross one cell.
@export var seconds_per_tile : float = 1.2

var grid : RiverGrid
## Lebih Banyak Arus: the added arus flow in this tint so the player sees which one is new.
var extra_rows : Array[int] = []
const EXTRA_TINT := Color(1.0, 0.68, 0.35)
var _time := 0.0

func _process(delta : float) -> void:
	_time += delta
	queue_redraw()

func _draw() -> void:
	if grid == null or seconds_per_tile <= 0.0:
		return
	var phase := fmod(_time / seconds_per_tile, 1.0)
	var source := Rect2(Vector2(int(phase * FRAME_COUNT) % FRAME_COUNT * FRAME_SIZE.x, 0), FRAME_SIZE)
	for step in _arus_steps():
		_draw_current(step[0], step[1], step[2], phase, source, EXTRA_TINT if extra_rows.has(step[3]) else Color.WHITE)
	draw_set_transform(Vector2.ZERO)

## [cell, incoming direction, outgoing direction] for every cell on an active arus.
## Each arus enters its row from the right edge and follows the grid's flow.
func _arus_steps() -> Array:
	var steps : Array = []
	var seen := {}
	for row in grid.get_arus_rows():
		var cell := Vector2i(grid.cols - 1, row)
		var incoming := RiverGrid.LEFT
		var guard := 0
		while grid.is_in_bounds(cell) and not grid.is_stone(cell) and grid.is_arus_cell(cell) and guard < grid.cols * grid.rows:
			var outgoing := grid.flow_at(cell)
			var key := [cell, incoming]
			if not seen.has(key):
				seen[key] = true
				steps.append([cell, incoming, outgoing, row])
			cell += outgoing
			incoming = outgoing
			guard += 1
	return steps

func _draw_current(cell : Vector2i, incoming : Vector2i, outgoing : Vector2i, phase : float, source : Rect2, tint : Color = Color.WHITE) -> void:
	var center := grid.cell_to_world(cell)
	var in_px := Vector2(incoming) * grid.cell_size
	var out_px := Vector2(outgoing) * grid.cell_size
	var in_len := in_px.length() * 0.5
	var out_len := out_px.length() * 0.5
	var distance := phase * (in_len + out_len)

	var pos : Vector2
	if distance < in_len:
		pos = center - in_px * 0.5 + in_px.normalized() * distance
	else:
		pos = center + out_px.normalized() * (distance - in_len)

	var in_angle := in_px.angle() - SPRITE_ANGLE
	var out_angle := out_px.angle() - SPRITE_ANGLE
	var blend := clampf((distance - in_len + TURN_BLEND) / (2.0 * TURN_BLEND), 0.0, 1.0)
	var angle := lerp_angle(in_angle, out_angle, smoothstep(0.0, 1.0, blend))

	draw_set_transform(pos.round(), angle)
	draw_texture_rect_region(TEXTURE, Rect2(-FRAME_SIZE * 0.5, FRAME_SIZE), source, tint)
