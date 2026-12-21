# Laporan Rilis Beta — Campus Notify 1.2.0+3

## 1. Kandidat rilis

| Item | Nilai |
| --- | --- |
| Versi aplikasi (`versionName`) | `1.2.0` |
| Build number (`versionCode`) | `3` (`1.2.0+3` di `pubspec.yaml`) |
| Branch | `feat/week14-deployment-monitoring` |
| Tag Git kandidat | `v1.2.0` (dibuat setelah PR week 14 merge) |
| AAB | `build/app/outputs/bundle/release/app-release.aab` — 52.1 MB — `sha256 16e639f4e0c6fbe9b51e3c4e9414cba88175348ca246401120ec6fb8f2ae3d0d` |
| APK beta | `build/app/outputs/flutter-apk/app-release.apk` — 52.3 MB — `sha256 c35b925eb7dedf4f6d52a8e82dec3bb275dd7a9bea583f3cce25d65f1cfbddf1` |
| Signing | debug keystore template Flutter (`signingConfig = signingConfigs.getByName("debug")`) |

Perubahan pada kandidat dibanding `1.1.0+2`:

- menambah `firebase_crashlytics` dan `firebase_analytics`;
- plugin Gradle `com.google.firebase.crashlytics` `3.0.8`;
- handler `FlutterError.onError` dan `PlatformDispatcher.instance.onError` di `main()`;
- event Analytics `announcement_opened` saat halaman detail pengumuman dibuka;
- panel uji telemetry (`lib/features/announcements/presentation/widgets/telemetry_test_panel.dart`) yang hanya ikut jika build memakai `--dart-define=TELEMETRY_TEST=true`;
- job CI `week14-verify` di `.github/workflows/flutter-ci.yml`.

Catatan rilis:

- Kandidat belum memakai release keystore. Build hanya untuk distribusi privat beta, bukan untuk Play Store.
- AAB dibangun tanpa `TELEMETRY_TEST`; APK beta dibangun dengan `--dart-define=TELEMETRY_TEST=true` agar tester bisa memicu error uji. Kode selain flag tersebut sama.
- Artefak build tidak di-commit (`build/` di-ignore); yang dicatat adalah versi, tag, dan hash di atas.

## 2. Hasil pemeriksaan

Dijalankan di `14-week-14-deployment-monitoring/campus_notify`:

| Pemeriksaan | Perintah | Hasil |
| --- | --- | --- |
| Dependensi | `flutter pub get` | sukses |
| Format | `dart format --output=none --set-exit-if-changed lib test integration_test` | 72 file, 0 berubah |
| Analisis | `flutter analyze --fatal-infos` | No issues found (29.3 detik) |
| Test | `flutter test` | 70 test lulus |
| AAB release | `flutter build appbundle --release` | 52.1 MB, 949.7 detik |
| APK beta | `flutter build apk --release --dart-define=TELEMETRY_TEST=true` | 52.3 MB, 505.2 detik |
| CI | job `week14-verify` (format, analyze, test) | menunggu run pada PR week 14 |

Uji pasang lokal lewat `adb` sebelum distribusi:

- Perangkat: realme 8 (`RMX3085`), Android 13 (SDK 33).
- `adb install -r build/app/outputs/flutter-apk/app-release.apk` → `Success`.
- `dumpsys package com.example.campus_notify` → `versionName=1.2.0`, `versionCode=3`.
- `am start -n com.example.campus_notify/.MainActivity` → aplikasi berjalan, proses hidup (pid 13726), tidak ada `FATAL EXCEPTION` di `logcat`.

## 3. Distribusi beta

- Layanan: **Firebase App Distribution** (project `android-7e7e3`, app `com.example.campus_notify`).
- Alasan: akun Google Play Console tidak tersedia; codelab membolehkan jalur distribusi privat ini.
- Keterbatasan: unggah **AAB** ke App Distribution membutuhkan aplikasi tertaut ke Google Play (butuh akun Play Console). Karena itu yang didistribusikan adalah **APK release**; AAB tetap disimpan sebagai artefak kandidat.
- Tester: pemilik repo (satu tester internal).
- Langkah distribusi (manual, Firebase Console):
  1. Buka project `android-7e7e3` → **App Distribution** → app `com.example.campus_notify`.
  2. Unggah `build/app/outputs/flutter-apk/app-release.apk` dengan catatan rilis `1.2.0+3 — kandidat beta, uji Crashlytics & Analytics`.
  3. Tambahkan tester (email sendiri), klik **Distribute**.
  4. Di HP: buka tautan undangan → pasang **App Tester** → instal build `1.2.0 (3)`.

Status bukti distribusi: **selesai**.

