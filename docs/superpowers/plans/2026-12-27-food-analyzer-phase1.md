# Food Analyzer — Fase 1 (MVP) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the MVP food-analyzer app: chat-first AI coach, photo→nutrition analysis with preview-then-save, today chart, profile with auto targets, and context memory — Flutter + Supabase + MiMo pay-as-you-go.

**Architecture:** Flutter app (Riverpod state) talks to Supabase for auth/DB/storage (RLS-protected). Two Supabase Edge Functions (`analyze`, `chat`) hold the secret MiMo key and return nutrition/chat replies. Pure calculation logic (portion math, BMR/TDEE targets, timezone-aware "today") lives in `lib/logic/` as testable pure functions.

**Tech Stack:** Flutter stable, Dart, flutter_riverpod, supabase_flutter, image_picker, fl_chart, intl; test: flutter_test + mocktail.

**Spec:** `docs/PRD.md`, `docs/ARCHITECTURE.md`, `docs/DATA-MODEL.md`, `docs/API.md`

## Global Constraints

- App language/UI: **Indonesian**.
- MiMo: **pay-as-you-go only** (`https://api.xiaomimimo.com/v1`), NEVER Token Plan. Key lives ONLY in Edge Functions, never in Flutter code.
- Nutrition columns store **per-1-portion base**; `portion` is a separate multiplier; total = base × portion (never re-multiply stored values).
- "Today" boundary uses the user's **`profile.timezone`** (default `Asia/Jakarta`), consistently across chart, chat context, and meal queries.
- `/analyze` = **preview only** (no DB write). `POST /meals` = the save. Photo uploaded to private Storage before analysis; `photo_url` saved with the meal.
- Auth: **email + password** only (no OAuth in Fase 1).
- Rate limiting: **out of scope** (deferred to pre-public-launch).
- MVP is personal-use-first but keeps multi-user data model (RLS per user).

## Review Focus

Most likely to bite a user, each pinned to the task that owns it:

1. **Portion double-counting** — changing portion must not compound stored nutrition. Pinned in Task 3 (portion math test: base unchanged, total = base×portion, repeated PATCH idempotent).
2. **Timezone drift on "today"** — a 00:30 meal must land in the local correct day, not UTC. Pinned in Task 4 (`isToday` / `todayRange` tests across midnight + non-UTC tz).
3. **Target calc correctness** — BMR/TDEE/macro split must match Mifflin-St Jeor + activity factors + goal offsets. Pinned in Task 5 (exact-value tests).
4. **Preview never writes** — `/analyze` must not create a meal row (no orphans inflating totals). Pinned in Task 7 (mock: analyze → no `insert` call; save only via `POST /meals`).
5. **Chat context completeness** — reply must include profile targets + today totals + recent messages. Pinned in Task 9 (mock: chat request body contains all three).

---

## File Structure

```
app/
├── pubspec.yaml
├── lib/
│   ├── main.dart                     # bootstrap, ProviderScope, Supabase init
│   ├── app.dart                      # MaterialApp, theme, routes
│   ├── core/
│   │   └── app_constants.dart        # Supabase URL/keys via --dart-define, defaults
│   ├── logic/                        # PURE functions (no I/O) — most tests live here
│   │   ├── nutrition_calc.dart       # portion math, meal-list totals
│   │   ├── target_calc.dart          # BMR, TDEE, calorie target, macro split
│   │   └── date_utils.dart           # timezone-aware today/range, meal_type bucketing
│   ├── models/
│   │   ├── profile.dart
│   │   ├── meal.dart
│   │   ├── chat_message.dart
│   │   └── nutrition.dart            # NutritionAnalysis (preview) + Nutrition (totals)
│   ├── services/
│   │   ├── supabase_setup.dart       # Supabase.initialize
│   │   ├── auth_repository.dart      # signUp/signIn/signOut/currentSession
│   │   ├── meal_repository.dart      # listToday, insert, updatePortion, delete
│   │   ├── profile_repository.dart   # get, upsert
│   │   ├── chat_repository.dart      # listRecent, insert
│   │   ├── storage_service.dart      # uploadMealPhoto -> photo_url
│   │   └── mimo_api.dart             # callEdge('analyze'|'chat') via supabase.functions
│   ├── providers/
│   │   ├── auth_provider.dart        # auth state stream
│   │   ├── chat_provider.dart        # messages, sendText, sendPhoto
│   │   ├── today_provider.dart       # today summary (meals + totals + targets)
│   │   └── profile_provider.dart     # profile load/save, target recompute
│   └── screens/
│       ├── auth/login_screen.dart
│       ├── auth/register_screen.dart
│       ├── shell/home_shell.dart     # bottom nav: Chat / Chart / Profil
│       ├── chat/chat_screen.dart
│       ├── chat/widgets/nutrition_card.dart   # preview card + portion stepper + Simpan
│       ├── chart/chart_screen.dart
│       └── profile/profile_screen.dart
└── test/
    ├── logic/nutrition_calc_test.dart
    ├── logic/target_calc_test.dart
    ├── logic/date_utils_test.dart
    ├── models/model_test.dart
    ├── services/meal_repository_test.dart
    ├── services/mimo_api_test.dart
    ├── providers/chat_provider_test.dart
    └── screens/login_screen_test.dart

supabase/
├── config.toml
├── migrations/0001_init.sql          # tables + RLS + storage bucket
└── functions/
    ├── _shared/{cors.ts,auth.ts,mimo.ts}
    ├── analyze/index.ts
    └── chat/index.ts
```

