import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_analyzer/models/meal.dart';
import 'package:food_analyzer/models/nutrition.dart';
import 'package:food_analyzer/models/profile.dart';
import 'package:food_analyzer/providers/repository_providers.dart';
import 'package:food_analyzer/providers/today_provider.dart';
import 'package:food_analyzer/services/meal_repository.dart';
import 'package:food_analyzer/services/profile_repository.dart';
import 'package:mocktail/mocktail.dart';

class MockMealRepository extends Mock implements MealRepository {}

class MockProfileRepository extends Mock implements ProfileRepository {}

Meal _meal(String type, double baseCal, double portion) => Meal(
      id: 'x',
      name: 'm',
      mealType: type,
      portion: portion,
      perPortion: Nutrition(
        calories: baseCal,
        proteinG: 10,
        carbsG: 20,
        fatG: 5,
        fiberG: 1,
        sugarG: 2,
        sodiumMg: 100,
      ),
      loggedAt: DateTime.utc(2026, 12, 27, 10),
    );

Profile _profile() => Profile.fromJson({
      'user_id': 'u1',
      'timezone': 'Asia/Jakarta',
      'daily_calorie_target': 2000,
      'protein_target_g': 150,
      'carbs_target_g': 200,
      'fat_target_g': 67,
      'sugar_target_g': 35,
      'target_source': 'ai',
      'activity_level': 'moderate',
      'goal': 'lose_weight',
    });

void main() {
  ProviderContainer makeContainer({
    required MealRepository mealRepo,
    required ProfileRepository profileRepo,
  }) =>
      ProviderContainer(
        overrides: [
          mealRepositoryProvider.overrideWithValue(mealRepo),
          profileRepositoryProvider.overrideWithValue(profileRepo),
        ],
      );

  test('summary computes totals = sum(base*portion) and targets from profile',
      () async {
    final mealRepo = MockMealRepository();
    final profileRepo = MockProfileRepository();
    when(() => mealRepo.listInRange(any(), any())).thenAnswer(
      (_) async => [_meal('breakfast', 300, 1), _meal('lunch', 500, 1.5)],
    );
    when(() => profileRepo.get()).thenAnswer((_) async => _profile());

    final container = makeContainer(mealRepo: mealRepo, profileRepo: profileRepo);
    final summary = await container.read(todayProvider.future);

    // 300*1 + 500*1.5 = 300 + 750 = 1050
    expect(summary!.totals.calories, 1050);
    expect(summary.targets.calories, 2000);
    expect(summary.targets.proteinG, 150);
    expect(summary.targets.sugarG, 35);
    expect(summary.targetSource, 'ai');
    expect(summary.timezone, 'Asia/Jakarta');
  });

  test('byMealType buckets calories per meal type', () async {
    final mealRepo = MockMealRepository();
    final profileRepo = MockProfileRepository();
    when(() => mealRepo.listInRange(any(), any())).thenAnswer(
      (_) async => [
        _meal('breakfast', 300, 1),
        _meal('lunch', 500, 1),
        _meal('lunch', 200, 1),
        _meal('snack', 100, 1),
      ],
    );
    when(() => profileRepo.get()).thenAnswer((_) async => _profile());

    final container = makeContainer(mealRepo: mealRepo, profileRepo: profileRepo);
    final summary = await container.read(todayProvider.future);

    expect(summary!.byMealType['breakfast'], 300);
    expect(summary.byMealType['lunch'], 700);
    expect(summary.byMealType['snack'], 100);
    expect(summary.byMealType.containsKey('dinner'), isFalse);
  });

  test('missing profile falls back to Asia/Jakarta and zero targets', () async {
    final mealRepo = MockMealRepository();
    final profileRepo = MockProfileRepository();
    when(() => mealRepo.listInRange(any(), any())).thenAnswer((_) async => []);
    when(() => profileRepo.get()).thenAnswer((_) async => null);

    final container = makeContainer(mealRepo: mealRepo, profileRepo: profileRepo);
    final summary = await container.read(todayProvider.future);

    expect(summary!.timezone, 'Asia/Jakarta');
    expect(summary.targets.calories, 0);
    expect(summary.totals.calories, 0);
    expect(summary.calorieProgress, 0);
  });

  test('calorieProgress = totals/targets', () async {
    final mealRepo = MockMealRepository();
    final profileRepo = MockProfileRepository();
    when(() => mealRepo.listInRange(any(), any()))
        .thenAnswer((_) async => [_meal('lunch', 1000, 1)]);
    when(() => profileRepo.get()).thenAnswer((_) async => _profile());

    final container = makeContainer(mealRepo: mealRepo, profileRepo: profileRepo);
    final summary = await container.read(todayProvider.future);

    expect(summary!.calorieProgress, closeTo(0.5, 0.001)); // 1000/2000
  });
}
