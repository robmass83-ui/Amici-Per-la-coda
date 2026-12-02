import 'dart:async';

import 'package:amici_per_la_coda/core/app_connectivity.dart';
import 'package:amici_per_la_coda/core/local_notifications.dart';
import 'package:amici_per_la_coda/data/models/adoption.dart';
import 'package:amici_per_la_coda/data/models/dog.dart';
import 'package:amici_per_la_coda/data/models/health_record.dart';
import 'package:amici_per_la_coda/features/dashboard/home_providers.dart';
import 'package:amici_per_la_coda/features/dogs/dogs_providers.dart';
import 'package:amici_per_la_coda/features/notifications/app_runtime_listener.dart';
import 'package:amici_per_la_coda/features/notifications/local_notification_plan.dart';
import 'package:amici_per_la_coda/features/notifications/notice_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/dog_fixtures.dart';

class _CountingNotifications implements LocalNotifications {
  var scheduleCount = 0;
  var cancelCount = 0;

  @override
  Future<void> initialize() async {}

  @override
  Future<void> requestPermission() async {}

  @override
  Future<void> cancelAll() async {
    cancelCount++;
  }

  @override
  Future<void> scheduleAll(List<PlannedNotification> plan) async {
    scheduleCount++;
  }
}

void main() {
  testWidgets(
    'con i cani ancora in caricamento non tocca le notifiche programmate',
    (tester) async {
      final notifications = _CountingNotifications();
      final dogs = StreamController<List<Dog>>();
      addTearDown(dogs.close);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            localNotificationsProvider.overrideWithValue(notifications),
            dogsStreamProvider.overrideWith((ref) => dogs.stream),
            healthAllProvider.overrideWith(
              (ref) => Stream.value(const <HealthRecord>[]),
            ),
            adoptionsStreamProvider.overrideWith(
              (ref) => Stream.value(const <Adoption>[]),
            ),
            associationSettingsProvider.overrideWith(
              (ref) => Stream.value(null),
            ),
            noticesProvider.overrideWithValue(const []),
            connectivityResultsProvider.overrideWith(
              (ref) => const Stream.empty(),
            ),
          ],
          child: const MaterialApp(
            home: AppRuntimeListener(child: SizedBox.shrink()),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump();

      expect(notifications.scheduleCount, 0);
      expect(notifications.cancelCount, 0);

      dogs.add([testDog(id: 'fenice')]);
      await tester.pump();
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump();

      expect(notifications.scheduleCount, greaterThan(0));
    },
  );
}
