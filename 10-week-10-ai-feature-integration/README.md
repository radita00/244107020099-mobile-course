# Week 10 — Integrasi Fitur AI

Pengerjaan codelab [#10 Integrasi Fitur AI](https://jti-polinema.github.io/flutter-codelab/10-minggu-10-ai-feature-integration/index.html)
pada project **`campus_notify`** (kelanjutan Week 9, struktur Clean Architecture Week 7).

**Fitur yang ditambahkan:** asisten kampus berbasis Gemini — chat teks dengan
jawaban streaming, OCR (baca teks dari foto), dan image understanding (jelaskan
isi gambar) — lengkap dengan fallback offline, batas kuota harian, dan penjaga
privasi.

## Fitur

| Fitur | Perilaku |
|---|---|
| Chat AI | Pertanyaan dikirim ke Gemini, jawaban muncul bertahap (streaming SSE) |
| Tombol masuk | Ikon robot di AppBar Beranda membuka `/chat` |
| Atur API key | Ikon 🔑 di AppBar chat, key disimpan di `FlutterSecureStorage` (bukan di kode) |
| OCR | Pilih gambar → "Baca teks" → teks pada gambar dikembalikan apa adanya |
| Image understanding | Pilih gambar → "Jelaskan gambar" → deskripsi maksimal 2 kalimat |
| Penjaga privasi | NIK 16 digit, nomor telepon Indonesia, dan email ditolak sebelum dikirim |
| Izin gambar | Dialog peringatan sekali per sesi sebelum gambar dikirim ke Google |
| Kuota harian | Maksimal 20 permintaan AI per hari, dihitung per tanggal |
| Cache lokal | Pertanyaan yang sama dijawab dari cache tanpa memanggil API lagi |
| Fallback offline | Saat API gagal atau kuota habis, teks dijawab dari data pengumuman lokal |
| Error handling | 429/5xx/timeout pindah model otomatis (45 detik per model), pesan error satu baris, tombol "Coba lagi" hanya muncul kalau ketiga model gagal |

## Struktur folder

```
10-week-10-ai-feature-integration/
├── campus_notify/                     # project Flutter (lib/, test/, pubspec.yaml)
│   └── lib/features/chat/
│       ├── domain/chat.dart           # ChatMessage, ImageTask, AiService, penjaga privasi
│       ├── data/gemini_ai_service.dart # Gemini SSE, rantai model, key di secure storage
│       ├── data/offline_ai_service.dart# jawaban dari data pengumuman lokal
│       ├── data/ai_quota.dart          # batas 20 permintaan/hari
│       ├── di.dart                     # provider AiService, offline, kuota
│       └── presentation/               # controller + halaman chat
├── docs/
│   ├── ai-log.md                      # prompt sistem, user prompt, output awal AI
│   └── privasi-biaya.md               # tabel risiko + mitigasi (rujukan README)
├── screenshots/                       # uji manual di HP fisik
└── README.md
```

## Pemetaan dari codelab ke repo

Codelab memberi contoh nama file; project ini memakai struktur layer yang sudah
ada sejak Week 7, jadi nama file berbeda tetapi fungsinya sama.

| Codelab | Di repo ini | Catatan |
|---|---|---|
| `lib/ai/ai_service.dart` | `lib/features/chat/data/gemini_ai_service.dart` | Tetap di dalam `features/` supaya aturan dependency Week 7 tidak dilanggar |
| `lib/features/chat_screen.dart` | `lib/features/chat/presentation/pages/chat_page.dart` | Ditambah `chat_controller.dart` untuk state Riverpod |
| `http: ^1.2.0` | `dio: ^5.11.1` (sudah ada) | `dio` mendukung `ResponseType.stream` untuk SSE, tanpa dependensi baru |
| `riverpod: ^2.5.0` | `flutter_riverpod: ^3.4.3` (sudah ada) | Versi yang sudah ter-resolve di project |
| `flutter_secure_storage: ^9.0.0` | `flutter_secure_storage: ^11.2.0` (sudah ada) | Versi yang sudah ter-resolve |
| — | `image_picker: ^1.2.4` | Satu-satunya dependensi baru, untuk OCR dan image understanding |

Speech-to-Text tidak dipakai: codelab membolehkan memilih **satu** fitur AI, dan
STT butuh plugin rekam native (`record`/`speech_to_text`) plus izin mikrofon
yang tidak bisa saya verifikasi di lingkungan ini. OCR dan image understanding
memakai jalur API yang sama sehingga keduanya ikut selesai.

## Prompt design

| Komponen | Isi |
|---|---|
| System prompt | "Kamu asisten kampus yang ramah. Jawab dalam Bahasa Indonesia, maksimal 2 kalimat. Jangan meminta atau mengulang data pribadi pengguna (NIK, nomor telepon, alamat, email)." |
| User prompt (chat) | Pertanyaan dari kolom input, di-trim |
| User prompt (OCR) | "Ekstrak semua teks yang terlihat pada gambar ini. Kembalikan teks apa adanya, tanpa komentar tambahan." |
| User prompt (describe) | "Jelaskan isi gambar ini dalam Bahasa Indonesia, maksimal 2 kalimat." |
| Batas | Data pribadi diblokir di klien sebelum request dibuat |

Output awal AI, prompt lengkap, dan catatan verifikasi ada di
[`docs/ai-log.md`](docs/ai-log.md).

## Tabel risiko dan mitigasi

| Risiko | Mitigasi yang terpasang | Bukti |
|---|---|---|
| Bocor data pengguna | NIK 16 digit, telepon Indonesia, dan email ditolak di klien sebelum dikirim; dialog izin sekali per sesi sebelum gambar keluar dari perangkat; system prompt melarang meminta data pribadi | `domain/chat.dart` (`findSensitiveData`), `chat_page.dart` (`_confirmImagePrivacy`), `test/chat_privacy_test.dart` |
| Biaya melonjak | Kuota 20 permintaan/hari yang disimpan per tanggal + cache jawaban per pertanyaan | `data/ai_quota.dart`, `chat_controller.dart`, `test/ai_quota_test.dart` |
| API error / down | Rantai model (`gemini-3.8-flash` → `gemini-3.6-flash` → `gemini-3.1-flash-lite`) saat 429/5xx, pesan ramah, tombol "Coba lagi", fallback ke data lokal | `gemini_ai_service.dart`, `chat_controller.dart` |
| Respons tidak relevan | System prompt membatasi topik dan panjang; jawaban AI tidak pernah menggantikan daftar pengumuman resmi di Beranda | `gemini_ai_service.dart` (`systemPrompt`) |
| API key bocor | Key di `FlutterSecureStorage`, dikirim lewat header `x-goog-api-key` (bukan query string) | `gemini_ai_service.dart` |

Rincian per risiko, termasuk yang belum dikerjakan, ada di
[`docs/privasi-biaya.md`](docs/privasi-biaya.md).

## Fallback

1. Model utama penuh (429/5xx) → model berikutnya dicoba otomatis, hanya selama belum ada potongan jawaban yang tampil.
2. Semua model gagal → teks dijawab dari data pengumuman lokal, pengguna diberi notice bahwa mode offline dipakai.
3. Data lokal juga gagal → pesan "Layanan AI dan data lokal tidak tersedia" + tombol "Coba lagi".
4. Gambar → tidak ada mode offline (AI tidak bisa membaca gambar tanpa server), jadi muncul pesan ramah + "Coba lagi" yang mengirim ulang gambar yang sama.
5. Kuota harian habis → API tidak dipanggil; teks dari data lokal, gambar ditolak dengan pesan kuota.

## Cara menjalankan

```bash
cd 10-week-10-ai-feature-integration/campus_notify
flutter pub get
flutter run
```

1. Ambil API key Gemini dari <https://aistudio.google.com/apikey>.
2. Buka app → ikon robot di Beranda → ikon 🔑 di AppBar chat → tempel key → simpan.
3. Tanya lewat kolom chat, atau tekan ikon gambar untuk OCR / "Jelaskan gambar".

Catatan: `INTERNET` sudah ditambahkan ke `android/app/src/main/AndroidManifest.xml`
(template Flutter hanya mendeklarasikannya di manifest debug, sehingga build
release tidak bisa menghubungi API).

## Hasil yang dicapai

Uji manual di HP fisik (9 screenshot di [`screenshots/`](screenshots)):

- chat teks menjawab dengan streaming;
- OCR membacakan teks lembar soal dengan nomor dan pilihan jawaban utuh, dan membaca daftar isi modul codelab;
- image understanding mendeskripsikan gambar dalam 2 kalimat (lembar soal, foto meja kerja);
- pesan berisi NIK ditolak sebelum dikirim;
- dialog izin muncul sebelum gambar dikirim;
- HTTP 503 dan `receiveTimeout` ditangani: pindah model otomatis, dan kalau semua gagal muncul satu baris pesan + "Coba lagi".

### Bukti mesin

`flutter analyze lib test` di dalam `campus_notify/`:

```
Analyzing 2 items...
No issues found! (ran in 124.0s)
```

`flutter test`:

```
00:07 +50: All tests passed!
```

### Screenshots

| File | Isi |
|---|---|
| `01-home-tombol-ai.jpg` | Beranda dengan tombol AI di AppBar |
| `02-chat-kosong.jpg` | Keadaan kosong halaman chat |
| `03-chat-jawaban-teks.jpg` | Jawaban AI untuk pertanyaan teks |
| `04-tolak-nik.jpg` | Notice penolakan pesan berisi NIK |
| `05-error-503.jpg` | Error 503 dari provider |
| `06-ocr-soal.jpg` | Hasil OCR lembar soal |
| `07-jelaskan-gambar-coba-lagi.jpg` | "Jelaskan gambar": 503 lalu berhasil setelah "Coba lagi" |
| `08-izin-privasi-gambar.jpg` | Dialog izin sebelum gambar dikirim |
| `09-ocr-dan-jelaskan-gambar.jpg` | OCR daftar isi modul + "Jelaskan gambar" pada foto meja kerja, keduanya berhasil tanpa error |

## Refleksi

**1. Fitur AI mana yang saya integrasikan dan mengapa?**
Chat asisten kampus dengan Gemini, ditambah OCR dan image understanding karena
keduanya memakai jalur API yang sama (teks + gambar dalam satu request). Saya
memilih chat sebagai inti karena paling dekat dengan kebutuhan mahasiswa —
mencari info pengumuman tanpa membuka banyak halaman — dan OCR karena saya
benar-benar membutuhkannya untuk memfoto lembar soal. Speech-to-Text saya
tinggalkan karena butuh plugin rekam native dan izin mikrofon yang tidak bisa
saya uji dengan baik.

**2. Bagaimana saya melindungi privasi pengguna saat memakai AI API?**
Tiga lapis. Pertama, di klien: regex menolak NIK 16 digit, nomor telepon
Indonesia, dan email sebelum request dibuat, jadi data itu tidak pernah keluar
dari perangkat. Kedua, untuk gambar: dialog peringatan muncul sekali per sesi
sebelum gambar dikirim ke Google, karena OCR foto KTM justru berisi data
pribadi yang tidak bisa difilter oleh regex teks. Ketiga, di sisi penyimpanan
dan pengiriman: API key disimpan di `FlutterSecureStorage` dan dikirim lewat
header `x-goog-api-key`, bukan query string, supaya tidak tercatat di log proxy.
System prompt juga melarang model meminta data pribadi.

**3. Fallback apa yang saya sediakan jika layanan AI error?**
Berlapis. Saat model utama penuh (429/5xx), model cadangan dicoba otomatis —
tetapi hanya selama belum ada potongan jawaban yang tampil, supaya jawaban tidak
terduplikasi. Kalau semua model gagal, pertanyaan teks dijawab dari data
pengumuman lokal dan pengguna diberi notice bahwa mode offline dipakai. Kalau
data lokal juga gagal, muncul pesan "Layanan AI dan data lokal tidak tersedia"
dengan tombol "Coba lagi". Khusus gambar tidak ada mode offline — AI tidak bisa
membaca gambar tanpa server — jadi pengguna mendapat pesan ramah dan tombol
yang mengirim ulang gambar yang sama. Saat kuota harian habis, API tidak
dipanggil sama sekali.

**4. Satu hal yang saya pelajari tentang UX fitur AI di mobile?**
Error dari penyedia layanan adalah bagian dari UX, bukan bug yang bisa
"diselesaikan" di kode. Selama pengerjaan, Gemini free tier beberapa kali
mengembalikan 503 "high demand" dan aplikasi saya sempat menampilkan pesan
teknis yang tidak berarti bagi pengguna. Yang membuatnya layak dipakai adalah
pesan yang menyebut penyebabnya dalam bahasa manusia, tombol "Coba lagi" yang
mengulang permintaan terakhir tanpa memilih ulang gambar, dan retry yang
sengaja manual — setiap percobaan memakan kuota harian, jadi retry otomatis
justru bisa menghabiskan jatah tanpa hasil. Saya juga belajar bahwa di jaringan
lambat, gambar harus dikompres dulu (`maxWidth: 1024`, `imageQuality: 70`);
tanpa itu unggahan 400 KB berakhir sebagai error koneksi yang membingungkan.

## Keterbatasan

- Kuota dihitung per perangkat, bukan per akun, karena aplikasi belum punya autentikasi.
- Cache jawaban hanya bertahan selama aplikasi berjalan (belum disimpan ke disk).
- Kualitas jawaban chat bergantung pada provider; saat 503, fitur AI tidak bisa dipakai dan hanya fallback lokal yang tersedia.
