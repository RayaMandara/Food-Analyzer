import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_analyzer/models/meal.dart';
import 'package:food_analyzer/models/nutrition.dart';
import 'package:food_analyzer/providers/repository_providers.dart';
import 'package:food_analyzer/screens/scan/manual_entry_screen.dart';
import 'package:food_analyzer/services/meal_repository.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

class MockMealRepository extends Mock implements MealRepository {}

void main() {
  setUpAll(() {
    registerFallbackValue(
      Meal(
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
      ),
    );
  });

  Future<void> pumpEntry(WidgetTester tester, MealRepository repo) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [mealRepositoryProvider.overrideWithValue(repo)],
        child: const MaterialApp(home: ManualEntryScreen()),
      ),
    );
  }

  testWidgets('renders form fields and Simpan button', (tester) async {
    await pumpEntry(tester, MockMealRepository());
    expect(find.text('Nama makanan'), findsOneWidget);
    expect(find.text('Kalori (kkal) per porsi'), findsOneWidget);
    expect(find.text('Gula (g)'), findsOneWidget);
    expect(find.text('Simpan'), findsOneWidget);
  });

  testWidgets('empty required fields block save', (tester) async {
    final repo = MockMealRepository();
    await pumpEntry(tester, repo);

    await tester.tap(find.text('Simpan'));
    await tester.pump();

    expect(find.text('Wajib diisi'), findsWidgets);
    verifyNever(() => repo.insert(any()));
  });

  testWidgets('keeps decimal input on failure and allows retry', (
    tester,
  ) async {
    final repo = MockMealRepository();
    when(() => repo.insert(any())).thenThrow(Exception('offline'));
    await pumpEntry(tester, repo);
    await tester.enterText(find.byType(TextFormField).first, 'Nasi');
    final field = find.byType(TextFormField).at(1);
    for (final bad in ['NaN', '-2', 'Infinity']) {
      await tester.enterText(field, bad);
      await tester.tap(find.text('Simpan'));
      await tester.pump();
      expect(find.text('Angka ≥ 0'), findsOneWidget);
    }
    verifyNever(() => repo.insert(any()));
    await tester.enterText(field, '125,5');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.textContaining('belum tersimpan'), findsOneWidget);
    expect(find.text('125,5'), findsOneWidget);
    when(() => repo.insert(any())).thenAnswer((_) async => _meal());
    await tester.tap(find.text('Simpan'));
    await tester.pump();
    final attempts = verify(() => repo.insert(captureAny())).captured
        .cast<Meal>();
    expect(attempts.map((e) => e.perPortion.calories), [125.5, 125.5]);
  });
  testWidgets('valid form inserts a manual meal', (tester) async {
    final repo = MockMealRepository();
    when(() => repo.insert(any())).thenAnswer((_) async => _meal());

    await pumpEntry(tester, repo);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nama makanan'),
      'Nasi',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Kalori (kkal) per porsi'),
      '300',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Protein (g)'),
      '5',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Gula (g)'),
      '8,5',
    );
    await tester.tap(find.text('Simpan'));
    await tester.pump();

    final captured =
        verify(() => repo.insert(captureAny())).captured.single as Meal;
    expect(captured.name, 'Nasi');
    expect(captured.perPortion.calories, 300);
    expect(captured.perPortion.sugarG, 8.5);
    expect(captured.source, 'manual');
    expect(captured.portion, 1);
  });
}

Meal _meal() => Meal(
  id: 'm1',
  name: 'Nasi',
  mealType: 'snack',
  portion: 1,
  perPortion: const Nutrition(
    calories: 300,
    proteinG: 5,
    carbsG: 60,
    fatG: 2,
    fiberG: 0,
    sugarG: 0,
    sodiumMg: 0,
  ),
  loggedAt: DateTime.utc(2026, 12, 27),
  source: 'manual',
);
