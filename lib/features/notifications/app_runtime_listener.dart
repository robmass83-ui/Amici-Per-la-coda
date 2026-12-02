import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_connectivity.dart';
import '../../core/clock.dart';
import '../../core/local_notifications.dart';
import '../../core/web_surface.dart';
import '../../data/data_providers.dart';
import '../../data/models/adoption.dart';
import '../../data/models/dog.dart';
import '../../data/models/health_record.dart';
import '../dashboard/home_providers.dart';
import '../dogs/dogs_providers.dart';
import 'local_notification_plan.dart';
import 'notice_providers.dart';

final localNotificationsProvider = Provider<LocalNotifications>(
  (ref) => showAndroidOnlyTools()
      ? PluginLocalNotifications()
      : const NoopLocalNotifications(),
);

final pendingWritesFlushProvider = Provider<Future<void> Function()?>((ref) {
  final db = ref.watch(firestoreProvider);
  if (db == null) {
    return null;
  }
  return db.waitForPendingWrites;
});

/// Allinea le notifiche locali alle 8:00 e, al rientro della rete, svuota
/// la coda di scritture di Firestore.
class AppRuntimeListener extends ConsumerStatefulWidget {
  const AppRuntimeListener({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<AppRuntimeListener> createState() => _AppRuntimeListenerState();
}

class _AppRuntimeListenerState extends ConsumerState<AppRuntimeListener>
    with WidgetsBindingObserver {
  var _ready = false;
  var _wasOffline = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_boot());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_syncNotifications());
    }
  }

  Future<void> _boot() async {
    final plugin = ref.read(localNotificationsProvider);
    await plugin.initialize();
    await plugin.requestPermission();
    if (!mounted) {
      return;
    }
    _ready = true;
    await _syncNotifications();
  }

  Future<void> _syncNotifications() async {
    if (!_ready) {
      return;
    }
    final plugin = ref.read(localNotificationsProvider);
    final settings = ref
        .read(associationSettingsProvider)
        .maybeWhen(data: (item) => item, orElse: () => null);
    // Finché cani, sanitari e adozioni non sono tutti caricati (o se uno è
    // in errore) non si tocca nulla: un piano vuoto cancellerebbe i
    // promemoria già programmati.
    final dogs = ref.read(dogsStreamProvider);
    final health = ref.read(healthAllProvider);
    final adoptions = ref.read(adoptionsStreamProvider);
    if (dogs is! AsyncData<List<Dog>> ||
        health is! AsyncData<List<HealthRecord>> ||
        adoptions is! AsyncData<List<Adoption>>) {
      return;
    }
    final plan = buildLocalNotificationPlan(
      dogs: dogs.value,
      health: health.value,
      adoptions: adoptions.value,
      switches: NotificationSwitches.fromSettings(settings),
      now: ref.read(clockProvider)(),
    );
    await plugin.scheduleAll(plan);
  }

  Future<void> _flushWrites() async {
    final flush = ref.read(pendingWritesFlushProvider);
    if (flush == null) {
      return;
    }
    try {
      await flush();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(noticesProvider, (previous, next) {
      unawaited(_syncNotifications());
    });
    ref.listen(associationSettingsProvider, (previous, next) {
      unawaited(_syncNotifications());
    });
    // Ascoltati anche da soli: tengono vivi gli stream e riprogrammano
    // appena tutti e tre hanno i dati.
    ref.listen(dogsStreamProvider, (previous, next) {
      unawaited(_syncNotifications());
    });
    ref.listen(healthAllProvider, (previous, next) {
      unawaited(_syncNotifications());
    });
    ref.listen(adoptionsStreamProvider, (previous, next) {
      unawaited(_syncNotifications());
    });
    ref.listen(connectivityResultsProvider, (previous, next) {
      final offline = next.maybeWhen(
        data: isOfflineConnectivity,
        orElse: () => false,
      );
      if (_wasOffline && !offline) {
        unawaited(_flushWrites());
      }
      _wasOffline = offline;
    });
    return widget.child;
  }
}
