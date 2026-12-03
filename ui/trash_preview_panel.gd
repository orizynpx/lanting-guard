class_name TrashPreviewPanel
extends Control
## Wave detail (preparation phase), shown on the arena itself: the camera pans right and the coming
## wave waits in the river beyond the grid, one queue per arus row (SpawnPreview, in the world).
## This layer adds a touch area over each shown trash (hover or tap: info panel with HP, speed and
## traits) and closes the preview on a tap anywhere else, or when the detail button is pressed again.

signal close_requested

const COUNT_COLOR := Color(1, 1, 1, 0.9)

var _title : Label
var _hitboxes : Array[Control] = []

func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	gui_input.connect(_on_gui_input)
	_title = Label.new()
	_title.theme_type_variation = &"LabelOnWood"
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_title.position.y = 24 * PixelArt.SCALE
	add_child(_title)

## Shows the title right away; touch areas follow once the camera has arrived (`place_targets`).
func open(wave_number : int) -> void:
	_clear_targets()
	_title.text = "Gelombang %d — sampah yang akan datang" % wave_number
	_title.reset_size()
	_title.position.x = (size.x - _title.size.x) * 0.5
	visible = true

## One touch area per shown trash, placed with `world_to_screen` (cell centre -> screen position).
func place_targets(preview : SpawnPreview, cell_size : Vector2, world_to_screen : Callable) -> void:
	_clear_targets()
	if preview.entries.is_empty():
		_title.text += "\nTidak ada sampah."
	# Back to front (by y), so the trash drawn in front also gets the tap.
	var order : Array = range(preview.entries.size())
	order.sort_custom(func(a : int, b : int) -> bool:
		return (preview.entries[a]["sprite"] as Sprite2D).position.y < (preview.entries[b]["sprite"] as Sprite2D).position.y)
	for i in order:
		var entry : Dictionary = preview.entries[i]
		var sprite : Sprite2D = entry["sprite"]
		# Trash overlaps in the crowd: a box a bit smaller than a cell, later (front) trash on top.
		var half := cell_size * 0.35
		var centre := sprite.position + SpawnPreview.SPRITE_OFFSET
		var top_left : Vector2 = world_to_screen.call(centre - half)
		var bottom_right : Vector2 = world_to_screen.call(centre + half)
		var box := Control.new()
		box.position = top_left
		box.size = bottom_right - top_left
		box.mouse_filter = Control.MOUSE_FILTER_STOP # a tap on a trash shows its info, it does not close
		box.mouse_entered.connect(preview.highlight.bind(i))
		box.mouse_exited.connect(preview.highlight.bind(-1))
		box.gui_input.connect(_on_target_input.bind(preview, i))
		add_child(box)
		Tooltips.attach(box, GameText.trash_tooltip(entry["definition"]))
		_hitboxes.append(box)
	for row in preview.hidden_counts:
		var last := Vector2i(-1, row)
		for entry in preview.entries:
			if entry["cell"].y == row:
				last = entry["cell"] if entry["cell"].x > last.x else last
		var sprite_pos : Vector2 = Vector2.ZERO
		for entry in preview.entries:
			if entry["cell"] == last:
				sprite_pos = (entry["sprite"] as Sprite2D).position
		var label := Label.new()
		label.theme_type_variation = &"LabelSmall"
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_color_override("font_color", COUNT_COLOR)
		label.text = "+%d" % preview.hidden_counts[row]
		label.position = world_to_screen.call(sprite_pos + Vector2(cell_size.x * 0.5, -cell_size.y * 0.5))
		add_child(label)
		_hitboxes.append(label)

func close() -> void:
	_clear_targets()
	visible = false

func _clear_targets() -> void:
	for box in _hitboxes:
		if is_instance_valid(box):
			box.queue_free()
	_hitboxes.clear()

func _on_target_input(event : InputEvent, preview : SpawnPreview, index : int) -> void:
	if (event is InputEventMouseButton or event is InputEventScreenTouch) and event.is_pressed():
		preview.highlight(index)

func _on_gui_input(event : InputEvent) -> void:
	var pressed : bool = (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
		or (event is InputEventScreenTouch and event.pressed)
	if pressed:
		accept_event()
		close_requested.emit()
