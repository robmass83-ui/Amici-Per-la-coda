import 'package:amici_per_la_coda/features/dogs/export/adoption_export.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/dog_fixtures.dart';
import '../../helpers/fake_health_repository.dart';
import '../../helpers/fake_weight_repository.dart';

void main() {
  test('PDF con dati salute anche se il tab Salute non è aperto', () async {
    final health = InMemoryHealthRepository([
      testHealth(id: 'h1', dogId: 'fenice'),
      testHealth(id: 'h2', dogId: 'altro'),
    ]);
    final weights = InMemoryWeightRepository([
      testWeight(id: 'w1', dogId: 'fenice'),
    ]);
    final data = await loadExportHealthData(
      health: health,
      weights: weights,
      dogId: 'fenice',
    );
    expect(data.health.map((e) => e.id), ['h1']);
    expect(data.weights.map((e) => e.id), ['w1']);
  });

  test('senza repository i dati sono vuoti', () async {
    final data = await loadExportHealthData(
      health: null,
      weights: null,
      dogId: 'fenice',
    );
    expect(data.health, isEmpty);
    expect(data.weights, isEmpty);
  });
}
