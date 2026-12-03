extends Control
## Pasar Terapung (Acil Yuyun): 2 items, 1 jukung the player lacks, 1 house module the player lacks.

const ITEM_OFFERS := 2

@export var art : Texture2D
@export_multiline var dialogue : String = "\"Mau beli apa, Dek?\" tanya Acil Yuyun, pedagang barang bekas di pasar terapung."

@onready var title_label : Label = %TitleLabel
@onready var description_label : Label = %DescriptionLabel
@onready var art_rect : TextureRect = %ArtRect
@onready var options_row : VBoxContainer = %OptionsRow
@onready var result_label : Label = %ResultLabel
@onready var continue_button : Button = %ContinueButton

var _offers : Array[Dictionary] = [] # { "item": Resource, "price": int, "button": Button, "sold": bool }

func _ready() -> void:
	title_label.text = "Pasar Terapung"
	description_label.text = dialogue
	art_rect.texture = art
	art_rect.visible = art != null
	continue_button.text = "Pergi"
	continue_button.visible = true
	continue_button.pressed.connect(CombatSceneTransitions.go_to_map)
	for child in options_row.get_children():
		child.queue_free()
	_build_offers()
	_refresh()

func _build_offers() -> void:
	var config := RunManager.get_config()
	var items : Array[CardResource] = config.item_pool.duplicate()
	items.shuffle()
	for card in items.slice(0, mini(ITEM_OFFERS, items.size())):
		_add_offer(card, card.shop_price)
	var jukung := RunManager.filter_ownable_cards(config.jukung_pool)
	if not jukung.is_empty():
		var card : CardResource = jukung[randi_range(0, jukung.size() - 1)]
		_add_offer(card, card.shop_price)
	var modules := RunManager.filter_unowned_modules(config.module_pool)
	if not modules.is_empty():
		var module : HouseModuleDefinition = modules[randi_range(0, modules.size() - 1)]
		_add_offer(module, module.price)

func _add_offer(item : Resource, price : int) -> void:
	var button := Button.new()
	button.text = "%s — %d Rongsokan" % [_display_name(item), price]
	button.tooltip_text = item.get("description")
	button.pressed.connect(_buy.bind(_offers.size()))
	options_row.add_child(button)
	_offers.append({ "item": item, "price": price, "button": button, "sold": false })

func _buy(index : int) -> void:
	var offer := _offers[index]
	if offer["sold"] or not RunManager.spend_scrap(offer["price"]):
		return
	if offer["item"] is HouseModuleDefinition:
		RunManager.add_module(offer["item"])
	else:
		RunManager.add_card(offer["item"])
	offer["sold"] = true
	(offer["button"] as Button).text = "%s — Terjual" % _display_name(offer["item"])
	_refresh()

func _refresh() -> void:
	var scrap := RunManager.get_scrap()
	result_label.text = "Rongsokan: %d" % scrap
	for offer in _offers:
		(offer["button"] as Button).disabled = offer["sold"] or scrap < offer["price"]

func _display_name(item : Resource) -> String:
	if item is CardResource:
		return item.card_name
	if item is HouseModuleDefinition:
		return item.display_name
	return "?"
