class_name StoryStage
extends Control
## Shared layout of the non-combat nodes (Peristiwa, Pasar Terapung, Dermaga):
## the illustration on the left, the title, text and options on the right. Choosing a final option
## replaces the text and options (not the title) with the after-dialogue text and a "Lanjut" button.

const PLACEHOLDER_ART : Texture2D = preload("res://assets/sprites/story/event_placeholder.png")

@onready var art_rect : TextureRect = %ArtRect
@onready var title_label : Label = %TitleLabel
@onready var body : Control = %Body
@onready var description_label : Label = %DescriptionLabel
@onready var options_row : VBoxContainer = %OptionsRow
@onready var note_label : Label = %NoteLabel
@onready var after_box : Control = %AfterBox
@onready var result_label : Label = %ResultLabel
@onready var continue_button : Button = %ContinueButton

var _finished : bool = false

func _ready() -> void:
	after_box.visible = false
	continue_button.visible = false
	note_label.visible = false
	continue_button.pressed.connect(_on_continue_pressed)
	for child in options_row.get_children():
		child.queue_free()

## Shows `texture` at the gameplay pixel scale (placeholder art when null).
func set_art(texture : Texture2D) -> void:
	var art := texture if texture else PLACEHOLDER_ART
	art_rect.texture = art
	art_rect.custom_minimum_size = art.get_size() * PixelArt.SCALE

func set_note(text : String) -> void:
	note_label.text = text
	note_label.visible = not text.is_empty()

## An option button (text wraps); `tooltip` uses the touch-friendly tooltips.
func add_option(text : String, on_pressed : Callable, disabled : bool = false, tooltip : Variant = null) -> Button:
	var button := Button.new()
	button.text = text
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.disabled = disabled
	button.pressed.connect(on_pressed)
	if tooltip != null and not (tooltip is String and tooltip.is_empty()):
		Tooltips.attach(button, tooltip)
	options_row.add_child(button)
	return button

## Replaces the description and options with the after-dialogue text; "Lanjut" goes back to the map.
func finish(text : String, continue_text : String = "Lanjut") -> void:
	if _finished:
		return
	_finished = true
	Tooltips.hide_tooltip()
	body.visible = false
	result_label.text = text
	after_box.visible = true
	continue_button.text = continue_text
	continue_button.visible = true

func _on_continue_pressed() -> void:
	CombatSceneTransitions.go_to_map()
