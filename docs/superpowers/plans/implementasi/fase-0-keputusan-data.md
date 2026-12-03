# Fase 0 — Keputusan dan perbaikan data

**Tujuan:** sheet `Lanting_Guard_Data.xlsx` siap dibaca importer (Fase 8), dan setiap keputusan yang
belum ada punya nilai default supaya Fase 1–7 bisa dikerjakan tanpa menunggu.

Fase ini tidak mengubah kode. Yang dikerjakan: menyimpan sheet di repo, merapikan isinya, dan mencatat
keputusan tim. Semua nilai default di bawah dipakai oleh panduan fase berikutnya; kalau tim memutuskan
lain, cukup ubah datanya.

---

## Langkah 0.1 — Simpan sheet di repo

1. Buat folder `data/` di root proyek.
2. Salin `Lanting_Guard_Data.xlsx` ke `data/Lanting_Guard_Data.xlsx`.
3. Buat file `data/.gdignore` (kosong) supaya Godot tidak mencoba mengimpor isi folder ini.

**Cek:** Godot tidak menampilkan error import untuk file xlsx.

**Commit**
```bash
git add data/Lanting_Guard_Data.xlsx data/.gdignore
git commit -m "chore(data): add game data sheet" -m "Fase 0.1"
```

---

## Langkah 0.2 — Samakan nama dan format di sheet

Importer mencocokkan sampah dan kartu berdasarkan **nama persis**. Perbaiki di sheet:

| Sheet | Ubah | Menjadi |
|---|---|---|
| Pertarungan | `Baterai Aki` | `Aki Mobil` |
| Pertarungan | `LimnoGuard` | `LimnoGuard Rusak` |
| Pertarungan | `Jaring Ikan Bebas` (Hard B, Wave 2) | `Jaring Ikan Bekas` |
| Pertarungan | `Tong minyak` (huruf kecil) | `Tong Minyak` |
| Pertarungan | Easy A Wave 1: `Botol Plastik, Kayu Hanyut, Kaleng Soda` | `Row 2:Botol Plastik, Kayu Hanyut, Kaleng Soda` (setiap daftar sampah selalu diawali `Row N:`) |
| Jukung | Attack Zone | Pakai `.` untuk sel kosong di depan baris, contoh `.XX` / `.JX` / `.XX`. Spasi di awal sel Excel mudah hilang saat diedit. |

Format yang dipakai importer:
- **Baris dan kolom mulai dari 1** (seperti di sheet). Importer menguranginya 1.
- **Arus:** `Row 2, Row 4`
- **Batu:** `Row 2 Col 4 (Down), Row 4 Col 5 (Up)`
- **Daftar sampah:** satu baris teks per arus, `Row 2:Botol Plastik, Ban Mobil, Botol Kaca`

**Commit**
```bash
git add data/Lanting_Guard_Data.xlsx
git commit -m "chore(data): align trash names and formats in the data sheet" -m "Fase 0.2"
```

---

## Langkah 0.3 — Tambahkan kolom terstruktur

Kolom *Effect Description* berupa kalimat bebas, jadi importer tidak bisa membacanya. Tambahkan kolom
berikut (kolom deskripsi tetap ada untuk teks di game):

**Sheet Jukung**

| Kolom baru | Isi |
|---|---|
| `Projectile` | `straight` atau `lob` (Getek Katapel = `lob`) |
| `Starter` | `yes` / kosong (pindahan dari kolom Purchase Price) |

**Sheet Barang**

| Kolom baru | Isi |
|---|---|
| `Effect Key` | `mud_tile`, `stun`, `push`, `heal`, `mark`, `shield`, `move_jukung`, `pull`, `summon_raft`, `jamu` |
| `Value` | Angka utama efek (lihat tabel di bawah) |
| `Duration` | Detik efek berlaku (kosong jika instant) |
| `Tile Duration` | Khusus `mud_tile`: berapa lama tile bertahan |
| `Starter Count` | Jumlah salinan di starter deck (Lunta = 2) |

