import 'package:flutter_test/flutter_test.dart';
import 'package:food_analyzer/services/reminder_service.dart';
import 'package:timezone/data/latest.dart' as tzdata;

void main() {
  setUpAll(() => tzdata.initializeTimeZones());

  group('nextDailyFire', () {
    test('returns later time today when now is before it', () {
      // now = 06:00 Jakarta, breakfast at 07:00 → today 07:00.
      final now = DateTime.utc(2026, 12, 26, 23, 0); // Jakarta 2026-12-27 06:00
      final next = nextDailyFire(const ReminderTime(7, 0), 'Asia/Jakarta', now: now);
      expect(next.hour, 7);
      expect(next.minute, 0);
      expect(next.day, 27);
    });

    test('rolls to tomorrow when now is past the time', () {
      // now = 19:00 Jakarta, dinner at 18:30 → tomorrow 18:30.
      final now = DateTime.utc(2026, 12, 27, 12, 0); // Jakarta 19:00
      final next =
          nextDailyFire(const ReminderTime(18, 30), 'Asia/Jakarta', now: now);
      expect(next.day, 28);
      expect(next.hour, 18);
      expect(next.minute, 30);
    });

    test('exact now time rolls to tomorrow (must be strictly after)', () {
      // now = 12:00 Jakarta, lunch at 12:00 → tomorrow.
      final now = DateTime.utc(2026, 12, 27, 5, 0); // Jakarta 12:00
      final next = nextDailyFire(const ReminderTime(12, 0), 'Asia/Jakarta', now: now);
      expect(next.day, 28);
    });

    test('fired time is in the requested timezone', () {
      final now = DateTime.utc(2026, 12, 26, 12, 0);
      final next =
          nextDailyFire(const ReminderTime(7, 0), 'Asia/Jakarta', now: now);
      expect(next.location.name, 'Asia/Jakarta');
    });
  });
}
