extends Node

signal level_lost
signal level_won(level_path : String)
@warning_ignore("unused_signal")
signal level_changed(level_path : String)

@export var debug : bool
@export_file("*.tscn") var next_level_path : String
@export var enemy_scene : PackedScene

@export var combat_music : AudioStream = preload("res://assets/audio/music/music_theme.mp3")

@export var hand_size : int = 4
## Stage used when this scene runs without a map node (F6). Fase 6 reads the node's stage instead.
@export var test_stage : CombatStageDefinition = preload("res://levels/combat/stages/easy_a.tres")
@export var test_modifier : CombatModifier.Kind = CombatModifier.Kind.NONE

## Deck used when this scene runs without an active run (e.g. F6 testing).
@export var test_run_config : RunConfig = preload("res://levels/run/default_run_config.tres")

@onready var reward_phase : RewardPhase = %RewardPhase
@onready var player : PlayerEntity = %Player
@onready var health_label : Label = %HealthLabel
@onready var hand_ui : HandUI = %HandUI
@onready var phase_button : Button = %PhaseButton
@onready var phase_label : Label = %PhaseLabel
@onready var deck_label : Button = %DeckLabel
@onready var drag_layer : CanvasLayer = %DragLayer
@onready var wave_label : Label = %WaveLabel
@onready var deck_view_ui : DeckViewUI = %DeckViewUI
@onready var scrap_label : Label = %ScrapLabel
@onready var drop_preview : CardDropPreview = %DropPreview
@onready var energy_label : Label = %EnergyLabel
@onready var slot_label : Label = %SlotLabel
@onready var world_viewport : SubViewport = %WorldViewport
@onready var world_viewport_container : SubViewportContainer = %WorldViewportContainer
@onready var world_node : Node2D = %World
@onready var speed_button : Button = %SpeedButton
@onready var pause_button : Button = %PauseButton
@onready var trash_preview_panel : TrashPreviewPanel = %TrashPreviewPanel

var world := ECSWorld.new()
var systems : Array[ECSSystem] = []

var _deck : Deck
var _player_id : int = -1
var _game_over : bool = false
var _grid : RiverGrid
var _setup : CombatSetup
var _range_preview : RangePreview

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

func _ready() -> void:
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

	if combat_music:
		ProjectMusicController.play_stream(combat_music)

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

	_deck = Deck.new(_get_starting_deck())
	_deck.deck_changed.connect(_update_deck_label)
	hand_ui.hand_size = hand_size
	hand_ui.card_play_requested.connect(_on_card_play_requested)
	drop_preview.world = world
	drop_preview.world_to_screen = _world_to_screen
	drop_preview.screen_to_world = _screen_to_world
	drop_preview.grid = _grid
	hand_ui.card_drag_started.connect(_on_card_drag_started)
	hand_ui.card_drag_updated.connect(_on_card_drag_updated)
	hand_ui.card_drag_ended.connect(_on_card_drag_ended)
	deck_label.pressed.connect(_on_deck_label_pressed)

	_build_controllers()
	
	hand_ui.setup(_deck, drag_layer)
	_deck.set_hand_provider(hand_ui.get_cards_in_hand)

	level_won.connect(_on_combat_won)
	level_lost.connect(_on_combat_lost)
	phase_button.pressed.connect(_on_phase_button_pressed)

	_apply_phase(_phase_controller.phase)
	_update_health_bar()
	_update_deck_label()

func _spawn_grid_visuals() -> void:
	var arena_tiles := ArenaTiles.new()
	arena_tiles.grid = _grid
	arena_tiles.z_index = -5 # above ArenaBackground (-10), below everything else
	world_node.add_child(arena_tiles)
	var arus_currents := ArusCurrents.new()
	arus_currents.grid = _grid
	arus_currents.z_index = -4 # above ArenaTiles (-5), below boulders, units and trash
	world_node.add_child(arus_currents)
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
	if RunManager.has_active_run():
		var info := RunManager.get_current_node()
		var path : String = info.get("stage", "")
		if not path.is_empty():
			stage = load(path)
			modifier = int(info.get("modifier", CombatModifier.Kind.NONE))
			rng.seed = RunManager.get_map_seed() + hash(RunManager.get_current_node_id())
	for problem in stage.validate():
		push_warning(problem)
	return CombatSetup.from_stage(stage, modifier, rng)

func _build_controllers() -> void:
	_phase_controller = CombatPhaseController.new()
	_phase_controller.phase_changed.connect(_apply_phase)

	_wave_spawner = WaveSpawner.new(world, world_node, enemy_scene, _grid, _setup)
	_wave_spawner.wave_started.connect(_hud_show_wave)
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
	_energy.energy_changed.connect(_hud_show_energy)
	_energy.overflow_changed.connect(func(value : int, capacity : int) -> void: _hud.show_overflow(value, capacity))
	_energy.overflow_bonus_slots.connect(func(amount : int) -> void: _slots.add_bonus(amount))

	_slots = SlotEconomy.new()
	_slots.slots_changed.connect(_hud_show_slots)

	_card_play = CardPlayController.new(_phase_controller, _unit_placement, world, hand_ui, drop_zone, _scrap, _energy, _slots, _grid, world_node)
	_card_play.destination_requested.connect(_on_item_destination_requested)
	_card_play.destination_finished.connect(_range_preview.hide_range)

	_lifecycle = EntityLifecycleHandler.new(world, _player_id, _deck, _unit_placement, _selection, _slots)
	_lifecycle.player_died.connect(_on_player_died)
	_lifecycle.trash_destroyed.connect(_on_trash_destroyed)
	_selection.unit_retracted.connect(_lifecycle.retract_unit)

	_hud = CombatHud.new(health_label, deck_label, wave_label, scrap_label, energy_label, slot_label, phase_label, phase_button)

	_reward = RewardCoordinator.new(reward_phase, _deck, next_level_path)
	_reward.victory_confirmed.connect(func(path : String) -> void: level_won.emit(path))
	_init_economies()
	
	_hud.set_modifier(_setup.modifier)

	_tap = CardTapSelection.new()
	pause_button.pressed.connect(_on_pause_pressed)
	SafeArea.changed.connect(_on_safe_area_changed)
	_on_safe_area_changed(SafeArea.mirrored)

	_speed = GameSpeedController.new()
	_speed.speed_changed.connect(_on_speed_changed)
	speed_button.pressed.connect(_on_speed_button_pressed)
	_speed.reset()

