import 'package:amici_per_la_coda/core/format_it.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parseItalianDate', () {
    test('accetta l\'anno a 4 cifre', () {
      expect(parseItalianDate('01/02/2026'), DateTime(2026, 2, 1));
    });

    test('01/01/202 rifiutata (anno incompleto)', () {
      expect(parseItalianDate('01/01/202'), isNull);
      expect(parseItalianDate('01/01/20'), isNull);
      expect(parseItalianDate('01/01/20266'), isNull);
      expect(parseItalianDate('01/01/0202'), DateTime(202, 1, 1));
    });

    test('date impossibili rifiutate', () {
      expect(parseItalianDate('31/02/2026'), isNull);
    });
  });

  group('parseItalianDecimal', () {
    test('importi validi', () {
      expect(parseItalianDecimal('12,5'), 12.5);
      expect(parseItalianDecimal('€ 3'), 3);
      expect(parseItalianDecimal('0'), 0);
    });

    test('-3, NaN e Infinity rifiutati', () {
      expect(parseItalianDecimal('-3'), isNull);
      expect(parseItalianDecimal('-0,5'), isNull);
      expect(parseItalianDecimal('NaN'), isNull);
      expect(parseItalianDecimal('Infinity'), isNull);
      expect(parseItalianDecimal('-Infinity'), isNull);
    });
  });

  test('isFutureDate: oggi è ammesso, domani no', () {
    final now = DateTime(2026, 9, 8, 15, 30);
    expect(isFutureDate(DateTime(2026, 9, 8), now), isFalse);
    expect(isFutureDate(DateTime(2026, 9, 8, 23, 59), now), isFalse);
    expect(isFutureDate(DateTime(2026, 9, 9), now), isTrue);
    expect(isFutureDate(DateTime(2026, 9, 7), now), isFalse);
  });

  test('formatItalianDate riempie anno a 4 cifre (round-trip legacy)', () {
    final text = formatItalianDate(DateTime(202, 1, 1));
    expect(text, '01/01/0202');
    expect(parseItalianDate(text), DateTime(202, 1, 1));
  });
}
