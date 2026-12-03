extends CanvasLayer
## Autoload "Tooltips". Works with a mouse and with touch:
## - hover: shows after DELAY; once a tooltip has been seen, the next hovers within WARM_WINDOW show at once
## - press / tap: shows at once (hides on its own after TAP_HIDE_SECONDS, or on a tap elsewhere)
## - dragging (a card, the map) hides it until the pointer is released
## Usage: Tooltips.attach(control, "Text") or Tooltips.attach(control, func() -> Dictionary: ...)
## Content is a String, or a Dictionary { "title": String, "body": String }, or a Callable returning either.

const DELAY := 0.5
const WARM_WINDOW := 0.6
const TAP_HIDE_SECONDS := 3.0
const DRAG_THRESHOLD := 12.0
const MAX_WIDTH := 480.0
const GAP := 10.0

const META_KEY := &"_tooltip_content"

var _panel : PanelContainer
var _title : Label
var _body : Label

var _owner : Control = null ## control whose tooltip is shown (or pending)
var _pending_since : float = -1.0 ## real time when the hover started; -1 = nothing pending
var _last_hidden_at : float = -100.0
var _shown_by_press : bool = false
var _shown_at : float = 0.0
var _press_position : Vector2 = Vector2.ZERO
var _pointer_down : bool = false
var _suppressed : bool = false ## set while dragging, cleared on release
var _touch_mode : bool = false ## last pointer was a finger (emulated mouse events follow touches)

func _ready() -> void:
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS
	_panel = PanelContainer.new()
	_panel.theme_type_variation = &"PanelDark"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.visible = false
	add_child(_panel)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 2)
	_panel.add_child(box)
	_title = Label.new()
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_title)
	_body = Label.new()
	_body.theme_type_variation = &"LabelSmall"
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_body)

## Gives `control` a tooltip. Calling it again only replaces the content.
func attach(control : Control, content : Variant) -> void:
	if control == null:
		return
	var first := not control.has_meta(META_KEY)
	control.set_meta(META_KEY, content)
	if not first:
		return
	if control.mouse_filter == Control.MOUSE_FILTER_IGNORE:
		control.mouse_filter = Control.MOUSE_FILTER_PASS
	control.mouse_entered.connect(_on_mouse_entered.bind(control))
	control.mouse_exited.connect(_on_mouse_exited.bind(control))
	control.gui_input.connect(_on_gui_input.bind(control))
	control.tree_exiting.connect(_on_owner_gone.bind(control))
	control.visibility_changed.connect(_on_owner_visibility_changed.bind(control))

## Re-reads the content of the shown tooltip (for values that change while it is visible).
func refresh() -> void:
	if _owner and is_instance_valid(_owner) and _panel.visible:
		_fill(_owner)
		_place(_owner)

func hide_tooltip() -> void:
	if _panel.visible:
		_last_hidden_at = _now()
	_panel.visible = false
	_owner = null
	_pending_since = -1.0
	_shown_by_press = false

func _now() -> float:
	return Time.get_ticks_msec() / 1000.0

func _is_warm() -> bool:
	return _panel.visible or _now() - _last_hidden_at <= WARM_WINDOW

func _on_mouse_entered(control : Control) -> void:
	if _suppressed:
		return
	if _is_warm():
		_show(control, false)
	else:
		if _panel.visible:
			hide_tooltip()
		_owner = control
		_pending_since = _now()

func _on_mouse_exited(control : Control) -> void:
	if _owner != control:
		return
	# A tooltip opened by a tap stays until it times out or the next tap elsewhere.
	if _shown_by_press and _touch_mode and not _pointer_down:
		return
	hide_tooltip()

