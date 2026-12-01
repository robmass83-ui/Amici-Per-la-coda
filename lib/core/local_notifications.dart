import 'package:flutter/foundation.dart' show debugPrint, visibleForTesting;
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../features/notifications/local_notification_plan.dart';

const romeTimeZone = 'Europe/Rome';
const scadenzeChannelId = 'scadenze';

void initializeNotificationTimeZone() {
  tzdata.initializeTimeZones();
  tz.setLocalLocation(tz.getLocation(romeTimeZone));
}

tz.TZDateTime eightAmInRome(DateTime wall) {
  final rome = tz.getLocation(romeTimeZone);
  return tz.TZDateTime(
    rome,
    wall.year,
    wall.month,
    wall.day,
    wall.hour,
    wall.minute,
  );
}

abstract interface class LocalNotifications {
  Future<void> initialize();
  Future<void> requestPermission();
  Future<void> cancelAll();
  Future<void> scheduleAll(List<PlannedNotification> plan);
}

class NoopLocalNotifications implements LocalNotifications {
  const NoopLocalNotifications();

  @override
  Future<void> initialize() async {}

  @override
  Future<void> requestPermission() async {}

  @override
  Future<void> cancelAll() async {}

  @override
  Future<void> scheduleAll(List<PlannedNotification> plan) async {}
}

class RecordingLocalNotifications implements LocalNotifications {
  final scheduled = <PlannedNotification>[];
  var initialized = false;
  var permissionRequested = false;
  var cancelCount = 0;

  @override
  Future<void> initialize() async {
    initialized = true;
  }

  @override
  Future<void> requestPermission() async {
    permissionRequested = true;
  }

  @override
  Future<void> cancelAll() async {
    cancelCount++;
    scheduled.clear();
  }

  @override
  Future<void> scheduleAll(List<PlannedNotification> plan) async {
    scheduled
      ..clear()
      ..addAll(plan);
  }
}

/// Programma una singola notifica; separato dal plugin per poterlo sostituire
/// nei test.
typedef ScheduleOne = Future<void> Function(
  PlannedNotification item,
  AndroidScheduleMode mode,
);

class PluginLocalNotifications implements LocalNotifications {
  PluginLocalNotifications([
    FlutterLocalNotificationsPlugin? plugin,
    @visibleForTesting this.scheduleOne,
    @visibleForTesting DateTime Function()? clock,
    @visibleForTesting Future<void> Function()? cancel,
  ]) : _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
       _clock = clock ?? DateTime.now,
       _cancel = cancel;

  final FlutterLocalNotificationsPlugin _plugin;
  final ScheduleOne? scheduleOne;
  final DateTime Function() _clock;
  final Future<void> Function()? _cancel;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      scadenzeChannelId,
      'Scadenze e preaffidi',
      channelDescription: 'Vaccini, trattamenti e preaffidi in scadenza',
      importance: Importance.high,
      priority: Priority.high,
      icon: 'ic_stat_notify',
    ),
  );

  @override
  Future<void> initialize() async {
    initializeNotificationTimeZone();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_notify'),
      ),
    );
  }

  @override
  Future<void> requestPermission() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await android?.requestNotificationsPermission();
    await android?.requestExactAlarmsPermission();
  }

  @override
  Future<void> cancelAll() => (_cancel ?? _plugin.cancelAll)();

  Future<void> _scheduleOne(
    PlannedNotification item,
    AndroidScheduleMode mode,
  ) {
    final override = scheduleOne;
    if (override != null) {
      return override(item, mode);
    }
    return _plugin.zonedSchedule(
      id: item.id,
      title: item.title,
      body: item.body,
      scheduledDate: eightAmInRome(item.at),
      notificationDetails: _details,
      androidScheduleMode: mode,
      payload: item.payload,
      matchDateTimeComponents: switch (item.repeat) {
        LocalNoticeRepeat.none => null,
        LocalNoticeRepeat.daily => DateTimeComponents.time,
        LocalNoticeRepeat.weeklyMonday => DateTimeComponents.dayOfWeekAndTime,
      },
    );
  }

  /// Una voce che fallisce non deve far perdere le altre: ogni voce ha il suo
  /// try/catch; senza permesso per gli allarmi esatti si ripiega su quelli
  /// inesatti.
  @override
  Future<void> scheduleAll(List<PlannedNotification> plan) async {
    await cancelAll();
    final now = _clock();
    for (final item in plan) {
      if (item.repeat == LocalNoticeRepeat.none && item.at.isBefore(now)) {
        continue;
      }
      try {
        try {
          await _scheduleOne(item, AndroidScheduleMode.exactAllowWhileIdle);
        } on PlatformException {
          await _scheduleOne(item, AndroidScheduleMode.inexactAllowWhileIdle);
        }
      } catch (error) {
        debugPrint('Notifica ${item.id} non programmata: $error');
      }
    }
  }
}
