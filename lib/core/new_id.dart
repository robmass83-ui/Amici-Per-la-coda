import 'dart:math';

final _random = Random.secure();
const _alphabet = '0123456789abcdefghijklmnopqrstuvwxyz';

/// Id di un nuovo documento: `prefisso_<microsecondi>_<indice><4 caratteri>`.
///
/// I 4 caratteri casuali evitano che due salvataggi con lo stesso [now]
/// (stesso istante o stesso orologio fermo) producano lo stesso id e si
/// sovrascrivano. Il prefisso resta il primo segmento prima di `_`.
String newEntityId(String prefix, DateTime now, {int index = 0}) {
  final rand = String.fromCharCodes([
    for (var i = 0; i < 4; i++)
      _alphabet.codeUnitAt(_random.nextInt(_alphabet.length)),
  ]);
  return '${prefix}_${now.microsecondsSinceEpoch}_$index$rand';
}
