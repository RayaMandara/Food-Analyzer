import { journal, terms } from "./context.ts";
Deno.test("meal details use the profile time zone and scale portions once", () => {
  const data = journal([{
    name: "Tempe",
    logged_at: "2026-12-27T01:00:00Z",
    meal_type: "breakfast",
    portion: 1.5,
    calories: 120,
    protein_g: 10,
    sugar_g: 4,
  }], "Asia/Jakarta");
  if (
    data.totals.calories !== 180 || data.meals[0].name !== "Tempe" ||
    !data.meals[0].time.startsWith("08") || data.totals.protein_g !== 15 ||
    data.totals.sugar_g !== 6
  ) throw Error("journal");
});
Deno.test("search terms exclude filter syntax and duplicates", () => {
  const keys = terms("Coach, aku suka tempe. Tempe | %(*),");
  if (keys.join() !== "tempe") throw Error("terms");
});

import { activityMemory } from "./context.ts";
Deno.test("old sessions stay searchable without inflating the week", () => {
  const s = (logged_at: string) => ({
    logged_at,
    name: "Jalan",
    duration_min: 15,
  });
  const result = activityMemory(
    [s("2026-12-30T16:59Z"), s("2026-12-30T17:00Z"), s("2026-12-30T18:00Z")],
    "Asia/Jakarta",
    new Date("2026-12-30T17:00Z"),
  );
  if (
    result.sessions.length !== 3 ||
    result.minutes_by_date["2026-12-31"] !== 30 ||
    Object.keys(result.minutes_by_date).length !== 1
  ) throw Error("activity");
});
import { deviceMemory, extractTargetsUpdate, weeklyCalories } from "./context.ts";
Deno.test("device memory excludes privileged roles and limits context", () => {
  const { recent, quotes } = deviceMemory({
    recent: [{ role: "system", content: "invalid" }, {
      role: "user",
      content: "hello",
    }, { role: "assistant", content: "x".repeat(3000) }],
    quotes: Array(20).fill({ text: "a".repeat(600), date: "2026-01-01" }),
  });
  if (
    recent.length !== 2 || recent[0].content !== "hello" ||
    recent[1].content.length !== 1500 || quotes.length !== 15 ||
    quotes[0].text.length !== 450
  ) throw Error("memory");
});

Deno.test("extractTargetsUpdate strips tag and parses JSON", () => {
  const res = extractTargetsUpdate(
    'Batas barumu 1900 kkal.\n[[TARGETS:{"daily_calorie_target":1900,"protein_target_g":130,"carbs_target_g":190,"fat_target_g":60,"sugar_target_g":35,"note":"Turun berat aman"}]]',
  );
  if (
    res.reply !== "Batas barumu 1900 kkal." ||
    res.rawTargets?.daily_calorie_target !== 1900
  ) throw Error("extractTargetsUpdate");
});

Deno.test("weeklyCalories sums scaled calories by local date", () => {
  const map = weeklyCalories([
    { logged_at: "2026-12-27T01:00:00Z", calories: 300, portion: 1.5 },
    { logged_at: "2026-12-27T05:00:00Z", calories: 200, portion: 1 },
  ], "Asia/Jakarta", new Date("2026-12-26T17:00:00Z"));
  if (map["2026-12-27"] !== 650) throw Error("weeklyCalories");
});
