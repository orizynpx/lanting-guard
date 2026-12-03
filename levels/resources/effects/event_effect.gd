class_name EventEffect
extends Resource
## One consequence of an event option (sheet "Peristiwa"). Fase 6 adds apply().

## Text shown under the option, e.g. "-10 HP".
func describe() -> String:
	return ""

## False if the option cannot be chosen now (e.g. not enough Rongsokan).
func can_apply() -> bool:
	return true

func apply() -> void:
	pass
