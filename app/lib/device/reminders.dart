import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_10y.dart' as zones;
import 'package:timezone/timezone.dart' as tz;

import '../tablets/dose.dart';
import 'device.dart';

/// Rings every day at the time of a dose, also when the app is closed.
abstract class Reminders {
  Future<void> start();

  /// Asks the user once. Returns false if they said no.
  Future<bool> allow();
  Future<void> set(Dose dose, String message);
  Future<void> cancel(int doseId);
}

class DeviceReminders implements Reminders {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _works = false;

  // The app is made for India, which has a single time zone.
  static const _zone = 'Asia/Kolkata';

  /// Windows cannot repeat a reminder, so the next two weeks are set one by one.
  /// The app sets them again each time it opens.
  static const daysAhead = 14;

  @override
  Future<void> start() async {
    zones.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation(_zone));
    try {
      _works = await _plugin.initialize(
            settings: const InitializationSettings(
              android: AndroidInitializationSettings('@mipmap/ic_launcher'),
              iOS: DarwinInitializationSettings(
                  requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false),
              windows: WindowsInitializationSettings(
                  appName: 'Vision Assist',
                  appUserModelId: 'in.visionassist.vision_assist',
                  guid: '35bc0910-f416-4294-991d-353eed28bd85'),
            ),
          ) ??
          false;
    } catch (e) {
      debugPrint('No reminders: $e'); // the rest of the app must still open
    }
  }

  @override
  Future<bool> allow() async {
    if (!_works) return false;
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) return await android.requestNotificationsPermission() ?? false;
    final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    if (ios != null) return await ios.requestPermissions(alert: true, sound: true) ?? false;
    return true; // Windows does not ask
  }

  @override
  Future<void> set(Dose dose, String message) async {
    final first = nextTime(dose.minutes, tz.TZDateTime.now(tz.local));
    if (onComputer) {
      for (var day = 0; day < daysAhead; day++) {
        await _schedule(_dayId(dose.id, day), message, dayLater(first, day));
      }
    } else {
      await _schedule(dose.id, message, first, repeat: DateTimeComponents.time); // every day
    }
  }

  Future<void> _schedule(int id, String message, tz.TZDateTime when, {DateTimeComponents? repeat}) async {
    // Some Android phones do not allow exact alarms. Then the reminder can come some minutes late.
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    final exact = await android?.canScheduleExactNotifications() ?? true;
    await _plugin.zonedSchedule(
      id: id,
      title: message,
      scheduledDate: when,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails('tablets', 'Tablet times',
            importance: Importance.max, priority: Priority.high, category: AndroidNotificationCategory.alarm),
        iOS: DarwinNotificationDetails(),
        windows: WindowsNotificationDetails(duration: WindowsNotificationDuration.long),
      ),
      androidScheduleMode: exact ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: repeat,
    );
  }

  @override
  Future<void> cancel(int doseId) async {
    if (!onComputer) return _plugin.cancel(id: doseId);
    for (var day = 0; day < daysAhead; day++) {
      await _plugin.cancel(id: _dayId(doseId, day));
    }
  }

  static int _dayId(int doseId, int day) => doseId * 100 + day;
}

/// The next moment the clock shows [minutes] after midnight.
tz.TZDateTime nextTime(int minutes, tz.TZDateTime now) {
  final today = tz.TZDateTime(now.location, now.year, now.month, now.day, minutes ~/ 60, minutes % 60);
  return today.isAfter(now) ? today : dayLater(today, 1);
}

/// The same time of day, some days later.
tz.TZDateTime dayLater(tz.TZDateTime t, int days) =>
    tz.TZDateTime(t.location, t.year, t.month, t.day + days, t.hour, t.minute);
