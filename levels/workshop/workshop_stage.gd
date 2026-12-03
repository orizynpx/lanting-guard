extends Control
## Dermaga (Amang Ono), free: repair the house (30% of max HP) OR overclock (+2 Slot Jukung next combat).

const REPAIR_RATIO : float = 0.3
const OVERCLOCK_SLOTS : int = 2

@export var art : Texture2D
@export_multiline var dialogue : String = "\"Rumahmu butuh perbaikan? Atau mesin cetaknya mau di-overclock?\" ujar Amang Ono, tukang jukung yang juga berasal dari Desa Pisung.\n\n\"Gratis, kok. Aman.\""

@onready var title_label : Label = %TitleLabel
@onready var description_label : Label = %DescriptionLabel
@onready var art_rect : TextureRect = %ArtRect
@onready var options_row : VBoxContainer = %OptionsRow
@onready var result_label : Label = %ResultLabel
@onready var continue_button : Button = %ContinueButton

func _ready() -> void:
	title_label.text = "Dermaga"
	description_label.text = dialogue
	art_rect.texture = art
	art_rect.visible = art != null
	result_label.text = "HP: %d/%d" % [RunManager.get_hp(), RunManager.get_max_hp()]
	continue_button.text = "Pergi"
	continue_button.visible = true
	continue_button.pressed.connect(CombatSceneTransitions.go_to_map)
	for child in options_row.get_children():
		child.queue_free()
	var repair := Button.new()
	repair.text = "Perbaiki Rumah (+%d HP)" % _repair_amount()
	repair.disabled = RunManager.get_hp() >= RunManager.get_max_hp()
	repair.pressed.connect(_on_repair)
	options_row.add_child(repair)
	var overclock := Button.new()
	overclock.text = "Overclocking (+%d Slot Jukung untuk pertarungan berikutnya)" % OVERCLOCK_SLOTS
	overclock.pressed.connect(_on_overclock)
	options_row.add_child(overclock)

func _repair_amount() -> int:
	return maxi(1, int(round(RunManager.get_max_hp() * REPAIR_RATIO)))

func _on_repair() -> void:
	RunManager.heal(_repair_amount())
	_finish("Rumah lanting diperbaiki. HP: %d/%d" % [RunManager.get_hp(), RunManager.get_max_hp()])

func _on_overclock() -> void:
	RunManager.add_next_combat_bonus_slots(OVERCLOCK_SLOTS)
	_finish("Mesin cetak di-overclock: +%d Slot Jukung di pertarungan berikutnya." % OVERCLOCK_SLOTS)

func _finish(text : String) -> void:
	result_label.text = text
	for child in options_row.get_children():
		child.queue_free()
