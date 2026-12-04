extends Node

signal level_lost
signal level_won(level_path : String)
@warning_ignore("unused_signal")
signal level_changed(level_path : String)

@export var debug : bool
@export_file("*.tscn") var next_level_path : String
@export var enemy_scene : PackedScene

@export var combat_music : AudioStream = preload("res://assets/audio/music/music_theme.mp3")

## Stage used when this scene runs without a map node (F6). Fase 6 reads the node's stage instead.
@export var test_stage : CombatStageDefinition = preload("res://levels/combat/stages/easy_a.tres")
@export var test_modifier : CombatModifier.Kind = CombatModifier.Kind.NONE
## Always use Test Stage / Test Modifier, even inside a run. Running only this scene (F6) does this
## on its own.
@export var force_test_setup : bool = false

## Deck used when this scene runs without an active run (e.g. F6 testing).
@export var test_run_config : RunConfig = preload("res://levels/run/default_run_config.tres")

@onready var reward_phase : RewardPhase = %RewardPhase
@onready var player : PlayerEntity = %Player
@onready var card_panel : CombatCardPanel = %CardPanel
@onready var hand_ui : HandUI = card_panel.hand_ui
@onready var start_button : Button = %StartButton
@onready var start_banner : Label = %StartBanner
@onready var run_hud : RunHud = %RunHud
@onready var drag_layer : CanvasLayer = %DragLayer
@onready var drop_preview : CardDropPreview = %DropPreview
@onready var world_viewport : SubViewport = %WorldViewport
@onready var world_viewport_container : SubViewportContainer = %WorldViewportContainer
@onready var world_node : Node2D = %World
@onready var trash_preview_panel : TrashPreviewPanel = %TrashPreviewPanel

var world := ECSWorld.new()
var systems : Array[ECSSystem] = []

var _deck : Deck
var _player_id : int = -1
var _game_over : bool = false
var _grid : RiverGrid
var _setup : CombatSetup
var _range_preview : RangePreview
var _spawn_preview : SpawnPreview
var _arus_currents : ArusCurrents
var _combat_sfx : CombatSfx
var _item_fx : ItemFx
var _destination_pulse : Tween
## World x offset from the safe area (camera hole on the right) and from the "Lihat Sampah" pan.
var _safe_offset_x : float = 0.0
var _camera_pan : float = 0.0
var _pan_tween : Tween
var _scouting : bool = false

var _phase_controller : CombatPhaseController
var _wave_spawner : WaveSpawner
var _unit_placement : UnitPlacementService
var _selection : UnitSelectionController
var _card_play : CardPlayController
var _lifecycle : EntityLifecycleHandler
var _scrap : ScrapEconomy
var _energy : EnergyEconomy
var _slots : SlotEconomy
var _hud : CombatHud
var _reward : RewardCoordinator
var _speed : GameSpeedController
var _tap : CardTapSelection
## Left of the pause button: wave detail in preparation, fast forward in combat.
var _action_button : Button
var _starting : bool = false
## "Tahap Persiapan" / "Tahap Pertarungan", left of the action button.
var _phase_label : Label
## Slot Jukung added for this combat only (Overclocking at the dermaga, Energi overflow).
var _temp_slots_overclock : int = 0
var _temp_slots_overflow : int = 0
var _panel_ready : bool = false
var _wave_bar : WaveProgressBar
var _wave_tracker : HBoxContainer

const ICON_TRASH_BAG : Texture2D = preload("res://assets/sprites/ui/hud/icon_trash_bag.png")
const ICON_BOSS : Texture2D = preload("res://assets/sprites/ui/hud/icon_boss.png")

const ICON_SLOT : Texture2D = preload("res://assets/sprites/ui/hud/icon_slot_jukung.png")
const PHASE_TEXT := {
	CombatPhaseController.Phase.PREPARATION: "Tahap Persiapan",
	CombatPhaseController.Phase.COMBAT: "Tahap Pertarungan",
}

const ICON_DETAIL : Texture2D = preload("res://assets/sprites/ui/hud/btn_icon_detail_enemy.png")
const ICON_SPEED : Array[Texture2D] = [
	preload("res://assets/sprites/ui/hud/btn_icon_ff_off.png"),
	preload("res://assets/sprites/ui/hud/btn_icon_ff_2x.png"),
	preload("res://assets/sprites/ui/hud/btn_icon_ff_3x.png"),
]
const START_BANNER_TEXT := "Pembersihan Dimulai!"

