import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_analyzer/providers/activity_provider.dart';
import 'package:food_analyzer/providers/repository_providers.dart';
import 'package:food_analyzer/services/exercise_repository.dart';
import 'package:food_analyzer/services/profile_repository.dart';
import 'package:mocktail/mocktail.dart';

class MockExerciseRepository extends Mock implements ExerciseRepository {}

class MockProfileRepository extends Mock implements ProfileRepository {}

void main() {
  late MockProfileRepository profile;

  setUp(() {
    profile = MockProfileRepository();
    // No profile → today range falls back to Asia/Jakarta (no Supabase access).
    when(() => profile.get()).thenAnswer((_) async => null);
  });

  ProviderContainer makeContainer({ExerciseRepository? exercise}) {
    return ProviderContainer(
      overrides: [
        if (exercise != null)
          exerciseRepositoryProvider.overrideWithValue(exercise),
        profileRepositoryProvider.overrideWithValue(profile),
      ],
    );
  }

  final t = DateTime.now().toUtc();

  test('seven days respect Jakarta midnight and year change', () {
    final now = DateTime.utc(2027, 1, 1, 1);
    ExerciseEntry session(DateTime time) => ExerciseEntry(
      id: 's',
      name: 'Jalan',
      durationMin: 15,
      caloriesBurned: 0,
      loggedAt: time,
    );
    final days = exerciseWeek(now, 'Asia/Jakarta', [
      session(DateTime.utc(2026, 12, 31, 16, 59)),
      session(DateTime.utc(2026, 12, 31, 17)),
      session(now),
      session(now.subtract(const Duration(days: 7))),
    ]);
    expect(days.map((d) => d.minutes), [0, 0, 0, 0, 0, 15, 30]);
    expect(days.last.date.day, 1);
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
      when(() => exercise.listInRange(any(), any()))
          .thenAnswer((_) async => []);

      final container = makeContainer(exercise: exercise);
      final state = await container.read(exerciseProvider.future);

      expect(state.totalBurned, 0);
    });
  });
}
