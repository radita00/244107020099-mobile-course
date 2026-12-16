# Temuan Performa — Baseline

Sumber data: export DevTools Performance
`screenshots/dart_devtools_2026-12-06_01_29_43.823.json`
(DevTools 2.60.0, Flutter 3.47.7, `flutter run --profile`, Android / realme 8,
refresh rate 60 Hz). Angka diambil dari array `performance.flutterFrames`
(236 frame) — bukan perkiraan.

## Ringkasan baseline

Batas satu frame pada 60 Hz = **16,67 ms**.

| Metrik | Rata-rata | Median | p90 | p99 | Maks |
|---|---|---|---|---|---|
| Frame time (elapsed) | 6,98 ms | 6,34 ms | 9,12 ms | 11,29 ms | 17,00 ms |
| Build (UI thread) | 1,09 ms | 0,96 ms | 1,60 ms | 3,62 ms | 11,18 ms |
| Raster (GPU thread) | 4,63 ms | 4,34 ms | 5,76 ms | 8,40 ms | 9,90 ms |

Frame: **234 lolos (99%)**, 2 kuning (16,67–33,3 ms), 0 merah (> 33,3 ms).

Frame terberat: #1508 (17,0 ms; build 1,6 + raster 9,0) dan #1505 (16,8 ms;
build **11,2 ms** — build spike, bukan raster).

Kesimpulan awal: aplikasi **sudah 60 fps untuk 4 pengumuman**. Jank yang
tersisa berasal dari lonjakan build (UI thread), bukan GPU. Karena itu
optimasi diarahkan ke jumlah pekerjaan build/rebuild dan skalabilitas daftar,
bukan ke raster.

## Temuan

| # | Temuan | Bukti | Dampak | Perbaikan |
|---|---|---|---|---|
| 1 | Daftar dibangun eager: `ListView(children:)` berisi `Column` semua item | `presentation/pages/home_page.dart:128`, `widgets/announcement_list.dart:31` | Semua `ListTile` dibangun sekaligus; O(n) saat data bertambah | `CustomScrollView` + `SliverList.builder` |
| 2 | `ListTile` inline, tanpa `RepaintBoundary` | `widgets/announcement_list.dart:34` | Repaint satu baris memicu repaint seluruh daftar | Widget `AnnouncementTile` + `RepaintBoundary` per baris |
| 3 | `SearchField` mem-`watch` query penuh | `widgets/search_field.dart:17` | Seluruh `TextField` rebuild tiap ketikan (kandidat frame #1505) | `select((q) => q.isEmpty)` |
| 4 | `AnnouncementList` mem-`watch` query penuh | `widgets/announcement_list.dart:19` | Daftar ikut rebuild tiap ketikan meski hasil filter sama | Query hanya dibaca oleh empty state |
| 5 | Thumbnail chat decode gambar resolusi penuh | `chat/presentation/pages/chat_page.dart:255` | Bitmap besar di memori untuk kotak 160 px | `cacheWidth: 480` |

Catatan: `lib/pages/*` dan `lib/providers/auth_provider.dart` adalah kode
legacy yang tidak lagi dipakai router (dead code). Tidak dihapus di minggu ini
agar diff tetap fokus pada performa; tree shaking release sudah membuangnya.

## Verifikasi

- `flutter analyze lib test` → No issues found!
- `flutter test` → 53 test lulus, termasuk `test/performance_test.dart`:
  - 200 pengumuman → hanya < 50 baris terbangun, baris ke-200 muncul setelah scroll
  - tiap baris punya `RepaintBoundary`
  - `select` hanya memberi notifikasi saat query berubah kosong/isi (5 ketikan → 1 notifikasi)
