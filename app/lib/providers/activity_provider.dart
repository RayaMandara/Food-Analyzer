import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../logic/date_utils.dart';
import '../services/exercise_repository.dart';
import 'repository_providers.dart';

class ExerciseDay {
  ExerciseDay(this.date, this.entries);
  final DateTime date;
  final List<ExerciseEntry> entries;
  double get minutes => entries.fold(0.0, (s, e) => s + e.durationMin);
  double get burned => entries.fold(0.0, (s, e) => s + e.caloriesBurned);
}

class ExerciseState {
  ExerciseState(this.days);
  final List<ExerciseDay> days;
  double get totalBurned => days.last.burned;
  List<ExerciseEntry> get entries => days.last.entries;
}

List<ExerciseDay> exerciseWeek(
  DateTime now,
  String zone,
  List<ExerciseEntry> entries,
) {
  final local = toLocal(now, zone);
  return List.generate(7, (i) {
    final date = DateTime.utc(local.year, local.month, local.day - 6 + i);
    return ExerciseDay(
      date,
      entries.where((e) {
        final d = toLocal(e.loggedAt, zone);
        return date.year == d.year &&
            date.month == d.month &&
            date.day == d.day;
      }).toList(),
    );
  });
}

final exerciseProvider =
    AsyncNotifierProvider<ExerciseController, ExerciseState>(
      ExerciseController.new,
    );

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
    await ref
        .read(exerciseRepositoryProvider)
        .add(
          name: name,
          durationMin: durationMin,
          caloriesBurned: caloriesBurned,
        );
    await refresh();
  }

  Future<ExerciseState> _load() async {
    final zone =
        (await ref.read(profileRepositoryProvider).get())?.timezone ??
        'Asia/Jakarta';
    final now = DateTime.now().toUtc();
    final range = todayRangeUtc(zone, nowUtc: now);
    final entries = await ref
        .read(exerciseRepositoryProvider)
        .listInRange(range.start.subtract(const Duration(days: 7)), range.end);
    return ExerciseState(exerciseWeek(now, zone, entries));
  }
}
