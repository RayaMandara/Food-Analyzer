import 'package:flutter_test/flutter_test.dart';
import 'package:food_analyzer/logic/date_utils.dart';

void main() {
  group('isToday (timezone drift)', () {
    test('00:30 local Jakarta (17:30 UTC prev day) is today', () {
      // 2026-12-27 00:30 +07:00 == 2026-12-26 17:30 UTC
      final instant = DateTime.utc(2026, 12, 26, 17, 30);
      // reference "now" = 2026-12-27 00:00 Jakarta == 2026-12-26 17:00 UTC
      final now = DateTime.utc(2026, 12, 26, 17, 0);
      expect(isToday(instant, 'Asia/Jakarta', nowUtc: now), isTrue);
    });

    test('17:00 UTC on Dec 26 is already Dec 27 in Jakarta, not same day as UTC noon', () {
      // A meal at 2026-12-26 10:00 UTC = 17:00 Jakarta (Dec 26 local).
      // reference now = 2026-12-26 17:00 UTC = Dec 27 00:00 Jakarta.
      // So the meal is NOT "today" (local today is Dec 27).
      final meal = DateTime.utc(2026, 12, 26, 10, 0);
      final now = DateTime.utc(2026, 12, 26, 17, 0);
      expect(isToday(meal, 'Asia/Jakarta', nowUtc: now), isFalse);
    });

    test('same UTC instant is today in its own local day', () {
      final now = DateTime.utc(2026, 12, 27, 8, 0);
      expect(isToday(now, 'Asia/Jakarta', nowUtc: now), isTrue);
      expect(isToday(now, 'UTC', nowUtc: now), isTrue);
    });

    test('instant just before range start is not today', () {
      final now = DateTime.utc(2026, 12, 27, 0, 0); // Jakarta 07:00 Dec 27
      // start of Jakarta day Dec 27 == 2026-12-26 17:00 UTC
      final justBefore = DateTime.utc(2026, 12, 26, 16, 59, 59);
      expect(isToday(justBefore, 'Asia/Jakarta', nowUtc: now), isFalse);
    });
  });

  group('todayRangeUtc', () {
    test('Jakarta day starts at 17:00 UTC previous day', () {
      final now = DateTime.utc(2026, 12, 27, 5, 0);
      final r = todayRangeUtc('Asia/Jakarta', nowUtc: now);
      expect(r.start, DateTime.utc(2026, 12, 26, 17, 0));
      expect(r.end, DateTime.utc(2026, 12, 27, 17, 0));
    });

    test('UTC range aligns to UTC days', () {
      final now = DateTime.utc(2026, 12, 27, 5, 0);
      final r = todayRangeUtc('UTC', nowUtc: now);
      expect(r.start, DateTime.utc(2026, 12, 27, 0, 0));
      expect(r.end, DateTime.utc(2026, 12, 28, 0, 0));
    });
  });

  group('toLocal', () {
    test('converts UTC to Jakarta wall clock', () {
      final local = toLocal(DateTime.utc(2026, 12, 26, 17, 30), 'Asia/Jakarta');
      expect(local.hour, 0);
      expect(local.day, 27);
    });
  });

  group('mealTypeFor', () {
    test('buckets morning/noon/evening/late', () {
      expect(mealTypeFor(DateTime(2026, 12, 27, 7)), 'breakfast');
      expect(mealTypeFor(DateTime(2026, 12, 27, 12)), 'lunch');
      expect(mealTypeFor(DateTime(2026, 12, 27, 19)), 'dinner');
      expect(mealTypeFor(DateTime(2026, 12, 27, 22)), 'snack');
      expect(mealTypeFor(DateTime(2026, 12, 27, 3)), 'snack'); // pre-dawn
    });
  });
}
