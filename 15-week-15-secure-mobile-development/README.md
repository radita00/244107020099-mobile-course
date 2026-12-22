# Minggu 15 — Secure Mobile Development

Hardening keamanan salinan **Campus Notify 1.2.0+3** dari minggu 14. Fokus: penyimpanan lokal, manajemen secrets, redaksi log, konfigurasi build/jaringan, dan bukti verifikasi yang benar-benar dijalankan.

## Isi folder

- `campus_notify/` — salinan project minggu 14 + perubahan hardening.
- `docs/threat-model.md` — aset, ancaman, kontrol, tingkat risiko awal.
- `docs/security-review.md` — temuan, bukti, dampak, mitigasi, status.
- `docs/risk-register.md` — risiko sisa dan keputusan menerima risiko.
- `docs/ai-review.md` — AI Prompt Challenge, AI Verification Checklist, Refactoring Challenge.
- `docs/mini-project.md` — Mini Project / Industry Challenge.
- `docs/evidence/` — output nyata `flutter analyze`, `flutter test`, cek secure storage via adb, build release + `aapt2`.
- `screenshots/` — bukti build debug di perangkat; token FCM disamarkan.

## Tujuan

1. Mengidentifikasi aset dan ancaman utama aplikasi mobile kampus.
2. Menerapkan hardening nyata pada kode/konfigurasi, bukan hanya rekomendasi.
3. Membuktikan perbaikan dengan test, pemeriksaan statis, dan bukti dinamis dari perangkat.
4. Mencatat risiko sisa dan keputusan menerima risiko secara eksplisit.

## Ruang lingkup

**Termasuk:** aplikasi Android Flutter `com.example.campus_notify` versi `1.2.0+3`; `flutter_secure_storage`; penyimpanan token/API key; logging; pesan error auth; `AndroidManifest.xml`; `network_security_config.xml`; `.gitignore`; artefak APK release; dependensi di `pubspec.yaml`.

**Tidak termasuk:** backend nyata dan otorisasi server (auth aplikasi masih simulasi lokal), certificate pinning ke API pihak ketiga, iOS, pengujian instrumentasi dinamis (Frida/MobSF), dan distribusi produksi.

## Ringkasan hasil

| Area | Sebelum | Sesudah | Bukti |
| --- | --- | --- | --- |
| Penyimpanan token & API key | Sudah `flutter_secure_storage`, tetapi `TokenStore.clear()` memakai `deleteAll()` | Hapus per-key `access_token` dan `refresh_token`; API key Gemini & kuota AI tidak ikut terhapus | `test/token_store_test.dart`, `docs/evidence/secure-storage-check.txt` |
| Redaksi log | 11 panggilan `debugPrint`/`developer.log` tersebar; pesan error/body HTTP bisa memuat data sensitif | `lib/core/secure_log.dart`: `redactSensitive()` + `safeLog()` hanya `kDebugMode`; semua call site pindah ke `safeLog` | `test/secure_log_test.dart`; grep akhir hanya `secure_log.dart:32` |
| Pesan error auth | Failure message menyertakan `$e` (detail exception) | Pesan tetap tanpa detail exception | `test/auth_repository_impl_test.dart` (`error penyimpanan tidak membocorkan detail exception`) |
| Backup & cleartext | Manifest belum menolak backup/cleartext; belum ada network security config | `allowBackup="false"`, `usesCleartextTraffic="false"`, `network_security_config.xml` trust system CA saja | `test/android_security_config_test.dart`; `aapt2 dump xmltree` APK release |
| Secrets repo | `.gitignore` belum mencakup `key.properties`, `*.jks`, `*.keystore`, `.env`, `google-services.json` | Ditambahkan; `google-services.json` di-ignore; tidak ada file secrets lokal yang ditemukan | `.gitignore` baris 51–56; pemindaian file |
| Dead legacy code | `lib/data/api_client.dart` dan `lib/data/auth_repository.dart` tidak dipakai, berisi mock token & Dio client lama | Dihapus; analyzer & test tetap bersih | `flutter analyze`, `flutter test` |
| Artefak rilis | Belum ada bukti obfuscation | Build release dengan `--obfuscate --split-debug-info=build/symbols` | `docs/evidence/release-build.txt` |

Total: **10 temuan** (6 diperbaiki, 1 terverifikasi sudah aman, 3 diterima/ditunda sebagai risiko sisa) — detail di `docs/security-review.md`.

## Verifikasi yang dijalankan

Lingkungan: Windows, Flutter 3.47.7 / Dart 3.13.5, perangkat **realme 8 (RMX3085), Android 13 (API 33)**, debug build `com.example.campus_notify` `1.2.0`.

```bash
cd 15-week-15-secure-mobile-development/campus_notify
flutter pub get
dart format lib test
flutter analyze --fatal-infos
flutter test
flutter build apk --debug
# install ke perangkat, login manual, lalu cek secure storage via adb
adb shell run-as com.example.campus_notify ls shared_prefs
flutter build apk --release --obfuscate --split-debug-info=build/symbols --target-platform android-arm64
aapt2 dump xmltree build/app/outputs/flutter-apk/app-release.apk --file AndroidManifest.xml
```

