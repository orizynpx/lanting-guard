@tool
extends EditorScript
## Turns data/lanting_data.json (made by tools/xlsx_to_json.py) into .tres resources and
## fills default_run_config.tres. Run it from the Script editor: open this file → File → Run (Ctrl+Shift+X).
##
## Existing files are updated in place, so textures, scenes and anything set by hand stay.
## Safe to run again after every change to the spreadsheet.

const JSON_PATH := "res://data/lanting_data.json"
const TRASH_DIR := "res://entities/trash/definitions/"
const UNIT_DIR := "res://cards/units/"
const ITEM_DIR := "res://cards/items/"
const MODULE_DIR := "res://levels/run/modules/"
const STAGE_DIR := "res://levels/combat/stages/"
const EVENT_DIR := "res://levels/resources/events/"
const CONFIG_PATH := "res://levels/run/default_run_config.tres"

var _trash : Dictionary = {}  # id -> TrashDefinition
var _units : Dictionary = {}  # id -> CardResource
var _items : Dictionary = {}  # id -> CardResource
var _modules : Array[HouseModuleDefinition] = []
var _stages : Array[CombatStageDefinition] = []
var _events : Array[EventResource] = []
var _starting_deck : Array[CardResource] = []
var _shop_items : Array[CardResource] = []
var _errors : int = 0

func _run() -> void:
	var text := FileAccess.get_file_as_string(JSON_PATH)
	var data = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		push_error("Import: cannot read %s. Run tools/xlsx_to_json.py first." % JSON_PATH)
		return
	for dir in [TRASH_DIR, UNIT_DIR, ITEM_DIR, MODULE_DIR, STAGE_DIR, EVENT_DIR]:
		DirAccess.make_dir_recursive_absolute(dir)
	_import_trash(data["trash"])
	_import_units(data["jukung"])
	_import_items(data["items"])
	_import_modules(data["modules"])
	_import_stages(data["stages"])
	_import_events(data["events"])
	_fill_config()
	EditorInterface.get_resource_filesystem().scan()
	print("Import done: %d trash, %d jukung, %d items, %d modules, %d stages, %d events, %d errors" % [
		_trash.size(), _units.size(), _items.size(), _modules.size(), _stages.size(), _events.size(), _errors])

# ------------------------------------------------------------------ helpers

## Loads the existing file (keeps hand-set fields) or makes a new resource.
func _open(path : String, script_class) -> Resource:
	if ResourceLoader.exists(path):
		var existing := load(path)
		if existing and existing.get_script() == script_class:
			return existing
	return script_class.new()

## Sets a property, or reports it when the class does not have it (field renamed?).
func _put(res : Object, prop : String, value) -> void:
	if prop in res:
		res.set(prop, value)
	else:
		_errors += 1
		push_error("Import: %s has no property '%s'" % [res.get_script().resource_path, prop])

func _save(res : Resource, path : String) -> void:
	var err := ResourceSaver.save(res, path)
	if err != OK:
		_errors += 1
		push_error("Import: cannot save %s (error %d)" % [path, err])
		return
	res.take_over_path(path)

# ------------------------------------------------------------------ Sampah

func _import_trash(rows : Array) -> void:
	for row in rows:
		var path : String = TRASH_DIR + row["id"] + ".tres"
		var def : TrashDefinition = _open(path, TrashDefinition)
		def.display_name = row["name"]
		def.max_health = int(row["max_health"])
		def.speed_mult = float(row["speed_mult"])
		var traits : Array[TrashTrait] = []
		match row["trait"]:
			"energy_drop": traits.append(EnergyDropTrait.new())
			"explode": traits.append(ExplodeTrait.new())
			"net": traits.append(NetTrait.new())
			"enrage": traits.append(EnrageTrait.new())
			"water_hyacinth": traits.append(WaterHyacinthTrait.new())
			"": pass
			_: push_warning("Import: unknown trash trait '%s'" % row["trait"])
		# Keep hand-tuned trait values when the trait kind did not change.
		if def.traits.size() != traits.size() or (traits.size() > 0 and def.traits[0].get_script() != traits[0].get_script()):
			def.traits = traits
		_save(def, path)
		_trash[row["id"]] = def

