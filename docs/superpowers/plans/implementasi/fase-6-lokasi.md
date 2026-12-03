# Fase 6 — Lokasi

**Tujuan:** peta berisi 6 jenis Lokasi sesuai GDD. Setiap node pertarungan membawa stage (dan modifier
untuk Pencemaran Besar), setiap Lokasi memberi hadiah atau layanan sesuai sheet, dan menang di Sumber
Pencemaran = menang satu run.

**Branch:** `feature/fase-6-lokasi`
**Butuh:** Fase 2–5.

| Lokasi | `MapGenerator.NodeType` | Isi |
|---|---|---|
| Pencemaran | `COMBAT` | Stage sesuai tier lantai; hadiah Rongsokan + 1 Barang (bisa dilewati) |
| Pencemaran Besar | `ELITE` | Stage + 1 modifier acak; hadiah Rongsokan + 1 jukung yang belum dimiliki |
| Sumber Pencemaran | `BOSS` | Stage boss (3 gelombang); menang = run selesai |
| Peristiwa | `EVENT` | Event dari pool; 2–4 opsi dengan efek |
| Pasar Terapung | `MARKET` | 2 Barang, 1 jukung belum dimiliki, 1 modul belum dimiliki |
| Dermaga | `WORKSHOP` | Perbaiki Rumah (30% HP maks) **atau** Overclocking (+2 slot pertarungan berikutnya) |

Harta Karun (`TREASURE`) dihapus karena tidak ada di GDD.

> Save lama tidak kompatibel setelah fase ini (nomor tipe node berubah). Mulai New Game.

---

## Langkah 6.1 — Jenis Lokasi, stage per node, dan config run

### a. `levels/run/map_generator.gd`

1. Ganti enum dan label:

```gdscript
enum NodeType { COMBAT, ELITE, MARKET, WORKSHOP, EVENT, BOSS }

const NODE_TYPE_LABELS := {
	NodeType.COMBAT: "Pencemaran",
	NodeType.ELITE: "Pencemaran Besar",
	NodeType.MARKET: "Pasar Terapung",
	NodeType.WORKSHOP: "Dermaga",
	NodeType.EVENT: "Peristiwa",
	NodeType.BOSS: "Sumber Pencemaran",
}
```

2. Di `_pick_node_type`, hapus baris `NodeType.TREASURE: 10.0,` dari `weights`.

### b. `levels/run/stage_assigner.gd`

```gdscript
class_name StageAssigner
extends RefCounted
## Gives every node of a new map what it needs: combat nodes a stage (+ a modifier for Pencemaran
## Besar), Peristiwa nodes an event. Stored as resource paths and ints so the map can be saved.

## Tier by floor (0-based): 0–1 Easy, 2–3 Medium, 4–5 Hard. The last floor is the boss.
static func tier_for_floor(floor_idx : int) -> int:
	if floor_idx <= 1:
		return CombatStageDefinition.Tier.EASY
	if floor_idx <= 3:
		return CombatStageDefinition.Tier.MEDIUM
	return CombatStageDefinition.Tier.HARD

static func assign(map_data : Dictionary, config : RunConfig, rng : RandomNumberGenerator) -> void:
	var nodes : Dictionary = map_data.get("nodes", {})
	for node_id in nodes.keys():
		var info : Dictionary = nodes[node_id]
		match int(info.get("type", -1)):
			MapGenerator.NodeType.COMBAT:
				_assign_stage(info, config, CombatStageDefinition.Category.PENCEMARAN, rng)
			MapGenerator.NodeType.ELITE:
				_assign_stage(info, config, CombatStageDefinition.Category.PENCEMARAN_BESAR, rng)
				var kinds := CombatModifier.rollable()
				info["modifier"] = kinds[rng.randi_range(0, kinds.size() - 1)]
			MapGenerator.NodeType.BOSS:
				_assign_stage(info, config, CombatStageDefinition.Category.SUMBER_PENCEMARAN, rng)
			MapGenerator.NodeType.EVENT:
				if not config.event_pool.is_empty():
					var event : EventResource = config.event_pool[rng.randi_range(0, config.event_pool.size() - 1)]
					info["event"] = event.resource_path

static func _assign_stage(info : Dictionary, config : RunConfig, category : int, rng : RandomNumberGenerator) -> void:
	var tier := CombatStageDefinition.Tier.BOSS
	if category != CombatStageDefinition.Category.SUMBER_PENCEMARAN:
		tier = tier_for_floor(int(info.get("floor", 0)))
	var candidates := _stages(config, category, tier)
	if candidates.is_empty():
		candidates = _stages(config, category, -1)
	if candidates.is_empty():
		push_warning("Tidak ada stage untuk kategori %d" % category)
		return
	var stage : CombatStageDefinition = candidates[rng.randi_range(0, candidates.size() - 1)]
	info["stage"] = stage.resource_path
	info["waves"] = stage.waves.size()
	info["modifier"] = CombatModifier.Kind.NONE

## Stages of a category and tier (-1 = any tier).
static func _stages(config : RunConfig, category : int, tier : int) -> Array[CombatStageDefinition]:
	var result : Array[CombatStageDefinition] = []
	for stage in config.stages:
		if stage and stage.categories.has(category) and (tier == -1 or stage.tier == tier):
			result.append(stage)
	return result
```

