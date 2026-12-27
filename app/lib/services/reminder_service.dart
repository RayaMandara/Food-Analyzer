import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

/// Meal reminder times (local, 24h).
class ReminderTimes {
  const ReminderTimes({
    this.breakfast = const Time(7, 0),
    this.lunch = const Time(12, 0),
    this.dinner = const Time(18, 30),
  });

  final Time breakfast;
  final Time lunch;
  final Time dinner;
}

/// Pure computation of the next daily fire time for a reminder, in the given
/// timezone. Used by tests and by the scheduler.
tz.TZDateTime nextDailyFire(
  Time time,
  String ianaTz, {
  DateTime? now,
}) {
  final loc = tz.getLocation(ianaTz);
  final nowLocal = tz.TZDateTime.from((now ?? DateTime.now()).toUtc(), loc);
  var next = tz.TZDateTime(loc, nowLocal.year, nowLocal.month, nowLocal.day,
      time.hour, time.minute);
  if (!next.isAfter(nowLocal)) {
    next = next.add(const Duration(days: 1));
  }
  return next;
}

/// Schedules/cancels daily local notifications for the three meals.
class ReminderService {
  ReminderService({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;

  static const _details = <int, String>{
    1: 'Sarapan',
    2: 'Makan Siang',
    3: 'Makan Malam',
  };

  Future<void> init() async {
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    );
    await _plugin.initialize(settings);
    await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
  }

  /// Schedules the three daily meal reminders at [times] in [ianaTz].
  Future<void> scheduleDaily(ReminderTimes times, String ianaTz) async {
    await cancelAll();
    final entries = {
      1: times.breakfast,
      2: times.lunch,
      3: times.dinner,
    };
    for (final e in entries.entries) {
      final id = e.key;
      final title = _details[id]!;
      await _plugin.zonedSchedule(
        id,
        'Waktunya $title',
        'Jangan lupa catat $title kamu ya.',
        nextDailyFire(e.value, ianaTz),
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'meal_reminders',
            'Pengingat Makan',
            channelDescription: 'Pengingat harian untuk mencatat makanan',
            importance: Importance.defaultImportance,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    }
  }

  Future<void> cancelAll() => _plugin.cancelAll();
}
