class_name SlotColumn
extends Control
## Slot Jukung (boat notches) of the jukung panel: one notch per slot, stacked from the bottom.
## They start empty and fill from the bottom up as jukung are placed (filled = in use). With many slots the
## notches overlap so the column keeps its 12x100 gameplay px size.

const PX := PixelArt.SCALE
const EMPTY : Texture2D = preload("res://assets/sprites/ui/hud/slot_jukung_empty.png")
const FILLED : Texture2D = preload("res://assets/sprites/ui/hud/slot_jukung_filled.png")
const HEIGHT := 100
const NOTCH := 12
## Gameplay px between notches when they fit (the art has a 1 px transparent border).
const STEP := 10

var max_slots : int = 0
var used_slots : int = 0

func _init() -> void:
	custom_minimum_size = Vector2(NOTCH, HEIGHT) * PX
	mouse_filter = Control.MOUSE_FILTER_PASS

func set_state(new_used : int, new_max : int) -> void:
	if new_used == used_slots and new_max == max_slots:
		return
	used_slots = clampi(new_used, 0, new_max)
	max_slots = maxi(0, new_max)
	queue_redraw()

func _draw() -> void:
	if max_slots <= 0:
		return
	var step := STEP
	if max_slots > 1 and (max_slots - 1) * STEP + NOTCH > HEIGHT:
		step = maxi(1, floori(float(HEIGHT - NOTCH) / (max_slots - 1)))
	for i in max_slots:
		var top := HEIGHT - NOTCH - i * step
		var texture := FILLED if i < used_slots else EMPTY
		draw_texture_rect(texture, Rect2(Vector2(0, top) * PX, Vector2(NOTCH, NOTCH) * PX), false)
