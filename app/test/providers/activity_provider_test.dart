import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_analyzer/providers/activity_provider.dart';
import 'package:food_analyzer/providers/repository_providers.dart';
import 'package:food_analyzer/services/exercise_repository.dart';
import 'package:food_analyzer/services/profile_repository.dart';
import 'package:food_analyzer/services/water_repository.dart';
import 'package:mocktail/mocktail.dart';

class MockWaterRepository extends Mock implements WaterRepository {}

class MockExerciseRepository extends Mock implements ExerciseRepository {}

class MockProfileRepository extends Mock implements ProfileRepository {}

void main() {
  late MockProfileRepository profile;

  setUp(() {
    profile = MockProfileRepository();
    // No profile → today range falls back to Asia/Jakarta (no Supabase access).
    when(() => profile.get()).thenAnswer((_) async => null);
  });

  ProviderContainer makeContainer({
    WaterRepository? water,
    ExerciseRepository? exercise,
  }) {
    return ProviderContainer(
      overrides: [
        if (water != null) waterRepositoryProvider.overrideWithValue(water),
        if (exercise != null)
          exerciseRepositoryProvider.overrideWithValue(exercise),
        profileRepositoryProvider.overrideWithValue(profile),
      ],
    );
  }

  final t = DateTime.utc(2026, 12, 27, 10);

  group('water', () {
    test('sums today entries into totalMl', () async {
      final water = MockWaterRepository();
      when(() => water.listInRange(any(), any())).thenAnswer(
        (_) async => [
          WaterEntry(id: 'w1', amountMl: 250, loggedAt: t),
          WaterEntry(id: 'w2', amountMl: 500, loggedAt: t),
        ],
      );

      final container = makeContainer(water: water);
      final state = await container.read(waterProvider.future);

      expect(state.totalMl, 750);
      expect(state.entries.length, 2);
    });

    test('no entries → zero total, progress 0', () async {
      final water = MockWaterRepository();
      when(() => water.listInRange(any(), any())).thenAnswer((_) async => []);

      final container = makeContainer(water: water);
      final state = await container.read(waterProvider.future);

      expect(state.totalMl, 0);
      expect(state.progress, 0);
    });
  });

  group('exercise', () {
    test('sums calories_burned into totalBurned', () async {
      final exercise = MockExerciseRepository();
      when(() => exercise.listInRange(any(), any())).thenAnswer(
        (_) async => [
          ExerciseEntry(
            id: 'e1',
            name: 'Lari',
            durationMin: 30,
            caloriesBurned: 250,
            loggedAt: t,
          ),
          ExerciseEntry(
            id: 'e2',
            name: 'Renang',
            durationMin: 20,
            caloriesBurned: 180,
            loggedAt: t,
          ),
        ],
      );

      final container = makeContainer(exercise: exercise);
      final state = await container.read(exerciseProvider.future);

      expect(state.totalBurned, 430);
      expect(state.entries.length, 2);
    });

    test('no entries → zero burned', () async {
      final exercise = MockExerciseRepository();
      when(() => exercise.listInRange(any(), any())).thenAnswer((_) async => []);

      final container = makeContainer(exercise: exercise);
      final state = await container.read(exerciseProvider.future);

      expect(state.totalBurned, 0);
    });
  });
}
