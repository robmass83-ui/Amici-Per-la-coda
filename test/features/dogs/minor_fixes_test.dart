import 'package:amici_per_la_coda/core/format_it.dart';
import 'package:amici_per_la_coda/data/models/dog.dart';
import 'package:amici_per_la_coda/features/dogs/edit_dog_page.dart';
import 'package:amici_per_la_coda/data/models/enums.dart';
import 'package:amici_per_la_coda/features/dogs/add_treatment_sheet.dart';
import 'package:amici_per_la_coda/features/dogs/add_weight_sheet.dart';
import 'package:amici_per_la_coda/features/dogs/dog_detail_page.dart';
import 'package:amici_per_la_coda/features/dogs/dog_salute_tab.dart';
import 'package:amici_per_la_coda/features/dogs/record_actions.dart';
import 'package:amici_per_la_coda/router.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/dog_fixtures.dart';
import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_dog_repository.dart';
import '../../helpers/fake_expense_repository.dart';
import '../../helpers/fake_health_repository.dart';
import '../../helpers/fake_weight_repository.dart';
import '../../helpers/pump_app.dart';

void main() {
  final now = DateTime(2026, 9, 8, 10);

  Future<void> pumpDog(
    WidgetTester tester, {
    InMemoryDogRepository? dogs,
    InMemoryHealthRepository? health,
    InMemoryExpenseRepository? expenses,
    InMemoryWeightRepository? weights,
  }) async {
    final auth = FakeAuthRepository();
    await auth.signIn(
      email: 'giovanna@amiciperlacoda.it',
      password: 'corretta',
    );
    await pumpApp(
      tester,
      auth: auth,
      initialLocation: AppRoutes.dog('fenice'),
      size: const Size(360, 1100),
      dogs: dogs ?? InMemoryDogRepository(testListDogs()),
      health: health,
      expenses: expenses,
      weights: weights,
      dogListNow: now,
    );
  }

  Future<void> openSalute(WidgetTester tester) async {
    final tab = find.descendant(
      of: find.byKey(DogDetailPage.tabBarKey),
      matching: find.text('Salute'),
    );
    await tester.ensureVisible(tab);
    await tester.tap(tab);
    await tester.pumpAndSettle();
  }

  Future<void> openEdit(WidgetTester tester, String id) async {
    await tester.ensureVisible(find.byKey(recordMenuKey(id)));
    await tester.tap(find.byKey(recordMenuKey(id)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('record-action-edit')));
    await tester.pumpAndSettle();
  }

  Future<void> save(WidgetTester tester) async {
    await tester.ensureVisible(find.byKey(AddTreatmentSheet.saveKey));
    await tester.tap(find.byKey(AddTreatmentSheet.saveKey));
    await tester.pumpAndSettle();
  }

  testWidgets('modifica costo cura aggiorna la spesa collegata', (
    tester,
  ) async {
    final health = InMemoryHealthRepository([
      testHealth(id: 'h1', dogId: 'fenice', costo: 20, spesaId: 'e_cura'),
    ]);
    final expenses = InMemoryExpenseRepository([
      testExpense(id: 'e_cura', importo: 20, descrizione: 'Richiamo'),
    ]);
    await pumpDog(tester, health: health, expenses: expenses);
    await openSalute(tester);
    await openEdit(tester, 'h1');

    await tester.enterText(find.widgetWithText(TextField, '20'), '35,50');
    await tester.pump();
    await save(tester);

    final list = await expenses.watchByDog('fenice').first;
    expect(list, hasLength(1));
    expect(list.single.id, 'e_cura');
    expect(list.single.importo, 35.5);
    final record = (await health.watchByDog('fenice').first).single;
    expect(record.costo, 35.5);
    expect(record.spesaId, 'e_cura');
  });

  testWidgets('svuotare il costo elimina la spesa collegata', (tester) async {
    final health = InMemoryHealthRepository([
      testHealth(id: 'h1', dogId: 'fenice', costo: 20, spesaId: 'e_cura'),
    ]);
    final expenses = InMemoryExpenseRepository([
      testExpense(id: 'e_cura', importo: 20),
    ]);
    await pumpDog(tester, health: health, expenses: expenses);
    await openSalute(tester);
    await openEdit(tester, 'h1');

    await tester.enterText(find.widgetWithText(TextField, '20'), '');
    await tester.pump();
    await save(tester);

    expect(await expenses.watchByDog('fenice').first, isEmpty);
    final record = (await health.watchByDog('fenice').first).single;
    expect(record.costo, isNull);
    expect(record.spesaId, isNull);
  });

  testWidgets('eliminare la cura elimina la spesa collegata', (tester) async {
    final health = InMemoryHealthRepository([
      testHealth(id: 'h1', dogId: 'fenice', costo: 20, spesaId: 'e_cura'),
    ]);
    final expenses = InMemoryExpenseRepository([
      testExpense(id: 'e_cura', importo: 20),
      testExpense(id: 'e_altra', importo: 5),
    ]);
    await pumpDog(tester, health: health, expenses: expenses);
    await openSalute(tester);

    await tester.ensureVisible(find.byKey(recordMenuKey('h1')));
    await tester.tap(find.byKey(recordMenuKey('h1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('record-action-delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Elimina').last);
    await tester.pumpAndSettle();

    expect(await health.watchByDog('fenice').first, isEmpty);
    final list = await expenses.watchByDog('fenice').first;
    expect(list.map((e) => e.id), ['e_altra']);
  });

  testWidgets('cura di 1.0.5 senza collegamento: la modifica non duplica', (
    tester,
  ) async {
    final health = InMemoryHealthRepository([
      testHealth(id: 'h1', dogId: 'fenice', costo: 20),
    ]);
    final expenses = InMemoryExpenseRepository([
      testExpense(id: 'e_vecchia', importo: 20),
    ]);
    await pumpDog(tester, health: health, expenses: expenses);
    await openSalute(tester);
    await openEdit(tester, 'h1');

    await tester.enterText(find.widgetWithText(TextField, '20'), '25');
    await tester.pump();
    await save(tester);

    final list = await expenses.watchByDog('fenice').first;
    expect(list.map((e) => e.id), ['e_vecchia']);
    expect(list.single.importo, 20);
  });

  testWidgets('nuova cura con costo crea la spesa e la collega', (
    tester,
  ) async {
    final health = InMemoryHealthRepository();
    final expenses = InMemoryExpenseRepository();
    await pumpDog(tester, health: health, expenses: expenses);
    await openSalute(tester);
    await tester.ensureVisible(find.byKey(DogSaluteTab.addTreatmentKey));
    await tester.tap(find.byKey(DogSaluteTab.addTreatmentKey));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(AddTreatmentSheet.descrizioneKey),
      'Richiamo',
    );
    await tester.enterText(find.widgetWithText(TextField, '0,00'), '12');
    await tester.pump();
    await save(tester);

    final list = await expenses.watchByDog('fenice').first;
    final record = (await health.watchByDog('fenice').first).single;
    expect(list, hasLength(1));
    expect(record.spesaId, list.single.id);
  });

  testWidgets('duplica non copia box, stato, storico, foto e peso', (
    tester,
  ) async {
    final base = testListDogs().firstWhere((dog) => dog.id == 'fenice');
    final original = base.copyWith(
      box: '7',
      settore: 'A',
      stato: DogStato.adottato,
      pesoKg: 18,
      fotoCount: 4,
      fotoCopertinaId: 'p1',
      storicoStati: [
        StatoVoce(
          stato: DogStato.adottato,
          dal: DateTime(2026, 8, 1),
          note: 'Adottato',
          autoreId: 'u',
        ),
      ],
    );
    final dogs = InMemoryDogRepository([original]);
    await pumpDog(tester, dogs: dogs);

    await tester.tap(find.byTooltip('Altre azioni'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(DogDetailPage.azioneDuplicaKey));
    await tester.tap(find.byKey(DogDetailPage.azioneDuplicaKey));
    await tester.pumpAndSettle();

    final copy = dogs.items.firstWhere((dog) => dog.id != 'fenice');
    expect(copy.box, '');
    expect(copy.stato, DogStato.inRifugio);
    expect(copy.pesoKg, isNull);
    expect(copy.fotoCount, 0);
    expect(copy.fotoCopertinaId, isNull);
    expect(copy.storicoStati, hasLength(1));
    expect(copy.storicoStati.single.stato, DogStato.inRifugio);
    expect(copy.microchip, '');
  });

  testWidgets('peso con data nel futuro rifiutato', (tester) async {
    final weights = InMemoryWeightRepository();
    await pumpDog(tester, weights: weights);
    await openSalute(tester);
    await tester.ensureVisible(find.byKey(DogSaluteTab.addWeightKey));
    await tester.tap(find.byKey(DogSaluteTab.addWeightKey));
    await tester.pumpAndSettle();
    expect(find.byType(AddWeightSheet), findsOneWidget);

    await tester.enterText(find.byKey(AddWeightSheet.kgKey), '12');
    // Il campo data è di sola lettura (si compila dal selettore): si imposta
    // il testo come farebbe il selettore, scegliendo domani.
    tester
            .widget<TextField>(
              find.descendant(
                of: find.byKey(AddWeightSheet.dataKey),
                matching: find.byType(TextField),
              ),
            )
            .controller!
            .text =
        '09/09/2026';
    await tester.pump();
    await tester.ensureVisible(find.byKey(AddWeightSheet.saveKey));
    await tester.tap(find.byKey(AddWeightSheet.saveKey));
    await tester.pumpAndSettle();

    expect(find.text('La data non può essere nel futuro.'), findsOneWidget);
    expect(await weights.watchByDog('fenice').first, isEmpty);
  });

  Future<void> pumpEdit(WidgetTester tester, InMemoryDogRepository dogs) async {
    final auth = FakeAuthRepository();
    await auth.signIn(
      email: 'giovanna@amiciperlacoda.it',
      password: 'corretta',
    );
    await pumpApp(
      tester,
      auth: auth,
      initialLocation: AppRoutes.dogModifica('fenice'),
      size: const Size(360, 1100),
      dogs: dogs,
      dogListNow: now,
    );
  }

  Future<void> tapSave(WidgetTester tester) async {
    await tester.ensureVisible(find.byKey(EditDogPage.saveKey));
    await tester.tap(find.byKey(EditDogPage.saveKey));
    await tester.pumpAndSettle();
  }

  for (final legacy in [DateTime(2027, 1, 1), DateTime(202, 1, 1)]) {
    testWidgets(
      'cane con ingresso vecchio ${legacy.year}: rinominare salva comunque',
      (tester) async {
        final base = testListDogs().firstWhere((dog) => dog.id == 'fenice');
        final dogs = InMemoryDogRepository([
          base.copyWith(dataIngresso: legacy),
        ]);
        await pumpEdit(tester, dogs);

        await tester.enterText(find.byKey(EditDogPage.nomeKey), 'Fenice Bis');
        await tester.pump();
        await tapSave(tester);

        final saved = dogs.items.single;
        expect(saved.nome, 'Fenice Bis');
        expect(saved.dataIngresso, legacy);
      },
    );
  }

  testWidgets('cambiare ingresso in una data futura viene rifiutato', (
    tester,
  ) async {
    final dogs = InMemoryDogRepository(testListDogs());
    final original = dogs.items
        .firstWhere((dog) => dog.id == 'fenice')
        .dataIngresso;
    await pumpEdit(tester, dogs);

    await tester.enterText(
      find.widgetWithText(TextField, formatItalianDate(original)),
      '09/09/2026',
    );
    await tester.pump();
    await tapSave(tester);

    expect(find.text('La data non può essere nel futuro.'), findsOneWidget);
    expect(
      dogs.items.firstWhere((dog) => dog.id == 'fenice').dataIngresso,
      original,
    );
  });
}
