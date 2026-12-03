# Fase 7 — Kontrol dan UI

**Tujuan:**
- **Ketuk → ketuk:** kartu bisa dimainkan dengan mengetuk kartu lalu mengetuk tile/sampah/jukung, selain drag.
- **Tombol jeda** yang berfungsi di layar pertarungan.
- **Tombol kecepatan:** 1x/2x di build rilis (4x/16x hanya di build debug). Saat persiapan, tombol yang sama
  menjadi **Lihat Sampah**: menampilkan sampah gelombang berikutnya.
- **Padding layar aman** 16,4,8,4 (kiri, atas, kanan, bawah, piksel gameplay). Kiri dan kanan bertukar jika
  lubang kamera ada di kanan.
- **Orientasi** Sensor Landscape.

**Branch:** `feature/fase-7-controls-ui`

> **Catatan implementasi (sudah diterapkan di repo).** Beberapa langkah disesuaikan dengan scene yang ada:
> - 7.1: handler kartu dilepas = `_on_card_play_requested`; ketukan kedua memanggil `_play_selected_card`.
> - 7.2: `PauseButton` diletakkan di baris status (`HBoxContainer`), di kiri `SpeedButton`, bukan di-anchor
>   ke kanan atas. `PauseMenuController` ditambahkan langsung di `combat_stage.tscn`.
> - 7.3: nomor gelombang berikutnya = `_wave_spawner.current_wave + 1`.
> - 7.4: tidak ada script `SafeAreaMargins` baru; `scenes/utilities/safe_area_margin_container.gd` (yang
>   sudah dipakai HUD) diubah untuk memakai autoload `SafeArea`. `_screen_to_world` dikurangi
>   `world_node.position`, `_world_to_screen` ditambah `world_node.position`.

**Butuh:** Fase 3 (`WaveSpawner.upcoming_wave()`), Fase 4 (`CardPlayController`).

> **Catatan nama.** Panduan ini memakai nama yang sudah ada di `combat_stage.gd` dari fase sebelumnya
> (`_card_play`, `_phase_controller`, `_speed`, `_unhandled_input`, `_screen_to_world`, `_apply_phase`).
> Dua nama mungkin berbeda di file kamu:
> - **handler kartu dilepas**: fungsi yang memanggil `_card_play.handle_play(...)`. Di panduan ini disebut
>   `_on_card_played(card, global_position, card_ui)`.
> - **spawner gelombang**: di panduan ini `_wave_spawner`.
>
> Jika namanya lain, pakai nama yang ada di file kamu.

---

## Langkah 7.1 — Mainkan kartu dengan ketuk → ketuk

Cara kerjanya: drag yang hampir tidak bergerak (< 12 px layar) dianggap **ketukan**. Kartu itu dipilih
(disorot) dan kembali ke tangan. Ketukan berikutnya di sungai memainkan kartu terpilih ke posisi itu lewat
handler yang sama dengan drag, jadi semua aturan (fase, Energi, Slot, target) tetap sama.

### a. File baru `combats/card_tap_selection.gd`

```gdscript
class_name CardTapSelection
extends RefCounted
## Tap-to-select for hand cards: a drag that barely moves selects the card instead of playing it.
## The next tap on the river plays the selected card there.

signal selection_changed(card : CardResource)

## Screen pixels; below this a drag counts as a tap.
const TAP_DISTANCE : float = 12.0
const HIGHLIGHT := Color(1.0, 1.0, 0.55)

var _drag_start : Vector2
var _card : CardResource
var _card_ui : CardUI

func drag_started(global_position : Vector2) -> void:
	_drag_start = global_position

func is_tap(global_position : Vector2) -> bool:
	return _drag_start.distance_to(global_position) < TAP_DISTANCE

## Tapping the selected card again clears the selection.
func toggle(card : CardResource, card_ui : CardUI) -> void:
	if _card_ui == card_ui:
		clear()
		return
	clear()
	_card = card
	_card_ui = card_ui
	if is_instance_valid(_card_ui):
		_card_ui.modulate = HIGHLIGHT
	selection_changed.emit(_card)

func clear() -> void:
	if is_instance_valid(_card_ui):
		_card_ui.modulate = Color.WHITE
	var had_card := _card != null
	_card = null
	_card_ui = null
	if had_card:
		selection_changed.emit(null)

func has_selection() -> bool:
	return _card != null and is_instance_valid(_card_ui)

func card() -> CardResource:
	return _card

func card_ui() -> CardUI:
	return _card_ui
```

