# AI Review — Prompt, Verifikasi, dan Refactoring Challenge

Bagian ini mendokumentasikan penggunaan AI sebagai **reviewer awal**, bukan sumber kebenaran. Setiap temuan AI diverifikasi terhadap kode, versi paket, dan bukti nyata sebelum dipakai.

## 1. AI Prompt Challenge

### Prompt yang digunakan

```text
Peran: reviewer keamanan aplikasi mobile.
Konteks: aplikasi Flutter, autentikasi JWT, Dio, penyimpanan lokal.
Tugas: petakan potongan kode berikut ke OWASP Mobile Top 10 (2024).
Untuk setiap temuan, berikan: kategori, alasan, dampak, bukti yang perlu diperiksa,
dan langkah verifikasi. Tandai ketidakpastian. Jangan mengarang API atau perilaku paket.

Kode (sudah disamarkan):
- TokenStore.clear() memanggil secure storage deleteAll().
- Log memakai debugPrint/developer.log dengan error.message dan detail HTTP.
- Failure auth memakai string '$e' dari catch.
- AndroidManifest belum memiliki allowBackup/usesCleartextTraffic/networkSecurityConfig.
- .gitignore belum memiliki key.properties, *.jks, *.keystore, .env.
- AuthRepositoryImpl membuat token mock-access-for-<email>; tidak ada backend.
- Release build belum memakai obfuscate/split-debug-info.
```

### Hasil review awal AI (hipotesis) dan verifikasi

| ID AI | Kategori OWASP Mobile Top 10 (2024) | Temuan awal AI | Dampak menurut AI | Bukti yang diperiksa | Status setelah verifikasi |
| --- | --- | --- | --- | --- | --- |
| AI-01 | M9 Insecure Data Storage / M1 Improper Credential Usage | Token dan API key mungkin tersimpan di `SharedPreferences` | Session/API key theft | `lib/data/token_store.dart`, `gemini_ai_service.dart`, `adb run-as ls shared_prefs` | **False positive**: baseline sudah `flutter_secure_storage`; tidak ada `FlutterSharedPreferences.xml` |
| AI-02 | M9 Insecure Data Storage | `deleteAll()` saat logout menghapus seluruh secure storage | API key Gemini/kuota hilang | Baseline `token_store.dart`; `gemini_ai_service.dart:25`; `ai_quota.dart:38` | **Terkonfirmasi** → SEC-002, diperbaiki |
| AI-03 | M6 Inadequate Privacy Controls / M9 | Log debug bisa memuat token/email/body error | Kebocoran data di logcat | Baseline grep 11 call site; `gemini_ai_service.dart:139,151`; `push_service.dart` | **Terkonfirmasi** → SEC-003, diperbaiki |
| AI-04 | M6 / M9 | Failure message membawa detail exception | Informasi internal bocor ke UI/log | Baseline `auth_repository_impl.dart:46,72,98,111` | **Terkonfirmasi** → SEC-004, diperbaiki |
| AI-05 | M5 Insecure Communication / M8 Security Misconfiguration | Backup dan cleartext belum ditutup; tidak ada network security config | Backup data, HTTP cleartext | Baseline `AndroidManifest.xml`; file `res/xml` belum ada | **Terkonfirmasi** → SEC-005, diperbaiki |
| AI-06 | M1 / M2 / M8 | Secrets bisa masuk repo | Keystore/env bocor | Baseline `.gitignore`; `find` file secrets; `google-services.json` | **Terkonfirmasi sebagian** → SEC-006; `google-services.json` dikoreksi sebagai client key, sekarang di-ignore (R-04) |
| AI-07 | M5 | Tidak ada certificate pinning | MITM | `gemini_ai_service.dart` memakai `Dio()` default; tidak ada backend sendiri | **Terkonfirmasi** → SEC-008, diterima sementara (R-02) |
| AI-08 | M3 Insecure Authentication/Authorization / M4 Input Validation | Auth hanya di klien; tidak ada validasi server | Authorization bypass jika dipakai produksi | `auth_repository_impl.dart:31-34`; tidak ada API backend | **Terkonfirmasi** → SEC-009, diterima hanya untuk demo (R-03) |
| AI-09 | M7 Insufficient Binary Protections | Release belum diobfuscate | Reverse engineering lebih mudah | Perintah build baseline; `pubspec.yaml`; build release | **Terkonfirmasi** → build release memakai `--obfuscate --split-debug-info`; warning DWARF dicatat R-07 |
| AI-10 | M2 Inadequate Supply Chain Security | Dependensi usang | Kerentanan rantai pasok | `flutter pub outdated` (50 paket punya versi lebih baru); warning plugin KGP | **Terkonfirmasi** → R-06, belum diperbaiki |
| AI-11 | M10 Insufficient Cryptography | Perlu opsi `AndroidOptions(encryptedSharedPreferences: true)` | Penyimpanan tidak terenkripsi | API `flutter_secure_storage 11.2.0` (`lib/options/android_options.dart`); konfigurasi perangkat `AES_GCM_NoPadding` + RSA OAEP | **Ditolak**: opsi tidak ada di v11.2.0; default sudah AES-GCM + RSA OAEP |
| AI-12 | M1 / M8 | `hintText: 'AIza…'` dan regex di `secure_log.dart` adalah hardcoded key | Key bocor | `lib/features/chat/presentation/pages/chat_page.dart:400`; `secure_log.dart` | **False positive**: itu placeholder UI dan pola regex, bukan key nyata |

