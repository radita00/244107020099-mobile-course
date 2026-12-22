# Security Review — Campus Notify (Minggu 15)

## 1. Ringkasan eksekutif

Review dilakukan pada salinan **Campus Notify 1.2.0+3** dari minggu 14. Baseline sudah memakai `flutter_secure_storage` untuk token dan API key Gemini, sehingga temuan “token di `SharedPreferences`” tidak terbukti pada versi ini. Masalah nyata ada pada **cakupan penghapusan saat logout**, **log yang belum teredaksi**, **pesan error yang membawa detail exception**, **konfigurasi backup/cleartext**, **higiene secrets**, dan **dead code lama**.

Hasil: **10 temuan** — 6 diperbaiki, 1 terverifikasi sudah aman, 3 diterima/ditunda sebagai risiko sisa. Semua perbaikan berprioritas tinggi punya test atau bukti verifikasi.

## 2. Lingkungan dan metode

- **Kode:** `15-week-15-secure-mobile-development/campus_notify` (salinan minggu 14, branch `feat/week15-secure-mobile-development`).
- **Flutter/Dart:** 3.47.7 / 3.13.5.
- **Perangkat:** realme 8 (`RMX3085`), Android 13 (API 33), debug build `com.example.campus_notify` `1.2.0` (versionCode 3).
- **Statis:** `git show HEAD:14-week-14-deployment-monitoring/...` untuk membandingkan baseline; `grep` secrets/log; `flutter analyze --fatal-infos`; `flutter test`; pemeriksaan `AndroidManifest.xml`, `network_security_config.xml`, `build.gradle.kts`, `.gitignore`.
- **Dinamis:** install debug APK, login manual, `adb shell run-as com.example.campus_notify` untuk `ls shared_prefs` dan `cat` file secure storage; screenshot perangkat.
- **Artefak:** `flutter build apk --release --obfuscate --split-debug-info=build/symbols --target-platform android-arm64`; `aapt2 dump xmltree app-release.apk --file AndroidManifest.xml`.

Bukti lengkap: `docs/evidence/analyze.txt`, `docs/evidence/test-results.txt`, `docs/evidence/secure-storage-check.txt`, `docs/evidence/release-build.txt`, dan `screenshots/`.

## 3. Tabel temuan

| ID | Temuan | Bukti | Dampak | Kemungkinan | Severity | Mitigasi | Status |
| --- | --- | --- | --- | --- | --- | --- | --- |
| SEC-001 | Token & API key sudah di secure storage; tidak ada `FlutterSharedPreferences.xml` | `lib/data/token_store.dart`; `lib/features/chat/data/gemini_ai_service.dart:25,43-48`; `docs/evidence/secure-storage-check.txt` | Jika salah penyimpanan: session/API key theft | Rendah (kontrol sudah ada) | Tinggi (jika gagal) | Verifikasi statis + dinamis; tidak ada perubahan diperlukan | **Terverifikasi** |
| SEC-002 | `TokenStore.clear()` memakai `deleteAll()` sehingga logout menghapus API key Gemini & kuota AI | Baseline `token_store.dart`: `Future<void> clear() => _storage.deleteAll();`; setelah: `delete(key: _accessKey)` + `delete(key: _refreshKey)`; test `test/token_store_test.dart` | Kehilangan API key/kuota pengguna; pengguna harus input ulang; data lokal lain ikut hilang | Sedang | Sedang | Hapus per-key; test mock secure storage | **Diperbaiki** |
| SEC-003 | Log debug belum teredaksi; `debugPrint`/`developer.log` tersebar di 4 file | Baseline grep 11 call site; setelah grep hanya `lib/core/secure_log.dart:32`; `test/secure_log_test.dart` | Token/email/URL/body error muncul di logcat build debug | Sedang | Sedang | `redactSensitive()` + `safeLog()` (`kDebugMode`); semua call site pindah | **Diperbaiki** |
| SEC-004 | Failure message auth menyertakan `$e` | Baseline `auth_repository_impl.dart:46,72,98,111`; setelah pesan konstan; test `error penyimpanan tidak membocorkan detail exception` | Detail exception (bisa berisi data sensitif) tampil di UI/log | Sedang | Rendah–Sedang | Pesan tetap; `catch (_)`; test dengan `_ThrowingTokenStore` | **Diperbaiki** |
| SEC-005 | Manifest belum menolak backup/cleartext; belum ada network security config | Baseline `AndroidManifest.xml` baris 4–7; setelah baris 8–10 + `res/xml/network_security_config.xml`; `test/android_security_config_test.dart`; `aapt2` release | Backup data aplikasi; HTTP cleartext; trust CA tidak terkontrol | Sedang | Tinggi | `allowBackup=false`, `usesCleartextTraffic=false`, system CA only | **Diperbaiki** |
| SEC-006 | `.gitignore` belum mencakup file secrets | Baseline `.gitignore` berakhir di `.widget_preview/`; setelah baris 51–56; `google-services.json` di-ignore; tidak ada `key.properties`/`*.jks`/`*.keystore`/`.env` di project | Keystore/env ikut ter-commit | Sedang | Tinggi | Tambah pola ignore; pemindaian file; `google-services.json` di-ignore, pembatasan API key di R-04 | **Diperbaiki (pembatasan API key di R-04)** |
| SEC-007 | Dead legacy `api_client.dart` + `auth_repository.dart` berisi mock token dan Dio client lama | Baseline `lib/data/api_client.dart`, `lib/data/auth_repository.dart`; keduanya dihapus; `grep` tidak ada referensi; analyze/test bersih | Kode mati membingungkan review; mock credential ikut terbaca scanner; client lama tanpa pinning | Sedang | Rendah–Sedang | Hapus kedua file; verifikasi analyze/test | **Diperbaiki** |
| SEC-008 | Tidak ada certificate pinning pada Dio | `gemini_ai_service.dart` memakai `Dio()` default; endpoint Gemini HTTPS; tidak ada pin SPKI | MITM jika penyerang bisa memasang CA di perangkat | Rendah–Sedang | Sedang–Tinggi | HTTPS + system CA; pinning ditunda sampai ada backend sendiri | **Diterima (R-02)** |
| SEC-009 | Auth & otorisasi hanya simulasi lokal | `auth_repository_impl.dart:31-34` membuat `mock-access-for-$email`; tidak ada backend | Jika dipakai produksi: session/authorization bypass | Tinggi (jika produksi) | Tinggi | Tidak boleh dipakai produksi; backend wajib | **Diterima untuk demo (R-03)** |
| SEC-010 | Release APK ditandatangani debug keystore | `android/app/build.gradle.kts:37-39` (`signingConfig = signingConfigs.getByName("debug")`) | Update tidak bisa diverifikasi; keystore debug tidak aman untuk produksi | Sedang | Tinggi | Buat release keystore via `key.properties` (sudah di-ignore) sebelum distribusi | **Diterima sementara (R-05)** |

