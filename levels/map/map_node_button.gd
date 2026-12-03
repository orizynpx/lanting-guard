class_name MapNodeButton
extends Button
## Map node: Pencemaran = trash bag + 1–3 wave lines (~) for its waves; Pencemaran Besar adds a triangle.

const AVAILABLE_COLOR := Color(1, 1, 1, 1)
const CURRENT_COLOR := Color(1.0, 0.95, 0.55, 1.0)
const VISITED_COLOR := Color(0.6, 0.6, 0.6, 1.0)
const LOCKED_COLOR := Color(1, 1, 1, 0.35)
const TRIANGLE_COLOR := Color(0.85, 0.25, 0.2, 0.9)
const WAVE_COLOR := Color(0.55, 0.8, 1.0, 1.0)
## Combat modifier badge in the top-right corner of a Pencemaran Besar node (12 px icon, x2).
const MODIFIER_BADGE_SCALE := 2.0

const ICON_TEXTURES := {
	MapGenerator.NodeType.COMBAT: preload("res://assets/sprites/ui/hud/icon_trash_bag.png"),
	MapGenerator.NodeType.ELITE: preload("res://assets/sprites/ui/hud/icon_trash_bag.png"),
	MapGenerator.NodeType.MARKET: preload("res://assets/sprites/ui/map_icon_shop.png"),
	MapGenerator.NodeType.WORKSHOP: preload("res://assets/sprites/ui/map_icon_port.png"),
	MapGenerator.NodeType.EVENT: preload("res://assets/sprites/ui/map_icon_event.png"),
	MapGenerator.NodeType.BOSS: preload("res://assets/sprites/ui/hud/icon_boss.png"),
	MapGenerator.NodeType.ORIGIN: preload("res://assets/sprites/ui/map_icon_origin.png"),
}

@onready var icon_label : Label = %IconLabel
@onready var icon_rect : TextureRect = %IconRect

var node_type : int = 0
var _wave_count : int = 0
var _modifier_badge : TextureRect

func setup(type : int, info : Dictionary = {}) -> void:
	node_type = type
	_wave_count = int(info.get("waves", 0)) if type != MapGenerator.NodeType.BOSS else 0
	var modifier := int(info.get("modifier", CombatModifier.Kind.NONE))
	if icon_label:
		icon_label.text = ""
	var lines : PackedStringArray = []
	if _wave_count > 0:
		lines.append("%d gelombang" % _wave_count)
	if modifier != CombatModifier.Kind.NONE:
		lines.append("%s: %s" % [CombatModifier.LABELS[modifier], CombatModifier.DESCRIPTIONS[modifier]])
	if type == MapGenerator.NodeType.ORIGIN:
		lines.append("Kampung halaman Galih. Perjalanan menyusuri sungai dimulai dari sini.")
	# Touch-friendly tooltip (hover or tap) instead of the desktop-only tooltip_text.
	tooltip_text = ""
	Tooltips.attach(self, { "title": MapGenerator.node_type_label(type), "body": "\n".join(lines) })
	_show_modifier_badge(CombatModifier.icon(modifier))
	if icon_rect:
		icon_rect.texture = ICON_TEXTURES.get(type)
		# Whole-number scale keeps the pixel art crisp; the boss icon is drawn larger.
		if icon_rect.texture:
			var tex_size := icon_rect.texture.get_size()
			var room := 64.0 if type == MapGenerator.NodeType.BOSS else 48.0
			icon_rect.custom_minimum_size = tex_size * maxf(1.0, floorf(room / maxf(tex_size.x, tex_size.y)))
	queue_redraw()

func _show_modifier_badge(texture : Texture2D) -> void:
	if _modifier_badge:
		_modifier_badge.queue_free()
		_modifier_badge = null
	if texture == null:
		return
	_modifier_badge = TextureRect.new()
	_modifier_badge.texture = texture
	_modifier_badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_modifier_badge.stretch_mode = TextureRect.STRETCH_SCALE
	_modifier_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modifier_badge.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_modifier_badge.size = texture.get_size() * MODIFIER_BADGE_SCALE
	_modifier_badge.position = Vector2(size.x - _modifier_badge.size.x * 0.6, -_modifier_badge.size.y * 0.4)
	add_child(_modifier_badge)
	resized.connect(func() -> void:
		if is_instance_valid(_modifier_badge):
			_modifier_badge.position = Vector2(size.x - _modifier_badge.size.x * 0.6, -_modifier_badge.size.y * 0.4))

func set_state(is_available : bool, is_visited : bool, is_current : bool) -> void:
	disabled = not is_available
	if is_current:
		modulate = CURRENT_COLOR
	elif is_visited:
		modulate = VISITED_COLOR
	elif is_available:
		modulate = AVAILABLE_COLOR
	else:
		modulate = LOCKED_COLOR

## Drawn behind the icon (children are drawn after this).
func _draw() -> void:
	var center := size * 0.5
	if node_type == MapGenerator.NodeType.ELITE:
		var r := minf(size.x, size.y) * 0.55
		draw_colored_polygon(PackedVector2Array([
			center + Vector2(0, -r),
			center + Vector2(r * 0.95, r * 0.7),
			center + Vector2(-r * 0.95, r * 0.7),
		]), TRIANGLE_COLOR)
	for i in _wave_count:
		var y := size.y * 0.15 + i * 6.0
		var points := PackedVector2Array()
		for step in 9:
			var x := size.x * 0.1 + step * size.x * 0.1
			points.append(Vector2(x, y + sin(step * 1.6) * 2.0))
		draw_polyline(points, WAVE_COLOR, 2.0)
