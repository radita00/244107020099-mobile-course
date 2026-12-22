# Risk Register — Campus Notify (Minggu 15)

Dokumen ini mencatat **risiko sisa** setelah hardening minggu 15 dan keputusan menerima risiko. Risiko yang sudah diperbaiki tidak diulang di sini; lihat `security-review.md` untuk bukti perbaikannya.

Lingkup keputusan: project coursework **Campus Notify 1.2.0+3** (salinan minggu 14). Keputusan “terima” di bawah ini **bukan** persetujuan untuk produksi.

## Tabel risiko sisa

| ID | Risiko sisa | Aset/Area | Kemungkinan | Dampak | Level | Keputusan | Justifikasi | Rencana / pemicu tinjau ulang |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| R-01 | Perangkat di-root/dikompromikan sehingga proteksi secure storage bisa dilewati | A-01, A-02 | Rendah | Tinggi | Sedang | **Terima** | Tidak ada root/jailbreak detection di lingkup tugas; pengguna demo memakai perangkat sendiri; secure storage tetap kontrol terbaik yang tersedia | Tambah deteksi root/Play Integrity jika aplikasi menangani data akademik nyata |
| R-02 | Tidak ada certificate pinning; MITM jika penyerang bisa memasang CA pengguna | A-01, A-02, A-04 | Rendah–Sedang | Sedang–Tinggi | Sedang | **Terima sementara** | Tidak ada backend tetap milik sendiri di repo; endpoint Gemini pihak ketiga dan base URL push masih placeholder; pinning ke sertifikat pihak ketiga rawan memutus layanan saat rotasi | Implementasi pin SPKI di Dio adapter + test kegagalan pinning saat backend kampus tersedia |
| R-03 | Auth/otorisasi hanya simulasi lokal; tidak ada validasi server, rotasi refresh token, atau revocation | A-01, A-05 | Tinggi (jika dipakai produksi) | Tinggi | Tinggi (produksi) | **Terima hanya untuk demo** | Aplikasi belum punya backend; tugas berfokus pada hardening sisi klien; token `mock-access-for-...` tidak boleh dianggap autentikasi nyata | Wajib backend auth/JWT, refresh rotation, revoke on logout/device change, server-side authorization + test 401/403 sebelum produksi |
| R-04 | `android/app/google-services.json` ada di working tree lokal (di-ignore) dan berisi Firebase client API key | A-09 | Sedang | Sedang | Sedang | **Terima dengan syarat** | File ini konfigurasi klien Firebase, bukan server secret; dibutuhkan build lokal; sudah di-ignore sehingga tidak ikut commit | Batasi API key di Google Cloud Console (package `com.example.campus_notify`, SHA-1, API Firebase yang dipakai); tinjau ulang sebelum rilis publik |
| R-05 | Release APK ditandatangani debug keystore (`android/app/build.gradle.kts:39`) | A-08 | Sedang | Tinggi | Tinggi | **Terima sementara (coursework)** | Belum ada release keystore yang aman; build rilis minggu 15 hanya untuk bukti obfuscation/manifest, bukan distribusi publik | Buat release keystore di luar repo, isi `android/key.properties` (sudah di-ignore), ubah `signingConfig` ke release sebelum distribusi nyata |
| R-06 | Dependensi usang dan rantai pasok belum diaudit otomatis; `flutter pub outdated` menunjukkan 50 paket punya versi lebih baru; plugin Firebase memunculkan warning KGP | A-08, A-10 | Sedang | Sedang | Sedang | **Terima sementara** | Upgrade besar berisiko merusak course project di akhir minggu; belum ada CI audit dependensi | Jadwalkan update terkontrol + `flutter pub outdated`; tambah audit/scan dependensi di CI; baca changelog Firebase sebelum upgrade |
| R-07 | Warning release build: library ELF mengandung DWARF debugging information yang tidak ter-strip | A-08 | Sedang | Rendah–Sedang | Rendah–Sedang | **Terima** | `--obfuscate --split-debug-info` sudah dipakai; symbols di `build/symbols` tidak di-commit (gitignored); warning tidak menggagalkan build | Cek opsi strip/`--extra-gen-snapshot-options` pada toolchain berikutnya; simpan symbols di lokasi privat untuk symbolication Crashlytics |
| R-08 | Pola `redactSensitive()` bisa melewatkan format secret baru yang belum dikenal | A-07 | Rendah | Rendah–Sedang | Rendah | **Terima** | Log hanya aktif di debug (`kDebugMode`); pola sudah diuji untuk Bearer, email, API key Google, query token, JSON secret; build release tidak mencetak log | Tambah pola + test saat menambah jenis log/endpoint baru; review log call site di code review |
| R-09 | `FLAG_SECURE` tidak dipasang; screenshot/clipboard/notifikasi masih bisa memuat data tampilan | A-01, A-06 | Rendah | Sedang | Rendah | **Terima untuk demo** | Data yang ditampilkan di screenshot adalah data demo; screenshot bukti sudah disamarkan; `FLAG_SECURE` akan menghalangi pengambilan bukti di tugas | Pasang `FLAG_SECURE` pada layar sensitif (login/token/chat) saat data nyata; bersihkan clipboard setelah menyalin nilai sensitif |

## Keputusan menerima risiko

Saya menerima risiko **R-01 sampai R-09** untuk lingkup tugas minggu 15 dengan batasan berikut:

1. **R-02, R-03, R-05** hanya diterima untuk demo/coursework; ketiganya wajib ditutup sebelum aplikasi dipakai untuk data kampus nyata.
2. **R-04** diterima hanya jika API key Firebase dibatasi di Google Cloud Console; jika tidak bisa dibatasi, file harus dipindah ke mekanisme injeksi build/CI dan tidak di-commit.
3. **R-06, R-07** diterima sementara dengan rencana tindak lanjut di tabel; tidak ada klaim bahwa dependensi sudah aman untuk produksi.
4. **R-01, R-08, R-09** diterima sebagai keterbatasan lingkup demo; dicek ulang saat ada data pribadi nyata atau fitur baru.

## Ringkasan status risiko

- **Ditutup/diperbaiki:** SEC-002, SEC-003, SEC-004, SEC-005, SEC-006, SEC-007 (lihat `security-review.md`).
- **Terverifikasi sudah aman:** SEC-001 (secure storage, tidak ada token sesi/API key di `FlutterSharedPreferences.xml`).
- **Diterima/ditunda:** SEC-008/R-02, SEC-009/R-03, SEC-010/R-05, serta risiko sisa R-01, R-04, R-06, R-07, R-08, R-09.
