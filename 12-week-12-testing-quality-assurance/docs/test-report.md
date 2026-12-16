# Laporan Pengujian — Campus Notify (Week 12)

Tanggal: 16 Desember 2026
Lingkungan: Flutter 3.47.7 (stable) · Dart 3.13.5 · Windows 11 · HP realme 8 (arm64, Android)

## 1. Hasil `flutter analyze`

Perintah: `flutter analyze lib test integration_test`

```
Analyzing 3 items...
No issues found! (ran in 30.1s)
```

## 2. Hasil `flutter test`

Perintah: `flutter test --coverage`

```
00:25 +70: All tests passed!
COVERAGE lines 479/768 = 62.4%
```

70 test lulus dari 18 file test (sebelum week 12: 53 test). Test baru week 12:

| File | Jumlah | Isi |
|---|---|---|
| `test/login_page_test.dart` | 5 | tampilan awal, email tanpa `@`, password < 6, login valid → beranda, `AuthFailure` → pesan error |
| `test/announcement_error_state_test.dart` | 4 | daftar gagal, daftar kosong, detail gagal → Coba Lagi → berhasil, id tidak ada |
| `test/auth_repository_impl_test.dart` | 8 | login simpan token, validasi email/password, `getSavedSession` (ada/kosong), refresh (kosong/valid), logout |
| `integration_test/app_test.dart` | 1 | alur utama: login → cari "ujian" → buka detail → kembali |

## 3. Cakupan baris (coverage)

Total: **479 / 768 baris (62.4%)**.

Bagian dengan cakupan terendah:

| File | Baris tercakup | Catatan |
|---|---|---|
| `lib/features/chat/data/gemini_ai_service.dart` | 0 / 96 | butuh `Dio` palsu + streaming SSE; belum diuji |
| `lib/features/chat/presentation/pages/chat_page.dart` | 83 / 177 | alur UI chat lengkap (pilih gambar, streaming, error) |
| `lib/features/chat/data/offline_ai_service.dart` | 0 / 16 | jawaban fallback offline |
| `lib/features/auth/presentation/providers/auth_providers.dart` | 15 / 23 | provider turunan sesi |
| `lib/features/announcements/data/repositories/announcement_repository_impl.dart` | 12 / 19 | delay 300 ms + baca data lokal |

## 4. Integration test

Perintah:

```
cd 12-week-12-testing-quality-assurance/campus_notify
flutter test integration_test/app_test.dart -d S8WOZT4TYHBIPBHM
```

Hasil di HP realme 8 (arm64):

```
Running Gradle task 'assembleDebug'...                             74.0s
√ Built build\app\outputs\flutter-apk\app-debug.apk
Installing build\app\outputs\flutter-apk\app-debug.apk...           7.8s
00:00 +0: login -> cari pengumuman -> buka detail -> kembali
00:08 +1: All tests passed!
```

Skenario di `integration_test/app_test.dart`: aplikasi asli (`app.main()`) → kalau belum di
beranda, login `mhs@campus.ac.id` / `password123` (data dummy lokal) → ketik `ujian` di kolom
cari → tekan baris `Pengumuman ujian` → pastikan judul tampil.

Catatan: percobaan pertama gagal saat instalasi karena HP terputus dari adb
(`adb.exe: device 'S8WOZT4TYHBIPBHM' not found`) setelah build 462,5 detik. Setelah HP
tersambung lagi, build incremental 74 detik dan test lulus. Log
`Failed to update FCM token at POST /devices (DioException)` muncul di console saat test
(kirim token FCM tanpa jaringan) tetapi tidak menggagalkan test.

## 5. Temuan yang belum terselesaikan

1. **Riverpod 3 auto-retry**: provider `FutureProvider` yang gagal di-retry otomatis dengan
   backoff. Di aplikasi nyata state error detail bisa langsung pulih sendiri setelah retry
   sukses; untuk mengamati state error di test harus `ProviderScope(retry: (_, _) => null)`.
   Perilaku ini belum didokumentasikan di kode aplikasi (hanya di test).
2. **`gemini_ai_service.dart` 0% tercakup** — tidak ada test untuk panggilan HTTP Gemini,
   parsing SSE, atau fallback model; hanya diuji lewat fake (`_FakeAi`) di `chat_controller_test.dart`.
3. **`offline_ai_service.dart` 0%** dan sebagian besar `chat_page.dart` belum diuji.
4. **FCM & secure storage asli** tidak diuji (butuh layanan Google / plugin platform);
   `TokenStore` diuji lewat subclass `_FakeTokenStore`.
5. **Coverage 62.4%** — belum ada ambang minimum (threshold) di CI.

## 6. Refleksi

**Bug apa yang paling mungkin terlewat?**
Bug yang bergantung pada layanan luar dan state asinkron: parsing respons Gemini, perilaku
auto-retry Riverpod, dan alur FCM saat aplikasi di background. Test yang ada memakai fake,
jadi kesalahan kontrak (nama field JSON, kode status) tidak akan ketahuan.

**Bagian mana yang perlu fake?**
Semua yang menyentuh platform/jaringan: `FlutterSecureStorage` (`_FakeTokenStore`,
`_MemoryQuota`), HTTP Gemini (`_FakeAi`), repository dengan delay (`_FakeAnnouncementRepository`),
dan `AuthRepository` untuk menguji validasi use case tanpa data layer.

**Beda nilai widget test dan integration test?**
Widget test cepat, terisolasi, dan bisa memaksa state gagal (mis. daftar gagal, detail gagal,
tombol Coba Lagi) — tapi semua dependensi diganti fake. Integration test menjalankan aplikasi
asli di perangkat: routing, plugin, dan alur login → cari → detail benar-benar terjadi, tetapi
lambat (build APK 462 detik) dan rapuh terhadap lingkungan (HP terputus = gagal).
