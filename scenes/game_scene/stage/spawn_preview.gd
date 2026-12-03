class_name SpawnPreview
extends Node2D
## "Lihat Sampah": the coming wave lined up in the river to the right of the grid, one queue per arus.
## The first trash of a queue is the one next to the grid (it spawns first).

## Trash shown per arus; the rest is counted with a "+N" label (TrashPreviewPanel).
const MAX_SHOWN := 6
## Same art offset as EnemyEntity (40x28 sprites, 24x20 cell drawn 4 px above the centre).
const SPRITE_OFFSET := Vector2(0, -4)
const LANE_COLOR := Color(0.3, 0.75, 1.0, 0.22)
const ARROW_COLOR := Color(1, 1, 1, 0.7)

## One entry per shown trash: { "definition": TrashDefinition, "cell": Vector2i, "sprite": Sprite2D }.
var entries : Array[Dictionary] = []
## Hidden trash per arus row: { row: count }.
var hidden_counts : Dictionary = {}

var _grid : RiverGrid
var _lanes : Array[int] = []
var _longest : int = 0

func show_wave(grid : RiverGrid, wave : WaveDefinition) -> void:
	clear()
	_grid = grid
	if wave == null:
		return
	for arus in wave.arus:
		if arus == null:
			continue
		_lanes.append(arus.row)
		var shown := mini(arus.trash.size(), MAX_SHOWN)
		_longest = maxi(_longest, shown)
		for i in shown:
			var def : TrashDefinition = arus.trash[i]
			if def == null:
				continue
			var cell := Vector2i(grid.cols + i, arus.row)
			var sprite := Sprite2D.new()
			sprite.texture = def.texture
			sprite.offset = SPRITE_OFFSET
			sprite.position = grid.cell_to_world(cell)
			add_child(sprite)
			entries.append({ "definition": def, "cell": cell, "sprite": sprite })
		if arus.trash.size() > shown:
			hidden_counts[arus.row] = arus.trash.size() - shown
	visible = true
	queue_redraw()

func clear() -> void:
	for child in get_children():
		child.queue_free()
	entries.clear()
	hidden_counts.clear()
	_lanes.clear()
	_longest = 0
	visible = false
	queue_redraw()

## Columns the queue needs to the right of the grid (for the camera pan).
func columns_needed() -> int:
	return _longest

## Highlight of the hovered trash (-1 = none).
func highlight(index : int) -> void:
	for i in entries.size():
		var sprite : Sprite2D = entries[i]["sprite"]
		sprite.modulate = Color(1.25, 1.25, 1.1) if i == index else Color.WHITE

## A lane strip per arus with an arrow at the grid edge: where this wave enters the river.
func _draw() -> void:
	if _grid == null:
		return
	for row in _lanes:
		var start := _grid.cell_to_world(Vector2i(_grid.cols, row)) - _grid.cell_size * 0.5
		var length := maxi(_longest, 1)
		draw_rect(Rect2(start, Vector2(_grid.cell_size.x * length, _grid.cell_size.y)), LANE_COLOR)
		var tip := Vector2(start.x - 1, start.y + _grid.cell_size.y * 0.5)
		draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(5, -4), tip + Vector2(5, 4)]), ARROW_COLOR)
