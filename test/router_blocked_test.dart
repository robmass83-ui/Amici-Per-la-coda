import 'package:amici_per_la_coda/data/models/volunteer.dart';
import 'package:amici_per_la_coda/features/auth/account_blocked_page.dart';
import 'package:amici_per_la_coda/features/auth/login_page.dart';
import 'package:amici_per_la_coda/features/dashboard/home_page.dart';
import 'package:amici_per_la_coda/features/settings/settings_page.dart';
import 'package:amici_per_la_coda/router.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/dog_fixtures.dart';
import 'helpers/fake_auth_repository.dart';
import 'helpers/fake_volunteer_repository.dart';
import 'helpers/pump_app.dart';

/// Lo stream volontari fallisce come Firestore quando le regole negano.
class _DeniedVolunteers extends InMemoryVolunteerRepository {
  _DeniedVolunteers() : super([testVolunteer()]);

  @override
  Stream<List<Volunteer>> watchAll() {
    return Stream<List<Volunteer>>.error(
      FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied'),
    );
  }
}

/// Errore generico (es. rete): nessun cambio rispetto a prima.
class _BrokenVolunteers extends InMemoryVolunteerRepository {
  _BrokenVolunteers() : super([testVolunteer()]);

  @override
  Stream<List<Volunteer>> watchAll() {
    return Stream<List<Volunteer>>.error(
      FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'),
    );
  }
}

Future<FakeAuthRepository> _signedIn() async {
  final auth = FakeAuthRepository();
  await auth.signIn(email: 'giovanna@amiciperlacoda.it', password: 'corretta');
  return auth;
}

void main() {
  testWidgets('volontario non attivo va alla pagina bloccata', (tester) async {
    await pumpApp(
      tester,
      auth: await _signedIn(),
      volunteers: InMemoryVolunteerRepository([testVolunteer(attivo: false)]),
      initialLocation: AppRoutes.impostazioni,
    );

    expect(find.byType(AccountBlockedPage), findsOneWidget);
    expect(find.byKey(HomePage.accountDeactivatedKey), findsOneWidget);
    expect(find.text('Account disattivato'), findsOneWidget);
    expect(find.byType(SettingsPage), findsNothing);
  });

  testWidgets('volontario non attivo dal login va alla pagina bloccata', (
    tester,
  ) async {
    await pumpApp(
      tester,
      auth: await _signedIn(),
      volunteers: InMemoryVolunteerRepository([testVolunteer(attivo: false)]),
      initialLocation: AppRoutes.login,
    );

    expect(find.byType(AccountBlockedPage), findsOneWidget);
    expect(find.byType(LoginPage), findsNothing);
  });

  testWidgets('permesso negato sui volontari va alla pagina bloccata', (
    tester,
  ) async {
    await pumpApp(
      tester,
      auth: await _signedIn(),
      volunteers: _DeniedVolunteers(),
      initialLocation: AppRoutes.login,
    );

    expect(find.byType(AccountBlockedPage), findsOneWidget);
    expect(find.byKey(AccountBlockedPage.nonAbilitatoKey), findsOneWidget);
    expect(find.byType(LoginPage), findsNothing);
  });

  testWidgets('altri errori dello stream volontari non bloccano', (
    tester,
  ) async {
    await pumpApp(
      tester,
      auth: await _signedIn(),
      volunteers: _BrokenVolunteers(),
      initialLocation: AppRoutes.impostazioni,
    );

    expect(find.byType(AccountBlockedPage), findsNothing);
    expect(find.byType(SettingsPage), findsOneWidget);
  });

  testWidgets('volontario attivo non vede la pagina bloccata', (tester) async {
    await pumpApp(
      tester,
      auth: await _signedIn(),
      initialLocation: AppRoutes.impostazioni,
    );

    expect(find.byType(AccountBlockedPage), findsNothing);
    expect(find.byType(SettingsPage), findsOneWidget);
  });

  testWidgets('pagina bloccata senza blocco torna alla home', (tester) async {
    await pumpApp(
      tester,
      auth: await _signedIn(),
      initialLocation: AppRoutes.accountBloccato,
    );

    expect(find.byType(AccountBlockedPage), findsNothing);
    expect(find.byType(HomePage), findsOneWidget);
  });
}
