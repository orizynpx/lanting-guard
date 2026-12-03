class_name EnemyEntity
extends ECSEntity
## Trash. Built from a TrashDefinition; rides the river current and never attacks.

const HEALTH_BAR_WIDTH := 12.0
const HEALTH_BAR_HEIGHT := 2.0
const HEALTH_BAR_Y_OFFSET := -10.0
const SHIELD_COLOR := Color(0.35, 0.85, 0.35, 1.0)

var definition : TrashDefinition

func setup(ecs_world : ECSWorld, grid : RiverGrid, trash : TrashDefinition, row : int, hp_bonus : int = 0, speed_bonus : float = 0.0) -> void:
	definition = trash
	if trash.texture:
		$Sprite2D.texture = trash.texture
		$Sprite2D.hframes = 1
	var spawn_cell := Vector2i(grid.cols, row)
	position = grid.cell_to_world(spawn_cell)
	_register(ecs_world)
	var max_hp := trash.max_health + hp_bonus
	world.add_component(entity_id, HealthComponent.new(max_hp, max_hp))
	world.add_component(entity_id, FactionComponent.new(FactionComponent.FactionType.ENEMY))
	world.add_component(entity_id, GridPositionComponent.new(spawn_cell, spawn_cell + RiverGrid.LEFT))
	world.add_component(entity_id, CurrentFollowerComponent.new(trash.speed_mult + speed_bonus))
	for t in trash.traits:
		if t:
			t.apply_to(world, entity_id)
	queue_redraw()

func _process(_delta : float) -> void:
	queue_redraw()

func _draw() -> void:
	if entity_id == -1 or world == null:
		return
	var health : HealthComponent = world.get_component(entity_id, HealthComponent)
	if health == null:
		return
	var top_left := Vector2(-HEALTH_BAR_WIDTH * 0.5, HEALTH_BAR_Y_OFFSET)
	var ratio : float = clampf(float(health.current) / float(maxi(health.max, 1)), 0.0, 1.0)
	draw_rect(Rect2(top_left, Vector2(HEALTH_BAR_WIDTH, HEALTH_BAR_HEIGHT)), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(top_left, Vector2(HEALTH_BAR_WIDTH * ratio, HEALTH_BAR_HEIGHT)), Color(0.9, 0.25, 0.25, 1.0))
	draw_rect(Rect2(top_left, Vector2(HEALTH_BAR_WIDTH, HEALTH_BAR_HEIGHT)), Color(0, 0, 0, 1.0), false, 1.0)
	if world.has_component(entity_id, HyacinthShieldComponent):
		draw_arc(Vector2.ZERO, 9.0, 0.0, TAU, 16, SHIELD_COLOR, 1.0)
	if world.has_component(entity_id, MarkComponent):
		draw_circle(Vector2(0, HEALTH_BAR_Y_OFFSET - 4), 1.5, Color(1, 0.9, 0.2))
