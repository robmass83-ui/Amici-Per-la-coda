import 'package:amici_per_la_coda/core/firestore_codec.dart';
import 'package:amici_per_la_coda/data/firestore/firestore_repositories.dart';
import 'package:amici_per_la_coda/data/models/weight.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/dog_fixtures.dart';
import '../helpers/fake_dog_repository.dart';

Weight _peso(String id, DateTime data, double kg) {
  return Weight(
    id: id,
    dogId: 'fenice',
    data: data,
    kg: kg,
    autoreId: 'test',
    note: '',
    audit: Audit.seed(data, by: 'test'),
  );
}

void main() {
  test(
    'saveAdoptionAndDog scrive richiesta e cane senza toccare peso e foto',
    () async {
      final db = FakeFirebaseFirestore();
      final repo = FirestoreAdoptionRepository(db);
      await db
          .collection('dogs')
          .doc('fenice')
          .set(
            testDog(id: 'fenice', pesoKg: 22).toMap()
              ..['fotoCount'] = 3
              ..['fotoCopertinaId'] = 'p9',
          );

      await repo.saveAdoptionAndDog(
        testAdoption(id: 'ad1', dogId: 'fenice'),
        testDog(id: 'fenice', pesoKg: 10, fotoCount: 1, nome: 'Fenice nuova'),
      );

      expect(
        (await db.collection('adoptions').doc('ad1').get()).exists,
        isTrue,
      );
      final data = (await db.collection('dogs').doc('fenice').get()).data()!;
      expect(data['nome'], 'Fenice nuova');
      expect(data['pesoKg'], 22);
      expect(data['fotoCount'], 3);
      expect(data['fotoCopertinaId'], 'p9');
    },
  );

  group('FirestoreDogRepository', () {
    test('save non riporta indietro fotoCount', () async {
      final db = FakeFirebaseFirestore();
      final repo = FirestoreDogRepository(db);
      await db
          .collection('dogs')
          .doc('fenice')
          .set(
            testDog(id: 'fenice', pesoKg: 22).toMap()
              ..['fotoCount'] = 3
              ..['fotoCopertinaId'] = 'p9',
          );

      // Copia vecchia sul telefono: 1 foto, nessuna copertina, peso diverso.
      final stale = testDog(id: 'fenice', pesoKg: 10, fotoCount: 1);
      await repo.save(stale.copyWith(nome: 'Fenice nuova'));

      final data = (await db.collection('dogs').doc('fenice').get()).data()!;
      expect(data['fotoCount'], 3);
      expect(data['fotoCopertinaId'], 'p9');
      expect(data['pesoKg'], 22);
      expect(data['nome'], 'Fenice nuova');
    });

    test('save svuota un campo svuotato dall\'utente', () async {
      final db = FakeFirebaseFirestore();
      final repo = FirestoreDogRepository(db);
      final dog = testDog(
        id: 'fenice',
        noteCarattere: 'x',
      ).copyWith(referenteId: 'v1', dataSterilizzazione: DateTime.utc(2024));
      await repo.create(dog);

      await repo.save(
        dog.copyWith(
          noteCarattere: '',
          clearReferenteId: true,
          clearDataSterilizzazione: true,
        ),
      );

      final data = (await db.collection('dogs').doc('fenice').get()).data()!;
      expect(data.containsKey('referenteId'), isTrue);
      expect(data['referenteId'], isNull);
      expect(data['dataSterilizzazione'], isNull);
      expect(data['noteCarattere'], '');
    });

    test('create scrive tutti i campi', () async {
      final db = FakeFirebaseFirestore();
      final repo = FirestoreDogRepository(db);
      final dog = testDog(
        id: 'fenice',
        pesoKg: 22,
        fotoCount: 2,
      ).copyWith(fotoCopertinaId: 'p1');
      await repo.create(dog);

      final data = (await db.collection('dogs').doc('fenice').get()).data()!;
      expect(data, dog.toMap());
      expect(data['pesoKg'], 22);
      expect(data['fotoCount'], 2);
      expect(data['fotoCopertinaId'], 'p1');
    });
  });

  group('FirestoreWeightRepository', () {
    test('peso storico non diventa peso attuale', () async {
      final db = FakeFirebaseFirestore();
      final dogs = FirestoreDogRepository(db);
      final weights = FirestoreWeightRepository(db);
      await dogs.create(testDog(id: 'fenice', pesoKg: null));

      await weights.save(_peso('w1', DateTime.utc(2026, 11, 10), 20));
      await weights.save(_peso('w2', DateTime.utc(2026, 12, 1), 22));
      expect((await dogs.getById('fenice'))!.pesoKg, 22);

      await weights.save(_peso('w3', DateTime.utc(2026, 11, 5), 18));
      expect((await dogs.getById('fenice'))!.pesoKg, 22);
    });

    test('peso con la data più recente diventa peso attuale', () async {
      final db = FakeFirebaseFirestore();
      final dogs = FirestoreDogRepository(db);
      final weights = FirestoreWeightRepository(db);
      await dogs.create(testDog(id: 'fenice', pesoKg: null));

      await weights.save(_peso('w1', DateTime.utc(2026, 11, 10), 20));
      await weights.save(_peso('w2', DateTime.utc(2026, 12, 1), 22));
      // Correzione del peso più recente spostato indietro nel tempo.
      await weights.save(_peso('w2', DateTime.utc(2026, 11, 1), 21));
      expect((await dogs.getById('fenice'))!.pesoKg, 20);
    });
  });

  group('InMemoryDogRepository (stessa semantica)', () {
    test('save non riporta indietro foto e peso', () async {
      final repo = InMemoryDogRepository([
        testDog(
          id: 'fenice',
          pesoKg: 22,
          fotoCount: 3,
        ).copyWith(fotoCopertinaId: 'p9'),
      ]);
      await repo.save(
        testDog(id: 'fenice', pesoKg: 10, fotoCount: 1, nome: 'Nuova'),
      );
      final dog = (await repo.getById('fenice'))!;
      expect(dog.fotoCount, 3);
      expect(dog.fotoCopertinaId, 'p9');
      expect(dog.pesoKg, 22);
      expect(dog.nome, 'Nuova');
    });

    test('create scrive tutti i campi', () async {
      final repo = InMemoryDogRepository();
      await repo.create(testDog(id: 'fenice', pesoKg: 22, fotoCount: 2));
      final dog = (await repo.getById('fenice'))!;
      expect(dog.fotoCount, 2);
      expect(dog.pesoKg, 22);
    });
  });
}
