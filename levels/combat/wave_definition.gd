class_name WaveDefinition
extends Resource
## One wave (gelombang): the arus that are active and the trash each one spawns.

@export var arus : Array[ArusSpawn] = []
## Seconds between two trash in the same arus.
@export var spawn_interval : float = 2.0

func arus_rows() -> Array[int]:
	var rows : Array[int] = []
	for a in arus:
		if a:
			rows.append(a.row)
	return rows

func total_trash() -> int:
	var total := 0
	for a in arus:
		if a:
			total += a.trash.size()
	return total

## Distinct trash kinds of this wave, in first-seen order (for the "view trash" panel).
func trash_kinds() -> Array[TrashDefinition]:
	var kinds : Array[TrashDefinition] = []
	for a in arus:
		if a == null:
			continue
		for t in a.trash:
			if t and not kinds.has(t):
				kinds.append(t)
	return kinds
