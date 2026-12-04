extends StoryStage
## Pasar Terapung (Acil Yuyun): 2 items, 2 different jukung the player lacks, 1 house module the player lacks.
## Buying keeps the stall open (Acil Yuyun comments on each purchase); "Pergi" ends the visit.

const ITEM_OFFERS := 2
const JUKUNG_OFFERS := 2

@export var art : Texture2D
@export_multiline var dialogue : String = "\"Mau beli apa, Dek?\" tanya Acil Yuyun, pedagang barang bekas di pasar terapung."
## One of these is said after each purchase.
@export var purchase_replies : PackedStringArray = [
	"\"Nah, itu barang bagus, Dek.\"",
	"\"Dijamin awet, asal jangan dipakai mukul batu.\"",
	"\"Pilihan jitu! Acil sendiri yang memperbaikinya.\"",
]
@export_multiline var farewell_after_buying : String = "Acil Yuyun membungkus belanjaanmu dengan daun pisang. \"Hati-hati di hulu, Dek. Sampahnya makin banyak.\""
@export_multiline var farewell_without_buying : String = "\"Lain kali mampir lagi, ya!\" seru Acil Yuyun sambil mendayung ke pembeli lain."

var _offers : Array[Dictionary] = [] # { "item": Resource, "price": int, "button": Button, "sold": bool }
var _bought : bool = false

func _ready() -> void:
	super._ready()
	title_label.text = "Pasar Terapung"
	description_label.text = dialogue
	set_art(art)
	_build_offers()
	add_option("Pergi", _on_leave)
	_refresh()

func _build_offers() -> void:
	var config := RunManager.get_config()
	var items : Array[CardResource] = config.item_pool.duplicate()
	items.shuffle()
	for card in items.slice(0, mini(ITEM_OFFERS, items.size())):
		_add_offer(card, card.shop_price)
	# Different jukung the player does not own yet (fewer if fewer are left).
	var jukung := RunManager.filter_ownable_cards(config.jukung_pool)
	jukung.shuffle()
	for card in jukung.slice(0, mini(JUKUNG_OFFERS, jukung.size())):
		_add_offer(card, card.shop_price)
	var modules := RunManager.filter_unowned_modules(config.module_pool)
	if not modules.is_empty():
		var module : HouseModuleDefinition = modules[randi_range(0, modules.size() - 1)]
		_add_offer(module, module.price)

func _add_offer(item : Resource, price : int) -> void:
	var tooltip : Dictionary = GameText.card_tooltip(item) if item is CardResource else GameText.module_tooltip(item)
	var button := add_option("%s — %d Rongsokan" % [_display_name(item), price], _buy.bind(_offers.size()), false, tooltip)
	# Every offer shows its art, like the house modules (cards: cropped to their visible pixels).
	if item is HouseModuleDefinition and item.texture:
		_show_icon(button, item.texture)
	elif item is CardResource and item.texture:
		_show_icon(button, PixelArt.crop(item.texture))
	_offers.append({ "item": item, "price": price, "button": button, "sold": false })

func _on_leave() -> void:
	finish(farewell_after_buying if _bought else farewell_without_buying)

func _buy(index : int) -> void:
	var offer := _offers[index]
	if offer["sold"] or RunManager.get_scrap() < offer["price"]:
		return
	var item : Resource = offer["item"]
	# Item deck full: choose which owned item to give up before paying.
	if item is CardResource and item.type == CardResource.CardType.ITEM and RunManager.is_item_deck_full():
		var screen := ItemReplaceScreen.new()
		add_child(screen)
		screen.open(item, RunManager.get_item_cards())
		screen.replaced.connect(_buy_replacing.bind(index), CONNECT_ONE_SHOT)
		return
	if not RunManager.spend_scrap(offer["price"]):
		return
	if item is HouseModuleDefinition:
		RunManager.add_module(item)
	else:
		RunManager.add_card(item)
	_mark_sold(index)

func _buy_replacing(old_card : CardResource, index : int) -> void:
	var offer := _offers[index]
	if offer["sold"] or not RunManager.spend_scrap(offer["price"]):
		return
	RunManager.replace_card(old_card, offer["item"])
	_mark_sold(index)

func _mark_sold(index : int) -> void:
	var offer := _offers[index]
	offer["sold"] = true
	_bought = true
	(offer["button"] as Button).text = "%s — Terjual" % _display_name(offer["item"])
	if not purchase_replies.is_empty():
		set_note(purchase_replies[randi_range(0, purchase_replies.size() - 1)])
	_refresh()

func _refresh() -> void:
	var scrap := RunManager.get_scrap()
	for offer in _offers:
		(offer["button"] as Button).disabled = offer["sold"] or scrap < offer["price"]

func _display_name(item : Resource) -> String:
	if item is CardResource:
		return item.card_name
	if item is HouseModuleDefinition:
		return item.display_name
	return "?"

## Offer icon on its button, drawn at gameplay pixel scale.
func _show_icon(button : Button, texture : Texture2D) -> void:
	button.icon = texture
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", int(texture.get_width()) * PixelArt.SCALE)
	button.custom_minimum_size.y = maxf(button.custom_minimum_size.y, texture.get_height() * PixelArt.SCALE)
