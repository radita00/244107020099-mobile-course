# AI Log — Week 10 (Integrasi Fitur AI)

Catatan prompt dan output AI untuk fitur `campus_notify`. Semua prompt di bawah
diambil langsung dari kode yang berjalan, bukan ditulis ulang dari ingatan.

## 1. Prompt sistem

Didefinisikan di `campus_notify/lib/features/chat/data/gemini_ai_service.dart`
(`GeminiAiService.systemPrompt`) dan dikirim sebagai `system_instruction` pada
setiap permintaan:

```
Kamu asisten kampus yang ramah. Jawab dalam Bahasa Indonesia, maksimal 2 kalimat.
Jangan meminta atau mengulang data pribadi pengguna (NIK, nomor telepon, alamat, email).
```

Alasan tiap batasan:

| Bagian prompt | Alasan |
|---|---|
| "Bahasa Indonesia" | Pengguna mahasiswa Indonesia, jawaban Inggris tidak terpakai |
| "maksimal 2 kalimat" | Layar HP sempit; jawaban panjang memaksa scroll dan sulit dipindai |
| "Jangan meminta atau mengulang data pribadi" | Data pribadi yang dikirim ke pihak ketiga tidak bisa ditarik kembali |

## 2. User prompt teks

Input dari kolom chat, dikirim apa adanya setelah di-trim. Contoh yang saya
pakai saat uji manual:

```
ada pengumuman apa?
```

Output awal AI (verbatim, terlihat pada `screenshots/Screenshot_2026-12-02-21-52-49-38_*.jpg`):

```
Halo! Saat ini ada pengumuman mengenai jadwal pengisian KRS dan informasi beasiswa terbaru untuk semester depan.

Kamu bisa langsung mengecek detail lengkapnya melalui portal akademik resmi kampus, ya!
```

Catatan verifikasi: jawaban ini **tidak** menyebut data lokal aplikasi
(perkuliahan, ujian, jadwal kuliah, seminar). Artinya model menjawab dari
pengetahuannya sendiri, bukan dari data pengumuman. Saya tidak mengubah prompt
untuk memaksa grounding karena data pengumuman di aplikasi contoh masih statis;
sebagai gantinya jawaban AI selalu ditampilkan bersama akses langsung ke daftar
pengumuman di Beranda, dan batas "maksimal 2 kalimat" membuat klaim panjang
seperti jadwal rinci tidak muncul.

## 3. User prompt OCR

Prompt per tugas ada di `ImageTask` (`lib/features/chat/domain/chat.dart`):

```
Ekstrak semua teks yang terlihat pada gambar ini. Kembalikan teks apa adanya,
tanpa komentar tambahan.
```

Gambar: foto lembar soal ujian (2 halaman, bagian akhir).

Output awal AI (verbatim, `screenshots/Screenshot_2026-12-02-22-49-36-92_*.jpg`):

```
29. Pada template matching OpenCV, nilai
kecocokan terbaik untuk metode TM_SQDIFF
ditunjukkan oleh nilai ...
A. Paling dekat dengan nilai 255
B. Tidak dapat dibandingkan antarposisi
C. Sama dengan nol untuk semua lokasi
D. Paling kecil
E. Paling besar

30. Diketahui sebuah citra biner memiliki 20
piksel objek. Setelah dilakukan operasi
opening, jumlah piksel objek menjadi 14. Jika
transformasi top-hat didefinisikan sebagai
selisih citra asli dengan hasil opening,
berapa jumlah piksel yang dihasilkan oleh
transformasi top-hat?
A. 4 piksel
B. 6 piksel
C. 14 piksel
D. 20 piksel
```

Verifikasi manual: saya bandingkan dengan foto aslinya. Nomor soal, pilihan
jawaban, dan angka (20 piksel, 14 piksel) cocok. Prompt "tanpa komentar
tambahan" bekerja: tidak ada kalimat pengantar atau penutup, jadi hasilnya bisa
langsung dibaca.

## 4. User prompt image understanding

```
Jelaskan isi gambar ini dalam Bahasa Indonesia, maksimal 2 kalimat.
```

Output awal AI (verbatim, `screenshots/Screenshot_2026-12-02-22-53-46-65_*.jpg`):

```
Gambar tersebut berisi lembar soal pilihan ganda mengenai mata kuliah pengolahan citra digital atau visi komputer. Soal-soal tersebut membahas topik teknis seperti template matching, deteksi tepi, dan operasi morfologi citra.
```

Verifikasi: dua kalimat, sesuai batas. AI menyebut topik yang memang ada di
lembar soal (template matching, morfologi) dan tidak menjawab soalnya — sesuai
perilaku yang saya inginkan untuk gambar soal ujian.

## 5. Output gagal yang ikut tercatat

Pada percobaan pertama untuk gambar yang sama, model mengembalikan HTTP 503
(`This model is currently experiencing high demand`). Pesan yang tampil saat itu
masih panjang:

```
Gambar gagal diproses: layanan AI sedang sibuk, coba lagi beberapa saat
```

Setelah saya rapikan, pesan yang tampil hanya satu baris pendek dan detail
teknis (status HTTP, tipe error Dio) masuk ke `debugPrint`:

```
Gambar gagal diproses. Layanan AI sedang sibuk.
```

Timeout dan koneksi putus juga tidak lagi menghentikan percobaan: ketiga model
dicoba otomatis (45 detik per model), jadi pengguna tidak perlu menekan tombol
apa pun untuk mendapatkan hasil. Tombol "Coba lagi" hanya muncul kalau ketiga
model gagal.

## 6. Yang saya ubah dari saran AI

| Saran awal | Yang saya pakai | Alasan |
|---|---|---|
| `http` + `?key=<API_KEY>` di URL | `dio` yang sudah ada + header `x-goog-api-key` | Key di query string ikut tercatat di log proxy; `http` menambah dependensi yang tidak perlu |
| `lib/ai/ai_service.dart` | `lib/features/chat/{domain,data,presentation}` | Mengikuti struktur Clean Architecture Minggu 7, bukan pulau baru di luar layer |
| `gemini-pro` (contoh codelab) | `gemini-3.8-flash` + rantai fallback | `gemini-pro` sudah pensiun; id model harus dicek ke dokumentasi resmi |
| Retry otomatis saat 503 | Tombol "Coba lagi" manual | Tiap percobaan memakan kuota harian; retry otomatis bisa menghabiskan kuota tanpa hasil |
