class_name TrashDefinition
extends Resource
## One kind of trash (sheet "Sampah").

@export var display_name : String = ""
## Player-facing text for tooltips (wave detail).
@export_multiline var description : String = ""
@export var max_health : int = 1
## 1.0 = 0.5 tile per second.
@export var speed_mult : float = 1.0
@export var texture : Texture2D
@export var traits : Array[TrashTrait] = []

@export_group("Sound")
## Played when a jukung hits it and it survives.
@export var hit_sfx : AudioStream
## Played when it is destroyed.
@export var destroy_sfx : AudioStream

func has_trait(trait_script : Script) -> bool:
	for t in traits:
		if t and t.get_script() == trait_script:
			return true
	return false