- Release `1.2.0 (3)` diunggah 21 Desember 2026 pukul 22:51:07 UTC+7 ke Firebase App Distribution, satu tester internal (pemilik repo).
- Undangan diterima tester dan build dipasang lewat App Tester di realme 8 (`RMX3085`), Android 13.
- Bukti: `screenshots/appdistribution-release.png`, `screenshots/appdistribution-distributed.png`, `screenshots/appdistribution-accepted.png` (email tester disamarkan).

## 4. Telemetry

### Event Analytics

| Event | Parameter | Kapan dipicu | Data yang tidak dikirim |
| --- | --- | --- | --- |
| `announcement_opened` | `screen_name: detail` | `AnnouncementPage.initState` saat detail pengumuman dibuka | id/judul/isi pengumuman, email, token, data pribadi |

Implementasi: `lib/core/telemetry.dart` (`Telemetry.logAnnouncementOpened`), dipanggil dari `lib/features/announcements/presentation/pages/announcement_page.dart`. Semua panggilan plugin dibungkus `try/catch` agar widget test dan perangkat tanpa layanan Google tidak gagal.

### Crashlytics

- `FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError`.
- `PlatformDispatcher.instance.onError` → `recordError(error, stack, fatal: true)` lalu `return true`.
- Panel uji build beta (`--dart-define=TELEMETRY_TEST=true`):
  - **Kirim error non-fatal** → `StateError('Uji non-fatal beta Campus Notify')`, `reason: uji_telemetry_beta`, `fatal: false`;
  - **Uji crash fatal** → `FirebaseCrashlytics.instance.crash()`.

Catatan konfigurasi: `flutterfire configure` tidak dijalankan karena Firebase CLI/FlutterFire belum terpasang dan `android/app/google-services.json` (project `android-7e7e3`, package `com.example.campus_notify`) sudah ada sejak minggu 6. Plugin Gradle Crashlytics ditambahkan manual di `android/settings.gradle.kts` dan `android/app/build.gradle.kts`. Crashlytics perlu diaktifkan sekali di Firebase Console sebelum laporan masuk.

### Verifikasi dashboard

Status: **terverifikasi** pada build beta `1.2.0 (3)` di realme 8 (`RMX3085`), Android 13.

- **Crash fatal:** issue `d2.run` (`io.flutter.plugins.firebase.crashlytics.FirebaseCrashlyticsTestCrash`) muncul 1 event / 1 user, versi `1.2.0 (3)`, perangkat `RMX3085`, Android 13, waktu 21 Desember 2026 23:06:29. Stack trace menampilkan `d2.run`, `Handler.handleCallback`, `ZygoteInit.main`. Crash-free users 0%, crash-free sessions 80% pada rentang 7 hari 16–22 Desember 2026.
- **Non-fatal:** issue `Telemetry.recordTestNonFatal` di `package:campus_notify/core/telemetry.dart:32` muncul 1 event / 1 user, versi `1.2.0`.
- **Analytics:** Firebase DebugView menampilkan `announcement_opened` 5 event, `screen_view` 5, `user_engagement` 4, `session_start` 1 (total 15 event dalam 30 menit terakhir); GA4 Realtime menampilkan 1 pengguna aktif.
- Catatan: data Analytics sempat tidak terkirim karena Private DNS HP memakai `dns.adguard.com` yang memblokir `app-measurement.com` (resolve ke `127.0.0.1`). Setelah Private DNS dimatikan sementara, event terkirim; Private DNS dikembalikan ke `dns.adguard.com` setelah verifikasi.
- Bukti: `screenshots/crashlytics-overview.png`, `screenshots/crashlytics-issues.png`, `screenshots/crashlytics-issue.png`, `screenshots/crashlytics-issue-detail.png`, `screenshots/crashlytics-stacktrace.png`, `screenshots/crashlytics-nonfatal.png`, `screenshots/analytics-debugview.png`, `screenshots/analytics-realtime.png`.

## 5. Hasil uji di perangkat

| Skenario | Langkah | Hasil diharapkan | Hasil aktual |
| --- | --- | --- | --- |
| Pasang build beta | instal via App Distribution / `adb install -r` | aplikasi terpasang, versi `1.2.0 (3)` | terpasang via App Tester; `adb`: `versionName=1.2.0`, `versionCode=3` |
| Jalankan aplikasi | buka aplikasi, login | sampai halaman utama tanpa crash | login berhasil, halaman **Daftar Pengumuman** tampil (4 pengumuman), status FCM aktif |
| Event Analytics | buka salah satu detail pengumuman | event `announcement_opened` muncul di dashboard | terverifikasi di DebugView (`announcement_opened` 5) dan GA4 Realtime (1 pengguna aktif) |
| Error non-fatal | tekan **Kirim error non-fatal** di panel uji | issue non-fatal muncul di Crashlytics dengan versi `1.2.0 (3)` | terverifikasi: `Telemetry.recordTestNonFatal`, 1 event / 1 user, versi `1.2.0` |
| Crash fatal | tekan **Uji crash fatal** | aplikasi tertutup, issue fatal muncul di Crashlytics | terverifikasi: `d2.run`, 1 event / 1 user, versi `1.2.0 (3)`, stack trace lengkap |

