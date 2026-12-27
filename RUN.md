# Menjalankan Food Analyzer

App ini butuh dua credentials milik kamu untuk tes live (foto → AI, chat → balasan).
Keduanya tidak bisa dibuat otomatis — butuh akun kamu.

## 1. Supabase (backend + auth + DB)

1. Buat project gratis di <https://supabase.com> → salin **Project URL**, **anon key**, dan **service role key**.
2. Jalankan migrasi (SQL) di SQL Editor, berurutan:
   - `supabase/migrations/0001_init.sql`
   - `supabase/migrations/0002_phase2.sql`
3. Deploy Edge Functions:
   ```bash
   supabase functions deploy analyze --no-verify-jwt=false
   supabase functions deploy chat --no-verify-jwt=false
   ```
4. Set secrets Edge Function:
   ```bash
   supabase secrets set MIMO_API_KEY=sk-... SUPABASE_SERVICE_ROLE_KEY=eyJ...
   # opsional: MIMO_BASE_URL, MIMO_MODEL (default sudah benar)
   ```

## 2. MiMo pay-as-you-go (AI)

- Ambil API key format `sk-...` di <https://mimo.mi.com> (paket **pay-as-you-go**, BUKAN Token Plan).
- Masukkan sebagai `MIMO_API_KEY` di langkah 4 di atas.

> **Penting:** Token Plan dilarang untuk app backend (ToS Xiaomi). Wajib pay-as-you-go.

## 3. Jalankan app

```bash
cd app
flutter pub get
flutter run \
  --dart-define=SUPABASE_URL=https://<project-id>.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=<anon-key>
```

Butuh device/emulator + Developer Mode Windows aktif (untuk plugin native):
`start ms-settings:developers`

## 4. Verifikasi (tanpa credentials)

```bash
cd app
flutter analyze    # harus: No issues found
flutter test       # harus: semua pass
```

```bash
deno check supabase/functions/analyze/index.ts supabase/functions/chat/index.ts
```

## Alur tes live yang disarankan

1. Daftar / login.
2. Isi Profil → target kalori terhitung otomatis.
3. Chat → kirim foto makanan → kartu nutrisi muncul → koreksi porsi → Simpan.
4. Buka Chart → kalori hari ini naik sesuai porsi tersimpan.
5. Chat → tanya "hari ini berapa?" → AI jawab dengan angka dari log.
6. Tab Aktivitas → catat air & olahraga.
7. Scan barcode / input manual dari tombol `+` di chat.
