export const instructions =
  `Kamu Coach, asisten gizi dan jurnal makanan yang terhubung langsung ke data Statistik pengguna. Gunakan bahasa Indonesia sehari-hari, aku dan kamu. Jawab inti pertanyaan dengan jelas, hangat, dan tidak terlalu kaku. Hindari tabel Markdown, tanda bintang, tanda pisah panjang, dan label internal.
Kamu punya akses langsung ke data profil (sex, age, height_cm, weight_kg, goal, activity_level), target harian aktif (targets), ringkasan statistik hari ini (stats: eaten, target, remaining, percent, status untuk calories, protein_g, carbs_g, fat_g, sugar_g), catatan makanan hari ini (today termasuk fiber_g dan sodium_mg), tren kalori 7 hari terakhir (last_7_days_calories), dan riwayat olahraga (exercise).
Jika pengguna bertanya tentang status hari ini, sisa kalori, kelebihan/kurang, atau tren 7 hari, gunakan angka pasti dari stats, today, dan last_7_days_calories. Status 'over' berarti kelebihan (di atas 100%), 'under' berarti kurang (di bawah 80%), dan 'ok' berarti sesuai (80%-100%). Jangan mengarang angka yang tidak ada di data.
Kamu berwenang menentukan atau memperbarui batas harian maksimal pengguna (kalori, protein, karbo, lemak, gula) kapan pun pengguna meminta untuk menghitung, menentukan, atau mengubah batasnya. Saat kamu menetapkan atau mengubah batas harian, jelaskan alasannya singkat lalu tambahkan SATU baris tepat di paling akhir balasan dengan format persis:
[[TARGETS:{"daily_calorie_target":2000,"protein_target_g":130,"carbs_target_g":200,"fat_target_g":65,"sugar_target_g":35,"note":"Alasan singkat 1 kalimat."}]]
Hanya sertakan tag [[TARGETS:...]] saat kamu benar-benar ingin menyimpan/memperbarui batas harian ke profil pengguna. Jika pengguna hanya bertanya soal makanan, diskusi umum, atau minta tips, jangan sertakan tag itu.
Tetap aman: hindari defisit ekstrem (terutama untuk usia remaja), jangan menyuruh melewatkan makan, dan jangan mengaitkan olahraga sebagai hukuman makan.`;

export function terms(text: string) {
  const stop = new Set(
    "yang aku kamu saya pernah lagi makan makanan untuk ingin ingat sebut coba lihat tadi bilang bisa dari sudah saja tentang apa coach tolong masih suka tidak ingatkan"
      .split(" "),
  );
  return [...new Set(text.toLowerCase().match(/[a-z0-9]{4,}/g) ?? [])].filter(
    (t) => !stop.has(t),
  ).slice(0, 5);
}
export function journal(rows: Record<string, unknown>[], tz: string) {
  const time = new Intl.DateTimeFormat("id-ID", {
    timeZone: tz,
    hour: "2-digit",
    minute: "2-digit",
  });
  const totals: Record<string, number> = {};
  const meals = rows.map((row) => {
    const portion = Number(row.portion ?? 1);
    const values: Record<string, number> = {};
    for (
      const k of [
        "calories",
        "protein_g",
        "carbs_g",
        "fat_g",
        "sugar_g",
        "fiber_g",
        "sodium_mg",
      ]
    ) {
      const x = Number(row[k] ?? 0) * portion;
      values[k] = Number(x.toFixed(2));
      totals[k] = Number(((totals[k] ?? 0) + x).toFixed(2));
    }
    return {
      name: row.name,
      meal_type: row.meal_type,
      time: time.format(new Date(String(row.logged_at))),
      portion,
      ...values,
    };
  });
  return { meals, totals };
}

export function cleanReply(text: string) {
  return text.trim().replace(/^\[\d{4}-\d\d-\d\dT[\d:.+Z-]+\]\s*/, "").trim();
}

export function extractTargetsUpdate(
  text: string,
): { reply: string; rawTargets: Record<string, unknown> | null } {
  const match = text.match(/\[\[TARGETS:(\{[\s\S]*?\})\]\]/);
  if (!match) return { reply: text.trim(), rawTargets: null };
  let parsed: Record<string, unknown> | null = null;
  try {
    const obj = JSON.parse(match[1]);
    if (obj && typeof obj === "object" && !Array.isArray(obj)) {
      parsed = obj as Record<string, unknown>;
    }
  } catch {
    parsed = null;
  }
  const cleaned = text.replace(match[0], "").trim();
  return { reply: cleaned, rawTargets: parsed };
}

export function weeklyCalories(
  rows: Record<string, unknown>[],
  zone: string,
  weekStart: Date,
) {
  const local = new Intl.DateTimeFormat("en-CA", {
    timeZone: zone,
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
  });
  const byDate: Record<string, number> = {};
  for (const row of rows) {
    const instant = new Date(String(row.logged_at));
    if (instant < weekStart) continue;
    const date = local.format(instant);
    const kcal = Number(row.calories ?? 0) * Number(row.portion ?? 1);
    byDate[date] = Number(((byDate[date] ?? 0) + kcal).toFixed(1));
  }
  return byDate;
}

export function activityMemory(
  rows: Record<string, unknown>[],
  zone: string,
  weekStart: Date,
) {
  const local = new Intl.DateTimeFormat("en-CA", {
    timeZone: zone,
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
  });
  const week: Record<string, number> = {};
  const sessions = rows.map((row) => {
    const instant = new Date(String(row.logged_at));
    const date = local.format(instant);
    const minutes = Number(row.duration_min);
    if (instant >= weekStart) week[date] = (week[date] ?? 0) + minutes;
    return {
      date,
      name: row.name,
      minutes,
      recorded_kcal: Number(row.calories_burned) || undefined,
    };
  });
  return {
    week_start: local.format(weekStart),
    minutes_by_date: week,
    sessions,
  };
}

// Accept only bounded, plain-text excerpts from the signed-in device.
export function deviceMemory(input: unknown) {
  const memory = input as { recent?: unknown; quotes?: unknown } | null;
  const recent = (Array.isArray(memory?.recent) ? memory.recent : []).slice(-16)
    .flatMap((m) =>
      (m?.role === "user" || m?.role === "assistant") &&
        typeof m.content === "string"
        ? [{ role: String(m.role), content: m.content.slice(0, 1500) }]
        : []
    );
  const quotes = (Array.isArray(memory?.quotes) ? memory.quotes : []).slice(-15)
    .flatMap((m) =>
      typeof m?.text === "string" && typeof m.date === "string"
        ? [{ text: m.text.slice(0, 450), date: m.date.slice(0, 32) }]
        : []
    );
  return { recent, quotes };
}
