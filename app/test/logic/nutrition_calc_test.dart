import 'package:flutter_test/flutter_test.dart';
import 'package:food_analyzer/logic/nutrition_calc.dart';
import 'package:food_analyzer/models/meal.dart';
import 'package:food_analyzer/models/nutrition.dart';

Nutrition _n(double cal) => Nutrition(
      calories: cal,
      proteinG: 10,
      carbsG: 20,
      fatG: 5,
      fiberG: 1,
      sugarG: 2,
      sodiumMg: 100,
    );

Meal _meal(double baseCal, double portion) => Meal(
      id: 'x',
      name: 'm',
      mealType: 'lunch',
      portion: portion,
      perPortion: _n(baseCal),
      loggedAt: DateTime.utc(2026, 12, 27),
    );

void main() {
  group('scalePortion', () {
    test('returns scaled copy and leaves base untouched', () {
      final base = _n(530);
      final scaled = scalePortion(base, 1.5);
      expect(scaled.calories, 795);
      expect(base.calories, 530); // anti double-count
    });

    test('portion 1 is identity', () {
      final base = _n(530);
      expect(scalePortion(base, 1).calories, 530);
    });

    test('portion 0 zeroes nutrition', () {
      expect(scalePortion(_n(530), 0).calories, 0);
    });
  });

  group('sumMeals', () {
    test('applies portion per meal then sums', () {
      // A: 530 * 1.5 = 795, B: 300 * 1 = 300 → 1095
      final total = sumMeals([_meal(530, 1.5), _meal(300, 1)]);
      expect(total.calories, 1095);
    });

    test('empty list returns zeros', () {
      final total = sumMeals([]);
      expect(total.calories, 0);
      expect(total.proteinG, 0);
    });

    test('sums macros too, not just calories', () {
      final total = sumMeals([_meal(100, 2)]);
      expect(total.proteinG, 20); // 10 * 2
      expect(total.calories, 200);
    });
  });
}
