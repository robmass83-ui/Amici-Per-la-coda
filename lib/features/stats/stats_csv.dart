import '../../core/csv_safe.dart';
import '../../core/format_it.dart';
import '../../data/models/dog.dart';
import '../../data/models/volunteer.dart';
import '../dogs/dog_labels.dart';
import '../dogs/tab_labels.dart';

const anagrafeCsvHeaders = [
  'Nome',
  'Sesso',
  'Data nascita',
  'Razza',
  'Taglia',
  'Microchip',
  'Stato',
  'Settore',
  'Box',
  'Data ingresso',
  'Adottabile',
  'Archiviato',
  'Referente',
];

/// Escaping per Excel italiano: separatore `;`, campi di testo neutralizzati
/// contro l'iniezione di formule.
String csvEscape(String value) => csvField(value);

/// Il microchip è sempre testo. Se è fatto di sole cifre si scrive `="cifre"`:
/// Excel lo mostra come testo (niente notazione scientifica, niente apice
/// visibile). Altrimenti vale la neutralizzazione di [csvField].
String _csvMicrochip(String chip) {
  if (chip.isEmpty) {
    return '';
  }
  if (RegExp(r'^\d+$').hasMatch(chip)) {
    return '="$chip"';
  }
  return csvField("'$chip");
}

String anagrafeCsvDi(List<Dog> dogs, {List<Volunteer> volunteers = const []}) {
  final rows = List<Dog>.of(dogs)
    ..sort((a, b) => dogDisplayName(a.nome).compareTo(dogDisplayName(b.nome)));
  final lines = <String>[
    anagrafeCsvHeaders.map(csvEscape).join(';'),
    for (final dog in rows)
      [
        csvEscape(dogDisplayName(dog.nome)),
        csvEscape(dogSexLabel(dog.sesso)),
        csvEscape(
          dog.dataNascita == null ? '' : formatItalianDate(dog.dataNascita!),
        ),
        csvEscape(dog.razza),
        csvEscape(tagliaLabel(dog.taglia)),
        _csvMicrochip(dog.microchip),
        csvEscape(dogStatoLabel(dog.stato)),
        csvEscape(dog.settore),
        csvEscape(dog.box),
        csvEscape(formatItalianDate(dog.dataIngresso)),
        csvEscape(
          dog.adottabile == true
              ? 'Sì'
              : dog.adottabile == false
              ? 'No'
              : '',
        ),
        csvEscape(dog.archiviato ? 'Sì' : 'No'),
        csvEscape(volunteerNomeDi(volunteers, dog.referenteId ?? '')),
      ].join(';'),
  ];
  return '﻿${lines.join('\n')}\n';
}