### c. `levels/run/run_manager.gd`

1. Konstanta dan export:

```gdscript
const DEFAULT_CONFIG_PATH : String = "res://levels/run/default_run_config.tres"

@export var config_path : String = ""
```

2. Tambahkan:

```gdscript
## The RunConfig this run started from (pools for rewards, shop and events).
static func get_config() -> RunConfig:
	var path := _state().config_path
	return load(path if not path.is_empty() else DEFAULT_CONFIG_PATH)

## The map node the player is on (empty if none).
static func get_current_node() -> Dictionary:
	return _state().map_data.get("nodes", {}).get(_state().current_node_id, {})
```

### d. `levels/run/run_lifecycle_ops.gd` — `start_new_run`

Ganti baris `state.map_data = MapGenerator.generate(state.map_seed)` dengan:

```gdscript
	state.config_path = config.resource_path
	state.map_data = MapGenerator.generate(state.map_seed)
	var rng := RandomNumberGenerator.new()
	rng.seed = state.map_seed
	StageAssigner.assign(state.map_data, config, rng)
```

dan di `clear` tambahkan `state.config_path = ""`.

### e. `levels/map/map_view.gd` — `_on_map_view_node_activated`

Hapus cabang `MapGenerator.NodeType.TREASURE`.

**Cek:** New Game → peta tidak punya ikon Harta Karun; tooltip node menampilkan nama Lokasi baru.

**Commit**
```bash
git add levels/run levels/map/map_view.gd
git commit -m "feat(map): six location types with a stage, modifier or event per node" -m "Fase 6.1"
```

---

## Langkah 6.2 — Ikon node peta

`levels/map/map_node_button.gd` (ganti seluruh isi). Ikon trash bag memakai `map_icon_battle.png`
sampai aset baru tersedia; segitiga dan garis ~ digambar dengan kode.

