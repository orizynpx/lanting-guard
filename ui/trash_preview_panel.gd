class_name TrashPreviewPanel
extends PanelContainer
## "Lihat Sampah": the kinds of trash in the coming wave with HP, speed and trait.

const TRAIT_TEXT := {
	"EnergyDropTrait": "kadang memberi Energi",
	"ExplodeTrait": "meledak",
	"NetTrait": "menjerat jukung",
	"EnrageTrait": "mengamuk saat HP setengah",
	"WaterHyacinthTrait": "perisai eceng gondok",
}

var _list : VBoxContainer

func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	add_child(margin)
	_list = VBoxContainer.new()
	margin.add_child(_list)
	gui_input.connect(_on_gui_input)

func show_wave(wave_number : int, trash_kinds : Array) -> void:
	for child in _list.get_children():
		child.queue_free()
	_add_line("Gelombang %d" % wave_number)
	if trash_kinds.is_empty():
		_add_line("Tidak ada sampah.", SMALL)
	for def in trash_kinds:
		_add_line("%s — HP %d, kecepatan %.1f%s" % [def.display_name, def.max_health, def.speed_mult, _traits(def)], SMALL)
	_add_line("(ketuk untuk menutup)", SMALL)
	visible = true

func _traits(def : TrashDefinition) -> String:
	var parts : PackedStringArray = []
	for t in def.traits:
		if t and TRAIT_TEXT.has(t.get_script().get_global_name()):
			parts.append(TRAIT_TEXT[t.get_script().get_global_name()])
	return "" if parts.is_empty() else ", " + ", ".join(parts)

## Variasi theme (main_theme.tres) untuk teks kecil.
const SMALL := &"LabelSmall"

func _add_line(text : String, variation : StringName = &"") -> void:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	_list.add_child(label)

func _on_gui_input(event : InputEvent) -> void:
	if (event is InputEventMouseButton or event is InputEventScreenTouch) and event.is_pressed():
		visible = false
		accept_event()
