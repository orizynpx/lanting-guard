# Node Pencemaran, Pencemaran Besar, Sumber Pencemaran — Rencana Implementasi

**Tujuan:** setiap node pertarungan di peta membawa data pertarungannya sendiri (jumlah gelombang,
arus, batu, isi sampah), node Pencemaran Besar membawa satu Modifier Pertarungan, hadiah sesuai
jenis node, dan menang di Sumber Pencemaran = menang satu run.

**Arsitektur:** data pertarungan dirancang sebagai Resource (`CombatStageDefinition` berisi arus, batu,
beberapa `WaveDefinition` berisi batch `TrashSpawn`). Saat run dimulai, peta dibuat lalu tiap node pertarungan diberi stage
(dan modifier untuk Pencemaran Besar), disimpan di `map_data` sebagai path + angka supaya ikut
tersimpan di save. `CombatStage` membangun `CombatSetup` dari node yang sedang aktif;
modifier diterapkan ke `CombatSetup` sebelum grid, batu, dan spawner dibuat. Gaya ECS tetap:
logika di system/ops, data di Resource/komponen.

## Pemetaan istilah ke kode

| GDD | Kode (enum `MapGenerator.NodeType`) |
|---|---|
| Pencemaran | `COMBAT` |
| Pencemaran Besar | `ELITE` |
| Sumber Pencemaran | `BOSS` |
| Gelombang | `WaveDefinition` |
| Arus | `ArusDefinition`: jalur masuk sampah di satu baris (`row`) |
| Batu / boulder | `stone_cells` |
| Rongsokan | scrap |

## Asumsi (mohon dikoreksi)

1. **Arus** adalah jalur masuk sampah yang dirancang per stage di baris tertentu. Setiap batch sampah
   menyebut arus mana yang dipakai (atau acak). Pertarungan biasa dirancang dengan maksimal 3 arus;
   *Lebih Banyak Arus* menambah 1 arus di baris acak yang belum dipakai (batas 4), dan batch dengan
   arus acak ikut memakai arus tambahan itu. Sumber Pencemaran boleh sampai 5.
2. **Satu modifier** per Pencemaran Besar, dipilih acak saat peta dibuat. Sumber Pencemaran tanpa modifier.
3. **Sungai Sempit:** baris 1 dan 5 (indeks 0 dan 4) dihapus sehingga grid menjadi 9×3. Arus dan
   batu di baris 1 pindah ke baris 2, yang di baris 5 pindah ke baris 4, lalu semua baris digeser
   ke atas 1. Arus atau batu yang bertumpuk di sel yang sama digabung.
4. **Jumlah rongsokan** diatur per stage (`scrap_reward`, default 25).
5. **Hadiah kartu** ditawarkan satu kartu saja, dengan tombol Ambil / Lewati. Rongsokan langsung
   masuk, tidak lagi menjadi pilihan "ambil scrap atau kartu".
6. Gelombang di ikon node = jumlah `WaveDefinition` di stage (1–3; Sumber Pencemaran selalu 3).

## Global Constraints

- Grid tetap 9 kolom × 5 baris (3 baris jika *Sungai Sempit*); sel 24×20 px; grid dipusatkan
  vertikal: `origin.y = (144 - rows * 20) / 2`.
- Modifier: Sampah Tebal = max HP semua sampah **+2**; Aliran Deras = `speed_mult` semua sampah **+0.6**;
  Lebih Banyak Arus = **+1 arus**, maks **4** untuk non-Sumber; Sungai Sempit = **−2 baris** (baris 1 & 5).
- Sumber Pencemaran selalu **3** gelombang dan selalu node terakhir peta.
- `map_data` hanya berisi tipe sederhana (String, int, Array, Dictionary), supaya bisa disimpan.

## Review Focus

1. Pencemaran Besar *Sungai Sempit* yang stage-nya punya batu di baris 1 dan 2 pada kolom yang
   sama: setelah dipindah, keduanya menumpuk. Batu cukup satu, dan tidak boleh error.
2. *Lebih Banyak Arus* saat stage sudah punya 4 arus (atau 5 di Sumber): tidak menambah apa pun.
3. Semua arus tertutup batu di kolom terakhir: spawner tetap memunculkan sampah (fallback ke semua
   baris arus), sehingga gelombang tetap bisa selesai.
