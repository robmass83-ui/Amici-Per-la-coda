import 'package:amici_per_la_coda/features/contabilita/anni_page.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fake_auth_repository.dart';
import 'helpers/pump_app.dart';

void main() {
  Future<void> openAt(WidgetTester tester, String location) async {
    final auth = FakeAuthRepository();
    await auth.signIn(
      email: 'giovanna@amiciperlacoda.it',
      password: 'corretta',
    );
    await pumpApp(tester, auth: auth, initialLocation: location);
  }

  testWidgets('/contabilita/abc/x non crasha e torna alla lista anni', (
    tester,
  ) async {
    await openAt(tester, '/contabilita/abc/x');

    expect(tester.takeException(), isNull);
    expect(find.byType(AnniContabiliPage), findsOneWidget);
  });

  testWidgets('/contabilita/abc non crasha', (tester) async {
    await openAt(tester, '/contabilita/abc');

    expect(tester.takeException(), isNull);
    expect(find.byType(AnniContabiliPage), findsOneWidget);
  });
}
