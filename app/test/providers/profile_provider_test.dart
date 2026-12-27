import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_analyzer/models/profile.dart';
import 'package:food_analyzer/providers/profile_provider.dart';
import 'package:food_analyzer/providers/repository_providers.dart';
import 'package:food_analyzer/services/profile_repository.dart';
import 'package:mocktail/mocktail.dart';

class MockProfileRepository extends Mock implements ProfileRepository {}

Profile _autoProfile() => Profile.fromJson({
      'user_id': 'u1',
      'timezone': 'Asia/Jakarta',
      'sex': 'male',
      'birth_date': '1995-05-01',
      'height_cm': 170,
      'weight_kg': 70,
      'activity_level': 'moderate',
      'goal': 'lose_weight',
      'target_source': 'auto',
      'daily_calorie_target': 0,
    });

Profile _manualProfile() => Profile.fromJson({
      'user_id': 'u1',
      'timezone': 'Asia/Jakarta',
      'sex': 'male',
      'birth_date': '1995-05-01',
      'height_cm': 170,
      'weight_kg': 70,
      'activity_level': 'moderate',
      'goal': 'lose_weight',
      'target_source': 'manual',
      'daily_calorie_target': 1800,
      'protein_target_g': 140,
      'carbs_target_g': 180,
      'fat_target_g': 60,
    });

void main() {
  setUpAll(() {
    registerFallbackValue(Profile.fromJson({'user_id': 'fallback'}));
  });

  ProviderContainer makeContainer(ProfileRepository repo) =>
      ProviderContainer(
        overrides: [profileRepositoryProvider.overrideWithValue(repo)],
      );

  test('save with targetSource auto recomputes targets before upsert', () async {
    final repo = MockProfileRepository();
    when(() => repo.upsert(any())).thenAnswer((_) async => _autoProfile());
    when(() => repo.get()).thenAnswer((_) async => null);

    final container = makeContainer(repo);
    await container.read(profileProvider.notifier).save(_autoProfile());

    final captured =
        verify(() => repo.upsert(captureAny())).captured.single as Profile;
    expect(captured.targetSource, 'auto');
    // Targets must be non-zero (recomputed), not the 0 from the input.
    expect(captured.dailyCalorieTarget, greaterThan(0));
    expect(captured.proteinTargetG, greaterThan(0));
    expect(captured.carbsTargetG, greaterThan(0));
    expect(captured.fatTargetG, greaterThan(0));
  });

  test('save with manual keeps user-entered targets', () async {
    final repo = MockProfileRepository();
    when(() => repo.upsert(any())).thenAnswer((_) async => _manualProfile());
    when(() => repo.get()).thenAnswer((_) async => null);

    final container = makeContainer(repo);
    await container.read(profileProvider.notifier).save(_manualProfile());

    final captured =
        verify(() => repo.upsert(captureAny())).captured.single as Profile;
    expect(captured.targetSource, 'manual');
    expect(captured.dailyCalorieTarget, 1800); // unchanged
    expect(captured.proteinTargetG, 140); // unchanged
  });
}