## 2. AI Verification Checklist

| Pertanyaan | Jawaban dan bukti |
| --- | --- |
| Apakah temuan merujuk kode yang benar-benar ada pada versi saat ini? | Sebagian. AI-01 tidak berlaku: `TokenStore` memakai `FlutterSecureStorage`; dynamic check tidak menemukan `FlutterSharedPreferences.xml`. AI-02 sampai AI-10 dicek langsung di file dan baris yang disebut; AI-11/12 ditolak setelah cek API paket dan isi kode. |
| Apakah ada false positive akibat konteks yang tidak lengkap? | Ada. (1) `hintText: 'AIza…'` bukan key; (2) regex redaksi di `secure_log.dart` bukan key; (3) `google-services.json` adalah konfigurasi klien Firebase, bukan server secret; (4) AI mengira token di `SharedPreferences` padahal baseline sudah secure storage. |
| Apakah ada false negative yang tidak disebutkan AI? | Ada dan ditambahkan setelah review manual: dead legacy `api_client.dart`/`auth_repository.dart` (SEC-007), release masih debug signing (SEC-010), `google-services.json` akan ter-track (sekarang di-ignore, R-04), warning DWARF (R-07), dependensi usang (R-06). AI-02 (`deleteAll()`) sudah disebut AI dan tetap diverifikasi ulang. |
| Apakah rekomendasi masih berlaku untuk versi paket yang digunakan? | Tidak semua. Rekomendasi `AndroidOptions(encryptedSharedPreferences: true)` tidak berlaku untuk `flutter_secure_storage 11.2.0`; opsi itu tidak ada di `android_options.dart`, dan konfigurasi perangkat membuktikan `AES_GCM_NoPadding` + `RSA_ECB_OAEPwithSHA_256andMGF1Padding`. Rekomendasi pinning juga ditunda karena tidak ada backend sendiri. |
| Apakah perbaikan berpotensi menimbulkan risiko baru? | Ya, dievaluasi: `allowBackup=false` menghilangkan backup otomatis (trade-off privasi vs migrasi); `network_security_config` hanya system CA sehingga CA pengguna/proxy debug tidak dipercaya (memang diinginkan); `safeLog` hanya debug sehingga log release hilang (konsekuensi privasi); per-key delete diuji agar tidak menghapus API key/kuota; penghapusan dead code tidak mengubah runtime karena tidak direferensikan. |
| Apakah tersedia test, bukti reproduksi, atau dokumentasi resmi yang mendukung? | Tersedia: `flutter analyze --fatal-infos` bersih, 74 test lulus, `test/token_store_test.dart`, `test/secure_log_test.dart`, `test/android_security_config_test.dart`, `test/auth_repository_impl_test.dart`; bukti `adb` di `docs/evidence/secure-storage-check.txt`; bukti `aapt2` di `docs/evidence/release-build.txt`; dokumentasi API dicek di pub cache `flutter_secure_storage-11.2.0`. Tidak tersedia: MobSF/Frida dan pengujian server karena tidak ada backend. |