**Responsibility boundaries:** `logic/` = pure math (unit-tested heavily, no Supabase). `services/` = I/O (mocked in tests). `providers/` = state orchestration. `screens/` = UI (widget-tested with mocked providers).

---

### Task 1: Project scaffold + dependencies

**Files:**
- Create: `app/pubspec.yaml`, `app/lib/main.dart`, `app/lib/app.dart`, `app/lib/core/app_constants.dart`

**Interfaces:**
- Produces: `void main()`, `class FoodAnalyzerApp extends ConsumerWidget`, `AppConstants.supabaseUrl/supabaseAnonKey/mimoEnabled`.

- [ ] **Step 1: Create Flutter project scaffold**

Run: `flutter create --org com.example --project-name food_analyzer app`
Expected: `app/` with `pubspec.yaml`, `lib/main.dart`.

- [ ] **Step 2: Add dependencies to `app/pubspec.yaml`**

Dependencies: `flutter_riverpod`, `supabase_flutter`, `image_picker`, `fl_chart`, `intl`. Dev: `flutter_test`, `mocktail`.

- [ ] **Step 3: Write `app/lib/core/app_constants.dart`**

```dart
class AppConstants {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
}
```

- [ ] **Step 4: Write `app/lib/main.dart` + `app/lib/app.dart`**

`main()` calls `Supabase.initialize(url: AppConstants.supabaseUrl, anonKey: ...)`, wraps `FoodAnalyzerApp` in `ProviderScope`. `FoodAnalyzerApp` = `MaterialApp` with Indonesian title, theme, `home: LoginScreen`.

- [ ] **Step 5: Verify it analyzes clean**

Run: `flutter analyze`
Expected: `No issues found!`

- [ ] **Step 6: Commit**

```bash
git add app && git commit -m "feat: flutter scaffold with deps and supabase bootstrap"
```

---

### Task 2: Models with JSON serialization

**Files:**
- Create: `app/lib/models/nutrition.dart`, `app/lib/models/meal.dart`, `app/lib/models/chat_message.dart`, `app/lib/models/profile.dart`
- Test: `app/test/models/model_test.dart`

**Interfaces:**
- Produces:
  - `class Nutrition { double calories, proteinG, carbsG, fatG, fiberG, sugarG, sodiumMg; factory Nutrition.fromJson(Map); Map toJson(); Nutrition operator *(double portion); Nutrition operator +(Nutrition); }`
  - `class NutritionAnalysis { String name; double portionEstimate; Nutrition perPortion; String? photoUrl; String? coachNote; factory NutritionAnalysis.fromJson(Map); }`
  - `class Meal { String id, name, mealType; double portion; String? portionNote, photoUrl, source; Nutrition perPortion; DateTime loggedAt; factory Meal.fromJson(Map); Map toJson(); double totalCalories => perPortion.calories * portion; }`
  - `class ChatMessage { String id, role, content; DateTime createdAt; }`
  - `class Profile { ... double weightKg, heightCm; String sex, activityLevel, goal, timezone, targetSource; int dailyCalorieTarget; ... }`

- [ ] **Step 1: Write failing test — `app/test/models/model_test.dart`**

