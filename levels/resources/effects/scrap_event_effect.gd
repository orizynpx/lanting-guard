class_name ScrapEventEffect
extends EventEffect
## Gives or takes Rongsokan.

@export var amount : int = 0

func describe() -> String:
	return "%+d Rongsokan" % amount
