extends StoryStage
## Peristiwa: illustration on the left; title, story and 2–4 options on the right. Choosing an
## option applies its effects and replaces the story and options with the option's after-text.

## Used only when this scene runs without a run (F6).
@export var fallback_pool : Array[EventResource] = []

const QUIET_TITLE := "Sungai Tenang"
const QUIET_TEXT := "Arus sungai tenang. Tidak ada siapa-siapa di sini, hanya suara serangga dari hutan."
const DEFAULT_AFTER := "Galih melanjutkan perjalanan menyusuri sungai."

var _event : EventResource

func _ready() -> void:
	super._ready()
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
		title_label.text = QUIET_TITLE
		set_art(null)
		finish(QUIET_TEXT)
		return
	title_label.text = _event.event_name
	description_label.text = _event.description
	set_art(_event.texture)
	for i in _event.options.size():
		var option : EventOptionResource = _event.options[i]
		var effects_text := option.describe_effects()
		var text := option.option_text if effects_text.is_empty() else "%s (%s)" % [option.option_text, effects_text]
		add_option(text, _on_option_pressed.bind(i), not option.can_choose(), _tooltip(option))

## Card details for options that give a card.
func _tooltip(option : EventOptionResource) -> String:
	var lines : PackedStringArray = []
	for effect in option.effects:
		if effect is ReplaceItemEventEffect and effect.card:
			lines.append("%s: %s" % [effect.card.card_name, effect.card.description])
	return "\n".join(lines)

func _on_option_pressed(index : int) -> void:
	if _finished or _event == null:
		return
	var option : EventOptionResource = _event.options[index]
	if not option.can_choose():
		return
	# "Ganti x dengan y" with a full item deck: the player picks the item to give up, like a reward.
	for effect in option.effects:
		if effect is ReplaceItemEventEffect and effect.needs_choice():
			var screen := ItemReplaceScreen.new()
			add_child(screen)
			screen.open(effect.card, RunManager.get_item_cards())
			screen.replaced.connect(_resolve_option.bind(option), CONNECT_ONE_SHOT)
			return
	_resolve_option(null, option)

## Applies the option's effects (`replaced` = the item given up for a ReplaceItemEventEffect).
func _resolve_option(replaced : CardResource, option : EventOptionResource) -> void:
	if _finished:
		return
	for effect in option.effects:
		if effect is ReplaceItemEventEffect:
			effect.apply_replacing(replaced)
		elif effect:
			effect.apply()
	finish(option.post_text if not option.post_text.is_empty() else DEFAULT_AFTER)