func _ready() -> void:
	add_to_group(&"inventory_provider")
	_setup = _build_setup()
	_grid = RiverGrid.new(_setup.rows)
	_grid.set_stones(_setup.stones)
	var projectile_spawner := ProjectileSpawner.new(world_node)
	systems = [
		SlowSystem.new(),
		StunSystem.new(),
		MarkSystem.new(),
		MudTileSystem.new(_grid),
		EnrageSystem.new(),
		HyacinthSystem.new(),
		CurrentMotionSystem.new(_grid),
		GridAttackSystem.new(_grid, projectile_spawner),
		ProjectileSystem.new(_grid),
		ContactSystem.new(_grid),
		JukungShieldSystem.new(),
		MotionSystem.new(),
		HealthSystem.new(),
		RenderSyncSystem.new(),
	]
	
	player.position = _grid.base_position()

	MusicDirector.play_calm()

	player.setup(world)
	_player_id = player.entity_id
	if RunManager.has_active_run():
		var health := player.get_health()
		health.max = RunManager.get_max_hp()
		health.current = RunManager.get_hp()
	_grid.base_entity_id = _player_id
	_spawn_grid_visuals()
	_range_preview = RangePreview.new()
	_range_preview.grid = _grid
	world_node.add_child(_range_preview)
	world_node.move_child(_range_preview, 1)

	_spawn_preview = SpawnPreview.new()
	world_node.add_child(_spawn_preview)
	trash_preview_panel.close_requested.connect(_close_trash_preview)

	_deck = Deck.new(_get_starting_deck())
	var config := _run_config()
	hand_ui.ready_cards = config.item_queue_ready_cards
	hand_ui.wait_seconds = config.item_queue_wait_seconds
	hand_ui.card_play_requested.connect(_on_card_play_requested)
	drop_preview.world = world
	drop_preview.world_to_screen = _world_to_screen
	drop_preview.screen_to_world = _screen_to_world
	drop_preview.grid = _grid
	hand_ui.card_drag_started.connect(_on_card_drag_started)
	hand_ui.card_drag_updated.connect(_on_card_drag_updated)
	hand_ui.card_drag_ended.connect(_on_card_drag_ended)

	_build_controllers()
	
	hand_ui.setup(_deck, drag_layer)
	_deck.set_hand_provider(hand_ui.get_cards_in_hand)

	level_won.connect(_on_combat_won)
	level_lost.connect(_on_combat_lost)
	start_button.pressed.connect(_on_start_button_pressed)

	run_hud.set_left_clearance(CombatCardPanel.RIGHT_EDGE * PixelArt.SCALE + 2 * PixelArt.SCALE)
	_attach_panel_tooltips()
	_build_wave_tracker()
	_apply_phase(_phase_controller.phase)
	_panel_ready = true
	_update_health_bar()
	_update_slot_buff()

func _spawn_grid_visuals() -> void:
	var arena_tiles := ArenaTiles.new()
	arena_tiles.grid = _grid
	arena_tiles.z_index = -5 # above ArenaBackground (-10), below everything else
	world_node.add_child(arena_tiles)
	_arus_currents = ArusCurrents.new()
	_arus_currents.grid = _grid
	_arus_currents.z_index = -4 # above ArenaTiles (-5), below boulders, units and trash
	world_node.add_child(_arus_currents)
	var debug_view := RiverGridDebugView.new()
	debug_view.grid = _grid
	world_node.add_child(debug_view)
	world_node.move_child(debug_view, 0)
	for stone in _setup.stones:
		var stone_entity := StoneEntity.new()
		world_node.add_child(stone_entity)
		stone_entity.setup(world, _grid, stone)

func _build_setup() -> CombatSetup:
	var stage := test_stage
	var modifier := int(test_modifier)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	if RunManager.has_active_run() and not _uses_test_setup():
		var info := RunManager.get_current_node()
		var path : String = info.get("stage", "")
		if not path.is_empty():
			stage = load(path)
			modifier = int(info.get("modifier", CombatModifier.Kind.NONE))
			rng.seed = RunManager.get_map_seed() + hash(RunManager.get_current_node_id())
	for problem in stage.validate():
		push_warning(problem)
	return CombatSetup.from_stage(stage, modifier, rng)

## True when testing this scene: Force Test Setup is on, or the editor ran this scene alone (F6),
## which passes the scene path on the command line.
func _uses_test_setup() -> bool:
	if force_test_setup:
		return true
	if not OS.has_feature("editor"):
		return false
	for arg in OS.get_cmdline_args():
		if arg == scene_file_path:
			return true
	return false

