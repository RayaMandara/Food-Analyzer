import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../logic/target_calc.dart';
import '../models/profile.dart';
import 'repository_providers.dart';

final profileProvider =
    AsyncNotifierProvider<ProfileController, Profile?>(ProfileController.new);

class ProfileController extends AsyncNotifier<Profile?> {
  @override
  Future<Profile?> build() async {
    try {
      return await ref.read(profileRepositoryProvider).get();
    } catch (_) {
      return null;
    }
  }

  /// Saves the profile. When [Profile.targetSource] is `auto`, calorie/macro
  /// targets are recomputed from the body data before persisting.
  Future<void> save(Profile profile) async {
    final toSave =
        profile.targetSource == 'auto' ? _recomputeTargets(profile) : profile;
    final saved = await ref.read(profileRepositoryProvider).upsert(toSave);
    state = AsyncData(saved);
  }

  Profile _recomputeTargets(Profile p) {
    final birth = p.birthDate;
    final weight = p.weightKg;
    final height = p.heightCm;
    if (birth == null || weight == null || height == null) return p;

    final age = _age(birth);
    final b = bmr(
      weightKg: weight,
      heightCm: height,
      age: age,
      sex: p.sex ?? 'male',
    );
    final t = tdee(b, p.activityLevel);
    final cal = calorieTarget(tdee: t, goal: p.goal);
    final macros = macroSplit(cal);
    return p.copyWith(
      dailyCalorieTarget: cal,
      proteinTargetG: macros.proteinG,
      carbsTargetG: macros.carbsG,
      fatTargetG: macros.fatG,
    );
  }

  static int _age(DateTime birth) {
    final now = DateTime.now();
    var age = now.year - birth.year;
    if (now.month < birth.month ||
        (now.month == birth.month && now.day < birth.day)) {
      age--;
    }
    return age;
  }
}
