import 'package:amici_per_la_coda/data/models/adoption.dart';
import 'package:amici_per_la_coda/data/models/enums.dart';
import 'package:amici_per_la_coda/features/adoptions/family_link.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/dog_fixtures.dart';
import '../../helpers/fake_adopter_repository.dart';
import '../../helpers/fake_adoption_repository.dart';

void main() {
  Adoption legacyLink({String id = 'l1', String dogId = 'k', DateTime? at}) =>
      testAdoption(
        id: id,
        dogId: dogId,
        stato: AdoptionStato.adottato,
        storicoStati: const [],
        referenteId: '',
        questionario: emptyQuestionario,
        dataRichiesta: at,
      );

  test('familyLinkOf prende l\'adozione più recente del cane', () {
    final older = testAdoption(
      id: 'a1',
      dogId: 'k',
      tipo: 'famiglia',
      dataRichiesta: DateTime.utc(2026, 1, 1),
    );
    final newer = testAdoption(
      id: 'a2',
      dogId: 'k',
      tipo: 'famiglia',
      dataRichiesta: DateTime.utc(2026, 9, 1),
    );
    expect(familyLinkOf([older, newer], 'k')?.id, 'a2');
    expect(familyLinkOf([older, newer], 'altro'), isNull);
  });

  test('markDogAdottatoIfNeeded non riscrive lo storico se già adottato', () {
    final dog = testDog(stato: DogStato.adottato, adottabile: true);
    final now = DateTime.utc(2026, 9, 19);
    final result = markDogAdottatoIfNeeded(dog: dog, now: now, autoreId: 'u1');
    expect(result.wroteStorico, isFalse);
    expect(result.dog.adottabile, isFalse);
    expect(result.dog.storicoStati.length, dog.storicoStati.length);
  });

  test('markDogAdottatoIfNeeded da in_rifugio scrive adottato', () {
    final dog = testDog(stato: DogStato.inRifugio, adottabile: true);
    final now = DateTime.utc(2026, 9, 19);
    final result = markDogAdottatoIfNeeded(dog: dog, now: now, autoreId: 'u1');
    expect(result.wroteStorico, isTrue);
    expect(result.dog.stato, DogStato.adottato);
    expect(result.dog.adottabile, isFalse);
  });

  test('familyLinkOf ignora le richieste vere', () {
    final request = testAdoption(id: 'r1', dogId: 'k');
    expect(familyLinkOf([request], 'k'), isNull);
    final link = legacyLink(at: DateTime.utc(2026, 1, 1));
    expect(familyLinkOf([request, link], 'k')?.id, 'l1');
  });

  test('replaceDogFamily non cancella una richiesta vera', () async {
    final request = testAdoption(id: 'r1', dogId: 'k', adopterId: 'adp1');
    final old = legacyLink(id: 'l1');
    final adoptions = InMemoryAdoptionRepository([request, old]);
    final adopters = InMemoryAdopterRepository([
      testAdopter(id: 'adp1', adozioniIds: const ['r1']),
      testAdopter(id: 'adp2'),
    ]);
    await replaceDogFamily(
      adoptions: adoptions,
      adopters: adopters,
      existing: [request, old],
      adopter: testAdopter(id: 'adp2'),
      dogId: 'k',
      uid: 'u1',
      now: DateTime.utc(2026, 9, 1),
    );
    final ids = adoptions.items.map((e) => e.id).toList();
    expect(ids, contains('r1'));
    expect(ids, isNot(contains('l1')));
    expect(adoptions.items, hasLength(2));
    expect(adoptions.items.firstWhere((e) => e.id != 'r1').tipo, 'famiglia');
  });

  test('tipo sopravvive a toMap/fromMap e manca se null', () {
    final link = legacyLink();
    final tagged = testAdoption(id: 't', tipo: 'famiglia');
    expect(Adoption.fromMap('t', tagged.toMap()).tipo, 'famiglia');
    expect(link.toMap().containsKey('tipo'), isFalse);
  });

  test('un documento senza tipo si legge', () {
    final map = testAdoption(id: 'x').toMap()..remove('tipo');
    expect(Adoption.fromMap('x', map).tipo, isNull);
  });
}
