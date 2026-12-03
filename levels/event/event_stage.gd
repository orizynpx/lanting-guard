extends Control
## Peristiwa: illustration, title, dialogue and 2–4 options. Hovering an option shows the cards it gives.

## Used only when this scene runs without a run (F6).
@export var fallback_pool : Array[EventResource] = []

@onready var title_label : Label = %TitleLabel
@onready var description_label : Label = %DescriptionLabel
@onready var art_rect : TextureRect = %ArtRect
@onready var options_row : VBoxContainer = %OptionsRow
@onready var result_label : Label = %ResultLabel
@onready var continue_button : Button = %ContinueButton

var _event : EventResource
var _resolved : bool = false

func _ready() -> void:
	continue_button.pressed.connect(_on_continue_pressed)
	continue_button.visible = false
	result_label.text = ""
	_event = _pick_event()
	_display_event()

func _pick_event() -> EventResource:
	if RunManager.has_active_run():
		var path : String = RunManager.get_current_node().get("event", "")
		if not path.is_empty():
			return load(path)
		var pool := RunManager.get_config().event_pool
		if not pool.is_empty():
			return pool[randi_range(0, pool.size() - 1)]
	if not fallback_pool.is_empty():
		return fallback_pool[randi_range(0, fallback_pool.size() - 1)]
	return null

func _display_event() -> void:
	if _event == null:
		title_label.text = "Sungai Tenang"
		description_label.text = "Tidak ada yang terjadi di sini."
		art_rect.visible = false
		continue_button.visible = true
		return
	title_label.text = _event.event_name
	description_label.text = _event.description
	art_rect.visible = _event.texture != null
	art_rect.texture = _event.texture
	for child in options_row.get_children():
		child.queue_free()
	for i in _event.options.size():
		var option : EventOptionResource = _event.options[i]
		var button := Button.new()
		var effects_text := option.describe_effects()
		button.text = option.option_text if effects_text.is_empty() else "%s (%s)" % [option.option_text, effects_text]
		button.tooltip_text = _tooltip(option)
		button.disabled = not option.can_choose()
		button.pressed.connect(_on_option_pressed.bind(i))
		options_row.add_child(button)

## Card details for options that give a card (hover).
func _tooltip(option : EventOptionResource) -> String:
	var lines : PackedStringArray = []
	for effect in option.effects:
		if effect is ReplaceItemEventEffect and effect.card:
			lines.append("%s — %s" % [effect.card.card_name, effect.card.description])
	return "\n".join(lines)

func _on_option_pressed(index : int) -> void:
	if _resolved or _event == null:
		return
	var option : EventOptionResource = _event.options[index]
	if not option.can_choose():
		return
	_resolved = true
	for effect in option.effects:
		if effect:
			effect.apply()
	result_label.text = option.post_text
	for child in options_row.get_children():
		child.queue_free()
	continue_button.visible = true

func _on_continue_pressed() -> void:
	CombatSceneTransitions.go_to_map()
