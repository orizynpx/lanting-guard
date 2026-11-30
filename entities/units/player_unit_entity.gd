class_name PlayerUnitEntity
extends ECSEntity

@export var max_health : int = 30
@export var move_speed : float = 144.0
@export var sensor_radius : float = 352.0
@export var sensor_fov_degrees : float = 80.0
@export var attack_damage : int = 10
@export var attack_range : float = 320.0
@export var attack_cooldown : float = 1.0
@export var show_debug_cone : bool = true
@export var attack_origin_offset : float = 14.0
@export var texture: Texture2D

var _selected : bool = false
var _drag_invalid : bool = false

const HEALTH_BAR_WIDTH := 14
const HEALTH_BAR_HEIGHT := 2.0
const HEALTH_BAR_Y_OFFSET := -12.0

func setup(ecs_world : ECSWorld) -> void:
	$Sprite2D.texture = texture
	_register(ecs_world)
	world.add_component(entity_id, HealthComponent.new(max_health, max_health))
	world.add_component(entity_id, FactionComponent.new(FactionComponent.FactionType.PLAYER))
	world.add_component(entity_id, MotionComponent.new(move_speed, Vector2.ZERO, position))
	world.add_component(entity_id, ConeSensorComponent.new(sensor_radius, sensor_fov_degrees))
	world.add_component(entity_id, CombatComponent.new(attack_damage, attack_range, attack_cooldown, 0.0, attack_origin_offset))
	queue_redraw()

func move_to(target_position : Vector2) -> void:
	if entity_id == -1:
		return
	var motion : MotionComponent = world.get_component(entity_id, MotionComponent)
	if motion:
		motion.destination = target_position

func set_drag_position(new_position : Vector2, valid_drop : bool) -> void:
	if entity_id == -1:
		return
	_drag_invalid = not valid_drop
	var xform : TransformComponent = world.get_component(entity_id, TransformComponent)
	if xform:
		xform.position = new_position
	var motion : MotionComponent = world.get_component(entity_id, MotionComponent)
	if motion:
		motion.velocity = Vector2.ZERO
		motion.destination = new_position
	position = new_position
	queue_redraw()

func snap_to(target_position : Vector2) -> void:
	if entity_id == -1:
		return
	_drag_invalid = false
	var xform : TransformComponent = world.get_component(entity_id, TransformComponent)
	if xform:
		xform.position = target_position
	var motion : MotionComponent = world.get_component(entity_id, MotionComponent)
	if motion:
		motion.velocity = Vector2.ZERO
		motion.destination = target_position
	position = target_position
	queue_redraw()

func set_selected(value : bool) -> void:
	_selected = value
	if not value:
		_drag_invalid = false
	queue_redraw()

func _process(_delta : float) -> void:
	queue_redraw()

func _draw() -> void:
	if entity_id == -1 or world == null:
		return
	
	if _selected:
		var indicator_color := Color(1, 0.25, 0.25, 0.35) if _drag_invalid else Color(1, 1, 0, 0.35)
		draw_circle(Vector2.ZERO, 10.0, indicator_color)

	if show_debug_cone:
		var sensor : ConeSensorComponent = world.get_component(entity_id, ConeSensorComponent)
		if sensor:
			var steps := 12
			var half_fov := deg_to_rad(sensor.fov_degrees * 0.5)
			var points := PackedVector2Array([Vector2.ZERO])
			for i in range(steps + 1):
				var angle := -half_fov + (2.0 * half_fov) * (float(i) / steps)
				points.append(Vector2.RIGHT.rotated(angle) * sensor.radius)
			draw_colored_polygon(points, Color(0.25, 0.65, 1.0, 0.12))
	
	var health : HealthComponent = world.get_component(entity_id, HealthComponent)
	if health == null:
		return
	draw_set_transform(Vector2.ZERO, -rotation, Vector2.ONE)
	var top_left := Vector2(-HEALTH_BAR_WIDTH * 0.5, HEALTH_BAR_Y_OFFSET)
	var ratio : float = clampf(float(health.current) / float(maxi(health.max, 1)), 0.0, 1.0)
	draw_rect(Rect2(top_left, Vector2(HEALTH_BAR_WIDTH, HEALTH_BAR_HEIGHT)), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(top_left, Vector2(HEALTH_BAR_WIDTH * ratio, HEALTH_BAR_HEIGHT)), Color(0.25, 0.9, 0.35, 1.0))
	draw_rect(Rect2(top_left, Vector2(HEALTH_BAR_WIDTH, HEALTH_BAR_HEIGHT)), Color(0, 0, 0, 1.0), false, 1.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