4. Pool hadiah jukung kosong karena pemain sudah punya semua jukung: hadiah hanya rongsokan, tanpa error.
5. Melanjutkan save lama yang `map_data`-nya belum punya stage: node memakai stage default, tidak crash.

---

## Task 1: Resource stage combat

**File baru di `levels/combat/`:**
- `arus_definition.gd`: `ArusDefinition`, satu arus, berisi `row` (0–4)
- `trash_spawn.gd`: `TrashSpawn`, satu batch sampah: `trash`, `arus` (indeks arus, -1 = acak), `count`, `delay`, `interval`
- `wave_definition.gd`: `WaveDefinition`, berisi `batches : Array[TrashSpawn]`
- `combat_stage_definition.gd`: `CombatStageDefinition` dengan `category` (Pencemaran / Pencemaran Besar /
  Sumber Pencemaran), `display_name`, `arus`, `stone_cells`, `waves`, `scrap_reward = 25`, serta `validate()`
- `combat_modifier.gd`: `CombatModifier.Kind { NONE, SAMPAH_TEBAL, ALIRAN_DERAS, LEBIH_BANYAK_ARUS, SUNGAI_SEMPIT }`
- `combat_setup.gd`: `CombatSetup`, salinan runtime yang boleh diubah modifier:
  `rows`, `arus_rows : Array[int]`, `stone_cells`, `waves`, `trash_hp_bonus`, `trash_speed_bonus`, `scrap_reward`,
  `category`, `modifier`; `static func from_stage(stage : CombatStageDefinition) -> CombatSetup`

**Test:** `tests/unit/test_combat_stage_definition.gd` (aturan `validate()`) dan
`tests/unit/test_combat_setup.gd` (`from_stage` menyalin, tidak berbagi array).

**Commit:**
```bash
git add levels/combat tests/unit/test_combat_stage_definition.gd tests/unit/test_combat_setup.gd
git commit -m "feat(combat): add combat stage, wave, trash batch and arus resources"
```

---

## Task 2: Logika Modifier Pertarungan

**File baru:** `levels/combat/combat_modifier_ops.gd`, `class_name CombatModifierOps extends RefCounted`
- `static func apply(setup : CombatSetup, kind : int, rng : RandomNumberGenerator) -> void`
  - `SAMPAH_TEBAL`: `setup.trash_hp_bonus += 2`
  - `ALIRAN_DERAS`: `setup.trash_speed_bonus += 0.6`
  - `LEBIH_BANYAK_ARUS`: jika jumlah arus < batas (4, atau 5 untuk Sumber Pencemaran), tambah 1 baris acak yang belum ada di `arus_rows`
  - `SUNGAI_SEMPIT`: `rows = 3`; setiap baris `r` dipetakan `clampi(r, 1, 3) - 1`, untuk arus dan batu. Batu duplikat
    dibuang. Arus yang bertumpuk tetap dihitung terpisah supaya indeks arus di batch sampah tidak bergeser.
- `setup.modifier = kind`

**Test:** `tests/unit/test_combat_modifier_ops.gd`
- `test_sampah_tebal_adds_two_hp`, `test_aliran_deras_adds_speed`
- `test_more_arus_adds_one_unused_row`, `test_more_arus_capped_at_four`, `test_more_arus_boss_cap_five`
- `test_narrow_river_moves_outer_rows_inward`: arus `[0, 2, 4]` menjadi `[0, 1, 2]`; batu `(3,0)` menjadi `(3,0)`, `(5,4)` menjadi `(5,2)`
- `test_narrow_river_merges_stacked_stones`: batu `(4,0)` dan `(4,1)` menjadi satu batu `(4,0)`

**Commit:**
```bash
git add levels/combat/combat_modifier_ops.gd* tests/unit/test_combat_modifier_ops.gd
git commit -m "feat(combat): implement combat modifiers"
```

---

## Task 3: Run dimulai dengan peta berisi stage

Saat ini tidak ada kode yang memanggil `MapGenerator.generate()`, jadi task ini juga menyambungkannya.

**File:**
- `levels/run/run_config.gd`, tambah:
  - `@export var combat_stages : Array[CombatStageDefinition]`, semua stage; pool per node dipilih berdasarkan `category`
  - `@export var item_reward_pool : Array[CardResource]`
  - `@export var unit_reward_pool : Array[CardResource]`
