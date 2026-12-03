class_name WaveSpawner
extends RefCounted
## Spawns each wave of a CombatSetup: one queue per arus, one trash every spawn_interval seconds.
## Driven by process(delta) from the stage, so it follows the game speed.

signal wave_started(wave : int, total_waves : int)
signal wave_cleared(wave : int)
signal all_waves_cleared

const FIRST_SPAWN_DELAY := 0.5
const HYACINTH_SHIELD_HP := 3
const HYACINTH_SPEED_PENALTY := 0.2

## 1-based number of the running or last wave; 0 before the first wave.
var current_wave : int = 0

var _world : ECSWorld
var _parent : Node
var _enemy_scene : PackedScene
var _grid : RiverGrid
var _setup : CombatSetup
var _queues : Array = [] # { "row": int, "trash": Array, "next": int, "timer": float }
var _spawning : bool = false
var _alive : int = 0
var _spawned_total : int = 0
## Trash of the running wave: how many it brings, and how many have appeared so far.
var _wave_trash_total : int = 0
var _wave_trash_spawned : int = 0

func _init(world : ECSWorld, parent : Node, enemy_scene : PackedScene, grid : RiverGrid, setup : CombatSetup) -> void:
	_world = world
	_parent = parent
	_enemy_scene = enemy_scene
	_grid = grid
	_setup = setup

func total_waves() -> int:
	return _setup.waves.size()

func has_more_waves() -> bool:
	return current_wave < total_waves()

## The wave the player is preparing for, or null if none is left.
func upcoming_wave() -> WaveDefinition:
	if current_wave < total_waves():
		return _setup.waves[current_wave]
	return null

## Shows the upcoming wave's arus on the grid, so jukung can be placed against them.
func preview_upcoming_wave() -> void:
	var wave := upcoming_wave()
	var rows : Array[int] = []
	if wave:
		rows = wave.arus_rows()
	_grid.set_arus_rows(rows)

func start_next_wave() -> void:
	var wave := upcoming_wave()
	if wave == null:
		return
	current_wave += 1
	_grid.set_arus_rows(wave.arus_rows())
	_queues.clear()
	_wave_trash_total = 0
	_wave_trash_spawned = 0
	for arus in wave.arus:
		if arus:
			_queues.append({ "row": arus.row, "trash": arus.trash, "next": 0, "timer": FIRST_SPAWN_DELAY })
			_wave_trash_total += arus.trash.size()
	_spawning = true
	wave_started.emit(current_wave, total_waves())

## Share of the whole combat cleared, 0..1: finished waves plus the cleared part of the running one
## (trash gone out of everything the wave brings).
func progress() -> float:
	if current_wave == 0 or total_waves() == 0:
		return 0.0
	var wave_done := 1.0
	if _spawning or _alive > 0:
		wave_done = float(_wave_trash_spawned - _alive) / maxi(1, _wave_trash_total)
	return clampf((current_wave - 1 + wave_done) / total_waves(), 0.0, 1.0)

func process(delta : float) -> void:
	if not _spawning:
		return
	var interval := _setup.waves[current_wave - 1].spawn_interval
	var any_left := false
	for queue in _queues:
		var trash : Array = queue["trash"]
		if queue["next"] >= trash.size():
			continue
		any_left = true
		queue["timer"] -= delta
		while queue["timer"] <= 0.0 and queue["next"] < trash.size():
			_spawn(trash[queue["next"]], queue["row"])
			_wave_trash_spawned += 1
			queue["next"] += 1
			queue["timer"] += interval
	if not any_left:
		_spawning = false
		_check_wave_done()

func _spawn(trash : TrashDefinition, row : int) -> void:
	if _enemy_scene == null or trash == null:
		return
	var enemy : EnemyEntity = _enemy_scene.instantiate()
	_parent.add_child(enemy)
	enemy.setup(_world, _grid, trash, row, _setup.trash_hp_bonus, _setup.trash_speed_bonus)
	_spawned_total += 1
	if _setup.hyacinth_every > 0 and _spawned_total % _setup.hyacinth_every == 0:
		_world.add_component(enemy.entity_id, HyacinthShieldComponent.new(HYACINTH_SHIELD_HP, HYACINTH_SPEED_PENALTY))
	_alive += 1
	enemy.tree_exited.connect(_on_enemy_node_freed, CONNECT_ONE_SHOT)

func _on_enemy_node_freed() -> void:
	_alive -= 1
	_check_wave_done()

func _check_wave_done() -> void:
	if _spawning or _alive > 0 or current_wave == 0:
		return
	if has_more_waves():
		wave_cleared.emit(current_wave)
	else:
		all_waves_cleared.emit()
