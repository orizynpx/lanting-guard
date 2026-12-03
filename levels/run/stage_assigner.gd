class_name StageAssigner
extends RefCounted
## Gives every node of a new map what it needs: combat nodes a stage (+ a modifier for Pencemaran
## Besar), Peristiwa nodes an event. Stored as resource paths and ints so the map can be saved.

## Tier by floor (0-based): 0–1 Easy, 2–3 Medium, 4–5 Hard. The last floor is the boss.
static func tier_for_floor(floor_idx : int) -> int:
	if floor_idx <= 1:
		return CombatStageDefinition.Tier.EASY
	if floor_idx <= 3:
		return CombatStageDefinition.Tier.MEDIUM
	return CombatStageDefinition.Tier.HARD

static func assign(map_data : Dictionary, config : RunConfig, rng : RandomNumberGenerator) -> void:
	var nodes : Dictionary = map_data.get("nodes", {})
	for node_id in nodes.keys():
		var info : Dictionary = nodes[node_id]
		match int(info.get("type", -1)):
			MapGenerator.NodeType.COMBAT:
				_assign_stage(info, config, CombatStageDefinition.Category.PENCEMARAN, rng)
			MapGenerator.NodeType.ELITE:
				_assign_stage(info, config, CombatStageDefinition.Category.PENCEMARAN_BESAR, rng)
				var kinds := CombatModifier.rollable()
				info["modifier"] = kinds[rng.randi_range(0, kinds.size() - 1)]
			MapGenerator.NodeType.BOSS:
				_assign_stage(info, config, CombatStageDefinition.Category.SUMBER_PENCEMARAN, rng)
			MapGenerator.NodeType.EVENT:
				if not config.event_pool.is_empty():
					var event : EventResource = config.event_pool[rng.randi_range(0, config.event_pool.size() - 1)]
					info["event"] = event.resource_path

static func _assign_stage(info : Dictionary, config : RunConfig, category : int, rng : RandomNumberGenerator) -> void:
	var tier := CombatStageDefinition.Tier.BOSS
	if category != CombatStageDefinition.Category.SUMBER_PENCEMARAN:
		tier = tier_for_floor(int(info.get("floor", 0)))
	var candidates := _stages(config, category, tier)
	if candidates.is_empty():
		candidates = _stages(config, category, -1)
	if candidates.is_empty() and category == CombatStageDefinition.Category.SUMBER_PENCEMARAN:
		# No boss stage in the data yet (decision 10): use the hardest stage there is.
		candidates = _stages(config, CombatStageDefinition.Category.PENCEMARAN_BESAR, CombatStageDefinition.Tier.HARD)
	if candidates.is_empty():
		push_warning("Tidak ada stage untuk kategori %d" % category)
		return
	var stage : CombatStageDefinition = candidates[rng.randi_range(0, candidates.size() - 1)]
	info["stage"] = stage.resource_path
	info["waves"] = stage.waves.size()
	info["modifier"] = CombatModifier.Kind.NONE

## Stages of a category and tier (-1 = any tier).
static func _stages(config : RunConfig, category : int, tier : int) -> Array[CombatStageDefinition]:
	var result : Array[CombatStageDefinition] = []
	for stage in config.stages:
		if stage and stage.categories.has(category) and (tier == -1 or stage.tier == tier):
			result.append(stage)
	return result
