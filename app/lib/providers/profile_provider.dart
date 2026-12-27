import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../logic/target_calc.dart';
import '../models/profile.dart';
import 'repository_providers.dart';

final profileProvider = AsyncNotifierProvider<ProfileController, Profile?>(
  ProfileController.new,
);

class ProfileController extends AsyncNotifier<Profile?> {
  @override
  Future<Profile?> build() async {
    return ref.read(profileRepositoryProvider).get();
  }

  /// Saves the profile. When [Profile.targetSource] is `auto` or `ai`, daily
  /// limits are computed via Coach AI first, falling back to the baseline
  /// formula if Coach is unreachable.
  Future<void> save(Profile profile) async {
    final toSave = profile.targetSource == 'manual'
        ? profile
        : await _computeTargets(profile);
    final saved = await ref.read(profileRepositoryProvider).upsert(toSave);
    state = AsyncData(saved);
  }

  Future<Profile> _computeTargets(Profile p) async {
    final birth = p.birthDate;
    final weight = p.weightKg;
    final height = p.heightCm;
    if (birth == null || weight == null || height == null) return p;

    try {
      final ai = await ref.read(mimoApiProvider).calculateTargets(p);
      return p.copyWith(
        dailyCalorieTarget: ai.calories,
        proteinTargetG: ai.proteinG,
        carbsTargetG: ai.carbsG,
        fatTargetG: ai.fatG,
        sugarTargetG: ai.sugarG,
        targetNote: ai.note.isEmpty ? null : ai.note,
        targetSource: ai.source,
      );
    } catch (_) {
      return _recomputeBaseline(p);
    }
  }

  Profile _recomputeBaseline(Profile p) {
    final age = ageFromBirthDate(p.birthDate!);
    final b = bmr(
      weightKg: p.weightKg!,
      heightCm: p.heightCm!,
      age: age,
      sex: p.sex ?? 'male',
    );
    final t = tdee(b, p.activityLevel);
    final cal = calorieTarget(tdee: t, goal: p.goal);
    final floor = p.sex == 'female' ? 1200 : 1500;
    final safeCal = cal < floor ? floor : cal;
    final macros = macroSplit(safeCal);
    return p.copyWith(
      dailyCalorieTarget: safeCal,
      proteinTargetG: macros.proteinG,
      carbsTargetG: macros.carbsG,
      fatTargetG: macros.fatG,
      sugarTargetG: sugarTarget(safeCal),
      targetNote:
          'Dihitung dari rumus dasar karena Coach belum bisa dihubungi.',
      targetSource: 'auto',
    );
  }
}
