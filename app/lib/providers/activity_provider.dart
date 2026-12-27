import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../logic/date_utils.dart';
import '../services/exercise_repository.dart';
import '../services/water_repository.dart';
import 'repository_providers.dart';

class WaterState {
  const WaterState({
    this.totalMl = 0,
    this.goalMl = 2000,
    this.entries = const [],
  });

  final double totalMl;
  final double goalMl;
  final List<WaterEntry> entries;

  double get progress => goalMl > 0 ? totalMl / goalMl : 0;
}

class ExerciseState {
  const ExerciseState({this.totalBurned = 0, this.entries = const []});

  final double totalBurned;
  final List<ExerciseEntry> entries;
}

final waterProvider =
    AsyncNotifierProvider<WaterController, WaterState>(WaterController.new);

final exerciseProvider =
    AsyncNotifierProvider<ExerciseController, ExerciseState>(
  ExerciseController.new,
);

/// Today's UTC range using the user's profile timezone (default Asia/Jakarta).
Future<({DateTime start, DateTime end})> _todayRangeFor(Ref ref) async {
  var tz = 'Asia/Jakarta';
  try {
    final profile = await ref.read(profileRepositoryProvider).get();
    if (profile != null) tz = profile.timezone;
  } catch (_) {}
  return todayRangeUtc(tz);
}

class WaterController extends AsyncNotifier<WaterState> {
  @override
  Future<WaterState> build() => _load();

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_load);
  }

  Future<void> add(double amountMl) async {
    await ref.read(waterRepositoryProvider).add(amountMl);
    await refresh();
  }

  Future<void> remove(String id) async {
    await ref.read(waterRepositoryProvider).delete(id);
    await refresh();
  }

  Future<WaterState> _load() async {
    final range = await _todayRangeFor(ref);
    List<WaterEntry> entries;
    try {
      entries = await ref
          .read(waterRepositoryProvider)
          .listInRange(range.start, range.end);
    } catch (_) {
      entries = const [];
    }
    final total = entries.fold<double>(0, (s, e) => s + e.amountMl);
    return WaterState(totalMl: total, entries: entries);
  }
}

class ExerciseController extends AsyncNotifier<ExerciseState> {
  @override
  Future<ExerciseState> build() => _load();

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_load);
  }

  Future<void> add({
    required String name,
    required double durationMin,
    required double caloriesBurned,
  }) async {
    await ref.read(exerciseRepositoryProvider).add(
          name: name,
          durationMin: durationMin,
          caloriesBurned: caloriesBurned,
        );
    await refresh();
  }

  Future<ExerciseState> _load() async {
    final range = await _todayRangeFor(ref);
    List<ExerciseEntry> entries;
    try {
      entries = await ref
          .read(exerciseRepositoryProvider)
          .listInRange(range.start, range.end);
    } catch (_) {
      entries = const [];
    }
    final total = entries.fold<double>(0, (s, e) => s + e.caloriesBurned);
    return ExerciseState(totalBurned: total, entries: entries);
  }
}
