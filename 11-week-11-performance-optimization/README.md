# Minggu 11 — Optimasi Performa

Optimasi project `campus_notify` hasil Minggu 7–10 (Clean Architecture +
Riverpod + fitur AI). Fokus: mengurangi pekerjaan build/rebuild yang tidak
perlu, membuat daftar malas (lazy), dan mengecilkan decode gambar.

## Ringkasan optimasi

| # | Teknik | File | Efek |
|---|---|---|---|
| 1 | `ListView` → `CustomScrollView` + `SliverList.builder` | `lib/features/announcements/presentation/pages/home_page.dart`, `.../widgets/announcement_list.dart` | Baris dibangun sesuai viewport, bukan seluruh data |
| 2 | Ekstrak widget + `RepaintBoundary` | `lib/features/announcements/presentation/widgets/announcement_tile.dart` | Repaint satu baris tidak memicu repaint daftar |
| 3 | Riverpod `select` | `lib/features/announcements/presentation/widgets/search_field.dart` | `TextField` tidak rebuild tiap ketikan |
| 4 | Query dibaca empty state saja | `lib/features/announcements/presentation/widgets/announcement_list.dart` | Daftar tidak rebuild tiap ketikan |
| 5 | `cacheWidth` pada `Image.file` | `lib/features/chat/presentation/pages/chat_page.dart` | Decode gambar kecil untuk thumbnail 160 px |

Detail temuan, angka before/after, dan refleksi:
[`docs/performance-report.md`](docs/performance-report.md),
[`docs/performance-findings.md`](docs/performance-findings.md).

## Hasil pengukuran (realme 8, `--profile`, 60 Hz)

| Metrik | Before | After |
|---|---|---|
| Frame time rata-rata | 6,99 ms | 6,26 ms (−10,4%) |
| Median | 6,33 ms | 5,54 ms (−12,3%) |
| p90 | 9,12 ms | 7,33 ms (−19,6%) |
| Build rata-rata | 1,09 ms | 0,75 ms (−31,2%) |
| Beban kerja aplikasi p90 (build+raster) | 7,50 ms | 5,70 ms (−24,0%) |

## Bukti analyze & test

```
flutter analyze lib test   → No issues found! (118.7s)
flutter test               → 53 test lulus
```

Test performa: `test/performance_test.dart`

- 200 pengumuman → hanya < 50 baris terbangun; baris ke-200 muncul setelah scroll
- tiap baris dibungkus `RepaintBoundary`
- 5 ketikan → `select` hanya memberi 1 notifikasi

## Screenshot

| File | Isi |
|---|---|
| `screenshots/before-profile.png` | Frame chart baseline, frame #1498–1514, 60 FPS average |
| `screenshots/after-profile.png` | Frame chart setelah optimasi, frame #202–216; frame analysis #212: Build 5,5 ms, Layout 3,3 ms, Raster 4,6 ms, tanpa jank |
| `screenshots/memory-after-navigasi.png` | Tab Memory setelah 5× buka detail → kembali: Dart heap 12,0 MB, total memory datar ~230–245 MB |

Export JSON DevTools (`before-profile.json`, `after-profile.json`) disimpan
lokal untuk reproduksi tetapi **tidak di-commit** (masing-masing ~8 MB, lihat
`screenshots/.gitignore`).

## Cara menjalankan

```bash
cd 11-week-11-performance-optimization/campus_notify
flutter pub get
flutter run --profile          # profiling harus mode profile, bukan debug
```

Lalu di DevTools: tab **Performance** → **Record** → scroll daftar, buka
detail, kembali, tekan **Segarkan** → **Stop**. Tombol **Export** menghasilkan
JSON seperti di folder `screenshots/`.

## Struktur

```
11-week-11-performance-optimization/
├── campus_notify/        # project Flutter (salinan Minggu 10 + optimasi)
├── docs/
│   ├── performance-findings.md
│   └── performance-report.md
├── screenshots/
│   ├── before-profile.png
│   ├── after-profile.png
│   └── .gitignore        # *.json
└── README.md
```
