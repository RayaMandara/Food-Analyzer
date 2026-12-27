# Data Model — Food Analyzer

Skema database (Supabase Postgres). Pendamping [PRD](PRD.md) & [Arsitektur](ARCHITECTURE.md).

## Entity Relationship (ringkas)

```
users (auth) ──< profiles     1:1
users (auth) ──< meals        1:N
users (auth) ──< chat_messages 1:N
```

Semua tabel punya `user_id` + **Row Level Security** supaya user hanya lihat data sendiri.

## 1. `profiles`

Data diri & target nutrisi. Satu baris per user.

| Kolom | Tipe | Keterangan |
|-------|------|------------|
| `user_id` | uuid PK, FK → auth.users | |
| `display_name` | text | nama tampilan |
| `timezone` | text | zona waktu user, default `Asia/Jakarta` — dipakai buat boundary "hari ini" |
| `sex` | text | `male` / `female` |
| `birth_date` | date | untuk hitung usia |
| `height_cm` | numeric | tinggi (cm) |
| `weight_kg` | numeric | berat (kg) |
| `activity_level` | text | `sedentary` / `light` / `moderate` / `active` / `very_active` |
| `goal` | text | `lose_weight` / `maintain` / `gain_muscle` |
| `daily_calorie_target` | int | target kalori (bisa auto atau manual) |
| `protein_target_g` | numeric | target protein |
| `carbs_target_g` | numeric | target karbo |
| `fat_target_g` | numeric | target lemak |
| `target_source` | text | `auto` / `manual` |
| `created_at`, `updated_at` | timestamptz | |

**Logika target otomatis (`target_source = 'auto'`):**
1. Hitung BMR (Mifflin-St Jeor) dari berat/tinggi/usia/jenis kelamin.
2. × faktor aktivitas = TDEE.
3. Sesuaikan goal: `lose_weight` → TDEE − 500; `maintain` → TDEE; `gain_muscle` → TDEE + 300.
4. Split makro: protein ~30%, karbo ~40%, lemak ~30% (bisa disesuaikan).

## 2. `meals`

Satu baris per makanan yang dicatat (hasil analisis foto atau manual).

| Kolom | Tipe | Keterangan |
|-------|------|------------|
| `id` | uuid PK | |
| `user_id` | uuid FK → auth.users | |
| `logged_at` | timestamptz | waktu dicatat (default now) |
| `meal_type` | text | `breakfast` / `lunch` / `dinner` / `snack` |
| `name` | text | nama makanan (dari AI/user) |
| `portion` | numeric | pengali porsi (default 1, bisa dikoreksi user) |
| `portion_note` | text | catatan porsi, mis. "1,5 porsi" |
| `photo_url` | text | foto tersimpan di Storage private |
| `source` | text | `ai_photo` / `manual` |
| `calories` | numeric | kkal **per 1 porsi** (basis dari AI) |
| `protein_g` | numeric | gram per 1 porsi (basis) |
| `carbs_g` | numeric | gram |
| `fat_g` | numeric | gram |
| `fiber_g` | numeric | gram |
| `sugar_g` | numeric | gram |
| `sodium_mg` | numeric | mg |
| `created_at` | timestamptz | |

**Model porsi (anti dobel):**
- Kolom nutrisi = **nilai per 1 porsi** (basis dari AI). Nilai ini **tidak pernah diubah** saat koreksi.
- `portion` = pengali (default 1). User ubah ini saja.
- **Total 1 makanan** = basis × `portion`.
- Contoh: basis 530 kkal, user koreksi ke 1,5 → total = 795 kkal. Gak ada pengalian ganda ke kolom tersimpan.

**Total hari ini:** dihitung via query `SUM(basis × portion)` where tanggal hari ini (pakai timezone profil), tidak disimpan terpisah — sumber kebenaran tetap `meals`.

## 3. `chat_messages`

Riwayat chat, dipakai untuk memori konteks.

| Kolom | Tipe | Keterangan |
|-------|------|-----------|
| `id` | uuid PK | |
| `user_id` | uuid FK → auth.users | |
| `role` | text | `user` / `assistant` |
| `content` | text | isi pesan |
| `meal_id` | uuid FK → meals, nullable | link ke makanan, kalau pesan ini kartu analisis |
| `created_at` | timestamptz | |

**Riwayat chat terakhir** (untuk konteks AI): `SELECT ... WHERE user_id = ? ORDER BY created_at DESC LIMIT 20` → dibalik urutannya sebelum dikirim ke MiMo.

## 4. Ringkasan "Hari Ini" (dihitung, bukan tabel)

Query turunan untuk halaman Chart:

```sql
-- total hari ini (timezone-aware, total = basis × portion)
SELECT
  COALESCE(SUM(calories * portion), 0)      AS total_calories,
  COALESCE(SUM(protein_g * portion), 0)     AS total_protein,
  COALESCE(SUM(carbs_g * portion), 0)       AS total_carbs,
  COALESCE(SUM(fat_g * portion), 0)         AS total_fat
FROM meals
WHERE user_id = :uid
  AND (logged_at AT TIME ZONE :tz)::date = (now() AT TIME ZONE :tz)::date;
  -- :tz = timezone dari profil user, mis. 'Asia/Jakarta'

-- rincian per waktu makan
SELECT meal_type, SUM(calories * portion) AS calories
FROM meals
WHERE user_id = :uid
  AND (logged_at AT TIME ZONE :tz)::date = (now() AT TIME ZONE :tz)::date
GROUP BY meal_type;
```

## 5. Row Level Security (wajib)

Contoh kebijakan (berlaku untuk `meals`, `profiles`, `chat_messages`):

```sql
ALTER TABLE meals ENABLE ROW LEVEL SECURITY;

CREATE POLICY "user lihat data sendiri"
  ON meals FOR SELECT
  USING (auth.uid() = user_id);

CREATE POLICY "user tulis data sendiri"
  ON meals FOR INSERT
  WITH CHECK (auth.uid() = user_id);

CREATE POLICY "user ubah data sendiri"
  ON meals FOR UPDATE
  USING (auth.uid() = user_id);
```

Sama untuk `profiles` dan `chat_messages`.