# ------------------------------------------------------------------ Jukung

func _import_units(rows : Array) -> void:
	var template_scene : PackedScene = null
	for row in rows:
		var path : String = UNIT_DIR + row["id"] + ".tres"
		if ResourceLoader.exists(path) and load(path).get("unit_scene"):
			template_scene = load(path).unit_scene
			break
	for row in rows:
		var path : String = UNIT_DIR + row["id"] + ".tres"
		var card : CardResource = _open(path, CardResource)
		if card.card_id.is_empty():
			card.card_id = row["id"]
		card.card_name = row["name"]
		card.type = CardResource.CardType.UNIT
		_put(card, "description", row["description"])
		_put(card, "shop_price", int(row["price"]))
		card.unit_max_health = int(row["max_health"])
		card.unit_slot_cost = int(row["slot_cost"])
		card.unit_attack_damage = int(row["damage"])
		card.unit_attack_cooldown = float(row["cooldown"])
		card.unit_attack_pattern = row["pattern"]
		card.unit_target_mode = CardResource.TargetMode[row["target_mode"]]
		card.unit_projectile = CardResource.ProjectileKind[row["projectile"]]
		if card.get("unit_scene") == null and template_scene:
			card.unit_scene = template_scene
		_save(card, path)
		_units[row["id"]] = card
		if row["starter"]:
			_starting_deck.append(card)

# ------------------------------------------------------------------ Barang

func _import_items(rows : Array) -> void:
	for row in rows:
		var path : String = ITEM_DIR + row["id"] + ".tres"
		var card : CardResource = _open(path, CardResource)
		if card.card_id.is_empty():
			card.card_id = row["id"]
		card.card_name = row["name"]
		card.type = CardResource.CardType.ITEM
		_put(card, "description", row["description"])
		_put(card, "shop_price", int(row["price"]))
		card.energy_cost = int(row["energy_cost"])
		card.item_target = CardResource.ItemTarget[row["target"]]
		card.item_effect = _item_effect(card.item_effect, row)
		_save(card, path)
		_items[row["id"]] = card
		for i in int(row["starter_count"]):
			_starting_deck.append(card)
		if row["shop"]:
			_shop_items.append(card)

## Reuses the current effect when it is the right class, then writes the sheet's numbers.
func _item_effect(current : ItemEffect, row : Dictionary) -> ItemEffect:
	var scripts := {
		"mud_tile": MudTileEffect, "stun": StunEffect, "push": PushEffect, "pull": PullEffect,
		"heal": HealJukungEffect, "mark": MarkEffect, "shield": ShieldEffect,
		"move_jukung": MoveJukungEffect, "summon_raft": SummonRaftEffect, "jamu": JamuEffect,
	}
	if not scripts.has(row["effect"]):
		_errors += 1
		push_error("Import: unknown item effect '%s'" % row["effect"])
		return current
	# Untyped on purpose: each effect class has its own fields.
	var effect = current if current and current.get_script() == scripts[row["effect"]] else scripts[row["effect"]].new()
	var value = row["value"]
	var duration = row["duration"]
	match row["effect"]:
		"mud_tile":
			if row["tile_duration"] != null: effect.tile_seconds = float(row["tile_duration"])
			if duration != null: effect.slow_seconds = float(duration)
			if value != null: effect.speed_delta = float(value)
		"stun":
			if duration != null: effect.seconds = float(duration)
		"push", "pull":
			if value != null: effect.tiles = int(value)
		"heal":
			if value != null: effect.amount = int(value)
		"mark":
			if duration != null: effect.seconds = float(duration)
			if value != null: effect.energy_reward = int(value)
		"shield":
			if duration != null: effect.seconds = float(duration)
			if value != null: effect.bonus_hp = int(value)
		"move_jukung":
			if value != null: effect.distance = int(value)
		"summon_raft":
			if value != null: effect.health = int(value)
		"jamu":
			if duration != null: effect.seconds = float(duration)
			if value != null: effect.energy = int(value)
	return effect

# ------------------------------------------------------------------ Mod. Rumah

