import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/data_providers.dart';
import '../dogs/record_actions.dart';
import '../notifications/app_runtime_listener.dart';
import 'auth_providers.dart';

/// Attesa massima dell'invio delle scritture in coda prima di uscire.
const logoutPendingWritesTimeout = Duration(seconds: 10);

const pendingWritesLogoutMessage =
    'Ci sono modifiche non ancora inviate. '
    'Connettiti a internet prima di uscire.';

/// Dopo il signOut chiude Firestore e svuota la cache locale, così il
/// prossimo utente sul telefono non trova i dati del precedente.
///
/// Android e iOS: dopo `terminate()` il plugin elimina l'istanza nativa e la
/// ricrea (con le stesse impostazioni) alla prima chiamata successiva, quindi
/// `FirebaseFirestore.instance` resta utilizzabile per il login seguente.
/// Web: il plugin tiene in memoria l'istanza JS terminata e ogni lettura
/// successiva fallirebbe fino al ricaricamento della pagina: si salta.
final firestoreSessionResetProvider = Provider<Future<void> Function()?>((ref) {
  final db = ref.watch(firestoreProvider);
  if (db == null || kIsWeb) {
    return null;
  }
  return () async {
    try {
      await db.terminate();
    } catch (_) {
      // Senza terminate, clearPersistence fallirebbe comunque.
      return;
    }
    try {
      await db.clearPersistence();
    } catch (_) {
      // Non supportato o istanza già riaperta: resta la cache, l'uscita vale.
    }
  };
});

/// Esce dall'account senza perdere le scritture offline.
///
/// 1. aspetta (max 10 s) che le scritture in coda arrivino al server; se non
///    ci arrivano chiede conferma, e con «Annulla» non esce (restituisce false);
/// 2. cancella le notifiche locali;
/// 3. `signOut`;
/// 4. solo se la coda era vuota: `terminate()` + `clearPersistence()`.
///    Con «Esci comunque» la cache resta: dentro ci sono le scritture non
///    inviate, che partono al prossimo accesso.
Future<bool> performLogout(WidgetRef ref, BuildContext context) async {
  final flush = ref.read(pendingWritesFlushProvider);
  var flushed = true;
  if (flush != null) {
    try {
      await flush().timeout(logoutPendingWritesTimeout);
    } catch (_) {
      flushed = false;
    }
  }
  if (!context.mounted) {
    return false;
  }
  if (!flushed) {
    final esci = await confirmAction(
      context: context,
      title: 'Modifiche non inviate',
      message: pendingWritesLogoutMessage,
      confirmLabel: 'Esci comunque',
    );
    if (!esci || !context.mounted) {
      return false;
    }
  }

  final notifications = ref.read(localNotificationsProvider);
  final auth = ref.read(authRepositoryProvider);
  final reset = flushed ? ref.read(firestoreSessionResetProvider) : null;

  try {
    await notifications.cancelAll();
  } catch (_) {
    // Le notifiche non devono bloccare l'uscita.
  }
  await auth.signOut();
  onSignedOut(ref);
  if (reset != null) {
    await reset();
  }
  return true;
}
