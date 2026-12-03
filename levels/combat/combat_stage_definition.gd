class_name CombatStageDefinition
extends Resource
## A designed combat stage (sheet "Pertarungan").

enum Category { PENCEMARAN, PENCEMARAN_BESAR, SUMBER_PENCEMARAN }
enum Tier { EASY, MEDIUM, HARD, BOSS }

const CATEGORY_LABELS := {
	Category.PENCEMARAN: "Pencemaran",
	Category.PENCEMARAN_BESAR: "Pencemaran Besar",
	Category.SUMBER_PENCEMARAN: "Sumber Pencemaran",
}
const GRID_COLS := 9
const GRID_ROWS := 5
const MAX_WAVES := 3
## Arus per wave for stages that are not Sumber Pencemaran (GDD: 1–3).
const MAX_ARUS := 3

@export var display_name : String = ""
## Node types this stage can be used for. Medium/Hard stages may list both Pencemaran and Pencemaran Besar.
@export var categories : Array[Category] = [Category.PENCEMARAN]
@export var tier : Tier = Tier.EASY
@export var stones : Array[StoneDefinition] = []
@export var waves : Array[WaveDefinition] = []
@export var scrap_reward : int = 10

func is_boss() -> bool:
	return categories.has(Category.SUMBER_PENCEMARAN)

## Problems with this stage (empty = valid). Printed as warnings when the stage loads.
func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	var prefix := "Stage '%s': " % display_name

	if categories.is_empty():
		problems.append(prefix + "belum punya kategori.")
	if is_boss() and categories.size() > 1:
		problems.append(prefix + "Sumber Pencemaran tidak boleh punya kategori lain.")
	if waves.is_empty() or waves.size() > MAX_WAVES:
		problems.append(prefix + "jumlah gelombang harus 1–3 (sekarang %d)." % waves.size())
	if is_boss() and waves.size() != MAX_WAVES:
		problems.append(prefix + "Sumber Pencemaran harus punya tepat 3 gelombang.")

	var stone_cells := {}
	for s in stones:
		if s == null:
			problems.append(prefix + "ada batu kosong.")
			continue
		if s.cell.x < 0 or s.cell.x >= GRID_COLS or s.cell.y < 0 or s.cell.y >= GRID_ROWS:
			problems.append(prefix + "batu %s di luar grid 9x5." % str(s.cell))
		stone_cells[s.cell] = true

	var max_arus := GRID_ROWS if is_boss() else MAX_ARUS
	for w in waves.size():
		var wave := waves[w]
		var label := prefix + "gelombang %d " % (w + 1)
		if wave == null or wave.arus.is_empty():
			problems.append(label + "tidak punya arus.")
			continue
		if wave.arus.size() > max_arus:
			problems.append(label + "punya %d arus (maks %d)." % [wave.arus.size(), max_arus])
		var rows := {}
		for a in wave.arus:
			if a == null:
				problems.append(label + "punya arus kosong.")
				continue
			if rows.has(a.row):
				problems.append(label + "memakai baris %d dua kali." % (a.row + 1))
			rows[a.row] = true
			if a.trash.is_empty():
				problems.append(label + "arus baris %d tidak punya sampah." % (a.row + 1))
			if a.trash.has(null):
				problems.append(label + "arus baris %d punya sampah kosong." % (a.row + 1))
			if stone_cells.has(Vector2i(GRID_COLS - 1, a.row)):
				problems.append(label + "arus baris %d tertutup batu di kolom terakhir." % (a.row + 1))
	return problems
