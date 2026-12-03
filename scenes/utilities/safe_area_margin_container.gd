extends Control
## Keeps the HUD inside the screen padding rule of SafeArea (gameplay px 16, 4, 8, 4 for left, top,
## right, bottom; left and right swap when the camera hole is on the right). Follows screen flips.

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	SafeArea.changed.connect(func(_mirrored : bool) -> void: _apply_safe_area())
	_apply_safe_area()

func _apply_safe_area() -> void:
	offset_left = SafeArea.left() * SafeArea.SCALE
	offset_top = SafeArea.top() * SafeArea.SCALE
	offset_right = -SafeArea.right() * SafeArea.SCALE
	offset_bottom = -SafeArea.bottom() * SafeArea.SCALE
