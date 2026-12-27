# Arsitektur — Food Analyzer

Dokumen teknis pendamping [PRD](PRD.md). Fokus: bagaimana app dibangun.

## 1. Stack

| Lapisan | Pilihan | Alasan |
|---------|---------|--------|
| Mobile | **Flutter** (Dart) | Satu codebase iOS + Android, kamera gampang |
| Backend | **Supabase** | Auth + Postgres + Edge Function (proxy MiMo) dalam satu |
| AI | **Xiaomi MiMo pay-as-you-go** | OpenAI-compatible, dukung input gambar (foto makanan) |
| Penyimpanan | Supabase Postgres | Log makan, chat, profil |

> **Penting:** MiMo **Token Plan dilarang** dipakai untuk app backend (melanggar ToS Xiaomi). App wajib pakai **pay-as-you-go** (`sk-xxxxx`, base URL `https://api.xiaomimimo.com/v1`).

## 2. Diagram Sistem

```
┌───────────────┐
│  Flutter App  │  (Chat / Chart / Profil)
│  iOS/Android  │
└──────┬────────┘
       │  HTTPS (JWT auth)
       ▼
┌───────────────────────────────────────┐
│           Supabase                    │
│  ┌────────────┐   ┌────────────────┐  │
│  │ Auth       │   │ Edge Function  │  │  ← pegang API key MiMo
│  │ (login)    │   │ /analyze       │  │     (tidak pernah ke app)
│  └────────────┘   │ /chat          │  │
│                   └───────┬────────┘  │
│  ┌────────────────────┐   │           │
│  │ Postgres           │   │           │
│  │ profiles, meals,   │   │           │
│  │ chat_messages      │   │           │
│  └────────────────────┘   │           │
└───────────────────────────┼───────────┘
                            ▼
                  ┌──────────────────┐
                  │  MiMo API        │
                  │  pay-as-you-go   │
                  │  (vision + chat) │
                  └──────────────────┘
```

## 3. Alur Data

### 3.1 Analisis foto
```
App kirim foto (base64)
  → foto diupload ke Supabase Storage (private, per user)
  → Edge Function /analyze
    → bangun prompt: "analisis nutrisi makanan ini, estimasi per porsi"
    → kirim ke MiMo (image_url base64)
    → terima JSON: { nama, kalori, protein, karbo, lemak, gula, serat, sodium, porsi }
  → balikin PREVIEW ke chat (BELUM simpan ke meals)
  → user koreksi porsi (opsional)
  → user konfirmasi "Simpan"
    → Edge Function POST /meals → tulis ke tabel meals (+ photo_url)
```

### 3.2 Chat + memori
```
App kirim pesan (teks, atau foto+teks)
  → Edge Function /chat
    → KUMPULKAN KONTEKS:
        - profil & target user
        - ringkasan hari ini (total kalori/makro)
        - riwayat chat terakhir (N pesan terakhir)
        - (opsional) ringkasan hari sebelumnya, kalau relevan
    → system prompt = konteks + peran coach
    → kirim ke MiMo
    → terima balasan
  → simpan pesan (user & assistant) ke chat_messages
  → balikin ke app
```

### 3.3 Chart "Hari Ini"
```
App minta /today
  → query meals WHERE user & tanggal hari ini
  → jumlahkan kalori & makro, pecah per waktu makan
  → balikin ringkasan → dirender sebagai chart
```

## 4. Integrasi MiMo

- **Base URL:** `https://api.xiaomimimo.com/v1` (OpenAI-compatible)
- **Auth:** header `api-key: $MIMO_API_KEY` (atau `Authorization: Bearer`)
- **Model:** `mimo-v2.6-flash` (default, hemat) — `mimo-v2.6-pro` opsional kalau butuh analisis lebih akurat.
- **Foto:** konten `image_url` dengan `data:{mime};base64,...`. Format: JPEG/PNG/WebP/GIF/BMP, maks 50 MB.
- **Chat:** `messages` biasa (system = konteks + peran coach).
- **Output nutrisi:** minta JSON terstruktur (`response_format` atau instruksi prompt) supaya gampang di-parse.

### Contoh permintaan analisis foto
```json
POST /v1/chat/completions
{
  "model": "mimo-v2.6-flash",
  "messages": [
    { "role": "system", "content": "Kamu analis nutrisi. Balas HANYA JSON: {nama, kalori, protein_g, karbo_g, fat_g, fiber_g, sugar_g, sodium_mg, porsi}." },
    { "role": "user", "content": [
      { "type": "image_url", "image_url": { "url": "data:image/jpeg;base64,..." } },
      { "type": "text", "text": "Analisis makanan ini." }
    ] }
  ]
}
```

## 5. Memori Kontekstual (bukan fine-tuning)

AI **tidak dilatih ulang**. "Memori" = konteks yang dikirim tiap request:

| Konteks | Sumber | Kapan dikirim |
|---------|--------|---------------|
| Profil & target | `profiles` | selalu |
| Ringkasan hari ini | `meals` (hari ini) | selalu |
| Riwayat chat terakhir | `chat_messages` (N terakhir) | selalu |
| Ringkasan hari sebelumnya | `meals` (kemarin) | kalau pertanyaan menyinggung "kemarin" / rentang waktu |

Ini bikin AI "inget" tanpa mengubah model.

## 6. Auth & Keamanan

- Login via Supabase Auth — **email + password** saja di MVP (OAuth/Google menyusul).
- Setiap request API disertai JWT; row-level security (RLS) di Postgres supaya user hanya baca/tulis datanya sendiri.
- **API key MiMo hanya hidup di Edge Function** — tidak pernah dikirim ke app, tidak ada di kode Flutter.
- **Foto disimpan** di Supabase Storage, bucket private per user.
- **Rate limit / usage cap ditunda** untuk MVP (personal use) — wajib sebelum launch publik.

## 7. Struktur Proyek (usulan)

```
Food-Analyzer/
├── docs/
│   ├── PRD.md
│   ├── ARCHITECTURE.md      ← dokumen ini
│   ├── DATA-MODEL.md
│   └── API.md
├── app/                     ← Flutter
│   └── lib/
│       ├── main.dart
│       ├── screens/         (chat, chart, profil)
│       ├── services/        (api, auth)
│       └── models/
└── supabase/
    ├── functions/           (analyze, chat, today)
    └── migrations/          (skema tabel)
```

## 8. Keputusan Teknis Ringkas

- **Backend:** Supabase (bukan Firebase/custom) — tercepat untuk solo dev.
- **Model MiMo:** flash (hemat), pro opsional.
- **Memori:** context injection per request (bukan training).
- **Chart MVP:** "Hari Ini" saja.
- **Penyimpanan foto:** YA — private storage Supabase (MVP sudah termasuk).
- **Auth:** email + password (OAuth menyusul).
- **Rate limit:** ditunda, wajib sebelum launch publik.
- **Alur simpan:** `/analyze` = preview, `POST /meals` = simpan (koreksi porsi dulu, baru save).
- **Porsi:** kolom nutrisi = nilai per 1 porsi (basis AI), `portion` dipisah, total = basis × portion (anti dobel).
- **Timezone:** disimpan di profil (default `Asia/Jakarta`), semua query "hari ini" pakai itu.
