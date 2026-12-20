# Minggu 13 — CI/CD dan Otomatisasi

Project `campus_notify` hasil Minggu 12 ditambah pipeline GitHub Actions yang
menjalankan format, analisis, test, dan build Android (APK + AAB) secara otomatis.

## Tujuan

- Menyiapkan pipeline CI yang konsisten untuk setiap push/PR.
- Menyimpan APK dan AAB sebagai artefak yang bisa ditinjau.
- Mendokumentasikan versi berikutnya, pemeriksaan yang dijalankan, dan risiko keamanan
  yang masih perlu ditangani.

## Fitur utama

| Bagian | File | Isi |
|---|---|---|
| Workflow CI | `.github/workflows/flutter-ci.yml` | format, analyze, test, build APK + AAB, upload artefak |
| Versi berikutnya | `13-week-13-ci-cd-automation/campus_notify/pubspec.yaml` | `1.1.0+2` |
| Dokumen pipeline | [`docs/ci-cd.md`](docs/ci-cd.md) | langkah workflow, versioning, risiko keamanan |

Langkah job `test-and-build` (ubuntu-latest, Flutter 3.47.x, working-directory
`13-week-13-ci-cd-automation/campus_notify`):

1. `flutter pub get`
2. `dart format --output=none --set-exit-if-changed lib test integration_test`
3. `flutter analyze --fatal-infos`
4. `flutter test --coverage`
5. `flutter build apk --release`
6. `flutter build appbundle --release`
7. `actions/upload-artifact@v4` → artefak `android-builds` (`app-release.apk`,
   `app-release.aab`, retensi 7 hari)

Trigger: `push` dan `pull_request` ke `develop` dan `main`, plus `workflow_dispatch`.
Permission `contents: read`, concurrency per ref dengan `cancel-in-progress`.

## Stack teknologi

Flutter 3.47.7 · Dart 3.13.5 · GitHub Actions (`actions/checkout@v4`,
`subosito/flutter-action@v2`, `actions/upload-artifact@v4`)

## Hasil yang dicapai

### Pemeriksaan lokal (sama dengan langkah CI)

```
dart format --output=none --set-exit-if-changed lib test → Formatted 69 files (0 changed)
flutter analyze --fatal-infos lib test                   → No issues found! (44.0s)
flutter test                                             → 00:22 +70: All tests passed!
```

### Build rilis lokal

```
flutter build apk --release       → Running Gradle task 'assembleRelease'... 252.9s
                                    √ Built build\app\outputs\flutter-apk\app-release.apk (51.7MB)
flutter build appbundle --release → Running Gradle task 'bundleRelease'... 37.0s
                                    √ Built build\app\outputs\bundle\release\app-release.aab (50.7MB)
```

Artefak build (`build/`) tidak di-commit — di CI file yang sama diunggah lewat
`actions/upload-artifact@v4` sebagai artefak `android-builds`.

### Bukti run workflow di GitHub

- PR #8 (`da4baed`, `feat/week13-ci-cd-automation` → `develop`): `All checks have passed`
  — `CI/CD Pipeline / verify` 1m, `Flutter CI / test-and-build` 7m.
- Run `Flutter CI` #8 (id `49708869396`, event `pull_request`, workflow `flutter-ci.yml`):
  status **Success**, durasi 7m 20s; job `test-and-build` 7m 16s.
- Artefak `android-builds`: **74.5 MB**, digest
  `sha256:66c055928b2c088ee52731cb45723c7ab359e199…` — berisi `app-release.apk` dan
  `app-release.aab` (lihat `screenshots/actions-artifact.png`).
- Screenshot bukti di-commit di `3849cd0` (PR #9).

## Screenshot

| File | Isi |
|---|---|
| `screenshots/actions-ci-green.png` | PR #8: `All checks have passed` — `CI/CD Pipeline / verify` 1m, `Flutter CI / test-and-build` 7m, commit `da4baed` |
| `screenshots/actions-artifact.png` | Run `Flutter CI` #8: Success 7m 20s, job `test-and-build` 7m 16s, artefak `android-builds` 74.5 MB |

## Cara menjalankan

```bash
cd 13-week-13-ci-cd-automation/campus_notify
flutter pub get
dart format --output=none --set-exit-if-changed lib test integration_test
flutter analyze --fatal-infos
flutter test --coverage
flutter build apk --release
flutter build appbundle --release
```

Workflow jalan otomatis saat push/PR ke `develop`/`main`, atau manual dari tab Actions
(`workflow_dispatch`). Artefak diunduh dari halaman run workflow → bagian Artifacts.

## Versioning

Versi naik dari `1.0.0+1` ke **`1.1.0+2`**: minor untuk penambahan pipeline CI/CD,
build number naik satu. Tag `v1.1.0` dibuat pada commit yang run CI-nya sudah hijau.
Detail aturan: [`docs/ci-cd.md`](docs/ci-cd.md).

## Risiko keamanan yang masih perlu ditangani

- API key Firebase di `google-services.json` ada di repo publik (alert secret scanning
  `Public leak`) — perlu dibatasi/di-rotasi di Google Cloud Console.
- Release build masih memakai debug signing; keystore rilis belum ada dan nantinya
  disimpan sebagai GitHub Actions Secrets, bukan di repo.
- Belum ada workflow rilis/Play Store; artefak hanya disimpan 7 hari.
- `--dart-define` bukan tempat menyimpan secret.
- `integration_test/app_test.dart` tidak jalan di CI (butuh perangkat).

Tabel lengkap: [`docs/ci-cd.md`](docs/ci-cd.md) bagian 4.

## Refleksi

**Masalah apa yang ditemukan otomatis sebelum perubahan di-merge?**
Format yang melenceng, info analyzer (dengan `--fatal-infos`), test yang gagal, dan build
rilis yang rusak — keempatnya ketahuan di PR sebelum merge, tanpa harus dicek manual di
laptop.

**Informasi apa yang Anda butuhkan untuk menyelidiki build yang gagal?**
Nama step yang gagal, log lengkap step itu (pesan analyzer dengan `file:line`, nama test
yang gagal, error Gradle), commit SHA yang dijalankan, versi Flutter, dan artefak/log
run. Semua itu ada di halaman run Actions dan bisa direproduksi lokal dengan perintah
yang sama.

**Bagian mana yang masih perlu persetujuan atau pemeriksaan manual sebelum rilis?**
Signing keystore rilis, uji di perangkat nyata (integration test manual), rotasi/restrict
API key Firebase, pengecekan izin aplikasi, review perubahan dependency, dan persetujuan
PR sebelum merge.

## Struktur

```
13-week-13-ci-cd-automation/
├── campus_notify/          # project Flutter (salinan Minggu 12 + versi 1.1.0+2)
├── docs/
│   └── ci-cd.md
├── screenshots/
└── README.md
```
