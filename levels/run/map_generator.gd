class_name MapGenerator
extends RefCounted

enum NodeType { COMBAT, ELITE, MARKET, WORKSHOP, EVENT, BOSS, ORIGIN }

const NODE_TYPE_LABELS := {
	NodeType.COMBAT: "Pencemaran",
	NodeType.ELITE: "Pencemaran Besar",
	NodeType.MARKET: "Pasar Terapung",
	NodeType.WORKSHOP: "Dermaga",
	NodeType.EVENT: "Peristiwa",
	NodeType.BOSS: "Sumber Pencemaran",
	NodeType.ORIGIN: "Desa Pisung",
}

## Galih's home village: the node before the first floor, where every run starts.
const ORIGIN_ID := "origin"

## Jumlah lantai (Desa Pisung ada sebelum lantai pertama; lantai terakhir Sumber Pencemaran).
const FLOOR_COUNT := 11
## Setiap rute (jalur dari Desa Pisung ke Sumber Pencemaran) melewati minimal satu node tiap tipe ini.
## Dermaga tidak perlu: lantai sebelum boss selalu Dermaga.
const REQUIRED_PER_ROUTE := [NodeType.ELITE, NodeType.MARKET, NodeType.EVENT]
## Tipe yang tidak boleh muncul dua kali berturut-turut dalam satu jalur (induk -> anak).
const NO_REPEAT_TYPES := [NodeType.MARKET, NodeType.WORKSHOP, NodeType.EVENT]
## Pencemaran Besar baru boleh muncul mulai lantai ini (0-based; lantai ke-4).
const ELITE_MIN_FLOOR := 3
## Peluang sebuah node mendapat cabang kedua.
const SECOND_BRANCH_CHANCE := 0.45

static func node_type_label(type : int) -> String:
	return NODE_TYPE_LABELS.get(type, "?")

static func generate(
	run_seed : int = -1,
	floor_count : int = FLOOR_COUNT,
	min_nodes_per_floor : int = 2,
	max_nodes_per_floor : int = 4,
	max_connections_per_node : int = 2
) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = run_seed if run_seed != -1 else randi()

	var floor_node_ids : Array = []
	var nodes : Dictionary = {}

	# 1. Node per lantai (tipe ditentukan setelah cabang dibuat).
	for floor_idx in range(floor_count):
		var count : int = 1
		if floor_idx != floor_count - 1:
			count = rng.randi_range(min_nodes_per_floor, max_nodes_per_floor)

		var ids : Array = []
		for col in range(count):
			var node_id : String = "f%d_n%d" % [floor_idx, col]
			nodes[node_id] = {
				"id": node_id,
				"type": -1,
				"floor": floor_idx,
				"column": col,
				"connections": [],
			}
			ids.append(node_id)
		floor_node_ids.append(ids)

	# 2. Cabang antar lantai: setiap node punya 1 sampai max_connections_per_node cabang.
	for floor_idx in range(floor_count - 1):
		_connect_floors(nodes, floor_node_ids[floor_idx], floor_node_ids[floor_idx + 1], max_connections_per_node, rng)

	# 3. Tipe node (butuh cabang untuk mencegah perulangan).
	_assign_types(nodes, floor_node_ids, rng)

	var start_ids : Array = floor_node_ids[0].duplicate()
	var boss_id : String = floor_node_ids[floor_count - 1][0]
	nodes[ORIGIN_ID] = {
		"id": ORIGIN_ID,
		"type": NodeType.ORIGIN,
		"floor": -1,
		"column": 0,
		"connections": start_ids.duplicate(),
	}

	return {
		"seed": rng.seed,
		"floor_node_ids": floor_node_ids,
		"start_ids": start_ids,
		"boss_id": boss_id,
		"origin_id": ORIGIN_ID,
		"nodes": nodes,
	}

# --- Cabang ---