- File baru `levels/run/stage_assigner.gd`: `static func assign(map_data : Dictionary, config : RunConfig, rng : RandomNumberGenerator) -> void`.
  Untuk setiap node `COMBAT`/`ELITE`/`BOSS`, tulis ke dictionary node:
  - `"stage"`: `resource_path` stage acak yang `category`-nya cocok dengan tipe node
  - `"waves"`: jumlah gelombang stage itu
  - `"modifier"`: `Kind` acak (selain `NONE`) untuk `ELITE`, `NONE` untuk lainnya
- `levels/run/run_manager.gd`: `start_new_run(config : RunConfig, run_seed := -1)` mengisi deck dan HP dari config,
  lalu `MapGenerator.generate(seed)`, lalu `StageAssigner.assign(...)`, lalu `set_map_data(...)`.
  Panggilan di `main_menu.gd` (dari pembahasan starting deck) disesuaikan.
- `levels/run/map_generator.gd`: label node menjadi "Pencemaran", "Pencemaran Besar", "Sumber Pencemaran".

**Test:** `tests/unit/test_stage_assigner.gd`
- node `BOSS` mendapat stage berkategori Sumber Pencemaran dengan `"waves" == 3`
- setiap `ELITE` punya `"modifier" != NONE`; `COMBAT` dan `BOSS` punya `NONE`
- seed sama menghasilkan penugasan yang sama

**Commit:**
```bash
git add levels/run tests/unit/test_stage_assigner.gd scenes/menus/main_menu/main_menu.gd
git commit -m "feat(run): generate map with combat stages on new run"
```

---

## Task 4: Ikon node di peta

**File:** `levels/map/map_node_button.gd` (+ `.tscn`), aset baru di `assets/sprites/ui/`
- Ikon disusun dari layer, dari belakang ke depan:
  1. `map_icon_elite_triangle.png`, hanya untuk Pencemaran Besar
  2. 1–3 × `map_icon_wave.png` (garis ~), sesuai `"waves"` node
  3. `map_icon_trash_bag.png`, untuk Pencemaran dan Pencemaran Besar; Sumber Pencemaran tetap `map_icon_boss_battle.png`
- `setup(type : int, wave_count : int = 0)`. `map_view.gd` meneruskan `info.get("waves", 0)`.
- Tooltip menampilkan nama node, dan untuk Pencemaran Besar juga nama modifiernya.
- **Aset perlu dibuat tim art.** Sambil menunggu, saya bisa membuat placeholder piksel 10×10.

**Commit:**
```bash
git add levels/map assets/sprites/ui
git commit -m "feat(map): show pencemaran icons with wave count and elite marker"
```

---

## Task 5: CombatStage memakai CombatSetup

**File:** `scenes/game_scene/stage/combat_stage.gd`, `combats/wave_spawner.gd`, `combats/river_grids.gd`
- Hapus export `enemy_scene`, `spawn_interval`, `enemies_per_wave`, `total_waves`, `stone_cells`, `grid_origin`.
  Tambah `@export var test_stage : CombatStageDefinition`, dipakai saat tidak ada run (F6).
- `_build_setup() -> CombatSetup`: ambil node aktif dari `RunManager` lalu `load(info["stage"])`, lalu
  `CombatSetup.from_stage`, lalu `CombatModifierOps.apply(setup, info["modifier"], rng)`. Jika data tidak
  ada (save lama), pakai `test_stage`.
- Grid: `RiverGrid.new(setup.rows, 9, Vector2(24, 20), Vector2(100, (144 - setup.rows * 20) / 2.0))`;
  batu dari `setup.stone_cells`.
- `WaveSpawner`: menerima `setup`. Gelombang ke-N menjalankan `setup.waves[N].batches` berurutan: tunggu `delay`,
  lalu munculkan `count` sampah dengan jeda `interval` di baris `setup.arus_rows[batch.arus]` (acak jika `-1`).
  Gelombang selesai jika semua batch sudah keluar dan tidak ada sampah tersisa. Sebelum `enemy.setup(...)`:
  `enemy.max_health += setup.trash_hp_bonus`, `enemy.speed_mult += setup.trash_speed_bonus`.
- `RiverGrid.spawn_rows()` tidak dipakai lagi untuk spawn (boleh dihapus).
- HUD: tampilkan nama modifier di baris status jika ada.

