export type IntakeStatus = "unset" | "under" | "ok" | "over";

export interface TargetInput {
  goal: string;
  sex: string;
  birth_date: string;
  height_cm: number;
  weight_kg: number;
  activity_level: string;
}

export interface DailyTargets {
  daily_calorie_target: number;
  protein_target_g: number;
  carbs_target_g: number;
  fat_target_g: number;
  sugar_target_g: number;
}

const ACTIVITY_FACTORS: Record<string, number> = {
  sedentary: 1.2,
  light: 1.375,
  moderate: 1.55,
  active: 1.725,
  very_active: 1.9,
};

const VALID_GOALS = new Set([
  "regular",
  "variety",
  "fitness",
  "lose_weight",
  "maintain",
  "gain_muscle",
]);

export function ageFromBirthDate(
  birthDate: string,
  now = new Date(),
): number | null {
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(birthDate.trim());
  if (!m) return null;
  const y = Number(m[1]);
  const mo = Number(m[2]);
  const d = Number(m[3]);
  const check = new Date(Date.UTC(y, mo - 1, d));
  if (
    check.getUTCFullYear() !== y ||
    check.getUTCMonth() !== mo - 1 ||
    check.getUTCDate() !== d
  ) {
    return null;
  }
  let age = now.getUTCFullYear() - y;
  const curMonth = now.getUTCMonth() + 1;
  const curDay = now.getUTCDate();
  if (curMonth < mo || (curMonth === mo && curDay < d)) age--;
  return age >= 5 && age <= 120 ? age : null;
}

export function validateTargetInput(raw: unknown): TargetInput | null {
  if (!raw || typeof raw !== "object") return null;
  const r = raw as Record<string, unknown>;
  const height = Number(r.height_cm);
  const weight = Number(r.weight_kg);
  const birthDate = typeof r.birth_date === "string" ? r.birth_date : "";
  const sex = r.sex === "female" ? "female" : r.sex === "male" ? "male" : "";
  const activity = typeof r.activity_level === "string" &&
      ACTIVITY_FACTORS[r.activity_level]
    ? r.activity_level
    : "sedentary";
  const goal = typeof r.goal === "string" && VALID_GOALS.has(r.goal)
    ? r.goal
    : "maintain";
  if (
    !sex ||
    !ageFromBirthDate(birthDate) ||
    !Number.isFinite(height) ||
    height < 80 ||
    height > 260 ||
    !Number.isFinite(weight) ||
    weight < 20 ||
    weight > 350
  ) {
    return null;
  }
  return {
    goal,
    sex,
    birth_date: birthDate,
    height_cm: height,
    weight_kg: weight,
    activity_level: activity,
  };
}

function clamp(n: number, min: number, max: number): number {
  return Math.min(max, Math.max(min, n));
}

function computeEnergy(input: TargetInput, now = new Date()) {
  const age = ageFromBirthDate(input.birth_date, now) ?? 25;
  const base = 10 * input.weight_kg + 6.25 * input.height_cm - 5 * age;
  const bmr = input.sex === "female" ? base - 161 : base + 5;
  const tdee = bmr * (ACTIVITY_FACTORS[input.activity_level] ?? 1.2);
  return { age, bmr, tdee };
}

export function baselineTargets(
  input: TargetInput,
  now = new Date(),
): DailyTargets {
  const { tdee } = computeEnergy(input, now);
  const floor = input.sex === "female" ? 1200 : 1500;
  let calories = tdee;
  if (input.goal === "lose_weight") calories = tdee - 500;
  else if (input.goal === "gain_muscle") calories = tdee + 300;
  const roundedCal = Math.max(floor, Math.round(calories));
  return {
    daily_calorie_target: roundedCal,
    protein_target_g: Math.round(roundedCal * 0.3 / 4),
    carbs_target_g: Math.round(roundedCal * 0.4 / 4),
    fat_target_g: Math.round(roundedCal * 0.3 / 9),
    sugar_target_g: Math.round(clamp(roundedCal * 0.08 / 4, 20, 50)),
  };
}