## Menyambung dua lantai tanpa garis yang bersilangan.
## Setiap node di lantai ini mendapat rentang kolom berurutan [lo, hi] di lantai berikutnya
## (1 sampai max_conn cabang). Rentang node sesudahnya dimulai di hi (berbagi node) atau hi + 1,
## jadi urutan garis selalu searah (tidak menyilang) dan tidak ada node yang terlewat.
static func _connect_floors(nodes : Dictionary, current_ids : Array, next_ids : Array, max_conn : int, rng : RandomNumberGenerator) -> void:
	var n := current_ids.size()
	var m := next_ids.size()
	var k := maxi(1, max_conn)
	if m > k * n:
		# Slot cabang tidak cukup untuk menjangkau semua node: terpaksa menaikkan batas.
		k = ceili(float(m) / float(n))
		push_warning("MapGenerator: %d node tidak cukup untuk %d node berikutnya; batas cabang jadi %d." % [n, m, k])

	var lo := 0
	for i in n:
		var remaining := n - 1 - i
		# Pilihan yang masih memungkinkan semua node berikutnya terjangkau: [hi, next_lo].
		var options : Array = []
		for hi in range(lo, mini(lo + k, m)):
			if remaining == 0:
				if hi == m - 1:
					options.append([hi, -1])
				continue
			for next_lo in [hi, hi + 1]:
				if next_lo <= m - 1 and next_lo + k * remaining - 1 >= m - 1:
					options.append([hi, next_lo])

		# Utamakan 1 cabang; peluang SECOND_BRANCH_CHANCE untuk lebih dari 1.
		var want_more := rng.randf() < SECOND_BRANCH_CHANCE
		var preferred := options.filter(func(o): return (o[0] > lo) == want_more)
		if not preferred.is_empty():
			options = preferred

		# Pilih yang paling sejajar dengan posisi node berikutnya supaya map tetap rapi.
		var choice : Array = options[rng.randi_range(0, options.size() - 1)]
		if remaining > 0:
			var ideal := _column_on(i + 1, n, m)
			var best : Array = []
			var best_dist := 1 << 30
			for o in options:
				var dist := absi(int(o[1]) - ideal)
				if dist < best_dist:
					best_dist = dist
					best = [o]
				elif dist == best_dist:
					best.append(o)
			choice = best[rng.randi_range(0, best.size() - 1)]

		var conns : Array = nodes[current_ids[i]]["connections"]
		for t in range(lo, int(choice[0]) + 1):
			conns.append(next_ids[t])
		lo = int(choice[1])

## Kolom yang sejajar di lantai lain (berdasarkan posisi relatif).
static func _column_on(index : int, from_size : int, to_size : int) -> int:
	if from_size <= 1:
		return int(round((to_size - 1) / 2.0))
	return int(round(float(index) / float(from_size - 1) * float(to_size - 1)))

# --- Tipe node ---

## Lantai pertama Pencemaran, lantai sebelum boss Dermaga, lantai terakhir boss; sisanya acak.
## Setelah itu setiap rute dijamin melewati minimal satu node dari tiap tipe di REQUIRED_PER_ROUTE.
static func _assign_types(nodes : Dictionary, floor_node_ids : Array, rng : RandomNumberGenerator) -> void:
	var floor_count := floor_node_ids.size()
	var parents := _parents_of(nodes)
	for node_id in floor_node_ids[0]:
		nodes[node_id]["type"] = NodeType.COMBAT
	if floor_count >= 3:
		for node_id in floor_node_ids[floor_count - 2]:
			nodes[node_id]["type"] = NodeType.WORKSHOP
	nodes[floor_node_ids[floor_count - 1][0]]["type"] = NodeType.BOSS

	# Acak lantai demi lantai (induk sudah bertipe, jadi perulangan dengan induk bisa dihindari).
	for floor_idx in range(1, floor_count - 2):
		for node_id in floor_node_ids[floor_idx]:
			var banned := _neighbour_types(nodes, parents, node_id)
			nodes[node_id]["type"] = _pick_node_type(floor_idx, banned, rng)

	# Beberapa putaran: mengubah node bertipe wajib bisa membuka rute baru tanpa tipe itu.
	for round_idx in 4:
		for type in REQUIRED_PER_ROUTE:
			_cover_every_route(nodes, parents, floor_node_ids, type, rng)

