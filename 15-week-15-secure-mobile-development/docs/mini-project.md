# Mini Project / Industry Challenge — Security Review Aplikasi Kampus

Skenario: **Campus Notify**, aplikasi Android kampus untuk pengumuman, notifikasi, dan chat AI. Data akademik nyata belum terhubung; aplikasi saat ini memakai data pengumuman lokal, auth simulasi, Gemini API key milik pengguna, dan Firebase Cloud Messaging.

## 1. Tiga aset paling kritis

| Peringkat | Aset | Mengapa kritis |
| --- | --- | --- |
| 1 | **Token sesi (access/refresh)** | Jika dicuri, penyerang bisa menyamar sebagai mahasiswa dan membaca data akademik. Refresh token juga memperpanjang akses. |
| 2 | **API key Gemini milik pengguna** | Langsung terkait biaya/kuota; jika bocor, pihak lain bisa memakai layanan atas nama pengguna. |
| 3 | **Data chat/pertanyaan mahasiswa** | Bisa memuat data pribadi (NIK, nomor telepon, email) dan informasi akademik; kebocoran melanggar prinsip data minimization UU No. 27 Tahun 2022. |

Aset pendukung yang tetap dipantau: signing key/artefak rilis, `google-services.json`, FCM token, dan log debug.

## 2. Ancaman yang relevan

- Pencurian token/API key dari perangkat yang di-root, backup otomatis, atau `SharedPreferences`.
- Kebocoran lewat log debug, pesan error, screenshot, atau clipboard.
- MITM/cleartext dan trust anchor yang tidak terkontrol.
- Secrets (keystore/env) masuk repositori.
- Reverse engineering APK release dan rantai pasok dependensi.
- Auth/otorisasi hanya di klien (risiko terbesar jika aplikasi naik ke produksi).

## 3. Dua kontrol wajib

1. **Secure storage + logout per-key + backup dimatikan.** Token dan API key wajib berada di `flutter_secure_storage`; logout hanya menghapus key token; `allowBackup=false`; tidak ada token sesi/API key di `FlutterSharedPreferences.xml`. Ini menutup ancaman pencurian kredensial dari penyimpanan/backup.
2. **Redaksi log + konfigurasi jaringan ketat.** Semua log lewat helper debug-only yang meredaksi token/email/API key; `usesCleartextTraffic=false`; `network_security_config` hanya trust system CA. Ini menutup kebocoran lewat log dan transport.

Kontrol pendukung: `.gitignore` untuk keystore/env, penghapusan dead code, obfuscation release, dan test regresi.

## 4. Dua risiko yang secara sadar diterima

1. **Certificate pinning ditunda.** Tidak ada backend tetap milik kampus di repo; endpoint Gemini pihak ketiga dan base URL push masih placeholder. Pinning ke sertifikat pihak ketiga berisiko memutus layanan saat rotasi. Mitigasi sementara: HTTPS + system CA + API key di header. Ditinjau saat backend kampus tersedia (`R-02`).
2. **Release signing memakai debug keystore untuk coursework.** Belum ada release keystore yang aman; build rilis minggu 15 hanya untuk bukti obfuscation/manifest, bukan distribusi publik. Sebelum distribusi nyata wajib release keystore di luar repo (`R-05`).

Risiko lain yang dicatat: auth simulasi tanpa server (`R-03`), `google-services.json` client key lokal yang di-ignore (`R-04`), dependensi usang (`R-06`), warning DWARF (`R-07`).

## 5. Rencana verifikasi satu sprint

| Hari | Kegiatan | Output yang bisa dicek |
| --- | --- | --- |
| 1 | Inventaris aset + review statis: grep secrets/log, baca manifest/gradle/gitignore, `flutter analyze --fatal-infos` | Daftar temuan awal, output analyze bersih |
| 2 | Review storage & auth: pastikan secure storage, test `TokenStore.clear()` per-key, test failure auth tanpa `$e` | Test unit baru lulus |
| 3 | Review log & jaringan: test redaksi, grep call site, cek manifest release dengan `aapt2`, uji `adb run-as` di perangkat | Bukti `secure-storage-check.txt`, `release-build.txt`, screenshot |
| 4 | Review rilis & supply chain: build `--obfuscate --split-debug-info`, cek `flutter pub outdated`, catat risiko sisa | APK release + symbols, risk register terbarui |
| 5 | Regresi penuh + review dokumentasi: `flutter test`, cek tidak ada token/email nyata di docs/screenshot, tanda tangani keputusan risiko | 74 test lulus, docs lengkap, risk register final |

Kriteria selesai sprint: tidak ada token sesi/API key di `FlutterSharedPreferences.xml`; semua log call site lewat `safeLog`; manifest release `allowBackup=false` dan `usesCleartextTraffic=false`; secrets tidak ter-track; test lulus; risiko sisa punya pemilik dan rencana.

## 6. Trade-off keamanan, kegunaan, dan jadwal

- **Secure storage + per-key logout:** dampak ke pengguna hampir nol; API key Gemini tidak hilang saat logout. Biaya implementasi kecil; dipilih.
- **`allowBackup=false`:** lebih aman, tetapi pengguna tidak bisa migrasi data otomatis lewat backup. Untuk data token/API key, ini trade-off yang benar.
- **System CA only:** meningkatkan keamanan transport, tetapi debug proxy dengan CA pengguna tidak akan jalan. Debugging jaringan harus memakai build uji khusus; diterima.
- **Certificate pinning:** keamanan lebih tinggi, tetapi menambah risiko outage saat rotasi sertifikat dan membutuhkan backend yang dikendalikan. Ditunda karena belum ada backend sendiri.
- **Obfuscation:** mengurangi risiko reverse engineering, tetapi menyulitkan symbolication; symbols disimpan privat dan tidak di-commit.
- **Release keystore:** wajib untuk produksi, tetapi menambah proses manajemen secret dan waktu; untuk coursework ditunda dengan catatan eksplisit.

Keputusan akhir: prioritaskan kontrol yang menutup risiko tinggi tanpa merusak alur utama dan tanpa menambah dependency baru; terima risiko yang butuh backend/infrastruktur dengan rencana tindak lanjut yang jelas.
