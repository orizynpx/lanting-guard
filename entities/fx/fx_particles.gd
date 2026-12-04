class_name FxParticles
extends Node2D
## Small pixel bursts in the world (water splash, mud splash, net pieces): square pixels thrown up and
## out that fall and fade. Frees itself when the last pixel is gone.

const GRAVITY := 140.0

var _pixels : Array[Dictionary] = [] # { pos, vel, life, max_life, color }

## Spawns `count` pixels of `color` at `pos` under `parent`.
static func burst(parent : Node, pos : Vector2, color : Color, count : int = 7, speed : float = 34.0) -> void:
	if parent == null:
		return
	var fx := FxParticles.new()
	fx.position = pos.round()
	fx.z_index = 50
	parent.add_child(fx)
	for i in count:
		var angle := randf_range(-PI * 0.9, -PI * 0.1) # mostly upward
		var life := randf_range(0.3, 0.55)
		fx._pixels.append({
			"pos": Vector2.ZERO,
			"vel": Vector2.from_angle(angle) * randf_range(speed * 0.5, speed),
			"life": life,
			"max_life": life,
			"color": color.lightened(randf_range(0.0, 0.25)),
		})

func _process(delta : float) -> void:
	for p in _pixels:
		var vel : Vector2 = p["vel"]
		vel.y += GRAVITY * delta
		p["vel"] = vel
		p["pos"] = (p["pos"] as Vector2) + vel * delta
		p["life"] = float(p["life"]) - delta
	_pixels = _pixels.filter(func(p : Dictionary) -> bool: return p["life"] > 0.0)
	if _pixels.is_empty():
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	for p in _pixels:
		var color : Color = p["color"]
		color.a *= clampf(p["life"] / p["max_life"] * 1.5, 0.0, 1.0)
		draw_rect(Rect2((p["pos"] as Vector2).round(), Vector2.ONE), color)