```dart
test('Meal.totalCalories multiplies base by portion', () {
  final meal = Meal.fromJson({'id':'1','name':'Nasi','meal_type':'lunch',
    'portion':1.5,'calories':530,'protein_g':15,'carbs_g':68,'fat_g':20,
    'fiber_g':3,'sugar_g':4,'sodium_mg':900,'logged_at':'2026-12-27T10:00:00Z'});
  expect(meal.totalCalories, 795); // 530 * 1.5
});
test('Nutrition fromJson reads all macro fields', () { ... });
test('Profile.fromJson parses timezone default Asia/Jakarta', () { ... });
```

- [ ] **Step 2: Run to verify FAIL**

Run: `flutter test test/models/model_test.dart`
Expected: FAIL (classes not defined).

- [ ] **Step 3: Implement the four model files**

JSON field names match `docs/DATA-MODEL.md` snake_case columns (`meal_type`, `protein_g`, `logged_at`, ...). `Nutrition * double` returns new `Nutrition` with each field multiplied.

- [ ] **Step 4: Run to verify PASS**

Run: `flutter test test/models/model_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add app/lib/models app/test/models && git commit -m "feat: data models with json serialization"
```

---

### Task 3: Nutrition/portion calculation (pure) — ANTI-DOUBLE-COUNT

**Files:**
- Create: `app/lib/logic/nutrition_calc.dart`
- Test: `app/test/logic/nutrition_calc_test.dart`

**Interfaces:**
- Produces:
  - `Nutrition scalePortion(Nutrition base, double portion)` → `base * portion`
  - `Nutrition sumMeals(List<Meal> meals)` → sum of `meal.perPortion * meal.portion` across list

- [ ] **Step 1: Write failing test — `app/test/logic/nutrition_calc_test.dart`**

```dart
test('scalePortion leaves base untouched, returns new value', () {
  final base = Nutrition(calories:530, proteinG:15, carbsG:68, fatG:20, fiberG:3, sugarG:4, sodiumMg:900);
  final scaled = scalePortion(base, 1.5);
  expect(scaled.calories, 795);
  expect(base.calories, 530); // base unchanged — anti double-count
});
test('scalePortion(portion=1) is identity', () { ... });
test('sumMeals applies portion per meal then sums', () {
  // meal A: base 530 x1.5 = 795, meal B: base 300 x 1 = 300 → 1095
});
```

- [ ] **Step 2: Run to verify FAIL**

Run: `flutter test test/logic/nutrition_calc_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implement `scalePortion` + `sumMeals` in `app/lib/logic/nutrition_calc.dart`**

- [ ] **Step 4: Run to verify PASS**

Run: `flutter test test/logic/nutrition_calc_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add app/lib/logic app/test/logic && git commit -m "feat: portion math with anti-double-count"
```

---

### Task 4: Timezone-aware date logic

**Files:**
- Create: `app/lib/logic/date_utils.dart`
- Test: `app/test/logic/date_utils_test.dart`

**Interfaces:**
- Produces:
  - `bool isToday(DateTime instant, String ianaTz)` 
  - `({DateTime start, DateTime end}) todayRange(String ianaTz)` 
  - `String mealTypeFor(DateTime localTime)` → `breakfast|lunch|dinner|snack`

- [ ] **Step 1: Write failing test — `app/test/logic/date_utils_test.dart`**

```dart
test('00:30 local Jakarta is today, not yesterday (UTC drift)', () {
  // 2026-12-27 00:30 +07:00 == 2026-12-26 17:30 UTC
  final instant = DateTime.utc(2026,12,26,17,30);
  expect(isToday(instant, 'Asia/Jakarta'), isTrue);
});
test('13:00 UTC is tomorrow in Jakarta', () { ... });
test('mealTypeFor buckets morning/noon/evening/late', () {
  expect(mealTypeFor(DateTime(2026,12,27,7)), 'breakfast');
  expect(mealTypeFor(DateTime(2026,12,27,12)), 'lunch');
  expect(mealTypeFor(DateTime(2026,12,27,19)), 'dinner');
  expect(mealTypeFor(DateTime(2026,12,27,22)), 'snack');
});
```

- [ ] **Step 2: Run to verify FAIL**

Run: `flutter test test/logic/date_utils_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implement in `app/lib/logic/date_utils.dart`**

Use `DateTime` UTC + manual offset for named IANA zones (support `Asia/Jakarta` = +7, fallback to UTC). Keep it dependency-free.

- [ ] **Step 4: Run to verify PASS**

