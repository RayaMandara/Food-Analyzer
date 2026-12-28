import '../test_chat.dart';

import 'package:material_ui/material_ui.dart' show MaterialApp, Scaffold;
import 'package:food_analyzer/screens/chat/widgets/nutrition_card.dart';

import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_analyzer/models/meal.dart';
import 'package:food_analyzer/models/nutrition.dart';
import 'package:food_analyzer/providers/chat_provider.dart';
import 'package:food_analyzer/providers/repository_providers.dart';
import 'package:food_analyzer/services/meal_repository.dart';
import 'package:food_analyzer/services/mimo_api.dart';
import 'package:food_analyzer/services/storage_service.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class MockMealRepository extends Mock implements MealRepository {}

class MockStorageService extends Mock implements StorageService {}

MimoApi _fakeMimo(String reply) => MimoApi(
  invoke: (name, {body}) async =>
      FunctionResponse(status: 200, data: {'reply': reply}),
);

MimoApi _fakeAnalyze() => MimoApi(
  invoke: (name, {body}) async {
    expect(name, 'analyze');
    return FunctionResponse(
      status: 200,
      data: {
        'name': 'Nasi goreng',
        'portion_estimate': 1,
        'calories': 530,
        'protein_g': 15,
        'carbs_g': 68,
        'fat_g': 20,
        'fiber_g': 3,
        'sugar_g': 4,
        'sodium_mg': 900,
        'photo_url': 'u1/p.jpg',
        'coach_note': 'tinggal 760 kkal',
      },
    );
  },
);

ProviderContainer _container({
  MimoApi? mimo,
  MealRepository? mealRepo,
  StorageService? storage,
}) {
  final overrides = <Override>[
    chatRepositoryProvider.overrideWithValue(testChat()),
  ];
  if (mimo != null) overrides.add(mimoApiProvider.overrideWithValue(mimo));
  if (mealRepo != null) {
    overrides.add(mealRepositoryProvider.overrideWithValue(mealRepo));
  }
  if (storage != null) {
    overrides.add(storageServiceProvider.overrideWithValue(storage));
  }
  return ProviderContainer(overrides: overrides);
}

