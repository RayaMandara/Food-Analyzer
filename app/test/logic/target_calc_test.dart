import 'package:flutter_test/flutter_test.dart';
import 'package:food_analyzer/logic/target_calc.dart';

void main() {
  group('bmr', () {
    test('male 70kg 170cm 30y = Mifflin-St Jeor', () {
      // 10*70 + 6.25*170 - 5*30 + 5 = 700 + 1062.5 - 150 + 5 = 1617.5
      expect(
        bmr(weightKg: 70, heightCm: 170, age: 30, sex: 'male'),
        closeTo(1617.5, 0.01),
      );
    });

    test('female uses -161 offset', () {
      // 700 + 1062.5 - 150 - 161 = 1451.5
      expect(
        bmr(weightKg: 70, heightCm: 170, age: 30, sex: 'female'),
        closeTo(1451.5, 0.01),
      );
    });
  });

  group('tdee', () {
    test('moderate = BMR * 1.55', () {
      expect(tdee(2000, 'moderate'), closeTo(3100, 0.01));
    });

    test('sedentary = BMR * 1.2', () {
      expect(tdee(2000, 'sedentary'), closeTo(2400, 0.01));
    });

    test('unknown activity falls back to sedentary factor', () {
      expect(tdee(2000, 'bogus'), closeTo(2400, 0.01));
    });
  });

  group('calorieTarget', () {
    test('lose_weight = TDEE - 500', () {
      expect(calorieTarget(tdee: 2500, goal: 'lose_weight'), 2000);
    });

    test('maintain = TDEE', () {
      expect(calorieTarget(tdee: 2500, goal: 'maintain'), 2500);
    });

    test('gain_muscle = TDEE + 300', () {
      expect(calorieTarget(tdee: 2500, goal: 'gain_muscle'), 2800);
    });
  });

  group('macroSplit', () {
    test('2000 kcal → P150 C200 F67', () {
      final m = macroSplit(2000);
      expect(m.proteinG, closeTo(150, 0.01)); // 30%*2000/4
      expect(m.carbsG, closeTo(200, 0.01)); // 40%*2000/4
      expect(m.fatG, closeTo(66.67, 0.01)); // 30%*2000/9
    });

    test('0 calories → all zero', () {
      final m = macroSplit(0);
      expect(m.proteinG, 0);
      expect(m.carbsG, 0);
      expect(m.fatG, 0);
    });
  });
}
