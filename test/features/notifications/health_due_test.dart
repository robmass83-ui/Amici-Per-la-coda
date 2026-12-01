import 'package:amici_per_la_coda/data/models/dog.dart';
import 'package:amici_per_la_coda/data/models/health_record.dart';
import 'package:amici_per_la_coda/data/models/enums.dart';
import 'package:amici_per_la_coda/features/dogs/health_due.dart';
import 'package:amici_per_la_coda/features/notifications/local_notification_plan.dart';
import 'package:amici_per_la_coda/features/notifications/notice_aggregators.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/dog_fixtures.dart';

void main() {
  final now = DateTime(2026, 9, 8, 10);

  List<String> planTitles(List<Dog> dogs, List<HealthRecord> health) =>
      buildLocalNotificationPlan(
        dogs: dogs,
        health: health,
        adoptions: const [],
        switches: const NotificationSwitches(),
        now: now,
      ).map((e) => e.body).toList();

  test('latestHealthPerDogAndType tiene il più recente per (cane, tipo)', () {
    final old = testHealth(id: 'a', data: DateTime(2025, 1, 1));
    final renewed = testHealth(id: 'b', data: DateTime(2026, 1, 1));
    final other = testHealth(
      id: 'c',
      tipo: HealthTipo.visita,
      data: DateTime(2024, 1, 1),
    );
    final latest = latestHealthPerDogAndType([old, renewed, other]);
    expect(latest.map((r) => r.id).toSet(), {'b', 'c'});
  });

  test('vaccino rinnovato non genera promemoria scaduto', () {
    final dogs = [testDog(id: 'fido')];
    final health = [
      testHealth(
        id: 'old',
        data: DateTime(2025, 1, 1),
        prossimaScadenza: DateTime(2026, 1, 1),
      ),
      // Rinnovo senza nuova scadenza: sostituisce comunque il vecchio.
      testHealth(id: 'new', data: DateTime(2026, 2, 1)),
    ];
    expect(planTitles(dogs, health), isEmpty);
    expect(
      buildNotices(
        dogs: dogs,
        health: health,
        appointments: const [],
        adoptions: const [],
        now: now,
      ),
      isEmpty,
    );
  });

  test('cane adottato non genera promemoria', () {
    final dogs = [testDog(id: 'fido', stato: DogStato.adottato)];
    final health = [testHealth(prossimaScadenza: DateTime(2026, 1, 1))];
    expect(planTitles(dogs, health), isEmpty);
    expect(dogRicevePromemoria(dogs.single), isFalse);
  });

  test('cane in stallo con struttura genera promemoria', () {
    final dog = testDog(id: 'fido', stato: DogStato.inStallo);
    expect(dogRicevePromemoria(dog), isTrue);
    final health = [testHealth(prossimaScadenza: DateTime(2026, 1, 1))];
    expect(planTitles([dog], health), hasLength(1));
  });

  test('ID notifiche senza collisioni per 500 record', () {
    final dogs = [for (var i = 0; i < 500; i++) testDog(id: 'd$i')];
    final health = [
      for (var i = 0; i < 500; i++)
        testHealth(
          id: 'h-${i * 7919}',
          dogId: 'd$i',
          prossimaScadenza: DateTime(2026, 10, 1).add(Duration(days: i % 30)),
        ),
    ];
    final plan = buildLocalNotificationPlan(
      dogs: dogs,
      health: health,
      adoptions: const [],
      switches: const NotificationSwitches(),
      now: now,
    );
    final ids = plan.map((p) => p.id).toList();
    expect(ids, hasLength(500));
    expect(ids.toSet(), hasLength(500));
  });
}
