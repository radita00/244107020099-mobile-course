# Threat Model — Campus Notify (Minggu 15)

## 1. Ruang lingkup dan metode

**Aplikasi:** Android Flutter `com.example.campus_notify`, versi `1.2.0+3` (salinan minggu 14).
**Fitur yang memproses data:** login simulasi lokal, penyimpanan token, chat AI Gemini dengan API key milik pengguna, pengumuman lokal, push notification Firebase, Analytics/Crashlytics.

**Metode:**

1. Inventaris aset dan alur data dari kode (`lib/`, `android/app/src/main/`, `pubspec.yaml`, `build.gradle.kts`).
2. Review statis: grep indikasi secrets/log, `flutter analyze --fatal-infos`, `flutter test`, pemeriksaan manifest dan `.gitignore`.
3. Review artefak: `aapt2 dump xmltree` pada APK release.
4. Uji dinamis terbatas: install debug build di realme 8 (Android 13), login manual, lalu `adb shell run-as` untuk melihat `shared_prefs/`.
5. Pemetaan ke OWASP Mobile Top 10 (2024) dan pencatatan risiko sisa di `risk-register.md`.

**Asumsi ancaman:** penyerang dengan akses fisik ke perangkat tidak terkunci/root, aplikasi berbahaya lain di perangkat, penyerang jaringan (Wi-Fi publik/proxy), atau penyerang yang membaca repositori/artefak build. Bukan aktor nation-state, bukan serangan hardware tingkat chip.

**Batasan:** tidak ada backend nyata di repo ini; auth masih simulasi lokal; tidak ada pengujian server-side authorization, certificate pinning, iOS, MobSF, atau Frida.

## 2. Aset

| ID | Aset | Lokasi | Klasifikasi | Dampak jika bocor/diubah |
| --- | --- | --- | --- | --- |
| A-01 | Access token & refresh token sesi | `flutter_secure_storage` (ciphertext) | Terbatas | Session hijack; pada auth nyata bisa akses data akademik |
| A-02 | API key Gemini milik pengguna | `flutter_secure_storage` key `ai_api_key` | Terbatas | Pemakaian kuota/billing atas nama pengguna |
| A-03 | Kuota harian AI | `flutter_secure_storage` key `ai_quota_YYYY-MM-DD` | Internal | Reset kuota tidak sah; biaya layanan |
| A-04 | FCM registration token | Firebase messaging prefs; ditampilkan masked di UI | Internal | Push notification spam / penyalahgunaan token |
| A-05 | Data pengumuman kampus | Repository lokal (mock) | Publik | Tidak sensitif; integritas tetap penting |
| A-06 | Pesan chat & konteks AI | Memori aplikasi / cache lokal | Konfidensial | Kebocoran pertanyaan pengguna; aplikasi sudah punya filter data pribadi |
| A-07 | Log debug | `logcat` (hanya build debug) | Internal | Kebocoran token/email/URL jika tidak teredaksi |
| A-08 | Konfigurasi build & signing | `key.properties`, `*.jks`, `android/app/build.gradle.kts` | Terbatas | Penyalahgunaan signing key; update berbahaya |
| A-09 | `google-services.json` | `android/app/google-services.json` (di-ignore, tidak di-commit) | Internal/publik | Firebase client API key; risiko penyalahgunaan jika tidak dibatasi |
| A-10 | Repositori sumber | Git | Internal | Kebocoran secrets, riwayat kredensial |

## 3. Ancaman, kontrol, dan tingkat risiko awal

Skala: **Kemungkinan** Rendah/Sedang/Tinggi; **Dampak** Rendah/Sedang/Tinggi; **Risiko awal** = kombinasi sebelum hardening.

