class_name ProjectileEntity
extends ECSEntity
## A shot fired by a jukung. Movement and hits are handled by ProjectileSystem;
## this node only draws it (with an arc for lobbed shots).

const TEXTURE := preload("res://assets/sprites/projectile_dart.png")
## The dart art points up; this turns it to point along +x. Set to 0.0 for art that points right.
const SPRITE_ROTATION := PI * 0.5
const LOB_HEIGHT := 18.0

var _sprite : Sprite2D

func setup(ecs_world : ECSWorld, from : Vector2, projectile : ProjectileComponent) -> void:
	position = from
	rotation = projectile.velocity.angle()
	_sprite = Sprite2D.new()
	_sprite.texture = TEXTURE
	_sprite.rotation = SPRITE_ROTATION
	add_child(_sprite)
	_register(ecs_world)
	world.add_component(entity_id, projectile)

func _process(_delta : float) -> void:
	if entity_id == -1 or world == null or _sprite == null:
		return
	var projectile : ProjectileComponent = world.get_component(entity_id, ProjectileComponent)
	if projectile and projectile.lob:
		var t := clampf(projectile.elapsed / maxf(projectile.flight_seconds, 0.01), 0.0, 1.0)
		_sprite.position = Vector2(0, -sin(t * PI) * LOB_HEIGHT).rotated(-rotation)
