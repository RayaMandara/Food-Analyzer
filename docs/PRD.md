# PRD — Food Analyzer (App Kalori & AI Coach)

## 1. Ringkasan

App mobile: user foto makanan → AI analisis nutrisi (kalori, protein, karbo, lemak, dll) → AI coach ngobrol kasih saran. User track kalori & makro harian vs target, lewat chat.

Bahasa UI: **Indonesia**.

## 2. Latar & Tujuan

- **Masalah:** catat kalori manual itu ribet, sering telat, sering nyerah di tengah jalan.
- **Solusi:** cukup foto → langsung kecatat, dan ada AI coach yang bisa diajak ngobrol soal progres.
- **Tujuan produk:** bikin tracking nutrisi terasa kayak chat biasa, bukan kayak ngisi spreadsheet.
- **Ukuran sukses:** user bisa analisis 1 makanan dalam < 30 detik, dan tahu posisi kalori hari ini tanpa buka hitungan manual.

## 3. Pengguna

- **Siapa:** siapa pun yang mau track nutrisi — umum, bukan cuma atlet.
- **Goal bisa diatur** di Profil: nurunin berat / naikin massa otot / maintenance (jaga berat).
- **Asumsi:** MVP dipakai sendiri dulu (personal), lalu dirilis ke publik. Tapi arsitektur (akun, backend, data per-user) sudah disiapkan sejak awal untuk jalur publik.

## 4. Cakupan

### MVP (fase 1) — yang dibangun dulu
1. **Chat-first** — layar utama adalah chat sama AI coach.
2. **Foto → analisis nutrisi** — kirim foto, AI balas kalori + makro.
3. **Koreksi porsi** — AI cuma estimasi, user bisa betulin angkanya sebelum simpan.
4. **Total harian vs target** — kalori & makro hari ini dihitung otomatis.
5. **Halaman Chart "Hari Ini"** — visual kalori vs target + split makro.
6. **Profil & target otomatis** — berat/tinggi/usia/aktivitas → hitung target kalori & makro.
7. **Memori kontekstual** — AI "inget" log & riwayat saat ditanya.

### Fase 2 (nanti, jangan dibangun dulu)
- Barcode makanan kemasan (API Open Food Facts, gratis).
- Tambah/cari makanan manual (cadangan kalau foto gagal).
- Catat air minum & olahraga (kalori terbakar).
- Grafik mingguan/bulanan.
- Pengingat catat makan.

### Di luar cakupan (jangan dibangun)
- Social feed, resep, meal plan otomatis, integrasi wearable.

## 5. Fitur MVP — rincian

### 5.1 Chat (layar utama)
- Kirim **foto** (kamera/galeri) atau **teks**.
- AI balas: analisis nutrisi (kalori, protein, karbo, lemak, gula, serat, sodium) + saran coach.
- Riwayat chat tersimpan, bisa di-scroll balik.
- User bisa tanya bebas: "hari ini berapa?", "aku boleh ngemil gak?".

### 5.2 Analisis foto
- Foto → backend → AI (MiMo, dukung input gambar) → estimasi nutrisi per porsi.
- Hasil ditampilkan sebagai kartu di chat (**preview — belum disimpan**).
- Foto disimpan ke Storage private (Supabase) sebagai riwayat.
- **Koreksi porsi:** user bisa ubah jumlah (mis. "1 porsi" → "1,5 porsi") sebelum disimpan; angka nutrisi ikut menyesuaikan.
- **Simpan:** user konfirmasi → makanan masuk log hari ini.

### 5.3 Total harian & target
- Semua makanan yang disimpan hari ini dijumlahkan.
- Dibandingkan target harian dari Profil.
- Tampil di halaman Chart.

### 5.4 Halaman Chart "Hari Ini"
- Kalori terpakai vs target (bar/progress).
- Split makro: protein, karbo, lemak (target vs aktual).
- Rincian per waktu makan (pagi/siang/malam/snack).

