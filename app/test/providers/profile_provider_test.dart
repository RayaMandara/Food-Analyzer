import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_analyzer/models/profile.dart';
import 'package:food_analyzer/providers/profile_provider.dart';
import 'package:food_analyzer/providers/repository_providers.dart';
import 'package:food_analyzer/services/mimo_api.dart';
import 'package:food_analyzer/services/profile_repository.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class MockProfileRepository extends Mock implements ProfileRepository {}

Profile _autoProfile() => Profile.fromJson({
      'user_id': 'u1',
      'timezone': 'Asia/Jakarta',
      'sex': 'male',
      'birth_date': '2008-05-01',
      'height_cm': 170,
      'weight_kg': 85,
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
      'sugar_target_g': 30,
    });

void main() {
  setUpAll(() {
    registerFallbackValue(Profile.fromJson({'user_id': 'fallback'}));
  });

  ProviderContainer makeContainer(ProfileRepository repo, MimoApi mimo) =>
      ProviderContainer(
        overrides: [
          profileRepositoryProvider.overrideWithValue(repo),
          mimoApiProvider.overrideWithValue(mimo),
        ],
      );

  test('save with auto calls Coach AI and persists all 5 limits', () async {
    final repo = MockProfileRepository();
    when(() => repo.upsert(any()))
        .thenAnswer((inv) async => inv.positionalArguments.first as Profile);
    when(() => repo.get()).thenAnswer((_) async => null);
    final mimo = MimoApi(
      invoke: (name, {body}) async => FunctionResponse(
        status: 200,
        data: {
          'daily_calorie_target': 2100,
          'protein_target_g': 145,
          'carbs_target_g': 220,
          'fat_target_g': 65,
          'sugar_target_g': 38,
          'note': 'Batas dari Coach.',
          'source': 'ai',
        },
      ),
    );

    final container = makeContainer(repo, mimo);
    await container.read(profileProvider.notifier).save(_autoProfile());

    final captured =
        verify(() => repo.upsert(captureAny())).captured.single as Profile;
    expect(captured.targetSource, 'ai');
    expect(captured.dailyCalorieTarget, 2100);
    expect(captured.proteinTargetG, 145);
    expect(captured.carbsTargetG, 220);
    expect(captured.fatTargetG, 65);
    expect(captured.sugarTargetG, 38);
    expect(captured.targetNote, 'Batas dari Coach.');
  });

  test('save with auto falls back to baseline formula if Coach fails', () async {
    final repo = MockProfileRepository();
    when(() => repo.upsert(any()))
        .thenAnswer((inv) async => inv.positionalArguments.first as Profile);
    when(() => repo.get()).thenAnswer((_) async => null);
    final failing = MimoApi(invoke: (_, {body}) async => throw Exception('down'));

    final container = makeContainer(repo, failing);
    await container.read(profileProvider.notifier).save(_autoProfile());

    final captured =
        verify(() => repo.upsert(captureAny())).captured.single as Profile;
    expect(captured.targetSource, 'auto');
    expect(captured.dailyCalorieTarget, greaterThan(0));
    expect(captured.proteinTargetG, greaterThan(0));
    expect(captured.carbsTargetG, greaterThan(0));
    expect(captured.fatTargetG, greaterThan(0));
    expect(captured.sugarTargetG, greaterThan(0));
  });

  test('save with manual keeps user-entered targets', () async {
    final repo = MockProfileRepository();
    when(() => repo.upsert(any())).thenAnswer((_) async => _manualProfile());
    when(() => repo.get()).thenAnswer((_) async => null);
    final mimo = MimoApi(invoke: (_, {body}) async => throw Exception('unused'));

    final container = makeContainer(repo, mimo);
    await container.read(profileProvider.notifier).save(_manualProfile());

    final captured =
        verify(() => repo.upsert(captureAny())).captured.single as Profile;
    expect(captured.targetSource, 'manual');
    expect(captured.dailyCalorieTarget, 1800);
    expect(captured.proteinTargetG, 140);
    expect(captured.sugarTargetG, 30);
  });
}
