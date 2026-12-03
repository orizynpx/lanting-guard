class_name RunModuleOps
extends RefCounted
## House modules: permanent stat changes are applied once when the module is added.

static func owns(state : RunManager, module_id : String) -> bool:
	for module in state.modules:
		if module and module.module_id == module_id:
			return true
	return false

static func add(state : RunManager, module : HouseModuleDefinition) -> bool:
	if module == null or owns(state, module.module_id):
		return false
	state.modules.append(module)
	match module.effect:
		HouseModuleDefinition.Effect.MAX_HP:
			state.max_hp += module.value
			state.current_hp += module.value
		HouseModuleDefinition.Effect.MAX_SLOTS:
			state.max_slots += module.value
		HouseModuleDefinition.Effect.MAX_ENERGY:
			state.max_energy += module.value
		HouseModuleDefinition.Effect.WAVE_ENERGY:
			state.wave_energy += module.value
	return true

static func total_value(state : RunManager, effect : HouseModuleDefinition.Effect) -> int:
	var total := 0
	for module in state.modules:
		if module and module.effect == effect:
			total += module.value
	return total