## 4. Detail temuan dan bukti

### SEC-001 — Secure storage sudah dipakai (terverifikasi)

**Yang diperiksa:**

- `lib/data/token_store.dart` memakai `FlutterSecureStorage`, key `access_token` dan `refresh_token`.
- `lib/features/chat/data/gemini_ai_service.dart:25` key `ai_api_key`; baris 43–48 `read/save/clear` lewat `FlutterSecureStorage`.
- `lib/features/chat/data/ai_quota.dart:10-12,38` memakai `FlutterSecureStorage` dengan key `ai_quota_YYYY-MM-DD`.

**Bukti dinamis (setelah login manual di debug build):**

```text
$ adb shell run-as com.example.campus_notify ls shared_prefs
FlutterSecureKeyStorage.xml
FlutterSecureStorage.xml
FlutterSecureStorageConfiguration:FlutterSecureStorage.xml
...
$ adb shell run-as com.example.campus_notify ls shared_prefs/FlutterSharedPreferences.xml
ls: shared_prefs/FlutterSharedPreferences.xml: No such file or directory
```

`FlutterSecureStorage.xml` berisi nilai ciphertext untuk `..._access_token` dan `..._refresh_token`; konfigurasi perangkat menunjukkan `AES_GCM_NoPadding` dan `RSA_ECB_OAEPwithSHA_256andMGF1Padding`. Nilai ciphertext tidak disalin ke dokumen (lihat `docs/evidence/secure-storage-check.txt`, sudah disamarkan).

**Kesimpulan:** kontrol dasar penyimpanan sudah ada; tidak ada perubahan untuk SEC-001. Temuan yang perlu diperbaiki adalah cakupan `clear()` (SEC-002).

### SEC-002 — Logout menghapus seluruh secure storage

**Sebelum (baseline minggu 14):**

```dart
Future<void> clear() => _storage.deleteAll();
```

Karena `FlutterSecureStorage` juga menyimpan `ai_api_key` dan `ai_quota_*`, logout menghapus data yang bukan token sesi.

**Sesudah (`lib/data/token_store.dart:19-22`):**

```dart
Future<void> clear() async {
  await _storage.delete(key: _accessKey);
  await _storage.delete(key: _refreshKey);
}
```

**Verifikasi:** `test/token_store_test.dart` mengisi `access_token`, `refresh_token`, `ai_api_key`, `ai_quota_2026-12-22`; setelah `store.clear()`, token null tetapi API key dan kuota tetap ada. Test lulus di `flutter test` (`+74`).

