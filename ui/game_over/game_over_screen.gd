class_name GameOverScreen
extends Control
## Shown when the house's HP reaches 0. The run is over (cleared when shown); the player starts a
## new run (with the story intro, like "Mulai Baru" in the main menu) or goes back to the main menu.

const FADE_SECONDS := 0.6

var _busy : bool = false

## `floor_reached`: 1-based floor of the node where the run ended (0 = unknown).
func open(floor_reached : int) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.078, 0.063, 0.075, 0.92)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 20)
	center.add_child(box)

	var title := Label.new()
	title.theme_type_variation = &"LabelHuge"
	title.text = "Rumah Lanting Karam"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var body := Label.new()
	body.add_theme_color_override("font_color", Color.WHITE)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.text = "Sampah terlalu banyak. Galih kembali ke Desa Pisung untuk memperbaiki rumahnya."
	if floor_reached > 0:
		body.text += "\nPerjalanan berakhir di lantai %d." % floor_reached
	box.add_child(body)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 20)
	box.add_child(buttons)
	var new_run := Button.new()
	new_run.text = "Mulai Baru"
	new_run.focus_mode = Control.FOCUS_NONE
	new_run.pressed.connect(_on_new_run)
	buttons.add_child(new_run)
	var menu := Button.new()
	menu.text = "Menu Utama"
	menu.focus_mode = Control.FOCUS_NONE
	menu.pressed.connect(_on_main_menu)
	buttons.add_child(menu)

	# The run is over: nothing to continue from the main menu.
	RunManager.clear_run()
	GameState.reset()
	modulate.a = 0.0
	create_tween().set_ignore_time_scale(true).tween_property(self, "modulate:a", 1.0, FADE_SECONDS)

func _on_new_run() -> void:
	if _busy:
		return
	_busy = true
	CombatSceneTransitions.start_new_run()

func _on_main_menu() -> void:
	if _busy:
		return
	_busy = true
	CombatSceneTransitions.go_to_main_menu()