func _on_gui_input(event : InputEvent, control : Control) -> void:
	var pressed : bool = (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
		or (event is InputEventScreenTouch and event.pressed)
	if pressed and not _suppressed:
		_show(control, true)

func _on_owner_gone(control : Control) -> void:
	if _owner == control:
		hide_tooltip()

func _on_owner_visibility_changed(control : Control) -> void:
	if _owner == control and not control.is_visible_in_tree():
		hide_tooltip()

func _input(event : InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_on_pointer(event.pressed, event.position)
	elif event is InputEventScreenTouch:
		_touch_mode = true
		_on_pointer(event.pressed, event.position)
	if event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		_touch_mode = false
	if (event is InputEventMouseMotion and _pointer_down) or event is InputEventScreenDrag:
		if not _suppressed and event.position.distance_to(_press_position) > DRAG_THRESHOLD:
			_suppressed = true
			hide_tooltip()

func _on_pointer(pressed : bool, pointer_position : Vector2) -> void:
	if pressed:
		_pointer_down = true
		_press_position = pointer_position
		# A press outside the shown tooltip's control closes it (the control's own press re-opens it).
		if _owner and is_instance_valid(_owner) and not _owner.get_global_rect().has_point(pointer_position):
			hide_tooltip()
	else:
		_pointer_down = false
		_suppressed = false

func _process(_delta : float) -> void:
	if _owner == null:
		return
	if not is_instance_valid(_owner) or not _owner.is_visible_in_tree():
		hide_tooltip()
		return
	if not _panel.visible and _pending_since >= 0.0 and _now() - _pending_since >= DELAY:
		_show(_owner, false)
	elif _panel.visible and _shown_by_press and _now() - _shown_at >= TAP_HIDE_SECONDS:
		hide_tooltip()

func _show(control : Control, by_press : bool) -> void:
	if not control.has_meta(META_KEY) or not control.is_visible_in_tree():
		return
	_owner = control
	_pending_since = -1.0
	_shown_by_press = by_press
	_shown_at = _now()
	if not _fill(control):
		hide_tooltip()
		return
	_panel.visible = true
	_place(control)

## Returns false when there is nothing to show.
func _fill(control : Control) -> bool:
	var content : Variant = control.get_meta(META_KEY)
	if content is Callable:
		content = (content as Callable).call()
	var title := ""
	var body := ""
	if content is Dictionary:
		title = str(content.get("title", ""))
		body = str(content.get("body", ""))
	elif content != null:
		title = str(content)
	if title.is_empty() and body.is_empty():
		return false
	_title.text = title
	_title.visible = not title.is_empty()
	_body.text = _wrap(body, _body.get_theme_font(&"font"), _body.get_theme_font_size(&"font_size"))
	_body.visible = not body.is_empty()
	_panel.reset_size()
	return true

## Breaks `text` into lines no wider than MAX_WIDTH (done here instead of Label autowrap, whose height
## is measured at a stale width the first time it is shown).
func _wrap(text : String, font : Font, font_size : int) -> String:
	var lines : PackedStringArray = []
	for paragraph in text.split("\n"):
		var line := ""
		for word in paragraph.split(" ", false):
			var candidate := word if line.is_empty() else line + " " + word
			if line.is_empty() or font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= MAX_WIDTH:
				line = candidate
			else:
				lines.append(line)
				line = word
		lines.append(line)
	return "\n".join(lines)

## Above the control if there is room, else below, else beside; kept inside the safe area.
func _place(control : Control) -> void:
	_panel.reset_size()
	var panel_size := _panel.get_combined_minimum_size()
	_panel.size = panel_size
	var rect := control.get_global_rect()
	var screen := get_viewport().get_visible_rect().size
	var px := float(SafeArea.SCALE)
	var min_x := SafeArea.left() * px
	var max_x := screen.x - SafeArea.right() * px - panel_size.x
	var min_y := SafeArea.top() * px
	var max_y := screen.y - SafeArea.bottom() * px - panel_size.y
	var pos := Vector2(rect.get_center().x - panel_size.x * 0.5, rect.position.y - panel_size.y - GAP)
	if pos.y < min_y:
		pos.y = rect.end.y + GAP
	if pos.y > max_y:
		pos.y = clampf(rect.get_center().y - panel_size.y * 0.5, min_y, max_y)
		var fits_right := rect.end.x + GAP + panel_size.x <= screen.x - SafeArea.right() * px
		pos.x = rect.end.x + GAP if fits_right else rect.position.x - panel_size.x - GAP
	pos.x = clampf(pos.x, min_x, maxf(min_x, max_x))
	pos.y = clampf(pos.y, min_y, maxf(min_y, max_y))
	_panel.position = pos
