class_name UnitPlacementService
extends RefCounted

const RAFT_SCENE := preload("res://entities/units/player_unit_entity.tscn")

var placed_unit_ids : Array[int] = []
## Rakit Bambu: summoned jukung that cost no slot and vanish at the next preparation phase.
var summoned_ids : Array[int] = []
var placed_unit_cards : Dictionary = {} # entity_id -> CardResource

var _world : ECSWorld
var _parent : Node
var _grid : RiverGrid

func _init(world : ECSWorld, parent : Node, grid : RiverGrid) -> void:
	_world = world
	_parent = parent
	_grid = grid

func place_unit(card : CardResource, drop_position : Vector2) -> int:
	if card.unit_scene == null:
		return -1
	var cell := _grid.world_to_cell(drop_position)
	if not _grid.can_place_boat(cell):
		return -1
	var unit : PlayerUnitEntity = card.unit_scene.instantiate()
	unit.max_health = card.unit_max_health
	unit.move_speed = card.unit_move_speed
	unit.attack_damage = card.unit_attack_damage
	unit.attack_pattern = card.unit_attack_pattern
	unit.attack_cooldown = card.unit_attack_cooldown
	unit.target_mode = card.unit_target_mode
	unit.projectile = card.unit_projectile
	unit.attack_sfx = card.unit_attack_sfx
	_parent.add_child(unit)
	unit.position = _grid.cell_to_world(cell)
	unit.texture = card.texture
	unit.setup(_world)
	_world.add_component(unit.entity_id, GridPositionComponent.new(cell, cell))
	_grid.place_boat(cell, unit.entity_id)
	placed_unit_ids.append(unit.entity_id)
	placed_unit_cards[unit.entity_id] = card
	return unit.entity_id

## True if the boat may be dropped at `position` (its own cell counts as free).
func can_move_to(entity_id : int, position : Vector2) -> bool:
	return _grid.can_place_boat(_grid.world_to_cell(position), entity_id)

## Moves the boat to the cell under `position`, or snaps it back to its own cell.
func move_unit(entity_id : int, position : Vector2) -> bool:
	var grid_pos : GridPositionComponent = _world.get_component(entity_id, GridPositionComponent)
	var node := _world.get_node(entity_id)
	if grid_pos == null or node == null:
		return false
	var moved := can_move_to(entity_id, position)
	if moved:
		var cell := _grid.world_to_cell(position)
		_grid.place_boat(cell, entity_id)
		grid_pos.cell = cell
		grid_pos.next_cell = cell
	if node.has_method("snap_to"):
		node.snap_to(_grid.cell_to_world(grid_pos.cell))
	return moved

func find_unit_at(position : Vector2) -> int:
	return _grid.boat_at(_grid.world_to_cell(position))

## Called when a placed unit dies or is retracted. Frees its cell and returns its card.
func release_unit(entity_id : int) -> CardResource:
	if entity_id in summoned_ids:
		summoned_ids.erase(entity_id)
		_grid.remove_boat(entity_id)
		return null
	if entity_id not in placed_unit_ids:
		return null
	_grid.remove_boat(entity_id)
	placed_unit_ids.erase(entity_id)
	var card : CardResource = placed_unit_cards.get(entity_id)
	placed_unit_cards.erase(entity_id)
	return card

func summon_raft(cell : Vector2i, health : int, texture : Texture2D) -> int:
	if not _grid.can_place_boat(cell):
		return -1
	var raft : PlayerUnitEntity = RAFT_SCENE.instantiate()
	raft.max_health = health
	raft.attack_damage = 0
	raft.attack_pattern = "J"
	raft.texture = texture
	_parent.add_child(raft)
	raft.position = _grid.cell_to_world(cell)
	raft.setup(_world)
	_world.add_component(raft.entity_id, GridPositionComponent.new(cell, cell))
	_grid.place_boat(cell, raft.entity_id)
	summoned_ids.append(raft.entity_id)
	return raft.entity_id

## Removes every summoned raft (called when a preparation phase starts).
func clear_summons() -> void:
	for id in summoned_ids.duplicate():
		_grid.remove_boat(id)
		var node := _world.get_node(id)
		_world.destroy_entity(id)
		if node and is_instance_valid(node):
			node.queue_free()
	summoned_ids.clear()

## Restores every placed boat to full HP (called after a wave is cleared).
func heal_all_units() -> void:
	for id in placed_unit_ids:
		var health : HealthComponent = _world.get_component(id, HealthComponent)
		if health:
			health.current = health.max