func _build_controllers() -> void:
	_phase_controller = CombatPhaseController.new()
	_phase_controller.phase_changed.connect(_apply_phase)

	_wave_spawner = WaveSpawner.new(world, world_node, enemy_scene, _grid, _setup)
	_wave_spawner.wave_cleared.connect(_on_wave_cleared)
	_wave_spawner.all_waves_cleared.connect(_on_all_waves_cleared)

	_unit_placement = UnitPlacementService.new(world, world_node, _grid)

	var drop_zone := DropZoneValidator.new(_grid)

	_selection = UnitSelectionController.new(world, _unit_placement, _phase_controller, drop_zone)
	_selection.selection_changed.connect(_on_selection_changed)
	_selection.drag_moved.connect(_on_unit_drag_moved)
	
	_scrap = ScrapEconomy.new()
	_scrap.scrap_changed.connect(_hud_show_scrap)
	
	_energy = EnergyEconomy.new()
	_energy.overflow_bonus_slots.connect(_on_overflow_bonus_slots)

	_slots = SlotEconomy.new()
	_slots.slots_changed.connect(func(_used : int, _max : int) -> void: Tooltips.refresh())

	_card_play = CardPlayController.new(_phase_controller, _unit_placement, world, hand_ui, drop_zone, _scrap, _energy, _slots, _grid, world_node)
	_item_fx = ItemFx.new(world_node, self, _world_to_screen, card_panel.energy_bar)
	_card_play.fx = _item_fx
	_card_play.destination_requested.connect(_on_item_destination_requested)
	_card_play.destination_finished.connect(_on_item_destination_finished)

	_lifecycle = EntityLifecycleHandler.new(world, _player_id, _deck, _unit_placement, _selection, _slots)
	_combat_sfx = CombatSfx.new(world, _player_id, _lifecycle, _card_play)
	_lifecycle.player_died.connect(_on_player_died)
	_lifecycle.trash_destroyed.connect(_on_trash_destroyed)
	_selection.unit_retracted.connect(_lifecycle.retract_unit)

	_hud = CombatHud.new(run_hud)

	_reward = RewardCoordinator.new(reward_phase, _deck, next_level_path)
	_reward.victory_confirmed.connect(func(path : String) -> void: level_won.emit(path))
	_init_economies()
	

	_tap = CardTapSelection.new()
	SafeArea.changed.connect(_on_safe_area_changed)
	_on_safe_area_changed(SafeArea.mirrored)

	_speed = GameSpeedController.new()
	_speed.speed_changed.connect(_on_speed_changed)
	_phase_label = _make_phase_chip()
	_action_button = _make_icon_button()
	_action_button.pressed.connect(_on_action_button_pressed)
	Tooltips.attach(_action_button, _action_button_tooltip)
	run_hud.add_action_button(_action_button)
	_speed.reset()

## Energi, slot and scrap start from the run's stats (or the test config when run with F6).
func _init_economies() -> void:
	_scrap.initialize()
	if RunManager.has_active_run():
		_energy.initialize(RunManager.get_max_energy(), RunManager.get_wave_energy(), RunManager.get_energy_regen_seconds())
		_temp_slots_overclock = RunManager.take_next_combat_bonus_slots()
		_slots.initialize(RunManager.get_max_slots() + _temp_slots_overclock)
		_slots.protected_losses = RunManager.module_value(HouseModuleDefinition.Effect.THERMAL_PASTE)
	else:
		_energy.initialize(test_run_config.starting_max_energy, test_run_config.starting_wave_energy, test_run_config.energy_regen_seconds)
		_slots.initialize(test_run_config.starting_max_slots)

func _exit_tree() -> void:
	MusicDirector.play_calm()
	Engine.time_scale = 1.0

func _run_config() -> RunConfig:
	return RunManager.get_config() if RunManager.has_active_run() else test_run_config

## The panel gauges follow the economies every frame (the Energi bar fills smoothly).
func _process(_delta : float) -> void:
	if _energy == null:
		return
	card_panel.energy_bar.set_state(_energy.progress(), _energy.max_energy, _energy.overflow / EnergyEconomy.OVERFLOW_CAPACITY)
	# Jamu: the bar is dimmed while Energi regenerates slower.
	card_panel.energy_bar.self_modulate = Color(0.7, 0.75, 0.85) if _energy.is_regen_slowed() else Color.WHITE
	card_panel.slot_column.set_state(_slots.used_slots, _slots.max_slots)
	hand_ui.set_energy(_energy.progress(), _energy.energy)
	if _wave_bar:
		_wave_bar.set_state(_wave_spawner.total_waves(), _wave_spawner.progress())