## Energi, slot and scrap start from the run's stats (or the test config when run with F6).
func _init_economies() -> void:
	_scrap.initialize()
	if RunManager.has_active_run():
		_energy.initialize(RunManager.get_max_energy(), RunManager.get_wave_energy(), RunManager.get_energy_regen_seconds())
		_slots.initialize(RunManager.get_max_slots() + RunManager.take_next_combat_bonus_slots())
		_slots.protected_losses = RunManager.module_value(HouseModuleDefinition.Effect.THERMAL_PASTE)
	else:
		_energy.initialize(test_run_config.starting_max_energy, test_run_config.starting_wave_energy, test_run_config.energy_regen_seconds)
		_slots.initialize(test_run_config.starting_max_slots)

func _exit_tree() -> void:
	ProjectMusicController.stop()
	Engine.time_scale = 1.0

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
	world_node.position.x = -float(SafeArea.PAD_LEFT - SafeArea.PAD_RIGHT) if mirrored else 0.0
## Phase

func _on_phase_button_pressed() -> void:
	_phase_controller.toggle()

func _apply_phase(phase : int) -> void:
	_hud.show_phase(phase)
	_tap.clear()
	if phase == CombatPhaseController.Phase.PREPARATION:
		_speed.reset()
	else:
		trash_preview_panel.visible = false
	_update_speed_button()
	if phase == CombatPhaseController.Phase.PREPARATION:
		_card_play.cancel_pending()
		_unit_placement.clear_summons()
		_wave_spawner.preview_upcoming_wave()
		_hud.show_wave(_wave_spawner.current_wave + 1, _wave_spawner.total_waves())
		_energy.end_phase()
		hand_ui.discard_cards_of_type(CardResource.CardType.ITEM)
		hand_ui.show_unit_cards()
		hand_ui.set_playable_type(CardResource.CardType.UNIT)
		_deck.set_active_type(CardResource.CardType.UNIT)
	else:
		_selection.cancel_drag()
		if !debug:
			phase_button.visible = false
		_energy.begin_phase()
		hand_ui.discard_cards_of_type(CardResource.CardType.UNIT)
		hand_ui.set_playable_type(CardResource.CardType.ITEM)
		_deck.set_active_type(CardResource.CardType.ITEM)
		_wave_spawner.start_next_wave()
	hand_ui.refill_hand()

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

func _on_item_destination_requested(origin_cell : Vector2i, offsets : Array[Vector2i]) -> void:
	_range_preview.show_range(origin_cell, offsets)

func _on_card_drag_ended(_card : CardResource) -> void:
	_range_preview.hide_range()
	drop_preview.finish()

## Waves

func _on_wave_cleared(_wave : int) -> void:
	if _game_over:
		return
	_unit_placement.heal_all_units()
	_phase_controller.set_phase(CombatPhaseController.Phase.PREPARATION)
	phase_button.visible = true

func _on_all_waves_cleared() -> void:
	if _game_over:
		return
	_game_over = true
	_speed.reset()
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

func _update_deck_label() -> void:
	_hud.show_deck(_deck.draw_count(), _deck.discard_count())

func _hud_show_scrap(amount : int) -> void:
	_hud.show_scrap(amount)

func _hud_show_wave(wave : int, total : int) -> void:
	_hud.show_wave(wave, total)

func _hud_show_energy(current: int, max_energy: int):
	_hud.show_energy(current, max_energy)

func _hud_show_slots(used: int, max_slot: int):
	_hud.show_slots(used, max_slot)

func _on_deck_label_pressed() -> void:
	deck_view_ui.show_cards(_deck.get_all_cards())

func _on_speed_changed(_multiplier : float) -> void:
	_update_speed_button()

## Preparation: shows the coming wave. Combat: cycles the speed.
func _on_speed_button_pressed() -> void:
	if _phase_controller.is_preparation():
		var wave := _wave_spawner.upcoming_wave()
		trash_preview_panel.show_wave(_wave_spawner.current_wave + 1, wave.trash_kinds() if wave else [])
	else:
		_speed.cycle()

func _update_speed_button() -> void:
	if _phase_controller == null or _speed == null:
		return
	speed_button.text = "Lihat Sampah" if _phase_controller.is_preparation() else "%dx" % int(_speed.current())

## The template's PauseMenuController opens its menu on ui_cancel; the button sends the same action.
func _on_pause_pressed() -> void:
	var event := InputEventAction.new()
	event.action = "ui_cancel"
	event.pressed = true
	Input.parse_input_event(event)

## Scene transitions

func _on_combat_won(_next_level_path : String) -> void:
	CombatSceneTransitions.go_to_map()

func _on_combat_lost() -> void:
	CombatSceneTransitions.go_to_main_menu()
	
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