void main() {
  setUpAll(() {
    registerFallbackValue(Uint8List(0));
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

  final bytes = Uint8List.fromList([1, 2, 3]);

  group('sendText', () {
    test('blocked reply stays out of local memory', () async {
      final container = _container(
        mimo: MimoApi(
          invoke: (name, {body}) async => FunctionResponse(
            status: 200,
            data: {'blocked': true, 'reply': 'Di luar topik'},
          ),
        ),
      );
      final controller = container.read(chatProvider.notifier);
      await controller.sendText('Buat website');
      expect(container.read(chatProvider).items.last.text, 'Di luar topik');
      expect(await container.read(chatRepositoryProvider).history(), isEmpty);
    });
    test('appends user then assistant message', () async {
      final container = _container(mimo: _fakeMimo('Halo! Sudah 1240 kkal.'));
      final controller = container.read(chatProvider.notifier);

      await controller.sendText('hai');

      final state = container.read(chatProvider);
      expect(state.items.length, 2);
      expect(state.items[0].isUser, isTrue);
      expect(state.items[0].text, 'hai');
      expect(state.items[1].isUser, isFalse);
      expect(state.items[1].text, 'Halo! Sudah 1240 kkal.');
      expect(state.loading, isFalse);
    });

    test('trims and ignores empty input', () async {
      final container = _container(mimo: _fakeMimo('x'));
      final controller = container.read(chatProvider.notifier);

      await controller.sendText('   ');
      expect(container.read(chatProvider).items, isEmpty);
    });

    test('shows error bubble when api throws', () async {
      final failing = MimoApi(
        invoke: (name, {body}) async => throw Exception('boom'),
      );
      final container = _container(mimo: failing);
      final controller = container.read(chatProvider.notifier);

      await controller.sendText('hai');

      final state = container.read(chatProvider);
      expect(state.items.length, 2);
      expect(state.items[1].text, contains('belum bisa menjawab'));
      expect(state.loading, isFalse);
    });
  });

  group('sendPhoto', () {
    test('analyzes and shows preview WITHOUT saving a meal', () async {
      final mealRepo = MockMealRepository();
      final storage = MockStorageService();
      when(() => storage.saveMealPhoto(any(), any())).thenAnswer((_) async {});
      when(() => mealRepo.insert(any())).thenAnswer(
        (_) async => Meal(
          id: 'm1',
          name: 'x',
          mealType: 'lunch',
          portion: 1,
          perPortion: Nutrition(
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

      final container = _container(
        mimo: _fakeAnalyze(),
        mealRepo: mealRepo,
        storage: storage,
      );
      final controller = container.read(chatProvider.notifier);

      await controller.sendPhoto(bytes, 'image/jpeg');

      final state = container.read(chatProvider);
      expect(state.items.length, 2); // [sent photo, preview card]
      expect(state.items[0].imageBytes, isNotNull); // photo shown
      expect(state.items[1].isAnalysis, isTrue);
      expect(state.items[1].analysis!.name, 'Nasi goreng');
      expect(state.items[1].saved, isFalse);
      expect(state.loading, isFalse);
      verifyNever(() => mealRepo.insert(any()));
      verifyNever(() => storage.saveMealPhoto(any(), any()));
    });
  });

  testWidgets('save bubble retries a failed insert and confirms success', (
    tester,
  ) async {
    final repo = MockMealRepository();
    final storage = MockStorageService();
    when(() => storage.saveMealPhoto(any(), any())).thenAnswer((_) async {});
    when(() => repo.insert(any())).thenThrow(Exception('offline'));
    final container = _container(
      mimo: _fakeAnalyze(),
      mealRepo: repo,
      storage: storage,
    );
    final controller = container.read(chatProvider.notifier);
    await tester.runAsync(() => controller.sendPhoto(bytes, 'image/jpeg'));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: Consumer(
              builder: (_, ref, child) => NutritionCard(
                item: ref.watch(chatProvider).items[1],
                onSave: () => controller.saveAnalysis(1),
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('Komentar Coach'), findsOneWidget);
    await tester.tap(find.text('Simpan makanan'));
    await tester.pumpAndSettle();
    when(() => repo.insert(any()))
        .thenAnswer((call) async => call.positionalArguments.first as Meal);
    await tester.tap(find.text('Gagal menyimpan. Coba lagi'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pumpAndSettle();
    expect(find.text('Tersimpan di jurnal'), findsOneWidget);
    verify(() => repo.insert(any())).called(2);
  });
  group('saveAnalysis', () {
    test(
      'local write failure leaves the journal saved without a second insert',
      () async {
        final repo = MockMealRepository();
        final storage = MockStorageService();
        when(() => storage.saveMealPhoto(any(), any()))
            .thenThrow(Exception('storage full'));
        when(() => repo.insert(any()))
            .thenAnswer((call) async => call.positionalArguments.first as Meal);
        final container = _container(
          mimo: _fakeAnalyze(),
          mealRepo: repo,
          storage: storage,
        );
        final controller = container.read(chatProvider.notifier);
        final pending = controller.sendPhoto(bytes, 'image/jpeg');
        expect(container.read(chatProvider).analyzingPhoto, isTrue);
        await pending;
        expect(container.read(chatProvider).analyzingPhoto, isFalse);
        await controller.saveAnalysis(1);
        await controller.saveAnalysis(1);
        final item = container.read(chatProvider).items[1];
        expect(item.saved, isTrue);
        expect(item.photoFailed, isTrue);
        verify(() => repo.insert(any())).called(1);
      },
    );
    test('inserts meal with base nutrition and chosen portion', () async {
      final mealRepo = MockMealRepository();
      final storage = MockStorageService();
      when(() => storage.saveMealPhoto(any(), any())).thenAnswer((_) async {});
      when(() => mealRepo.insert(any())).thenAnswer(
        (_) async => Meal(
          id: 'm1',
          name: 'Nasi goreng',
          mealType: 'lunch',
          portion: 1.5,
          perPortion: Nutrition(
            calories: 530,
            proteinG: 15,
            carbsG: 68,
            fatG: 20,
            fiberG: 3,
            sugarG: 4,
            sodiumMg: 900,
          ),
          loggedAt: DateTime.utc(2026, 12, 27),
        ),
      );

      final container = _container(
        mimo: _fakeAnalyze(),
        mealRepo: mealRepo,
        storage: storage,
      );
      final controller = container.read(chatProvider.notifier);

      await controller.sendPhoto(bytes, 'image/jpeg');
      // Adjust portion to 1.5 before saving.
      controller.updateAnalysisPortion(1, 1.5);
      expect(container.read(chatProvider).items[1].portion, 1.5);

      final saving = controller.saveAnalysis(1);
      expect(container.read(chatProvider).items[1].saving, isTrue);
      controller.updateAnalysisPortion(1, 3);
      await controller.saveAnalysis(1);
      await saving;
      expect(container.read(chatProvider).items[1].saving, isFalse);
      expect(container.read(chatProvider).items[1].portion, 1.5);

      final captured =
          verify(() => mealRepo.insert(captureAny())).captured.single as Meal;
      expect(captured.portion, 1.5);
      expect(captured.perPortion.calories, 530); // base unchanged
      expect(captured.totalCalories, 795); // 530 * 1.5
      expect(captured.source, 'ai_photo');
      expect(captured.photoUrl, isNull);
      verify(() => storage.saveMealPhoto('m1', bytes)).called(1);
      expect(container.read(chatProvider).items[1].saved, isTrue);
    });

    test('portion adjustment does not mutate the analysis base', () async {
      final mealRepo = MockMealRepository();
      final storage = MockStorageService();
      when(() => storage.saveMealPhoto(any(), any())).thenAnswer((_) async {});

      final container = _container(
        mimo: _fakeAnalyze(),
        mealRepo: mealRepo,
        storage: storage,
      );
      final controller = container.read(chatProvider.notifier);

      await controller.sendPhoto(bytes, 'image/jpeg');
      final baseBefore = container
          .read(chatProvider)
          .items[1]
          .analysis!
          .perPortion
          .calories;

      controller.updateAnalysisPortion(1, 2.0);
      controller.updateAnalysisPortion(1, 0.5);

      final baseAfter = container
          .read(chatProvider)
          .items[1]
          .analysis!
          .perPortion
          .calories;
      expect(baseAfter, baseBefore); // base never mutated
      expect(container.read(chatProvider).items[1].portion, 0.5);
    });
  });
}