Run: `flutter test test/logic/date_utils_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add app/lib/logic/date_utils.dart app/test/logic && git commit -m "feat: timezone-aware today and meal bucketing"
```

---

### Task 5: Target calculation (BMR/TDEE/macros)

**Files:**
- Create: `app/lib/logic/target_calc.dart`
- Test: `app/test/logic/target_calc_test.dart`

**Interfaces:**
- Produces:
  - `double bmr({required double weightKg, required double heightCm, required int age, required String sex})` — Mifflin-St Jeor
  - `double tdee(double bmr, String activityLevel)`
  - `int calorieTarget({required double tdee, required String goal})` — lose: −500, maintain: 0, gain: +300
  - `({double proteinG, double carbsG, double fatG}) macroSplit(int calories, String goal)`

- [ ] **Step 1: Write failing test — `app/test/logic/target_calc_test.dart`**

```dart
test('BMR Mifflin-St Jeor male 70kg 170cm 30y', () {
  // 10*70 + 6.25*170 - 5*30 + 5 = 700 + 1062.5 - 150 + 5 = 1617.5
  expect(bmr(weightKg:70, heightCm:170, age:30, sex:'male'), closeTo(1617.5, 0.01));
});
test('BMR female uses -161 offset', () { ... });
test('TDEE moderate = BMR * 1.55', () { ... });
test('calorieTarget lose = TDEE - 500, gain = +300', () { ... });
test('macroSplit protein 30% carbs 40% fat 30% → grams', () {
  // 2000 kkal: P 150g (30%*2000/4), C 200g (40%*2000/4), F 67g (30%*2000/9)
});
```

- [ ] **Step 2: Run to verify FAIL**

Run: `flutter test test/logic/target_calc_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implement in `app/lib/logic/target_calc.dart`**

Activity factors: `sedentary 1.2, light 1.375, moderate 1.55, active 1.725, very_active 1.9`. Macro energy: protein/carbs 4 kcal/g, fat 9 kcal/g.

- [ ] **Step 4: Run to verify PASS**

Run: `flutter test test/logic/target_calc_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add app/lib/logic/target_calc.dart app/test/logic && git commit -m "feat: BMR TDEE calorie and macro target calc"
```

---

### Task 6: Supabase migration (schema + RLS + storage)

**Files:**
- Create: `supabase/config.toml`, `supabase/migrations/0001_init.sql`

**Interfaces:**
- Produces: tables `profiles`, `meals`, `chat_messages`; RLS policies; storage bucket `meal-photos` (private).

- [ ] **Step 1: Write `supabase/migrations/0001_init.sql`**

Create three tables per `docs/DATA-MODEL.md` (profiles includes `timezone text default 'Asia/Jakarta'`; meals nutrition columns are per-1-portion base + `portion numeric default 1`). `ALTER TABLE ... ENABLE ROW LEVEL SECURITY` + SELECT/INSERT/UPDATE/DELETE policies `auth.uid() = user_id` on each. `INSERT INTO storage.buckets (id, name, public) VALUES ('meal-photos','meal-photos', false);` + storage RLS policy for `bucket_id='meal-photos'` scoped to owner folder.

- [ ] **Step 2: Write `supabase/config.toml`**

Minimal local config: `project_id = "food-analyzer"`, `[functions.analyze]`, `[functions.chat]` with `verify_jwt = true`.

- [ ] **Step 3: Validate SQL syntax (no live Supabase — static check)**

Run: read-through against `docs/DATA-MODEL.md` column names; confirm every column in the doc exists.

- [ ] **Step 4: Commit**

```bash
git add supabase && git commit -m "feat: supabase schema rls and storage bucket"
```

---

### Task 7: Repositories + MiMo API service (mocked tests)

**Files:**
- Create: `app/lib/services/supabase_setup.dart`, `auth_repository.dart`, `meal_repository.dart`, `profile_repository.dart`, `chat_repository.dart`, `storage_service.dart`, `mimo_api.dart`
- Test: `app/test/services/meal_repository_test.dart`, `app/test/services/mimo_api_test.dart`

**Interfaces:**
- Produces:
  - `class MealRepository { Future<List<Meal>> listToday(String tz); Future<Meal> insert(MealDraft); Future<void> updatePortion(String id, double portion); Future<void> delete(String id); }`
  - `class MimoApi { Future<NutritionAnalysis> analyze({required Uint8List imageBytes, required String mimeType}); Future<String> chat({required String text, Uint8List? imageBytes, String? mimeType}); }` — calls `supabase.functions.invoke('analyze'|'chat', body: ...)`.

- [ ] **Step 1: Write failing test — `app/test/services/mimo_api_test.dart`**

```dart
test('analyze invokes analyze edge function and parses preview', () async {
  // mock supabase.functions.invoke -> returns {name, calories, ..., photo_url, coach_note}
  // expect result is NutritionAnalysis, and NO meal insert happened
});
test('chat invokes chat edge function with context and returns reply', () { ... });
```

- [ ] **Step 2: Write failing test — `app/test/services/meal_repository_test.dart`**

```dart
test('insert posts meal draft with base nutrition + portion', () { ... });
test('updatePortion only sends portion field (base untouched)', () { ... });
test('delete removes meal by id', () { ... });
```

- [ ] **Step 3: Run to verify FAIL**

Run: `flutter test test/services`
Expected: FAIL.

- [ ] **Step 4: Implement repositories + `MimoApi`**

Mock `supabase.functions.invoke` and `supabase.from(...)` via mocktail. `MimoApi` never holds the MiMo key — it only hits our Edge Functions.

- [ ] **Step 5: Run to verify PASS**

Run: `flutter test test/services`
Expected: PASS.

- [ ] **Step 6: Commit**

```bash
git add app/lib/services app/test/services && git commit -m "feat: repositories and mimo api client"
```

---

### Task 8: Edge Functions `analyze` + `chat` (Deno)

**Files:**
- Create: `supabase/functions/_shared/cors.ts`, `_shared/auth.ts`, `_shared/mimo.ts`, `analyze/index.ts`, `chat/index.ts`

**Interfaces:**
- Consumes: MiMo pay-as-you-go `MIMO_API_KEY` (Deno secret), `MIMO_BASE_URL=https://api.xiaomimimo.com/v1`, `MIMO_MODEL=mimo-v2.6-flash`.
- Produces:
  - `POST /analyze` body `{image_base64, mime_type}` → `{name, portion_estimate, calories, protein_g, ..., photo_url, coach_note}` (JSON parsed from MiMo; NO DB write).
  - `POST /chat` body `{text, image_base64?, mime_type?}` → `{reply, user_message_id, assistant_message_id}` (builds context: profile + today totals + last 20 messages, inserts both messages).

