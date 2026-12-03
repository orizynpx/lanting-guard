class_name CombatModifierOps
extends RefCounted
## Applies a Pencemaran Besar modifier to a CombatSetup.

const NARROW_ROWS := 3
## Set on an ArusSpawn added by Lebih Banyak Arus (drawn in another colour).
const EXTRA_ARUS_META := &"extra_arus"

## Rows of the arus that Lebih Banyak Arus added to `wave`.
static func extra_arus_rows(wave : WaveDefinition) -> Array[int]:
	var rows : Array[int] = []
	if wave:
		for arus in wave.arus:
			if arus and arus.get_meta(EXTRA_ARUS_META, false):
				rows.append(arus.row)
	return rows

static func apply(setup : CombatSetup, kind : int, rng : RandomNumberGenerator) -> void:
	setup.modifier = kind
	match kind:
		CombatModifier.Kind.SAMPAH_TEBAL:
			setup.trash_hp_bonus += 2
		CombatModifier.Kind.ALIRAN_DERAS:
			setup.trash_speed_bonus += 0.6
		CombatModifier.Kind.LEBIH_BANYAK_ARUS:
			_add_arus(setup, rng)
		CombatModifier.Kind.SUNGAI_SEMPIT:
			_narrow_river(setup)
		CombatModifier.Kind.HAMA_BERLEBIHAN:
			setup.hyacinth_every = 3

## +1 arus in every wave, on a random free row that is not blocked by a boulder at the right edge.
## Its trash copies a random existing arus of that wave.
static func _add_arus(setup : CombatSetup, rng : RandomNumberGenerator) -> void:
	var cap := CombatSetup.BOSS_MAX_ARUS if setup.is_boss() else CombatSetup.MAX_ARUS_WITH_MODIFIER
	for wave in setup.waves:
		if wave.arus.is_empty() or wave.arus.size() >= cap:
			continue
		var used := wave.arus_rows()
		var free_rows : Array[int] = []
		for row in setup.rows:
			if not used.has(row) and not _has_stone(setup, Vector2i(CombatStageDefinition.GRID_COLS - 1, row)):
				free_rows.append(row)
		if free_rows.is_empty():
			continue
		var source : ArusSpawn = wave.arus[rng.randi_range(0, wave.arus.size() - 1)]
		var extra := ArusSpawn.new()
		extra.row = free_rows[rng.randi_range(0, free_rows.size() - 1)]
		extra.trash = source.trash.duplicate()
		extra.set_meta(EXTRA_ARUS_META, true)
		wave.arus.append(extra)

## Rows 1 and 5 are removed: everything in them moves one row toward the middle.
static func _narrow_river(setup : CombatSetup) -> void:
	setup.rows = NARROW_ROWS
	var stones_by_cell := {}
	for stone in setup.stones:
		stone.cell = Vector2i(stone.cell.x, _narrow_row(stone.cell.y))
		if not stones_by_cell.has(stone.cell):
			stones_by_cell[stone.cell] = stone
	setup.stones.clear()
	for stone in stones_by_cell.values():
		setup.stones.append(stone)
	for wave in setup.waves:
		var by_row := {}
		var kept : Array[ArusSpawn] = []
		for arus in wave.arus:
			var row := _narrow_row(arus.row)
			if by_row.has(row):
				by_row[row].trash.append_array(arus.trash)
			else:
				arus.row = row
				by_row[row] = arus
				kept.append(arus)
		wave.arus = kept

## Row in a 5-row river -> row in the 3-row river.
static func _narrow_row(row : int) -> int:
	return clampi(row, 1, 3) - 1

static func _has_stone(setup : CombatSetup, cell : Vector2i) -> bool:
	for stone in setup.stones:
		if stone.cell == cell:
			return true
	return false