### 5.5 Profil & target
- Isi: berat, tinggi, usia, jenis kelamin, tingkat aktivitas, goal.
- Target kalori & makro dihitung otomatis (bisa diubah manual).
- Data ini juga dikirim ke AI biar saran coach nyambung.

### 5.6 Memori kontekstual
- App nyimpan log makan + riwayat chat di database.
- Tiap user ngobrol, app kirim konteks yang relevan ke AI: profil, target, ringkasan hari ini, riwayat chat terakhir.
- Efeknya AI "inget" — bisa jawab "kemarin aku berapa?" tanpa user jelasin ulang.
- **Catatan:** AI tidak "belajar" permanen; ini konteks yang dikirim tiap request.

## 6. Layar

| Layar | Isi |
|-------|-----|
| **Chat** (utama) | chat + tombol kirim foto/teks, riwayat |
| **Chart** | "Hari Ini": kalori vs target + makro + rincian makan |
| **Profil** | data diri + target, bisa edit |

Navigasi: tab bar bawah (Chat / Chart / Profil).

## 7. Alur Pengguna

### Setup awal
1. Daftar / login.
2. Isi Profil (berat, tinggi, usia, aktivitas, goal) → target terhitung.

### Analisis makanan
1. Buka Chat → kirim foto makanan.
2. AI balas kartu nutrisi + saran.
3. (Opsional) koreksi porsi.
4. Simpan → masuk log hari ini.

### Cek progress
1. Buka Chart → lihat kalori vs target, split makro.
2. Atau tanya langsung di Chat: "hari ini berapa?".

## 8. Kebutuhan Non-Fungsi

- **Multi-user:** tiap user punya akun & data terpisah (RLS). MVP dipakai sendiri dulu.
- **Rate limit / usage cap:** **ditunda** untuk MVP. Wajib ditambahkan sebelum launch publik (biaya & keamanan) — tanpa cap, script jahat bisa bikin tagihan pay-as-you-go membengkak.
- **Keamanan API key:** key MiMo TIDAK boleh ada di app; lewat backend proxy.
- **Privasi:** foto & data nutrisi hanya terlihat oleh user pemiliknya.
- **Performa:** respons AI (foto/teks) wajar, idealnya < 10 detik untuk foto.
- **Biaya:** pakai MiMo **pay-as-you-go** (bukan Token Plan — Token Plan dilarang untuk app backend).

## 9. Approaches (pilihan arsitektur backend)

Karena app publik, butuh backend. Tiga cara yang dipertimbangkan:

| Opsi | Kelebihan | Kekurangan |
|------|-----------|------------|
| **Supabase** (Auth + Postgres + Edge Function) ← **dipilih** | Auth + DB + proxy jadi satu, gratis di awal, SQL cocok buat data makanan/harian | Terikat vendor Supabase |
| Firebase (Auth + Firestore + Cloud Functions) | Mudah, real-time | NoSQL kurang pas buat data relasional, biaya bisa melonjak |
| Custom backend (Node + Postgres sendiri) | Kontrol penuh | Paling banyak kerjaan: deploy, security, auth dari nol |

**Keputusan: Supabase.** Alasan: paling cepat jadi untuk solo developer, auth + relasi data + proxy MiMo kepegang satu tempat. Bisa dipindah nanti kalau perlu.

## 10. Asumsi

- Target platform: iOS + Android (Flutter, satu codebase).
- Goal user umum, bisa diatur (bukan fokus satu niche).
- Chart di MVP = **"Hari Ini"** saja (mingguan menyusul fase 2).
- **MVP dipakai sendiri dulu (personal), publik menyusul.**
- **Foto disimpan** di Storage private (Supabase) sebagai riwayat.
- **Login: email + password** saja di MVP (OAuth/Google menyusul).
- **Rate limit / usage cap ditunda** — wajib sebelum launch publik.
- Belum ada rencana monetisasi di MVP (app gratis).
- Bahasa UI Indonesia.

## 11. Di Luar PRD ini

- Rencana implementasi detail (langkah coding) → dokumen plan terpisah, dibuat setelah PRD ini disetujui.
