import '../models/meal.dart';
import 'date_utils.dart';

class DayTotal {
  const DayTotal({required this.date, required this.calories});

  /// Local calendar date (midnight, no timezone) for this day.
  final DateTime date;
  final double calories;
}

/// Calendar-safe date [days] before [base] (avoids DST off-by-one from
/// `Duration` arithmetic by rebuilding from y/m/d components).
DateTime _daysAgo(DateTime base, int days) =>
    DateTime(base.year, base.month, base.day - days);

/// Last 7 local days (oldest → newest, ending today) with per-day calories.
///
/// Empty days are zero-filled. Meals are bucketed by their **local** date in
/// [tz] so a late-night meal lands on the correct local day.
List<DayTotal> lastSevenDays(
  List<Meal> meals,
  String tz, {
  DateTime? now,
}) {
  final nowUtc = (now ?? DateTime.now()).toUtc();
  final todayLocal = toLocal(nowUtc, tz);
  final todayDate = DateTime(todayLocal.year, todayLocal.month, todayLocal.day);

  // Bucket meals by their local calendar date.
  final byDate = <DateTime, double>{};
  for (final m in meals) {
    final local = toLocal(m.loggedAt.toUtc(), tz);
    final d = DateTime(local.year, local.month, local.day);
    byDate[d] = (byDate[d] ?? 0) + m.totalCalories;
  }

  final result = <DayTotal>[];
  for (var i = 6; i >= 0; i--) {
    final date = _daysAgo(todayDate, i);
    result.add(DayTotal(date: date, calories: byDate[date] ?? 0));
  }
  return result;
}
