import 'package:amici_per_la_coda/data/models/adoption.dart';
import 'package:amici_per_la_coda/data/models/enums.dart';
import 'package:amici_per_la_coda/features/adoptions/adoption_labels.dart';
import 'package:amici_per_la_coda/features/dashboard/home_aggregators.dart';
import 'package:amici_per_la_coda/features/stats/stats_aggregators.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/dog_fixtures.dart';

void main() {
  Adoption adottataDicembreConModuloGennaio() {
    return testAdoption(
      stato: AdoptionStato.adottato,
      storicoStati: [
        AdoptionStatoVoce(
          stato: AdoptionStato.ricevuta,
          data: DateTime(2026, 11, 2),
          note: '',
          autoreId: 'uid-1',
        ),
        AdoptionStatoVoce(
          stato: AdoptionStato.adottato,
          data: DateTime(2026, 12, 15),
          note: '',
          autoreId: 'uid-1',
        ),
        AdoptionStatoVoce.moduloInviato(
          moduloId: 'adozione',
          data: DateTime(2027, 1, 10),
          autoreId: 'uid-1',
        ),
      ],
    );
  }

  test('adozione di dicembre resta a dicembre anche con modulo inviato a '
      'gennaio', () {
    final adoption = adottataDicembreConModuloGennaio();

    expect(dataAdozione(adoption), DateTime(2026, 12, 15));
    final dicembre = adozioniPerMeseDi([adoption], 2026);
    expect(dicembre[11], 1);
    expect(dicembre.fold<int>(0, (a, b) => a + b), 1);
    expect(
      adozioniPerMeseDi([adoption], 2027).fold<int>(0, (a, b) => a + b),
      0,
    );
    expect(adozioniDellAnno([adoption], 2026), 1);
    expect(adozioniDellAnno([adoption], 2027), 0);
  });

  test('senza voce adottato (dati vecchi) ripiega sull\'ultima voce', () {
    final legacy = testAdoption(
      stato: AdoptionStato.adottato,
      storicoStati: [
        AdoptionStatoVoce(
          stato: AdoptionStato.visita,
          data: DateTime(2026, 3, 5),
          note: '',
          autoreId: 'uid-1',
        ),
      ],
    );

    expect(dataAdozione(legacy), isNull);
    expect(adozioniPerMeseDi([legacy], 2026)[2], 1);
    expect(adozioniDellAnno([legacy], 2026), 1);
  });
}
