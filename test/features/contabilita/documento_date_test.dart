import 'package:amici_per_la_coda/features/contabilita/anno_page.dart';
import 'package:amici_per_la_coda/features/contabilita/documento_sheet.dart';
import 'package:amici_per_la_coda/router.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_contabilita_repository.dart';
import '../../helpers/pump_app.dart';

void main() {
  test('data predefinita: oggi se nell\'anno, altrimenti 31/12', () {
    expect(
      dataPredefinitaDocumento(DateTime(2026, 3, 5, 14), 2026),
      DateTime(2026, 3, 5),
    );
    expect(
      dataPredefinitaDocumento(DateTime(2027, 1, 2), 2026),
      DateTime(2026, 12, 31),
    );
  });

  Future<void> apri(WidgetTester tester, DateTime now) async {
    final auth = FakeAuthRepository();
    await auth.signIn(
      email: 'giovanna@amiciperlacoda.it',
      password: 'corretta',
    );
    await pumpApp(
      tester,
      auth: auth,
      contabilita: InMemoryContabilitaRepository(),
      clock: () => now,
      initialLocation: AppRoutes.contabilitaAnno(2026),
      size: const Size(360, 900),
    );
    await tester.tap(find.byKey(AnnoContabilePage.aggiungiKey));
    await tester.pumpAndSettle();
  }

  testWidgets('data documento dentro l\'anno dell\'archivio', (tester) async {
    await apri(tester, DateTime(2027, 2, 3));
    expect(find.text('31/12/2026'), findsOneWidget);
  });

  testWidgets('data documento di oggi se l\'anno coincide', (tester) async {
    await apri(tester, DateTime(2026, 2, 3));
    expect(find.text('03/02/2026'), findsOneWidget);
  });

  testWidgets('il selettore è limitato all\'anno', (tester) async {
    await apri(tester, DateTime(2027, 2, 3));
    await tester.tap(find.text('31/12/2026'));
    await tester.pumpAndSettle();
    final picker = tester.widget<CalendarDatePicker>(
      find.byType(CalendarDatePicker),
    );
    expect(picker.firstDate, DateTime(2026, 1, 1));
    expect(picker.lastDate, DateTime(2026, 12, 31));
  });
}
