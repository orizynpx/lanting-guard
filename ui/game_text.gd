class_name GameText
extends RefCounted
## Player-facing tooltip texts for cards, house modules and trash (Indonesian).

const TRAIT_TEXT := {
	"EnergyDropTrait": "Kadang menjatuhkan Energi saat hancur.",
	"ExplodeTrait": "Meledak saat hancur.",
	"NetTrait": "Menjerat jukung yang ditabraknya.",
	"EnrageTrait": "Mengamuk saat HP tinggal setengah.",
	"WaterHyacinthTrait": "Dilindungi perisai eceng gondok.",
}

static func card_tooltip(card : CardResource) -> Dictionary:
	if card == null:
		return {}
	var lines : PackedStringArray = []
	if card.type == CardResource.CardType.UNIT:
		lines.append("Cetak biru jukung · %d Slot Jukung" % card.unit_slot_cost)
		if not card.description.is_empty():
			lines.append(card.description)
		lines.append("HP %d · Serangan %d · menyerang tiap %s dtk" % [card.unit_max_health, card.unit_attack_damage, num(card.unit_attack_cooldown)])
		lines.append("Satu cetak biru bisa dipakai berkali-kali selama Slot Jukung cukup.")
	else:
		lines.append("Barang · %d Energi" % card.energy_cost)
		if not card.description.is_empty():
			lines.append(card.description)
		elif card.item_effect and not card.item_effect.describe().is_empty():
			lines.append(card.item_effect.describe())
	return { "title": card.card_name, "body": "\n".join(lines) }

static func module_tooltip(module : HouseModuleDefinition) -> Dictionary:
	if module == null:
		return {}
	return { "title": module.display_name, "body": "Modul rumah\n" + module.description }

static func trash_tooltip(def : TrashDefinition) -> Dictionary:
	if def == null:
		return {}
	var lines : PackedStringArray = []
	if not def.description.is_empty():
		lines.append(def.description)
	lines.append("HP %d · Kecepatan %s" % [def.max_health, num(def.speed_mult)])
	for t in def.traits:
		if t and TRAIT_TEXT.has(t.get_script().get_global_name()):
			lines.append(TRAIT_TEXT[t.get_script().get_global_name()])
	return { "title": def.display_name, "body": "\n".join(lines) }

## 1.0 -> "1", 1.5 -> "1,5"
static func num(value : float) -> String:
	if is_equal_approx(value, roundf(value)):
		return str(int(roundf(value)))
	return ("%.1f" % value).replace(".", ",")
