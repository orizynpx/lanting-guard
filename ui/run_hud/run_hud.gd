class_name RunHud
extends Control
## HUD run di luar combat: HP rumah lanting, scrap, dan tombol pause.
## Dipasang di map, Pasar Terapung, Dermaga, dan Peristiwa (butuh PauseMenuController di scene yang sama).

@onready var health_label : Label = %HealthLabel
@onready var scrap_label : Label = %ScrapLabel
@onready var pause_button : Button = %PauseButton

var _hp := -1
var _max_hp := -1
var _scrap := -1

func _ready() -> void:
	pause_button.pressed.connect(_on_pause_pressed)
	_refresh()

## RunManager tidak punya sinyal, dan HP/scrap bisa berubah di Pasar Terapung, Dermaga, atau Peristiwa,
## jadi nilainya dicek tiap frame. Label hanya ditulis ulang saat nilainya berubah.
func _process(_delta : float) -> void:
	_refresh()

func _refresh() -> void:
	var hp := RunManager.get_hp()
	var max_hp := RunManager.get_max_hp()
	var scrap := RunManager.get_scrap()
	if hp != _hp or max_hp != _max_hp:
		_hp = hp
		_max_hp = max_hp
		health_label.text = "HP: %d/%d" % [hp, max_hp]
	if scrap != _scrap:
		_scrap = scrap
		scrap_label.text = "Scrap: %d" % scrap

## PauseMenuController membuka menu lewat ui_cancel; tombol ini mengirim aksi yang sama (seperti di combat).
func _on_pause_pressed() -> void:
	var event := InputEventAction.new()
	event.action = "ui_cancel"
	event.pressed = true
	Input.parse_input_event(event)
