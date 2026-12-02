import 'dart:async';

import 'package:amici_per_la_coda/core/local_notifications.dart';
import 'package:amici_per_la_coda/features/auth/auth_providers.dart';
import 'package:amici_per_la_coda/features/auth/login_page.dart';
import 'package:amici_per_la_coda/features/auth/logout.dart';
import 'package:amici_per_la_coda/features/dashboard/home_page.dart';
import 'package:amici_per_la_coda/features/notifications/app_runtime_listener.dart';
import 'package:amici_per_la_coda/features/settings/altro_page.dart';
import 'package:amici_per_la_coda/features/volunteers/volunteer_account_service.dart';
import 'package:amici_per_la_coda/features/volunteers/volunteer_providers.dart';
import 'package:amici_per_la_coda/ui/components.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_volunteer_repository.dart';
import '../../helpers/dog_fixtures.dart';
import '../../helpers/pump_app.dart';

const _email = 'giovanna@amiciperlacoda.it';
const _password = 'corretta';

/// Registra le chiamate a terminate/clearPersistence e se l'utente era
/// già uscito in quel momento.
class _ResetSpy {
  _ResetSpy(this.auth);

  final FakeAuthRepository auth;
  final signedInAtCall = <bool>[];

  Future<void> call() async {
    signedInAtCall.add(auth.currentUser != null);
  }
}

class _ThrowingRecordLogin extends VolunteerAccountService {
  _ThrowingRecordLogin({required super.auth, required super.volunteers});

  @override
  Future<void> recordLogin({
    required String uid,
    required String email,
    required DateTime now,
  }) {
    throw FirebaseException(plugin: 'cloud_firestore', code: 'unavailable');
  }
}

/// signOut resta in attesa finché il test non apre il cancello.
class _GatedSignOutAuth extends FakeAuthRepository {
  final gate = Completer<void>();

  @override
  Future<void> signOut() async {
    await gate.future;
    await super.signOut();
  }
}

Future<void> _tapEsci(WidgetTester tester) async {
  await tester.tap(find.text('Altro'));
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(
    find.byKey(AltroPage.esciKey),
    80,
    scrollable: find.descendant(
      of: find.byKey(AltroPage.listKey),
      matching: find.byType(Scrollable),
    ),
  );
  tester.widget<OptionRow>(find.byKey(AltroPage.esciKey)).onTap();
}

Future<FakeAuthRepository> _signedIn() async {
  final auth = FakeAuthRepository();
  await auth.signIn(email: _email, password: _password);
  return auth;
}

