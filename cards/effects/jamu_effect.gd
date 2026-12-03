class_name JamuEffect
extends ItemEffect
## Jamu/Obat Kuat: +Energi now, slower Energi regeneration for a while.

@export var energy : int = 2
@export var regen_multiplier : float = 0.5
@export var seconds : float = 10.0

func describe() -> String:
	return "+%d Energi" % energy

func apply(context : ItemContext) -> bool:
	context.energy.gain(energy)
	context.energy.slow_regen(regen_multiplier, seconds)
	return true
