import 'package:amici_per_la_coda/core/clock.dart';
import 'package:amici_per_la_coda/features/dogs/dogs_providers.dart';
import 'package:amici_per_la_coda/features/dogs/new_dog/new_dog_draft.dart';
import 'package:amici_per_la_coda/features/dogs/new_dog/new_dog_submit.dart';
import 'package:amici_per_la_coda/features/dogs/now_refresher.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_dog_repository.dart';

void main() {
  test('clockProvider di default restituisce l\'ora reale', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final before = DateTime.now();
    final read = container.read(clockProvider)();
    final after = DateTime.now();

    expect(read.isBefore(before), isFalse);
    expect(read.isAfter(after), isFalse);
  });

  test('dogListNowProvider si aggiorna dopo invalidate', () {
    var current = DateTime(2026, 12, 1, 23, 59);
    final container = ProviderContainer(
      overrides: [clockProvider.overrideWithValue(() => current)],
    );
    addTearDown(container.dispose);

    expect(container.read(dogListNowProvider), DateTime(2026, 12, 1, 23, 59));

    current = DateTime(2026, 12, 2, 0, 1);
    expect(
      container.read(dogListNowProvider),
      DateTime(2026, 12, 1, 23, 59),
      reason: 'senza invalidate resta il valore calcolato prima',
    );

    container.invalidate(dogListNowProvider);
    expect(container.read(dogListNowProvider), DateTime(2026, 12, 2, 0, 1));
  });

  test('nextLocalMidnight è la mezzanotte locale del giorno dopo', () {
    expect(
      nextLocalMidnight(DateTime(2026, 12, 1, 15, 20)),
      DateTime(2026, 12, 2),
    );
    expect(nextLocalMidnight(DateTime(2026, 12, 31, 23, 59)), DateTime(2027));
    expect(nextLocalMidnight(DateTime(2026, 12, 1)), DateTime(2026, 12, 2));
  });

  group('salvataggi nella stessa sessione', () {
    test('due cani creati nella stessa sessione restano due', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final dogs = InMemoryDogRepository();

      for (final nome in ['Primo', 'Secondo']) {
        await submitNewDog(
          draft: NewDogDraft(nome: nome),
          photos: const [],
          dogs: dogs,
          uid: 'uid-test',
          now: container.read(clockProvider)(),
        );
      }

      expect(dogs.items, hasLength(2));
      expect(dogs.items.map((dog) => dog.nome), ['Primo', 'Secondo']);
    });

    test(
      'con l\'orologio che avanza il secondo cane ha la data nuova',
      () async {
        var current = DateTime(2026, 12, 1, 23, 50);
        final container = ProviderContainer(
          overrides: [clockProvider.overrideWithValue(() => current)],
        );
        addTearDown(container.dispose);
        final dogs = InMemoryDogRepository();

        await submitNewDog(
          draft: const NewDogDraft(nome: 'Primo'),
          photos: const [],
          dogs: dogs,
          uid: 'uid-test',
          now: container.read(clockProvider)(),
        );
        current = DateTime(2026, 12, 2, 9);
        await submitNewDog(
          draft: const NewDogDraft(nome: 'Secondo'),
          photos: const [],
          dogs: dogs,
          uid: 'uid-test',
          now: container.read(clockProvider)(),
        );

        final secondo = dogs.items.singleWhere((dog) => dog.nome == 'Secondo');
        expect(secondo.audit.createdAt, DateTime(2026, 12, 2, 9));
        expect(dogs.items, hasLength(2));
      },
    );
  });

  group('NowRefresher', () {
    Future<void> pumpRefresher(WidgetTester tester, DateTime Function() clock) {
      return tester.pumpWidget(
        ProviderScope(
          overrides: [clockProvider.overrideWithValue(clock)],
          child: const NowRefresher(
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: _NowText(),
            ),
          ),
        ),
      );
    }

    testWidgets('al ritorno in primo piano ricalcola la data', (tester) async {
      var current = DateTime(2026, 12, 1, 10);
      await pumpRefresher(tester, () => current);
      expect(find.text('2026-12-01'), findsOneWidget);

      current = DateTime(2026, 12, 3, 8);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();

      expect(find.text('2026-12-03'), findsOneWidget);
    });

    testWidgets('a mezzanotte ricalcola la data', (tester) async {
      var current = DateTime(2026, 12, 1, 23, 59, 30);
      await pumpRefresher(tester, () => current);
      expect(find.text('2026-12-01'), findsOneWidget);

      current = DateTime(2026, 12, 2, 0, 0, 5);
      await tester.pump(const Duration(seconds: 29));
      expect(find.text('2026-12-01'), findsOneWidget);

      await tester.pump(const Duration(seconds: 5));
      expect(find.text('2026-12-02'), findsOneWidget);
    });

    testWidgets('alla chiusura il timer viene cancellato', (tester) async {
      final current = DateTime(2026, 12, 1, 12);
      await pumpRefresher(tester, () => current);

      await tester.pumpWidget(const SizedBox.shrink());

      // Se il timer restasse attivo, il test fallirebbe con
      // «A Timer is still pending even after the widget tree was disposed».
      expect(find.byType(NowRefresher), findsNothing);
    });
  });
}

class _NowText extends ConsumerWidget {
  const _NowText();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(dogListNowProvider);
    final mm = now.month.toString().padLeft(2, '0');
    final dd = now.day.toString().padLeft(2, '0');
    return Text('${now.year}-$mm-$dd');
  }
}