### SEC-003 — Log belum teredaksi

**Sebelum:** baseline grep menunjukkan 11 panggilan:

```text
telemetry.dart:23,37,46          developer.log(...)
home_page.dart:73                debugPrint('Push setup failed (...)')
gemini_ai_service.dart:139,151   debugPrint('Gemini gagal: ... ${error.message}')
                                 debugPrint('Gemini HTTP $status$detail')
push_service.dart:67,95,111,119,268  debugPrint(...)
```

**Sesudah:** semua panggilan pindah ke `safeLog()` di `lib/core/secure_log.dart`; `safeLog` hanya aktif saat `kDebugMode`, selalu menjalankan `redactSensitive()`, dan hanya mencetak `error.runtimeType` (bukan pesan exception).

`redactSensitive()` menangani: Bearer token, field JSON `access_token|refresh_token|id_token|password|api_key|key`, Google API key `AIza...`, query `key|api_key|token|access_token|refresh_token`, dan email.

**Verifikasi:**

- `grep -RIn -E "debugPrint|developer\.log|print\(" lib` → hanya `lib/core/secure_log.dart:32`.
- `test/secure_log_test.dart` memakai input dummy yang benar-benar cocok dengan pola dan memastikan token/email/API key/query/JSON secret hilang dari output.
- Tidak ada log di build release karena `kDebugMode` false.

### SEC-004 — Detail exception di pesan failure auth

**Sebelum:** `auth_repository_impl.dart` memakai `catch (e)` dan `LocalFailure('Gagal menyimpan sesi login: $e')`, `LocalFailure('Gagal membaca sesi lokal: $e')`, `NetworkFailure('Gagal memperbarui token: $e')`, `LocalFailure('Gagal menghapus sesi: $e')`.

**Sesudah:** `catch (_)` dan pesan konstan: `Gagal menyimpan sesi login.`, `Gagal membaca sesi lokal.`, `Gagal memperbarui token.`, `Gagal menghapus sesi.`

**Verifikasi:** `test/auth_repository_impl_test.dart` menambahkan `_ThrowingTokenStore` yang melempar `Exception('detail-rahasia-token')`; test memastikan failure `LocalFailure` dengan pesan `Gagal menyimpan sesi login.` dan tidak mengandung `rahasia`.

### SEC-005 — Backup dan cleartext belum ditutup

**Sebelum:** `<application>` di manifest tidak punya `allowBackup`, `usesCleartextTraffic`, atau `networkSecurityConfig`.

**Sesudah (`android/app/src/main/AndroidManifest.xml:8-10`):**

```xml
android:allowBackup="false"
android:usesCleartextTraffic="false"
android:networkSecurityConfig="@xml/network_security_config"
```

`android/app/src/main/res/xml/network_security_config.xml`:

```xml
<network-security-config>
    <base-config cleartextTrafficPermitted="false">
        <trust-anchors>
            <certificates src="system" />
        </trust-anchors>
    </base-config>
</network-security-config>
```

**Verifikasi:**

- `test/android_security_config_test.dart` membaca manifest dan file XML, memastikan 5 string kontrol ada.
- `aapt2 dump xmltree` APK release menunjukkan `allowBackup=false`, `usesCleartextTraffic=false`, `networkSecurityConfig=@0x7f100001` (`docs/evidence/release-build.txt`).
- Debug build terpasang dan alur login/home tetap berjalan (screenshot).

### SEC-006 — Secrets belum di-ignore

**Sebelum:** `.gitignore` berakhir di `.widget_preview/`; tidak ada pola untuk `key.properties`, `*.jks`, `*.keystore`, `.env`.

**Sesudah (`.gitignore:50-55`):**

```text
# Signing and environment secrets
android/key.properties
*.jks
*.keystore
.env
.env.*
```

**Verifikasi:** `find` tidak menemukan `key.properties`, `*.jks`, `*.keystore`, `.env*` di project; grep `lib` tidak menemukan API key Gemini nyata (yang ada hanya nama field/pattern dan dummy test).

**Catatan accepted risk:** `android/app/google-services.json` di-ignore lewat `.gitignore` baris 56 sehingga tidak ikut commit; file lokal tetap ada dan berisi Firebase client API key (prefix `AIza`, 39 karakter, project `android-7e7e3`). Ini bukan server secret, tetapi tetap harus dibatasi di Google Cloud Console (restrict Android app package + SHA-1 + API yang dipakai). Dicatat sebagai **R-04**.

### SEC-007 — Dead legacy auth/network code dihapus

