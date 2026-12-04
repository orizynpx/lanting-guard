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

## Susunan map per lantai (0-based; Desa Pisung ada sebelum lantai pertama).
## Lantai dengan dua tipe membagi node-nodenya ke keduanya (minimal satu node per tipe).
const FLOOR_LAYOUT : Array = [
	[NodeType.COMBAT],                    # 1. Pencemaran
	[NodeType.COMBAT, NodeType.EVENT],    # 2. Pencemaran / Peristiwa
	[NodeType.EVENT],                     # 3. Peristiwa
	[NodeType.MARKET],                    # 4. Pasar Terapung
	[NodeType.ELITE],                     # 5. Pencemaran Besar
	[NodeType.WORKSHOP],                  # 6. Dermaga
	[NodeType.COMBAT],                    # 7. Pencemaran
	[NodeType.MARKET, NodeType.EVENT],    # 8. Pasar Terapung / Peristiwa
	[NodeType.ELITE, NodeType.COMBAT],    # 9. Pencemaran Besar / Pencemaran
	[NodeType.WORKSHOP],                  # 10. Dermaga
	[NodeType.BOSS],                      # 11. Sumber Pencemaran
]
## Peluang sebuah node mendapat cabang kedua.
const SECOND_BRANCH_CHANCE := 0.45

static func node_type_label(type : int) -> String:
	return NODE_TYPE_LABELS.get(type, "?")

static func generate(
	run_seed : int = -1,
	floor_count : int = FLOOR_LAYOUT.size(),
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

## Tipe tiap node mengikuti FLOOR_LAYOUT. Lantai campuran: setiap tipe dapat minimal satu node,
## node sisanya acak di antara tipe lantai itu. Lantai terakhir selalu Sumber Pencemaran.
static func _assign_types(nodes : Dictionary, floor_node_ids : Array, rng : RandomNumberGenerator) -> void:
	var floor_count := floor_node_ids.size()
	for floor_idx in floor_count:
		var types : Array = [NodeType.BOSS]
		if floor_idx < floor_count - 1:
			types = FLOOR_LAYOUT[mini(floor_idx, FLOOR_LAYOUT.size() - 2)]
		var ids : Array = floor_node_ids[floor_idx].duplicate()
		_shuffle(ids, rng)
		for i in ids.size():
			var type : int = types[i] if i < types.size() else types[rng.randi_range(0, types.size() - 1)]
			nodes[ids[i]]["type"] = type

## Acak urutan dengan rng map (supaya seed yang sama menghasilkan map yang sama).
static func _shuffle(items : Array, rng : RandomNumberGenerator) -> void:
	for i in range(items.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = items[i]
		items[i] = items[j]
		items[j] = tmp