### b. `scenes/game_scene/stage/combat_stage.gd`

1. Field baru:

```gdscript
var _tap : CardTapSelection
```

2. Di akhir `_build_controllers()`:

```gdscript
	_tap = CardTapSelection.new()
```

3. Di `_on_card_drag_started(card, global_position)`, baris pertama:

```gdscript
	_tap.drag_started(global_position)
```

4. Di **handler kartu dilepas** (`_on_card_played`), di awal fungsi:

```gdscript
	if _tap.is_tap(global_position):
		hand_ui.cancel_play(card_ui)
		_range_preview.hide_range()
		_tap.toggle(card, card_ui)
		return
	_tap.clear()
```

   (`hand_ui.cancel_play` mengembalikan kartu ke tangan, sama seperti saat kartu dilepas di luar sungai.
   Jika preview kartu memakai node lain, sembunyikan juga di sini.)

5. Di `_unhandled_input`, cabang **press** (mouse dan sentuhan), **setelah** blok `_card_play.has_pending()`
   dari Fase 4 dan **sebelum** `_selection.handle_press(...)`:

```gdscript
			if _tap.has_selection():
				var selected_card := _tap.card()
				var selected_ui := _tap.card_ui()
				_tap.clear()
				_on_card_played(selected_card, event.global_position, selected_ui)
				return
```

   Untuk `InputEventScreenTouch`, pakai `event.position`. Posisi yang dikirim sama jenisnya dengan yang
   dikirim tangan saat drag (posisi layar global), jadi handler mengonversinya dengan cara yang sama.

6. Di `_apply_phase`, di **setiap** cabang fase (persiapan dan pertarungan), tambahkan:

```gdscript
	_tap.clear()
```

   Kartu yang dipilih saat persiapan tidak ikut terbawa ke gelombang.

**Cek (F6):**
- Persiapan: ketuk kartu jukung → kartu kekuningan. Ketuk tile kosong → jukung muncul, Slot berkurang.
- Ketuk kartu yang sama dua kali → sorotan hilang.
- Gelombang: ketuk Lunta → ketuk sampah → sampah berhenti. Ketuk Lunta → ketuk tempat kosong → kartu kembali,
  Energi tetap.
- Drag biasa tetap berfungsi seperti sebelumnya.

**Commit**
```bash
git add "combats/card_tap_selection.gd*" scenes/game_scene/stage/combat_stage.gd
git commit -m "feat(input): play cards by tapping the card then the target" -m "Fase 7.1"
```

---

## Langkah 7.2 — Tombol jeda

`combat_stage.tscn` dibuka langsung oleh transisi, bukan lewat `game_ui.tscn`, jadi tidak ada
`PauseMenuController` dan tombol Esc/jeda tidak melakukan apa-apa.

### a. Tambahkan PauseMenuController ke scene pertarungan

1. Buka `scenes/game_scene/game_ui.tscn`, pilih node **PauseMenuController**, `Ctrl+C`.
2. Buka `combat_stage.tscn`, pilih root, `Ctrl+V`. Nilai export (scene menu jeda) ikut tersalin.
3. Simpan. Jika `game_ui.tscn` tidak dipakai lagi oleh scene lain, biarkan saja (jangan dihapus di fase ini).

### b. Tombol

1. Tambahkan `Button` bernama `PauseButton` di `HUD/SafeAreaMarginContainer`, centang **Access as Unique
   Name**. Anchors Preset **Top Right**; `Offset Left` -136, `Offset Top` 16, `Offset Right` -88,
   `Offset Bottom` 56 (di kiri `SpeedButton`). `Text` = `II`, Font Size 12.
2. Status row (`HUD/SafeAreaMarginContainer/MarginContainer`): `Margin Right` = **144**.

### c. `combat_stage.gd`

```gdscript
@onready var pause_button : Button = %PauseButton
```

Di akhir `_build_controllers()`:

```gdscript
	pause_button.pressed.connect(_on_pause_pressed)
```

Fungsi baru:

```gdscript
## The template's PauseMenuController opens its menu on ui_cancel; the button sends the same action.
func _on_pause_pressed() -> void:
	var event := InputEventAction.new()
	event.action = "ui_cancel"
	event.pressed = true
	Input.parse_input_event(event)
```

