class_name ItemFx
extends RefCounted
## Feedback animations for item cards: a pop of the item at its target, an impact ring, splashes,
## floating text, slides for pushed / pulled / moved things, the Senter light, the Kait rope and
## Energi icons flying to the Energi bar. Everything snaps to whole pixels in the gameplay layer;
## text is drawn on its own CanvasLayer (never inside the pixel viewport).

const WATER := Color(0.62, 0.85, 1.0)
const MUD := Color(0.45, 0.3, 0.15)
const ROPE := Color(0.72, 0.55, 0.33)
const LIGHT := Color(1.0, 0.95, 0.6, 0.35)
const HEAL := Color(0.55, 1.0, 0.55)
const ENERGY := Color(1.0, 0.9, 0.35)
const ICON_ENERGY : Texture2D = preload("res://assets/sprites/ui/icon_energy.png")

var _world_node : Node2D
var _layer : CanvasLayer
var _world_to_screen : Callable
var _energy_bar : Control

func _init(world_node : Node2D, host : Node, world_to_screen : Callable, energy_bar : Control) -> void:
	_world_node = world_node
	_world_to_screen = world_to_screen
	_energy_bar = energy_bar
	_layer = CanvasLayer.new()
	_layer.layer = 5
	host.add_child(_layer)

## The used item appears over its target, grows and floats up while fading, with an impact ring.
func item_pop(pos : Vector2, texture : Texture2D, ring_color : Color = Color.WHITE) -> void:
	FxRing.spawn(_world_node, pos, ring_color)
	if texture == null:
		return
	var sprite := Sprite2D.new()
	sprite.texture = PixelArt.crop(texture)
	sprite.position = pos.round()
	sprite.z_index = 60
	sprite.scale = Vector2(0.5, 0.5)
	_world_node.add_child(sprite)
	var tween := sprite.create_tween()
	tween.tween_property(sprite, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(sprite, "position:y", sprite.position.y - 6.0, 0.25)
	tween.parallel().tween_property(sprite, "modulate:a", 0.0, 0.25)
	tween.tween_callback(sprite.queue_free)

func splash(pos : Vector2, color : Color = WATER, count : int = 7) -> void:
	FxParticles.burst(_world_node, pos, color, count)

## Text rising from a world position, on the text layer.
func float_text(pos : Vector2, text : String, color : Color = Color.WHITE) -> void:
	var label := Label.new()
	label.theme_type_variation = &"LabelSmall"
	label.text = text
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.07))
	label.add_theme_constant_override("outline_size", 8)
	_layer.add_child(label)
	label.reset_size()
	var screen : Vector2 = _world_to_screen.call(pos)
	label.position = (screen - Vector2(label.size.x * 0.5, label.size.y + 20.0)).round()
	var tween := label.create_tween()
	tween.tween_property(label, "position:y", label.position.y - 40.0, 0.8).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.8).set_delay(0.3)
	tween.tween_callback(label.queue_free)

## The node already sits at `to`; it is drawn from `from` and glides there (overshooting a little).
static func slide(node : Node2D, from : Vector2, to : Vector2, seconds : float = 0.22) -> void:
	if node == null or not ("visual_offset" in node):
		return
	node.set(&"visual_offset", from - to)
	var tween := node.create_tween()
	tween.tween_property(node, "visual_offset", Vector2.ZERO, seconds).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## Squash and stretch (Palu, Dapra).
static func pop(node : Node2D) -> void:
	if node == null:
		return
	var tween := node.create_tween()
	tween.tween_property(node, "scale", Vector2(1.2, 0.8), 0.06)
	tween.tween_property(node, "scale", Vector2(0.9, 1.15), 0.08)
	tween.tween_property(node, "scale", Vector2.ONE, 0.1)

## A short bright flash of the whole node.
static func flash(node : CanvasItem, color : Color = Color(2, 2, 2)) -> void:
	if node == null:
		return
	node.modulate = color
	var tween := node.create_tween()
	tween.tween_property(node, "modulate", Color.WHITE, 0.2)

## Tilt of the sprite while a jukung is rowed to a new tile (Dayung).
static func tilt(node : Node2D, direction : float) -> void:
	if node == null:
		return
	var sprite := node.get_node_or_null(^"Sprite2D") as Node2D
	if sprite == null:
		return
	sprite.rotation = 0.18 * signf(direction)
	var tween := sprite.create_tween()
	tween.tween_property(sprite, "rotation", 0.0, 0.25)

## Kait Tarik Tambang: a rope shoots from the river's left edge to the trash, then fades.
func rope(from : Vector2, to : Vector2) -> void:
	var line := Line2D.new()
	line.width = 1.0
	line.default_color = ROPE
	line.antialiased = false
	line.z_index = 55
	line.points = PackedVector2Array([from.round(), from.round()])
	_world_node.add_child(line)
	var tween := line.create_tween()
	tween.tween_method(func(t : float) -> void:
		line.set_point_position(1, from.lerp(to, t).round()), 0.0, 1.0, 0.12)
	tween.tween_interval(0.15)
	tween.tween_property(line, "modulate:a", 0.0, 0.2)
	tween.tween_callback(line.queue_free)

## Senter: a cone of light from above sweeps onto the trash and fades.
func light_cone(target : Vector2) -> void:
	var cone := Polygon2D.new()
	var apex := Vector2(target.x - 40.0, -10.0)
	cone.polygon = PackedVector2Array([apex, target + Vector2(-8, 4), target + Vector2(8, 4)])
	cone.color = LIGHT
	cone.antialiased = false
	cone.z_index = 45
	cone.modulate.a = 0.0
	_world_node.add_child(cone)
	var tween := cone.create_tween()
	tween.tween_property(cone, "modulate:a", 1.0, 0.1)
	tween.tween_interval(0.2)
	tween.tween_property(cone, "modulate:a", 0.0, 0.25)
	tween.tween_callback(cone.queue_free)

## An Energi icon flies from a world position to the Energi bar, which flashes when it arrives.
func energy_to_bar(pos : Vector2, amount : int) -> void:
	float_text(pos, "+%d Energi" % amount, ENERGY)
	if _energy_bar == null or not _energy_bar.is_visible_in_tree():
		return
	var icon := TextureRect.new()
	icon.texture = ICON_ENERGY
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.size = ICON_ENERGY.get_size() * PixelArt.SCALE
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(icon)
	var start : Vector2 = _world_to_screen.call(pos) - icon.size * 0.5
	var goal := _energy_bar.get_global_rect().get_center() - icon.size * 0.5
	icon.position = start
	var tween := icon.create_tween()
	tween.tween_property(icon, "position", goal, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		icon.queue_free()
		flash(_energy_bar, Color(1.6, 1.6, 1.2)))

## Rakit Bambu: drops in from above, bounces on the water, splashes.
func drop_in(node : Node2D) -> void:
	if node == null or not ("visual_offset" in node):
		return
	node.set(&"visual_offset", Vector2(0, -24))
	var tween := node.create_tween()
	tween.tween_property(node, "visual_offset", Vector2.ZERO, 0.35).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void: splash(node.position, WATER, 9))

## Sinks a little while fading, then frees the node (Rakit Bambu at the next preparation).
## Call after the entity is destroyed, so nothing moves the node any more.
static func sink_and_free(node : Node2D) -> void:
	if node == null or not is_instance_valid(node):
		return
	var tween := node.create_tween()
	tween.tween_property(node, "position:y", node.position.y + 4.0, 0.35)
	tween.parallel().tween_property(node, "modulate:a", 0.0, 0.35)
	tween.tween_callback(node.queue_free)
