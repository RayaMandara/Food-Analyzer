import 'package:flutter_test/flutter_test.dart';
import 'package:food_analyzer/models/chat_message.dart';
import 'package:food_analyzer/models/meal.dart';
import 'package:food_analyzer/models/nutrition.dart';
import 'package:food_analyzer/models/profile.dart';

void main() {
  group('Nutrition', () {
    test('fromJson reads all macro fields (snake_case)', () {
      final n = Nutrition.fromJson({
        'calories': 530,
        'protein_g': 15,
        'carbs_g': 68,
        'fat_g': 20,
        'fiber_g': 3,
        'sugar_g': 4,
        'sodium_mg': 900,
      });
      expect(n.calories, 530);
      expect(n.proteinG, 15);
      expect(n.carbsG, 68);
      expect(n.fatG, 20);
      expect(n.fiberG, 3);
      expect(n.sugarG, 4);
      expect(n.sodiumMg, 900);
    });

    test('fromJson tolerates missing fields as zero', () {
      final n = Nutrition.fromJson({});
      expect(n.calories, 0);
      expect(n.sodiumMg, 0);
    });

    test('operator * scales every field, leaves original unchanged', () {
      const base = Nutrition(
        calories: 530,
        proteinG: 15,
        carbsG: 68,
        fatG: 20,
        fiberG: 3,
        sugarG: 4,
        sodiumMg: 900,
      );
      final scaled = base * 1.5;
      expect(scaled.calories, 795);
      expect(scaled.proteinG, 22.5);
      expect(base.calories, 530); // base untouched — anti double-count
    });

    test('operator + sums two nutritions', () {
      const a = Nutrition(
        calories: 100,
        proteinG: 10,
        carbsG: 0,
        fatG: 0,
        fiberG: 0,
        sugarG: 0,
        sodiumMg: 0,
      );
      final sum = a + a;
      expect(sum.calories, 200);
      expect(sum.proteinG, 20);
    });
  });

  group('Meal', () {
    test('totalCalories multiplies base by portion', () {
      final meal = Meal.fromJson({
        'id': '1',
        'name': 'Nasi goreng',
        'meal_type': 'lunch',
        'portion': 1.5,
        'calories': 530,
        'protein_g': 15,
        'carbs_g': 68,
        'fat_g': 20,
        'fiber_g': 3,
        'sugar_g': 4,
        'sodium_mg': 900,
        'logged_at': '2026-12-27T10:00:00Z',
      });
      expect(meal.totalCalories, 795); // 530 * 1.5
      expect(meal.perPortion.calories, 530); // base unchanged
      expect(meal.mealType, 'lunch');
    });

    test('portion defaults to 1 when absent', () {
      final meal = Meal.fromJson({
        'id': '2',
        'name': 'Buah',
        'meal_type': 'snack',
        'calories': 100,
        'logged_at': '2026-12-27T10:00:00Z',
      });
      expect(meal.portion, 1);
      expect(meal.totalCalories, 100);
    });

    test('toJson emits flat nutrition + portion for insert', () {
      final meal = Meal(
        id: '',
        name: 'Salad',
        mealType: 'dinner',
        portion: 2,
        perPortion: const Nutrition(
          calories: 200,
          proteinG: 5,
          carbsG: 20,
          fatG: 8,
          fiberG: 6,
          sugarG: 5,
          sodiumMg: 300,
        ),
        loggedAt: DateTime.utc(2026, 12, 27, 12),
        source: 'ai_photo',
        photoUrl: 'https://x/y.jpg',
      );
      final json = meal.toJson();
      expect(json['portion'], 2);
      expect(json['calories'], 200); // base, not 400
      expect(json['meal_type'], 'dinner');
      expect(json['source'], 'ai_photo');
      expect(json['photo_url'], 'https://x/y.jpg');
      expect(json.containsKey('id'), isFalse); // empty id omitted
    });
  });

  group('ChatMessage', () {
    test('fromJson parses role and content', () {
      final m = ChatMessage.fromJson({
        'id': 'c1',
        'role': 'assistant',
        'content': 'Halo!',
        'created_at': '2026-12-27T10:00:00Z',
      });
      expect(m.role, 'assistant');
      expect(m.content, 'Halo!');
      expect(m.isUser, isFalse);
    });
  });

  group('Profile', () {
    test('fromJson defaults timezone to Asia/Jakarta', () {
      final p = Profile.fromJson({'user_id': 'u1'});
      expect(p.timezone, 'Asia/Jakarta');
      expect(p.targetSource, 'auto');
      expect(p.goal, 'maintain');
    });

    test('fromJson parses targets and activity', () {
      final p = Profile.fromJson({
        'user_id': 'u1',
        'weight_kg': 70,
        'height_cm': 170,
        'activity_level': 'moderate',
        'goal': 'lose_weight',
        'daily_calorie_target': 2000,
        'protein_target_g': 150,
        'carbs_target_g': 200,
        'fat_target_g': 67,
        'sugar_target_g': 35,
        'target_note': 'Batas disesuaikan Coach.',
        'target_source': 'ai',
        'timezone': 'Asia/Jakarta',
      });
      expect(p.weightKg, 70);
      expect(p.heightCm, 170);
      expect(p.dailyCalorieTarget, 2000);
      expect(p.sugarTargetG, 35);
      expect(p.targetNote, 'Batas disesuaikan Coach.');
      expect(p.targetSource, 'ai');
    });

    test('copyWith changes only provided fields', () {
      final p = Profile.fromJson({'user_id': 'u1', 'weight_kg': 70});
      final p2 = p.copyWith(weightKg: 72, goal: 'gain_muscle');
      expect(p2.weightKg, 72);
      expect(p2.goal, 'gain_muscle');
      expect(p2.timezone, 'Asia/Jakarta'); // unchanged
    });
  });
}
