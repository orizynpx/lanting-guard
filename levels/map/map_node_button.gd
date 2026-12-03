class_name MapNodeButton
extends Button
## Map node: Pencemaran = trash bag + 1–3 wave lines (~) for its waves; Pencemaran Besar adds a triangle.

const AVAILABLE_COLOR := Color(1, 1, 1, 1)
const CURRENT_COLOR := Color(1.0, 0.95, 0.55, 1.0)
const VISITED_COLOR := Color(0.6, 0.6, 0.6, 1.0)
const LOCKED_COLOR := Color(1, 1, 1, 0.35)
## Pixel art palette taken from the map and HUD icons, so the drawn shapes sit with the sprites.
const OUTLINE_COLOR := Color8(20, 16, 19)
const TRIANGLE_COLOR := Color8(223, 62, 35)
const TRIANGLE_SHADE := Color8(115, 23, 45)
const TRIANGLE_LIGHT := Color8(240, 120, 80)
const WAVE_COLOR := Color8(139, 190, 230)
const WAVE_SHADOW := Color8(20, 16, 19, 150)
## Screen px per art pixel on the map: the 12 px icons are drawn at 48 px (x4).
const PX := 4.0
## Pencemaran Besar backdrop: 17x15 art px warning triangle (outline, fill, light edge, shaded base).
const TRIANGLE_SIZE := Vector2i(17, 15)
## One wave line, 9x2 art px ('#' = pixel).
const WAVE_ROWS := [".##...##.", "#..#.#..#"]

static var _triangle_texture : ImageTexture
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

## Drawn behind the icon (children are drawn after this). Everything snaps to the PX grid, no
## anti-aliasing, so the shapes read as pixel art next to the sprites.
func _draw() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if node_type == MapGenerator.NodeType.ELITE:
		var tex := _triangle()
		var tri_size := Vector2(TRIANGLE_SIZE) * PX
		var top_left := ((size - tri_size) * 0.5 / PX).floor() * PX + Vector2(0, PX)
		draw_texture_rect(tex, Rect2(top_left, tri_size), false)
	# Wave lines stacked above the icon, one per wave.
	var wave_width := float(WAVE_ROWS[0].length()) * PX
	var left := floorf((size.x - wave_width) * 0.5 / PX) * PX
	for i in _wave_count:
		var top := -PX * (3.0 * (_wave_count - i)) + PX
		_draw_pixels(WAVE_ROWS, Vector2(left, top + PX), WAVE_SHADOW)
		_draw_pixels(WAVE_ROWS, Vector2(left, top), WAVE_COLOR)

func _draw_pixels(rows : Array, origin : Vector2, color : Color) -> void:
	for y in rows.size():
		var row : String = rows[y]
		for x in row.length():
			if row[x] == "#":
				draw_rect(Rect2(origin + Vector2(x, y) * PX, Vector2(PX, PX)), color)

## Built once: a 17x15 triangle with a dark outline, light left edge and shaded bottom rows.
static func _triangle() -> ImageTexture:
	if _triangle_texture:
		return _triangle_texture
	var w := TRIANGLE_SIZE.x
	var h := TRIANGLE_SIZE.y
	var image := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var mid := w / 2
	var inside := func(x : int, y : int) -> bool:
		if y < 0 or y >= h:
			return false
		var half := int(round(float(y) * float(mid) / float(h - 1)))
		return absi(x - mid) <= half
	for y in h:
		for x in w:
			if not inside.call(x, y):
				continue
			var edge : bool = not inside.call(x - 1, y) or not inside.call(x + 1, y) \
				or not inside.call(x, y - 1) or y == h - 1
			var color := TRIANGLE_COLOR
			if edge:
				color = OUTLINE_COLOR
			elif not inside.call(x - 2, y) or not inside.call(x, y - 2):
				color = TRIANGLE_LIGHT
			elif y >= h - 4:
				color = TRIANGLE_SHADE
			image.set_pixel(x, y, color)
	_triangle_texture = ImageTexture.create_from_image(image)
	return _triangle_texture
