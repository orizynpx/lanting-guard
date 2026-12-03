class_name ItemReplaceScreen
extends Control
## Shown when the player takes an item card while already carrying RunDeckOps.MAX_ITEM_CARDS items:
## pick the owned item to give up (Tukar), or back out (Batal). Emits once, then frees itself.
## Usage: var screen := ItemReplaceScreen.new(); parent.add_child(screen); screen.open(card, owned_items)

signal replaced(old_card : CardResource)
signal cancelled

const CARD_UI_SCENE : PackedScene = preload("res://scenes/game_scene/card/card_ui.tscn")
const SLOT_SIZE := Vector2(170, 100)

var _new_card : CardResource
var _owned : Array[CardResource] = []
var _selected : int = -1
var _slots : Array[Button] = []
var _confirm : Button
var _hint : Label

func open(new_card : CardResource, owned_items : Array[CardResource]) -> void:
	_new_card = new_card
	_owned = owned_items.duplicate()
	_build()

func _build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.03, 0.05, 0.6)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var window := PanelContainer.new()
	center.add_child(window)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 10)
	window.add_child(box)

	var title := Label.new()
	title.theme_type_variation = &"LabelOnWood"
	title.text = "Barang Penuh"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var description := Label.new()
	description.theme_type_variation = &"LabelSmallOnWood"
	description.text = "Kamu hanya bisa membawa %d barang. Pilih barang yang ditukar dengan %s." % [RunDeckOps.MAX_ITEM_CARDS, _new_card.card_name]
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(description)

	var rows := HBoxContainer.new()
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.alignment = BoxContainer.ALIGNMENT_CENTER
	rows.add_theme_constant_override("separation", 30)
	box.add_child(rows)
	rows.add_child(_column("Baru", [_card_holder(_new_card)]))
	var owned_views : Array[Control] = []
	for i in _owned.size():
		owned_views.append(_slot_button(i))
	rows.add_child(_column("Dimiliki", owned_views))

	_hint = Label.new()
	_hint.theme_type_variation = &"LabelSmallOnWood"
	_hint.text = "Ketuk barang yang ingin dilepas."
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_hint)

	var buttons := HBoxContainer.new()
	buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 20)
	box.add_child(buttons)
	var cancel := Button.new()
	cancel.text = "Batal"
	cancel.custom_minimum_size.x = 200
	cancel.pressed.connect(_on_cancel)
	buttons.add_child(cancel)
	_confirm = Button.new()
	_confirm.text = "Tukar"
	_confirm.custom_minimum_size.x = 200
	_confirm.disabled = true
	_confirm.pressed.connect(_on_confirm)
	buttons.add_child(_confirm)

func _column(heading : String, views : Array[Control]) -> Control:
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 6)
	var label := Label.new()
	label.theme_type_variation = &"LabelSmallOnWood"
	label.text = heading
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(label)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	column.add_child(row)
	for view in views:
		row.add_child(view)
	return column

func _card_holder(card : CardResource) -> Control:
	var holder := CenterContainer.new()
	holder.custom_minimum_size = SLOT_SIZE
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ui : CardUI = CARD_UI_SCENE.instantiate()
	ui.preview_mode = true
	holder.add_child(ui)
	ui.setup(card)
	return holder

## An owned item: a flat button holding the card; tapping selects it (and shows its tooltip).
func _slot_button(index : int) -> Button:
	var button := Button.new()
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = SLOT_SIZE
	button.pressed.connect(_select.bind(index))
	var holder := _card_holder(_owned[index])
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	button.add_child(holder)
	_slots.append(button)
	return button

func _select(index : int) -> void:
	_selected = index
	for i in _slots.size():
		_slots[i].modulate = Color(1, 1, 1, 1) if i == index else Color(1, 1, 1, 0.45)
	_confirm.disabled = false
	_hint.text = "%s akan dilepas." % _owned[index].card_name

func _on_confirm() -> void:
	if _selected < 0:
		return
	replaced.emit(_owned[_selected])
	queue_free()

func _on_cancel() -> void:
	cancelled.emit()
	queue_free()
