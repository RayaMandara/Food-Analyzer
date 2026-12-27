import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

/// Simple hour/minute value (decoupled from the notifications plugin).
class ReminderTime {
  const ReminderTime(this.hour, this.minute);

  final int hour;
  final int minute;
}

/// Meal reminder times (local, 24h).
class ReminderTimes {
  const ReminderTimes({
    this.breakfast = const ReminderTime(7, 0),
    this.lunch = const ReminderTime(12, 0),
    this.dinner = const ReminderTime(18, 30),
  });

  final ReminderTime breakfast;
  final ReminderTime lunch;
  final ReminderTime dinner;
}

/// Pure computation of the next daily fire time for a reminder, in the given
/// timezone. Used by tests and by the scheduler.
tz.TZDateTime nextDailyFire(
  ReminderTime time,
  String ianaTz, {
  DateTime? now,
}) {
  tz.Location loc;
  try {
    loc = tz.getLocation(ianaTz);
  } catch (_) {
    loc = tz.getLocation('UTC');
  }
  final nowLocal = tz.TZDateTime.from((now ?? DateTime.now()).toUtc(), loc);
  var next = tz.TZDateTime(
      loc, nowLocal.year, nowLocal.month, nowLocal.day, time.hour, time.minute);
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
    const titles = <int, String>{
      1: 'Sarapan',
      2: 'Makan Siang',
      3: 'Makan Malam',
    };
    final entries = <int, ReminderTime>{
      1: times.breakfast,
      2: times.lunch,
      3: times.dinner,
    };
    for (final e in entries.entries) {
      await _plugin.zonedSchedule(
        e.key,
        'Waktunya ${titles[e.key]}',
        'Jangan lupa catat ${titles[e.key]} kamu ya.',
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
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    }
  }

  Future<void> cancelAll() => _plugin.cancelAll();
}
