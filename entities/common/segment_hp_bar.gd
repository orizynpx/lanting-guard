class_name SegmentHpBar
extends Node2D
## HP bar made of one segment per max HP, so tougher boats and trash get longer bars.
## Pieces: left (4 px, includes the left outline) for the first HP, right (3 px, includes the right
## outline) for the last HP, middle (3 px) for every HP in between. Width = 3 * max + 1.
## Horizontally centred on the owner (the cell centre); its bottom edge sits BOTTOM_GAP px above the
## bottom edge of the owner's cell. Drawn above every sprite; among bars, the one closer to the house
## (further left) is drawn in front, so the trash about to hit is never hidden behind the ones behind it.

enum Style { BOAT, TRASH }

const DIR := "res://assets/sprites/hp/"
const EMPTY := {
	"left": preload(DIR + "boat_hp_segment_left_empty.png"),
	"middle": preload(DIR + "boat_hp_segment_middle_empty.png"),
	"right": preload(DIR + "boat_hp_segment_right_empty.png"),
}
const FILLED := {
	Style.BOAT: {
		"left": preload(DIR + "boat_hp_segment_left_filled.png"),
		"middle": preload(DIR + "boat_hp_segment_middle_filled.png"),
		"right": preload(DIR + "boat_hp_segment_right_filled.png"),
	},
	Style.TRASH: {
		"left": preload(DIR + "trash_hp_segment_left_filled.png"),
		"middle": preload(DIR + "trash_hp_segment_middle_filled.png"),
		"right": preload(DIR + "trash_hp_segment_right_filled.png"),
	},
}
const LEFT_WIDTH := 4
const SEGMENT_WIDTH := 3
const HEIGHT := 3
## Gap (px) between the bar's bottom edge and the cell's bottom edge.
const BOTTOM_GAP := 2

var style : Style = Style.BOAT
## Sampah Tebal: the last `bonus` segments are extra HP from the modifier and are tinted grey.
var bonus : int = 0
const BONUS_TINT := Color(0.62, 0.66, 0.78)
## Eceng Gondok shield: one green pip per remaining shield HP, just above the bar.
const SHIELD_COLOR := Color(0.35, 0.85, 0.35, 1.0)
var _shield := 0
var _world : ECSWorld
var _entity_id := -1
var _current := -1
var _max := -1

func setup(ecs_world : ECSWorld, entity_id : int, bar_style : Style) -> void:
	_world = ecs_world
	_entity_id = entity_id
	style = bar_style
	z_as_relative = false
	_update_z()

const Z_BASE := 100

func _update_z() -> void:
	z_index = Z_BASE + clampi(roundi(RiverGrid.VIEW_SIZE.x * 2.0 - global_position.x), 0, 1000)

func _process(_delta : float) -> void:
	if _world == null:
		return
	var health : HealthComponent = _world.get_component(_entity_id, HealthComponent)
	if health == null:
		return
	_update_z()
	var shield : HyacinthShieldComponent = _world.get_component(_entity_id, HyacinthShieldComponent)
	var shield_hp := shield.hp if shield else 0
	if shield_hp != _shield:
		_shield = shield_hp
		queue_redraw()
	if health.current != _current or health.max != _max:
		_current = health.current
		_max = health.max
		queue_redraw()

func _draw() -> void:
	if _max <= 0:
		return
	var count := _max
	var filled := clampi(_current, 0, count)
	var width := LEFT_WIDTH if count == 1 else SEGMENT_WIDTH * count + 1
	var y := RiverGrid.CELL_SIZE.y * 0.5 - BOTTOM_GAP - HEIGHT
	var x := -floorf(width * 0.5)
	if _shield > 0:
		var pip_left := -floorf(_shield * 3.0 * 0.5)
		for i in _shield:
			draw_rect(Rect2(pip_left + i * 3.0, y - 3.0, 2, 2), SHIELD_COLOR)
	if count == 1:
		# One HP: the left piece without its shading column, closed by the right piece's outline.
		var tex : Texture2D = _piece("left", filled >= 1)
		draw_texture_rect_region(tex, Rect2(x, y, 3, HEIGHT), Rect2(0, 0, 3, HEIGHT))
		var cap : Texture2D = _piece("right", filled >= 1)
		draw_texture_rect_region(cap, Rect2(x + 3, y, 1, HEIGHT), Rect2(2, 0, 1, HEIGHT))
		return
	for i in count:
		var is_filled := i < filled
		var tint := BONUS_TINT if is_filled and i >= count - bonus else Color.WHITE
		if i == 0:
			draw_texture(_piece("left", is_filled), Vector2(x, y), tint)
		else:
			var px := x + LEFT_WIDTH + SEGMENT_WIDTH * (i - 1)
			draw_texture(_piece("right" if i == count - 1 else "middle", is_filled), Vector2(px, y), tint)

func _piece(part : String, is_filled : bool) -> Texture2D:
	return FILLED[style][part] if is_filled else EMPTY[part]
