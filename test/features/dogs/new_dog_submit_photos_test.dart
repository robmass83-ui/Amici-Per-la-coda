import 'dart:typed_data';

import 'package:amici_per_la_coda/data/models/photo.dart';
import 'package:amici_per_la_coda/data/models/weight.dart';
import 'package:amici_per_la_coda/features/dogs/new_dog/new_dog_draft.dart';
import 'package:amici_per_la_coda/features/dogs/new_dog/new_dog_draft_store.dart';
import 'package:amici_per_la_coda/features/dogs/new_dog/new_dog_submit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_dog_repository.dart';
import '../../helpers/fake_photo_repository.dart';
import '../../helpers/fake_weight_repository.dart';
import '../../helpers/test_image.dart';

class _FailingPhotoRepository extends InMemoryPhotoRepository {
  @override
  Future<Photo> upload(
    String dogId,
    Uint8List bytes, {
    bool asCover = false,
    required String createdBy,
  }) async {
    throw Exception('rete assente');
  }
}

class _FailingWeightRepository extends InMemoryWeightRepository {
  @override
  Future<void> save(Weight weight) async {
    throw Exception('permesso negato');
  }
}

void main() {
  test(
    'foto fallite dopo la creazione: cane salvato, bozza cancellata',
    () async {
      final dogs = InMemoryDogRepository();
      final drafts = InMemoryDogDraftStore();
      await drafts.save('uid-test', const NewDogDraft(nome: 'Primo'));

      final result = await submitNewDog(
        draft: const NewDogDraft(nome: 'Primo'),
        photos: [tinyPngBytes()],
        dogs: dogs,
        uid: 'uid-test',
        now: DateTime(2026, 12, 2, 9),
        photoRepo: _FailingPhotoRepository(),
        drafts: drafts,
      );

      expect(result.photosFailed, isTrue);
      expect(dogs.items, hasLength(1));
      expect(dogs.items.single.id, result.dogId);
      expect(await drafts.load('uid-test'), isNull);
    },
  );

  test('foto caricate: photosFailed è falso', () async {
    final dogs = InMemoryDogRepository();
    final result = await submitNewDog(
      draft: const NewDogDraft(nome: 'Primo'),
      photos: [tinyPngBytes()],
      dogs: dogs,
      uid: 'uid-test',
      now: DateTime(2026, 12, 2, 9),
      photoRepo: InMemoryPhotoRepository(dogs: dogs),
    );
    expect(result.photosFailed, isFalse);
  });

  test(
    'errore dopo la creazione: niente eccezione, bozza cancellata, dataFailed',
    () async {
      final dogs = InMemoryDogRepository();
      final drafts = InMemoryDogDraftStore();
      const draft = NewDogDraft(nome: 'Primo', pesoText: '12,5');
      await drafts.save('uid-test', draft);

      final result = await submitNewDog(
        draft: draft,
        photos: const [],
        dogs: dogs,
        uid: 'uid-test',
        now: DateTime(2026, 12, 2, 9),
        weights: _FailingWeightRepository(),
        drafts: drafts,
      );

      expect(result.dataFailed, isTrue);
      expect(result.photosFailed, isFalse);
      expect(dogs.items, hasLength(1));
      expect(dogs.items.single.id, result.dogId);
      expect(await drafts.load('uid-test'), isNull);
    },
  );
}