| ID | Ancaman | Aset | Kontrol yang ada / ditambahkan | Risiko awal |
| --- | --- | --- | --- | --- |
| T-01 | Token/API key dicuri dari penyimpanan lokal atau backup | A-01, A-02, A-03 | `flutter_secure_storage` (AES-GCM + RSA OAEP); `allowBackup=false`; logout hapus per-key; tidak ada token sesi/API key di `FlutterSharedPreferences.xml` (token FCM tetap dikelola Firebase di prefs Firebase) | **Tinggi** |
| T-02 | Log debug membocorkan token/email/detail error | A-07, A-01, A-02 | `safeLog()` hanya `kDebugMode`; `redactSensitive()` untuk Bearer, email, API key, query, JSON secret; semua call site dimigrasi | **Sedang** |
| T-03 | Pesan error auth menampilkan detail exception ke UI/log | A-07 | Failure message konstan tanpa `$e`; exception hanya ditangkap tanpa detail | **Rendah–Sedang** |
| T-04 | Backup otomatis menyalin data aplikasi | A-01, A-02, A-03 | `android:allowBackup="false"` | **Tinggi** |
| T-05 | Cleartext HTTP / trust anchor berbahaya | A-01, A-02, A-04 | `usesCleartextTraffic="false"`; `network_security_config.xml` hanya system CA; endpoint Gemini/Firebase HTTPS | **Tinggi** |
| T-06 | Secrets (keystore/env) tidak sengaja di-commit | A-08, A-10 | `.gitignore`: `android/key.properties`, `*.jks`, `*.keystore`, `.env`, `.env.*`; pemindaian file | **Tinggi** |
| T-07 | Dead code lama dengan mock credential / Dio client tanpa pinning | A-10 | `lib/data/api_client.dart` dan `lib/data/auth_repository.dart` dihapus; analyzer/test bersih | **Sedang** |
| T-08 | Reverse engineering APK release | A-08, A-01 | Build release `--obfuscate --split-debug-info`; symbols tidak di-commit; warning DWARF dicatat | **Sedang** |
| T-09 | Certificate pinning tidak ada → MITM dengan CA pengguna | A-01, A-02, A-04 | HTTPS + system CA; pinning ditunda (tidak ada backend sendiri) | **Sedang** |
| T-10 | Auth/otorisasi hanya di klien (simulasi) | A-01, A-05 | Tidak ada kontrol server; hanya untuk demo; wajib backend sebelum produksi | **Tinggi (jika produksi)** |
| T-11 | Dependensi usang / rantai pasok | A-08, A-10 | Belum ada audit otomatis; `flutter pub outdated` menunjukkan 50 paket punya versi lebih baru | **Sedang** |
| T-12 | Screenshot/clipboard/notifikasi memuat data sensitif | A-01, A-06 | Screenshot bukti disamarkan; filter data pribadi chat; `FLAG_SECURE` belum dipasang | **Rendah–Sedang** |
| T-13 | Permission/komponen `exported` berlebih | A-01, A-04 | `MainActivity` exported (launcher); receiver FCM exported tetapi dilindungi `com.google.android.c2dm.permission.SEND`; service/provider lain `exported=false`; permission hanya `INTERNET` + `POST_NOTIFICATIONS` | **Rendah** |

## 4. Tingkat risiko awal dan prioritas

| Prioritas | Ancaman | Alasan |
| --- | --- | --- |
| P0 | T-01, T-04, T-05, T-06 | Langsung menyangkut token/API key, backup, transport, dan secrets repo |
| P1 | T-02, T-03, T-07 | Kebocoran lewat log/error dan sisa kode lama |
| P2 | T-08, T-09, T-10, T-11, T-12, T-13 | Risiko rilis/produksi dan rantai pasok; sebagian diterima untuk demo |

## 5. Data flow singkat

```text
[Pengguna] --email/password--> [LoginPage] --simulasi--> [AuthRepositoryImpl]
                                                   |
                                                   v
                                      [flutter_secure_storage]
                                      access_token / refresh_token
                                      (AES-GCM + RSA OAEP)

[ChatPage] --pertanyaan--> [ChatController] --filter PII--> [GeminiAiService]
                                                   |              |
                                                   |              +--> HTTPS + x-goog-api-key --> Google Gemini
                                                   v
                                      [FlutterSecureStorage] ai_api_key, ai_quota_*

[HomePage] <--FCM--> [Firebase Messaging] --token--> ditampilkan masked (bukan token auth)
```

## 6. Kesimpulan threat model

Ancaman paling relevan adalah pencurian token/API key dari perangkat atau backup (T-01/T-04), konfigurasi jaringan/backup yang longgar (T-05), dan secrets yang masuk repo (T-06). Hardening minggu 15 menutup celah tersebut di sisi aplikasi. Risiko yang tidak bisa ditutup tanpa backend nyata atau infrastruktur tambahan dicatat di `risk-register.md`, bukan diklaim selesai.