**Cek (F6):** tombol `II` dan Esc membuka menu jeda; sampah berhenti; Resume melanjutkan; Main Menu kembali
ke menu utama dengan kecepatan 1x.

**Commit**
```bash
git add scenes/game_scene/stage
git commit -m "feat(hud): pause button and pause menu in combat" -m "Fase 7.2"
```

---

## Langkah 7.3 — Kecepatan dan Lihat Sampah

### a. `combats/game_speed_controller.gd` (ganti seluruh isi)

```gdscript
class_name GameSpeedController
extends RefCounted
## Cycles combat speed by scaling Engine.time_scale. Release builds: 1x/2x. Debug builds add 4x/16x.

signal speed_changed(multiplier : float)

const RELEASE_SPEEDS : Array[float] = [1.0, 2.0]
const DEBUG_SPEEDS : Array[float] = [1.0, 2.0, 4.0, 16.0]

var _speeds : Array[float] = DEBUG_SPEEDS if OS.is_debug_build() else RELEASE_SPEEDS
var _index : int = 0

func current() -> float:
	return _speeds[_index]

func cycle() -> void:
	_index = (_index + 1) % _speeds.size()
	_apply()

func reset() -> void:
	_index = 0
	_apply()

func _apply() -> void:
	Engine.time_scale = _speeds[_index]
	speed_changed.emit(_speeds[_index])
```

### b. File baru `ui/trash_preview_panel.gd`

```gdscript
class_name TrashPreviewPanel
extends PanelContainer
## "Lihat Sampah": the kinds of trash in the coming wave with HP, speed and trait.

const TRAIT_TEXT := {
	"EnergyDropTrait": "kadang memberi Energi",
	"ExplodeTrait": "meledak",
	"NetTrait": "menjerat jukung",
	"EnrageTrait": "mengamuk saat HP setengah",
	"WaterHyacinthTrait": "perisai eceng gondok",
}

var _list : VBoxContainer

func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	add_child(margin)
	_list = VBoxContainer.new()
	margin.add_child(_list)
	gui_input.connect(_on_gui_input)

func show_wave(wave_number : int, trash_kinds : Array) -> void:
	for child in _list.get_children():
		child.queue_free()
	_add_line("Gelombang %d" % wave_number, 14)
	if trash_kinds.is_empty():
		_add_line("Tidak ada sampah.", 12)
	for def in trash_kinds:
		_add_line("%s — HP %d, kecepatan %.1f%s" % [def.display_name, def.max_health, def.speed_mult, _traits(def)], 12)
	_add_line("(ketuk untuk menutup)", 10)
	visible = true

func _traits(def : TrashDefinition) -> String:
	var parts : PackedStringArray = []
	for t in def.traits:
		if t and TRAIT_TEXT.has(t.get_script().get_global_name()):
			parts.append(TRAIT_TEXT[t.get_script().get_global_name()])
	return "" if parts.is_empty() else ", " + ", ".join(parts)

func _add_line(text : String, size : int) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	_list.add_child(label)

func _on_gui_input(event : InputEvent) -> void:
	if (event is InputEventMouseButton or event is InputEventScreenTouch) and event.pressed:
		visible = false
		accept_event()
```

### c. Scene `combat_stage.tscn`

Tambahkan `PanelContainer` bernama `TrashPreviewPanel` di `HUD/SafeAreaMarginContainer`, script
`ui/trash_preview_panel.gd`, centang **Access as Unique Name**. Anchors Preset **Center**; `Custom Minimum
Size` 640×320.

### d. `combat_stage.gd`

```gdscript
@onready var trash_preview_panel : TrashPreviewPanel = %TrashPreviewPanel
```

Di `_build_controllers()`, **ganti** baris `speed_button.pressed.connect(_speed.cycle)` dengan:

```gdscript
	speed_button.pressed.connect(_on_speed_button_pressed)
```

Fungsi baru dan ubahan:

```gdscript
## Preparation: shows the coming wave. Combat: cycles the speed.
func _on_speed_button_pressed() -> void:
	if _phase_controller.is_preparation():
		var wave := _wave_spawner.upcoming_wave()
		trash_preview_panel.show_wave(_wave_spawner.current_wave_index() + 1, wave.trash_kinds() if wave else [])
	else:
		_speed.cycle()

func _update_speed_button() -> void:
	speed_button.text = "Lihat Sampah" if _phase_controller.is_preparation() else "%dx" % int(_speed.current())

func _on_speed_changed(_multiplier : float) -> void:
	_update_speed_button()
```

