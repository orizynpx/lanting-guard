class_name RunHud
extends Control
## HUD shared by every screen of a run: house HP and scrap (top left), pause (top right).
## Screens can put their own buttons left of pause with add_action_button() (combat: speed / wave detail).
## Outside combat it reads RunManager; combat sets auto_refresh = false and calls show_hp / show_scrap.

@export var auto_refresh : bool = true

@onready var hp_chip : Control = %HpChip
@onready var hp_label : Label = %HpLabel
@onready var scrap_chip : Control = %ScrapChip
@onready var scrap_label : Label = %ScrapLabel
@onready var pause_button : Button = %PauseButton
@onready var action_slot : HBoxContainer = %ActionSlot
@onready var top_left : HBoxContainer = %TopLeft

var _buffs : Dictionary = {} # StringName -> { "chip": Control, "label": Label, "icon": TextureRect }

var _hp := -1
var _max_hp := -1
var _scrap := -1

func _ready() -> void:
	pause_button.pressed.connect(_on_pause_pressed)
	Tooltips.attach(hp_chip, func() -> Dictionary:
		return { "title": "HP Rumah Lanting", "body": "%d/%d\nRun berakhir jika HP habis." % [maxi(_hp, 0), maxi(_max_hp, 0)] })
	Tooltips.attach(scrap_chip, func() -> Dictionary:
		return { "title": "Rongsokan", "body": "%d dimiliki\nDipakai untuk berbelanja di Pasar Terapung." % maxi(_scrap, 0) })
	Tooltips.attach(pause_button, "Jeda")
	if auto_refresh:
		_refresh_from_run()
		# Outside combat the calm song plays (combat switches it per phase itself).
		MusicDirector.play_calm()

## Moves HP / scrap right so they start at `screen_x` (combat: right of the card panel).
func set_left_clearance(screen_x : float) -> void:
	var safe := top_left.get_parent() as Control
	top_left.position.x = maxf(0.0, screen_x - safe.global_position.x)

## A temporary effect shown right of the scrap: icon + short text, tooltip on hover / tap.
func set_buff(key : StringName, icon : Texture2D, text : String, tooltip : Variant) -> void:
	if not _buffs.has(key):
		var chip := PanelContainer.new()
		chip.theme_type_variation = &"ChipDark"
		chip.custom_minimum_size = Vector2(0, 60)
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 5)
		chip.add_child(row)
		var icon_rect := TextureRect.new()
		icon_rect.custom_minimum_size = Vector2(60, 60)
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon_rect)
		var box := Control.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(box)
		var label := Label.new()
		label.anchor_top = 0.5
		label.anchor_bottom = 0.5
		box.add_child(label)
		top_left.add_child(chip)
		_buffs[key] = { "chip": chip, "label": label, "icon": icon_rect }
	var buff : Dictionary = _buffs[key]
	(buff["icon"] as TextureRect).texture = icon
	(buff["label"] as Label).text = text
	_fit(buff["label"])
	Tooltips.attach(buff["chip"], tooltip)

func clear_buff(key : StringName) -> void:
	if _buffs.has(key):
		(_buffs[key]["chip"] as Control).queue_free()
		_buffs.erase(key)

## RunManager has no signals, and HP / scrap can change in the shop, the dermaga or an event,
## so the values are polled; labels are only rewritten when a value changes.
func _process(_delta : float) -> void:
	if auto_refresh:
		_refresh_from_run()

func _refresh_from_run() -> void:
	show_hp(RunManager.get_hp(), RunManager.get_max_hp())
	show_scrap(RunManager.get_scrap())

func show_hp(current : int, max_hp : int) -> void:
	if current == _hp and max_hp == _max_hp:
		return
	_hp = current
	_max_hp = max_hp
	hp_label.text = "%d/%d" % [current, max_hp]
	_fit(hp_label)

func show_scrap(amount : int) -> void:
	if amount == _scrap:
		return
	_scrap = amount
	scrap_label.text = str(amount)
	_fit(scrap_label)

## The label sits in a box as wide as its text, so the font's line height does not make the chip
## taller than its 12 px icon.
func _fit(label : Label) -> void:
	var box := label.get_parent() as Control
	box.custom_minimum_size.x = label.get_minimum_size().x
	var height := label.get_minimum_size().y
	label.offset_left = 0.0
	label.offset_right = box.custom_minimum_size.x
	label.offset_top = -height * 0.5
	label.offset_bottom = height * 0.5

## Adds a button left of the pause button (placed in order, the first one furthest left).
func add_action_button(button : Control) -> void:
	if button.get_parent():
		button.reparent(action_slot, false)
	else:
		action_slot.add_child(button)

## The template's PauseMenuController opens its menu on ui_cancel; the button sends the same action
## (press, then release, so the action does not stay held).
func _on_pause_pressed() -> void:
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = "ui_cancel"
		event.pressed = pressed
		Input.parse_input_event(event)
