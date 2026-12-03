class_name RewardPhase
extends Control
## Victory screen of a Pencemaran: scrap already gained plus one card the player may take or skip.

## replaced_card: the owned item given up for `card` (item deck full), or null.
signal card_taken(card : CardResource, replaced_card : CardResource)
signal skipped
signal closed

@export var card_ui_scene : PackedScene

@onready var card_row : HBoxContainer = %CardRow
@onready var take_button : Button = %TakeButton
@onready var skip_button : Button = %SkipButton
@onready var title_label : Label = %TitleLabel

var _card : CardResource
var _resolved : bool = false
## Item cards the player carries now; taking an item when there are MAX_ITEM_CARDS asks which to replace.
var owned_items : Array[CardResource] = []

func _ready() -> void:
	take_button.pressed.connect(_on_take_pressed)
	skip_button.pressed.connect(_on_skip_pressed)
	hide()

func show_offer(title : String, scrap_gained : int, card : CardResource) -> void:
	_resolved = false
	_card = card
	title_label.text = "%s\n+%d Rongsokan" % [title, scrap_gained]
	for child in card_row.get_children():
		child.queue_free()
	if card:
		var column := VBoxContainer.new()
		column.alignment = BoxContainer.ALIGNMENT_CENTER
		card_row.add_child(column)
		var holder := CenterContainer.new()
		column.add_child(holder)
		var ui : CardUI = card_ui_scene.instantiate()
		ui.preview_mode = true
		holder.add_child(ui)
		ui.setup(card)
		var name_label := Label.new()
		name_label.theme_type_variation = &"LabelOnWood"
		name_label.text = card.card_name
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(name_label)
		var kind_label := Label.new()
		kind_label.theme_type_variation = &"LabelSmallOnWood"
		kind_label.text = "Cetak biru jukung" if card.type == CardResource.CardType.UNIT else "Barang"
		kind_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(kind_label)
	take_button.visible = card != null
	take_button.text = "Ambil"
	skip_button.text = "Lewati" if card else "Lanjut"
	show()

func _on_take_pressed() -> void:
	if _resolved or _card == null:
		return
	if _card.type == CardResource.CardType.ITEM and owned_items.size() >= RunDeckOps.MAX_ITEM_CARDS:
		var screen := ItemReplaceScreen.new()
		add_child(screen)
		screen.open(_card, owned_items)
		screen.replaced.connect(_take.bind(), CONNECT_ONE_SHOT)
		return
	_take(null)

func _take(replaced_card : CardResource) -> void:
	if _resolved:
		return
	_resolved = true
	card_taken.emit(_card, replaced_card)
	_close()

func _on_skip_pressed() -> void:
	if _resolved:
		return
	_resolved = true
	if _card:
		skipped.emit()
	_close()

func _close() -> void:
	hide()
	closed.emit()
