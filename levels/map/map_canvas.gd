class_name MapCanvas
extends Control
## Paths between map nodes, drawn as pixel-art dashes (square dots on a pixel grid, dark under-shadow)
## so they match the sprite icons instead of smooth vector lines.

## Screen px per art pixel on the map (same as MapNodeButton.PX).
const PX := 4.0
## Dot size and spacing along a path, in art px.
const DOT := 2.0
const SPACING := 4.0
const SHADOW_COLOR := Color8(20, 16, 19, 160)

var _lines : Array[Dictionary] = []

func set_lines(lines : Array[Dictionary]) -> void:
	_lines = lines
	queue_redraw()

func _draw() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for line in _lines:
		var from : Vector2 = line["from"]
		var to : Vector2 = line["to"]
		var color : Color = line["color"]
		# Thicker lines (the available path) get bigger dots.
		var dot := DOT + (1.0 if float(line.get("width", 0.0)) > 5.0 else 0.0)
		var length := from.distance_to(to)
		var step := SPACING * PX
		var count := int(length / step)
		for i in range(1, count):
			var p := from.lerp(to, float(i) / float(count))
			var cell := (p / PX - Vector2(dot, dot) * 0.5).round() * PX
			var rect := Rect2(cell, Vector2(dot, dot) * PX)
			draw_rect(Rect2(rect.position + Vector2(0, PX), rect.size), SHADOW_COLOR)
			draw_rect(rect, color)