> `current_wave_index()`: pakai fungsi/field indeks gelombang yang sudah ada di `WaveSpawner` dari Fase 3
> (yang dipakai label "Gelombang %d / %d" di Fase 6.3). Jika namanya lain, sesuaikan baris ini.

Di `_apply_phase`:
- cabang `PREPARATION`: tambahkan `_speed.reset()` lalu `_update_speed_button()`. Gelombang selalu mulai
  di 1x.
- cabang pertarungan: tambahkan `trash_preview_panel.visible = false` lalu `_update_speed_button()`.

Tombol butuh ruang lebih untuk teks "Lihat Sampah": ubah `SpeedButton` `Offset Left` dari -80 ke **-176**,
geser `PauseButton` ke `Offset Left` -232 / `Offset Right` -184, dan status row `Margin Right` = **240**.

**Cek:**
- F6 (debug): persiapan → tombol "Lihat Sampah" → panel daftar sampah gelombang berikutnya; ketuk panel →
  tertutup. Mulai gelombang → tombol jadi `1x`, siklus 1x→2x→4x→16x.
- Ekspor/Run dengan build rilis (atau sementara ganti `OS.is_debug_build()` dengan `false`) → hanya 1x↔2x.

**Commit**
```bash
git add combats/game_speed_controller.gd "ui/trash_preview_panel.gd*" scenes/game_scene/stage
git commit -m "feat(hud): 1x/2x speed and wave trash preview during preparation" -m "Fase 7.3"
```

---

## Langkah 7.4 — Padding layar aman

Aturan: padding **kiri 16, atas 4, kanan 8, bawah 4** piksel gameplay (×5 = 80, 20, 40, 20 piksel layar
1600×720). Jika lubang kamera ada di **kanan**, kiri dan kanan bertukar (8 kiri, 16 kanan).

Masalah di grid saat ini: `ORIGIN_X` 100 + 9 kolom × 24 = **316**, melewati batas kanan 320 − 8 = 312.
Solusinya:
- `ORIGIN_X` = **96** → grid 96..312, rumah (kolom -1) 72..96. Pas dengan padding kanan 8.
- Saat lubang kamera di kanan, seluruh lapisan gameplay (`world_node`) digeser **8 px ke kiri** → grid
  88..304, rumah 64..88. Pas dengan padding kanan 16 dan padding kiri 8.
- Tangan (kiri) muat di sisa ruang: lebar maks 72 − 16 = 56 px gameplay = **280 px layar** di kedua kasus.

### a. Autoload `ui/safe_area.gd`

```gdscript
extends Node
## Screen padding rule (gameplay pixels): left 16, top 4, right 8, bottom 4.
## Left and right swap when the camera hole is on the right. Rechecked twice a second because
## Sensor Landscape can flip the screen at any time.

signal changed(mirrored : bool)

const SCALE : int = 5 ## 320x144 gameplay -> 1600x720 screen
const PAD_LEFT : int = 16
const PAD_TOP : int = 4
const PAD_RIGHT : int = 8
const PAD_BOTTOM : int = 4
## Set to true to test the mirrored layout on a PC.
const DEBUG_FORCE_MIRRORED : bool = false

var mirrored : bool = false

func _ready() -> void:
	var timer := Timer.new()
	timer.wait_time = 0.5
	timer.process_mode = Node.PROCESS_MODE_ALWAYS
	timer.ignore_time_scale = true
	timer.timeout.connect(_refresh)
	add_child(timer)
	timer.start()
	_refresh()

## Padding in gameplay pixels, already swapped when mirrored.
func left() -> int:
	return PAD_RIGHT if mirrored else PAD_LEFT

func right() -> int:
	return PAD_LEFT if mirrored else PAD_RIGHT

func top() -> int:
	return PAD_TOP

func bottom() -> int:
	return PAD_BOTTOM

func _refresh() -> void:
	var now := DEBUG_FORCE_MIRRORED or _camera_hole_on_right()
	if now != mirrored:
		mirrored = now
		changed.emit(mirrored)

func _camera_hole_on_right() -> bool:
	var screen_width := DisplayServer.window_get_size().x
	for cutout in DisplayServer.get_display_cutouts():
		if cutout.get_center().x > screen_width * 0.5:
			return true
	return false
```