- [ ] **Step 1: Write `supabase/functions/_shared/mimo.ts`**

`callMimo(messages, opts)` → POST `{MIMO_BASE_URL}/chat/completions` with `Authorization: Bearer {MIMO_API_KEY}`, model `mimo-v2.6-flash`. Returns parsed content.

- [ ] **Step 2: Write `analyze/index.ts`**

System prompt (Indonesian): "Balas HANYA JSON: {nama, porsi, kalori, protein_g, karbo_g, lemak_g, serat_g, gula_g, sodium_mg, catatan}". User content = image (base64 data URL) + text. Parse JSON from reply. **Do not write to DB.**

- [ ] **Step 3: Write `chat/index.ts`**

Verify JWT → get user → load `profiles` + today meals (compute `SUM(basis×portion)` via query) + last 20 `chat_messages` → build system prompt (coach persona + context as text) → call MiMo → insert user msg + assistant msg → return `{reply, ids}`.

- [ ] **Step 4: Write `cors.ts` + `auth.ts`**

Standard CORS headers; `getUser(req)` via `supabase.auth.getUser(token)`.

- [ ] **Step 5: Static verify (no live deploy)**

Run: `deno check supabase/functions/*/index.ts` if deno available; else careful read-through for type errors.

- [ ] **Step 6: Commit**

```bash
git add supabase/functions && git commit -m "feat: analyze and chat edge functions with mimo"
```

---

### Task 9: Auth repository + auth provider + login/register screens

**Files:**
- Create: `app/lib/services/auth_repository.dart` (if not in Task 7), `app/lib/providers/auth_provider.dart`, `app/lib/screens/auth/login_screen.dart`, `app/lib/screens/auth/register_screen.dart`
- Test: `app/test/screens/login_screen_test.dart`

**Interfaces:**
- Produces:
  - `class AuthRepository { Future<void> signUp(String email, String pass); Future<void> signIn(String email, String pass); Future<void> signOut(); Stream<AuthState> get stateChanges; }`
  - `authProvider` → `StreamProvider<AuthState?>`
  - Screens with email/password `TextField`s + submit button, Indonesian labels ("Masuk", "Daftar", "Belum punya akun? Daftar").

