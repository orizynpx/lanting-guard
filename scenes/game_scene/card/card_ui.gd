class_name CardUI
extends PanelContainer

signal drag_ended(card_ui : CardUI, drop_global_position : Vector2)
signal drag_started(card_ui : CardUI, global_position : Vector2)
signal drag_updated(card_ui : CardUI, global_position : Vector2)

@export var card : CardResource
@export var stuck_drag_timeout : float = 4.0
@export var preview_mode : bool = false

var drag_layer : Node = null

@onready var art_rect : TextureRect = %ArtRect
@onready var cost_label : Label = %CostLabel

const CARD_SIZE := Vector2(160, 90)
## 0 = ready; >0 = the share of the wait still left while a queued item card charges.
var _wait_ratio : float = 0.0
const GREY_SHADER : Shader = preload("res://scenes/game_scene/card/card_grey.gdshader")
var _grey_material : ShaderMaterial

## 1 gameplay pixel = 5 screen pixels; card art is drawn at that scale, cropped to its visible pixels.
const PIXEL := PixelArt.SCALE
## Area of the card (gameplay px, card is 32x18) that the art is centred in, left of the cost badge.
const ART_AREA := Rect2i(1, 0, 23, 18)

var _dragging : bool = false
var _drag_offset : Vector2 = Vector2.ZERO
var _original_parent : Node = null
var _original_index : int = 0
var _playable : bool = true
var _pointer_index : int = -1
var _stuck_timer : Timer

func _ready() -> void:
	# Greyed-out look: one material on the card, shared by every child drawing on it.
	_grey_material = ShaderMaterial.new()
	_grey_material.shader = GREY_SHADER
	material = _grey_material
	for child in find_children("*", "CanvasItem", true, false):
		(child as CanvasItem).use_parent_material = true
	_update_shade()
	_stuck_timer = Timer.new()
	_stuck_timer.one_shot = true
	_stuck_timer.timeout.connect(_on_stuck_timeout)
	add_child(_stuck_timer)
	set_process_input(false)
	if preview_mode:
		# PASS: the tooltip still works, clicks still reach the parent (e.g. a selection button).
		mouse_filter = Control.MOUSE_FILTER_PASS

func setup(new_card : CardResource) -> void:
	card = new_card
	if not is_node_ready():
		await ready
	# Blueprints show their Slot cost, items their Energi cost (like the sun cost of a seed packet).
	cost_label.text = str(card.unit_slot_cost if card.type == CardResource.CardType.UNIT else card.energy_cost)
	_set_art(card.texture)
	Tooltips.attach(self, func() -> Dictionary: return GameText.card_tooltip(card))

func _set_art(texture : Texture2D) -> void:
	art_rect.texture = null
	if texture == null:
		return
	var art := PixelArt.crop(texture)
	var art_size := Vector2i(art.get_size())
	@warning_ignore("integer_division")
	var origin := ART_AREA.position + (ART_AREA.size - art_size) / 2
	origin.x = maxi(origin.x, 0)
	art_rect.texture = art
	art_rect.stretch_mode = TextureRect.STRETCH_SCALE
	# Content starts 1 gameplay px inside the card border.
	art_rect.position = Vector2((origin - Vector2i.ONE) * PIXEL)
	art_rect.size = Vector2(art_size * PIXEL)

## Unplayable cards stay hoverable (tooltip) but are shaded and cannot be dragged.
func set_playable(playable : bool) -> void:
	_playable = playable
	if not playable and _dragging:
		_finish_drag(global_position + _drag_offset)
	_update_shade()

## Item queue: `ratio` (0..1) of the wait still left; the shade drains from the top down.
func set_wait(ratio : float) -> void:
	ratio = clampf(ratio, 0.0, 1.0)
	if is_equal_approx(ratio, _wait_ratio):
		return
	_wait_ratio = ratio
	_update_shade()

func _update_shade() -> void:
	if _grey_material == null:
		return
	var greyed := not _playable or _wait_ratio > 0.0
	_grey_material.set_shader_parameter("grey", 1.0 if greyed else 0.0)
	_grey_material.set_shader_parameter("ready_ratio", 1.0 - _wait_ratio if _wait_ratio > 0.0 else 0.0)
	_sync_shader_rect()
	set_process(greyed and not _dragging)

## The shader measures the charge in canvas coordinates, so it follows the card's place on screen.
func _sync_shader_rect() -> void:
	_grey_material.set_shader_parameter("card_top", global_position.y)
	_grey_material.set_shader_parameter("card_height", size.y)

func _process(_delta : float) -> void:
	if _grey_material:
		_sync_shader_rect()

func _gui_input(event : InputEvent) -> void:
	if preview_mode:
		return
	if not _playable or _dragging:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_begin_drag(-1, event.global_position)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenTouch and event.pressed:
		_begin_drag(event.index, event.position)
		get_viewport().set_input_as_handled()

func _begin_drag(pointer_index : int, global_pos : Vector2) -> void:
	_dragging = true
	_pointer_index = pointer_index
	_drag_offset = global_pos - global_position
	_original_parent = get_parent()
	_original_index = get_index()
	if drag_layer and _original_parent:
		_original_parent.remove_child(self)
		drag_layer.add_child(self)
	global_position = global_pos - _drag_offset
	z_index = 100
	set_process_input(true)
	_stuck_timer.start(stuck_drag_timeout)
	drag_started.emit(self, global_pos)

func _input(event : InputEvent) -> void:
	if not _dragging:
		return
	if _pointer_index == -1:
		if event is InputEventMouseMotion:
			global_position = event.global_position - _drag_offset
			_stuck_timer.start(stuck_drag_timeout)
			drag_updated.emit(self, event.global_position)
			get_viewport().set_input_as_handled()
		elif event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_finish_drag(event.global_position)
			get_viewport().set_input_as_handled()
	else:
		if event is InputEventScreenDrag and event.index == _pointer_index:
			global_position = event.position - _drag_offset
			_stuck_timer.start(stuck_drag_timeout)
			drag_updated.emit(self, event.position)
			get_viewport().set_input_as_handled()
		elif event is InputEventScreenTouch and event.index == _pointer_index and not event.pressed:
			_finish_drag(event.position)
			get_viewport().set_input_as_handled()

func _notification(what : int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _dragging:
		_finish_drag(global_position + _drag_offset)

func _on_stuck_timeout() -> void:
	if _dragging:
		_finish_drag(global_position + _drag_offset)

func _finish_drag(drop_global_position : Vector2) -> void:
	_dragging = false
	_pointer_index = -1
	set_process_input(false)
	_stuck_timer.stop()
	z_index = 0
	drag_ended.emit(self, drop_global_position)

func return_to_hand() -> void:
	if _original_parent == null:
		return
	if get_parent() != _original_parent:
		get_parent().remove_child(self)
		_original_parent.add_child(self)
		_original_parent.move_child(self, clampi(_original_index, 0, _original_parent.get_child_count() - 1))
	z_index = 0
