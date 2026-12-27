import '../models/meal.dart';
import '../models/nutrition.dart';

/// Scales [base] by [portion]. Returns a new value; [base] is never mutated.
Nutrition scalePortion(Nutrition base, double portion) => base * portion;

/// Totals across meals: each meal's **per-1-portion base × its portion**, summed.
///
/// This is the single source of truth for daily totals — never sum the raw
/// `perPortion` without applying `portion`, and never re-multiply stored values.
Nutrition sumMeals(List<Meal> meals) {
  var total = const Nutrition(
    calories: 0,
    proteinG: 0,
    carbsG: 0,
    fatG: 0,
    fiberG: 0,
    sugarG: 0,
    sodiumMg: 0,
  );
  for (final meal in meals) {
    total = total + meal.perPortion * meal.portion;
  }
  return total;
}
