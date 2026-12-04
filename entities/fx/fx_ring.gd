class_name FxRing
extends Node2D
## Impact marker: a 1 px pixel ring that grows and fades on the target of an item.

const SECONDS := 0.3

var color : Color = Color.WHITE
var from_radius : float = 3.0
var to_radius : float = 12.0
var _t : float = 0.0

static func spawn(parent : Node, pos : Vector2, ring_color : Color, radius : float = 12.0) -> void:
	if parent == null:
		return
	var ring := FxRing.new()
	ring.position = pos.round()
	ring.color = ring_color
	ring.to_radius = radius
	ring.z_index = 49
	parent.add_child(ring)

func _process(delta : float) -> void:
	_t += delta / SECONDS
	if _t >= 1.0:
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	var r := roundf(lerpf(from_radius, to_radius, ease(_t, 0.4)))
	var c := color
	c.a *= 1.0 - _t
	draw_arc(Vector2.ZERO, r, 0.0, TAU, maxi(12, int(r * 3.0)), c, 1.0, false)
