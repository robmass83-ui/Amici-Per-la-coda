import 'package:amici_per_la_coda/core/new_id.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 1, 10, 30);

  test('newEntityId con lo stesso now dà ID diversi', () {
    final ids = {for (var i = 0; i < 100; i++) newEntityId('dog', now)};

    expect(ids, hasLength(100));
  });

  test('newEntityId conserva il prefisso', () {
    final id = newEntityId('dog', now);

    expect(id.split('_').first, 'dog');
  });

  test('newEntityId ha il formato prefisso_micro_indice+4 caratteri', () {
    final id = newEntityId('h', now, index: 3);

    expect(
      id,
      matches(RegExp('^h_${now.microsecondsSinceEpoch}_3[0-9a-z]{4}\$')),
    );
  });

  test('newEntityId con indice 0 di default', () {
    final id = newEntityId('adp', now);

    expect(
      id,
      matches(RegExp('^adp_${now.microsecondsSinceEpoch}_0[0-9a-z]{4}\$')),
    );
  });
}