Hasil nyata:

- `flutter analyze --fatal-infos` → `No issues found!` (`exit=0`) — `docs/evidence/analyze.txt`.
- `flutter test` → `+74: All tests passed!` (`exit=0`) — `docs/evidence/test-results.txt`.
- Debug APK terpasang dan dijalankan di realme 8; halaman login/home tampil — `screenshots/login-debug.png`, `screenshots/home-debug.png`.
- `shared_prefs/` tidak berisi `FlutterSharedPreferences.xml`; token ada di `FlutterSecureStorage.xml` sebagai ciphertext; konfigurasi `AES_GCM_NoPadding` + `RSA_ECB_OAEPwithSHA_256andMGF1Padding` — `docs/evidence/secure-storage-check.txt`.
- Release APK `18.1 MB`; manifest release: `allowBackup=false`, `usesCleartextTraffic=false`, `networkSecurityConfig=@0x7f100001`; symbols `app.android-arm64.symbols` 2.9 MB — `docs/evidence/release-build.txt`.
- Release APK di-install dan dijalankan di perangkat: package flags tanpa `DEBUGGABLE`, `MainActivity` resumed, UI utama tampil — `docs/evidence/release-smoke.txt`.
- Build release dari kondisi bersih sempat mengeluarkan warning DWARF library tidak ter-strip; build incremental terakhir sukses tanpa warning; dicatat sebagai risiko sisa `R-07` (`docs/evidence/release-build-note.md`).

## Bukti dan screenshot

- `screenshots/app-debug.png` — halaman awal sebelum login; tidak ada data pribadi.
- `screenshots/login-debug.png` — form login kosong.
- `screenshots/home-debug.png` — home setelah login; baris token FCM disamarkan dengan kotak hitam.
- `docs/evidence/secure-storage-check.txt` — output `adb` asli; nilai ciphertext diganti placeholder agar token tidak ikut tersimpan di repo.
- `docs/evidence/analyze.txt`, `docs/evidence/test-results.txt`, `docs/evidence/release-build.txt`, `docs/evidence/release-build-note.md`, `docs/evidence/release-smoke.txt`.

## Keterbatasan dan risiko sisa (ringkas)

- Auth masih simulasi lokal (`mock-access-for-...`); tidak ada backend nyata untuk menguji otorisasi server, rotasi/revocation token, atau respons 401/403. Diterima hanya untuk demo — `R-03`.
- Certificate pinning tidak diterapkan: tidak ada backend tetap milik sendiri; pinning ke endpoint Gemini berisiko tinggi memutus layanan saat sertifikat berubah. Diterima sementara — `R-02`.
- `android/app/google-services.json` di-ignore lewat `.gitignore` dan tidak ikut commit; file lokal tetap ada dan berisi Firebase client API key (bukan server secret) — pembatasan API key di Google Cloud Console tetap perlu — `R-04`.
- Release masih ditandatangani debug keystore (`android/app/build.gradle.kts:39`) — `R-05`.
- 50 dependensi punya versi lebih baru; belum ada audit supply chain otomatis di CI — `R-06`.
- Warning DWARF pada release build — `R-07`.
- Tidak dijalankan MobSF/Frida; bukti dinamis terbatas pada `adb run-as`, `aapt2`, dan screenshot perangkat.

## Refleksi

- **Risiko paling berdampak:** token sesi dan API key Gemini yang tersimpan di perangkat. Jika bocor, penyerang bisa memakai sesi atau menghabiskan kuota API. Karena itu fokus utama adalah memastikan tidak ada token sesi/API key di `SharedPreferences` aplikasi, backup dimatikan, dan logout hanya menghapus token tanpa menghapus data lain.
- **Kontrol yang gagal/belum ada dan prioritas:** kontrol yang benar-benar gagal adalah `TokenStore.clear()` yang terlalu luas (`deleteAll`), log yang belum teredaksi, pesan error yang membawa `$e`, serta konfigurasi backup/cleartext yang masih default. Prioritas: (1) storage & backup, (2) redaksi log, (3) konfigurasi jaringan/manifest, (4) higiene repo, (5) artefak rilis.
- **Hasil AI yang ditolak setelah verifikasi:** rekomendasi menambah `AndroidOptions(encryptedSharedPreferences: true)` tidak berlaku untuk `flutter_secure_storage 11.2.0` (opsi itu tidak ada di API versi ini; default-nya sudah `AES_GCM_NoPadding` + RSA OAEP, terbukti dari konfigurasi perangkat). Rekomendasi “pindahkan token dari SharedPreferences” juga tidak berlaku karena baseline sudah memakai secure storage. Detail di `docs/ai-review.md`.
- **Risiko sisa yang diterima:** certificate pinning ditunda sampai ada backend sendiri; release masih debug signing untuk coursework; `google-services.json` di-ignore tetapi tetap perlu pembatasan API key Firebase; warning DWARF dicatat; auth simulasi tidak boleh dipakai produksi. Justifikasi lengkap ada di `docs/risk-register.md`.