```gdscript
class_name MapNodeButton
extends Button
## Map node: Pencemaran = trash bag + 1–3 wave lines (~) for its waves; Pencemaran Besar adds a triangle.

const AVAILABLE_COLOR := Color(1, 1, 1, 1)
const CURRENT_COLOR := Color(1.0, 0.95, 0.55, 1.0)
const VISITED_COLOR := Color(0.6, 0.6, 0.6, 1.0)
const LOCKED_COLOR := Color(1, 1, 1, 0.35)
const TRIANGLE_COLOR := Color(0.85, 0.25, 0.2, 0.9)
const WAVE_COLOR := Color(0.55, 0.8, 1.0, 1.0)

const ICON_TEXTURES := {
	MapGenerator.NodeType.COMBAT: preload("res://assets/sprites/ui/map_icon_battle.png"),
	MapGenerator.NodeType.ELITE: preload("res://assets/sprites/ui/map_icon_battle.png"),
	MapGenerator.NodeType.MARKET: preload("res://assets/sprites/ui/map_icon_shop.png"),
	MapGenerator.NodeType.WORKSHOP: preload("res://assets/sprites/ui/map_icon_port.png"),
	MapGenerator.NodeType.EVENT: preload("res://assets/sprites/ui/map_icon_event.png"),
	MapGenerator.NodeType.BOSS: preload("res://assets/sprites/ui/map_icon_boss_battle.png"),
}

@onready var icon_label : Label = %IconLabel
@onready var icon_rect : TextureRect = %IconRect

var node_type : int = 0
var _wave_count : int = 0

func setup(type : int, info : Dictionary = {}) -> void:
	node_type = type
	_wave_count = int(info.get("waves", 0)) if type != MapGenerator.NodeType.BOSS else 0
	var modifier := int(info.get("modifier", CombatModifier.Kind.NONE))
	if icon_label:
		icon_label.text = ""
	tooltip_text = MapGenerator.node_type_label(type)
	if _wave_count > 0:
		tooltip_text += "\n%d gelombang" % _wave_count
	if modifier != CombatModifier.Kind.NONE:
		tooltip_text += "\n%s: %s" % [CombatModifier.LABELS[modifier], CombatModifier.DESCRIPTIONS[modifier]]
	if icon_rect:
		icon_rect.texture = ICON_TEXTURES.get(type)
	queue_redraw()

func set_state(is_available : bool, is_visited : bool, is_current : bool) -> void:
	disabled = not is_available
	if is_current:
		modulate = CURRENT_COLOR
	elif is_visited:
		modulate = VISITED_COLOR
	elif is_available:
		modulate = AVAILABLE_COLOR
	else:
		modulate = LOCKED_COLOR

## Drawn behind the icon (children are drawn after this).
func _draw() -> void:
	var center := size * 0.5
	if node_type == MapGenerator.NodeType.ELITE:
		var r := minf(size.x, size.y) * 0.55
		draw_colored_polygon(PackedVector2Array([
			center + Vector2(0, -r),
			center + Vector2(r * 0.95, r * 0.7),
			center + Vector2(-r * 0.95, r * 0.7),
		]), TRIANGLE_COLOR)
	for i in _wave_count:
		var y := size.y * 0.15 + i * 6.0
		var points := PackedVector2Array()
		for step in 9:
			var x := size.x * 0.1 + step * size.x * 0.1
			points.append(Vector2(x, y + sin(step * 1.6) * 2.0))
		draw_polyline(points, WAVE_COLOR, 2.0)
```

`levels/map/map_view.gd`, di `_spawn_button`, ganti `btn.setup(info.get("type", ...))` dengan:

```gdscript
		btn.setup(info.get("type", MapGenerator.NodeType.COMBAT), info)
```

**Cek:** node Pencemaran menampilkan 1–3 garis ~ sesuai jumlah gelombang stage-nya; Pencemaran Besar
punya segitiga merah dan tooltip modifier.

**Commit**
```bash
git add levels/map
git commit -m "feat(map): pencemaran icons with wave count and elite marker" -m "Fase 6.2"
```

---

## Langkah 6.3 — Pertarungan dari node, modifier di HUD, menang run

### a. `combats/combat_hud.gd`

Tambahkan field `var _wave_suffix : String = ""`, lalu:

```gdscript
func set_modifier(kind : int) -> void:
	_wave_suffix = "" if kind == CombatModifier.Kind.NONE else "  ·  %s" % CombatModifier.LABELS[kind]
```

dan ganti `show_wave`:

```gdscript
func show_wave(wave : int, total_waves : int) -> void:
	_wave_label.text = "Gelombang %d / %d%s" % [wave, total_waves, _wave_suffix]
```

### b. `scenes/game_scene/stage/combat_stage.gd`

1. Ganti `_build_setup()`:

```gdscript
func _build_setup() -> CombatSetup:
	var stage := test_stage
	var modifier := int(test_modifier)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	if RunManager.has_active_run():
		var info := RunManager.get_current_node()
		var path : String = info.get("stage", "")
		if not path.is_empty():
			stage = load(path)
			modifier = int(info.get("modifier", CombatModifier.Kind.NONE))
			rng.seed = RunManager.get_map_seed() + hash(RunManager.get_current_node_id())
	for problem in stage.validate():
		push_warning(problem)
	return CombatSetup.from_stage(stage, modifier, rng)
```

2. Di akhir `_build_controllers()`: `_hud.set_modifier(_setup.modifier)`.
3. Ganti `_on_all_waves_cleared()`:

