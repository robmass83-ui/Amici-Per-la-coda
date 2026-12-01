import 'dart:typed_data';

import 'package:amici_per_la_coda/data/documents/document_codec.dart';
import 'package:amici_per_la_coda/data/firestore/firestore_repositories.dart';
import 'package:amici_per_la_coda/data/models/app_document.dart';
import 'package:amici_per_la_coda/data/models/enums.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('chunkBatches tiene ogni batch sotto il limite', () {
    final chunks = List.generate(14, (_) => 'a' * 800 * 1024);
    final batches = chunkBatches(chunks);
    expect(batches.length, greaterThan(1));
    for (final batch in batches) {
      final size = batch.fold<int>(0, (sum, c) => sum + c.length);
      expect(size, lessThan(9 * 1024 * 1024));
    }
    expect(batches.expand((b) => b).length, 14);
    expect(chunkBatches(const []), isEmpty);
    expect(chunkBatches(['abc'], maxBytes: 1), [
      ['abc'],
    ]);
  });

  test('documento da 9 MB salvato in più batch e riletto identico', () async {
    final db = FakeFirebaseFirestore();
    final repo = FirestoreDocumentRepository(db);
    final bytes = Uint8List.fromList(
      List.generate(9 * 1024 * 1024, (i) => i % 251),
    );
    final doc = AppDocument(
      id: 'd1',
      dogId: 'dog1',
      adoptionId: null,
      adopterId: '',
      tipo: DocumentTipo.altro,
      nome: 'Grande',
      mime: 'application/pdf',
      chunkCount: 0,
      contenutoB64: null,
      caricatoIl: DateTime.utc(2026, 1, 1),
      caricatoDa: 'uid',
    );
    final saved = await repo.saveBytes(doc, bytes);
    expect(saved.chunkCount, greaterThan(1));
    final chunks = await db
        .collection('documents')
        .doc('d1')
        .collection('chunks')
        .get();
    expect(chunks.docs, hasLength(saved.chunkCount));
    expect(await repo.loadBytes('d1'), bytes);
  });
}
