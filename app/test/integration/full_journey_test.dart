import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_analyzer/models/meal.dart';
import 'package:food_analyzer/models/nutrition.dart';
import 'package:food_analyzer/models/profile.dart';
import 'package:food_analyzer/providers/activity_provider.dart';
import 'package:food_analyzer/providers/chat_provider.dart';
import 'package:food_analyzer/providers/profile_provider.dart';
import 'package:food_analyzer/providers/repository_providers.dart';
import 'package:food_analyzer/providers/today_provider.dart';
import 'package:food_analyzer/services/meal_repository.dart';
import 'package:food_analyzer/services/mimo_api.dart';
import 'package:food_analyzer/services/profile_repository.dart';
import 'package:food_analyzer/services/storage_service.dart';
import 'package:food_analyzer/services/water_repository.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class MockMealRepository extends Mock implements MealRepository {}

class MockProfileRepository extends Mock implements ProfileRepository {}

class MockStorageService extends Mock implements StorageService {}

class MockWaterRepository extends Mock implements WaterRepository {}

/// Full-journey integration test: profile → photo analysis → save → today
/// totals → chat, against STATEFUL fakes so wiring/data-flow bugs surface.
void main() {
  setUpAll(() {
    registerFallbackValue(Uint8List(0));
    registerFallbackValue(Meal(
      id: '',
      name: '',
      mealType: 'snack',
      portion: 1,
      perPortion: const Nutrition(
        calories: 0,
        proteinG: 0,
        carbsG: 0,
        fatG: 0,
        fiberG: 0,
        sugarG: 0,
        sodiumMg: 0,
      ),
      loggedAt: DateTime.utc(2026, 12, 27),
    ));
    registerFallbackValue(Profile.fromJson({'user_id': 'fb'}));
  });

  test('full journey: profile → analyze → save → today totals → chat → water',
      () async {
    // --- Stateful fakes (behave like a tiny DB) ---
    final storedMeals = <Meal>[];
    final mealRepo = MockMealRepository();
    when(() => mealRepo.insert(any())).thenAnswer((inv) async {
      final m = inv.positionalArguments[0] as Meal;
      final withId = Meal(
        id: 'm${storedMeals.length + 1}',
        name: m.name,
        mealType: m.mealType,
        portion: m.portion,
        perPortion: m.perPortion,
        loggedAt: m.loggedAt,
        photoUrl: m.photoUrl,
        source: m.source,
        portionNote: m.portionNote,
      );
      storedMeals.add(withId);
      return withId;
    });
    when(() => mealRepo.listInRange(any(), any()))
        .thenAnswer((_) async => List.of(storedMeals));

    Profile? storedProfile;
    final profileRepo = MockProfileRepository();
    when(() => profileRepo.get()).thenAnswer((_) async => storedProfile);
    when(() => profileRepo.upsert(any())).thenAnswer((inv) async {
      storedProfile = inv.positionalArguments[0] as Profile;
      return storedProfile!;
    });

    final storedWater = <WaterEntry>[];
    final waterRepo = MockWaterRepository();
    when(() => waterRepo.add(any())).thenAnswer((inv) async {
      storedWater.add(WaterEntry(
        id: 'w${storedWater.length + 1}',
        amountMl: inv.positionalArguments[0] as double,
        loggedAt: DateTime.now(),
      ));
    });
    when(() => waterRepo.listInRange(any(), any()))
        .thenAnswer((_) async => List.of(storedWater));

    final storage = MockStorageService();
    when(() => storage.uploadMealPhoto(any(), any()))
        .thenAnswer((_) async => 'u/photo.jpg');

    // Fake MimoApi: analyze returns fixed nutrition; chat returns a reply.
    final mimo = MimoApi(
      invoke: (name, {body}) async {
        if (name == 'analyze') {
          return FunctionResponse(status: 200, data: {
            'name': 'Nasi goreng',
            'portion_estimate': 1,
            'calories': 530,
            'protein_g': 15,
            'carbs_g': 68,
            'fat_g': 20,
            'fiber_g': 3,
            'sugar_g': 4,
            'sodium_mg': 900,
            'photo_url': 'u/photo.jpg',
            'coach_note': 'enak',
          });
        }
        return FunctionResponse(status: 200, data: {
          'reply': 'Halo! Kamu sudah makan nasi goreng hari ini.',
        });
      },
    );

    final container = ProviderContainer(
      overrides: [
        mealRepositoryProvider.overrideWithValue(mealRepo),
        profileRepositoryProvider.overrideWithValue(profileRepo),
        waterRepositoryProvider.overrideWithValue(waterRepo),
        storageServiceProvider.overrideWithValue(storage),
        mimoApiProvider.overrideWithValue(mimo),
      ],
    );
    addTearDown(container.dispose);

    // 1) Save an auto-target profile → targets computed & stored.
    await container.read(profileProvider.notifier).save(
          Profile.fromJson({
            'user_id': 'u1',
            'timezone': 'Asia/Jakarta',
            'sex': 'male',
            'birth_date': '1995-05-01',
            'height_cm': 170,
            'weight_kg': 70,
            'activity_level': 'moderate',
            'goal': 'lose_weight',
            'target_source': 'auto',
          }),
        );
    expect(storedProfile, isNotNull);
    expect(storedProfile!.dailyCalorieTarget, greaterThan(0));
    final target = storedProfile!.dailyCalorieTarget;

    // 2) Analyze a photo → preview appears, nothing saved yet.
    await container.read(chatProvider.notifier).sendPhoto(
          Uint8List.fromList([1, 2, 3]),
          'image/jpeg',
        );
    var chat = container.read(chatProvider);
    expect(chat.items.last.isAnalysis, isTrue);
    expect(storedMeals, isEmpty); // preview not saved

    // 3) Adjust portion to 1.5 and save → meal persisted with base × 1.5.
    container.read(chatProvider.notifier).updateAnalysisPortion(1, 1.5);
    await container.read(chatProvider.notifier).saveAnalysis(1);
    expect(storedMeals.length, 1);
    expect(storedMeals.first.portion, 1.5);
    expect(storedMeals.first.perPortion.calories, 530); // base untouched
    expect(container.read(chatProvider).items[1].saved, isTrue);

    // 4) Today totals reflect the saved meal (base × portion).
    final today = await container.read(todayProvider.future);
    expect(today!.totals.calories, 795); // 530 × 1.5
    expect(today.targets.calories, target);
    expect(today.timezone, 'Asia/Jakarta');

    // 5) Chat still works after saving.
    await container.read(chatProvider.notifier).sendText('aku sudah makan?');
    chat = container.read(chatProvider);
    expect(chat.items.last.text, contains('nasi goreng'));

    // 6) Water adds up.
    await container.read(waterProvider.notifier).add(250);
    await container.read(waterProvider.notifier).add(500);
    final water = await container.read(waterProvider.future);
    expect(water.totalMl, 750);
  });
}
