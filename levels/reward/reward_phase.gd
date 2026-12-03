class_name RewardPhase
extends Control
## Victory screen of a Pencemaran: scrap already gained plus one card the player may take or skip.

signal card_taken(card : CardResource)
signal skipped
signal closed

@export var card_ui_scene : PackedScene

@onready var card_row : HBoxContainer = %CardRow
@onready var take_button : Button = %TakeButton
@onready var skip_button : Button = %SkipButton
@onready var title_label : Label = %TitleLabel

var _card : CardResource
var _resolved : bool = false

func _ready() -> void:
	take_button.pressed.connect(_on_take_pressed)
	skip_button.pressed.connect(_on_skip_pressed)
	hide()

func show_offer(title : String, scrap_gained : int, card : CardResource) -> void:
	_resolved = false
	_card = card
	title_label.text = "%s\n+%d Rongsokan" % [title, scrap_gained]
	for child in card_row.get_children():
		child.queue_free()
	if card:
		var holder := Control.new()
		holder.custom_minimum_size = Vector2(110, 150)
		card_row.add_child(holder)
		var ui : CardUI = card_ui_scene.instantiate()
		ui.preview_mode = true
		holder.add_child(ui)
		ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ui.setup(card)
	take_button.visible = card != null
	take_button.text = "Ambil"
	skip_button.text = "Lewati" if card else "Lanjut"
	show()

func _on_take_pressed() -> void:
	if _resolved or _card == null:
		return
	_resolved = true
	card_taken.emit(_card)
	_close()

func _on_skip_pressed() -> void:
	if _resolved:
		return
	_resolved = true
	if _card:
		skipped.emit()
	_close()

func _close() -> void:
	hide()
	closed.emit()
