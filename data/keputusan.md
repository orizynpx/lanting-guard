# Keputusan data Lanting Guard

Nilai **Default** dipakai oleh kode dan importer sampai tim memutuskan lain. Isi kolom **Keputusan**
bersama tim; jika berbeda dari default, ubah data/kode yang disebut di kolom **Dipakai di**.

| # | Pertanyaan | Default | Dipakai di | Keputusan |
|---|---|---|---|---|
| 1 | Jeda spawn antar sampah dalam satu arus | 2 detik (= 1 tile pada speed 1,0) | sheet Pertarungan, kolom `Spawn Interval` | |
| 2 | Stage Pencemaran Besar | Stage Medium dan Hard dipakai juga sebagai Pencemaran Besar (+1 modifier acak) | sheet Pertarungan, kolom `Category` | |
| 3 | Tier menurut posisi peta | Lantai 1–2 Easy, 3–4 Medium, 5–6 Hard, lantai 7 Boss | `StageAssigner.tier_for_floor` | |
| 4 | Dermaga Overclocking | +2 Slot Jukung untuk pertarungan berikutnya | `workshop_stage.gd` | |
| 5 | Trait Tong Minyak | Tidak ada trait | sheet Sampah | |
| 6 | Eceng Gondok "Invincible/3" | Sendirian: tidak bisa diserang. Menyatu dengan sampah: perisai 3 HP | `WaterHyacinthTrait` | |
| 7 | HP awal Rumah Lanting | 100 | `default_run_config.tres` | |
| 8 | Starter deck | Sudur Sumpit, Patai Parang, Bola Lumpur, Lunta ×2, Ububan | sheet Jukung `Starter`, sheet Barang `Starter Count` | |
| 9 | Harga Pasar | Jukung 60, Barang 25 (Palu 20 dari sheet), Modul 50 Rongsokan | `tools/xlsx_to_json.py` | |
| 10 | Daftar sampah Boss | Wajib diisi; sampai diisi stage Boss dilewati importer | sheet Pertarungan | |
| 11 | Peristiwa belum lengkap (Eceng Gondok Tebal, Desa Bayan / Beli Gerabah) | Tidak dimasukkan sampai lengkap | sheet Peristiwa | |
| 12 | "Perabotan random" (Anak-Anak Pengumpul Rongsokan) | Modifikasi Rumah acak yang belum dimiliki | `RandomModuleEventEffect` | |
| 13 | HP Peristiwa | Peristiwa tidak bisa membuat HP rumah di bawah 1 | `HpEventEffect` | |
| 14 | Overflow | Progres kembali 0 tiap akhir gelombang; memakai Energi saat Overflow membatalkannya untuk sisa pertarungan | `EnergyEconomy` | |
| 15 | Kecepatan | Build rilis 1x/2x; 4x/16x hanya build debug | `GameSpeedController` | |

| 16 | Ledakan Aki Mobil | 2 damage ke jukung dalam radius 1 tile | `ExplodeTrait` | |
| 17 | Lebih Banyak Arus | +1 arus di setiap gelombang; isi sampahnya menyalin arus lain di gelombang itu | `CombatModifierOps` | |