## Selama masih ada rute tanpa `type`, ubah satu node di rute itu menjadi `type`.
## Utamakan Pencemaran, lalu Dermaga, lalu tipe lain; dan yang tidak bersebelahan dengan `type`.
static func _cover_every_route(nodes : Dictionary, parents : Dictionary, floor_node_ids : Array, type : int, rng : RandomNumberGenerator) -> void:
	var floor_count := floor_node_ids.size()
	for attempt in 64:
		var route := _route_without(nodes, floor_node_ids, type, rng)
		if route.is_empty():
			return
		var tiers : Array = [[], [], []]
		for node_id in route:
			var floor_idx := int(nodes[node_id]["floor"])
			if floor_idx < 1 or floor_idx > floor_count - 3:
				continue
			if type == NodeType.ELITE and floor_idx < ELITE_MIN_FLOOR:
				continue
			var current := int(nodes[node_id]["type"])
			var rank := 0 if current == NodeType.COMBAT else (1 if current == NodeType.WORKSHOP else 2)
			(tiers[rank] as Array).append(node_id)
		var candidates : Array = []
		for tier : Array in tiers:
			if tier.is_empty():
				continue
			candidates = tier.filter(func(id): return not _neighbour_types(nodes, parents, id).has(type))
			if candidates.is_empty():
				candidates = tier
			break
		if candidates.is_empty():
			push_warning("MapGenerator: ada rute tanpa %s yang tidak bisa diperbaiki." % node_type_label(type))
			return
		nodes[candidates[rng.randi_range(0, candidates.size() - 1)]]["type"] = type

## Satu rute acak (lantai pertama sampai boss) yang tidak melewati `type`; kosong jika tidak ada.
static func _route_without(nodes : Dictionary, floor_node_ids : Array, type : int, rng : RandomNumberGenerator) -> Array:
	var floor_count := floor_node_ids.size()
	# ok[id]: dari node ini ada jalan sampai boss tanpa melewati `type`.
	var ok : Dictionary = {}
	for floor_idx in range(floor_count - 1, -1, -1):
		for node_id in floor_node_ids[floor_idx]:
			var good := int(nodes[node_id]["type"]) != type
			if good and floor_idx < floor_count - 1:
				good = (nodes[node_id]["connections"] as Array).any(func(c): return ok.get(c, false))
			ok[node_id] = good
	var options : Array = (floor_node_ids[0] as Array).filter(func(id): return ok[id])
	var route : Array = []
	while not options.is_empty():
		var node_id : String = options[rng.randi_range(0, options.size() - 1)]
		route.append(node_id)
		options = (nodes[node_id]["connections"] as Array).filter(func(id): return ok.get(id, false))
	return route

## Tipe anti-perulangan yang sudah dipakai induk atau anak node ini.
static func _neighbour_types(nodes : Dictionary, parents : Dictionary, node_id : String) -> Array:
	var result : Array = []
	var neighbours : Array = []
	neighbours.append_array(parents.get(node_id, []))
	neighbours.append_array(nodes[node_id]["connections"])
	for other_id in neighbours:
		var t : int = int(nodes[other_id]["type"])
		if NO_REPEAT_TYPES.has(t) and not result.has(t):
			result.append(t)
	return result

static func _parents_of(nodes : Dictionary) -> Dictionary:
	var parents : Dictionary = {}
	for node_id in nodes:
		for child_id in nodes[node_id]["connections"]:
			if not parents.has(child_id):
				parents[child_id] = []
			parents[child_id].append(node_id)
	return parents

static func _pick_node_type(floor_idx : int, banned : Array, rng : RandomNumberGenerator) -> int:
	var weights : Dictionary = {
		NodeType.COMBAT: 45.0,
		NodeType.ELITE: 0.0,
		NodeType.MARKET: 12.0,
		NodeType.WORKSHOP: 6.0,
		NodeType.EVENT: 22.0,
	}
	if floor_idx >= ELITE_MIN_FLOOR:
		weights[NodeType.ELITE] = 12.0 + float(floor_idx) * 1.5
	for type in banned:
		weights[type] = 0.0
	var total : float = 0.0
	for w in weights.values():
		total += w
	if total <= 0.0:
		return NodeType.COMBAT
	var roll : float = rng.randf() * total
	var accum : float = 0.0
	for type in weights.keys():
		if weights[type] <= 0.0:
			continue
		accum += weights[type]
		if roll < accum:
			return type
	return NodeType.COMBAT
