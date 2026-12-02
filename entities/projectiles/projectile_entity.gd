class_name ProjectileEntity
extends ECSEntity
## A dart fired by a boat. Movement and hits are handled by ProjectileSystem.

const TEXTURE := preload("res://assets/sprites/projectile_dart.png")
## The dart art points up; this turns it to point along +x. Set to 0.0 for art that points right.
const SPRITE_ROTATION := PI * 0.5

func setup(ecs_world : ECSWorld, from : Vector2, projectile : ProjectileComponent) -> void:
	position = from
	rotation = projectile.velocity.angle()
	var sprite := Sprite2D.new()
	sprite.texture = TEXTURE
	sprite.rotation = SPRITE_ROTATION
	add_child(sprite)
	_register(ecs_world)
	world.add_component(entity_id, projectile)