## 6. Temuan

1. `FirebaseCrashlytics.instance.crash()` mengembalikan `void`, bukan `Future`; versi awal `await` gagal di `flutter analyze --fatal-infos` (`await_only_futures`, `use_of_void_result`). Diperbaiki dengan memanggil tanpa `await`.
2. Panggilan `FirebaseAnalytics`/`FirebaseCrashlytics` melempar error di widget test (tidak ada channel platform). Dibungkus `try/catch`; 70 test tetap lulus dan `AnnouncementPage` yang kini memicu event tetap teruji lewat test error state yang ada.
3. AAB tidak bisa diunggah ke App Distribution tanpa menautkan app ke Google Play; distribusi beta memakai APK.
4. Build release masih ditandatangani debug keystore; belum ada release keystore karena tidak ada Play Console dan kunci tidak boleh masuk repo.
5. Analytics sempat kosong karena Private DNS HP (`dns.adguard.com`) memblokir `app-measurement.com` sampai resolve ke `127.0.0.1`. Bukan bug aplikasi; event terkirim setelah Private DNS dimatikan sementara. Private DNS dikembalikan setelah verifikasi.

## 7. Dampak dan keputusan rilis

- Dampak saat ini: terbatas pada satu tester internal; belum ada pengguna luas.
- Keputusan: **lanjut ke pengujian beta terbatas** (build `1.2.0+3`). Dashboard Crashlytics/Analytics sudah terverifikasi dan alur utama lolos di perangkat tester; distribusi belum diperluas ke pengguna luar.
- Kriteria menahan perluasan: crash fatal di alur utama (login, daftar, detail, chat), crash-free users/sessions turun, atau laporan tester yang bisa direproduksi. Jika terjadi, alasan, bukti, penanggung jawab, dan versi perbaikan dicatat di laporan ini sebelum build berikutnya.

## 8. Langkah berikutnya

1. Commit perubahan laporan dan screenshot.
2. Push branch `feat/week14-deployment-monitoring`, buka PR, dan tunggu CI `week14-verify` hijau.
3. Merge ke `develop`, lalu buat tag `v1.2.0` pada commit kode week 14.

## 9. Penggunaan AI, penyamaran log, dan verifikasi

- AI (Hermes Agent) dipakai untuk: menulis kode telemetry dan konfigurasi Gradle, menyusun dokumen, serta menjalankan `flutter analyze`, `flutter test`, build, dan `adb` di mesin lokal.
- Tidak ada log perangkat, token, email, atau data pribadi yang dikirim ke AI. Keluaran yang dibaca hanya ringkasan `flutter analyze/test/build` dan potongan `adb logcat` yang sudah difilter (hanya status crash/proses, tanpa payload aplikasi).
- Verifikasi saran AI: setiap perubahan dijalankan lewat gate lokal (`dart format`, `flutter analyze --fatal-infos`, `flutter test`), build AAB/APK, dan pemasangan di perangkat. Saran yang keliru (asumsi `crash()` mengembalikan `Future`) tertolak oleh analyzer dan diperbaiki sebelum build.

## 10. Refleksi

- **Bukti sebelum memperluas distribusi beta:** commit kandidat lulus format/analyze/test dan CI, AAB/APK terbangun dengan versi dan hash tercatat, build terpasang dan alur utama lolos di perangkat tester, event Analytics dan error uji benar-benar muncul di dashboard Crashlytics dengan versi yang benar, serta laporan tidak memuat data sensitif.
- **Menahan atau melanjutkan rilis:** lihat crash-free users/sessions, issue baru, jumlah pengguna terdampak, versi, dan laporan tester; reproduksi masalah dan cocokkan dengan stack trace. Jika alur utama terganggu, tahan perluasan dan catat alasan, bukti, penanggung jawab, serta versi perbaikan.
- **Data yang tidak perlu dikirim ke monitoring:** isi pengumuman, pesan chat, email, token/kredensial, ID pengguna, nomor telepon, dan payload sensitif lain; event hanya membawa nama aksi dan nama layar.