| Barang | Effect Key | Value | Duration | Tile Duration |
|---|---|---|---|---|
| Bola Lumpur | `mud_tile` | -0.6 (speed mult) | 5 | 8 |
| Lunta | `stun` | — | 4 | — |
| Ububan | `push` | 2 (tile) | — | — |
| Palu | `heal` | 2 (HP) | — | — |
| Senter | `mark` | 3 (Energi) | 8 | — |
| Dapra | `shield` | 2 (HP) | 6 | — |
| Dayung | `move_jukung` | 1 (tile) | — | — |
| Kait Tarik Tambang | `pull` | 1 (tile) | — | — |
| Rakit Bambu | `summon_raft` | 7 (HP) | — | — |
| Jamu/Obat Kuat | `jamu` | 2 (Energi) | 10 | — |

**Sheet Sampah**: kolom `Trait Key` = `energy_drop` (Kardus), `explode` (Aki Mobil), `net` (Jaring Ikan
Bekas), `enrage` (LimnoGuard Rusak), `water_hyacinth` (Eceng Gondok), kosong untuk lainnya.

**Sheet Mod. Rumah**: kolom `Effect Key` = `max_hp`, `max_slots`, `max_energy`, `wave_energy`,
`skip_reward_scrap`, `thermal_paste`, dan kolom `Value` (5, 2, 4, 2, 1, 5, 1).

**Sheet Pertarungan**: kolom `Category` (`Pencemaran` / `Pencemaran Besar` / `Sumber Pencemaran`),
`Tier` (`Easy` / `Medium` / `Hard` / `Boss`), dan `Spawn Interval` (detik).

**Sheet baru `Peristiwa Opsi`**: satu baris per opsi.

| Event | Option | Label | Effects | Post Text |
|---|---|---|---|---|
| Sekawanan Ikan | 1 | Selamatkan Ikan | `hp:-5; replace_item:Lunta` | Kawanan ikan selamat, … |
| Sekawanan Ikan | 2 | Tangkap Sampah | `hp:-10; scrap:15` | Sampahnya kamu kumpulkan … |

Efek yang dikenali: `hp:<n>`, `scrap:<n>`, `replace_item:<nama Barang>`, `remove_blueprint`,
`swap_random_item`, `random_module`, `nothing`.

**Commit**
```bash
git add data/Lanting_Guard_Data.xlsx
git commit -m "chore(data): add structured effect columns to the data sheet" -m "Fase 0.3"
```

---

## Langkah 0.4 — Catat keputusan tim

Isi kolom **Keputusan** bersama tim. Sampai diputuskan, panduan memakai **Default**.

| # | Pertanyaan | Default di panduan | Keputusan |
|---|---|---|---|
| 1 | Jeda spawn antar sampah dalam satu arus | 2 detik (= 1 tile pada speed 1,0) | |
| 2 | Stage Pencemaran Besar | Stage Medium dan Hard dipakai juga sebagai Pencemaran Besar (+1 modifier acak) | |
| 3 | Tier menurut posisi peta | Lantai 1–2 Easy, 3–4 Medium, 5–6 Hard, lantai 7 Boss | |
| 4 | Dermaga Overclocking | Ikuti sheet: +2 Slot Jukung untuk pertarungan berikutnya | |
| 5 | Trait Tong Minyak | Ikuti sheet: tidak ada trait | |
| 6 | Eceng Gondok "Invincible/3" | Sendirian: tidak bisa diserang. Menyatu dengan sampah: perisai 3 HP | |
| 7 | HP awal Rumah Lanting | 100 (GDD lama) | |
| 8 | Starter deck | Sudur Sumpit, Patai Parang, Bola Lumpur, Lunta ×2, Ububan | |
| 9 | Harga Pasar | Jukung 60, Barang 25 (Palu 25), Modul 50 Rongsokan | |
| 10 | Daftar sampah Boss | Wajib diisi sebelum Fase 8 | |
| 11 | Peristiwa yang belum lengkap (Eceng Gondok Tebal, Beli Gerabah) | Tidak dimasukkan sampai lengkap | |
| 12 | "Perabotan random" (Anak-Anak Pengumpul Rongsokan) | = Modifikasi Rumah acak yang belum dimiliki | |

Simpan tabel ini sebagai `data/keputusan.md`.

**Commit**
```bash
git add data/keputusan.md
git commit -m "docs(data): record design decisions for the data sheet" -m "Fase 0.4"
```