*Project → Project Settings → Globals → Autoload*: path `res://ui/safe_area.gd`, nama **SafeArea**.

### b. Script margin `ui/safe_area_margins.gd`

```gdscript
class_name SafeAreaMargins
extends MarginContainer
## Applies the SafeArea padding (in screen pixels) to this container and follows flips.

func _ready() -> void:
	SafeArea.changed.connect(func(_mirrored : bool) -> void: _apply())
	_apply()

func _apply() -> void:
	add_theme_constant_override("margin_left", SafeArea.left() * SafeArea.SCALE)
	add_theme_constant_override("margin_top", SafeArea.top() * SafeArea.SCALE)
	add_theme_constant_override("margin_right", SafeArea.right() * SafeArea.SCALE)
	add_theme_constant_override("margin_bottom", SafeArea.bottom() * SafeArea.SCALE)
```

Pasang script ini ke `HUD/SafeAreaMarginContainer` di `combat_stage.tscn` (ganti nilai margin manual yang
ada). Pasang juga ke container terluar di `map_view`, `event_stage`, `shop_stage`, `workshop_stage` dan
`reward_phase` jika scene itu memakai `MarginContainer` sebagai pembungkus. Jika belum, bungkus isinya
dengan `MarginContainer` (Anchors Preset **Full Rect**) lalu pasang script ini.

### c. Grid dan lapisan gameplay

1. `combats/river_grid.gd`: ubah `ORIGIN_X` dari `100.0` menjadi **`96.0`**.
2. `combat_stage.gd`, di akhir `_build_controllers()`:

```gdscript
	SafeArea.changed.connect(_on_safe_area_changed)
	_on_safe_area_changed(SafeArea.mirrored)
```

   Fungsi baru:

```gdscript
## Camera hole on the right: move the whole river 8 px left so it clears the 16 px right padding.
func _on_safe_area_changed(mirrored : bool) -> void:
	world_node.position.x = -float(SafeArea.PAD_LEFT - SafeArea.PAD_RIGHT) if mirrored else 0.0
```

3. **Konversi input.** Buka `_screen_to_world`. Jika fungsinya sudah memakai transform node
   (`world_node.get_global_mouse_position()`, `to_local`, atau `get_global_transform_with_canvas()`),
   geseran otomatis ikut terhitung. Jika fungsinya hanya membagi posisi layar dengan skala (misalnya
   `screen_position / 5.0`), kurangi geseran di akhir:

```gdscript
	return screen_position / 5.0 - world_node.position
```

   (sesuaikan dengan isi fungsi yang ada; intinya hasil akhirnya dikurangi `world_node.position`).

4. Tangan: di `combat_stage.tscn`, pastikan panel tangan (HandUI) berada di dalam
   `HUD/SafeAreaMarginContainer` dan lebarnya maks **280 px**, supaya tidak menutupi rumah lanting di
   kedua tata letak.

**Cek:**
- F6 normal: grid tidak melewati tepi kanan (ada jarak 40 px layar); tangan mulai 80 px dari kiri.
- Set `DEBUG_FORCE_MIRRORED = true` → F6: HUD margin kiri 40 px, kanan 80 px; sungai bergeser ke kiri;
  mengetuk/drag ke sebuah tile tetap mengenai tile yang benar (tes satu jukung dan satu Lunta).
  Kembalikan ke `false`.
- Di HP dengan lubang kamera: putar HP 180° → dalam ±0,5 dtk tata letak ikut bertukar.

**Commit**
```bash
git add ui project.godot combats/river_grid.gd scenes levels
git commit -m "feat(ui): safe area padding that mirrors with the camera hole" -m "Fase 7.4"
```

---

## Langkah 7.5 — Orientasi

*Project Settings → Display → Window → Handheld → Orientation* = **Sensor Landscape**
(di `project.godot`: `window/handheld/orientation=4`). Tidak perlu mengubah preset ekspor Android.

**Cek:** ekspor ke HP; game hanya landscape dan ikut berputar 180° saat HP dibalik.

**Commit**
```bash
git add project.godot
git commit -m "chore(ui): sensor landscape orientation" -m "Fase 7.5"
```

---

## Selesai Fase 7

`git log --oneline --grep "Fase 7"` menampilkan 5 commit. Semua kontrol bisa dipakai dengan satu jari:
ketuk → ketuk, tombol jeda, kecepatan/Lihat Sampah, dan HUD tidak tertutup lubang kamera.
