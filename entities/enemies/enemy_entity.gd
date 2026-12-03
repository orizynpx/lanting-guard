class_name EnemyEntity
extends ECSEntity
## Trash. Built from a TrashDefinition; rides the river current and never attacks.

## Sprites are 40x28 with the 24x20 cell at (8, 8), like boulders: drawn 4 px above the cell centre.
const SPRITE_OFFSET := Vector2(0, -4)
const MARK_Y := -14.0
const SHIELD_COLOR := Color(0.35, 0.85, 0.35, 1.0)

var definition : TrashDefinition
var _bob : EntityBob

func setup(ecs_world : ECSWorld, grid : RiverGrid, trash : TrashDefinition, row : int, hp_bonus : int = 0, speed_bonus : float = 0.0) -> void:
	definition = trash
	if trash.texture:
		$Sprite2D.texture = trash.texture
		$Sprite2D.hframes = 1
	# 1 px up or down at random, so a crowd of trash does not float on one line.
	$Sprite2D.offset = SPRITE_OFFSET + Vector2(0, randi_range(-1, 1))
	_bob = EntityBob.new($Sprite2D.offset.y)
	var spawn_cell := Vector2i(grid.cols, row)
	position = grid.cell_to_world(spawn_cell)
	_register(ecs_world)
	var max_hp := trash.max_health + hp_bonus
	world.add_component(entity_id, HealthComponent.new(max_hp, max_hp))
	world.add_component(entity_id, FactionComponent.new(FactionComponent.FactionType.ENEMY))
	world.add_component(entity_id, GridPositionComponent.new(spawn_cell, spawn_cell + RiverGrid.LEFT))
	world.add_component(entity_id, CurrentFollowerComponent.new(trash.speed_mult + speed_bonus))
	var hp_bar := SegmentHpBar.new()
	add_child(hp_bar)
	hp_bar.setup(world, entity_id, SegmentHpBar.Style.TRASH)
	for t in trash.traits:
		if t:
			t.apply_to(world, entity_id)
	queue_redraw()

func _process(delta : float) -> void:
	if _bob:
		$Sprite2D.offset.y = _bob.step(delta)
	queue_redraw()

func _draw() -> void:
	if entity_id == -1 or world == null:
		return
	if world.has_component(entity_id, HyacinthShieldComponent):
		draw_arc(Vector2.ZERO, 9.0, 0.0, TAU, 16, SHIELD_COLOR, 1.0)
	if world.has_component(entity_id, MarkComponent):
		draw_circle(Vector2(0, MARK_Y), 1.5, Color(1, 0.9, 0.2))
