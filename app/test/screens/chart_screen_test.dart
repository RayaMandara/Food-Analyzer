import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_analyzer/food_theme.dart';
import 'package:food_analyzer/models/meal.dart';
import 'package:food_analyzer/models/nutrition.dart';
import 'package:food_analyzer/providers/today_provider.dart';
import 'package:food_analyzer/screens/chart/chart_screen.dart';
import 'package:material_ui/material_ui.dart';

class _FakeToday extends TodayController {
  _FakeToday(this.summary);
  final TodaySummary summary;
  @override
  Future<TodaySummary?> build() async => summary;
}

TodaySummary _sampleSummary() => TodaySummary(
  totals: const Nutrition(
    calories: 2150,
    proteinG: 80,
    carbsG: 185,
    fatG: 62,
    fiberG: 12,
    sugarG: 48,
    sodiumMg: 1200,
  ),
  targets: const Nutrition(
    calories: 2000,
    proteinG: 130,
    carbsG: 200,
    fatG: 65,
    fiberG: 0,
    sugarG: 35,
    sodiumMg: 0,
  ),
  byMealType: const {'lunch': 2150, 'snack': 300},
  meals: [
    Meal(
      id: 'm1',
      name: 'Nasi Padang',
      mealType: 'lunch',
      portion: 1,
      perPortion: const Nutrition(
        calories: 2150,
        proteinG: 80,
        carbsG: 185,
        fatG: 62,
        fiberG: 12,
        sugarG: 48,
        sodiumMg: 1200,
      ),
      loggedAt: DateTime.now(),
      source: 'manual',
    ),
  ],
  timezone: 'Asia/Jakarta',
  targetSource: 'ai',
  targetNote: 'Disesuaikan untuk turun berat aman.',
);

void main() {
  testWidgets(
    'Statistik shows 5 limits and warnings without Saran Coach or Per waktu makan on 320px',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 740));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            todayProvider.overrideWith(() => _FakeToday(_sampleSummary())),
          ],
          child: MaterialApp(theme: foodTheme(), home: const ChartScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      expect(find.text('Statistik'), findsOneWidget);
      expect(find.text('Kelebihan +150 kkal'), findsOneWidget);
      expect(find.text('Batas harian dari Coach'), findsOneWidget);
      expect(find.text('Kurang 50 g'), findsOneWidget); // protein 80/130
      expect(find.text('Kelebihan +13 g'), findsOneWidget); // sugar 48/35
      expect(find.text('Sesuai target'), findsNWidgets(2)); // carbs & fat
      expect(find.text('Saran Coach'), findsNothing);
      expect(find.text('Per waktu makan'), findsNothing);
    },
  );
}
