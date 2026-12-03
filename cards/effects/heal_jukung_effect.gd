class_name HealJukungEffect
extends ItemEffect
## Palu: heals a jukung.

@export var amount : int = 2

func describe() -> String:
	return "Heal %d HP" % amount