```gdscript
func _on_all_waves_cleared() -> void:
	if _game_over:
		return
	_game_over = true
	_speed.reset()
	if _setup.is_boss():
		_win_run()
		return
	_scrap.collect(_setup.scrap_reward)
	_reward.show_victory_reward(_reward_category(), _setup.scrap_reward)

## Pencemaran Besar gives a jukung, Pencemaran an item.
func _reward_category() -> int:
	if RunManager.has_active_run() and int(RunManager.get_current_node().get("type", -1)) == MapGenerator.NodeType.ELITE:
		return CombatStageDefinition.Category.PENCEMARAN_BESAR
	return CombatStageDefinition.Category.PENCEMARAN

func _win_run() -> void:
	RunManager.end_run()
	GameState.reset()
	CombatSceneTransitions.go_to_victory()
```

### c. `combats/combat_scene_transitions.gd` — tambahkan:

```gdscript
## Sumber Pencemaran defeated: the run is won.
static func go_to_victory() -> void:
	SceneLoader.load_scene("res://scenes/end_credits/end_credits.tscn")
```

> Layar kemenangan sementara memakai end credits. Ganti path ini saat layar kemenangan khusus dibuat.

**Cek:** masuk ke Pencemaran Besar → label gelombang menampilkan nama modifier dan efeknya terasa.
Kalahkan Sumber Pencemaran → end credits; main menu tidak menampilkan Continue.

**Commit**
```bash
git add combats/combat_hud.gd combats/combat_scene_transitions.gd scenes/game_scene/stage/combat_stage.gd
git commit -m "feat(run): combat from the map node; winning sumber pencemaran ends the run" -m "Fase 6.3"
```

---

## Langkah 6.4 — Hadiah: Rongsokan + 1 kartu yang bisa dilewati

### a. Scene `levels/reward/reward_phase.tscn`

1. Ganti nama node `ScrapButton` menjadi `SkipButton` (tetap *Access as Unique Name*).
2. Tambahkan `Button` `TakeButton` (unique name) di sampingnya; bungkus keduanya dalam `HBoxContainer`.

### b. `levels/reward/reward_phase.gd` (ganti seluruh isi)

```gdscript
class_name RewardPhase
extends Control
## Victory screen of a Pencemaran: scrap already gained plus one card the player may take or skip.

signal card_taken(card : CardResource)
signal skipped
signal closed

@export var card_ui_scene : PackedScene

@onready var card_row : HBoxContainer = %CardRow
@onready var take_button : Button = %TakeButton
@onready var skip_button : Button = %SkipButton
@onready var title_label : Label = %TitleLabel

var _card : CardResource
var _resolved : bool = false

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
		var holder := Control.new()
		holder.custom_minimum_size = Vector2(110, 150)
		card_row.add_child(holder)
		var ui : CardUI = card_ui_scene.instantiate()
		ui.preview_mode = true
		holder.add_child(ui)
		ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ui.setup(card)
	take_button.visible = card != null
	take_button.text = "Ambil"
	skip_button.text = "Lewati" if card else "Lanjut"
	show()

func _on_take_pressed() -> void:
	if _resolved or _card == null:
		return
	_resolved = true
	card_taken.emit(_card)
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
```

### c. `combats/reward_coordinator.gd` (ganti seluruh isi)

```gdscript
class_name RewardCoordinator
extends RefCounted
## Picks the reward card for a won combat and saves the deck when the reward screen closes.

signal victory_confirmed(next_level_path : String)

var _reward_phase : RewardPhase
var _deck : Deck
var _next_level_path : String

func _init(reward_phase : RewardPhase, deck : Deck, next_level_path : String) -> void:
	_reward_phase = reward_phase
	_deck = deck
	_next_level_path = next_level_path
	_reward_phase.card_taken.connect(_on_card_taken)
	_reward_phase.skipped.connect(_on_skipped)
	_reward_phase.closed.connect(_on_closed)

## category: CombatStageDefinition.Category of the node that was won.
func show_victory_reward(category : int, scrap_gained : int) -> void:
	_reward_phase.show_offer("Pencemaran Dibersihkan!", scrap_gained, _pick_card(category))

func _pick_card(category : int) -> CardResource:
	var config := RunManager.get_config()
	var pool : Array[CardResource] = []
	if category == CombatStageDefinition.Category.PENCEMARAN_BESAR:
		pool = RunManager.filter_ownable_cards(config.jukung_pool)
	else:
		pool = config.item_pool.duplicate()
	if pool.is_empty():
		return null
	return pool[randi_range(0, pool.size() - 1)]

func _on_card_taken(card : CardResource) -> void:
	_deck.add_card(card)

## Recycling Bin: scrap for skipping a reward.
func _on_skipped() -> void:
	var bonus := RunManager.module_value(HouseModuleDefinition.Effect.SKIP_REWARD_SCRAP)
	if bonus > 0:
		RunManager.add_scrap(bonus)

func _on_closed() -> void:
	if RunManager.has_active_run():
		RunManager.set_deck(_deck.get_all_cards())
	victory_confirmed.emit(_next_level_path)
```

