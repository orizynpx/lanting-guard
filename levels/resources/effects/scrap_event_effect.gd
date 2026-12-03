class_name ScrapEventEffect
extends EventEffect
## Gives or takes Rongsokan.

@export var amount : int = 0

func describe() -> String:
	return "%+d Rongsokan" % amount

func can_apply() -> bool:
	return amount >= 0 or RunManager.get_scrap() >= -amount

func apply() -> void:
	if amount > 0:
		RunManager.add_scrap(amount)
	elif amount < 0:
		RunManager.spend_scrap(-amount)
