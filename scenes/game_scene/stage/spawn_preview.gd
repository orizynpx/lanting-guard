class_name SpawnPreview
extends Node2D
## "Lihat Sampah": the coming wave lined up in the river to the right of the grid, one queue per arus.
## The first trash of a queue is the one next to the grid (it spawns first). Trash floats as a loose
## crowd, not in a tidy line: closer than a cell apart, a few px up/down, some mirrored.

## Trash shown per arus; the rest is counted with a "+N" label (TrashPreviewPanel).
const MAX_SHOWN := 6
## Same art offset as EnemyEntity (40x28 sprites, 24x20 cell drawn 4 px above the centre).
const SPRITE_OFFSET := Vector2(0, -4)
const ARROW_COLOR := Color(1, 1, 1, 0.7)
## Horizontal distance between trash in a queue (a cell is 24 px wide).
const STEP_X := 14.0
## Random scatter around each spot, in px.
const JITTER := Vector2(4, 6)

## One entry per shown trash: { "definition": TrashDefinition, "cell": Vector2i, "sprite": Sprite2D }.
var entries : Array[Dictionary] = []
## Hidden trash per arus row: { row: count }.
var hidden_counts : Dictionary = {}

var _grid : RiverGrid
var _lanes : Array[int] = []
var _extra_lanes : Array[int] = []
var _longest : int = 0
var _queue_width : float = 0.0

func show_wave(grid : RiverGrid, wave : WaveDefinition) -> void:
	clear()
	_grid = grid
	if wave == null:
		return
	# Same wave, same crowd: the scatter does not change each time the preview opens.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(wave)
	for arus in wave.arus:
		if arus == null:
			continue
		_lanes.append(arus.row)
		if arus.get_meta(CombatModifierOps.EXTRA_ARUS_META, false):
			_extra_lanes.append(arus.row)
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
			sprite.flip_h = rng.randf() < 0.35
			var spot := grid.cell_to_world(Vector2i(grid.cols, arus.row)) + Vector2(STEP_X * i, 0)
			sprite.position = (spot + Vector2(rng.randf_range(-JITTER.x, JITTER.x), rng.randf_range(-JITTER.y, JITTER.y))).round()
			sprite.z_index = int(sprite.position.y) # lower trash in front
			add_child(sprite)
			_queue_width = maxf(_queue_width, sprite.position.x - spot.x + STEP_X * i + grid.cell_size.x)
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
	_extra_lanes.clear()
	_longest = 0
	_queue_width = 0.0
	visible = false
	queue_redraw()

## Columns the queue needs to the right of the grid (for the camera pan).
func columns_needed() -> int:
	return ceili(_queue_width / _grid.cell_size.x) if _grid else 0

## Highlight of the hovered trash (-1 = none).
func highlight(index : int) -> void:
	for i in entries.size():
		var sprite : Sprite2D = entries[i]["sprite"]
		# Neutral brightening only: no tint and nothing drawn behind the trash.
		sprite.modulate = Color(1.2, 1.2, 1.2) if i == index else Color.WHITE

## An arrow at the grid edge per arus: where this wave enters the river (no background behind trash).
func _draw() -> void:
	if _grid == null:
		return
	for row in _lanes:
		var start := _grid.cell_to_world(Vector2i(_grid.cols, row)) - _grid.cell_size * 0.5
		var tip := Vector2(start.x - 1, start.y + _grid.cell_size.y * 0.5)
		draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(5, -4), tip + Vector2(5, 4)]), ArusCurrents.EXTRA_TINT if _extra_lanes.has(row) else ARROW_COLOR)