**Test:** cek manual (spawner bergantung pada node dan Timer).
Cek manual: F6 dengan `test_stage` 2 gelombang, lalu masuk dari peta ke Pencemaran Besar *Sungai Sempit*
(grid 3 baris, terpusat).

**Commit:**
```bash
git add scenes/game_scene/stage combats/wave_spawner.gd combats/river_grids.gd
git commit -m "feat(combat): build combat from node stage and modifier"
```

---

## Task 6: Hadiah setelah menang

**File:** `levels/reward/reward_phase.gd` + `.tscn`, `combats/reward_coordinator.gd`, `combat_stage.gd`
- Saat semua gelombang selesai: `_scrap.collect(setup.scrap_reward)`. Ini menggantikan `victory_scrap` dari perbaikan sebelumnya.
- `RewardPhase.show_card_offer(card : CardResource, scrap_gained : int)`: judul "Pencemaran Dibersihkan!",
  teks "+N Rongsokan", satu kartu, tombol **Ambil** dan **Lewati**. Jika `card == null`, hanya tombol **Lanjut**.
  Tombol "Take Scrap" dan pilihan 3 kartu dihapus.
- Kartu yang ditawarkan:
  - `COMBAT`: acak dari `item_reward_pool`
  - `ELITE`: acak dari `RunManager.filter_ownable_cards(unit_reward_pool)` (jukung yang belum dimiliki)
- `reward_card_pool` di `CombatStage` dihapus; pool diambil dari `RunConfig`.

**Commit:**
```bash
git add levels/reward combats/reward_coordinator.gd scenes/game_scene/stage/combat_stage.gd
git commit -m "feat(reward): scrap plus one skippable item or jukung card"
```

---

## Task 7: Menang di Sumber Pencemaran = menang run

**File:** `combat_stage.gd`, `combats/combat_scene_transitions.gd`
- Jika `setup.node_type == BOSS`: setelah gelombang ke-3 selesai, `RunManager.end_run()`, lalu tampilkan
  `scenes/windows/game_won_window.tscn` (tanpa reward kartu). Tombolnya kembali ke main menu.
- `CombatSceneTransitions.go_to_victory()` sebagai jalur keluarnya.

**Commit:**
```bash
git add scenes/game_scene/stage/combat_stage.gd combats/combat_scene_transitions.gd scenes/windows
git commit -m "feat(run): winning sumber pencemaran ends the run as a victory"
```

---

## Task 8: Konten contoh

**File:** `levels/combat/stages/*.tres`, `levels/run/default_run_config.tres`
- `pencemaran_1.tres` (1 gelombang, arus baris 2), `pencemaran_2.tres` (2 gelombang, arus baris 1 & 3, 1 batu),
  `pencemaran_3.tres` (3 gelombang, arus baris 0, 2, 4)
- `pencemaran_besar_1.tres` (2 gelombang, arus baris 1, 2, 3, 2 batu)
- `sumber_pencemaran.tres` (3 gelombang, 5 arus)
- `default_run_config.tres`: isi `combat_stages`, `item_reward_pool` (Lunta, Palureka, Bola Lumpur, Hujan Damak),
  `unit_reward_pool` (semua jukung)

**Commit:**
```bash
git add levels/combat/stages levels/run/default_run_config.tres
git commit -m "content(combat): add sample pencemaran, pencemaran besar and sumber pencemaran stages"
```

---

## Cek akhir (main dari New Game)

- Peta: node pertama Pencemaran (ikon kantong sampah + 1–3 garis ~), beberapa Pencemaran Besar (ada
  segitiga), node terakhir Sumber Pencemaran.
- Pencemaran: gelombang sesuai garis ~. Menang memberi +rongsokan dan tawaran 1 kartu barang (bisa dilewati).
- Pencemaran Besar: modifier terlihat di HUD dan efeknya terasa (HP +2 / lebih cepat / arus tambahan /
  grid 3 baris). Menang memberi +rongsokan dan tawaran 1 jukung yang belum dimiliki (bisa dilewati).
- Sumber Pencemaran: 3 gelombang. Menang menampilkan layar menang dan run selesai.
- Keluar lalu Continue di tengah run: peta, stage, dan modifier sama seperti sebelumnya.
