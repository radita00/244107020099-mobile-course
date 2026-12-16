# Minggu 12 — Pengujian dan Jaminan Kualitas

Project `campus_notify` hasil Minggu 11 ditambah unit test, widget test, dan
satu integration test untuk alur utama.

## Ringkasan

| Jenis | File | Jumlah test |
|---|---|---|
| Widget | `test/login_page_test.dart` | 5 |
| Widget | `test/announcement_error_state_test.dart` | 4 |
| Unit | `test/auth_repository_impl_test.dart` | 8 |
| Integrasi | `integration_test/app_test.dart` | 1 |

Ditambah 53 test Minggu 11 yang tetap lulus → total **70 test** di 18 file.

Skenario lengkap, fake, dan yang belum tercakup: [`docs/test-plan.md`](docs/test-plan.md).
Hasil perintah, coverage, kendala, dan refleksi: [`docs/test-report.md`](docs/test-report.md).

## Skenario utama yang diuji

1. **Login sukses** — email + password valid → pindah ke beranda.
2. **Input tidak valid** — email tanpa `@` dan password < 6 karakter ditolak sebelum repository dipanggil.
3. **Kegagalan** — repository mengembalikan `AuthFailure` → pesan error tampil; daftar pengumuman gagal → pesan error; detail gagal → tombol **Coba Lagi** memuat ulang dan berhasil; detail id tidak ada → pesan data tidak ada.
4. **Alur utama (integrasi)** — login → cari "ujian" → buka detail → kembali.

## Hasil `flutter analyze` dan `flutter test`

```
flutter analyze lib test integration_test  → No issues found! (30.1s)
flutter test --coverage                    → 70 test lulus, coverage 62.4% (479/768 baris)
```

## Integration test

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

Aplikasi membaca data lokal bawaan repository, jadi tidak butuh jaringan atau API
key. Log `Failed to update FCM token at POST /devices (DioException)` muncul di
console (kirim token FCM tanpa jaringan) tetapi tidak menggagalkan test.

## Temuan yang belum terselesaikan

- Riverpod 3 otomatis me-retry provider yang gagal (backoff); di test error state
  perlu `ProviderScope(retry: (_, _) => null)` agar error terlihat.
- `lib/features/chat/data/gemini_ai_service.dart` 0% tercakup (tidak ada test HTTP/SSE Gemini).
- `offline_ai_service.dart` 0% dan sebagian besar `chat_page.dart` belum diuji.
- FCM dan `FlutterSecureStorage` asli tidak diuji (plugin platform).
- Coverage 62,4%, belum ada ambang minimum di CI.

## Refleksi

**Bug apa yang paling mungkin terlewat?**
Yang bergantung pada layanan luar dan state asinkron: parsing respons Gemini,
auto-retry Riverpod, dan alur FCM saat aplikasi di background. Test memakai fake,
jadi kesalahan kontrak (nama field JSON, kode status) tidak ketahuan.

**Bagian mana yang perlu fake?**
Semua yang menyentuh platform/jaringan: `FlutterSecureStorage` (`_FakeTokenStore`,
`_MemoryQuota`), HTTP Gemini (`_FakeAi`), repository ber-delay (`_FakeAnnouncementRepository`),
dan `AuthRepository` untuk menguji validasi use case tanpa data layer.

**Beda nilai widget test dan integration test?**
Widget test cepat, terisolasi, bisa memaksa state gagal, tapi semua dependensi diganti fake.
Integration test menjalankan aplikasi asli di perangkat (routing, plugin, login → cari → detail
sungguhan), tapi lambat (build APK 462 detik) dan rapuh terhadap lingkungan.

## Cara menjalankan

```bash
cd 12-week-12-testing-quality-assurance/campus_notify
flutter pub get
flutter analyze lib test integration_test
flutter test --coverage
flutter test integration_test/app_test.dart -d <device-id>
```

## Struktur

```
12-week-12-testing-quality-assurance/
├── campus_notify/
│   ├── integration_test/app_test.dart
│   ├── test/
│   │   ├── login_page_test.dart
│   │   ├── announcement_error_state_test.dart
│   │   ├── auth_repository_impl_test.dart
│   │   └── ... (test Minggu 11)
│   └── coverage/lcov.info   (dihasilkan `flutter test --coverage`, tidak di-commit)
├── docs/
│   ├── test-plan.md
│   └── test-report.md
└── README.md
```
