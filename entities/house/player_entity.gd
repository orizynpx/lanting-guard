class_name PlayerEntity
extends ECSEntity

@export var max_health : int = 100
## House sprite (house.png): 3 frames of 88x88 gameplay px; the house rises 1 px on frame 2 as it
## floats. Its 16 rightmost columns overlap the first river column (offset in player_entity.tscn).
@export var frame_seconds : float = 0.45

var _frame_time : float = 0.0

func _process(delta : float) -> void:
	_frame_time += delta
	$Sprite2D.frame = int(_frame_time / frame_seconds) % 3

func setup(ecs_world : ECSWorld) -> void:
	_register(ecs_world)
	world.add_component(entity_id, HealthComponent.new(max_health, max_health))
	world.add_component(entity_id, FactionComponent.new(FactionComponent.FactionType.PLAYER))

func get_health() -> HealthComponent:
	if entity_id == -1:
		return null
	return world.get_component(entity_id, HealthComponent)
