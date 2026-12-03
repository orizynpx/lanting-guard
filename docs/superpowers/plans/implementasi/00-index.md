# Panduan Implementasi Lanting Guard — Indeks

Panduan ini menjalankan [Rencana Implementasi Data Lanting Guard](https://claude.ai/artifact/5QUkyTgxqiAAtMdWBkSzUh)
langkah demi langkah. Setiap fase punya file sendiri:

| Fase | File | Isi |
|---|---|---|
| 0 | `fase-0-keputusan-data.md` | Keputusan dan perbaikan di `Lanting_Guard_Data.xlsx`, nilai default yang dipakai panduan |
| 1 | `fase-1-fondasi.md` | Bug jukung kebal, scrap, mulai run di satu tempat, stat run, Energi sesuai GDD, bersih-bersih |
| 2 | `fase-2-resource-data.md` | Resource untuk semua sheet |
| 3 | `fase-3-sistem-pertarungan.md` | Arus per gelombang, batu berarah, sampah dari data, AoE/lob, trait, modifier |
| 4 | `fase-4-barang.md` | Barang bertarget dan 10 efeknya |
| 5 | `fase-5-overflow-modul.md` | Overflow Energi, Modifikasi Rumah |
| 6 | `fase-6-lokasi.md` | Peta, stage per node, hadiah, Peristiwa, Pasar, Dermaga, menang run |
| 7 | `fase-7-controls-ui.md` | Klik→klik, pause, fast forward, lihat sampah, padding |
| 8 | `fase-8-importer-konten.md` | Script xlsx → `.tres`, isi semua konten |

## Cara memakai

1. Kerjakan fase berurutan (Fase 7 boleh kapan saja setelah Fase 1).
2. Satu fase = satu branch dari branch kerja utama, misalnya `feature/fase-1-fondasi`.
3. Ikuti langkah berurutan. Setiap langkah diakhiri **Cek** (apa yang harus terlihat) dan **Commit**.
4. Commit hanya setelah Godot tidak menampilkan error di panel *Output* / *Debugger*.
5. Setelah fase selesai: merge ke branch kerja utama, lalu lanjut fase berikutnya.

Kode di panduan ini belum dijalankan di Godot. Kalau ada error, kirimkan pesan error-nya beserta
langkah yang sedang dikerjakan.

## Konvensi commit (Conventional Commits)

Format: `<type>(<scope>): <ringkasan>`. Ringkasan dalam bahasa Inggris, huruf kecil, kalimat
perintah, tanpa titik — sama dengan riwayat commit repo ini.

| Type | Dipakai untuk |
|---|---|
| `feat` | Fitur atau perilaku baru |
| `fix` | Memperbaiki bug atau perilaku yang salah |
| `refactor` | Mengubah struktur kode tanpa mengubah perilaku |
| `chore` | Bersih-bersih, file pendukung, konfigurasi |
| `test` | Menambah atau mengubah test |
| `docs` | Dokumentasi |

| Scope | Area |
|---|---|
| `run` | RunManager, alur run, stat run |
| `combat` | Pertarungan, sistem ECS di arena |
| `energy`, `economy` | Energi, Rongsokan, slot |
| `data` | Resource data (definisi) |
| `trash`, `jukung`, `items` | Sampah, jukung, Barang |
| `map`, `reward`, `event`, `shop`, `port`, `module` | Lokasi dan meta |
| `hud`, `input`, `ui` | Antarmuka dan kontrol |
| `tools`, `content` | Importer dan isi data (`feat(content): ...`) |

Tambahkan nomor langkah di body commit supaya mudah ditelusuri, contoh:

```bash
git commit -m "fix(combat): heal boats only after a cleared wave" -m "Fase 1.1"
```

Untuk melihat semua commit satu fase: `git log --oneline --grep "Fase 1"`.
