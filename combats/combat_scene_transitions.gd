class_name CombatSceneTransitions
extends RefCounted

## The current node is finished: back to the map.
static func go_to_map() -> void:
	if RunManager.has_active_run():
		RunManager.complete_current_node()
	SceneLoader.load_scene("res://levels/map/map_view.tscn")

const FALLBACK_MAIN_MENU := "res://scenes/menus/main_menu/main_menu_with_animations.tscn"
const STORY_INTRO := "res://scenes/intro/intro_cutscene.tscn"
const DEFAULT_RUN_CONFIG := "res://levels/run/default_run_config.tres"

## Ends the run and opens the main menu the game uses (AppConfig).
static func go_to_main_menu() -> void:
	RunManager.clear_run()
	var path : Variant = AppConfig.get("main_menu_scene_path")
	SceneLoader.load_scene(path if path is String and not path.is_empty() else FALLBACK_MAIN_MENU)

## A fresh run, like "Mulai Baru" in the main menu: the story plays, then the map.
static func start_new_run() -> void:
	RunManager.start_new_run(load(DEFAULT_RUN_CONFIG))
	GameState.reset()
	GameState.start_game()
	SceneLoader.load_scene(STORY_INTRO)

## Sumber Pencemaran defeated: the run is won.
static func go_to_victory() -> void:
	SceneLoader.load_scene("res://scenes/end_credits/end_credits.tscn")
