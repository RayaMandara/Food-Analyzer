# API — Food Analyzer

Kontrak endpoint backend (Supabase Edge Functions). Pendamping [PRD](PRD.md), [Arsitektur](ARCHITECTURE.md), [Data Model](DATA-MODEL.md).

Semua endpoint:
- Auth: header `Authorization: <JWT Supabase>`.
- Base URL: `https://<project-id>.supabase.co/functions/v1/`
- Response: JSON.
- **Belum ada rate limit di MVP** (personal use) — wajib ditambahkan sebelum launch publik.

---

## 1. `POST /analyze` — PREVIEW (belum simpan)

Analisis foto makanan → estimasi nutrisi. **Tidak menulis ke `meals`** — hasilnya preview sampai user konfirmasi (lihat `POST /meals`).

**Request:**
```json
{
  "image_base64": "iVBORw0KGgo...",
  "mime_type": "image/jpeg"
}
```

**Response `200`:**
```json
{
  "name": "Nasi goreng",
  "portion_estimate": 1,
  "calories": 530,
  "protein_g": 15,
  "carbs_g": 68,
  "fat_g": 20,
  "fiber_g": 3,
  "sugar_g": 4,
  "sodium_mg": 900,
  "photo_url": "https://.../user123/meal-abc.jpg",
  "coach_note": "Nasi goreng ~530 kkal. Lumayan, tinggal 760 kkal buat sisa hari."
}
```

**Catatan:**
- Foto sudah diupload ke Storage private sebelum dipanggil; `photo_url` dikembalikan untuk disimpan saat save.
- Nilai nutrisi = **per 1 porsi** (basis). User boleh koreksi `portion` di client sebelum save.
- `coach_note` = satu kalimat saran coach, dihasilkan MiMo bersama analisis.

---

## 2. `POST /meals` — SIMPAN (konfirmasi)

Tulis makanan ke log setelah user puas dengan preview.

**Request:**
```json
{
  "name": "Nasi goreng",
  "meal_type": "lunch",
  "portion": 1.5,
  "portion_note": "1,5 porsi",
  "photo_url": "https://.../user123/meal-abc.jpg",
  "calories": 530,
  "protein_g": 15,
  "carbs_g": 68,
  "fat_g": 20,
  "fiber_g": 3,
  "sugar_g": 4,
  "sodium_mg": 900,
  "source": "ai_photo"
}
```

> `calories` dsb. yang dikirim = **basis per 1 porsi**. Total harian dihitung `basis × portion` saat query.

**Response `201`:** objek meal lengkap (termasuk `id`, `logged_at`).

---

## 3. `POST /chat` — chat + memori

Kirim pesan ke AI coach, lengkap konteks (memori).

**Request:**
```json
{
  "text": "hari ini udah berapa kalori?",
  "image_base64": null,
  "mime_type": null
}
```

**Response `200`:**
```json
{
  "reply": "Hari ini kamu udah 1240 kkal dari target 2000. Sisa 760 kkal...",
  "user_message_id": "uuid",
  "assistant_message_id": "uuid"
}
```

**Konteks yang dikirim ke MiMo (dibangun di dalam function):**
1. Profil + target user (`profiles`).
2. Ringkasan hari ini = `SUM(basis × portion)` (timezone profil).
3. Riwayat chat 20 pesan terakhir (`chat_messages`).
4. System prompt: peran coach + format jawaban.

**Catatan foto di chat:** kirim foto → panggil `/analyze` dulu (preview), tampilkan kartu, baru simpan via `/meals`. Alurnya sama dengan analisis dari chat — tidak ada jalur terpisah.

---

## 4. `GET /today` — ringkasan untuk Chart

**Response `200`:**
```json
{
  "date": "2026-12-27",
  "timezone": "Asia/Jakarta",
  "totals": {
    "calories": 1240,
    "protein_g": 85,
    "carbs_g": 140,
    "fat_g": 45
  },
  "targets": {
    "calories": 2000,
    "protein_g": 120,
    "carbs_g": 250,
    "fat_g": 67
  },
  "by_meal_type": [
    { "meal_type": "breakfast", "calories": 320 },
    { "meal_type": "lunch",     "calories": 530 },
    { "meal_type": "dinner",    "calories": 390 }
  ],
  "meals": [ { "...meal object..." } ]
}
```

`totals` sudah `SUM(basis × portion)`, dihitung pada timezone profil user.

---

## 5. `PATCH /meals/:id` — koreksi porsi

**Hanya `portion` (dan field non-nutrisi) yang diubah.** Kolom nutrisi (basis) tidak disentuh → tidak ada pengalian ganda.

**Request:**
```json
{ "portion": 1.5 }
```

**Response `200`:** objek meal. `total_calories` (basis × portion) bisa disertakan untuk preview client.

---

## 6. `DELETE /meals/:id`

Hapus makanan dari log (dan hapus `photo_url` terkait dari Storage).

**Response:** `204 No Content`.

---

## 7. `GET|PUT /profile`

**PUT body:**
```json
{
  "weight_kg": 70,
  "height_cm": 170,
  "birth_date": "1995-05-01",
  "sex": "male",
  "activity_level": "moderate",
  "goal": "lose_weight",
  "timezone": "Asia/Jakarta",
  "target_source": "auto",
  "daily_calorie_target": null,
  "protein_target_g": null,
  "carbs_target_g": null,
  "fat_target_g": null
}
```

**Response `200`:** objek profile lengkap + target.

- `target_source = "auto"` → target dihitung dari data diri (BMR × aktivitas × goal).
- `target_source = "manual"` → pakai `daily_calorie_target` & target makro yang dikirim user.

---

## 8. Auth (Supabase Auth)

Pakai SDK Supabase — **email + password** saja di MVP:
- `signUp(email, password)`
- `signIn(email, password)`
- `getSession()` → JWT untuk semua endpoint di atas.

OAuth/Google menyusul setelah MVP.

---

## Ringkas

| Endpoint | Method | Fungsi |
|----------|--------|--------|
| `/analyze` | POST | foto → preview nutrisi (**belum simpan**) |
| `/meals` | POST | simpan makanan (konfirmasi) |
| `/chat` | POST | pesan + konteks → balasan coach |
| `/today` | GET | ringkasan hari ini (chart) |
| `/meals/:id` | PATCH | koreksi porsi |
| `/meals/:id` | DELETE | hapus makanan |
| `/profile` | GET/PUT | profil & target (auto/manual) |