### d. `combat_stage.gd`

Hapus export `reward_card_pool` (pool kini dari `RunConfig`).

**Cek:** menang Pencemaran → "+10 Rongsokan" dan satu Barang; **Ambil** menambahkan ke deck (cek di
Pasar/Deck), **Lewati** tidak. Pencemaran Besar menawarkan jukung yang belum dimiliki. Dengan Recycling
Bin, Lewati memberi +5 Rongsokan.

**Commit**
```bash
git add levels/reward combats/reward_coordinator.gd scenes/game_scene/stage/combat_stage.gd
git commit -m "feat(reward): scrap plus one skippable item or jukung card" -m "Fase 6.4"
```

---

## Langkah 6.5 — Peristiwa

### a. Efek: tambahkan `can_apply()` dan `apply()` ke setiap file `levels/resources/effects/`

Base `event_effect.gd`, tambahkan di bawah `describe()`:

```gdscript
## False if the option cannot be chosen now (e.g. not enough Rongsokan).
func can_apply() -> bool:
	return true

func apply() -> void:
	pass
```

**HpEventEffect** — HP tidak pernah turun di bawah 1 karena Peristiwa (keputusan default):

```gdscript
func apply() -> void:
	if amount > 0:
		RunManager.heal(amount)
	elif amount < 0:
		RunManager.apply_damage(mini(-amount, RunManager.get_hp() - 1))
```

**ScrapEventEffect**:

```gdscript
func can_apply() -> bool:
	return amount >= 0 or RunManager.get_scrap() >= -amount

func apply() -> void:
	if amount > 0:
		RunManager.add_scrap(amount)
	elif amount < 0:
		RunManager.spend_scrap(-amount)
```

**ReplaceItemEventEffect** — Barang yang diganti dipilih acak (keputusan default):

```gdscript
func apply() -> void:
	if card == null:
		return
	var deck : Array[CardResource] = RunManager.get_deck().duplicate()
	var item_indexes : Array[int] = []
	for i in deck.size():
		if deck[i].type == CardResource.CardType.ITEM:
			item_indexes.append(i)
	if not item_indexes.is_empty():
		deck.remove_at(item_indexes[randi_range(0, item_indexes.size() - 1)])
	deck.append(card)
	RunManager.set_deck(deck)
```

**RemoveBlueprintEventEffect** — selalu menyisakan minimal 1 jukung:

```gdscript
func can_apply() -> bool:
	return _unit_indexes().size() >= 2

func apply() -> void:
	var indexes := _unit_indexes()
	if indexes.size() < 2:
		return
	var deck : Array[CardResource] = RunManager.get_deck().duplicate()
	deck.remove_at(indexes[randi_range(0, indexes.size() - 1)])
	RunManager.set_deck(deck)

func _unit_indexes() -> Array[int]:
	var result : Array[int] = []
	var deck := RunManager.get_deck()
	for i in deck.size():
		if deck[i].type == CardResource.CardType.UNIT:
			result.append(i)
	return result
```

**SwapRandomItemEventEffect** — Barang baru pasti berbeda dari yang dimiliki:

