class_name RunMapProgressOps
extends RefCounted

## Scene of each map node type.
const NODE_SCENES := {
	MapGenerator.NodeType.COMBAT: "res://scenes/game_scene/stage/combat_stage.tscn",
	MapGenerator.NodeType.ELITE: "res://scenes/game_scene/stage/combat_stage.tscn",
	MapGenerator.NodeType.BOSS: "res://scenes/game_scene/stage/combat_stage.tscn",
	MapGenerator.NodeType.MARKET: "res://levels/shop/shop_stage.tscn",
	MapGenerator.NodeType.WORKSHOP: "res://levels/workshop/workshop_stage.tscn",
	MapGenerator.NodeType.EVENT: "res://levels/event/event_stage.tscn",
}

static func set_current_node_id(state : RunManager, node_id : String) -> void:
	state.current_node_id = node_id
	if not node_id.is_empty() and node_id not in state.visited_node_ids:
		state.visited_node_ids.append(node_id)

static func scene_for_node_type(type : int) -> String:
	return NODE_SCENES.get(type, "")

## Everything a node can change (HP, scrap, deck, stats, modules, the dermaga's next-combat bonus).
static func snapshot(state : RunManager) -> Dictionary:
	return {
		"current_hp": state.current_hp,
		"max_hp": state.max_hp,
		"scrap": state.scrap,
		"deck": state.deck.duplicate(),
		"max_energy": state.max_energy,
		"wave_energy": state.wave_energy,
		"energy_regen_seconds": state.energy_regen_seconds,
		"max_slots": state.max_slots,
		"modules": state.modules.duplicate(),
		"next_combat_bonus_slots": state.next_combat_bonus_slots,
	}

static func restore(state : RunManager, data : Dictionary) -> void:
	if data.is_empty():
		return
	state.current_hp = data.get("current_hp", state.current_hp)
	state.max_hp = data.get("max_hp", state.max_hp)
	state.scrap = data.get("scrap", state.scrap)
	state.deck.assign(data.get("deck", state.deck))
	state.max_energy = data.get("max_energy", state.max_energy)
	state.wave_energy = data.get("wave_energy", state.wave_energy)
	state.energy_regen_seconds = data.get("energy_regen_seconds", state.energy_regen_seconds)
	state.max_slots = data.get("max_slots", state.max_slots)
	state.modules.assign(data.get("modules", state.modules))
	state.next_combat_bonus_slots = data.get("next_combat_bonus_slots", state.next_combat_bonus_slots)
