# Rencana Pengujian — Campus Notify

Skenario yang diuji, jenis pengujian, dan file yang membuktikannya.
Semua data memakai repository palsu (fake) di test unit/widget dan data
lokal bawaan `AnnouncementRepositoryImpl` di test integrasi.

## Skenario

| # | Skenario | Jenis | Kasus | File |
|---|---|---|---|---|
| 1 | Login email + password valid → pindah ke beranda | Widget | Sukses | `test/login_page_test.dart` |
| 2 | Email tanpa `@` ditolak sebelum memanggil repository | Widget + Unit | Input tidak valid | `test/login_page_test.dart`, `test/auth_usecase_test.dart` |
| 3 | Password kurang dari 6 karakter ditolak | Widget + Unit | Kasus tepi | `test/login_page_test.dart`, `test/auth_usecase_test.dart` |
| 4 | Repository mengembalikan `AuthFailure` → pesan error tampil | Widget | Kegagalan | `test/login_page_test.dart` |
| 5 | Daftar pengumuman gagal dimuat → pesan error, tanpa baris | Widget | Kegagalan | `test/announcement_error_state_test.dart` |
| 6 | Detail gagal → tombol **Coba Lagi** memuat ulang dan berhasil | Widget | Kegagalan + pemulihan | `test/announcement_error_state_test.dart` |
| 7 | Detail dengan id tidak ada → pesan data tidak ada | Widget | Kasus tepi | `test/announcement_error_state_test.dart` |
| 8 | Daftar kosong → "Belum ada pengumuman." | Widget | Kasus tepi | `test/announcement_error_state_test.dart`, `test/empty_state_widget_test.dart` |
| 9 | Pencarian tanpa hasil → "Tidak ada pengumuman yang cocok dengan …" | Widget + Unit | Kasus tepi | `test/empty_state_widget_test.dart`, `test/search_announcements_test.dart` |
| 10 | Filter pencarian lewat provider (query kosong, huruf besar, clear) | Unit | Sukses | `test/search_provider_test.dart` |
| 11 | Chat menolak NIK/telepon/email sebelum memanggil AI | Unit + Widget | Kasus tepi privasi | `test/chat_privacy_test.dart`, `test/chat_page_test.dart` |
| 12 | Kuota harian habis → AI tidak dipanggil, jawab dari data lokal | Unit | Kegagalan | `test/chat_controller_test.dart`, `test/ai_quota_test.dart` |
| 13 | Error 503 → pesan pendek + tombol Coba lagi | Unit | Kegagalan | `test/chat_controller_test.dart` |
| 14 | Daftar 200 item hanya membangun baris terlihat | Widget | Skalabilitas | `test/performance_test.dart` |
| 15 | Login → cari "ujian" → buka detail → kembali | Integrasi | Alur utama | `integration_test/app_test.dart` |
| 16 | Login valid menyimpan access + refresh token | Unit | Sukses | `test/auth_repository_impl_test.dart` |
| 17 | `getSavedSession` mengembalikan sesi / null sesuai isi store | Unit | Sukses + kasus tepi | `test/auth_repository_impl_test.dart` |
| 18 | Refresh token kosong → `AuthFailure`; refresh valid menyimpan token baru | Unit | Kegagalan + sukses | `test/auth_repository_impl_test.dart` |
| 19 | Logout membersihkan token di store | Unit | Sukses | `test/auth_repository_impl_test.dart` |

## Fake yang dipakai

| Fake | Menggantikan | Kenapa |
|---|---|---|
| `_FakeAuthRepository` | `AuthRepositoryImpl` + secure storage | Tanpa plugin platform; hasil login ditentukan test |
| `_FakeAnnouncementRepository` | `AnnouncementRepositoryImpl` (300 ms delay) | Bisa memaksa kegagalan daftar/detail dan menghitung panggilan |
| `FakeAuthRepository` (unit) | `AuthRepository` | Memisahkan aturan validasi use case dari data layer |
| `_FakeAi`, `_MemoryQuota` | Gemini API + secure storage | Streaming deterministik, tanpa jaringan |
| `_FakeTokenStore` | `TokenStore` + `FlutterSecureStorage` | Tanpa plugin platform; isi token bisa diatur dan dihitung |

## Yang belum tercakup

- Firebase Cloud Messaging (butuh layanan Google + perangkat terdaftar);
  `test/auth_push_test.dart` hanya menguji parsing route/payload.
- Panggilan nyata ke Gemini API (butuh API key + kuota; diuji lewat fake).
- Perilaku `SecureStorageQuotaStore` dan `FlutterSecureStorage` asli (plugin platform);
  `TokenStore` diuji lewat subclass `_FakeTokenStore`.
