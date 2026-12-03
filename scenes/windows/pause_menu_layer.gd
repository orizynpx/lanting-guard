extends CanvasLayer
## Run pause screen: buttons on the left (Lanjutkan, Pengaturan, Menu Utama), the player's inventory on
## the right (jukung blueprints, item cards, house modules), each with a tooltip.
## Opened by PauseMenuController (ui_cancel / the HUD pause button), which waits for visibility_changed.

const CARD_UI_SCENE : PackedScene = preload("res://scenes/game_scene/card/card_ui.tscn")
const FALLBACK_MAIN_MENU := "res://scenes/menus/main_menu/main_menu_with_animations.tscn"
const OPTIONS_SCENE : PackedScene = preload("res://scenes/windows/pause_menu_options_window.tscn")

@onready var resume_button : Button = %ResumeButton
@onready var options_button : Button = %OptionsButton
@onready var main_menu_button : Button = %MainMenuButton
@onready var blueprint_row : HFlowContainer = %BlueprintRow
@onready var item_title : Label = %ItemTitle
@onready var item_row : HFlowContainer = %ItemRow
@onready var module_title : Label = %ModuleTitle
@onready var module_row : HFlowContainer = %ModuleRow
@onready var main_menu_confirmation : Control = %MainMenuConfirmation
@onready var confirm_yes_button : Button = %ConfirmYesButton
@onready var confirm_no_button : Button = %ConfirmNoButton

var _was_paused : bool = false
var _ignore_cancel_release : bool = false
var _open_window : Control = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visibility_changed.connect(_on_visibility_changed)
	resume_button.pressed.connect(close)
	options_button.pressed.connect(_on_options_pressed)
	main_menu_button.pressed.connect(_on_main_menu_pressed)
	confirm_yes_button.pressed.connect(_on_main_menu_confirmed)
	confirm_no_button.pressed.connect(_close_confirmation)
	main_menu_confirmation.visible = false
	main_menu_button.visible = not _main_menu_path().is_empty()

func close() -> void:
	if visible:
		hide()

func _on_visibility_changed() -> void:
	if visible:
		_was_paused = get_tree().paused
		get_tree().paused = true
		# The press that opened the menu must not close it on release.
		_ignore_cancel_release = Input.is_action_pressed("ui_cancel")
		_close_confirmation()
		_build_inventory()
	else:
		Tooltips.hide_tooltip()
		get_tree().paused = _was_paused

func _unhandled_input(event : InputEvent) -> void:
	if not visible or not event.is_action_released("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if _ignore_cancel_release:
		_ignore_cancel_release = false
		return
	if _open_window == main_menu_confirmation:
		_close_confirmation()
		return
	if _open_window != null:
		return # the options window closes itself on ui_cancel
	close()

## Buttons

func _on_options_pressed() -> void:
	var window : Control = OPTIONS_SCENE.instantiate()
	window.visible = false
	add_child(window)
	window.show()
	_open_window = window
	await window.hidden
	_open_window = null
	window.queue_free()

func _on_main_menu_pressed() -> void:
	_open_window = main_menu_confirmation
	main_menu_confirmation.show()

func _close_confirmation() -> void:
	main_menu_confirmation.hide()
	if _open_window == main_menu_confirmation:
		_open_window = null

func _on_main_menu_confirmed() -> void:
	get_tree().paused = false
	SceneLoader.load_scene(_main_menu_path())

func _main_menu_path() -> String:
	var path : Variant = AppConfig.get("main_menu_scene_path")
	return path if path is String and not path.is_empty() else FALLBACK_MAIN_MENU

## Inventory

## Cards of the run; the combat stage provides its live deck (also when tested with F6).
func _inventory_cards() -> Array[CardResource]:
	var provider := get_tree().get_first_node_in_group(&"inventory_provider")
	if provider and provider.has_method("get_inventory_cards"):
		return provider.get_inventory_cards()
	if RunManager.has_active_run():
		return RunManager.get_deck()
	return []

func _build_inventory() -> void:
	for row in [blueprint_row, item_row, module_row]:
		for child in row.get_children():
			child.queue_free()
	var blueprints : Array[CardResource] = []
	var items : Array[CardResource] = []
	for card in _inventory_cards():
		if card == null:
			continue
		if card.type == CardResource.CardType.UNIT:
			blueprints.append(card)
		else:
			items.append(card)
	blueprints.sort_custom(func(a : CardResource, b : CardResource) -> bool: return a.card_name < b.card_name)
	for card in blueprints:
		blueprint_row.add_child(_card_view(card))
	if blueprints.is_empty():
		blueprint_row.add_child(_empty_slot("Belum ada"))
	item_title.text = "Barang (%d/%d)" % [items.size(), RunDeckOps.MAX_ITEM_CARDS]
	for card in items:
		item_row.add_child(_card_view(card))
	for i in range(items.size(), RunDeckOps.MAX_ITEM_CARDS):
		item_row.add_child(_empty_slot("Kosong"))
	var modules : Array[HouseModuleDefinition] = []
	if RunManager.has_active_run():
		modules = RunManager.get_modules()
	module_title.text = "Modul Rumah (%d)" % modules.size()
	for module in modules:
		if module:
			module_row.add_child(_module_view(module))
	if modules.is_empty():
		module_row.add_child(_empty_slot("Belum ada", Vector2(160, 60)))

func _card_view(card : CardResource) -> CardUI:
	var ui : CardUI = CARD_UI_SCENE.instantiate()
	ui.preview_mode = true
	ui.ready.connect(ui.setup.bind(card), CONNECT_ONE_SHOT)
	return ui

func _empty_slot(text : String, min_size : Vector2 = Vector2(160, 90)) -> Control:
	var slot := PanelContainer.new()
	slot.theme_type_variation = &"PanelDark"
	slot.custom_minimum_size = min_size
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.modulate.a = 0.6
	var label := Label.new()
	label.theme_type_variation = &"LabelSmall"
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	slot.add_child(label)
	return slot

## A house module: its icon (once drawn) and name on a dark chip.
func _module_view(module : HouseModuleDefinition) -> Control:
	var chip := PanelContainer.new()
	chip.theme_type_variation = &"PanelDark"
	chip.custom_minimum_size = Vector2(0, 60)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	chip.add_child(row)
	if module.texture:
		var icon := TextureRect.new()
		icon.texture = module.texture
		icon.custom_minimum_size = Vector2(60, 60)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)
	var label := Label.new()
	label.theme_type_variation = &"LabelSmall"
	label.text = module.display_name
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_vertical = Control.SIZE_FILL
	row.add_child(label)
	Tooltips.attach(chip, GameText.module_tooltip(module))
	return chip
