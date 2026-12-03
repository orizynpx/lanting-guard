class_name CardDropPreview
extends Control
## While an item card is dragged, highlights what it would hit: a tile, a trash or a jukung.

const VALID := Color(0.35, 1.0, 0.45)
const INVALID := Color(1.0, 0.3, 0.3)

var world : ECSWorld
var grid : RiverGrid
var world_to_screen : Callable
var screen_to_world : Callable

var _card : CardResource
var _screen_position : Vector2

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false

func begin(card : CardResource, screen_position : Vector2) -> void:
	if card == null or card.type != CardResource.CardType.ITEM:
		return
	_card = card
	visible = true
	update_target(screen_position)

func update_target(screen_position : Vector2) -> void:
	if _card == null:
		return
	_screen_position = screen_position
	queue_redraw()

func finish() -> void:
	_card = null
	visible = false
	queue_redraw()

func _draw() -> void:
	if _card == null or world == null or grid == null:
		return
	var world_pos : Vector2 = screen_to_world.call(_screen_position)
	var cell := grid.world_to_cell(world_pos)
	match _card.item_target:
		CardResource.ItemTarget.TILE:
			var ok := grid.is_in_bounds(cell) and not grid.is_stone(cell)
			_draw_cell(cell, VALID if ok else INVALID)
		CardResource.ItemTarget.TRASH:
			var trash_id := ItemTargeting.find_trash(world, world_pos)
			if trash_id != -1:
				var xform : TransformComponent = world.get_component(trash_id, TransformComponent)
				_draw_ring(world_to_screen.call(xform.position), VALID)
			else:
				_draw_ring(_screen_position, INVALID)
		CardResource.ItemTarget.JUKUNG:
			var ok := grid.boat_at(cell) != -1
			_draw_cell(cell, VALID if ok else INVALID)
		CardResource.ItemTarget.PLAYER:
			_draw_ring(_screen_position, VALID)

func _draw_cell(cell : Vector2i, color : Color) -> void:
	var top_left : Vector2 = world_to_screen.call(grid.origin + Vector2(cell) * grid.cell_size)
	var bottom_right : Vector2 = world_to_screen.call(grid.origin + Vector2(cell + Vector2i.ONE) * grid.cell_size)
	var rect := Rect2(top_left, bottom_right - top_left)
	draw_rect(rect, Color(color.r, color.g, color.b, 0.25))
	draw_rect(rect, color, false, 3.0)

func _draw_ring(center : Vector2, color : Color) -> void:
	draw_arc(center, 30.0, 0.0, TAU, 32, color, 3.0, true)