## 3. Refactoring Challenge

**Temuan berprioritas tinggi yang dipilih:** SEC-003 — log debug belum teredaksi dan tersebar di beberapa file.

### Prompt refactoring

```text
Refactor logging pada aplikasi Flutter berikut:
- Semua log hanya boleh aktif di debug.
- Token Bearer, email, API key Google, query token, dan field JSON sensitif
  harus disamarkan sebelum dicetak.
- Jangan menambah dependency baru jika stdlib cukup.
- Jangan mengubah perilaku fitur; tambahkan test yang membuktikan redaksi.
- Tunjukkan file yang diubah dan cara verifikasi.
```

### Kode sebelum (disamarkan)

```dart
// gemini_ai_service.dart
debugPrint('Gemini gagal: ${error.type.name} ${error.message}');
debugPrint('Gemini HTTP $status$detail');

// push_service.dart
debugPrint('Failed to update FCM token at POST /devices');
debugPrint('Received background FCM message: ${message.messageId}');

// telemetry.dart
developer.log('Analytics dilewati: ${error.runtimeType}');
```

### Temuan AI dan koreksi

- **Saran AI:** tambahkan package `logger` dan hapus semua log debug.
- **Koreksi saya:** tidak perlu dependency baru; log debug tetap berguna untuk troubleshooting. Solusi: helper `safeLog()` di `lib/core/secure_log.dart` yang memakai `debugPrint` (Flutter stdlib), hanya aktif saat `kDebugMode`, dan selalu memanggil `redactSensitive()`.
- **Keputusan saya:** memakai `if (!kDebugMode) return;` agar log juga tidak aktif di profile/release dan sesuai codelab.

### Kode sesudah

```dart
// lib/core/secure_log.dart
String redactSensitive(String input) {
  return input
      .replaceAllMapped(_bearerToken, (m) => '${m[1]}[REDACTED]')
      .replaceAllMapped(_jsonSecret, (m) => '${m[1]}[REDACTED]')
      .replaceAllMapped(_googleApiKey, (_) => '[REDACTED_KEY]')
      .replaceAllMapped(_querySecret, (m) => '${m[1]}[REDACTED]')
      .replaceAllMapped(_email, (_) => '[REDACTED_EMAIL]');
}

void safeLog(String message, {Object? error}) {
  if (!kDebugMode) return;
  final suffix = error == null ? '' : ' (${error.runtimeType})';
  debugPrint('${redactSensitive(message)}$suffix');
}
```

Call site contoh:

```dart
// sebelum
debugPrint('Gemini gagal: ${error.type.name} ${error.message}');
// sesudah
safeLog('Gemini gagal: ${error.type.name} ${error.message}');
```

### Verifikasi refactoring

- `grep -RIn -E "debugPrint|developer\.log|print\(" lib` → hanya `lib/core/secure_log.dart:32`.
- `flutter test test/secure_log_test.dart` → lulus; input dummy benar-benar berubah menjadi `[REDACTED]`, `[REDACTED_KEY]`, `[REDACTED_EMAIL]`.
- `flutter analyze --fatal-infos` → `No issues found!`.
- `flutter test` → `+74: All tests passed!`.
- Build debug di realme 8 tetap berjalan; screenshot login/home ada di `screenshots/`.

**Keputusan akhir:** refactoring diterima. Tidak ada dependency baru; risiko sisa berupa kemungkinan pola secret baru yang belum dikenali dicatat di R-08.
