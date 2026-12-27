import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

bool _tzReady = false;

void _ensureTz() {
  if (!_tzReady) {
    tzdata.initializeTimeZones();
    _tzReady = true;
  }
}

tz.Location _loc(String ianaTz) {
  _ensureTz();
  try {
    return tz.getLocation(ianaTz);
  } catch (_) {
    return tz.getLocation('UTC');
  }
}

/// Converts a UTC [instant] to wall-clock time in [ianaTz].
DateTime toLocal(DateTime instant, String ianaTz) =>
    tz.TZDateTime.from(instant.toUtc(), _loc(ianaTz));

/// UTC `[start, end)` half-open range covering the local day (in [ianaTz]) that
/// contains [nowUtc]. Default [nowUtc] is the current instant.
///
/// Filter meals with `logged_at >= start && logged_at < end` to get "today".
({DateTime start, DateTime end}) todayRangeUtc(
  String ianaTz, {
  DateTime? nowUtc,
}) {
  final loc = _loc(ianaTz);
  final nowLocal =
      tz.TZDateTime.from((nowUtc ?? DateTime.now()).toUtc(), loc);
  final startLocal =
      tz.TZDateTime(loc, nowLocal.year, nowLocal.month, nowLocal.day);
  final endLocal = startLocal.add(const Duration(days: 1));
  return (start: startLocal.toUtc(), end: endLocal.toUtc());
}

/// Whether [instantUtc] falls on the local "today" of [ianaTz] relative to
/// [nowUtc]. Handles the UTC-drift case: 00:30 local (17:30 UTC prev day) is
/// still "today" locally.
bool isToday(DateTime instantUtc, String ianaTz, {DateTime? nowUtc}) {
  final range = todayRangeUtc(ianaTz, nowUtc: nowUtc);
  final t = instantUtc.toUtc();
  return !t.isBefore(range.start) && t.isBefore(range.end);
}

/// Buckets a **local** wall-clock time into a meal type.
String mealTypeFor(DateTime localTime) {
  final h = localTime.hour;
  if (h >= 4 && h < 10) return 'breakfast';
  if (h >= 10 && h < 15) return 'lunch';
  if (h >= 15 && h < 20) return 'dinner';
  return 'snack';
}
