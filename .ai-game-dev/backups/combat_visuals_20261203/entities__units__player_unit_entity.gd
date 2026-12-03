class_name PlayerUnitEntity
extends ECSEntity

@export var max_health : int = 30
@export var move_speed : float = 144.0
@export var attack_damage : int = 10
@export_multiline var attack_pattern : String = "JXXX" ## J = boat, X = hit cell (see AttackPattern)
@export var attack_cooldown : float = 1.0
@export var target_mode : CardResource.TargetMode = CardResource.TargetMode.SINGLE
@export var projectile : CardResource.ProjectileKind = CardResource.ProjectileKind.STRAIGHT
@export var texture: Texture2D

var _selected : bool = false
var _drag_invalid : bool = false

const HEALTH_BAR_WIDTH := 14
const HEALTH_BAR_HEIGHT := 2.0
const HEALTH_BAR_Y_OFFSET := -12.0
## Drawn when the unit has no texture (Rakit Bambu placeholder).
const PLACEHOLDER_SIZE := Vector2(16, 10)
const PLACEHOLDER_COLOR := Color(0.75, 0.6, 0.3, 1.0)

func setup(ecs_world : ECSWorld) -> void:
	$Sprite2D.texture = texture
	_register(ecs_world)
	world.add_component(entity_id, HealthComponent.new(max_health, max_health))
	world.add_component(entity_id, FactionComponent.new(FactionComponent.FactionType.PLAYER))
	world.add_component(entity_id, MotionComponent.new(move_speed, Vector2.ZERO, position))
	var aoe := target_mode == CardResource.TargetMode.AOE_TILE
	var lob := projectile == CardResource.ProjectileKind.LOB
	world.add_component(entity_id, GridAttackComponent.new(AttackPattern.parse(attack_pattern), attack_damage, attack_cooldown, aoe, lob))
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

	if texture == null:
		draw_rect(Rect2(-PLACEHOLDER_SIZE * 0.5, PLACEHOLDER_SIZE), PLACEHOLDER_COLOR)

	if _selected:
		var indicator_color := Color(1, 0.25, 0.25, 0.35) if _drag_invalid else Color(1, 1, 0, 0.35)
		draw_circle(Vector2.ZERO, 10.0, indicator_color)

	var health : HealthComponent = world.get_component(entity_id, HealthComponent)
	if health == null:
		return
	var top_left := Vector2(-HEALTH_BAR_WIDTH * 0.5, HEALTH_BAR_Y_OFFSET)
	var ratio : float = clampf(float(health.current) / float(maxi(health.max, 1)), 0.0, 1.0)
	draw_rect(Rect2(top_left, Vector2(HEALTH_BAR_WIDTH, HEALTH_BAR_HEIGHT)), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(top_left, Vector2(HEALTH_BAR_WIDTH * ratio, HEALTH_BAR_HEIGHT)), Color(0.25, 0.9, 0.35, 1.0))
	draw_rect(Rect2(top_left, Vector2(HEALTH_BAR_WIDTH, HEALTH_BAR_HEIGHT)), Color(0, 0, 0, 1.0), false, 1.0)
