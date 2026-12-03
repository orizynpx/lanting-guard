class_name TrashPreviewPanel
extends Control
## Wave detail (preparation phase): which kinds of trash the coming wave brings, without counts or
## spawn lanes. Each trash can be hovered or tapped for its HP, speed and traits.
## Closes on a tap outside the window, or when the detail button is pressed again.

const TILE_SIZE := Vector2(110, 90)

var _title : Label
var _grid : HFlowContainer

func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	gui_input.connect(_on_gui_input)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.03, 0.05, 0.45)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var window := PanelContainer.new()
	window.mouse_filter = Control.MOUSE_FILTER_STOP # taps on the window do not close it
	window.custom_minimum_size = Vector2(560, 0)
	center.add_child(window)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 10)
	window.add_child(box)
	_title = Label.new()
	_title.theme_type_variation = &"LabelOnWood"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_title)
	var subtitle := Label.new()
	subtitle.theme_type_variation = &"LabelSmallOnWood"
	subtitle.text = "Sampah yang akan datang"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(subtitle)
	_grid = HFlowContainer.new()
	_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grid.alignment = FlowContainer.ALIGNMENT_CENTER
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	_grid.custom_minimum_size.x = TILE_SIZE.x * 4 + 30
	box.add_child(_grid)

func show_wave(wave_number : int, trash_kinds : Array) -> void:
	_title.text = "Gelombang %d" % wave_number
	for child in _grid.get_children():
		child.queue_free()
	if trash_kinds.is_empty():
		var none := Label.new()
		none.theme_type_variation = &"LabelSmallOnWood"
		none.text = "Tidak ada sampah."
		_grid.add_child(none)
	for def in trash_kinds:
		if def is TrashDefinition:
			_grid.add_child(_tile(def))
	visible = true

func toggle_wave(wave_number : int, trash_kinds : Array) -> void:
	if visible:
		close()
	else:
		show_wave(wave_number, trash_kinds)

func close() -> void:
	visible = false

func _tile(def : TrashDefinition) -> Control:
	var tile := PanelContainer.new()
	tile.theme_type_variation = &"PanelDark"
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 0)
	tile.add_child(box)
	box.add_child(PixelArt.make_rect(def.texture, TILE_SIZE))
	var name_label := Label.new()
	name_label.theme_type_variation = &"LabelSmall"
	name_label.text = def.display_name
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(name_label)
	Tooltips.attach(tile, GameText.trash_tooltip(def))
	return tile

func _on_gui_input(event : InputEvent) -> void:
	var pressed : bool = (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
		or (event is InputEventScreenTouch and event.pressed)
	if pressed:
		close()
		accept_event()
