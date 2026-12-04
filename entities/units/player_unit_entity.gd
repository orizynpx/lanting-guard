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
## Played every time this jukung attacks (from its card).
@export var attack_sfx : AudioStream

## Dapra shield bubble colour (also used by the item feedback).
const SHIELD_COLOR := Color(0.55, 0.85, 1.0)

## Drawn offset from the logical position (item slides and drops), tweened back to zero.
var visual_offset : Vector2 = Vector2.ZERO
var _selected : bool = false
var _drag_invalid : bool = false
var _bob : EntityBob
var _time : float = 0.0
var _overlay : Node2D
var _shield_saved : bool = false

## Sprites are 40x28 with the 24x20 cell at (8, 8), like boulders: drawn 4 px above the cell centre.
const SPRITE_OFFSET := Vector2(0, -4)
## Drawn when the unit has no texture (Rakit Bambu placeholder).
const PLACEHOLDER_SIZE := Vector2(16, 10)
const PLACEHOLDER_COLOR := Color(0.75, 0.6, 0.3, 1.0)

func setup(ecs_world : ECSWorld) -> void:
	$Sprite2D.texture = texture
	$Sprite2D.offset = SPRITE_OFFSET
	_bob = EntityBob.new(SPRITE_OFFSET.y)
	_register(ecs_world)
	world.add_component(entity_id, HealthComponent.new(max_health, max_health))
	world.add_component(entity_id, FactionComponent.new(FactionComponent.FactionType.PLAYER))
	world.add_component(entity_id, MotionComponent.new(move_speed, Vector2.ZERO, position))
	var aoe := target_mode == CardResource.TargetMode.AOE_TILE
	var lob := projectile == CardResource.ProjectileKind.LOB
	world.add_component(entity_id, GridAttackComponent.new(AttackPattern.parse(attack_pattern), attack_damage, attack_cooldown, aoe, lob))
	var hp_bar := SegmentHpBar.new()
	add_child(hp_bar)
	hp_bar.setup(world, entity_id, SegmentHpBar.Style.BOAT)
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

func _process(delta : float) -> void:
	_time += delta
	if _bob:
		$Sprite2D.offset.y = _bob.step(delta)
	_update_shield()
	if _overlay == null:
		_overlay = Node2D.new()
		add_child(_overlay)
		_overlay.draw.connect(_draw_overlay)
	_overlay.queue_redraw()
	queue_redraw()

## Dapra: when the shield saves the jukung from sinking, the bubble bursts with a flash.
func _update_shield() -> void:
	if world == null or entity_id == -1:
		return
	var shield : JukungShieldComponent = world.get_component(entity_id, JukungShieldComponent)
	var saved := shield != null and shield.saved
	if saved and not _shield_saved:
		ItemFx.flash(self)
		FxParticles.burst(get_parent(), position, SHIELD_COLOR, 10, 40.0)
	_shield_saved = saved

func _draw_overlay() -> void:
	if world == null or entity_id == -1:
		return
	var shield : JukungShieldComponent = world.get_component(entity_id, JukungShieldComponent)
	if shield and not shield.saved:
		var color := SHIELD_COLOR
		color.a = 0.45 + 0.3 * (0.5 + 0.5 * sin(_time * 5.0))
		_overlay.draw_arc(Vector2(0, -2), 11.0, 0.0, TAU, 32, color, 1.0, false)

func _draw() -> void:
	if entity_id == -1 or world == null:
		return

	if texture == null:
		draw_rect(Rect2(-PLACEHOLDER_SIZE * 0.5, PLACEHOLDER_SIZE), PLACEHOLDER_COLOR)

	if _selected:
		var indicator_color := Color(1, 0.25, 0.25, 0.35) if _drag_invalid else Color(1, 1, 0, 0.35)
		draw_circle(Vector2.ZERO, 10.0, indicator_color)
