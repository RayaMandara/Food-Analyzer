import 'package:flutter_test/flutter_test.dart';
import 'package:food_analyzer/logic/week_utils.dart';
import 'package:food_analyzer/models/meal.dart';
import 'package:food_analyzer/models/nutrition.dart';

Meal _meal(DateTime loggedAtUtc, double cal) => Meal(
      id: 'x',
      name: 'm',
      mealType: 'lunch',
      portion: 1,
      perPortion: Nutrition(
        calories: cal,
        proteinG: 0,
        carbsG: 0,
        fatG: 0,
        fiberG: 0,
        sugarG: 0,
        sodiumMg: 0,
      ),
      loggedAt: loggedAtUtc,
    );

void main() {
  // "now" = 2026-12-27 12:00 UTC. In Jakarta that's 2026-12-27 19:00 (today).
  final now = DateTime.utc(2026, 12, 27, 12);

  group('lastSevenDays', () {
    test('returns 7 entries oldest → newest, zero-filled', () {
      final days = lastSevenDays(const [], 'Asia/Jakarta', now: now);
      expect(days.length, 7);
      expect(days.first.date, DateTime(2026, 12, 21)); // 6 days ago
      expect(days.last.date, DateTime(2026, 12, 27)); // today
      expect(days.every((d) => d.calories == 0), isTrue);
    });

    test('buckets meals into correct local day', () {
      // Meal at 2026-12-26 17:30 UTC = 2026-12-27 00:30 Jakarta → today.
      final lateNight = _meal(DateTime.utc(2026, 12, 26, 17, 30), 500);
      // Meal at 2026-12-26 10:00 UTC = 2026-12-26 17:00 Jakarta → yesterday.
      final yesterday = _meal(DateTime.utc(2026, 12, 26, 10, 0), 300);

      final days =
          lastSevenDays([lateNight, yesterday], 'Asia/Jakarta', now: now);

      final today = days.last;
      final yday = days[days.length - 2];
      expect(today.date, DateTime(2026, 12, 27));
      expect(today.calories, 500); // late-night → today (local)
      expect(yday.date, DateTime(2026, 12, 26));
      expect(yday.calories, 300); // → yesterday (local)
    });

    test('sums multiple meals on the same day', () {
      final m1 = _meal(DateTime.utc(2026, 12, 27, 1, 0), 300);
      final m2 = _meal(DateTime.utc(2026, 12, 27, 8, 0), 700);
      final days = lastSevenDays([m1, m2], 'Asia/Jakarta', now: now);
      expect(days.last.calories, 1000);
    });

    test('UTC timezone buckets by UTC day', () {
      // 2026-12-26 17:30 UTC is Dec 26 in UTC (not Dec 27).
      final meal = _meal(DateTime.utc(2026, 12, 26, 17, 30), 500);
      final days = lastSevenDays([meal], 'UTC', now: now);
      final dec26 = days.firstWhere((d) => d.date == DateTime(2026, 12, 26));
      expect(dec26.calories, 500);
    });

    test('meals older than 7 days are excluded', () {
      final old = _meal(DateTime.utc(2026, 12, 10, 5, 0), 999);
      final days = lastSevenDays([old], 'Asia/Jakarta', now: now);
      expect(days.every((d) => d.calories == 0), isTrue);
    });
  });
}
