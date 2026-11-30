class_name ProjectileSpawner
extends RefCounted
## Creates projectile entities under the World node (systems are RefCounted and can't add nodes).

var _parent : Node
var _speed : float

func _init(parent : Node, speed : float = 192.0) -> void:
	_parent = parent
	_speed = speed

func spawn(world : ECSWorld, from : Vector2, row : int, damage : int, max_x : float) -> void:
	var projectile := ProjectileEntity.new()
	_parent.add_child(projectile)
	projectile.setup(world, from, ProjectileComponent.new(damage, _speed, row, max_x))