```gdscript
func can_apply() -> bool:
	return not _candidates().is_empty()

func apply() -> void:
	var candidates := _candidates()
	if candidates.is_empty():
		return
	var deck : Array[CardResource] = RunManager.get_deck().duplicate()
	var item_indexes : Array[int] = []
	for i in deck.size():
		if deck[i].type == CardResource.CardType.ITEM:
			item_indexes.append(i)
	if not item_indexes.is_empty():
		deck.remove_at(item_indexes[randi_range(0, item_indexes.size() - 1)])
	deck.append(candidates[randi_range(0, candidates.size() - 1)])
	RunManager.set_deck(deck)

func _candidates() -> Array[CardResource]:
	var owned := {}
	for card in RunManager.get_deck():
		owned[card.card_id] = true
	var result : Array[CardResource] = []
	for card in RunManager.get_config().item_pool:
		if card and not owned.has(card.card_id):
			result.append(card)
	return result
```

**RandomModuleEventEffect**:

```gdscript
func can_apply() -> bool:
	return not RunManager.filter_unowned_modules(RunManager.get_config().module_pool).is_empty()

func apply() -> void:
	var modules := RunManager.filter_unowned_modules(RunManager.get_config().module_pool)
	if not modules.is_empty():
		RunManager.add_module(modules[randi_range(0, modules.size() - 1)])
```

### b. `levels/resources/event_option_resource.gd` (ganti seluruh isi)

```gdscript
class_name EventOptionResource
extends Resource
## One option of an event (sheet "Peristiwa").

@export var option_text : String = "Option"
## Consequences of choosing this option, in order.
@export var effects : Array[EventEffect] = []
## Dialogue shown after choosing.
@export_multiline var post_text : String = ""

func can_choose() -> bool:
	for effect in effects:
		if effect and not effect.can_apply():
			return false
	return true

func describe_effects() -> String:
	var parts : PackedStringArray = []
	for effect in effects:
		if effect and not effect.describe().is_empty():
			parts.append(effect.describe())
	return ". ".join(parts)
```

### c. `levels/event/event_stage.gd` (ganti seluruh isi)

```gdscript
extends Control
## Peristiwa: illustration, title, dialogue and 2–4 options. Hovering an option shows the cards it gives.

## Used only when this scene runs without a run (F6).
@export var fallback_pool : Array[EventResource] = []

@onready var title_label : Label = %TitleLabel
@onready var description_label : Label = %DescriptionLabel
@onready var art_rect : TextureRect = %ArtRect
@onready var options_row : VBoxContainer = %OptionsRow
@onready var result_label : Label = %ResultLabel
@onready var continue_button : Button = %ContinueButton

var _event : EventResource
var _resolved : bool = false

func _ready() -> void:
	continue_button.pressed.connect(_on_continue_pressed)
	continue_button.visible = false
	result_label.text = ""
	_event = _pick_event()
	_display_event()

func _pick_event() -> EventResource:
	if RunManager.has_active_run():
		var path : String = RunManager.get_current_node().get("event", "")
		if not path.is_empty():
			return load(path)
		var pool := RunManager.get_config().event_pool
		if not pool.is_empty():
			return pool[randi_range(0, pool.size() - 1)]
	if not fallback_pool.is_empty():
		return fallback_pool[randi_range(0, fallback_pool.size() - 1)]
	return null

func _display_event() -> void:
	if _event == null:
		title_label.text = "Sungai Tenang"
		description_label.text = "Tidak ada yang terjadi di sini."
		art_rect.visible = false
		continue_button.visible = true
		return
	title_label.text = _event.event_name
	description_label.text = _event.description
	art_rect.visible = _event.texture != null
	art_rect.texture = _event.texture
	for child in options_row.get_children():
		child.queue_free()
	for i in _event.options.size():
		var option : EventOptionResource = _event.options[i]
		var button := Button.new()
		var effects_text := option.describe_effects()
		button.text = option.option_text if effects_text.is_empty() else "%s (%s)" % [option.option_text, effects_text]
		button.tooltip_text = _tooltip(option)
		button.disabled = not option.can_choose()
		button.pressed.connect(_on_option_pressed.bind(i))
		options_row.add_child(button)

## Card details for options that give a card (hover).
func _tooltip(option : EventOptionResource) -> String:
	var lines : PackedStringArray = []
	for effect in option.effects:
		if effect is ReplaceItemEventEffect and effect.card:
			lines.append("%s — %s" % [effect.card.card_name, effect.card.description])
	return "\n".join(lines)

func _on_option_pressed(index : int) -> void:
	if _resolved or _event == null:
		return
	var option : EventOptionResource = _event.options[index]
	if not option.can_choose():
		return
	_resolved = true
	for effect in option.effects:
		if effect:
			effect.apply()
	result_label.text = option.post_text
	for child in options_row.get_children():
		child.queue_free()
	continue_button.visible = true

func _on_continue_pressed() -> void:
	CombatSceneTransitions.go_to_map()
```

