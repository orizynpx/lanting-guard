class_name RandomModuleEventEffect
extends EventEffect
## Gives a random house module the player does not own yet.

func describe() -> String:
	return "Dapat 1 modul rumah acak"

func can_apply() -> bool:
	return not RunManager.filter_unowned_modules(RunManager.get_config().module_pool).is_empty()

func apply() -> void:
	var modules := RunManager.filter_unowned_modules(RunManager.get_config().module_pool)
	if not modules.is_empty():
		RunManager.add_module(modules[randi_range(0, modules.size() - 1)])
