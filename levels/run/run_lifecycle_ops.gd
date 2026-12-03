class_name RunLifecycleOps
extends RefCounted

static func start_new_run(state : RunManager, config : RunConfig, run_seed : int) -> void:
	state.in_progress = true
	state.max_hp = config.starting_hp
	state.current_hp = config.starting_hp
	state.scrap = 0
	state.deck = RunDeckOps.dedupe_unit_cards(config.starting_deck)
	state.card_removals = 0
	state.max_energy = config.starting_max_energy
	state.wave_energy = config.starting_wave_energy
	state.energy_regen_seconds = config.energy_regen_seconds
	state.max_slots = config.starting_max_slots
	state.modules = []
	state.next_combat_bonus_slots = 0
	state.map_seed = run_seed if run_seed != -1 else randi()
	state.config_path = config.resource_path
	state.map_data = MapGenerator.generate(state.map_seed)
	var rng := RandomNumberGenerator.new()
	rng.seed = state.map_seed
	StageAssigner.assign(state.map_data, config, rng)
	state.current_node_id = ""
	state.visited_node_ids = []
	state.floor_index = 0

static func end(state : RunManager) -> void:
	state.in_progress = false

static func clear(state : RunManager) -> void:
	state.in_progress = false
	state.current_hp = 0
	state.max_hp = 0
	state.scrap = 0
	state.deck = []
	state.card_removals = 0
	state.max_energy = 0
	state.wave_energy = 0
	state.energy_regen_seconds = 0.0
	state.max_slots = 0
	state.modules = []
	state.next_combat_bonus_slots = 0
	state.map_data = {}
	state.current_node_id = ""
	state.visited_node_ids = []
	state.floor_index = 0
	state.map_seed = 0
	state.config_path = ""
