# Minggu 14 — Deployment dan Monitoring

Kandidat rilis beta **Campus Notify 1.2.0+3** dengan Firebase Crashlytics dan Analytics, didistribusikan lewat Firebase App Distribution (tanpa Play Console).

## Isi folder

- `campus_notify/` — project Flutter (salinan minggu 13 + telemetry).
- `docs/release-report.md` — laporan rilis: kandidat, pemeriksaan, distribusi, hasil uji, temuan, keputusan, langkah berikutnya, penggunaan AI, refleksi.
- `screenshots/` — bukti distribusi dan dashboard.

## Perubahan kode

| File | Perubahan |
| --- | --- |
| `pubspec.yaml` | `firebase_crashlytics`, `firebase_analytics`, versi `1.2.0+3` |
| `android/settings.gradle.kts`, `android/app/build.gradle.kts` | plugin `com.google.firebase.crashlytics` `3.0.8` |
| `lib/main.dart` | `FlutterError.onError` + `PlatformDispatcher.instance.onError` → Crashlytics |
| `lib/core/telemetry.dart` | event `announcement_opened` (`screen_name=detail`) dan helper error uji |
| `lib/features/announcements/presentation/pages/announcement_page.dart` | memicu event saat detail dibuka |
| `lib/features/announcements/presentation/widgets/telemetry_test_panel.dart` | panel uji, hanya aktif dengan `--dart-define=TELEMETRY_TEST=true` |
| `.github/workflows/flutter-ci.yml` | job `week14-verify` (format, analyze, test) |

Event Analytics tidak membawa id/judul/isi pengumuman, email, atau token. `flutterfire configure` tidak dipakai karena `android/app/google-services.json` (project `android-7e7e3`) sudah ada sejak minggu 6.

## Pemeriksaan dan build

```bash
cd 14-week-14-deployment-monitoring/campus_notify
flutter pub get
dart format --output=none --set-exit-if-changed lib test integration_test
flutter analyze --fatal-infos
flutter test
flutter build appbundle --release
flutter build apk --release --dart-define=TELEMETRY_TEST=true
```

Hasil lokal: format 72 file 0 berubah, analyze No issues, 70 test lulus, AAB 52.1 MB (`sha256 16e639f4…3d0d`), APK beta 52.3 MB (`sha256 c35b925e…ddf1`).

## Distribusi beta

1. Firebase Console → project `android-7e7e3` → **App Distribution** → app `com.example.campus_notify`.
2. Unggah `build/app/outputs/flutter-apk/app-release.apk` (APK, bukan AAB: unggah AAB ke App Distribution butuh app tertaut ke Google Play).
3. Tambahkan tester (email sendiri), **Distribute**, lalu pasang lewat tautan undangan di HP.

Status: **selesai** — release `1.2.0 (3)` terdistribusi ke tester internal, terpasang di realme 8, dan dashboard Crashlytics/Analytics terverifikasi. Bukti screenshot ada di `screenshots/`; detail lengkap di `docs/release-report.md`.

## Telemetry

- Analytics: event `announcement_opened`, parameter `screen_name=detail`.
- Crashlytics: error fatal Flutter/platform otomatis; build beta punya panel **Kirim error non-fatal** dan **Uji crash fatal**.
- Crashlytics sudah diaktifkan di Firebase Console; laporan crash/non-fatal dari build beta masuk ke dashboard.

## Refleksi

- **Bukti sebelum memperluas beta:** commit lulus analyze/test/CI, artefak tercatat (versi, tag, hash), build terpasang dan alur utama lolos di perangkat, event + error uji muncul di dashboard dengan versi benar, tanpa data sensitif.
- **Menahan vs melanjutkan rilis:** pantau crash-free users/sessions, issue baru, pengguna terdampak, versi, laporan tester; reproduksi + cocokkan stack trace. Gangguan alur utama → tahan perluasan, catat alasan/bukti/penanggung jawab/versi perbaikan.
- **Data yang tidak dikirim ke monitoring:** isi pengumuman, pesan chat, email, token, ID pengguna, nomor telepon, payload sensitif lain.