- [ ] **Step 1: Write failing widget test — `app/test/screens/login_screen_test.dart`**

```dart
testWidgets('login shows email password fields and Masuk button', (t) async {
  await t.pumpWidget(ProviderScope(child: MaterialApp(home: LoginScreen())));
  expect(find.byType(TextField), findsNWidgets(2));
  expect(find.text('Masuk'), findsOneWidget);
});
```

- [ ] **Step 2: Run to verify FAIL**

Run: `flutter test test/screens/login_screen_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implement AuthRepository, authProvider, Login/Register screens**

- [ ] **Step 4: Run to verify PASS**

Run: `flutter test test/screens/login_screen_test.dart`
Expected: PASS.

- [ ] **Step 5: `flutter analyze` clean + Commit**

```bash
git add app && git commit -m "feat: auth repository provider and login register screens"
```

---

### Task 10: Chat screen + chat provider (text flow)

**Files:**
- Create: `app/lib/providers/chat_provider.dart`, `app/lib/screens/chat/chat_screen.dart`
- Test: `app/test/providers/chat_provider_test.dart`

**Interfaces:**
- Produces:
  - `class ChatState { List<ChatMessage> messages; bool loading; }`
  - `chatProvider` → `AsyncNotifierProvider<ChatController, ChatState>`
  - `ChatController.sendText(String text)` → appends user msg, calls `MimoApi.chat`, appends assistant msg.
  - `ChatScreen`: ListView of bubbles (user right, assistant left) + input row (TextField + send button).

- [ ] **Step 1: Write failing test — `app/test/providers/chat_provider_test.dart`**

```dart
test('sendText appends user and assistant messages', () async {
  // override mimoApi with mock returning 'Halo!'
  // controller.sendText('hai'); expect messages = [user 'hai', assistant 'Halo!']
});
test('sendText sets loading true then false', () { ... });
```

- [ ] **Step 2: Run to verify FAIL**

Run: `flutter test test/providers/chat_provider_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implement ChatController + ChatScreen**

- [ ] **Step 4: Run to verify PASS**

Run: `flutter test test/providers/chat_provider_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add app && git commit -m "feat: chat screen and controller text flow"
```

---

### Task 11: Photo analysis flow — preview card + portion stepper + Simpan

**Files:**
- Create: `app/lib/screens/chat/widgets/nutrition_card.dart`
- Modify: `app/lib/providers/chat_provider.dart` (add `sendPhoto`), `app/lib/screens/chat/chat_screen.dart` (attach button)
- Test: extend `app/test/providers/chat_provider_test.dart`

**Interfaces:**
- Produces:
  - `ChatController.sendPhoto(Uint8List bytes, String mime)` → upload photo (Storage) → `MimoApi.analyze` → attach `NutritionAnalysis` preview message (NOT saved).
  - `ChatController.saveAnalysis(NutritionAnalysis a, double portion, String mealType)` → `MealRepository.insert` → marks message saved.
  - `NutritionCard`: shows name, macros, `coach_note`, portion `+/-` stepper, "Simpan" button.

- [ ] **Step 1: Write failing test — `app/test/providers/chat_provider_test.dart`**

```dart
test('sendPhoto analyzes and shows preview without saving meal', () async {
  // mock storage upload + mimo.analyze
  // expect: analysis message added, mealRepository.insert NOT called
});
test('saveAnalysis calls mealRepository.insert with base + chosen portion', () async {
  // expect insert called with portion=1.5, perPortion base unchanged
});
```

- [ ] **Step 2: Run to verify FAIL**

