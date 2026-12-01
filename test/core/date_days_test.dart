import 'package:amici_per_la_coda/core/date_days.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('giorniTra attraversa il cambio all\'ora legale', () {
    expect(giorniTra(DateTime(2027, 3, 28), DateTime(2027, 3, 30)), 2);
    expect(giorniTra(DateTime(2027, 3, 27, 23, 30), DateTime(2027, 3, 28)), 1);
  });

  test('giorniTra attraversa il ritorno all\'ora solare', () {
    expect(giorniTra(DateTime(2026, 10, 24), DateTime(2026, 10, 26)), 2);
    expect(giorniTra(DateTime(2026, 10, 25), DateTime(2026, 10, 26)), 1);
  });

  test('giorniTra ignora l\'ora e mantiene il segno', () {
    expect(
      giorniTra(DateTime(2026, 9, 8, 23, 59), DateTime(2026, 9, 9, 0, 1)),
      1,
    );
    expect(giorniTra(DateTime(2026, 9, 8), DateTime(2026, 9, 8, 18)), 0);
    expect(giorniTra(DateTime(2026, 9, 10), DateTime(2026, 9, 8)), -2);
  });
}
