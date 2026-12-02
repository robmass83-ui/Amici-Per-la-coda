import 'package:amici_per_la_coda/data/models/enums.dart';
import 'package:amici_per_la_coda/features/dogs/health_labels.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/dog_fixtures.dart';

void main() {
  test('un vaccino rinnovato non lascia la vecchia scadenza', () {
    final scadenze = prossimeScadenzeDi([
      testHealth(
        id: 'vecchio',
        dogId: 'fenice',
        descrizione: 'Rabbia',
        data: DateTime.utc(2025, 1, 10),
        prossimaScadenza: DateTime.utc(2026, 1, 10),
      ),
      testHealth(
        id: 'rinnovo',
        dogId: 'fenice',
        descrizione: 'rabbia ',
        data: DateTime.utc(2026, 1, 8),
        prossimaScadenza: DateTime.utc(2027, 1, 8),
      ),
      testHealth(
        id: 'sverm',
        dogId: 'fenice',
        tipo: HealthTipo.sverminazione,
        descrizione: 'Sverminazione',
        data: DateTime.utc(2026, 2, 1),
        prossimaScadenza: DateTime.utc(2026, 5, 1),
      ),
    ]);
    expect(scadenze.map((r) => r.id), ['sverm', 'rinnovo']);
  });

  test('un rinnovo senza nuova scadenza toglie quella vecchia', () {
    final scadenze = prossimeScadenzeDi([
      testHealth(
        id: 'vecchio',
        dogId: 'fenice',
        data: DateTime.utc(2025, 1, 10),
        prossimaScadenza: DateTime.utc(2026, 1, 10),
      ),
      testHealth(
        id: 'rinnovo',
        dogId: 'fenice',
        data: DateTime.utc(2026, 1, 8),
      ),
    ]);
    expect(scadenze, isEmpty);
  });
}