**Bukti sebelum:** `lib/data/api_client.dart` berisi `buildApiClient` dengan `Dio(BaseOptions(baseUrl: 'https://example-campus-api.test'))` dan interceptor Bearer; `lib/data/auth_repository.dart` berisi `AuthSession` + mock token `mock-access-for-$email`/`mock-refresh-for-$email`. Kedua file tidak direferensikan oleh kode aktif (hanya saling mereferensikan).

**Tindakan:** kedua file dihapus. **Verifikasi:** grep tidak menemukan referensi; `flutter analyze --fatal-infos` → `No issues found!`; `flutter test` → `+74: All tests passed!`.

### SEC-008 — Certificate pinning belum ada

Endpoint yang dipakai: Gemini API (`https://generativelanguage.googleapis.com/...`) via `Dio()` default, dan `push_provider.dart` memakai base URL placeholder `https://example-campus-api.test`. Tidak ada backend tetap milik kampus di repo ini. Pinning ke endpoint pihak ketiga berisiko memutus layanan saat rotasi sertifikat; pinning ke placeholder tidak bermakna.

**Keputusan:** terima sementara (`R-02`); mitigasi saat ini: cleartext dilarang, trust hanya system CA, API key dikirim lewat header `x-goog-api-key` (bukan query string). Rencana: implementasi pin SPKI di Dio adapter + test kegagalan pinning saat backend kampus tersedia.

### SEC-009 — Auth dan otorisasi masih simulasi

`AuthRepositoryImpl.login()` membuat token `mock-access-for-$email` dan `mock-refresh-for-$email`; `refresh()` membuat `mock-access-renewed-<timestamp>`. Tidak ada validasi server, rotasi refresh token, revocation, atau pengecekan otorisasi objek. Aplikasi hanya demo coursework.

**Keputusan:** tidak boleh dipakai produksi; dicatat `R-03`. Sebelum produksi wajib backend auth/JWT, refresh rotation, revoke on logout/device change, dan server-side authorization + test 401/403.

### SEC-010 — Release signing memakai debug keystore

`android/app/build.gradle.kts:37-39`:

```kotlin
// Signing with the debug keys for now, so `flutter run --release` works.
signingConfig = signingConfigs.getByName("debug")
```

**Keputusan:** diterima sementara untuk coursework (`R-05`); sebelum distribusi nyata buat release keystore, simpan di luar repo, isi `android/key.properties` (sudah di-ignore), dan ubah `signingConfig` ke release.

## 5. Uji regresi dan bukti verifikasi

| Pemeriksaan | Hasil | Bukti |
| --- | --- | --- |
| `dart format lib test` | 0 error; file terformat | output lokal |
| `flutter analyze --fatal-infos` | `No issues found!` | `docs/evidence/analyze.txt` |
| `flutter test` | `+74: All tests passed!` | `docs/evidence/test-results.txt` |
| Debug build + install realme 8 | APK terpasang; login/home berjalan | `screenshots/login-debug.png`, `screenshots/home-debug.png` |
| Cek `shared_prefs` via `adb run-as` | Tidak ada `FlutterSharedPreferences.xml`; token ciphertext di secure storage | `docs/evidence/secure-storage-check.txt` |
| Release build obfuscate | `app-release.apk` 18.1 MB; symbols 2.9 MB | `docs/evidence/release-build.txt` |
| Smoke test APK release | Install `Success`; package flags tanpa `DEBUGGABLE`; `MainActivity` resumed; UI utama tampil | `docs/evidence/release-smoke.txt` |
| `aapt2` manifest release | `allowBackup=false`, `usesCleartextTraffic=false`, `networkSecurityConfig` ada | `docs/evidence/release-build.txt` |

### Pemeriksaan manifest lain

- `exported=true` pada APK release hanya untuk `MainActivity` (launcher, memang perlu) dan receiver Firebase Messaging (`FlutterFirebaseMessagingReceiver`, `FirebaseInstanceIdReceiver`) yang dilindungi permission `com.google.android.c2dm.permission.SEND`. Service/provider lain `exported=false`.
- Permission yang diminta: `INTERNET` dan `POST_NOTIFICATIONS`; tidak ada permission sensitif tambahan di manifest aplikasi.
- Build release tidak memiliki flag `DEBUGGABLE`; build debug memiliki `DEBUGGABLE` (hanya untuk uji lokal, tidak untuk distribusi).

## 6. Kesimpulan

Perbaikan berprioritas tinggi (SEC-002 sampai SEC-007) sudah diterapkan dan diuji. Tidak ada klaim bahwa aplikasi siap produksi: SEC-008, SEC-009, SEC-010 dan risiko rantai pasok/artefak masih terbuka dan dicatat di `docs/risk-register.md`. Detail penggunaan AI, koreksi, dan checklist ada di `docs/ai-review.md`.
