class_name EnergyBar
extends Control
## Energi bar of the item panel (12x100 gameplay px, drawn at 5x). Fills bottom to top like elixir:
## one tick per Energi point (the bar keeps its size, more Energi = more ticks); the point being
## filled is drawn dimmer until it is complete. The outer ring is the overflow (Luapan), with a mark
## at its halfway bonus.

const PX := PixelArt.SCALE
const EMPTY : Texture2D = preload("res://assets/sprites/ui/hud/energy_bar_empty.png")
const INNER : Texture2D = preload("res://assets/sprites/ui/hud/energy_bar_inner_filled.png")
const OUTER : Texture2D = preload("res://assets/sprites/ui/hud/energy_bar_outer_filled.png")
## Rows (gameplay px, inclusive) of the inner channel and of the outer ring in the textures.
const INNER_TOP := 5
const INNER_BOTTOM := 94
const OUTER_TOP := 3
const OUTER_BOTTOM := 96
const TICK_COLOR := Color(0.231, 0.09, 0.145, 1)
const PARTIAL_TINT := Color(1, 1, 1, 0.45)

var max_energy : int = 4
var energy : float = 0.0 ## includes the part of the point being filled
var overflow_ratio : float = 0.0 ## 0..1

func _init() -> void:
	custom_minimum_size = Vector2(12, 100) * PX
	mouse_filter = Control.MOUSE_FILTER_PASS

func set_state(new_energy : float, new_max : int, new_overflow_ratio : float) -> void:
	if is_equal_approx(new_energy, energy) and new_max == max_energy and is_equal_approx(new_overflow_ratio, overflow_ratio):
		return
	energy = new_energy
	max_energy = maxi(1, new_max)
	overflow_ratio = clampf(new_overflow_ratio, 0.0, 1.0)
	queue_redraw()

func _draw() -> void:
	draw_texture_rect(EMPTY, Rect2(Vector2.ZERO, Vector2(12, 100) * PX), false)
	_draw_fill(OUTER, OUTER_TOP, OUTER_BOTTOM, overflow_ratio, Color.WHITE)
	var inner_rows := INNER_BOTTOM - INNER_TOP + 1
	var whole := floori(energy)
	_draw_fill(INNER, INNER_TOP, INNER_BOTTOM, energy / max_energy, PARTIAL_TINT)
	_draw_fill(INNER, INNER_TOP, INNER_BOTTOM, float(whole) / max_energy, Color.WHITE)
	# One tick between every two points.
	for i in range(1, max_energy):
		var row := INNER_BOTTOM + 1 - roundi(float(i) * inner_rows / max_energy)
		draw_rect(Rect2(Vector2(5, row) * PX, Vector2(2, 1) * PX), TICK_COLOR)
	# Halfway mark of the overflow ring (the +1 Slot bonus).
	var half_row := OUTER_BOTTOM - roundi((OUTER_BOTTOM - OUTER_TOP + 1) * 0.5)
	draw_rect(Rect2(Vector2(3, half_row) * PX, Vector2(1, 1) * PX), TICK_COLOR)
	draw_rect(Rect2(Vector2(8, half_row) * PX, Vector2(1, 1) * PX), TICK_COLOR)

## Draws the bottom `ratio` of `texture` between rows top..bottom, whole gameplay pixels only.
func _draw_fill(texture : Texture2D, top : int, bottom : int, ratio : float, tint : Color) -> void:
	var rows := floori(clampf(ratio, 0.0, 1.0) * (bottom - top + 1))
	if rows <= 0:
		return
	var from_row := bottom + 1 - rows
	var src := Rect2(0, from_row, 12, bottom + 1 - from_row)
	draw_texture_rect_region(texture, Rect2(src.position * PX, src.size * PX), src, tint)
