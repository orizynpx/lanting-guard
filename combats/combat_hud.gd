class_name CombatHud
extends RefCounted
## House HP and scrap of the combat (shown by the shared run HUD). Energi, Slot Jukung and wave
## progress are drawn by the card panel gauges and the wave tracker.

var _run_hud : RunHud

func _init(run_hud : RunHud) -> void:
	_run_hud = run_hud

func show_health(current : int, max_health : int) -> void:
	_run_hud.show_hp(current, max_health)

func show_scrap(amount : int) -> void:
	_run_hud.show_scrap(amount)
