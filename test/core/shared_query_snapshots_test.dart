import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:amici_per_la_coda/core/firestore_codec.dart';

void main() {
  test('SharedQuerySnapshots riparte dopo un errore', () async {
    final db = FakeFirebaseFirestore();
    await db.collection('c').doc('a').set({'n': 1});
    var subscriptions = 0;
    final shared = SharedQuerySnapshots.fromSource(
      Stream<QuerySnapshot<Map<String, dynamic>>>.multi((c) async {
        subscriptions++;
        if (subscriptions == 1) {
          c.addError(StateError('permission-denied'));
          return;
        }
        c.add(await db.collection('c').get());
      }),
    );

    final errors = <Object>[];
    final first = shared.snapshots().listen((_) {}, onError: errors.add);
    await Future<void>.delayed(Duration.zero);
    expect(errors, hasLength(1));

    // Un nuovo ascoltatore, mentre il primo è ancora attivo, riavvia la sorgente.
    final data = Completer<QuerySnapshot<Map<String, dynamic>>>();
    final second = shared.snapshots().listen(data.complete);
    final snap = await data.future.timeout(const Duration(seconds: 2));
    expect(snap.docs.single.id, 'a');
    expect(subscriptions, 2);
    await first.cancel();
    await second.cancel();
  });
}
