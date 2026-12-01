/// Giorni di calendario tra [a] e [b] (positivo se [b] è dopo [a]).
/// Calcolato su date UTC, quindi immune al cambio dell'ora legale
/// (una giornata di 23 o 25 ore conta comunque come un giorno).
int giorniTra(DateTime a, DateTime b) {
  return DateTime.utc(
    b.year,
    b.month,
    b.day,
  ).difference(DateTime.utc(a.year, a.month, a.day)).inDays;
}
