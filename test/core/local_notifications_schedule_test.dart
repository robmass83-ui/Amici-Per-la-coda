import 'package:amici_per_la_coda/core/local_notifications.dart';
import 'package:amici_per_la_coda/features/notifications/local_notification_plan.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

PlannedNotification _item(int id, DateTime at, {LocalNoticeRepeat? repeat}) =>
    PlannedNotification(
      id: id,
      at: at,
      title: 't$id',
      body: 'b$id',
      repeat: repeat ?? LocalNoticeRepeat.none,
    );

void main() {
  final now = DateTime(2026, 9, 8, 10);
  final future = DateTime(2026, 9, 20, 8);

  PluginLocalNotifications build(
    List<(int, AndroidScheduleMode)> calls, {
    Set<int> throwing = const {},
    Set<int> platformOnExact = const {},
  }) {
    return PluginLocalNotifications(
      null,
      (item, mode) async {
        if (throwing.contains(item.id)) {
          throw StateError('boom');
        }
        if (platformOnExact.contains(item.id) &&
            mode == AndroidScheduleMode.exactAllowWhileIdle) {
          throw PlatformException(code: 'exact_alarms_not_permitted');
        }
        calls.add((item.id, mode));
      },
      () => now,
      () async {},
    );
  }

  test('scheduleAll continua dopo una voce che lancia', () async {
    final calls = <(int, AndroidScheduleMode)>[];
    final plugin = build(calls, throwing: {2});
    await plugin.scheduleAll([
      _item(1, future),
      _item(2, future),
      _item(3, future),
    ]);
    expect(calls.map((c) => c.$1), [1, 3]);
  });

  test('voce nel passato saltata, ripetuta no', () async {
    final calls = <(int, AndroidScheduleMode)>[];
    final plugin = build(calls);
    await plugin.scheduleAll([
      _item(1, DateTime(2026, 9, 1, 8)),
      _item(2, DateTime(2026, 9, 1, 8), repeat: LocalNoticeRepeat.daily),
      _item(3, future),
    ]);
    expect(calls.map((c) => c.$1), [2, 3]);
  });

  test('senza permesso allarmi esatti ripiega su quelli inesatti', () async {
    final calls = <(int, AndroidScheduleMode)>[];
    final plugin = build(calls, platformOnExact: {1});
    await plugin.scheduleAll([_item(1, future), _item(2, future)]);
    expect(calls, [
      (1, AndroidScheduleMode.inexactAllowWhileIdle),
      (2, AndroidScheduleMode.exactAllowWhileIdle),
    ]);
  });
}
