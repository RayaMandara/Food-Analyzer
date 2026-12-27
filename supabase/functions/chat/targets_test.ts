import {
  ageFromBirthDate,
  baselineTargets,
  buildStatuses,
  clampTargets,
  intakeStatus,
  validateTargetInput,
} from "./targets.ts";

Deno.test("ageFromBirthDate computes exact calendar age", () => {
  const now = new Date("2026-12-27T00:00:00Z");
  if (ageFromBirthDate("2008-12-27", now) !== 18) throw Error("birthday");
  if (ageFromBirthDate("2008-12-28", now) !== 17) throw Error("day before");
  if (ageFromBirthDate("2008-02-30", now) !== null) throw Error("invalid date");
});

Deno.test("clampTargets enforces safe bounds and falls back on bad AI JSON", () => {
  const now = new Date("2026-12-27T00:00:00Z");
  const input = validateTargetInput({
    goal: "lose_weight",
    sex: "male",
    birth_date: "2008-01-01",
    height_cm: 170,
    weight_kg: 85,
    activity_level: "sedentary",
  });
  if (!input) throw Error("valid input rejected");

  const crazy = clampTargets({
    daily_calorie_target: 300,
    protein_target_g: 500,
    carbs_target_g: 10,
    fat_target_g: 5,
    sugar_target_g: 250,
    note: "Batas disesuaikan",
  }, input, now);
  if (
    crazy.source !== "ai" ||
    crazy.targets.daily_calorie_target < 1500 ||
    crazy.targets.protein_target_g > 213 ||
    crazy.targets.carbs_target_g < 50 ||
    crazy.targets.fat_target_g < 30 ||
    crazy.targets.sugar_target_g > 75
  ) {
    throw Error("clamp failed: " + JSON.stringify(crazy));
  }

  const bad = clampTargets({ daily_calorie_target: "oops" }, input, now);
  const base = baselineTargets(input, now);
  if (
    bad.source !== "auto" ||
    bad.targets.daily_calorie_target !== base.daily_calorie_target ||
    bad.targets.sugar_target_g !== base.sugar_target_g
  ) {
    throw Error("fallback failed");
  }
});

Deno.test("intakeStatus and buildStatuses classify under, ok, over, unset", () => {
  if (intakeStatus(100, 0) !== "unset") throw Error("unset");
  if (intakeStatus(79, 100) !== "under") throw Error("under");
  if (intakeStatus(80, 100) !== "ok") throw Error("ok low");
  if (intakeStatus(100, 100) !== "ok") throw Error("ok high");
  if (intakeStatus(101, 100) !== "over") throw Error("over");

  const st = buildStatuses(
    { calories: 2100, protein_g: 90, carbs_g: 180, fat_g: 55, sugar_g: 45 },
    { calories: 2000, protein_g: 120, carbs_g: 200, fat_g: 60, sugar_g: 35 },
  );
  if (
    st.calories !== "over" ||
    st.protein_g !== "under" ||
    st.carbs_g !== "ok" ||
    st.fat_g !== "ok" ||
    st.sugar_g !== "over"
  ) {
    throw Error("statuses: " + JSON.stringify(st));
  }
});
