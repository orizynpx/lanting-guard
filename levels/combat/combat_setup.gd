class_name CombatSetup
extends RefCounted
## Runtime copy of a stage with its modifier applied. Modifiers change this copy, never the .tres.

const BOSS_MAX_ARUS := 5
const MAX_ARUS_WITH_MODIFIER := 4

var stage : CombatStageDefinition
var rows : int = 5
var stones : Array[StoneDefinition] = []
var waves : Array[WaveDefinition] = []
var trash_hp_bonus : int = 0
var trash_speed_bonus : float = 0.0
## Hama Berlebihan: every Nth spawned trash starts with an Eceng Gondok shield (0 = off).
var hyacinth_every : int = 0
var scrap_reward : int = 0
var modifier : int = CombatModifier.Kind.NONE

static func from_stage(source : CombatStageDefinition, modifier_kind : int = CombatModifier.Kind.NONE, rng : RandomNumberGenerator = null) -> CombatSetup:
	var setup := CombatSetup.new()
	setup.stage = source
	setup.scrap_reward = source.scrap_reward
	for stone in source.stones:
		if stone:
			var copy := StoneDefinition.new()
			copy.cell = stone.cell
			copy.direction = stone.direction
			setup.stones.append(copy)
	for wave in source.waves:
		if wave:
			setup.waves.append(_copy_wave(wave))
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	CombatModifierOps.apply(setup, modifier_kind, rng)
	return setup

func is_boss() -> bool:
	return stage.is_boss()

func display_name() -> String:
	return stage.display_name

static func _copy_wave(wave : WaveDefinition) -> WaveDefinition:
	var copy := WaveDefinition.new()
	copy.spawn_interval = wave.spawn_interval
	for arus in wave.arus:
		if arus == null:
			continue
		var arus_copy := ArusSpawn.new()
		arus_copy.row = arus.row
		arus_copy.trash = arus.trash.duplicate()
		copy.arus.append(arus_copy)
	return copy