export function clampTargets(
  raw: unknown,
  input: TargetInput,
  now = new Date(),
): { targets: DailyTargets; note: string; source: "ai" | "auto" } {
  const fallback = baselineTargets(input, now);
  if (!raw || typeof raw !== "object") {
    return {
      targets: fallback,
      note: "Dihitung dari rumus dasar karena respons Coach belum lengkap.",
      source: "auto",
    };
  }
  const r = raw as Record<string, unknown>;
  const cal = Number(r.daily_calorie_target);
  const pro = Number(r.protein_target_g);
  const carb = Number(r.carbs_target_g);
  const fat = Number(r.fat_target_g);
  const sugar = Number(r.sugar_target_g);
  if (![cal, pro, carb, fat, sugar].every((v) => Number.isFinite(v) && v > 0)) {
    return {
      targets: fallback,
      note: "Dihitung dari rumus dasar karena respons Coach belum lengkap.",
      source: "auto",
    };
  }

  const { tdee } = computeEnergy(input, now);
  const absFloor = input.sex === "female" ? 1200 : 1500;
  const minCal = Math.max(absFloor, Math.round(tdee * 0.65));
  const maxCal = Math.max(minCal, Math.round(tdee * 1.35));
  const minPro = Math.max(30, Math.round(input.weight_kg * 0.7));
  const maxPro = Math.min(350, Math.max(minPro, Math.round(input.weight_kg * 2.5)));
  const rawNote = typeof r.note === "string" ? r.note.trim() : "";

  return {
    targets: {
      daily_calorie_target: Math.round(clamp(cal, minCal, maxCal)),
      protein_target_g: Math.round(clamp(pro, minPro, maxPro)),
      carbs_target_g: Math.round(clamp(carb, 50, 700)),
      fat_target_g: Math.round(clamp(fat, 30, 200)),
      sugar_target_g: Math.round(clamp(sugar, 15, 75)),
    },
    note: rawNote.slice(0, 320) ||
      "Batas harian disesuaikan oleh Coach dari tujuan, usia, tinggi, berat, dan aktivitasmu.",
    source: "ai",
  };
}

export function intakeStatus(value: number, target: number): IntakeStatus {
  if (!Number.isFinite(target) || target <= 0) return "unset";
  if (value > target + 1e-9) return "over";
  if (value < target * 0.8 - 1e-9) return "under";
  return "ok";
}

export function buildStatuses(
  totals: Record<string, number>,
  targets: {
    calories: number;
    protein_g: number;
    carbs_g: number;
    fat_g: number;
    sugar_g: number;
  },
) {
  return {
    calories: intakeStatus(totals.calories ?? 0, targets.calories),
    protein_g: intakeStatus(totals.protein_g ?? 0, targets.protein_g),
    carbs_g: intakeStatus(totals.carbs_g ?? 0, targets.carbs_g),
    fat_g: intakeStatus(totals.fat_g ?? 0, targets.fat_g),
    sugar_g: intakeStatus(totals.sugar_g ?? 0, targets.sugar_g),
  };
}

export const targetSystemPrompt =
  "Kamu Coach gizi di Food Analyzer. Tugasmu menentukan batas harian aman dan realistis untuk satu pengguna berdasarkan tujuan, jenis kelamin, usia, tinggi badan (cm), berat badan (kg), dan tingkat aktivitas. " +
  "Gunakan prinsip Mifflin-St Jeor dan pedoman gizi seimbang (gula tambahan maksimal sekitar 5-10% energi, aman di kisaran 20-50 g). Untuk usia remaja (di bawah 20 tahun), hindari defisit ekstrem. " +
  'Balas HANYA satu objek JSON valid tanpa markdown dengan kunci persis: {"daily_calorie_target":number,"protein_target_g":number,"carbs_target_g":number,"fat_target_g":number,"sugar_target_g":number,"note":string}. ' +
  "note berisi 1-2 kalimat singkat bahasa Indonesia sehari-hari tanpa tanda pisah panjang (em dash), menjelaskan dasar batas tersebut.";
