import 'package:amici_per_la_coda/core/csv_safe.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('csvSafe neutralizza i prefissi di formula', () {
    expect(csvSafe('=HYPERLINK(1)'), "'=HYPERLINK(1)");
    expect(csvSafe('+1'), "'+1");
    expect(csvSafe('-5'), "'-5");
    expect(csvSafe('@SUM(A1)'), "'@SUM(A1)");
    expect(csvSafe('\tx'), "'\tx");
    expect(csvSafe('\rx'), "'\rx");
  });

  test('csvSafe lascia invariati i testi normali e vuoti', () {
    expect(csvSafe('Fido'), 'Fido');
    expect(csvSafe(''), '');
    expect(csvSafe('a=b'), 'a=b');
  });

  test('csvField applica neutralizzazione e poi escaping', () {
    expect(csvField('=1;2'), '"\'=1;2"');
    expect(csvField('dice "ciao"'), '"dice ""ciao"""');
    expect(csvField('semplice'), 'semplice');
    expect(csvField('a,b'), 'a,b');
  });
}
