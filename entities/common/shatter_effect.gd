class_name ShatterEffect
extends Node2D
## Destruction feedback: the sprite breaks into chunky pieces cut from its own texture, which are
## thrown up and out, tumble, fall and fade. Use ShatterEffect.burst(entity_node) right before the
## node is freed.

## Size of a piece in gameplay px.
const CHUNK := 4
const GRAVITY := 150.0
const SPEED_MIN := 18.0
const SPEED_MAX := 46.0
const UPWARD_KICK := 38.0
const SPIN_MAX := 9.0
const LIFE_MIN := 0.6
const LIFE_MAX := 1.0
## Pieces used when the node has no texture (e.g. Rakit Bambu's placeholder).
const FALLBACK_COLOR := Color(0.75, 0.6, 0.3, 1.0)
const FALLBACK_SIZE := Vector2i(16, 10)

var _texture : Texture2D
## Each piece: { "src": Rect2 (texture region, or empty for a plain colour), "pos", "vel", "rot",
## "spin", "life", "max_life" }
var _pieces : Array[Dictionary] = []

## Spawns the burst for `node` (uses its Sprite2D) in the node's parent.
static func burst(node : Node2D) -> void:
	if node == null or not is_instance_valid(node) or node.get_parent() == null:
		return
	var effect := ShatterEffect.new()
	effect.position = node.position
	effect.z_index = node.z_index + 1
	effect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	node.get_parent().add_child(effect)
	var sprite := node.get_node_or_null(^"Sprite2D") as Sprite2D
	if sprite and sprite.texture:
		effect._pieces_from_sprite(sprite)
	else:
		effect._pieces_from_placeholder()

func _pieces_from_sprite(sprite : Sprite2D) -> void:
	var image := sprite.texture.get_image()
	if image == null:
		_pieces_from_placeholder()
		return
	if image.is_compressed():
		image.decompress()
	@warning_ignore("integer_division")
	var frame_size := Vector2i(image.get_width() / maxi(1, sprite.hframes), image.get_height() / maxi(1, sprite.vframes))
	var frame_origin := Vector2i(sprite.frame_coords) * frame_size
	var used := image.get_region(Rect2i(frame_origin, frame_size)).get_used_rect()
	_texture = sprite.texture
	var top_left := sprite.offset + sprite.position - (Vector2(frame_size) * 0.5 if sprite.centered else Vector2.ZERO)
	var center := top_left + Vector2(used.get_center())
	var used_abs := Rect2i(frame_origin + used.position, used.size)
	for y in range(used.position.y, used.end.y, CHUNK):
		for x in range(used.position.x, used.end.x, CHUNK):
			var cell := Rect2i(frame_origin + Vector2i(x, y), Vector2i(CHUNK, CHUNK)).intersection(used_abs)
			if cell.size.x <= 0 or cell.size.y <= 0 or image.get_region(cell).is_invisible():
				continue
			var local := top_left + Vector2(x, y) + Vector2(cell.size) * 0.5
			_add(Rect2(cell), local, center)

func _pieces_from_placeholder() -> void:
	for y in range(0, FALLBACK_SIZE.y, CHUNK):
		for x in range(0, FALLBACK_SIZE.x, CHUNK):
			var local := Vector2(x, y) - Vector2(FALLBACK_SIZE) * 0.5 + Vector2(CHUNK, CHUNK) * 0.5
			_add(Rect2(), local, Vector2.ZERO)

func _add(src : Rect2, local : Vector2, center : Vector2) -> void:
	var direction := (local - center).normalized()
	if direction == Vector2.ZERO:
		direction = Vector2.from_angle(randf() * TAU)
	direction = direction.rotated(randf_range(-0.5, 0.5))
	var life := randf_range(LIFE_MIN, LIFE_MAX)
	_pieces.append({
		"src": src,
		"pos": local,
		"vel": direction * randf_range(SPEED_MIN, SPEED_MAX) + Vector2(0, -UPWARD_KICK * randf_range(0.5, 1.0)),
		"rot": 0.0,
		"spin": randf_range(-SPIN_MAX, SPIN_MAX),
		"life": life,
		"max_life": life,
	})

func _process(delta : float) -> void:
	var alive := false
	for p in _pieces:
		if p["life"] <= 0.0:
			continue
		p["life"] -= delta
		p["vel"].y += GRAVITY * delta
		p["pos"] += p["vel"] * delta
		p["rot"] += p["spin"] * delta
		alive = true
	if not alive:
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	for p in _pieces:
		if p["life"] <= 0.0:
			continue
		var alpha := clampf(p["life"] / p["max_life"] * 2.0, 0.0, 1.0)
		var src : Rect2 = p["src"]
		var size := src.size if src.size != Vector2.ZERO else Vector2(CHUNK, CHUNK)
		# Rotation in quarter turns keeps the pixels square.
		var quarter := roundf(p["rot"] / (PI * 0.5)) * (PI * 0.5)
		draw_set_transform(p["pos"].round(), quarter)
		var rect := Rect2(-size * 0.5, size)
		if _texture and src.size != Vector2.ZERO:
			draw_texture_rect_region(_texture, rect, src, Color(1, 1, 1, alpha))
		else:
			draw_rect(rect, Color(FALLBACK_COLOR, alpha))
	draw_set_transform(Vector2.ZERO)
