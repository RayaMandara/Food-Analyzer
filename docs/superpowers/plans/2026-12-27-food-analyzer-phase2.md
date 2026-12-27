# Food Analyzer — Fase 2 Implementation Plan

> **For agentic workers:** Use superpowers:executing-plans task-by-task (`- [ ]` checkboxes).

**Goal:** Extend the MVP with barcode scanning, manual food entry, water + exercise logging, weekly charts, and meal reminders.

**Architecture:** Reuses Phase 1 foundation (Flutter + Riverpod + Supabase + tested `logic/`). Adds a new DB migration for `water_logs`/`exercise_logs`, an Open Food Facts client for barcode/search, fl_chart for weekly trends, and flutter_local_notifications for reminders.

**Tech Stack:** + `mobile_scanner`, `flutter_local_notifications`; Open Food Facts public API (no key).

**Spec:** `docs/PRD.md` §4 (fase 2), `docs/DATA-MODEL.md`

## Global Constraints

- Nutrition from OFF is **per 100 g**; store as per-1-portion base, `portion` = multiplier (same anti-double-count rule as Phase 1).
- Water/exercise are separate tables with RLS (`auth.uid() = user_id`).
- All "today"/"week" date math uses `profile.timezone` via existing `logic/date_utils.dart`.
- Barcode + manual entry both produce a `MealDraft` → saved through `mealRepository.insert` (single save path).

## Review Focus

1. **OFF nutrition mapping** — per-100g → base correctly, missing fields → 0 (not crash). Pinned in Task 2.
2. **Weekly bucketing** — 7 days grouped by local day, no off-by-one at week boundaries/timezone. Pinned in Task 5.
3. **Reminder scheduling** — daily notifications at configured local times, idempotent reschedule. Pinned in Task 6.
4. **Water/exercise totals** — included in today summary without double-counting meals. Pinned in Task 4.

---

### Task P2-1: Migration — water_logs + exercise_logs

**Files:** Create `supabase/migrations/0002_phase2.sql`

- [ ] Create `water_logs` (id, user_id FK, logged_at, amount_ml default 250, created_at) + RLS (select/insert/delete own).
- [ ] Create `exercise_logs` (id, user_id FK, logged_at, name, duration_min, calories_burned, created_at) + RLS.
- [ ] Indexes on `(user_id, logged_at)`.
- [ ] Commit.

### Task P2-2: Open Food Facts client (barcode + search)

**Files:** Create `app/lib/services/open_food_facts.dart`, `app/test/services/open_food_facts_test.dart`

**Interfaces:**
- `class OffProduct { String barcode, name; Nutrition per100g; double? servingG; }`
- `class OpenFoodFacts { Future<OffProduct?> fetchByBarcode(String barcode); Future<List<OffProduct>> search(String query); }` — injectable HTTP fetch seam (like `MimoApi`).

- [ ] Write failing test: parses `api/v2/product` JSON → `OffProduct` with `Nutrition` from `nutriments` (`energy-kcal_100g`, `proteins_100g`, ...); missing fields → 0; product not found → null.
- [ ] Implement client (GET `https://world.openfoodfacts.org/api/v2/product/{barcode}.json`, search `cgi/search.pl?...&json=1`).
- [ ] Test passes + analyze clean. Commit.

### Task P2-3: Water + exercise repositories & providers

**Files:** Create `water_repository.dart`, `exercise_repository.dart`, `providers/water_provider.dart`, `providers/exercise_provider.dart`; test `providers/activity_provider_test.dart`

**Interfaces:**
- `WaterRepository.add(amountMl)`, `listToday(tz)`; `ExerciseRepository.add(...)`, `listToday(tz)`.
- `waterProvider` (today's total ml), `exerciseProvider` (today's burned kcal).

- [ ] Write failing tests: water totals sum today's entries (timezone-aware); exercise sums `calories_burned`.
- [ ] Implement repos + providers.
- [ ] Tests pass. Commit.

### Task P2-4: Activity logging UI (water + exercise)

**Files:** Create `screens/activity/activity_screen.dart`; wire into `HomeShell` (add 4th tab or section in Chart).

- [ ] Water: quick-add buttons (+250ml, +500ml) + today's total progress vs goal (2000ml default).
- [ ] Exercise: form (name, duration, calories) + list of today's entries + total burned.
- [ ] Analyze clean. Commit.

### Task P2-5: Weekly chart (fl_chart)

**Files:** Create `logic/week_utils.dart` + test; modify `chart_screen.dart` (add weekly section); test `week_utils_test.dart`

**Interfaces:**
- `List<DayTotal> lastSevenDays(List<Meal> meals, String tz, {DateTime? now})` → 7 entries `{date, calories}` oldest→newest, zero-filled.

- [ ] Write failing test: groups meals into correct local days, zero-fills empty days, 7 entries, correct order (timezone-safe).
- [ ] Implement `week_utils`.
- [ ] Add fl_chart bar chart section to ChartScreen (last 7 days calories).
- [ ] Tests pass + analyze. Commit.

### Task P2-6: Barcode scan + manual entry

**Files:** Create `screens/scan/scan_screen.dart`, `screens/scan/manual_entry_screen.dart`; add `mobile_scanner` dep; wire a scan button into ChatScreen input bar.

- [ ] Add `mobile_scanner` dependency.
- [ ] `ScanScreen`: camera scanner → on detect → `OpenFoodFacts.fetchByBarcode` → show nutrition preview → save via `mealRepository.insert` (reuse `MealDraft` path).
- [ ] `ManualEntryScreen`: form (name, calories, P/C/F, meal type) → save via `mealRepository.insert`.
- [ ] Widget tests: manual entry form renders + submits (mocked repo).
- [ ] Analyze clean. Commit.

### Task P2-7: Meal reminders (flutter_local_notifications)

**Files:** Create `services/reminder_service.dart`; add `flutter_local_notifications` dep; add settings toggles in ProfileScreen.

**Interfaces:**
- `ReminderService.scheduleDaily({breakfast, lunch, dinner times})`, `cancelAll()`.

- [ ] Add `flutter_local_notifications` + `timezone` scheduling.
- [ ] Implement schedule/cancel for 3 daily meals at local times.
- [ ] Unit-test the notification details/timing computation (pure part).
- [ ] Analyze clean. Commit.

### Task P2-8: Full verification gate (Fase 2)

- [ ] `flutter analyze` → No issues found.
- [ ] `flutter test` → all pass.
- [ ] `deno check` edge functions still clean.
- [ ] Fix anything found; re-run until green.
- [ ] Commit final state.

---

**Live E2E note:** barcode (real camera), reminders (real notifications), and photo→AI/chat→reply need a device + Supabase/MiMo credentials. Fase 2 verification = static + unit/widget tests (mocked I/O).