Run: `flutter test test/providers/chat_provider_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implement `sendPhoto`, `saveAnalysis`, `NutritionCard`, wire attach button (image_picker camera/gallery)**

- [ ] **Step 4: Run to verify PASS**

Run: `flutter test test/providers/chat_provider_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add app && git commit -m "feat: photo analysis preview then save flow"
```

---

### Task 12: Today summary provider + Chart screen

**Files:**
- Create: `app/lib/providers/today_provider.dart`, `app/lib/screens/chart/chart_screen.dart`
- Test: `app/test/providers/today_provider_test.dart`

**Interfaces:**
- Produces:
  - `class TodaySummary { Nutrition totals; Nutrition targets; Map<String,double> byMealType; List<Meal> meals; }`
  - `todayProvider` → `AsyncNotifierProvider<TodayController, TodaySummary?>` (refreshable).
  - `ChartScreen`: linear progress bar for calories (`totals.calories / targets.calories`), macro rows (P/C/F actual vs target), per-meal-type bar breakdown.

- [ ] **Step 1: Write failing test — `app/test/providers/today_provider_test.dart`**

```dart
test('summary computes totals = sum(base*portion) and targets from profile', () async {
  // mock mealRepository.listToday returns 2 meals with portions
  // expect totals.calories == expected sum
});
test('byMealType buckets calories per breakfast/lunch/dinner/snack', () { ... });
```

- [ ] **Step 2: Run to verify FAIL**

Run: `flutter test test/providers/today_provider_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implement TodayController + ChartScreen (fl_chart or custom bars)**

- [ ] **Step 4: Run to verify PASS**

Run: `flutter test test/providers/today_provider_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add app && git commit -m "feat: today summary provider and chart screen"
```

---

### Task 13: Profile screen + repository + auto target recompute

**Files:**
- Create: `app/lib/providers/profile_provider.dart`, `app/lib/screens/profile/profile_screen.dart`
- Test: `app/test/providers/profile_provider_test.dart`

**Interfaces:**
- Produces:
  - `profileProvider` → `AsyncNotifierProvider<ProfileController, Profile?>`
  - `ProfileController.save(Profile p)` → if `targetSource=='auto'`, recompute calorie/macro targets via `target_calc`, then `ProfileRepository.upsert`.
  - `ProfileScreen`: form (berat, tinggi, tanggal lahir, jenis kelamin dropdown, aktivitas dropdown, goal dropdown, timezone), target preview, "Simpan" button. Target fields editable when `targetSource=='manual'`.

- [ ] **Step 1: Write failing test — `app/test/providers/profile_provider_test.dart`**

```dart
test('save with targetSource auto recomputes targets before upsert', () async {
  // mock profileRepository.upsert captures arg
  // expect upsert called with dailyCalorieTarget == calorieTarget(tdee, goal)
});
test('save with manual keeps user-entered targets', () { ... });
```

- [ ] **Step 2: Run to verify FAIL**

Run: `flutter test test/providers/profile_provider_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implement ProfileController + ProfileScreen**

- [ ] **Step 4: Run to verify PASS**

Run: `flutter test test/providers/profile_provider_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add app && git commit -m "feat: profile screen with auto target recompute"
```

---

### Task 14: Home shell (bottom nav) + wire routes

**Files:**
- Create: `app/lib/screens/shell/home_shell.dart`
- Modify: `app/lib/app.dart` (auth-gated routing: unauth → Login, auth → HomeShell)

**Interfaces:**
- Produces: `HomeShell` with `NavigationBar` (Chat / Chart / Profil) switching between `ChatScreen`, `ChartScreen`, `ProfileScreen`.

- [ ] **Step 1: Implement HomeShell + auth gate in `app.dart`**

Use `authProvider` to switch. Bottom nav labels: `Chat`, `Chart`, `Profil`.

- [ ] **Step 2: `flutter analyze` clean**

Run: `flutter analyze`
Expected: `No issues found!`

- [ ] **Step 3: Commit**

```bash
git add app && git commit -m "feat: home shell with bottom navigation"
```

---

### Task 15: Full verification gate (Fase 1)

- [ ] **Step 1: Run full test suite**

Run: `flutter test`
Expected: all PASS.

- [ ] **Step 2: Run static analysis**

Run: `flutter analyze`
Expected: `No issues found!`

- [ ] **Step 3: Fix any failures found, re-run until green**

- [ ] **Step 4: Commit final Fase 1 state**

```bash
git add -A && git commit -m "chore: fase 1 mvp green - all tests and analyze passing"
```

---

## Fase 1 → Fase 2 Handoff

After Task 15 is green, Fase 1 (MVP) is complete and verified. Then write the Fase 2 plan (barcode, manual food search, water tracking, exercise tracking, weekly charts, meal reminders) building on this foundation, and execute it the same way — continuous, no confirmations — until both phases are green, then report.

**Live end-to-end testing note:** real photo→AI and chat→reply E2E requires Supabase project credentials + MiMo pay-as-you-go key (not yet provided). Fase 1 verification covers `flutter analyze` (static) + full unit/widget test suite (mocked I/O). Live E2E runs once credentials are available.
