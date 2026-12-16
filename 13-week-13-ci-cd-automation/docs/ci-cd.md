# CI/CD dan Otomatisasi — Campus Notify (Week 13)

Dokumen ini menjelaskan workflow CI yang ditambahkan, versi berikutnya, pemeriksaan
yang dijalankan, dan risiko keamanan yang masih perlu ditangani.

## 1. Workflow

File: `.github/workflows/flutter-ci.yml` (di root repo, karena GitHub Actions hanya
membaca `.github/workflows/` di root).

| Bagian | Nilai |
|---|---|
| Nama | `Flutter CI` |
| Trigger | `push` dan `pull_request` ke `develop` dan `main`, plus `workflow_dispatch` |
| Permission | `contents: read` (minimum; tidak ada izin tulis) |
| Concurrency | `${{ github.workflow }}-${{ github.ref }}`, `cancel-in-progress: true` |
| Runner | `ubuntu-latest`, `timeout-minutes: 30` |
| Working directory | `13-week-13-ci-cd-automation/campus_notify` |
| Flutter | `3.47.x`, channel `stable` (sama dengan SDK lokal 3.47.7) |

Langkah job `test-and-build`:

1. `actions/checkout@v4`
2. `subosito/flutter-action@v2` (Flutter 3.47.x)
3. `flutter pub get`
4. `dart format --output=none --set-exit-if-changed lib test integration_test`
5. `flutter analyze --fatal-infos`
6. `flutter test --coverage`
7. `flutter build apk --release`
8. `flutter build appbundle --release`
9. `actions/upload-artifact@v4` — nama `android-builds`, isi `app-release.apk` dan
   `app-release.aab`, `if-no-files-found: error`, retensi 7 hari

Langkah 4–6 adalah gerbang kualitas: satu file tidak terformat, satu info analyzer, atau
satu test gagal membuat job berhenti sebelum build. Build hanya jalan kalau ketiganya
lulus.

Catatan branch: codelab memakai `main`; repo ini memakai `develop` sebagai branch
utama, jadi trigger ditulis `[develop, main]`.

## 2. Versi berikutnya

`pubspec.yaml` week 13: `1.0.0+1` → **`1.1.0+2`**.

- `1.1.0` — minor: penambahan pipeline CI/CD dan artefak rilis (APK/AAB) tanpa
  perubahan yang memutus kompatibilitas.
- `+2` — build number naik satu dari `+1`; setiap unggahan/artefak baru memakai build
  number baru.
- Tag yang direncanakan: `v1.1.0`, dibuat pada commit yang pipeline-nya sudah hijau.
- Aturan ke depan: major untuk perubahan tidak kompatibel, minor untuk fitur, patch
  untuk perbaikan.

## 3. Pemeriksaan yang dijalankan

| Pemeriksaan | Perintah | Gagal jika |
|---|---|---|
| Format | `dart format --output=none --set-exit-if-changed lib test integration_test` | ada file yang belum diformat |
| Analisis statis | `flutter analyze --fatal-infos` | ada error, warning, atau info |
| Test | `flutter test --coverage` | ada test yang gagal |
| Build APK | `flutter build apk --release` | build Android gagal |
| Build AAB | `flutter build appbundle --release` | build Android gagal |

Hasil lokal (sebelum push):

```
flutter analyze --fatal-infos lib test   → No issues found!
dart format --output=none --set-exit-if-changed lib test → Formatted 69 files (0 changed)
flutter test                              → 70 test lulus
```

## 4. Risiko keamanan yang masih perlu ditangani

| Risiko | Kondisi sekarang | Penanganan |
|---|---|---|
| API key Firebase (`google-services.json`) ada di repo publik | Key `AIzaSy...` ter-commit di 6 folder week dan ditandai GitHub secret scanning (`Public leak`) | Batasi key di Google Cloud Console (Android app `com.example.campus_notify` + SHA-1, API restriction) atau hapus lalu ganti key baru; tutup alert setelah key lama mati |
| Release build belum ditandatangani keystore rilis | `flutter build apk/appbundle --release` memakai debug signing default | Buat keystore rilis, simpan sebagai GitHub Actions Secrets (`key.properties` + base64 keystore), injeksi hanya di workflow rilis — jangan di workflow PR |
| Belum ada workflow rilis/Play Store | Artefak hanya disimpan 7 hari sebagai artifact | Tambah job rilis terpisah (tag `v*`) dengan environment protection kalau mau unggah ke Play Store |
| `--dart-define` bukan secret | Nilai yang dikompilasi ke aplikasi bisa diekstrak dari APK | Jangan pernah taruh API key/token lewat `--dart-define`; API key Gemini tetap di secure storage perangkat |
| Pull request dari fork tidak dapat secrets | Workflow ini tidak memakai secrets | Jangan menambah secrets ke job yang jalan di `pull_request` tanpa batasan |
| Test integrasi tidak jalan di CI | `flutter test` hanya menjalankan `test/`; `integration_test/app_test.dart` butuh perangkat | Jalankan manual di HP; CI hanya unit + widget test |
