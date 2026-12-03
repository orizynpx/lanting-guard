class_name EventOptionResource
extends Resource
## One option of an event (sheet "Peristiwa").

@export var option_text : String = "Option"
## Consequences of choosing this option, in order.
@export var effects : Array[EventEffect] = []
## Dialogue shown after choosing.
@export_multiline var post_text : String = ""

func can_choose() -> bool:
	for effect in effects:
		if effect and not effect.can_apply():
			return false
	return true

func describe_effects() -> String:
	var parts : PackedStringArray = []
	for effect in effects:
		if effect and not effect.describe().is_empty():
			parts.append(effect.describe())
	return ". ".join(parts)
