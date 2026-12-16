# Laporan Optimasi Performa — Campus Notify

Target: project hasil Minggu 7–10 (`campus_notify`), dijalankan di perangkat
fisik Android (realme 8, arm64) dengan `flutter run --profile`.
Data mentah: export DevTools Performance (`screenshots/before-profile.json`,
`screenshots/after-profile.json`), diolah dari array `performance.flutterFrames`.

## 1. Baseline metrics

Trace baseline: 236 frame, 60 Hz (budget 16,67 ms/frame), Flutter 3.47.7,
DevTools 2.60.0.

| Metrik | Nilai |
|---|---|
| Frame time rata-rata | 6,98 ms |
| Median | 6,34 ms |
| p90 / p99 | 9,12 ms / 11,29 ms |
| Maks | 17,00 ms |
| Build rata-rata / maks | 1,09 ms / 11,18 ms |
| Raster rata-rata / maks | 4,63 ms / 9,90 ms |
| Frame ≤ 16,67 ms | 234 (99,2%) |
| Frame kuning / merah | 2 / 0 |

Frame terberat baseline: #1505 (16,8 ms, build 11,2 ms) — lonjakan **build**,
bukan raster. Artinya beban ada di UI thread (rebuild), bukan GPU.

## 2. Temuan profiling

Detail lengkap + bukti baris kode: [`performance-findings.md`](performance-findings.md).

Ringkas:

1. Daftar eager: `ListView(children: [... Column(semua item)])` — semua baris dibangun sekaligus.
2. `ListTile` inline tanpa `RepaintBoundary` — repaint satu baris = repaint daftar.
3. `SearchField` mem-`watch` query penuh — `TextField` rebuild tiap ketikan.
4. `AnnouncementList` mem-`watch` query penuh — daftar ikut rebuild tiap ketikan.
5. `Image.file` tanpa `cacheWidth` — thumbnail 160 px men-decode gambar resolusi penuh.

## 3. Optimasi yang diterapkan

| # | Optimasi | File | Alasan |
|---|---|---|---|
| 1 | `ListView` → `CustomScrollView` + `SliverList.builder` | `home_page.dart`, `widgets/announcement_list.dart` | Hanya baris terlihat yang dibangun; O(viewport) bukan O(n). Diuji dengan 200 item: < 50 baris terbangun |
| 2 | Ekstrak `AnnouncementTile` + `RepaintBoundary` per baris | `widgets/announcement_tile.dart` (baru) | Isolasi repaint; widget kecil lebih murah di-rebuild |
| 3 | `ref.watch(searchQueryProvider.select((q) => q.isEmpty))` | `widgets/search_field.dart` | `TextField` hanya rebuild saat tombol hapus muncul/hilang, bukan tiap huruf |
| 4 | Query hanya dibaca empty state | `widgets/announcement_list.dart` | Daftar tidak ikut rebuild tiap ketikan; hasil filter tetap reaktif |
| 5 | `cacheWidth: 480` pada `Image.file` | `chat/presentation/pages/chat_page.dart` | Decode gambar kecil untuk thumbnail 160 px → hemat memori & raster |

Yang **tidak** diubah dan alasannya:

- Debounce pencarian: daftar hanya 4 item, filter O(n) ≈ mikrodetik — menambah timer hanya menambah kompleksitas.
- Pagination: data lokal, tidak ada endpoint berhalaman.
- `CachedNetworkImage`: aplikasi tidak memuat gambar jaringan.
- Kode legacy `lib/pages/*` dan `lib/providers/auth_provider.dart`: tidak dipakai router; dihapus di luar cakupan minggu ini agar diff tetap fokus.

## 4. Verifikasi (before → after)

Skenario sama: buka daftar → scroll cepat bolak-balik → buka detail → kembali →
Segarkan. Statistik di bawah membuang 3 frame pertama (warm-up) supaya adil.

| Metrik | Before | After | Perubahan |
|---|---|---|---|
| Frame time rata-rata | 6,99 ms | 6,26 ms | **−10,4%** |
| Median | 6,33 ms | 5,54 ms | **−12,3%** |
| p90 | 9,12 ms | 7,33 ms | **−19,6%** |
| Build rata-rata (seluruh trace) | 1,09 ms | 0,75 ms | **−31,2%** |
| Raster rata-rata (seluruh trace) | 4,63 ms | 4,02 ms | **−13,2%** |
| Beban kerja aplikasi (build+raster) rata-rata | 5,73 ms | 4,69 ms | **−18,1%** |
| Beban kerja aplikasi p90 | 7,50 ms | 5,70 ms | **−24,0%** |

