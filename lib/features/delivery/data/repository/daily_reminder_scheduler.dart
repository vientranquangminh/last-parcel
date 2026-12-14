import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// One scheduled notification's time and text.
typedef ScheduledReminder = ({DateTime at, String title, String body});

/// Shows the daily challenge reminders as local notifications.
abstract class DailyReminderScheduler {
  /// Asks the system for permission to show notifications.
  Future<bool> requestPermission();

  /// Replaces every pending reminder with [reminders].
  Future<void> schedule(List<ScheduledReminder> reminders, String channel);

  /// Removes every pending reminder.
  Future<void> cancel();
}

/// Reminders through flutter_local_notifications in the device's time zone.
class LocalDailyReminderScheduler implements DailyReminderScheduler {
  static const _firstId = 7100;
  static const _maxReminders = 7;

  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _ready;

  /// Starts the plugin and loads the device's time zone once.
  Future<void> _init() => _ready ??= () async {
    tz_data.initializeTimeZones();
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
    } on Object {
      tz.setLocalLocation(tz.UTC);
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
  }();

  @override
  Future<bool> requestPermission() async {
    await _init();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      return await android.requestNotificationsPermission() ?? false;
    }
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    return await ios?.requestPermissions(alert: true, sound: true) ?? false;
  }

  @override
  Future<void> schedule(
    List<ScheduledReminder> reminders,
    String channel,
  ) async {
    await cancel();
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        'daily_challenge',
        channel,
        importance: Importance.defaultImportance,
      ),
      iOS: const DarwinNotificationDetails(),
    );
    for (final (index, reminder) in reminders.take(_maxReminders).indexed) {
      await _plugin.zonedSchedule(
        id: _firstId + index,
        scheduledDate: tz.TZDateTime.from(reminder.at, tz.local),
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: reminder.title,
        body: reminder.body,
      );
    }
  }

  @override
  Future<void> cancel() async {
    await _init();
    for (var index = 0; index < _maxReminders; index++) {
      await _plugin.cancel(id: _firstId + index);
    }
  }
}