### d. Konten lama

Hapus `levels/resources/old_shrine.tres`, `sealed_crate.tres`, `stranded_merchant.tres`,
`trash_whirlpool.tres`, `waterlogged_chest.tres` (format lama). Event dari sheet dibuat di Fase 8.
Untuk tes sekarang, buat `levels/resources/events/sekawanan_ikan.tres`:
- Event Name `Sekawanan Ikan`, Description dari kolom Dialogue
- Option 1 `Selamatkan Ikan`: effects `HpEventEffect(-5)`, `ReplaceItemEventEffect(Lunta)`; Post Text dari sheet
- Option 2 `Tangkap Sampah`: effects `HpEventEffect(-10)`, `ScrapEventEffect(15)`

Masukkan ke **Event Pool** di `default_run_config.tres`.

**Cek:** node Peristiwa menampilkan dialog, opsi dengan efeknya, tooltip Lunta saat hover, teks setelah
memilih; HP dan Rongsokan berubah sesuai opsi.

**Commit**
```bash
git add levels/resources levels/event levels/run/default_run_config.tres
git commit -m "feat(event): event effects and post-option dialogue from the data sheet" -m "Fase 6.5"
```

---

## Langkah 6.6 — Pasar Terapung

### a. Scene

Ganti isi `levels/shop/shop_stage.tscn` dengan susunan Peristiwa: buka `levels/event/event_stage.tscn`,
*Scene → Save Scene As…* → `levels/shop/shop_stage_new.tscn`, ganti script root ke
`levels/shop/shop_stage.gd`, lalu hapus `shop_stage.tscn` lama dan ganti nama file baru menjadi
`shop_stage.tscn` (path yang dipakai peta tetap sama). Node yang dipakai: `TitleLabel`,
`DescriptionLabel`, `ArtRect`, `OptionsRow`, `ResultLabel`, `ContinueButton`.

### b. `levels/shop/shop_stage.gd` (ganti seluruh isi)

```gdscript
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
```

### c. Hapus fitur "hapus kartu"

Hapus `levels/shop/shop_remove_view.gd` dan `.tscn`, `levels/run/run_shop_ops.gd`, serta fungsi
`get_card_removals()` dan `remove_card()` di `run_manager.gd`.

**Cek:** Pasar menampilkan 4 tawaran (2 Barang, 1 jukung, 1 modul) dengan harga; membeli mengurangi
Rongsokan; modul langsung berlaku (mis. Pagar Besi → HP maks +5).

**Commit**
```bash
git add levels/shop levels/run
git commit -m "feat(shop): pasar terapung offers items, a jukung and a house module" -m "Fase 6.6"
```

---

## Langkah 6.7 — Dermaga

### a. Scene

Sama seperti Pasar: ganti `levels/workshop/workshop_stage.tscn` dengan salinan susunan Peristiwa, script
root `levels/workshop/workshop_stage.gd`.

### b. `levels/workshop/workshop_stage.gd` (ganti seluruh isi)

```gdscript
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
```

### c. Hapus upgrade kartu

Hapus `levels/workshop/workshop_upgrade_view.gd` dan `.tscn`, `levels/run/run_workshop_ops.gd`,
`RunManager.upgrade_card()`, serta `create_upgraded()` dan konstanta `UPGRADE_*` di `card_resource.gd`.

**Cek:** Dermaga menawarkan dua pilihan; memilih satu menutup keduanya. Overclocking → pertarungan
berikutnya Slot `0/7`, pertarungan setelahnya kembali `0/5`.

**Commit**
```bash
git add levels/workshop levels/run cards/card_resource.gd
git commit -m "feat(port): dermaga repair or overclocking; remove card upgrades" -m "Fase 6.7"
```

---

## Selesai Fase 6

Satu run lengkap bisa dimainkan: New Game → peta → Pencemaran / Pencemaran Besar / Peristiwa / Pasar /
Dermaga → Sumber Pencemaran → menang. `git log --oneline --grep "Fase 6"` menampilkan 7 commit.
