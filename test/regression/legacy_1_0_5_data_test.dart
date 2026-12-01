import 'package:amici_per_la_coda/data/firestore/firestore_repositories.dart';
import 'package:amici_per_la_coda/data/models/enums.dart';
import 'package:amici_per_la_coda/data/models/note.dart';
import 'package:amici_per_la_coda/features/adoptions/adoption_detail_page.dart';
import 'package:amici_per_la_coda/features/adoptions/adoptions_page.dart';
import 'package:amici_per_la_coda/features/adoptions/family_link.dart';
import 'package:amici_per_la_coda/features/boxes/boxes_page.dart';
import 'package:amici_per_la_coda/features/dogs/dog_detail_page.dart';
import 'package:amici_per_la_coda/features/dogs/dog_tabs.dart';
import 'package:amici_per_la_coda/router.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/dog_fixtures.dart';
import '../helpers/fake_auth_repository.dart';
import '../helpers/pump_app.dart';

/// Simula l'apertura della 1.0.6 su dati scritti dalla 1.0.5: documenti
/// senza i campi opzionali nuovi (`tipo` sulle adozioni, `spesaId` sulle cure,
/// `fotoCount` sul cane), box con ID `a_1`, legame famiglia-cane vecchio e
/// note con `autoreId` vuoto. Nessun dato reale.
void main() {
  final now = DateTime(2026, 9, 10, 12);

  late FakeFirebaseFirestore db;

  Future<void> seed() async {
    db = FakeFirebaseFirestore();
    for (final dog in testListDogs()) {
      final map = dog.toMap()..remove('fotoCount');
      await db.collection('dogs').doc(dog.id).set(map);
    }
    final luna = testDog(
      id: 'luna',
      nome: '[PROVA] Luna',
      settore: 'A',
      box: '1',
    ).toMap()..remove('fotoCount');
    await db.collection('dogs').doc('luna').set(luna);
    await db
        .collection('boxes')
        .doc('a_1')
        .set(testBox(id: 'a_1', settore: 'A', numero: '1').toMap());
    await db
        .collection('boxes')
        .doc('b_7')
        .set(testBox(id: 'b_7', settore: 'B', numero: '7').toMap());

    // Richiesta senza `tipo` (campo assente) e legame famiglia vecchio.
    final request = testAdoption(
      id: 'ad1',
      dogId: 'fenice',
      referenteId: 'uid-1',
    ).toMap()..remove('tipo');
    await db.collection('adoptions').doc('ad1').set(request);
    final link = testAdoption(
      id: 'l1',
      dogId: 'nina',
      stato: AdoptionStato.adottato,
      storicoStati: const [],
      referenteId: '',
      questionario: emptyQuestionario,
      richiedente: testRichiedente(nome: 'Marta', cognome: 'Rossi'),
    ).toMap()..remove('tipo');
    await db.collection('adoptions').doc('l1').set(link);

    // Cura con costo ma senza `spesaId`.
    final health = testHealth(
      id: 'h1',
      dogId: 'fenice',
      costo: 35,
      descrizione: 'Richiamo antirabbica',
      prossimaScadenza: DateTime.utc(2026, 12, 1),
    ).toMap()..remove('spesaId');
    await db.collection('health').doc('h1').set(health);
    await db
        .collection('weights')
        .doc('w1')
        .set(testWeight(id: 'w1', dogId: 'fenice').toMap());
    await db
        .collection('expenses')
        .doc('e1')
        .set(testExpense(id: 'e1', dogId: 'fenice').toMap());
    await db
        .collection('appointments')
        .doc('ap1')
        .set(
          testAppointment(
            id: 'ap1',
            dogId: 'fenice',
            inizio: DateTime(2026, 9, 12, 10),
          ).toMap(),
        );
    final note = Note(
      id: 'n1',
      dogId: 'fenice',
      tipo: NoteTipo.generale,
      testo: 'Nota scritta dalla vecchia versione',
      autoreId: '',
      createdAt: DateTime.utc(2026, 8, 20),
    );
    await db.collection('notes').doc('n1').set(note.toMap());
  }

  Future<void> open(WidgetTester tester, String location) async {
    final auth = FakeAuthRepository();
    await auth.signIn(
      email: 'giovanna@amiciperlacoda.it',
      password: 'corretta',
    );
    await pumpApp(
      tester,
      auth: auth,
      size: const Size(360, 1100),
      initialLocation: location,
      dogListNow: now,
      dogs: FirestoreDogRepository(db),
      adoptions: FirestoreAdoptionRepository(db),
      health: FirestoreHealthRepository(db),
      weights: FirestoreWeightRepository(db),
      expenses: FirestoreExpenseRepository(db),
      appointments: FirestoreAppointmentRepository(db),
      notes: FirestoreNoteRepository(db),
      boxes: FirestoreBoxRepository(db),
      photos: FirestorePhotoRepository(db),
      sponsorships: FirestoreSponsorshipRepository(db),
    );
  }

  setUp(seed);

  Finder tab(String label) => find.descendant(
    of: find.byKey(DogDetailPage.tabBarKey),
    matching: find.text(label),
  );

  testWidgets('home con dati 1.0.5', (tester) async {
    await open(tester, AppRoutes.home);
    expect(tester.takeException(), isNull);
    expect(find.textContaining('Fenice'), findsWidgets);
  });

  testWidgets('lista cani con dati 1.0.5', (tester) async {
    await open(tester, AppRoutes.animali);
    expect(tester.takeException(), isNull);
    expect(find.textContaining('Fenice'), findsWidgets);
    expect(find.textContaining('Luna'), findsWidgets);
  });

  testWidgets('dettaglio cane: tutte le tab senza eccezioni', (tester) async {
    await open(tester, AppRoutes.dog('fenice'));
    expect(find.byType(DogDetailPage), findsOneWidget);
    expect(find.text('Dolce, forte, speciale.'), findsOneWidget);
    for (final t in DogSheetTab.values) {
      await tester.tap(tab(t.label));
      await tester.pumpAndSettle();
      expect(
        tester.takeException(),
        isNull,
        reason: 'la tab ${t.label} lancia un\'eccezione',
      );
      expect(find.byKey(DogDetailPage.tabBodyKey(t)), findsOneWidget);
    }
    await tester.tap(tab('Note'));
    await tester.pumpAndSettle();
    expect(find.text('Nota scritta dalla vecchia versione'), findsOneWidget);
    await tester.tap(tab('Salute'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Richiamo antirabbica'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('lista richieste con richiesta e legame famiglia vecchio', (
    tester,
  ) async {
    await open(tester, AppRoutes.richieste);
    expect(tester.takeException(), isNull);
    expect(find.byType(AdoptionsPage), findsOneWidget);
    expect(find.byKey(AdoptionsPage.cardKey('ad1')), findsOneWidget);
  });

  testWidgets('dettaglio richiesta senza tipo', (tester) async {
    await open(tester, '${AppRoutes.richieste}/ad1');
    expect(tester.takeException(), isNull);
    expect(find.byType(AdoptionDetailPage), findsOneWidget);
    expect(find.textContaining('Verdi'), findsWidgets);
  });

  testWidgets('dettaglio del legame famiglia vecchio non lancia', (
    tester,
  ) async {
    await open(tester, '${AppRoutes.richieste}/l1');
    expect(tester.takeException(), isNull);
  });

  testWidgets('box con ID a_1', (tester) async {
    await open(tester, AppRoutes.box);
    expect(tester.takeException(), isNull);
    expect(find.byKey(BoxesPage.cardKey('a_1')), findsOneWidget);
    expect(find.byKey(BoxesPage.cardKey('b_7')), findsOneWidget);
  });
}
