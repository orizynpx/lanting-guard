extends SceneLoaderClass
## The template's SceneLoader with a fade to black (SceneFader) before every scene change.

func change_scene_to_resource() -> void:
	await SceneFader.fade_out()
	super.change_scene_to_resource()

func change_scene_to_loading_screen() -> void:
	await SceneFader.fade_out()
	super.change_scene_to_loading_screen()

func reload_current_scene() -> void:
	await SceneFader.fade_out()
	super.reload_current_scene()
