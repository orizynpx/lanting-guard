class_name ProjectileSpawner
extends RefCounted
## Creates projectile entities under the World node (systems are RefCounted and can't add nodes).

var _parent : Node
var _speed : float

func _init(parent : Node, speed : float = 192.0) -> void:
	_parent = parent
	_speed = speed

func spawn(world : ECSWorld, from : Vector2, target : Vector2, damage : int, max_distance : float) -> void:
	var direction := (target - from).normalized()
	if direction == Vector2.ZERO:
		direction = Vector2.RIGHT
	var projectile := ProjectileEntity.new()
	_parent.add_child(projectile)
	projectile.setup(world, from, ProjectileComponent.new(damage, direction * _speed, max_distance))
