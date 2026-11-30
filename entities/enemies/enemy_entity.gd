class_name EnemyEntity
extends ECSEntity
## Trash: rides the river current; never attacks.

@export var max_health : int = 20
@export var speed_mult : float = 1.0
@export var scrap_reward : int = 10
@export var texture : Texture2D

const HEALTH_BAR_WIDTH := 12.0
const HEALTH_BAR_HEIGHT := 2.0
const HEALTH_BAR_Y_OFFSET := -10.0

func setup(ecs_world : ECSWorld, grid : RiverGrid, row : int) -> void:
	if texture:
		$Sprite2D.texture = texture
	var spawn_cell := Vector2i(grid.cols, row)
	position = grid.cell_to_world(spawn_cell)
	_register(ecs_world)
	world.add_component(entity_id, HealthComponent.new(max_health, max_health))
	world.add_component(entity_id, FactionComponent.new(FactionComponent.FactionType.ENEMY))
	world.add_component(entity_id, GridPositionComponent.new(spawn_cell, spawn_cell + RiverGrid.LEFT))
	world.add_component(entity_id, CurrentFollowerComponent.new(speed_mult))
	world.add_component(entity_id, ScrapRewardComponent.new(scrap_reward))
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
