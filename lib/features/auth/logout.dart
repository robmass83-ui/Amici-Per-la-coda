import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/data_providers.dart';
import '../../ui/tokens.dart';
import '../dogs/record_actions.dart';
import '../notifications/app_runtime_listener.dart';
import 'auth_providers.dart';

/// Attesa massima dell'invio delle scritture in coda prima di uscire.
const logoutPendingWritesTimeout = Duration(seconds: 10);

const pendingWritesLogoutMessage =
    'Ci sono modifiche non ancora inviate. '
    'Connettiti a internet prima di uscire. '
    'Se esci, partiranno al prossimo accesso di chi può modificare, '
    'altrimenti andranno perse.';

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
  if (_logoutInProgress) {
    return false;
  }
  _logoutInProgress = true;
  try {
    return await _performLogout(context);
  } finally {
    _logoutInProgress = false;
  }
}

/// Un secondo tocco su «Esci» mentre l'uscita è in corso non fa nulla.
var _logoutInProgress = false;

Route<void> _showLogoutProgress(BuildContext context) {
  final route = DialogRoute<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) {
      return PopScope(
        canPop: false,
        child: Center(
          child: Material(
            color: AppColor.card,
            borderRadius: BorderRadius.circular(AppDim.dialogRad),
            child: const Padding(
              padding: EdgeInsets.symmetric(
                horizontal: AppDim.gapXl,
                vertical: AppDim.gapL,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: AppDim.dialogSpinner,
                    height: AppDim.dialogSpinner,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColor.green,
                    ),
                  ),
                  SizedBox(height: AppDim.gapM),
                  Text(
                    'Uscita in corso…',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Roboto',
                      fontSize: AppText.body,
                      color: AppColor.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
  Navigator.of(context, rootNavigator: true).push(route);
  return route;
}

Future<bool> _performLogout(BuildContext context) async {
  // Dopo ogni await la pagina può essere smontata (il signOut fa cambiare
  // rotta): da qui in poi si legge solo dal container, mai da `ref`.
  final container = ProviderScope.containerOf(context, listen: false);
  final flush = container.read(pendingWritesFlushProvider);
  var flushed = true;
  if (flush != null) {
    final progress = _showLogoutProgress(context);
    try {
      await flush().timeout(logoutPendingWritesTimeout);
    } catch (_) {
      flushed = false;
    } finally {
      if (progress.isActive) {
        progress.navigator?.removeRoute(progress);
      }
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

  final notifications = container.read(localNotificationsProvider);
  final auth = container.read(authRepositoryProvider);
  final reset = flushed ? container.read(firestoreSessionResetProvider) : null;

  try {
    await notifications.cancelAll();
  } catch (_) {
    // Le notifiche non devono bloccare l'uscita.
  }
  await auth.signOut();
  try {
    onSignedOut(container);
  } finally {
    // La cache va svuotata anche se l'aggiornamento della sessione fallisce.
    if (reset != null) {
      await reset();
    }
  }
  return true;
}
