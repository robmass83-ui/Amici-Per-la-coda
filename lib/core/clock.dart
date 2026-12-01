import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Orologio dei salvataggi: si legge al momento di salvare
/// (`ref.read(clockProvider)()`), così date e id usano l'ora vera.
/// Nei test si sostituisce con un orologio fisso o che avanza.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Mezzanotte locale del giorno dopo [now].
DateTime nextLocalMidnight(DateTime now) {
  return DateTime(now.year, now.month, now.day + 1);
}