void main() {
  testWidgets('logout cancella le notifiche', (tester) async {
    final auth = await _signedIn();
    final notifications = RecordingLocalNotifications();
    final reset = _ResetSpy(auth);
    await pumpApp(
      tester,
      auth: auth,
      size: const Size(360, 900),
      notifications: notifications,
      extraOverrides: [
        pendingWritesFlushProvider.overrideWith((ref) => () async {}),
        firestoreSessionResetProvider.overrideWith((ref) => reset.call),
      ],
    );
    final before = notifications.cancelCount;

    await _tapEsci(tester);
    await tester.pumpAndSettle();

    expect(find.byType(LoginPage), findsOneWidget);
    expect(notifications.cancelCount, before + 1);
    // terminate + clearPersistence una volta, solo dopo il signOut.
    expect(reset.signedInAtCall, [false]);
  });

  testWidgets(
    'logout con scritture in coda chiede conferma e non esce se si annulla',
    (tester) async {
      final auth = await _signedIn();
      final notifications = RecordingLocalNotifications();
      final reset = _ResetSpy(auth);
      await pumpApp(
        tester,
        auth: auth,
        size: const Size(360, 900),
        notifications: notifications,
        extraOverrides: [
          // Offline: le scritture in coda non vengono mai confermate.
          pendingWritesFlushProvider.overrideWith(
            (ref) =>
                () => Completer<void>().future,
          ),
          firestoreSessionResetProvider.overrideWith((ref) => reset.call),
        ],
      );
      final before = notifications.cancelCount;

      await _tapEsci(tester);
      await tester.pump(const Duration(seconds: 9));
      expect(find.text(pendingWritesLogoutMessage), findsNothing);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(find.text(pendingWritesLogoutMessage), findsOneWidget);
      expect(find.text('Esci comunque'), findsOneWidget);
      expect(pendingWritesLogoutMessage, contains('prossimo accesso'));
      expect(pendingWritesLogoutMessage, contains('andranno perse'));
      expect(
        tester
            .renderObject<RenderParagraph>(
              find.text(pendingWritesLogoutMessage),
            )
            .didExceedMaxLines,
        isFalse,
      );

      await tester.tap(find.text('Annulla'));
      await tester.pumpAndSettle();

      expect(find.byType(LoginPage), findsNothing);
      expect(find.byType(AltroPage), findsOneWidget);
      expect(auth.currentUser, isNotNull);
      expect(notifications.cancelCount, before);
      expect(reset.signedInAtCall, isEmpty);
    },
  );

  testWidgets(
    'logout con scritture in coda: Esci comunque esce senza svuotare la cache',
    (tester) async {
      final auth = await _signedIn();
      final notifications = RecordingLocalNotifications();
      final reset = _ResetSpy(auth);
      await pumpApp(
        tester,
        auth: auth,
        size: const Size(360, 900),
        notifications: notifications,
        extraOverrides: [
          pendingWritesFlushProvider.overrideWith(
            (ref) =>
                () => Completer<void>().future,
          ),
          firestoreSessionResetProvider.overrideWith((ref) => reset.call),
        ],
      );
      final before = notifications.cancelCount;

      await _tapEsci(tester);
      await tester.pump(logoutPendingWritesTimeout);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Esci comunque'));
      await tester.pumpAndSettle();

      expect(find.byType(LoginPage), findsOneWidget);
      expect(auth.currentUser, isNull);
      expect(notifications.cancelCount, before + 1);
      // clearPersistence cancellerebbe le scritture non inviate.
      expect(reset.signedInAtCall, isEmpty);
    },
  );

  testWidgets(
    'due tocchi rapidi su Esci avviano una sola uscita e mostrano il progresso',
    (tester) async {
      final auth = await _signedIn();
      final notifications = RecordingLocalNotifications();
      var flushCalls = 0;
      final gate = Completer<void>();
      await pumpApp(
        tester,
        auth: auth,
        size: const Size(360, 900),
        notifications: notifications,
        extraOverrides: [
          pendingWritesFlushProvider.overrideWith(
            (ref) => () {
              flushCalls++;
              return gate.future;
            },
          ),
          firestoreSessionResetProvider.overrideWith((ref) => null),
        ],
      );
      final before = notifications.cancelCount;

      await _tapEsci(tester);
      await tester.pump();
      tester.widget<OptionRow>(find.byKey(AltroPage.esciKey)).onTap();
      await tester.pump();

      expect(flushCalls, 1);
      expect(find.text('Uscita in corso…'), findsOneWidget);

      gate.complete();
      await tester.pumpAndSettle();

      expect(find.text('Uscita in corso…'), findsNothing);
      expect(find.byType(LoginPage), findsOneWidget);
      expect(notifications.cancelCount, before + 1);
      expect(flushCalls, 1);
    },
  );

  testWidgets(
    'il progresso si chiude prima del dialogo modifiche non inviate',
    (tester) async {
      final auth = await _signedIn();
      await pumpApp(
        tester,
        auth: auth,
        size: const Size(360, 900),
        extraOverrides: [
          pendingWritesFlushProvider.overrideWith(
            (ref) =>
                () => Completer<void>().future,
          ),
          firestoreSessionResetProvider.overrideWith((ref) => null),
        ],
      );

      await _tapEsci(tester);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Uscita in corso…'), findsOneWidget);
      await tester.pump(logoutPendingWritesTimeout);
      await tester.pumpAndSettle();

      expect(find.text('Uscita in corso…'), findsNothing);
      expect(find.text(pendingWritesLogoutMessage), findsOneWidget);
      // Chiude il dialogo: l'uscita termina e non resta «in corso».
      await tester.tap(find.text('Annulla'));
      await tester.pumpAndSettle();
    },
  );

  testWidgets('login riuscito anche se recordLogin lancia FirebaseException', (
    tester,
  ) async {
    final auth = FakeAuthRepository();
    final volunteers = InMemoryVolunteerRepository([testVolunteer()]);
    await pumpApp(
      tester,
      auth: auth,
      volunteers: volunteers,
      extraOverrides: [
        volunteerAccountServiceProvider.overrideWith(
          (ref) => _ThrowingRecordLogin(auth: auth, volunteers: volunteers),
        ),
      ],
    );

    await tester.enterText(find.byType(TextField).at(0), _email);
    await tester.enterText(find.byType(TextField).at(1), _password);
    await tester.tap(find.text('Accedi'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.byType(LoginPage), findsNothing);
  });

  testWidgets(
    'widget smontato durante il signOut: il reset parte e nessun errore',
    (tester) async {
      final auth = _GatedSignOutAuth();
      await auth.signIn(email: _email, password: _password);
      final reset = _ResetSpy(auth);
      final show = ValueNotifier<bool>(true);
      Future<bool>? logout;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(auth),
            localNotificationsProvider.overrideWithValue(
              RecordingLocalNotifications(),
            ),
            pendingWritesFlushProvider.overrideWith((ref) => null),
            firestoreSessionResetProvider.overrideWith((ref) => reset.call),
          ],
          child: MaterialApp(
            home: ValueListenableBuilder<bool>(
              valueListenable: show,
              builder: (context, visible, _) => visible
                  ? Consumer(
                      builder: (context, ref, _) => TextButton(
                        onPressed: () => logout = performLogout(ref, context),
                        child: const Text('Esci'),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Esci'));
      await tester.pump();
      // Il router smonta la pagina mentre il signOut è in corso.
      show.value = false;
      await tester.pump();
      auth.gate.complete();
      await tester.pumpAndSettle();

      expect(await logout, isTrue);
      expect(tester.takeException(), isNull);
      expect(auth.currentUser, isNull);
      expect(reset.signedInAtCall, [false]);
    },
  );
}
