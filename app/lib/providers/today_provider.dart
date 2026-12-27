import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../logic/date_utils.dart';
import '../logic/nutrition_calc.dart';
import '../models/meal.dart';
import '../models/nutrition.dart';
import '../models/profile.dart';
import 'repository_providers.dart';

class TodaySummary {
  const TodaySummary({
    required this.totals,
    required this.targets,
    required this.byMealType,
    required this.meals,
    required this.timezone,
    this.targetSource = 'auto',
    this.targetNote,
  });

  final Nutrition totals;
  final Nutrition targets;

  /// calories per meal type: breakfast/lunch/dinner/snack
  final Map<String, double> byMealType;
  final List<Meal> meals;
  final String timezone;
  final String targetSource;
  final String? targetNote;

  double get calorieProgress =>
      targets.calories > 0 ? totals.calories / targets.calories : 0;
}

final todayProvider = AsyncNotifierProvider<TodayController, TodaySummary?>(
  TodayController.new,
);

class TodayController extends AsyncNotifier<TodaySummary?> {
  @override
  Future<TodaySummary?> build() => _load();

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_load);
  }

  Future<TodaySummary?> _load() async {
    Profile? profile;
    try {
      profile = await ref.read(profileRepositoryProvider).get();
    } catch (_) {
      profile = null;
    }

    final tz = profile?.timezone ?? 'Asia/Jakarta';
    final range = todayRangeUtc(tz);

    final meals = await ref
        .read(mealRepositoryProvider)
        .listInRange(range.start, range.end);
    final totals = sumMeals(meals);

    final targets = Nutrition(
      calories: (profile?.dailyCalorieTarget ?? 0).toDouble(),
      proteinG: profile?.proteinTargetG ?? 0,
      carbsG: profile?.carbsTargetG ?? 0,
      fatG: profile?.fatTargetG ?? 0,
      fiberG: 0,
      sugarG: profile?.sugarTargetG ?? 0,
      sodiumMg: 0,
    );

    final byMealType = <String, double>{};
    for (final m in meals) {
      byMealType[m.mealType] = (byMealType[m.mealType] ?? 0) + m.totalCalories;
    }

    return TodaySummary(
      totals: totals,
      targets: targets,
      byMealType: byMealType,
      meals: meals,
      timezone: tz,
      targetSource: profile?.targetSource ?? 'auto',
      targetNote: profile?.targetNote,
    );
  }
}