Catatan jujur soal jank:

- Baseline: 2 frame kuning, 0 merah (0,8%).
- After: 4 frame (1,8%) — tetapi trace "after" dimulai dari **cold start**
  (frame #28, 24,7 ms, raster 23,0 ms), dan dua frame terberat adalah
  **vsync gap**, bukan kerja aplikasi:
  - #109: 26,3 ms, build 0,3 ms, raster 3,9 ms, vsync 21,7 ms
  - #213: 85,9 ms, build 1,3 ms, raster 2,1 ms, vsync 82,3 ms
  Satu-satunya frame jank karena kerja aplikasi: #191 (17,7 ms, build 4,6 ms).
- Jadi jumlah frame jank mentah tidak sebanding (jendela trace berbeda),
  sementara distribusi frame time dan beban kerja turun konsisten.

Bukti visual:

- `screenshots/before-profile.png` — frame #1498–1514, 60 FPS average
- `screenshots/after-profile.png` — frame #202–216, frame analysis #212: Build 5,5 ms, Layout 3,3 ms, Raster 4,6 ms, "no jank detected"

Bukti otomatis (`test/performance_test.dart`):

- 200 pengumuman → < 50 `AnnouncementTile` terbangun; baris ke-200 muncul setelah scroll.
- Tiap baris punya `RepaintBoundary`.
- 5 ketikan berturut-turut → `select` hanya memberi 1 notifikasi.

## 5. Memory profiling

Tab **Memory** DevTools, perangkat yang sama, setelah 5× buka detail →
kembali (`screenshots/memory-after-navigasi.png`):

| Metrik | Nilai |
|---|---|
| Dart heap setelah GC | 12,0 MB |
| Total memory (garis oranye) | stabil ~230–245 MB |
| Puncak saat navigasi (penanda biru) | ~300–340 MB, turun lagi setelah GC |

Grafik total memory mendatar dari 08:57:07 sampai 08:57:54 (rentang yang
mencakup 5× navigasi) → tidak ada objek yang menumpuk. Kelas teratas di
snapshot didominasi objek Riverpod dengan jumlah tetap
(`ProviderProviderSubscription` 14, `$ProviderElement` 8, `AsyncData` 14).

Keterbatasan: hanya satu snapshot yang diambil (setelah 5× navigasi), jadi
tidak ada diff dua snapshot; kesimpulan "tidak ada leak" bersandar pada grafik
yang datar. Log console juga menampilkan 3×
`Failed to update FCM token at POST /devices (DioException)` — kegagalan
jaringan ke backend, tidak terkait memori.

## 6. Refleksi

**Optimasi mana yang paling berdampak?**
`SliverList.builder` + ekstraksi baris. Efeknya bukan hanya frame time, tapi
skalabilitas: biaya build sekarang mengikuti jumlah baris yang terlihat, bukan
jumlah data. Diuji dengan 200 item — daftar tetap ringan.

**Bagaimana memastikan bukan placebo?**
Tiga lapis: (1) angka frame dari export DevTools yang diolah langsung
(`flutterFrames`), bukan perkiraan; (2) test otomatis yang mengukur jumlah
widget terbangun dan jumlah notifikasi provider; (3) membandingkan median/p90,
bukan hanya rata-rata, supaya satu frame ekstrem tidak menutupi distribusi.

**Trade-off?**
`CustomScrollView` + sliver lebih verbose daripada `ListView(children:)`, dan
`AnnouncementList` sekarang mengembalikan sliver sehingga terikat pada
`CustomScrollView` (tidak bisa ditaruh di `Column`). `select` menambah satu
lapis abstraksi yang harus dipahami pembaca berikutnya.

**Kapan optimasi premature harus dihindari?**
Saat data masih 4 item dan baseline sudah 60 fps, mengganti arsitektur daftar
atau menambah pagination/debounce hanya menambah kode tanpa bukti manfaat.
Yang tetap layak dikerjakan: pola yang murah dan mencegah masalah saat data
tumbuh (builder, `const`, `RepaintBoundary`, `cacheWidth`).
