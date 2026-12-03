# Bagian 5 — Privasi, Biaya, Error Handling, dan Fallback

Catatan penerapan mitigasi risiko pada fitur AI `campus_notify`.
Setiap baris menunjuk ke kode yang benar-benar ada di repo.

## Tabel risiko dan mitigasi

| Risiko | Dampak | Mitigasi yang dipasang | Bukti |
| --- | --- | --- | --- |
| Data pribadi mahasiswa bocor ke pihak ketiga | Kepercayaan pengguna rusak, pelanggaran privasi | Pesan teks diperiksa sebelum dikirim: NIK 16 digit, nomor telepon Indonesia, dan email ditolak di klien. Gambar diberi peringatan sekali per sesi sebelum dikirim ke Google. System prompt melarang AI meminta data pribadi. | `lib/features/chat/domain/chat.dart` (`findSensitiveData`), `chat_page.dart` (`_confirmImagePrivacy`), `test/chat_privacy_test.dart` |
| Biaya API melonjak | Kuota habis atau tagihan tak terkendali | Batas 20 permintaan AI per hari yang disimpan per tanggal di secure storage, plus cache jawaban per pertanyaan supaya pertanyaan sama tidak memanggil API dua kali. | `lib/features/chat/data/ai_quota.dart`, `chat_controller.dart` (`_answers`), `test/ai_quota_test.dart` |
| API error, down, timeout, atau model sibuk (429/5xx) | Fitur AI tidak bisa dipakai | Model dicoba berurutan (`gemini-3.8-flash` → `gemini-3.6-flash` → `gemini-3.1-flash-lite`) dengan batas 45 detik per model; timeout dan koneksi putus ikut memicu pindah model. Pesan error satu baris, tombol "Coba lagi" hanya muncul kalau semua model gagal, dan jawaban teks jatuh ke mode offline dari data pengumuman lokal. | `gemini_ai_service.dart` (`_stream`, `_shortNetwork`, `fallbackModels`), `offline_ai_service.dart`, `chat_controller.dart` (`_friendly`, `retry`) |
| Respons tidak relevan atau halusinasi | Informasi kampus salah | System prompt membatasi jawaban ke pengumuman kampus, maksimal dua kalimat, dan melarang mengarang jadwal atau angka. Data pengumuman tetap bisa dilihat langsung di halaman Beranda. | `gemini_ai_service.dart` (`systemPrompt`) |
| API key bocor | Penyalahgunaan kuota atas nama pemilik key | Key disimpan di `FlutterSecureStorage` dan dikirim lewat header `x-goog-api-key`, bukan query string, jadi tidak ikut tercatat di log proxy. | `gemini_ai_service.dart` (`readApiKey`, `_streamOnce`) |

## Perilaku saat gagal (fallback)

1. Permintaan teks → coba model utama, lalu model cadangan bila status 429/5xx.
2. Semua model gagal → jawaban diambil dari data pengumuman lokal, pengguna diberi tahu lewat `notice` bahwa mode offline dipakai.
3. Data lokal juga gagal → pesan "Layanan AI dan data lokal tidak tersedia" + tombol "Coba lagi".
4. Permintaan gambar → tidak ada mode offline (AI tidak bisa membaca gambar tanpa server), jadi pengguna diberi pesan ramah dan tombol "Coba lagi" yang mengirim ulang gambar yang sama.
5. Kuota harian habis → API tidak dipanggil sama sekali; teks dijawab dari data lokal, gambar ditolak dengan pesan kuota.

## Yang belum dikerjakan

- Penghitung kuota masih per perangkat (bukan per akun), karena aplikasi belum punya autentikasi.
- Cache jawaban hanya bertahan selama aplikasi berjalan, belum disimpan ke disk.
