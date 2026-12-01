import 'package:amici_per_la_coda/features/dogs/new_dog/new_dog_validation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('nome vuoto non è valido', () {
    expect(validateNomeCane(''), 'Inserisci il nome del cane.');
    expect(validateNomeCane('   '), 'Inserisci il nome del cane.');
    expect(validateNomeCane('Fenice'), isNull);
  });

  test('microchip accetta vuoto o esattamente 15 cifre', () {
    expect(validateMicrochip(''), isNull);
    expect(validateMicrochip('380260170123456'), isNull);
    expect(validateMicrochip('123'), 'Il microchip deve avere 15 cifre.');
    expect(
      validateMicrochip('3802601701234567'),
      'Il microchip deve avere 15 cifre.',
    );
    expect(
      validateMicrochip('38026017012345a'),
      'Il microchip deve avere 15 cifre.',
    );
  });

  test('estrae 15 cifre da un codice con caratteri extra', () {
    expect(extractMicrochipDigits('380260170123456'), '380260170123456');
    expect(extractMicrochipDigits('MC 380260170123456'), '380260170123456');
    expect(extractMicrochipDigits('123'), isNull);
  });

  test('data ingresso obbligatoria', () {
    expect(validateDataIngresso(null), 'Inserisci la data di ingresso.');
    expect(validateDataIngresso(DateTime(2026, 9, 8)), isNull);
  });

  test('data opzionale: vuota ok, valida ok, invalida errore', () {
    expect(validateOptionalItalianDate(''), isNull);
    expect(validateOptionalItalianDate('  '), isNull);
    expect(validateOptionalItalianDate('19/09/2026'), isNull);
    expect(
      validateOptionalItalianDate('32/13/2026'),
      'Data non valida (gg/mm/aaaa).',
    );
  });

  test('nascita e ingresso nel futuro rifiutati, oggi ammesso', () {
    final now = DateTime(2026, 9, 8, 10);
    expect(
      validateOptionalItalianDate('09/09/2026', now: now),
      'La data non può essere nel futuro.',
    );
    expect(validateOptionalItalianDate('08/09/2026', now: now), isNull);
    expect(
      validateDataIngresso(DateTime(2026, 9, 9), now: now),
      'La data non può essere nel futuro.',
    );
    expect(validateDataIngresso(DateTime(2026, 9, 8), now: now), isNull);
    // Senza «now» il controllo non si applica (date opzionali di altro tipo).
    expect(validateOptionalItalianDate('09/09/2099'), isNull);
  });
}