func _get_starting_deck() -> Array[CardResource]:
	if RunManager.has_active_run():
		return RunManager.get_deck()
	return test_run_config.starting_deck.duplicate()

func _physics_process(delta : float) -> void:
	if _game_over:
		return
	_energy.process(delta)
	_wave_spawner.process(delta)
	for system in systems:
		system.process(world, delta)
	_update_health_bar()

func _unhandled_input(event : InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if _card_play.has_pending():
				_card_play.handle_pending_press(_screen_to_world(event.global_position))
				return
			if _tap.has_selection():
				_play_selected_card(event.global_position)
				return
			_selection.handle_press(_screen_to_world(event.global_position))
		else:
			_selection.handle_release(_screen_to_world(event.global_position))
	elif event is InputEventMouseMotion:
		_selection.handle_motion(_screen_to_world(event.global_position))
	elif event is InputEventScreenTouch:
		if event.pressed:
			if _card_play.has_pending():
				_card_play.handle_pending_press(_screen_to_world(event.position))
				return
			if _tap.has_selection():
				_play_selected_card(event.position)
				return
			_selection.handle_press(_screen_to_world(event.position))
		else:
			_selection.handle_release(_screen_to_world(event.position))
	elif event is InputEventScreenDrag:
		_selection.handle_motion(_screen_to_world(event.position))

## Coordinate conversion between the outer (HUD/input) canvas and WorldViewport's local space

func _screen_to_world(pos : Vector2) -> Vector2:
	var scale := Vector2(world_viewport.size) / world_viewport_container.size
	return (pos - world_viewport_container.global_position) * scale - world_node.position

func _world_to_screen(pos : Vector2) -> Vector2:
	var scale := world_viewport_container.size / Vector2(world_viewport.size)
	return (pos + world_node.position) * scale + world_viewport_container.global_position

## Camera hole on the right: move the whole river 8 px left so it clears the 16 px right padding.
func _on_safe_area_changed(mirrored : bool) -> void:
	_safe_offset_x = -float(SafeArea.PAD_LEFT - SafeArea.PAD_RIGHT) if mirrored else 0.0
	_apply_world_offset()

func _apply_world_offset() -> void:
	world_node.position.x = _safe_offset_x - _camera_pan

func _set_camera_pan(value : float) -> void:
	_camera_pan = value
	_apply_world_offset()

## Lihat Sampah

const PAN_SECONDS := 0.35

func _toggle_trash_preview() -> void:
	if _scouting:
		_close_trash_preview()
	else:
		_open_trash_preview()

## Pans right so the coming wave, queued per arus beyond the grid, is in view.
func _open_trash_preview() -> void:
	var wave := _wave_spawner.upcoming_wave()
	_scouting = true
	_tap.clear()
	_selection.cancel_drag()
	_spawn_preview.show_wave(_grid, wave)
	trash_preview_panel.open(_wave_spawner.current_wave + 1)
	var queue_right := _grid.origin.x + (_grid.cols + _spawn_preview.columns_needed()) * _grid.cell_size.x
	var view_right := float(world_viewport.size.x - SafeArea.right())
	var target := maxf(0.0, queue_right - view_right)
	_pan_to(target, func() -> void:
		if _scouting:
			trash_preview_panel.place_targets(_spawn_preview, _grid.cell_size, _world_to_screen))

## Pans back to the river; `instant` skips the animation (phase change, game over).
func _close_trash_preview(instant : bool = false) -> void:
	if not _scouting and _camera_pan == 0.0:
		return
	_scouting = false
	trash_preview_panel.close()
	Tooltips.hide_tooltip()
	if instant:
		if _pan_tween:
			_pan_tween.kill()
		_set_camera_pan(0.0)
		_spawn_preview.clear()
		return
	_pan_to(0.0, func() -> void:
		if not _scouting:
			_spawn_preview.clear())

func _pan_to(target : float, on_done : Callable) -> void:
	if _pan_tween:
		_pan_tween.kill()
	_pan_tween = create_tween().set_ignore_time_scale(true)
	_pan_tween.tween_method(_set_camera_pan, _camera_pan, target, PAN_SECONDS) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_pan_tween.tween_callback(on_done)
## Inventory shown in the pause menu (live deck, also when the scene runs without a run).
func get_inventory_cards() -> Array[CardResource]:
	return _deck.get_all_cards() if _deck else []

## Phase

## Preparation: plays the start banner, then the wave begins. Combat (debug only): back to preparation.
func _on_start_button_pressed() -> void:
	if _starting or _game_over:
		return
	if _phase_controller.is_combat():
		_phase_controller.toggle()
		return
	_starting = true
	start_button.visible = false
	_close_trash_preview(true)
	_tap.clear()
	_card_play.cancel_pending()
	_selection.cancel_drag()
	_update_action_button()
	await _play_start_banner()
	_starting = false
	if _game_over or not _phase_controller.is_preparation():
		return
	_phase_controller.set_phase(CombatPhaseController.Phase.COMBAT)

## "Pembersihan Dimulai!" pops in, holds, and fades before the trash starts coming (like PvZ).
func _play_start_banner() -> void:
	start_banner.text = START_BANNER_TEXT
	start_banner.pivot_offset = start_banner.size * 0.5
	start_banner.scale = Vector2(0.4, 0.4)
	start_banner.modulate.a = 0.0
	start_banner.visible = true
	var tween := create_tween().set_ignore_time_scale(true)
	tween.tween_property(start_banner, "modulate:a", 1.0, 0.15)
	tween.parallel().tween_property(start_banner, "scale", Vector2(1.1, 1.1), 0.3) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(start_banner, "scale", Vector2.ONE, 0.1)
	tween.tween_interval(0.9)
	tween.tween_property(start_banner, "modulate:a", 0.0, 0.3)
	tween.parallel().tween_property(start_banner, "scale", Vector2(1.15, 1.15), 0.3)
	await tween.finished
	start_banner.visible = false

func _apply_phase(phase : int) -> void:
	_tap.clear()
	var prep := phase == CombatPhaseController.Phase.PREPARATION
	if prep:
		_speed.reset()
		start_button.text = "Mulai"
		start_button.visible = not _game_over
		MusicDirector.play_calm()
	else:
		_close_trash_preview(true)
		start_button.text = "Persiapan"
		start_button.visible = debug
		MusicDirector.play_combat(combat_music)
	_phase_label.text = PHASE_TEXT[phase]
	_update_action_button()
	var card_type := CardResource.CardType.UNIT if prep else CardResource.CardType.ITEM
	# The panel flips to its other face; the cards change while it is edge-on.
	card_panel.show_phase(phase, _panel_ready, hand_ui.show_type.bind(card_type))
	_deck.set_active_type(card_type)
	if prep:
		_card_play.cancel_pending()
		_unit_placement.clear_summons()
		_wave_spawner.preview_upcoming_wave()
		_arus_currents.extra_rows = CombatModifierOps.extra_arus_rows(_wave_spawner.upcoming_wave())
		_energy.end_phase()
	else:
		_selection.cancel_drag()
		_energy.begin_phase()
		var wave := _wave_spawner.upcoming_wave()
		_wave_spawner.start_next_wave()
		_arus_currents.extra_rows = CombatModifierOps.extra_arus_rows(wave)

## Card plays

func _on_card_play_requested(card : CardResource, drop_global_position : Vector2, card_ui : CardUI) -> void:
	if _tap.is_tap(drop_global_position):
		hand_ui.cancel_play(card_ui)
		_range_preview.hide_range()
		drop_preview.finish()
		_tap.toggle(card, card_ui)
		return
	_tap.clear()
	_card_play.handle_play(card, _screen_to_world(drop_global_position), card_ui)

## Tap -> tap: plays the selected hand card at the tapped spot (same rules as a drag).
func _play_selected_card(screen_position : Vector2) -> void:
	var card := _tap.card()
	var card_ui := _tap.card_ui()
	_tap.clear()
	_card_play.handle_play(card, _screen_to_world(screen_position), card_ui)

func _on_card_drag_started(card : CardResource, global_position : Vector2) -> void:
	_tap.drag_started(global_position)
	if card.type == CardResource.CardType.UNIT:
		_update_unit_card_preview(card, global_position)
		return
	if not _phase_controller.is_combat():
		return
	drop_preview.begin(card, global_position)

func _on_card_drag_updated(card : CardResource, global_position : Vector2) -> void:
	if card.type == CardResource.CardType.UNIT:
		_update_unit_card_preview(card, global_position)
		return
	drop_preview.update_target(global_position)

## Dayung: the tiles the jukung can be rowed to pulse until one is chosen.
func _on_item_destination_requested(origin_cell : Vector2i, offsets : Array[Vector2i]) -> void:
	_range_preview.show_range(origin_cell, offsets)
	if _destination_pulse:
		_destination_pulse.kill()
	_destination_pulse = create_tween().set_loops()
	_destination_pulse.tween_property(_range_preview, "modulate:a", 0.45, 0.35)
	_destination_pulse.tween_property(_range_preview, "modulate:a", 1.0, 0.35)

func _on_item_destination_finished() -> void:
	if _destination_pulse:
		_destination_pulse.kill()
		_destination_pulse = null
	_range_preview.modulate.a = 1.0
	_range_preview.hide_range()

func _on_card_drag_ended(_card : CardResource) -> void:
	_range_preview.hide_range()
	drop_preview.finish()

## Waves

func _on_wave_cleared(_wave : int) -> void:
	if _game_over:
		return
	_unit_placement.heal_all_units()
	_phase_controller.set_phase(CombatPhaseController.Phase.PREPARATION)

func _on_all_waves_cleared() -> void:
	if _game_over:
		return
	_game_over = true
	_speed.reset()
	start_button.visible = false
	if _setup.is_boss() or _is_boss_node():
		_win_run()
		return
	_scrap.collect(_setup.scrap_reward)
	_reward.show_victory_reward(_reward_category(), _setup.scrap_reward)

## True on the Sumber Pencemaran node, even while it still uses a fallback stage (no boss stage yet).
func _is_boss_node() -> bool:
	return RunManager.has_active_run() and int(RunManager.get_current_node().get("type", -1)) == MapGenerator.NodeType.BOSS

## Pencemaran Besar gives a jukung, Pencemaran an item.
func _reward_category() -> int:
	if RunManager.has_active_run() and int(RunManager.get_current_node().get("type", -1)) == MapGenerator.NodeType.ELITE:
		return CombatStageDefinition.Category.PENCEMARAN_BESAR
	return CombatStageDefinition.Category.PENCEMARAN

func _win_run() -> void:
	RunManager.end_run()
	GameState.reset()
	CombatSceneTransitions.go_to_victory()

## Entity lifecycle

func _on_trash_destroyed(entity_id : int) -> void:
	# Senter: the Energi for a marked trash flies to the Energi bar.
	var mark : MarkComponent = world.get_component(entity_id, MarkComponent)
	var node := world.get_node(entity_id)
	if mark and node and _item_fx:
		_item_fx.energy_to_bar(node.position, mark.energy_reward)
	TrashTraitOps.on_destroyed(world, _grid, entity_id, _energy)

func _on_player_died() -> void:
	if _game_over:
		return
	_game_over = true
	_speed.reset()
	call_deferred("emit_signal", "level_lost")

## HUD

func _update_health_bar() -> void:
	var health := player.get_health()
	if health:
		_hud.show_health(health.current, health.max)
		if RunManager.has_active_run():
			RunManager.sync_hp(health.current, health.max)

func _hud_show_scrap(amount : int) -> void:
	_hud.show_scrap(amount)


## Overflow bonus: Slot Jukung until this combat ends, shown as a buff next to the scrap.
func _on_overflow_bonus_slots(amount : int) -> void:
	_slots.add_bonus(amount)
	_temp_slots_overflow += amount
	_update_slot_buff()

func _update_slot_buff() -> void:
	var total := _temp_slots_overclock + _temp_slots_overflow
	if total <= 0:
		run_hud.clear_buff(&"temp_slots")
		return
	var sources : PackedStringArray = []
	if _temp_slots_overclock > 0:
		sources.append("+%d dari Overclocking di Dermaga" % _temp_slots_overclock)
	if _temp_slots_overflow > 0:
		sources.append("+%d dari Luapan Energi" % _temp_slots_overflow)
	run_hud.set_buff(&"temp_slots", ICON_SLOT, "+%d" % total, {
		"title": "Slot Jukung Tambahan",
		"body": "Berlaku sampai pertarungan ini selesai.\n" + "\n".join(sources),
	})

## Bottom of the safe area, the bar centred between the card panel and the Mulai button:
## [node type icon] [wave progress] [combat modifier, Pencemaran Besar only].
func _build_wave_tracker() -> void:
	_wave_tracker = HBoxContainer.new()
	_wave_tracker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wave_tracker.add_theme_constant_override("separation", 2 * PixelArt.SCALE)
	run_hud.get_parent().add_child(_wave_tracker)
	run_hud.get_parent().move_child(_wave_tracker, run_hud.get_index())
	var node_type := int(RunManager.get_current_node().get("type", MapGenerator.NodeType.COMBAT)) if RunManager.has_active_run() else MapGenerator.NodeType.COMBAT
	var icon := TextureRect.new()
	icon.texture = ICON_BOSS if node_type == MapGenerator.NodeType.BOSS or _setup.is_boss() else ICON_TRASH_BAG
	icon.custom_minimum_size = icon.texture.get_size() * PixelArt.SCALE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.size_flags_vertical = Control.SIZE_SHRINK_END
	_wave_tracker.add_child(icon)
	Tooltips.attach(icon, { "title": MapGenerator.node_type_label(node_type), "body": "%d gelombang sampah." % _wave_spawner.total_waves() })
	var bar_box := Control.new()
	bar_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_box.custom_minimum_size = Vector2(WaveProgressBar.SIZE.x, 12) * PixelArt.SCALE
	bar_box.size_flags_vertical = Control.SIZE_SHRINK_END
	_wave_tracker.add_child(bar_box)
	_wave_bar = WaveProgressBar.new()
	_wave_bar.position = Vector2(0, 2) * PixelArt.SCALE
	bar_box.add_child(_wave_bar)
	Tooltips.attach(_wave_bar, func() -> Dictionary:
		var shown := mini(maxi(_wave_spawner.current_wave, 1), _wave_spawner.total_waves())
		return { "title": "Gelombang %d/%d" % [shown, _wave_spawner.total_waves()],
			"body": "Terisi dari kanan setiap kali sampah dibersihkan. Satu ruas = satu gelombang." })
	if _setup.modifier != CombatModifier.Kind.NONE:
		var chip := PanelContainer.new()
		chip.theme_type_variation = &"PanelDark"
		chip.custom_minimum_size = Vector2(0, 12 * PixelArt.SCALE)
		chip.size_flags_vertical = Control.SIZE_SHRINK_END
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", PixelArt.SCALE)
		chip.add_child(row)
		var modifier_icon := CombatModifier.icon(_setup.modifier)
		if modifier_icon:
			row.add_child(PixelArt.make_rect(modifier_icon, modifier_icon.get_size() * PixelArt.SCALE))
		var label := Label.new()
		label.theme_type_variation = &"LabelSmall"
		label.text = CombatModifier.LABELS[_setup.modifier]
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(label)
		_wave_tracker.add_child(chip)
		Tooltips.attach(chip, { "title": CombatModifier.LABELS[_setup.modifier], "body": CombatModifier.DESCRIPTIONS[_setup.modifier] })
	_place_wave_tracker.call_deferred()
	start_button.resized.connect(_place_wave_tracker)

func _place_wave_tracker() -> void:
	if _wave_tracker == null:
		return
	var px := PixelArt.SCALE
	var panel_right := float(CombatCardPanel.RIGHT_EDGE * px)
	var bar_width := WaveProgressBar.SIZE.x * px
	var center := (panel_right + start_button.global_position.x) * 0.5
	var bar_left := roundf((center - bar_width * 0.5) / px) * px
	var safe_bottom := get_viewport().get_visible_rect().size.y - SafeArea.bottom() * px
	_wave_tracker.reset_size()
	var icon_width := (_wave_tracker.get_child(0) as Control).get_combined_minimum_size().x
	_wave_tracker.position = Vector2(bar_left - icon_width - 2 * px, safe_bottom - _wave_tracker.size.y)

func _make_phase_chip() -> Label:
	var chip := PanelContainer.new()
	chip.theme_type_variation = &"PanelDark"
	chip.custom_minimum_size = Vector2(0, 60)
	var label := Label.new()
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	chip.add_child(label)
	Tooltips.attach(chip, func() -> Dictionary:
		var wave := _wave_spawner.current_wave if _phase_controller.is_combat() else _wave_spawner.current_wave + 1
		var body := "Gelombang %d dari %d." % [mini(wave, _wave_spawner.total_waves()), _wave_spawner.total_waves()]
		if _setup.modifier != CombatModifier.Kind.NONE:
			body += "\n%s: %s" % [CombatModifier.LABELS[_setup.modifier], CombatModifier.DESCRIPTIONS[_setup.modifier]]
		if _phase_controller.is_preparation():
			body += "\nTempatkan jukung dari panel kiri, lalu tekan Mulai."
		else:
			body += "\nMainkan barang dengan Energi selagi sampah datang."
		return { "title": label.text, "body": body })
	run_hud.add_action_button(chip)
	return label

func _attach_panel_tooltips() -> void:
	Tooltips.attach(card_panel.energy_bar, func() -> Dictionary:
		var luapan := "penuh, bonus sudah didapat" if _energy.overflow_done() else "%s/%s" % [GameText.num(_energy.overflow), GameText.num(EnergyEconomy.OVERFLOW_CAPACITY)]
		return { "title": "Energi %d/%d" % [_energy.energy, _energy.max_energy],
			"body": "Dipakai untuk memainkan barang dan terisi sendiri selama gelombang.\nSaat penuh, Energi meluap ke bingkai luar (Luapan %s). Setengah penuh: +1 Slot Jukung, penuh: +2 lagi, sampai pertarungan selesai. Luapan tidak bisa dipakai, dan kosong lagi setiap kali Energi dipakai." % luapan })
	Tooltips.attach(card_panel.slot_column, func() -> Dictionary:
		return { "title": "Slot Jukung %d/%d terpakai" % [_slots.used_slots, _slots.max_slots],
			"body": "Tiap jukung memakai beberapa slot. Slot dari jukung yang karam terkunci sampai pertarungan selesai." })
	Tooltips.attach(card_panel.gauge_icon, func() -> Dictionary:
		return { "title": "Energi" if _phase_controller.is_combat() else "Slot Jukung" })

func _on_speed_changed(_multiplier : float) -> void:
	_update_action_button()

func _make_icon_button() -> Button:
	var button := Button.new()
	button.theme_type_variation = &"IconButton"
	button.custom_minimum_size = Vector2(60, 60)
	button.focus_mode = Control.FOCUS_NONE
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return button

## Preparation: pans to the coming wave queued beyond the grid. Combat: cycles 1x / 2x / 3x.
func _on_action_button_pressed() -> void:
	if _phase_controller.is_preparation():
		if _starting:
			return
		_toggle_trash_preview()
	else:
		_speed.cycle()
	Tooltips.refresh()

func _update_action_button() -> void:
	if _phase_controller == null or _speed == null or _action_button == null:
		return
	if _phase_controller.is_preparation():
		_action_button.icon = ICON_DETAIL
		_action_button.disabled = _starting
	else:
		_action_button.icon = ICON_SPEED[_speed.index()]
		_action_button.disabled = false
	Tooltips.refresh()

func _action_button_tooltip() -> Dictionary:
	if _phase_controller == null or _phase_controller.is_preparation():
		return { "title": "Lihat Sampah", "body": "Geser ke kanan untuk melihat sampah gelombang berikutnya dan di baris mana ia datang." }
	var speed := int(_speed.current())
	return { "title": "Percepat", "body": "Kecepatan sekarang %dx. Ketuk untuk mengganti (1x, 2x, 3x)." % speed }

## Scene transitions

func _on_combat_won(_next_level_path : String) -> void:
	CombatSceneTransitions.go_to_map()

## House HP reached 0: the game over screen offers a new run or the main menu.
func _on_combat_lost() -> void:
	Engine.time_scale = 1.0
	_close_trash_preview(true)
	start_button.visible = false
	var floor_reached := 0
	if RunManager.has_active_run():
		floor_reached = int(RunManager.get_current_node().get("floor", -1)) + 1
	var screen := GameOverScreen.new()
	reward_phase.get_parent().add_child(screen)
	screen.open(floor_reached)
	MusicDirector.play_calm()
	
## Range Preview

func _update_unit_card_preview(card : CardResource, global_position : Vector2) -> void:
	var cell := _grid.world_to_cell(_screen_to_world(global_position))
	if not _phase_controller.is_preparation() or not _grid.is_in_bounds(cell):
		_range_preview.hide_range()
		return
	_range_preview.show_range(cell, AttackPattern.parse(card.unit_attack_pattern), _grid.can_place_boat(cell))

func _on_selection_changed(unit_id : int) -> void:
	if unit_id == -1:
		_range_preview.hide_range()
		return
	var grid_pos : GridPositionComponent = world.get_component(unit_id, GridPositionComponent)
	var attack : GridAttackComponent = world.get_component(unit_id, GridAttackComponent)
	if grid_pos == null or attack == null:
		return
	_range_preview.show_range(grid_pos.cell, attack.offsets)

func _on_unit_drag_moved(unit_id : int, position : Vector2) -> void:
	var attack : GridAttackComponent = world.get_component(unit_id, GridAttackComponent)
	var cell := _grid.world_to_cell(position)
	if attack == null or not _grid.is_in_bounds(cell):
		_range_preview.hide_range()
		return
	_range_preview.show_range(cell, attack.offsets, _unit_placement.can_move_to(unit_id, position))