func _import_modules(rows : Array) -> void:
	for row in rows:
		var path : String = MODULE_DIR + row["id"] + ".tres"
		var module : HouseModuleDefinition = _open(path, HouseModuleDefinition)
		module.module_id = String(row["id"]).replace("_", "-")
		module.display_name = row["name"]
		module.description = row["description"]
		module.price = int(row["price"])
		module.effect = HouseModuleDefinition.Effect[row["effect"]]
		module.value = int(row["value"])
		_save(module, path)
		_modules.append(module)

# ------------------------------------------------------------------ Pertarungan

func _import_stages(rows : Array) -> void:
	for row in rows:
		var path : String = STAGE_DIR + row["id"] + ".tres"
		var stage : CombatStageDefinition = _open(path, CombatStageDefinition)
		stage.display_name = row["name"]
		stage.tier = CombatStageDefinition.Tier[row["tier"]]
		var categories : Array[CombatStageDefinition.Category] = []
		for c in row["categories"]:
			categories.append(CombatStageDefinition.Category[c])
		stage.categories = categories
		stage.scrap_reward = int(row["scrap_reward"])
		var stones : Array[StoneDefinition] = []
		for s in row["stones"]:
			var stone := StoneDefinition.new()
			stone.cell = Vector2i(int(s["col"]), int(s["row"]))
			stone.direction = StoneDefinition.Direction[s["dir"]]
			stones.append(stone)
		stage.stones = stones
		var waves : Array[WaveDefinition] = []
		for w in row["waves"]:
			var wave := WaveDefinition.new()
			wave.spawn_interval = float(row["spawn_interval"])
			var arus_list : Array[ArusSpawn] = []
			for a in w["arus"]:
				var arus := ArusSpawn.new()
				arus.row = int(a["row"])
				var trash : Array[TrashDefinition] = []
				for id in a["trash"]:
					if _trash.has(id):
						trash.append(_trash[id])
					else:
						_errors += 1
						push_error("Import: stage %s uses unknown trash '%s'" % [row["id"], id])
				arus.trash = trash
				arus_list.append(arus)
			wave.arus = arus_list
			waves.append(wave)
		stage.waves = waves
		for problem in stage.validate():
			push_warning("Import: %s: %s" % [row["id"], problem])
		_save(stage, path)
		_stages.append(stage)

# ------------------------------------------------------------------ Peristiwa

func _import_events(rows : Array) -> void:
	for row in rows:
		var path : String = EVENT_DIR + row["id"] + ".tres"
		var event : EventResource = _open(path, EventResource)
		event.event_name = row["name"]
		event.description = row["dialogue"]
		var options : Array[EventOptionResource] = []
		for o in row["options"]:
			var option := EventOptionResource.new()
			option.option_text = o["label"]
			option.post_text = o["post_text"]
			var effects : Array[EventEffect] = []
			for e in o["effects"]:
				var effect := _event_effect(e)
				if effect:
					effects.append(effect)
			option.effects = effects
			options.append(option)
		event.options = options
		_save(event, path)
		_events.append(event)

func _event_effect(e : Dictionary) -> EventEffect:
	match e["type"]:
		"hp":
			var hp := HpEventEffect.new()
			hp.amount = int(e["amount"])
			return hp
		"scrap":
			var scrap := ScrapEventEffect.new()
			scrap.amount = int(e["amount"])
			return scrap
		"replace_item":
			var replace := ReplaceItemEventEffect.new()
			replace.card = _items.get(e["item"])
			if replace.card == null:
				_errors += 1
				push_error("Import: event uses unknown item '%s'" % e["item"])
			return replace
		"remove_blueprint":
			return RemoveBlueprintEventEffect.new()
		"swap_random_item":
			return SwapRandomItemEventEffect.new()
		"random_module":
			return RandomModuleEventEffect.new()
	_errors += 1
	push_error("Import: unknown event effect '%s'" % e["type"])
	return null

# ------------------------------------------------------------------ RunConfig

func _fill_config() -> void:
	var config : RunConfig = load(CONFIG_PATH)
	config.starting_deck = _starting_deck
	config.stages = _stages
	config.item_pool = _shop_items
	var jukung : Array[CardResource] = []
	for card in _units.values():
		jukung.append(card)
	config.jukung_pool = jukung
	config.module_pool = _modules
	config.event_pool = _events
	_save(config, CONFIG_PATH)
